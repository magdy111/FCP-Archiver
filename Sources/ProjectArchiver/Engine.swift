// Copyright © 2026 Magdy Matbooly

import Foundation
import Combine
import AppKit

enum EngineState: String {
    case idle
    case running
    case done
    case failed
}

struct ArchiveConfig {
    var library: String
    var dest: String
    var note: String
    var lang: String
    var deep: Bool
    var encrypt: Bool
    var password: String
    var includeFonts: Bool
    var includeTemplates: Bool
    var usedOnly: Bool
    var packOne: Bool
    // store, balanced or smallest. The last two pack the archive into one .dmg and compress it.
    var compress: String = "store"
    var dryRun: Bool
    var resume: String = ""
    var name: String = ""
}

// Runs the bundled bash engine and follows its progress file and log.
final class EngineLive: ObservableObject {
    @Published var done: Int = 0
    @Published var total: Int = 0
    @Published var fullLog: String = ""
    @Published var etaSeconds: Int? = nil
    @Published var stage: String = ""
}

final class Engine: ObservableObject {
    @Published var state: EngineState = .idle
    // Fast-changing values live in their own object so only the views that show them redraw.
    let live = EngineLive()
    var done: Int { get { live.done } set { if live.done != newValue { live.done = newValue } } }
    var total: Int { get { live.total } set { if live.total != newValue { live.total = newValue } } }
    var logTail: String = ""
    @Published var hasLog: Bool = false
    var fullLog: String {
        get { live.fullLog }
        set {
            if live.fullLog != newValue { live.fullLog = newValue }
            let h = !newValue.isEmpty
            if h != hasLog { hasLog = h }
        }
    }
    @Published var outPath: String? = nil
    @Published var lastMessage: String? = nil
    @Published var wasDryRun: Bool = false
    @Published var hadWarnings: Bool = false
    @Published var verifyChecked: Int? = nil
    @Published var verifyBad: Int = 0
    var etaSeconds: Int? { get { live.etaSeconds } set { if live.etaSeconds != newValue { live.etaSeconds = newValue } } }
    @Published var partialPath: String? = nil
    // Current engine stage from the STAGE= lines in the log: precheck, copy, extras, verify, report, pack. Empty when unknown.
    var stage: String { get { live.stage } set { if live.stage != newValue { live.stage = newValue } } }
    private var startedAt: Date? = nil

    private var process: Process?
    private var cancelled = false
    private var timer: Timer?
    private var lastStatusKey = ""
    private var lastLogSig = ""
    private var lastStatusMessage = ""
    private var logURL: URL?
    private var progressURL: URL?

    var running: Bool { state == .running }

    var fraction: Double {
        if state == .done { return 1.0 }
        guard total > 0 else { return 0.0 }
        let value = Double(done) / Double(total)
        return min(1.0, max(0.0, value))
    }

    static func scriptURL() -> URL? {
        return Bundle.main.url(forResource: "archive", withExtension: "sh")
    }

    func start(_ config: ArchiveConfig) {
        guard state != .running else { return }
        guard let script = Engine.scriptURL() else {
            state = .failed
            lastMessage = tr("engineMissing")
            return
        }

        let folder = FileManager.default.temporaryDirectory
        let stamp = UUID().uuidString
        let log = folder.appendingPathComponent("pa-log-\(stamp).txt")
        let progress = folder.appendingPathComponent("pa-progress-\(stamp).txt")
        _ = FileManager.default.createFile(atPath: log.path, contents: nil)
        _ = FileManager.default.createFile(atPath: progress.path, contents: Data())
        logURL = log
        progressURL = progress

        var arguments = ["--library", config.library,
                         "--dest", config.dest,
                         "--lang", config.lang,
                         "--progress-file", progress.path]
        if !config.note.isEmpty { arguments.append(contentsOf: ["--note", config.note]) }
        if !config.name.isEmpty { arguments.append(contentsOf: ["--name", config.name]) }
        if config.dryRun { arguments.append("--dry-run") }
        if config.deep { arguments.append("--deep") }
        if config.encrypt && !config.dryRun { arguments.append("--encrypt") }
        if config.packOne && !config.dryRun { arguments.append("--pack") }
        arguments.append(contentsOf: ["--compress", config.compress])
        if !config.includeFonts { arguments.append("--skip-fonts") }
        if !config.includeTemplates { arguments.append("--skip-templates") }
        if config.usedOnly { arguments.append("--used-only") }
        if !config.resume.isEmpty { arguments.append(contentsOf: ["--resume", config.resume]) }

        let needsPassword = config.encrypt && !config.dryRun
        launch(script: script, arguments: arguments, password: needsPassword ? config.password : nil,
               log: log, dryRun: config.dryRun)
    }

