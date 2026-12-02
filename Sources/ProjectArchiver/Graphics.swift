// Copyright © 2026 Magdy Matbooly

import SwiftUI
import AppKit

// Graphics mode (Settings > Performance and graphics): one choice, "glass" or "simple".
//   glass  (default on macOS 26): Liquid Glass look, system buttons, spring motion
//   simple (default below 26)   : solid cards, our own paper buttons and toggles, short fade
// The choice is stored in "gfxMode". GFX.apply writes three derived keys that the views
// read: simpleGraphics, liquidGlass, nativeControls.
// Everything here is opacity / offset / scale only, so it stays cheap on older GPU drivers.
enum GFX {
    static var mode: String {
        if let m = UserDefaults.standard.string(forKey: "gfxMode"), m == "glass" || m == "simple" {
            return (m == "glass" && !glassAvailable) ? "simple" : m
        }
        return glassAvailable ? "glass" : "simple"
    }

    // Stores the mode and the three derived keys together.
    static func apply(_ newMode: String) {
        let m = (newMode == "glass" && glassAvailable) ? "glass" : "simple"
        let d = UserDefaults.standard
        d.set(m, forKey: "gfxMode")
        d.set(m == "simple", forKey: "simpleGraphics")
        d.set(m == "glass", forKey: "liquidGlass")
        d.set(m == "glass", forKey: "nativeControls")
    }

    // Run once at launch so the derived keys match the mode (first launch: the OS default).
    static func ensureMode() { apply(mode) }

    static var simple: Bool {
        (UserDefaults.standard.object(forKey: "simpleGraphics") as? Bool) ?? true
    }
    static var glassWanted: Bool {
        (UserDefaults.standard.object(forKey: "liquidGlass") as? Bool) ?? false
    }
    static var native: Bool {
        (UserDefaults.standard.object(forKey: "nativeControls") as? Bool) ?? true
    }
    static var glassActive: Bool { glassWanted && !simple && glassAvailable }

    // Liquid Glass needs macOS 26 and a build made with the Xcode 26 SDK.
    static var glassAvailable: Bool {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) { return true }
        #endif
        return false
    }

    // Clear but smooth: a short spring (about 0.35 s). Simple graphics: a 0.15 s fade.
    static func anim(_ simple: Bool) -> Animation {
        simple ? .easeInOut(duration: 0.15) : .spring(response: 0.35, dampingFraction: 0.86)
    }

    static var current: Animation { anim(simple) }
}

// Glass behind a rounded shape when Liquid Glass is on and available, otherwise
// the given fallback fill.
struct PAGlassBackground: View {
    let radius: CGFloat
    let fallback: Color
    var body: some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *), GFX.glassActive {
            Color.clear
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fallback)
        }
        #else
        RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fallback)
        #endif
    }
}

// MARK: buttons (option B: hairline glass, radius 10)

struct PAButtonStyle: ButtonStyle {
    let prominent: Bool

    func makeBody(configuration: Configuration) -> some View {
        PAButtonBody(configuration: configuration, prominent: prominent)
    }
}

private struct PAButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let prominent: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var enabled
    @AppStorage("simpleGraphics") private var simple = true

    private var dark: Bool { scheme == .dark }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(prominent ? Color.white : Theme.text(dark))
            .padding(.horizontal, 16)
            .frame(minHeight: 30)
            .background(
                shape.fill(fill)
            )
            .overlay(
                shape.strokeBorder(edge, lineWidth: 0.5)
            )
            .shadow(color: Color.black.opacity(simple ? 0 : (dark ? 0.25 : 0.08)), radius: 1.5, x: 0, y: 1)
            .opacity(enabled ? (configuration.isPressed ? 0.78 : 1.0) : 0.45)
            .scaleEffect(configuration.isPressed && !simple ? 0.98 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .contentShape(shape)
    }

    private var fill: Color {
        if prominent { return Theme.accent.opacity(0.9) }
        return dark ? Color.white.opacity(0.10) : Color.white.opacity(0.75)
    }

    private var edge: Color {
        if prominent { return Color.white.opacity(0.4) }
        return dark ? Color.white.opacity(0.22) : Color.black.opacity(0.14)
    }
}

// Chooses our button or the system one (Native controls switch).
struct PAButtonMod: ViewModifier {
    let prominent: Bool
    @AppStorage("nativeControls") private var native = true

    @ViewBuilder
    func body(content: Content) -> some View {
        if native {
            if prominent {
                content.buttonStyle(.borderedProminent)
            } else {
                content.buttonStyle(.bordered)
            }
        } else {
            content.buttonStyle(PAButtonStyle(prominent: prominent))
        }
    }
}

extension View {
    func paButton(_ prominent: Bool) -> some View {
        modifier(PAButtonMod(prominent: prominent))
    }
}

// MARK: sidebar

