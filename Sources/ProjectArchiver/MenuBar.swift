// Copyright © 2026 Magdy Matbooly

import SwiftUI
import AppKit
import Combine

// State shown in the menu bar item: the running archive and the last finished one.
final class MenuState: ObservableObject {
    static let shared = MenuState()

    @Published var running = false
    @Published var done = 0
    @Published var total = 0
    @Published var lastArchive: String = UserDefaults.standard.string(forKey: "lastArchive") ?? ""

    func setLast(_ path: String) {
        lastArchive = path
        UserDefaults.standard.set(path, forKey: "lastArchive")
    }

    var statusText: String {
        if running {
            if total > 0 { return String(format: tr("menuRunning"), done, total) }
            return tr("menuWorking")
        }
        return tr("menuIdle")
    }
}

struct MenuBarContent: View {
    @ObservedObject var state = MenuState.shared
    @Environment(\.openWindow) private var openWindow

    private var lastName: String {
        URL(fileURLWithPath: state.lastArchive).lastPathComponent
    }

    private var lastExists: Bool {
        !state.lastArchive.isEmpty && FileManager.default.fileExists(atPath: state.lastArchive)
    }

    var body: some View {
        Text(state.statusText)
        Divider()
        Button(tr("menuOpenApp")) {
            NSApp.activate(ignoringOtherApps: true)
            let visible = NSApp.windows.contains { $0.isVisible && $0.canBecomeMain }
            if !visible { openWindow(id: "main") }
            for window in NSApp.windows where window.canBecomeMain {
                window.makeKeyAndOrderFront(nil)
                break
            }
        }
        if lastExists {
            Divider()
            Text(String(format: tr("menuLast"), lastName))
            Button(tr("menuShowFinder")) { Engine.reveal(state.lastArchive) }
            if !state.lastArchive.lowercased().hasSuffix(".dmg") {
                Button(tr("menuOpenFCP")) { Engine.openInFinalCut(state.lastArchive) }
            }
        }
        Divider()
        Button(tr("menuQuit")) { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
