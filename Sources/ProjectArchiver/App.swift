// Copyright © 2026 Magdy Matbooly

import SwiftUI
import AppKit
import CoreText

// Shared state between the app delegate and the views.
final class Shared {
    static var pendingLibrary: String? = nil
    static var pendingFCP: String? = nil
    static var pendingOpenPath: String? = nil
    static var pendingStart: Bool = false
    // From the Final Cut panel: "pickArchive", "pickUnpack" or "cancel".
    static var pendingAction: String? = nil
    static var isRunning: Bool = false
}

// Loads the handwritten font that ships inside the app.
enum Fonts {
    static func register() {
        if let url = Bundle.main.url(forResource: "PlaypenSansArabic", withExtension: "ttf") {
            var error: Unmanaged<CFError>?
            _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
        }
    }

    static let handwritten: String? = {
        register()
        let names = ["Playpen Sans Arabic", "PlaypenSansArabic-Regular", "PlaypenSansArabic"]
        for name in names {
            if NSFont(name: name, size: 12) != nil { return name }
        }
        return nil
    }()
}

@main
struct ProjectArchiverApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage("showMenuBar") private var showMenuBar = true

    init() {
        GFX.ensureMode()
    }

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView()
        }
        .commands {
            CommandGroup(replacing: .newItem) { }
            CommandGroup(replacing: .appInfo) {
                AboutMenuButton()
            }
        }

        Settings {
            SettingsView(inSheet: false)
        }

        MenuBarExtra(isInserted: $showMenuBar) {
            MenuBarContent()
        } label: {
            Image(systemName: "archivebox")
        }
    }
}

// The current system light/dark mode as observable state, so every view redraws
// when it changes instead of waiting for the window to re-publish its color scheme.
final class SystemTheme: ObservableObject {
    static let shared = SystemTheme()
    @Published var dark: Bool = Appearance.systemIsDark()
    func refresh() {
        let now = Appearance.systemIsDark()
        if now != dark { dark = now }
    }
}

// Applies the Appearance setting (System, Light, Dark) to the whole app right
// away, so the switch in Settings takes effect without a restart.
enum Appearance {
    static var themeObserver: NSObjectProtocol?
    static var activeObserver: NSObjectProtocol?

    // The system mode from the global domain. "System" applies this explicitly
    // instead of setting NSApp.appearance to nil: a forced appearance can stick
    // to existing windows when it is reset to nil, which made Auto keep the old
    // mode on his machine. startObserving re-applies when macOS flips.
    static func systemIsDark() -> Bool {
        // Read the global domain fresh each time. UserDefaults.standard can serve a
        // cached value right after macOS flips, which left Auto on the old mode.
        CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
        let v = CFPreferencesCopyValue("AppleInterfaceStyle" as CFString, kCFPreferencesAnyApplication,
                                       kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? String
        return v == "Dark"
    }

    static func apply() {
        let value = UserDefaults.standard.string(forKey: "appearance") ?? "system"
        switch value {
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        default: NSApp.appearance = NSAppearance(named: systemIsDark() ? .darkAqua : .aqua)
        }
        SystemTheme.shared.refresh()
        for window in NSApp.windows {
            window.appearance = NSApp.appearance
            window.contentView?.needsDisplay = true
            window.contentView?.displayIfNeeded()
        }
    }

    static var pollTimer: Timer?

    static func startObserving() {
        // Backup for missed notifications: check the system mode every 5 seconds
        // while the setting is Auto. It only does work when the mode actually changed.
        pollTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { _ in
            let value = UserDefaults.standard.string(forKey: "appearance") ?? "system"
            if value == "system", systemIsDark() != SystemTheme.shared.dark {
                Appearance.apply(); DockIcon.update()
            }
        }
        pollTimer?.tolerance = 2
        themeObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil, queue: .main) { _ in
            let value = UserDefaults.standard.string(forKey: "appearance") ?? "system"
            if value == "system" { Appearance.apply(); DockIcon.update() }
        }
        // App Nap can delay distributed notifications, so re-check on activation too.
        activeObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil, queue: .main) { _ in
            let value = UserDefaults.standard.string(forKey: "appearance") ?? "system"
            if value == "system" { Appearance.apply(); DockIcon.update() }
        }
    }
}

// Swaps the Dock icon while the app runs. It follows the Appearance setting:
// System (follows macOS light/dark), Light or Dark. The icon in Finder stays the light one.
enum DockIcon {
    static var observation: NSKeyValueObservation?

    static func image(dark: Bool) -> NSImage? {
        let name = dark ? "AppIconDark" : "AppIconLight"
        guard let url = Bundle.main.url(forResource: name, withExtension: "png") else { return nil }
        return NSImage(contentsOf: url)
    }

    static func update() {
        let setting = UserDefaults.standard.string(forKey: "appearance") ?? "system"
        var dark = false
        if setting == "dark" {
            dark = true
        } else if setting == "light" {
            dark = false
        } else {
            dark = Appearance.systemIsDark()
        }
        if let img = image(dark: dark) {
            NSApp.applicationIconImage = img
        }
    }

    static func start() {
        update()
        observation = NSApp.observe(\.effectiveAppearance, options: [.new]) { _, _ in
            DispatchQueue.main.async { DockIcon.update() }
        }
        NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification,
                                               object: nil, queue: .main) { _ in
            DockIcon.update()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        Fonts.register()
        Appearance.apply()
        Appearance.startObserving()
        DockIcon.start()
        DispatchQueue.global(qos: .utility).async { FinalCutApps.writeList() }
    }

    // A library dropped on the Dock icon.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let first = urls.first else { return }
        if first.scheme == "projectarchiver" {
            // From the Final Cut panel, for example projectarchiver://unpack?path=/path/to/archive.dmg
            // Hosts: unpack (a packed .dmg), archive (a .fcpbundle to archive), open (an archive folder).
            let comps = URLComponents(url: first, resolvingAgainstBaseURL: false)
            let host = comps?.host ?? ""
            if host == "pickArchive" || host == "pickUnpack" || host == "cancel" {
                Shared.pendingAction = host
                NotificationCenter.default.post(name: Notification.Name("PALibraryDropped"), object: nil)
                return
            }
            guard let path = comps?.queryItems?.first(where: { $0.name == "path" })?.value else { return }
            Shared.pendingFCP = comps?.queryItems?.first(where: { $0.name == "fcp" })?.value
            switch comps?.host ?? "" {
            case "reveal":
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
                return
            case "open":
                Shared.pendingOpenPath = path
            case "archive":
                Shared.pendingStart = true
                Shared.pendingLibrary = path
            default:
                Shared.pendingLibrary = path
            }
        } else {
            Shared.pendingLibrary = first.path
        }
        NotificationCenter.default.post(name: Notification.Name("PALibraryDropped"), object: nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard Shared.isRunning else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = tr("quitTitle")
        alert.informativeText = tr("quitBody")
        alert.addButton(withTitle: tr("keepCopying"))
        alert.addButton(withTitle: tr("quitAnyway"))
        if alert.runModal() == .alertFirstButtonReturn { return .terminateCancel }
        return .terminateNow
    }
}
