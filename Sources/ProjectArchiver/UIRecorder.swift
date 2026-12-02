// Copyright © 2026 Magdy Matbooly

import Foundation
import AppKit
import Metal
import UniformTypeIdentifiers

// The UI recorder (Settings > Diagnostics). Off by default and off again at every launch.
// While it records it keeps the last 2000 events in memory only: setting changes (old and
// new value), tab switches, sheets, window and appearance changes, problems with a short
// code, main-thread stalls, and the state of the Final Cut panel. Nothing is written to
// disk or sent anywhere until the user chooses Save or Copy.
final class UIRecorder: ObservableObject {
    static let shared = UIRecorder()

    enum Level: String { case info = "INFO", warn = "WARN", error = "ERROR" }

    @Published private(set) var recording = false
    @Published private(set) var count = 0
    @Published private(set) var collecting = false
    @Published private(set) var hasData = false

    // The tab shown in the sidebar, kept up to date by ContentView.
    static var currentTab = "archive"

    private let lock = NSLock()
    private var on = false
    private var lines: [String] = []
    private var startDate = Date()
    private var stopDate: Date? = nil
    private var startSnap: [String: String] = [:]
    private var endSnap: [String: String] = [:]
    private var panelLog: [String] = []
    private var errors = 0
    private var warnings = 0
    private var stalls = 0
    private var pinging = false
    private var lastValues: [String: String] = [:]
    private var lastResize = Date.distantPast
    private var lastPanelState = ""
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    private var watchdog: DispatchSourceTimer? = nil
    private var panelTimer: DispatchSourceTimer? = nil
    private var memory: DispatchSourceMemoryPressure? = nil

    // Only these settings are logged: names and on/off or short values, never paths.
    static let trackedKeys = [
        "lang", "appearance", "gfxMode", "simpleGraphics", "liquidGlass", "nativeControls",
        "notifyDone", "showMenuBar", "inclFonts", "inclTemplates", "usedOnly", "packOne",
        "deepCheck", "encrypt", "openAfter", "openAfterUnpack", "dropStart"
    ]

    private static let timeFormat: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()

    private static let pathRegex: NSRegularExpression? = {
        try? NSRegularExpression(pattern: "/(Users|Volumes|private|var|Library|System|Applications)/[^\\s,;)\\]\"']*", options: [])
    }()

    // MARK: logging

    // Cheap when the recorder is off: one lock and a flag.
    static func log(_ text: String, level: Level = .info, code: String = "") {
        shared.add(text, level: level, code: code)
    }

    static func problem(_ code: String, _ text: String, error: Bool = false) {
        shared.add(text, level: error ? .error : .warn, code: code)
    }

    private static func clean(_ text: String) -> String {
        var out = text
        let home = NSHomeDirectory()
        if !home.isEmpty { out = out.replacingOccurrences(of: home, with: "~") }
        if let re = pathRegex {
            out = re.stringByReplacingMatches(in: out, options: [], range: NSRange(location: 0, length: (out as NSString).length), withTemplate: "<path>")
        }
        if out.count > 300 { out = String(out.prefix(300)) + "…" }
        return out
    }

    private func add(_ text: String, level: Level, code: String) {
        lock.lock()
        if !on { lock.unlock(); return }
        let now = Date()
        let rel = String(format: "%.3f", now.timeIntervalSince(startDate))
        var line = UIRecorder.timeFormat.string(from: now) + " +" + rel + "s  " + level.rawValue + "  "
        if !code.isEmpty { line += "[" + code + "] " }
        line += UIRecorder.clean(text)
        lines.append(line)
        if lines.count > 2000 { lines.removeFirst(lines.count - 2000) }
        if level == .error { errors += 1 }
        if level == .warn { warnings += 1 }
        if code == "W-STALL" { stalls += 1 }
        let n = lines.count
        lock.unlock()
        DispatchQueue.main.async { self.count = n }
    }

    // MARK: snapshots

    private static func trackedValues() -> [String: String] {
        var d: [String: String] = [:]
        for k in trackedKeys {
            if let v = UserDefaults.standard.object(forKey: k) {
                d[k] = "\(v)"
            } else {
                d[k] = "(default)"
            }
        }
        return d
    }

