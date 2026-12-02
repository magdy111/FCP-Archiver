// Copyright © 2026 Magdy Matbooly

import Foundation
import Combine

// Read-only pre-archive check. Runs the engine with --dry-run, which copies nothing,
// and reads the PRE_ lines it prints: expected size, free space and missing media.
final class Preflight: ObservableObject {
    @Published var busy = false
    @Published var ready = false
    @Published var sizeKB: Int64 = 0
    @Published var freeKB: Int64 = 0
    @Published var missing = 0
    @Published var missingNames: [String] = []

    private var token = 0

    var notEnoughSpace: Bool { ready && freeKB > 0 && sizeKB > freeKB }

    func reset() {
        token += 1
        busy = false
        ready = false
    }

    func run(library: String, dest: String, deep: Bool, fonts: Bool, templates: Bool, usedOnly: Bool) {
        guard !library.isEmpty, !dest.isEmpty, let script = Engine.scriptURL() else { reset(); return }
        token += 1
        let mine = token
        busy = true
        ready = false

        var args = [script.path, "--library", library, "--dest", dest, "--dry-run", "--lang", "en"]
        if deep { args.append("--deep") }
        if !fonts { args.append("--skip-fonts") }
        if !templates { args.append("--skip-templates") }
        if usedOnly { args.append("--used-only") }
        let progress = FileManager.default.temporaryDirectory
            .appendingPathComponent("pa-pre-\(UUID().uuidString).txt").path
        args.append(contentsOf: ["--progress-file", progress])

        DispatchQueue.global(qos: .utility).async {
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/bin/bash")
            task.arguments = args
            var env = ProcessInfo.processInfo.environment
            env["PATH"] = "/usr/bin:/bin:/usr/sbin:/sbin"
            task.environment = env
            let pipe = Pipe()
            task.standardOutput = pipe
            task.standardError = pipe
            var text = ""
            do {
                try task.run()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                task.waitUntilExit()
                text = String(data: data, encoding: .utf8) ?? ""
            } catch {
                text = ""
            }
            try? FileManager.default.removeItem(atPath: progress)

            var size: Int64 = 0
            var free: Int64 = 0
            var miss = 0
            var names: [String] = []
            var finished = false
            for line in text.split(separator: "\n") {
                let s = String(line)
                if s.hasPrefix("PRE_SIZE_KB=") { size = Int64(s.dropFirst(12)) ?? 0 }
                else if s.hasPrefix("PRE_FREE_KB=") { free = Int64(s.dropFirst(12)) ?? 0 }
                else if s.hasPrefix("PRE_MISSING=") { miss = Int(s.dropFirst(12)) ?? 0 }
                else if s.hasPrefix("PRE_MISSING_ITEM=") { names.append(String(s.dropFirst(17))) }
                else if s.hasPrefix("PRE_DONE=") { finished = true }
            }
            DispatchQueue.main.async {
                guard self.token == mine else { return }
                self.busy = false
                self.ready = finished
                self.sizeKB = size
                self.freeKB = free
                self.missing = miss
                self.missingNames = names
            }
        }
    }

    static func format(kb: Int64) -> String {
        let gb = Double(kb) / 1_048_576.0
        if gb >= 1 { return String(format: "%.1f GB", gb) }
        return String(format: "%.0f MB", Double(kb) / 1024.0)
    }
}
