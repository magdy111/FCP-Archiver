// Copyright © 2026 Magdy Matbooly

import SwiftUI
import AppKit

// Registers the Final Cut panel (the .appex inside this app) with macOS.
// It only runs when the user presses the button. It uses pluginkit, the standard tool for extensions.
final class ExtensionInstaller: ObservableObject {
    static let extensionID = "local.projectarchiver.panel"

    @Published var status: String = ""
    @Published var busy = false
    @Published var ok = false

    static var appexURL: URL {
        Bundle.main.bundleURL.appendingPathComponent("Contents/PlugIns/ProjectArchiverPanel.appex")
    }

    // False for a build made with build.sh (no extension inside).
    static var hasAppex: Bool {
        FileManager.default.fileExists(atPath: appexURL.path)
    }

    static var inApplications: Bool {
        Bundle.main.bundleURL.path.hasPrefix("/Applications/")
    }

    private static func run(_ args: [String]) -> (Int32, String) {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/pluginkit")
        task.arguments = args
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "/usr/bin:/bin:/usr/sbin:/sbin"
        task.environment = env
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = pipe
        do { try task.run() } catch { return (-1, error.localizedDescription) }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        return (task.terminationStatus, String(data: data, encoding: .utf8) ?? "")
    }

    // Asks pluginkit on a background queue whether the panel is registered,
    // then answers on the main queue. Used on launch to offer the panel again
    // whenever it is missing.
    static func checkRegistered(_ done: @escaping (Bool) -> Void) {
        guard hasAppex else {
            DispatchQueue.main.async { done(false) }
            return
        }
        DispatchQueue.global().async {
            let (_, out) = run(["-m", "-i", extensionID])
            let found = out.contains(extensionID)
            DispatchQueue.main.async { done(found) }
        }
    }

    func refresh() {
        guard ExtensionInstaller.hasAppex else {
            status = tr("extNoBundle"); ok = false; return
        }
        DispatchQueue.global().async {
            let (_, out) = ExtensionInstaller.run(["-m", "-i", ExtensionInstaller.extensionID])
            let found = out.contains(ExtensionInstaller.extensionID)
            DispatchQueue.main.async {
                self.ok = found
                self.status = found ? tr("extRegistered") : tr("extNotYet")
            }
        }
    }

    // Unregisters the panel (pluginkit -r). The panel can be added again with the button.
    func remove(done: @escaping () -> Void) {
        guard ExtensionInstaller.hasAppex else { status = tr("extNoBundle"); return }
        busy = true
        let path = ExtensionInstaller.appexURL.path
        DispatchQueue.global().async {
            _ = ExtensionInstaller.run(["-r", path])
            let (_, listed) = ExtensionInstaller.run(["-m", "-i", ExtensionInstaller.extensionID])
            let found = listed.contains(ExtensionInstaller.extensionID)
            DispatchQueue.main.async {
                self.busy = false
                self.ok = found
                self.status = found ? tr("extRemoveFailed") : tr("extRemoved")
                DiagLog.add("panel removed from macOS registry")
                done()
            }
        }
    }

    // The registered line from pluginkit (includes the version), or an empty string.
    static func registeredLine(_ done: @escaping (String) -> Void) {
        guard hasAppex else { DispatchQueue.main.async { done("") }; return }
        DispatchQueue.global().async {
            let (_, out) = run(["-m", "-v", "-i", extensionID])
            let line = out.split(separator: "\n").map(String.init).first { $0.contains(extensionID) } ?? ""
            DispatchQueue.main.async { done(line.trimmingCharacters(in: .whitespaces)) }
        }
    }

    func install() {
        guard ExtensionInstaller.hasAppex else { status = tr("extNoBundle"); return }
        busy = true
        let path = ExtensionInstaller.appexURL.path
        DispatchQueue.global().async {
            let (c1, o1) = ExtensionInstaller.run(["-a", path])
            let (c2, o2) = ExtensionInstaller.run(["-e", "use", "-i", ExtensionInstaller.extensionID])
            let (_, listed) = ExtensionInstaller.run(["-m", "-i", ExtensionInstaller.extensionID])
            let found = listed.contains(ExtensionInstaller.extensionID)
            DispatchQueue.main.async {
                self.busy = false
                self.ok = found
                if found {
                    self.status = tr("extAdded")
                } else {
                    let detail = (c1 != 0 ? o1 : o2).trimmingCharacters(in: .whitespacesAndNewlines)
                    self.status = tr("extFailed") + (detail.isEmpty ? "" : " (" + detail + ")")
                    _ = c2
                }
            }
        }
    }
}

// The step card: used on first launch (in a sheet) and in Settings.
struct ExtensionStepView: View {
    let isDark: Bool
    var showSkip = false
    var onClose: (() -> Void)? = nil
    @StateObject private var installer = ExtensionInstaller()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("extTitle"))
                .font(Hand.font(22))
                .foregroundColor(Theme.text(isDark))
            Text(tr("extBody"))
                .font(.system(size: 13))
                .foregroundColor(Theme.text(isDark))
                .fixedSize(horizontal: false, vertical: true)
            if ExtensionInstaller.hasAppex && !ExtensionInstaller.inApplications {
                Text(tr("extNeedApplications"))
                    .font(.system(size: 12))
                    .foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !installer.status.isEmpty {
                Text(installer.status)
                    .font(.system(size: 12))
                    .foregroundColor(installer.ok ? .green : Theme.subtext(isDark))
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 10) {
                Button(installer.ok ? tr("extRedo") : tr("extAdd")) { installer.install() }
                    .paButton(true)
                    .disabled(installer.busy || !ExtensionInstaller.hasAppex)
                if showSkip {
                    Button(tr("extSkip")) { onClose?() }
                        .paButton(false)
                }
                Spacer()
                if installer.ok, showSkip {
                    Button(tr("done")) { onClose?() }
                        .paButton(false)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { installer.refresh() }
    }
}

struct ExtensionSheet: View {
    let isDark: Bool
    let rtl: Bool
    let onClose: () -> Void
    var body: some View {
        ZStack {
            GridBackground(dark: isDark).ignoresSafeArea()
            PaperCard(dark: isDark) {
                ExtensionStepView(isDark: isDark, showSkip: true, onClose: onClose)
            }
            .padding(24)
        }
        .frame(width: 500, height: 330)
        .environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
    }
}
