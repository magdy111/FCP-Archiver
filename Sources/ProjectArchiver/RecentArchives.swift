// Copyright © 2026 Magdy Matbooly

import Foundation
import Combine

struct RecentItem: Codable, Identifiable, Equatable {
    var path: String
    var name: String
    var date: Date
    var sizeKB: Int64
    var fcp: String
    var verifiedOK: Bool
    var badFiles: Int
    var id: String { path }
}

// The list behind the "Recent archives" tab. Stored in the app's own settings, nothing else.
final class RecentArchives: ObservableObject {
    static let shared = RecentArchives()
    private let key = "recentArchives"
    @Published var items: [RecentItem] = []

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let list = try? JSONDecoder().decode([RecentItem].self, from: data) {
            items = list
        }
    }

    func add(_ item: RecentItem) {
        items.removeAll { $0.path == item.path }
        items.insert(item, at: 0)
        if items.count > 30 { items = Array(items.prefix(30)) }
        save()
    }

    // Forget one entry. The archive on disk is not touched.
    func remove(_ item: RecentItem) {
        items.removeAll { $0.path == item.path }
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
        writeFile()
    }

    // A small text copy for the Final Cut panel (it runs in a sandbox and cannot read our settings).
    // One line per archive: path, name, date as seconds since 1970, size in KB, Final Cut version.
    func writeFile() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let folder = home.appendingPathComponent("Library/Application Support/Project Archiver")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let lines = items.prefix(20).map { item in
            [item.path, item.name, String(Int(item.date.timeIntervalSince1970)),
             String(item.sizeKB), item.fcp].joined(separator: "\t")
        }
        let text = lines.joined(separator: "\n") + "\n"
        try? text.write(to: folder.appendingPathComponent("recent-archives.txt"), atomically: true, encoding: .utf8)
    }
}