    // Unpack an archive image made by this app into a normal folder. Copy-only.
    // policy: keep-both puts the archive in a folder of its own, replace writes into the folder
    // that is already there (the app asks first when something differs).
    func startUnpack(image: String, to folder: String, password: String, lang: String, policy: String = "keep-both") {
        guard state != .running else { return }
        guard let script = Engine.scriptURL() else {
            state = .failed
            lastMessage = tr("engineMissing")
            return
        }
        let temp = FileManager.default.temporaryDirectory
        let stamp = UUID().uuidString
        let log = temp.appendingPathComponent("pa-log-\(stamp).txt")
        let progress = temp.appendingPathComponent("pa-progress-\(stamp).txt")
        _ = FileManager.default.createFile(atPath: log.path, contents: nil)
        _ = FileManager.default.createFile(atPath: progress.path, contents: Data())
        logURL = log
        progressURL = progress
        let arguments = ["--unpack", image, "--to", folder, "--lang", lang, "--progress-file", progress.path,
                         "--on-conflict", policy]
        launch(script: script, arguments: arguments, password: password.isEmpty ? nil : password,
               log: log, dryRun: false)
    }

    // What an unpack would touch, read before anything is written: where it would go and which
    // files already there differ from the archive. The engine attaches the image, looks, and detaches.
    struct UnpackCheck: Identifiable {
        var target: String = ""
        var conflicts: [String] = []
        var needKB: Int = 0
        var freeKB: Int = 0
        var error: String = ""
        var ok: Bool { error.isEmpty }
        var id: String { target + "|" + String(conflicts.count) + "|" + error }
    }

    func checkUnpack(image: String, to folder: String, password: String, lang: String,
                     completion: @escaping (UnpackCheck) -> Void) {
        guard let script = Engine.scriptURL() else {
            completion(UnpackCheck(error: tr("engineMissing")))
            return
        }
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = "/usr/bin:/bin:/usr/sbin:/sbin"
        if !password.isEmpty { environment["PA_PASSWORD"] = password }
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/bash")
        task.arguments = [script.path, "--unpack-check", image, "--to", folder, "--lang", lang]
        task.environment = environment
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = pipe
        DispatchQueue.global(qos: .userInitiated).async {
            var result = UnpackCheck()
            do {
                try task.run()
            } catch {
                result.error = error.localizedDescription
                DispatchQueue.main.async { completion(result) }
                return
            }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            task.waitUntilExit()
            let text = String(data: data, encoding: .utf8) ?? ""
            for line in text.split(separator: "\n") {
                let s = String(line)
                if s.hasPrefix("UNPACK_TARGET=") {
                    result.target = String(s.dropFirst("UNPACK_TARGET=".count))
                } else if s.hasPrefix("CONFLICT=") {
                    result.conflicts.append(String(s.dropFirst("CONFLICT=".count)))
                } else if s.hasPrefix("NEED_KB=") {
                    result.needKB = Int(s.dropFirst("NEED_KB=".count)) ?? 0
                } else if s.hasPrefix("FREE_KB=") {
                    result.freeKB = Int(s.dropFirst("FREE_KB=".count)) ?? 0
                } else if s.hasPrefix("CHECK_ERROR=") {
                    result.error = String(s.dropFirst("CHECK_ERROR=".count))
                }
            }
            if task.terminationStatus != 0 && result.error.isEmpty { result.error = tr("unpackCheckFailed") }
            DispatchQueue.main.async { completion(result) }
        }
    }