enum PATab: Int, CaseIterable {
    case archive = 0, unpack = 2, recent = 1

    var icon: String {
        switch self {
        case .archive: return "archivebox"
        case .unpack: return "shippingbox"
        case .recent: return "clock"
        }
    }

    var titleKey: String {
        switch self {
        case .archive: return "tabArchive"
        case .unpack: return "tabUnpack"
        case .recent: return "tabRecent"
        }
    }
}

// A native-style sidebar. It sits on the leading side, so under the Arabic
// layout direction it lands on the right, the way macOS mirrors its sidebars.
struct PASidebar: View {
    @Binding var tab: Int
    let dark: Bool
    let onSettings: () -> Void
    var settingsBadge: Bool = false
    @AppStorage("simpleGraphics") private var simple = true
    @AppStorage("liquidGlass") private var glass = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(PATab.allCases, id: \.rawValue) { item in
                row(icon: item.icon, title: tr(item.titleKey), selected: tab == item.rawValue) {
                    withAnimation(GFX.anim(simple)) { tab = item.rawValue }
                }
            }
            Spacer(minLength: 8)
            row(icon: "info.circle", title: tr("tabAbout"), selected: tab == 3) {
                withAnimation(GFX.anim(simple)) { tab = 3 }
            }
            row(icon: "gearshape", title: tr("settingsTitle"), selected: false, badge: settingsBadge, action: onSettings)
        }
        .padding(10)
        .frame(width: 170)
        .frame(maxHeight: .infinity)
        .background(sidebarBackground)
        .overlay(
            Rectangle()
                .fill(Theme.cardBorder(dark))
                .frame(width: floating ? 0 : 1)
                .frame(maxHeight: .infinity),
            alignment: .trailing
        )
        .padding(floating ? 10 : 0)
    }

    // Glass mode: a floating rounded glass panel, like the macOS 26 sidebar.
    private var floating: Bool { !simple && glass && GFX.glassAvailable }

    @ViewBuilder private var sidebarBackground: some View {
        if floating {
            PAGlassBackground(radius: 22, fallback: dark ? Color.black.opacity(0.18) : Color.white.opacity(0.45))
        } else {
            PAGlassBackground(radius: 0, fallback: dark ? Color.black.opacity(0.18) : Color.white.opacity(0.45))
        }
    }

    private func row(icon: String, title: String, selected: Bool, badge: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(Theme.accent)
                    .frame(width: 20)
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.text(dark))
                    .lineLimit(1)
                Spacer(minLength: 0)
                if badge {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 9, height: 9)
                        .accessibilityLabel(tr("updBadge"))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(selected ? (floating ? Theme.accent.opacity(0.25) : (dark ? Color.white.opacity(0.16) : Color.black.opacity(0.08))) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: segmented choice

// A segmented choice. Glass mode: the system segmented picker (Liquid Glass on macOS 26).
// Simple mode: our own solid segments in the accent colour. Both draw at their natural
// size (fill: false) so the far edge of every row lines up; fill: true stretches it.
struct PASegmented<T: Hashable>: View {
    let options: [(T, String)]
    @Binding var selection: T
    var fill = false
    @AppStorage("gfxMode") private var modeKey = ""
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if GFX.mode == "simple" {
            custom
        } else {
            system
        }
    }

    @ViewBuilder private var system: some View {
        if fill {
            Picker("", selection: pickerBinding) {
                ForEach(0..<options.count, id: \.self) { i in
                    Text(options[i].1).tag(i)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: .infinity)
        } else {
            Picker("", selection: pickerBinding) {
                ForEach(0..<options.count, id: \.self) { i in
                    Text(options[i].1).tag(i)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
        }
    }

    private var pickerBinding: Binding<Int> {
        Binding(
            get: { options.firstIndex(where: { $0.0 == selection }) ?? 0 },
            set: { i in
                if options[i].0 == selection {
                    UIRecorder.log("no change: chose the value that was already set (" + options[i].1 + ")", code: "UI")
                } else {
                    selection = options[i].0
                }
            }
        )
    }

    private var custom: some View {
        let dark = scheme == .dark
        return HStack(spacing: 2) {
            ForEach(0..<options.count, id: \.self) { i in
                let on = options[i].0 == selection
                Button {
                    if on {
                        UIRecorder.log("no change: chose the value that was already set (" + options[i].1 + ")", code: "UI")
                    } else {
                        selection = options[i].0
                    }
                } label: {
                    Text(options[i].1)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(on ? Color.white : Theme.text(dark))
                        .lineLimit(1)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 5)
                        .frame(maxWidth: fill ? .infinity : nil)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(on ? Theme.accent : Color.clear)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(dark ? Color.white.opacity(0.10) : Color.black.opacity(0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Theme.cardBorder(dark), lineWidth: 0.5)
        )
        .frame(maxWidth: fill ? .infinity : nil)
    }
}


