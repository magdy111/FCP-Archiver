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
    case downloaded(UpdateRelease, String)   // zip is on disk, waiting for the user to install
    case installing
    case failed(String)
}

// Checks the public GitHub repo for a newer release, then downloads and
// installs it only when the user asks. Nothing is downloaded during a check, so
// data is only spent after the size is shown and accepted.
final class UpdateChecker: ObservableObject {
    static let owner = "magdy111"
    static let repo = "FCP-Archiver"
    static let bundleID = "local.projectarchiver"
    // One shared checker, so the app can check at launch and the badge and Settings agree.
    static let shared = UpdateChecker()

    @Published var state: UpdateState = .idle

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.1"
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
        req.setValue("FCP-Archiver", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 30
        return req
    }

    // silent: a background check. It shows no "checking" state and no error when offline,
    // and it sends the saved ETag so "nothing new" comes back as a tiny 304 answer.
    func check(silent: Bool = false) {
        if !silent { state = .checking }
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "updLastCheck")
        let setState: (UpdateState) -> Void = { s in
            if silent, case .failed = s { return }
            self.state = s
        }
        let url = URL(string: "https://api.github.com/repos/\(UpdateChecker.owner)/\(UpdateChecker.repo)/releases/latest")!
        var req = UpdateChecker.request(url, accept: "application/vnd.github+json")
        let curVer = UpdateChecker.currentVersion
        if silent, let saved = UserDefaults.standard.string(forKey: "updETag"), saved.hasPrefix(curVer + "|") {
            req.setValue(String(saved.dropFirst(curVer.count + 1)), forHTTPHeaderField: "If-None-Match")
        }
        URLSession.shared.dataTask(with: req) { data, response, error in
            DispatchQueue.main.async {
                if error != nil {
                    setState(.failed(tr("updFailed")))
                    return
                }
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                if code == 304 { setState(.upToDate); return }
                if code == 404 {
                    // No release published yet.
                    setState(.upToDate)
                    return
                }
                guard code == 200, let data = data,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let tag = json["tag_name"] as? String else {
                    setState(.failed(tr("updFailed")))
                    return
                }
                let current = UpdateChecker.currentVersion
                guard UpdateChecker.isNewer(tag, than: current) else {
                    if let etag = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "ETag") {
                        UserDefaults.standard.set(current + "|" + etag, forKey: "updETag")
                    }
                    setState(.upToDate)
                    return
                }
                UserDefaults.standard.removeObject(forKey: "updETag")
                let notes = (json["body"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let assets = json["assets"] as? [[String: Any]] ?? []
                // The built app is "FCP-Archiver-<version>.zip"; the DMG is for installing by hand.
                let zips = assets.filter { ($0["name"] as? String ?? "").hasSuffix(".zip") }
                guard let asset = zips.first ?? assets.first,
                      let assetName = asset["name"] as? String,
                      let assetURL = asset["url"] as? String else {
                    setState(.failed(tr("updFailed")))
                    return
                }
                let size = asset["size"] as? Int64 ?? (asset["size"] as? Int).map { Int64($0) } ?? 0
                let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
                let release = UpdateRelease(version: version, notes: notes,
                                            assetName: assetName, assetSize: size,
                                            assetAPIURL: assetURL)
                setState(.found(release))
                // Download on its own when the user left that on (the check was their own click).
                let auto = (UserDefaults.standard.object(forKey: "updAutoDownload") as? Bool) ?? true
                if auto { self.download(release) }
            }
        }.resume()
    }

    // Background check: at launch and when the app comes forward, at most about once a day.
    func autoCheckIfDue() {
        let on = (UserDefaults.standard.object(forKey: "updAutoCheck") as? Bool) ?? true
        guard on else { return }
        if case .idle = state {} else if case .upToDate = state {} else { return }
        let last = UserDefaults.standard.double(forKey: "updLastCheck")
        guard Date().timeIntervalSince1970 - last > 20 * 3600 else { return }
        check(silent: true)
    }

    // True while an update is found, downloading or waiting to be installed (for the badge).
    var hasUpdate: Bool {
        switch state {
        case .found, .downloading, .downloaded: return true
        default: return false
        }
    }

    // Downloads the update zip and stops there. Installing is a separate step (installNow),
    // unless the user turned on automatic install in Settings.
    func download(_ release: UpdateRelease) {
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
            let zipPath = NSTemporaryDirectory() + "FCPArchiver-update.zip"
            do {
                try data.write(to: URL(fileURLWithPath: zipPath), options: .atomic)
            } catch {
                DispatchQueue.main.async { self.state = .failed(tr("updInstallFail")) }
                return
            }
            DispatchQueue.main.async {
                let autoInstall = (UserDefaults.standard.object(forKey: "updAutoInstall") as? Bool) ?? false
                if autoInstall {
                    self.install(zipPath: zipPath)
                } else {
                    self.state = .downloaded(release, zipPath)
                }
            }
        }.resume()
    }

    // The "Install now" button: installs the zip that is already downloaded.
    func installNow(zipPath: String) {
        guard FileManager.default.fileExists(atPath: zipPath) else {
            state = .failed(tr("updFailed"))
            return
        }
        install(zipPath: zipPath)
    }

    // Replaces the running app with the downloaded one. Only runs when the app
    // is inside /Applications and that folder is writable; the old copy goes to
    // the Trash, exactly like install_app.sh does. No admin rights, no sudo.
    private func install(zipPath: String) {
        state = .installing
        DispatchQueue.global(qos: .userInitiated).async {
            let fm = FileManager.default
            let dir = NSTemporaryDirectory() + "FCPArchiver-update"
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
            /bin/mv "\(currentApp)" "$HOME/.Trash/FCP Archiver-$OLDVER-$(date +%H%M%S).app" 2>/dev/null
            /usr/bin/ditto "\(newApp)" "\(currentApp)" && /usr/bin/open "\(currentApp)"
            """
            let scriptPath = NSTemporaryDirectory() + "fcpa-update.sh"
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