    private func launch(script: URL, arguments: [String], password: String?, log: URL, dryRun: Bool) {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/bash")
        task.arguments = [script.path] + arguments

        stage = ""
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = "/usr/bin:/bin:/usr/sbin:/sbin"
        if let password = password {
            environment["PA_PASSWORD"] = password
        }
        task.environment = environment

        if let handle = try? FileHandle(forWritingTo: log) {
            task.standardOutput = handle
            task.standardError = handle
        }

        task.terminationHandler = { [weak self] finished in
            let status = finished.terminationStatus
            DispatchQueue.main.async {
                self?.finish(code: status)
            }
        }

        done = 0
        total = 0
        outPath = nil
        lastMessage = nil
        fullLog = ""
        logTail = ""
        lastLogSig = ""
        lastStatusMessage = ""
        wasDryRun = dryRun
        hadWarnings = false
        verifyChecked = nil
        partialPath = nil
        verifyBad = 0
        state = .running
        MenuState.shared.running = true
        startedAt = Date()
        etaSeconds = nil
        MenuState.shared.done = 0
        MenuState.shared.total = 0
        Shared.isRunning = true

        do {
            try task.run()
            process = task
            startTimer()
        } catch {
            state = .failed
            Shared.isRunning = false
            lastMessage = error.localizedDescription
        }
    }

    private func startTimer() {
        timer?.invalidate()
        let ticker = Timer(timeInterval: 0.6, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        RunLoop.main.add(ticker, forMode: .common)
        timer = ticker
    }

    // The newest engine log from this boot (logs live in the temp folder). Used by
    // Report a problem so the email can include the recent errors.
    static func latestLogURL() -> URL? {
        let temp = FileManager.default.temporaryDirectory
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: temp.path) else { return nil }
        var best: URL? = nil
        var bestDate = Date.distantPast
        for name in names where name.hasPrefix("pa-log-") && name.hasSuffix(".txt") {
            let url = temp.appendingPathComponent(name)
            let date = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date ?? .distantPast
            if date > bestDate {
                bestDate = date
                best = url
            }
        }
        return best
    }

    // Small text file the Final Cut panel reads to show progress. Safe to ignore if missing.
    static var currentETA = 0

    static func writeStatus(state: String, done: Int, total: Int, message: String) {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let folder = home.appendingPathComponent("Library/Application Support/Project Archiver")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let oneLine = message.replacingOccurrences(of: "\n", with: " ")
        let text = "state=\(state)\ndone=\(done)\ntotal=\(total)\neta=\(Engine.currentETA)\nlang=\(Strings.current())\nmessage=\(oneLine)\n"
        try? text.write(to: folder.appendingPathComponent("extension-status.txt"), atomically: true, encoding: .utf8)
    }

