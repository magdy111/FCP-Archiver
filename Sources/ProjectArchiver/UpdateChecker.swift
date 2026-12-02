// Copyright © 2026 Magdy Matbooly

import SwiftUI
import AppKit

struct UpdateRelease {
    let version: String
    let notes: String
    let assetName: String
    let assetSize: Int64
    let assetAPIURL: String
}

enum UpdateState {
    case idle
    case checking
    case upToDate
    case found(UpdateRelease)
    case downloading
    case installing
    case failed(String)
}

// Checks the GitHub repo for a newer release, then downloads and installs it
// only when the user asks. Nothing is downloaded during a check, so data is
// only spent after the size is shown and accepted.
final class UpdateChecker: ObservableObject {
    static let owner = "magdy111"
    static let repo = "FCP-Archiver"
    static let bundleID = "local.projectarchiver"

    @Published var state: UpdateState = .idle

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.1"
    }

    // True when tag (like "0.4" or "v0.4") names a version newer than current.
    static func isNewer(_ tag: String, than current: String) -> Bool {
        func parts(_ v: String) -> [Int] {
            let cleaned = v.hasPrefix("v") ? String(v.dropFirst()) : v
            return cleaned.split(separator: ".").map { Int($0) ?? 0 }
        }
        let a = parts(tag), b = parts(current)
        for i in 0..<max(a.count, b.count) {
            let x = i < a.count ? a[i] : 0
            let y = i < b.count ? b[i] : 0
            if x != y { return x > y }
        }
        return false
    }

    func reset() {
        state = .idle
    }

    private static func request(_ url: URL, accept: String) -> URLRequest {
        var req = URLRequest(url: url)
        req.setValue(accept, forHTTPHeaderField: "Accept")
        req.setValue("ProjectArchiver", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 30
        return req
    }

    func check() {
        state = .checking
        let url = URL(string: "https://api.github.com/repos/\(UpdateChecker.owner)/\(UpdateChecker.repo)/releases/latest")!
        let req = UpdateChecker.request(url, accept: "application/vnd.github+json")
        URLSession.shared.dataTask(with: req) { data, response, error in
            DispatchQueue.main.async {
                if error != nil {
                    self.state = .failed(tr("updFailed"))
                    return
                }
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                if code == 404 {
                    // No release published yet.
                    self.state = .upToDate
                    return
                }
                guard code == 200, let data = data,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let tag = json["tag_name"] as? String else {
                    self.state = .failed(tr("updFailed"))
                    return
                }
                let current = UpdateChecker.currentVersion
                guard UpdateChecker.isNewer(tag, than: current) else {
                    self.state = .upToDate
                    return
                }
                let notes = (json["body"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let assets = json["assets"] as? [[String: Any]] ?? []
                // The built app is "ProjectArchiver-<version>.zip"; the source zip has "Xcode" in its name.
                let zips = assets.filter { ($0["name"] as? String ?? "").hasSuffix(".zip") }
                guard let asset = zips.first(where: { !(($0["name"] as? String ?? "").contains("Xcode")) }) ?? zips.first ?? assets.first,
                      let assetName = asset["name"] as? String,
                      let assetURL = asset["url"] as? String else {
                    self.state = .failed(tr("updFailed"))
                    return
                }
                let size = asset["size"] as? Int64 ?? (asset["size"] as? Int).map { Int64($0) } ?? 0
                let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
                self.state = .found(UpdateRelease(version: version, notes: notes,
                                                  assetName: assetName, assetSize: size,
                                                  assetAPIURL: assetURL))
            }
        }.resume()
    }

    func downloadAndInstall(_ release: UpdateRelease) {
        guard let url = URL(string: release.assetAPIURL) else {
            state = .failed(tr("updFailed"))
            return
        }
        state = .downloading
        let req = UpdateChecker.request(url, accept: "application/octet-stream")
        URLSession.shared.dataTask(with: req) { data, response, error in
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard error == nil, code == 200, let data = data else {
                DispatchQueue.main.async { self.state = .failed(tr("updFailed")) }
                return
            }
            let zipPath = NSTemporaryDirectory() + "ProjectArchiver-update.zip"
            do {
                try data.write(to: URL(fileURLWithPath: zipPath), options: .atomic)
            } catch {
                DispatchQueue.main.async { self.state = .failed(tr("updInstallFail")) }
                return
            }
            self.install(zipPath: zipPath)
        }.resume()
    }

    // Replaces the running app with the downloaded one. Only runs when the app
    // is inside /Applications and that folder is writable; the old copy goes to
    // the Trash, exactly like install_app.sh does. No admin rights, no sudo.
    private func install(zipPath: String) {
        state = .installing
        DispatchQueue.global(qos: .userInitiated).async {
            let fm = FileManager.default
            let dir = NSTemporaryDirectory() + "ProjectArchiver-update"
            try? fm.removeItem(atPath: dir)
            do { try fm.createDirectory(atPath: dir, withIntermediateDirectories: true) } catch {
                DispatchQueue.main.async { self.state = .failed(tr("updInstallFail")) }
                return
            }
            let unzip = Process()
            unzip.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
            unzip.arguments = ["-xk", zipPath, dir]
            do { try unzip.run() } catch {
                DispatchQueue.main.async { self.state = .failed(tr("updInstallFail")) }
                return
            }
            unzip.waitUntilExit()
            guard unzip.terminationStatus == 0 else {
                DispatchQueue.main.async { self.state = .failed(tr("updBadZip")) }
                return
            }
            // Find the .app inside the unzipped folder (root or one level down).
            var foundApp: String?
            if let entries = try? fm.contentsOfDirectory(atPath: dir) {
                for entry in entries where entry.hasSuffix(".app") {
                    foundApp = dir + "/" + entry
                }
                if foundApp == nil {
                    for entry in entries {
                        let sub = dir + "/" + entry
                        var isDir: ObjCBool = false
                        if fm.fileExists(atPath: sub, isDirectory: &isDir), isDir.boolValue,
                           let subs = try? fm.contentsOfDirectory(atPath: sub) {
                            for s in subs where s.hasSuffix(".app") {
                                foundApp = sub + "/" + s
                            }
                        }
                    }
                }
            }
            guard let newApp = foundApp,
                  let newBundle = Bundle(path: newApp),
                  (newBundle.object(forInfoDictionaryKey: "CFBundleIdentifier") as? String) == UpdateChecker.bundleID else {
                DispatchQueue.main.async { self.state = .failed(tr("updBadZip")) }
                return
            }
            let currentApp = Bundle.main.bundleURL.path
            guard currentApp.hasPrefix("/Applications/"),
                  fm.isWritableFile(atPath: "/Applications") else {
                DispatchQueue.main.async { self.state = .failed(tr("updNotAppFolder")) }
                return
            }
            // A tiny helper finishes the swap after this app quits.
            let pid = ProcessInfo.processInfo.processIdentifier
            let script = """
            #!/bin/bash
            while kill -0 \(pid) 2>/dev/null; do sleep 0.3; done
            sleep 1
            OLDVER=$(/usr/bin/defaults read "\(currentApp)/Contents/Info" CFBundleShortVersionString 2>/dev/null || echo old)
            /bin/mv "\(currentApp)" "$HOME/.Trash/ProjectArchiver-$OLDVER-$(date +%H%M%S).app" 2>/dev/null
            /usr/bin/ditto "\(newApp)" "\(currentApp)" && /usr/bin/open "\(currentApp)"
            """
            let scriptPath = NSTemporaryDirectory() + "pa-update.sh"
            do {
                try script.write(toFile: scriptPath, atomically: true, encoding: .utf8)
                try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptPath)
            } catch {
                DispatchQueue.main.async { self.state = .failed(tr("updInstallFail")) }
                return
            }
            let helper = Process()
            helper.executableURL = URL(fileURLWithPath: "/bin/bash")
            helper.arguments = [scriptPath]
            do { try helper.run() } catch {
                DispatchQueue.main.async { self.state = .failed(tr("updInstallFail")) }
                return
            }
            DispatchQueue.main.async {
                NSApp.terminate(nil)
            }
        }
    }
}
