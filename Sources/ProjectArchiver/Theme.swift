// Copyright © 2026 Magdy Matbooly

import SwiftUI
import AppKit

// Colours, fonts and small building blocks for the look: Apple layout with paper touches.
enum Theme {
    static func bg(_ dark: Bool) -> Color {
        dark ? Color(red: 0.118, green: 0.118, blue: 0.125)
             : Color(red: 0.941, green: 0.937, blue: 0.925)
    }

    static func grid(_ dark: Bool) -> Color {
        dark ? Color.white.opacity(0.07)
             : Color.black.opacity(0.09)
    }

    static func card(_ dark: Bool) -> Color {
        dark ? Color(red: 0.172, green: 0.172, blue: 0.188)
             : Color.white
    }

    static func cardBorder(_ dark: Bool) -> Color {
        dark ? Color.white.opacity(0.12) : Color.black.opacity(0.10)
    }

    static func dash(_ dark: Bool) -> Color {
        dark ? Color.white.opacity(0.28) : Color.black.opacity(0.22)
    }

    static func text(_ dark: Bool) -> Color {
        dark ? Color(red: 0.93, green: 0.93, blue: 0.94)
             : Color(red: 0.11, green: 0.11, blue: 0.13)
    }

    static func subtext(_ dark: Bool) -> Color {
        dark ? Color.white.opacity(0.62) : Color.black.opacity(0.55)
    }

    static let tape = Color(red: 0.914, green: 0.780, blue: 0.396)
    // Final Cut purple, the only accent.
    static var accent: Color {
        Color(red: 0.557, green: 0.357, blue: 0.839)
    }
    static let ink = Color(red: 0.13, green: 0.10, blue: 0.05)
}

enum Hand {
    // The app uses the system font everywhere.
    static func font(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold)
    }
}

// A faint notebook grid behind everything.
struct GridBackground: View {
    var dark: Bool

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Theme.bg(dark)
                Path { path in
                    let step: CGFloat = 28
                    var x: CGFloat = 0
                    while x < geo.size.width {
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x, y: geo.size.height))
                        x += step
                    }
                    var y: CGFloat = 0
                    while y < geo.size.height {
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: geo.size.width, y: y))
                        y += step
                    }
                }
                .stroke(Theme.grid(dark), lineWidth: 0.7)
            }
        }
    }
}

// A paper card: flat fill, hairline edge, soft shadow. Native controls sit on top.
struct PaperCard<Content: View>: View {
    let dark: Bool
    let padding: CGFloat
    let content: Content
    @AppStorage("simpleGraphics") private var simple = true

    init(dark: Bool, padding: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.dark = dark
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .background(
                CardFill(dark: dark, radius: 10)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Theme.cardBorder(dark), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(simple ? 0 : (dark ? 0.25 : 0.05)), radius: 3, x: 0, y: 1)
    }
}

// The fill behind a card. Simple graphics (default): solid. Otherwise Liquid Glass when
// it is on and available, else a plain frosted material. Every card uses the same glass
// as the sidebar, one level across the whole window.
struct CardFill: View {
    let dark: Bool
    let radius: CGFloat
    @AppStorage("simpleGraphics") private var simple = true
    @AppStorage("liquidGlass") private var glass = false

    var body: some View {
        if simple {
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Theme.card(dark))
        } else if glass && GFX.glassAvailable {
            // System Liquid Glass on macOS 26, the same material the sidebar uses.
            PAGlassBackground(radius: radius, fallback: Theme.card(dark).opacity(0.5))
        } else {
            // Below macOS 26: frosted material, no drawn grain.
            ZStack {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Theme.card(dark).opacity(dark ? 0.45 : 0.50))
            }
        }
    }
}

// A heading with a strip of tape behind it.
struct TapeTitle: View {
    let text: String
    var width: CGFloat = 200

    var body: some View {
        ZStack {
            Rectangle()
                .fill(Theme.tape.opacity(0.95))
                .frame(width: width, height: 40)
                .rotationEffect(.degrees(-1.3))
            Text(text)
                .font(Hand.font(28))
                .foregroundColor(Theme.ink)
                .lineLimit(1)
        }
        .padding(.vertical, 4)
    }
}

// Native open panels.
enum Pickers {
    static func library(start: String?) -> String? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.treatsFilePackagesAsDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = tr("pickLibrary")
        panel.prompt = tr("choose")
        if let s = start, !s.isEmpty {
            let parent = (s as NSString).deletingLastPathComponent
            if FileManager.default.fileExists(atPath: parent) {
                panel.directoryURL = URL(fileURLWithPath: parent)
            }
        }
        return panel.runModal() == .OK ? panel.url?.path : nil
    }

    static func image() -> String? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = tr("chooseImage")
        panel.prompt = tr("choose")
        return panel.runModal() == .OK ? panel.url?.path : nil
    }

    static func folder(start: String?) -> String? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.message = tr("pickFolder")
        panel.prompt = tr("choose")
        if let s = start, !s.isEmpty, FileManager.default.fileExists(atPath: s) {
            panel.directoryURL = URL(fileURLWithPath: s)
        }
        return panel.runModal() == .OK ? panel.url?.path : nil
    }
}


// Forces the first frame to be drawn when a window appears, without waiting for a
// click or resize. On some GPU drivers native controls only show after the window
// state changes. This nudges layout and display a few times right after it opens.
struct WindowNudge: NSViewRepresentable {
    final class V: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard window != nil else { return }
            for delay in [0.0, 0.15, 0.6] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                    guard let w = self?.window else { return }
                    w.contentView?.layoutSubtreeIfNeeded()
                    w.contentView?.needsDisplay = true
                    w.contentView?.displayIfNeeded()
                    w.invalidateShadow()
                }
            }
        }
    }
    func makeNSView(context: Context) -> V { V() }
    func updateNSView(_ nsView: V, context: Context) {}
}