    // Writes only the language into the status file the Final Cut panel reads,
    // keeping every other line. The panel re-reads that file every second, so
    // changing the app language switches the panel's text within a moment.
    static func syncLanguage() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let folder = home.appendingPathComponent("Library/Application Support/Project Archiver")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("extension-status.txt")
        var lines: [String] = []
        if let text = try? String(contentsOf: url, encoding: .utf8) {
            lines = text.split(separator: "\n", omittingEmptySubsequences: true).map { String($0) }
        }
        lines.removeAll { $0.hasPrefix("lang=") }
        if !lines.contains(where: { $0.hasPrefix("state=") }) { lines.insert("state=idle", at: 0) }
        lines.append("lang=\(Strings.current())")
        try? (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    private func refresh() {
        if let progress = progressURL,
           let text = try? String(contentsOf: progress, encoding: .utf8) {
            let parts = text.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: " ")
            if parts.count == 2, let a = Int(parts[0]), let b = Int(parts[1]) {
                if done != a { done = a }
                if total != b { total = b }
                if MenuState.shared.done != a { MenuState.shared.done = a }
                if MenuState.shared.total != b { MenuState.shared.total = b }
                if let began = startedAt, a > 0, b > a {
                    let elapsed = Date().timeIntervalSince(began)
                    if elapsed >= 8 {
                        let eta = Int(elapsed / Double(a) * Double(b - a))
                        if etaSeconds != eta { etaSeconds = eta }
                    }
                }
            }
        }
        var statusMessage = lastStatusMessage
        if let log = logURL {
            // Read the log only when the file changed (size or modified time).
            let attrs = try? FileManager.default.attributesOfItem(atPath: log.path)
            let sig = "\((attrs?[.size] as? NSNumber)?.intValue ?? -1)|\((attrs?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0)"
            if sig != lastLogSig {
                lastLogSig = sig
                let text = Engine.tail(log, bytes: 200_000)
                // Publish only when the text changed: a Published value announces every assignment.
                if fullLog != text { fullLog = text }
                let tail = Engine.lastLines(text, 6)
                if logTail != tail { logTail = tail }
                statusMessage = Engine.meaningfulLines(text).last.map { EngineText.localize($0) } ?? ""
                lastStatusMessage = statusMessage
                var newStage = ""
                if text.hasPrefix("STAGE=") || text.range(of: "\nSTAGE=", options: .backwards) != nil {
                    let r = text.range(of: "\nSTAGE=", options: .backwards)
                    let from = r?.upperBound ?? text.index(text.startIndex, offsetBy: 6)
                    let rest = text[from...]
                    let end = rest.firstIndex(of: "\n") ?? rest.endIndex
                    newStage = String(rest[..<end]).trimmingCharacters(in: .whitespaces)
                }
                if stage != newStage { stage = newStage }
                if partialPath == nil && !wasDryRun, let pr = text.range(of: "OUT_PARTIAL=") {
                    let rest = text[pr.upperBound...]
                    let end = rest.firstIndex(of: "\n") ?? rest.endIndex
                    partialPath = String(rest[..<end])
                }
            }
        }
        Engine.currentETA = etaSeconds ?? 0
        // The panel file is rewritten only when something in it changed.
        let key = "\(done)|\(total)|\(Engine.currentETA)|\(statusMessage)"
        if key != lastStatusKey {
            lastStatusKey = key
            Engine.writeStatus(state: "running", done: done, total: total, message: statusMessage)
        }
    }

    // Stops a running copy or unpack. Copy-only: files already copied stay where they are.
    func cancel() {
        guard running, let task = process else { return }
        cancelled = true
        let pid = task.processIdentifier
        let kill = Process()
        kill.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
        kill.arguments = ["-TERM", "-P", String(pid)]
        try? kill.run()
        kill.waitUntilExit()
        task.terminate()
    }

