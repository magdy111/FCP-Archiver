// Copyright © 2026 Magdy Matbooly

import Foundation

struct FCPApp: Identifiable, Hashable {
    var path: String
    var name: String
    var version: String
    var id: String { path }
    var label: String { name + " " + version }
}

// Finds the Final Cut Pro apps installed on this Mac and reads the version an archive was made with.
enum FinalCutApps {
    static func installed() -> [FCPApp] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        var found: [FCPApp] = []
        for folder in ["/Applications", home + "/Applications"] {
            guard let items = try? fm.contentsOfDirectory(atPath: folder) else { continue }
            for item in items {
                var candidates: [String] = []
                if item.hasSuffix(".app") && item.hasPrefix("Final Cut") {
                    candidates.append(folder + "/" + item)
                } else if !item.hasSuffix(".app"), item.hasPrefix("Final Cut") {
                    // A folder such as /Applications/Final Cut Pro 10.6 holding the app.
                    if let inner = try? fm.contentsOfDirectory(atPath: folder + "/" + item) {
                        for sub in inner where sub.hasSuffix(".app") && sub.hasPrefix("Final Cut") {
                            candidates.append(folder + "/" + item + "/" + sub)
                        }
                    }
                }
                for path in candidates {
                    guard let info = NSDictionary(contentsOfFile: path + "/Contents/Info.plist") else { continue }
                    let id = (info["CFBundleIdentifier"] as? String) ?? ""
                    guard id.hasPrefix("com.apple.FinalCut") else { continue }
                    let version = (info["CFBundleShortVersionString"] as? String) ?? "?"
                    let name = ((path as NSString).lastPathComponent as NSString).deletingPathExtension
                    found.append(FCPApp(path: path, name: name, version: version))
                }
            }
        }
        return found.sorted { compare($0.version, $1.version) > 0 }
    }

    // Version of Final Cut Pro the archive was made with, from its notes or manifest.
    static func archiveVersion(outFolder: String) -> String? {
        for file in ["ARCHIVE_NOTES.txt", "manifest.txt"] {
            let path = outFolder + "/Documents/" + file
            guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { continue }
            for line in text.split(separator: "\n") {
                let prefix = "Final Cut Pro version:"
                if line.hasPrefix(prefix) {
                    let value = line.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
                    if !value.isEmpty && value != "unknown" { return value }
                }
            }
        }
        return nil
    }

    // Numeric compare of versions like 10.6.2 and 11.0. Returns -1, 0 or 1.
    static func compare(_ a: String, _ b: String) -> Int {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }
        let y = b.split(separator: ".").map { Int($0) ?? 0 }
        let n = max(x.count, y.count)
        for i in 0..<n {
            let p = i < x.count ? x[i] : 0
            let q = i < y.count ? y[i] : 0
            if p != q { return p < q ? -1 : 1 }
        }
        return 0
    }

    // The panel reads this list (it runs in a sandbox): one line per app, path, version, name.
    static func writeList() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let folder = home.appendingPathComponent("Library/Application Support/Project Archiver")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let text = installed().map { $0.path + "\t" + $0.version + "\t" + $0.name }.joined(separator: "\n") + "\n"
        try? text.write(to: folder.appendingPathComponent("fcp-apps.txt"), atomically: true, encoding: .utf8)
    }
}