    private static func appearanceName() -> String {
        let name = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua])
        return name == .darkAqua ? "dark" : "light"
    }

    private static func windowSize() -> String {
        guard let w = NSApp.windows.first(where: { $0.isVisible && $0.canBecomeMain }) else { return "(no window)" }
        return "\(Int(w.frame.width))x\(Int(w.frame.height)) at scale \(w.backingScaleFactor)"
    }

    private static func snapshot() -> [String: String] {
        var d = trackedValues()
        d["tab"] = currentTab
        d["system appearance now"] = appearanceName()
        d["window"] = windowSize()
        return d
    }

    // MARK: start and stop

    func start() {
        guard !recording else { return }
        lock.lock()
        lines = []
        startDate = Date()
        stopDate = nil
        panelLog = []
        errors = 0
        warnings = 0
        stalls = 0
        pinging = false
        lastPanelState = ""
        on = true
        lock.unlock()
        startSnap = UIRecorder.snapshot()
        endSnap = [:]
        lastValues = UIRecorder.trackedValues()
        recording = true
        hasData = true
        count = 0
        add("recording started", level: .info, code: "")
        installObservers()
        startWatchdog()
        startPanelPolling()
    }

    func stop() {
        guard recording else { return }
        removeObservers()
        watchdog?.cancel(); watchdog = nil
        panelTimer?.cancel(); panelTimer = nil
        memory?.cancel(); memory = nil
        endSnap = UIRecorder.snapshot()
        add("recording stopped", level: .info, code: "")
        lock.lock()
        on = false
        stopDate = Date()
        lock.unlock()
        recording = false
        collectPanelLog()
    }

    func clear() {
        if recording { stop() }
        lock.lock()
        lines = []
        panelLog = []
        lock.unlock()
        startSnap = [:]
        endSnap = [:]
        count = 0
        hasData = false
    }

    // MARK: observers

    private func observe(_ center: NotificationCenter, _ name: Notification.Name, _ block: @escaping (Notification) -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main, using: block)
        observers.append((center, token))
    }

    private func removeObservers() {
        for (center, token) in observers { center.removeObserver(token) }
        observers = []
    }

    private func installObservers() {
        let nc = NotificationCenter.default
        observe(nc, UserDefaults.didChangeNotification) { [weak self] _ in
            guard let self = self else { return }
            let now = UIRecorder.trackedValues()
            for k in UIRecorder.trackedKeys {
                let old = self.lastValues[k] ?? "(default)"
                let new = now[k] ?? "(default)"
                if old != new {
                    self.add("setting " + k + ": " + old + " -> " + new, level: .info, code: "SET")
                }
            }
            self.lastValues = now
        }
        observe(nc, NSWindow.didResizeNotification) { [weak self] n in
            guard let self = self, let w = n.object as? NSWindow, w.canBecomeMain else { return }
            let now = Date()
            if now.timeIntervalSince(self.lastResize) < 0.4 { return }
            self.lastResize = now
            self.add("window resized: \(Int(w.frame.width))x\(Int(w.frame.height))", level: .info, code: "WIN")
        }
        observe(nc, NSWindow.didChangeScreenNotification) { [weak self] n in
            guard let w = n.object as? NSWindow, w.canBecomeMain else { return }
            self?.add("window moved to another screen, scale \(w.backingScaleFactor)", level: .info, code: "WIN")
        }
        observe(nc, NSWindow.didChangeOcclusionStateNotification) { [weak self] n in
            guard let w = n.object as? NSWindow, w.canBecomeMain else { return }
            self?.add(w.occlusionState.contains(.visible) ? "window visible" : "window hidden or covered", level: .info, code: "WIN")
        }
        observe(nc, NSApplication.didBecomeActiveNotification) { [weak self] _ in
            self?.add("app became active", level: .info, code: "APP")
        }
        observe(nc, NSApplication.didResignActiveNotification) { [weak self] _ in
            self?.add("app became inactive", level: .info, code: "APP")
        }
        observe(DistributedNotificationCenter.default(), Notification.Name("AppleInterfaceThemeChangedNotification")) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                self?.add("system appearance changed: " + UIRecorder.appearanceName(), level: .info, code: "SYS")
            }
        }
        let src = DispatchSource.makeMemoryPressureSource(eventMask: [.warning, .critical], queue: .main)
        src.setEventHandler { [weak self, weak src] in
            let critical = src?.data.contains(.critical) ?? false
            self?.add("memory pressure: " + (critical ? "critical" : "warning"), level: .warn, code: "W-MEMORY")
        }
        src.resume()
        memory = src
    }

    // MARK: stalls

    // Every 0.1 s a background timer asks the main thread to answer. If the answer is late
    // by more than 100 ms, the main thread was busy (the window would have felt stuck).
    private func startWatchdog() {
        let q = DispatchQueue(label: "recorder.watchdog", qos: .utility)
        let t = DispatchSource.makeTimerSource(queue: q)
        t.schedule(deadline: .now() + 0.2, repeating: 0.1)
        t.setEventHandler { [weak self] in
            guard let self = self else { return }
            self.lock.lock()
            if self.pinging { self.lock.unlock(); return }
            self.pinging = true
            self.lock.unlock()
            let sent = ProcessInfo.processInfo.systemUptime
            DispatchQueue.main.async {
                let late = ProcessInfo.processInfo.systemUptime - sent
                self.lock.lock()
                self.pinging = false
                self.lock.unlock()
                if late > 0.1 {
                    self.add("main thread busy for \(Int(late * 1000)) ms", level: .warn, code: "W-STALL")
                }
            }
        }
        t.resume()
        watchdog = t
    }

    // MARK: Final Cut panel

    // Every 2 s while recording: is the panel registered (and which version), and is its
    // process running. Only changes are logged.
    private func startPanelPolling() {
        pollPanel()
        let t = DispatchSource.makeTimerSource(queue: .main)
        t.schedule(deadline: .now() + 2, repeating: 2)
        t.setEventHandler { [weak self] in self?.pollPanel() }
        t.resume()
        panelTimer = t
    }

    private func pollPanel() {
        DispatchQueue.global(qos: .utility).async {
            let running = UIRecorder.panelRunning()
            DispatchQueue.main.async {
                ExtensionInstaller.registeredLine { line in
                    var reg = "registered: no"
                    if !line.isEmpty {
                        reg = "registered: yes"
                        if let a = line.firstIndex(of: "("), let b = line.firstIndex(of: ")"), a < b {
                            reg += " (version " + String(line[line.index(after: a)..<b]) + ")"
                        }
                    }
                    let state = reg + ", process " + (running ? "running" : "not running")
                    if state != self.lastPanelState {
                        let first = self.lastPanelState.isEmpty
                        self.lastPanelState = state
                        self.add("panel " + (first ? "state at start: " : "state changed: ") + state, level: .info, code: "PANEL")
                    }
                }
            }
        }
    }

    private static func panelRunning() -> Bool {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        task.arguments = ["-x", "ProjectArchiverPanel"]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = pipe
        do { try task.run() } catch { return false }
        _ = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        return task.terminationStatus == 0
    }

    // The panel's own lines from the macOS unified log for the recording window. This is
    // the same read as the Terminal command in the README. It runs once, after Stop.
    private func collectPanelLog() {
        collecting = true
        let from = startDate
        let to = stopDate ?? Date()
        DispatchQueue.global(qos: .utility).async {
            let f = DateFormatter()
            f.dateFormat = "yyyy-MM-dd HH:mm:ss"
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/log")
            task.arguments = [
                "show", "--info", "--debug", "--style", "compact",
                "--start", f.string(from: from), "--end", f.string(from: to.addingTimeInterval(1)),
                "--predicate",
                "process == \"ProjectArchiverPanel\" OR eventMessage CONTAINS \"ProjectArchiverPanel\" OR eventMessage CONTAINS \"local.projectarchiver.panel\""
            ]
            let pipe = Pipe()
            task.standardOutput = pipe
            task.standardError = pipe
            var result: [String] = []
            do {
                try task.run()
                // Stop it if it takes too long.
                DispatchQueue.global().asyncAfter(deadline: .now() + 25) {
                    if task.isRunning { task.terminate() }
                }
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                task.waitUntilExit()
                let text = String(data: data, encoding: .utf8) ?? ""
                let all = text.split(separator: "\n").map(String.init)
                    .filter { !$0.hasPrefix("Timestamp") && !$0.hasPrefix("Filtering the log") && !$0.isEmpty }
                result = all.suffix(200).map { UIRecorder.clean($0) }
                if all.count > 200 { result.insert("(\(all.count - 200) older lines left out)", at: 0) }
            } catch {
                result = ["could not read the macOS log: " + error.localizedDescription]
            }
            DispatchQueue.main.async {
                self.lock.lock()
                self.panelLog = result
                self.lock.unlock()
                self.collecting = false
            }
        }
    }

    // MARK: the report

    func reportText() -> String {
        lock.lock()
        let copy = lines
        let e = errors, w = warnings, s = stalls
        let panel = panelLog
        let stopped = stopDate
        lock.unlock()

        var out = "FCP Archiver UI recording\n"
        out += "Version " + UpdateChecker.currentVersion + "\n"
        out += "macOS " + ProcessInfo.processInfo.operatingSystemVersionString + "\n"
        out += "Graphics device: " + (MTLCreateSystemDefaultDevice()?.name ?? "unknown") + "\n"
        out += "Started: " + DateFormatter.localizedString(from: startDate, dateStyle: .short, timeStyle: .medium) + "\n"
        if let st = stopped {
            out += "Length: " + String(format: "%.1f", st.timeIntervalSince(startDate)) + " s\n"
        } else {
            out += "Still recording when copied\n"
        }
        out += "Note: settings show 1 for on and 0 for off. A stall line means the main thread answered late; the recorder itself adds a little load, so treat it as a hint.\n"
        out += "No file names, library names or full paths are recorded.\n\n"

        out += "== Settings when recording started ==\n"
        for k in startSnap.keys.sorted() { out += k + ": " + (startSnap[k] ?? "") + "\n" }

        out += "\n== Events ==\n"
        out += copy.isEmpty ? "(none)\n" : copy.joined(separator: "\n") + "\n"

        if !endSnap.isEmpty {
            out += "\n== Settings when recording stopped ==\n"
            for k in endSnap.keys.sorted() { out += k + ": " + (endSnap[k] ?? "") + "\n" }
            var changed: [String] = []
            var same: [String] = []
            for k in startSnap.keys.sorted() {
                let a = startSnap[k] ?? ""
                let b = endSnap[k] ?? ""
                if a == b { same.append(k) } else { changed.append(k + ": " + a + " -> " + b) }
            }
            out += "\n== Changed during recording ==\n"
            out += changed.isEmpty ? "(nothing)\n" : changed.joined(separator: "\n") + "\n"
            out += "\n== Unchanged ==\n"
            out += same.isEmpty ? "(nothing)\n" : same.joined(separator: ", ") + "\n"
        }

        out += "\n== Summary ==\n"
        out += "Errors: \(e)\nWarnings: \(w)\nMain-thread stalls: \(s)\n"

        out += "\n== Final Cut panel (macOS log for the panel process) ==\n"
        if collecting {
            out += "(still reading the log, copy again in a few seconds)\n"
        } else if panel.isEmpty {
            out += "(no panel lines in this period; Final Cut may not have opened the panel)\n"
        } else {
            out += panel.joined(separator: "\n") + "\n"
        }

        out += "\n== App log (last lines) ==\n"
        let applog = DiagLog.lines().suffix(200).map { UIRecorder.clean($0) }
        out += applog.isEmpty ? "(empty)\n" : applog.joined(separator: "\n") + "\n"
        return out
    }

    func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(reportText(), forType: .string)
    }

    // Saves a plain text file; the user picks the place in the system panel.
    func save() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType.plainText]
        panel.nameFieldStringValue = "ProjectArchiver-ui-log.txt"
        if panel.runModal() == .OK, let url = panel.url {
            try? reportText().write(to: url, atomically: true, encoding: .utf8)
        }
    }
}