    private func finish(code: Int32) {
        timer?.invalidate()
        timer = nil
        refresh()
        Shared.isRunning = false
        MenuState.shared.running = false
        etaSeconds = nil
        process = nil
        if let log = logURL {
            let all = Engine.tail(log, bytes: 400_000)
            fullLog = all
            for line in all.split(separator: "\n").reversed() where line.hasPrefix("OUT_PATH=") {
                outPath = String(line.dropFirst("OUT_PATH=".count))
                break
            }
            for line in all.split(separator: "\n").reversed() where line.hasPrefix("VERIFY_CHECKED=") {
                let parts = line.split(separator: " ")
                if parts.count == 2 {
                    verifyChecked = Int(parts[0].dropFirst("VERIFY_CHECKED=".count))
                    verifyBad = Int(parts[1].dropFirst("VERIFY_BAD=".count)) ?? 0
                }
                break
            }
            lastMessage = Engine.lastMeaningful(all)
        }
        // Exit code 4 means the copy finished but the size check found differences.
        hadWarnings = (code == 4)
        let wasCancelled = cancelled
        cancelled = false
        if wasCancelled {
            state = .failed
            lastMessage = tr("cancelledMsg")
        } else if code == 0 || code == 4 {
            state = .done
        } else {
            state = .failed
        }
        if state == .done && !wasDryRun { done = max(done, total) }
        if state == .done && !wasDryRun, let out = outPath { MenuState.shared.setLast(out) }
        Engine.currentETA = 0
        Engine.writeStatus(state: state == .done ? "done" : "failed", done: done, total: total,
                           message: wasCancelled ? tr("cancelledMsg") : (lastMessage.map { EngineText.localizeBlock($0) } ?? ""))
        if !wasDryRun && !wasCancelled {
            if state == .done {
                Notifier.post(title: tr(hadWarnings ? "finishedWarn" : "finished"),
                              body: outPath.map { URL(fileURLWithPath: $0).lastPathComponent } ?? "")
            } else {
                Notifier.post(title: tr("failed"), body: lastMessage.map { EngineText.localizeBlock($0) } ?? "")
            }
        }
    }

    // MARK: helpers

    static func tail(_ url: URL, bytes: Int) -> String {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return "" }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        let start = size > UInt64(bytes) ? size - UInt64(bytes) : 0
        try? handle.seek(toOffset: start)
        let data = handle.readDataToEndOfFile()
        guard !data.isEmpty else { return "" }
        var text = String(data: data, encoding: .utf8) ?? ""
        if start > 0, let newline = text.firstIndex(of: "\n") {
            text = String(text[text.index(after: newline)...])
        }
        return text
    }

    static func lastLines(_ text: String, _ count: Int) -> String {
        let lines = text.split(separator: "\n").map { String($0) }
        return lines.suffix(count).joined(separator: "\n")
    }

    // Log lines worth showing as status: no machine lines (KEY=value) and no tool noise.
    static func meaningfulLines(_ text: String) -> [String] {
        let skip = ["OUT_PATH=", "sending ", "sent ", "total size", "building ", "created ", "Cleaning up"]
        return text.split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { line in
                guard !line.isEmpty else { return false }
                if line.range(of: "^[A-Z0-9_]+=", options: .regularExpression) != nil { return false }
                return !skip.contains(where: { line.hasPrefix($0) })
            }
    }

    static func lastMeaningful(_ text: String) -> String? {
        let lines = meaningfulLines(text)
        guard !lines.isEmpty else { return nil }
        return lines.suffix(3).joined(separator: " · ")
    }

    // The archive folder keeps the library in Library/. Look there first, then a couple of levels down.
    static func findLibrary(in outPath: String) -> URL? {
        let root = URL(fileURLWithPath: outPath)
        let fm = FileManager.default
        let library = root.appendingPathComponent("Library")
        if let items = try? fm.contentsOfDirectory(at: library, includingPropertiesForKeys: nil),
           let hit = items.first(where: { $0.pathExtension == "fcpbundle" }) { return hit }
        guard let walker = fm.enumerator(at: root, includingPropertiesForKeys: nil,
                                         options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return nil }
        for case let url as URL in walker {
            if url.pathExtension == "fcpbundle" { return url }
            if walker.level > 3 { walker.skipDescendants() }
        }
        return nil
    }

    static func etaText(_ seconds: Int) -> String {
        if seconds < 60 { return tr("etaLessMin") }
        let minutes = (seconds + 30) / 60
        if minutes < 60 { return String(format: tr("etaMin"), minutes) }
        return String(format: tr("etaHourMin"), minutes / 60, minutes % 60)
    }

    static func openInFinalCut(_ outPath: String, app: String? = nil) {
        guard let bundle = findLibrary(in: outPath) else { return }
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        task.arguments = ["-a", app ?? "Final Cut Pro", bundle.path]
        try? task.run()
    }

    static func reveal(_ path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }
}
