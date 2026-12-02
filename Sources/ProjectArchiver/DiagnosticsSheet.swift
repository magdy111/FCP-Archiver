// Copyright © 2026 Magdy Matbooly

import SwiftUI
import AppKit

// A small log file the app writes itself (launch, finished archives, panel actions).
// It lives in Application Support, stays on this Mac, and keeps the last 200 lines.
enum DiagLog {
    static var url: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Project Archiver/diagnostics.log")
    }

    static func add(_ text: String) {
        UIRecorder.log(text, code: "LOG")
        let stamp = DateFormatter()
        stamp.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let line = stamp.string(from: Date()) + "  [app] " + text + "\n"
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            if let data = line.data(using: .utf8) { handle.write(data) }
            handle.closeFile()
        } else {
            try? line.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    static func lines() -> [String] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        let all = text.split(separator: "\n").map(String.init)
        if all.count > 200 {
            let kept = Array(all.suffix(200))
            try? (kept.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
            return kept
        }
        return all
    }

    static func clear() { try? FileManager.default.removeItem(at: url) }
}

// Diagnostics: common problems checked in one place, the Final Cut panel (reinstall,
// remove) and the app's own log. Nothing leaves the Mac unless the user copies it.
struct DiagnosticsSheet: View {
    let isDark: Bool
    let rtl: Bool

    @Environment(\.dismiss) private var dismiss
    @StateObject private var installer = ExtensionInstaller()
    @AppStorage("dest") private var dest = ""
    @State private var registeredLine = ""
    @State private var logLines: [String] = []
    @State private var copied = false
    @State private var recCopied = false
    @ObservedObject private var rec = UIRecorder.shared

    private var destOK: Bool {
        !dest.isEmpty && FileManager.default.fileExists(atPath: dest)
    }

    private var freeGB: Double? {
        guard destOK,
              let attrs = try? FileManager.default.attributesOfFileSystem(forPath: dest),
              let free = attrs[.systemFreeSize] as? NSNumber else { return nil }
        return free.doubleValue / 1_000_000_000
    }

    var body: some View {
        ZStack {
            GridBackground(dark: isDark).ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Text(tr("diagTitle"))
                        .font(Hand.font(24))
                        .foregroundColor(Theme.text(isDark))
                    Spacer()
                    Button(tr("done")) { dismiss() }
                        .paButton(true)
                        .keyboardShortcut(.cancelAction)
                }
                .padding(.horizontal, 22)
                .padding(.top, 18)
                .padding(.bottom, 8)

                ScrollView {
                    VStack(spacing: 14) {
                        Text(tr("diagSub"))
                            .font(.system(size: 12))
                            .foregroundColor(Theme.subtext(isDark))
                            .frame(maxWidth: .infinity, alignment: .leading)

                        SolidCard(dark: isDark) {
                            VStack(alignment: .leading, spacing: 10) {
                                Text(tr("diagChecks"))
                                    .font(Hand.font(19))
                                    .foregroundColor(Theme.text(isDark))
                                checkRow(ok: ExtensionInstaller.hasAppex, text: tr("diagHasPanel"))
                                checkRow(ok: installer.ok, text: installer.ok ? tr("diagRegistered") : tr("diagNotRegistered"))
                                checkRow(ok: ExtensionInstaller.inApplications, text: ExtensionInstaller.inApplications ? tr("diagInApps") : tr("diagNotInApps"))
                                checkRow(ok: destOK, text: destOK ? tr("diagDestOK") : tr("diagDestMissing"))
                                if let gb = freeGB {
                                    checkRow(ok: gb >= 5, text: String(format: tr("diagFree"), gb))
                                }
                            }
                        }

                        SolidCard(dark: isDark) {
                            VStack(alignment: .leading, spacing: 10) {
                                Text(tr("diagPanel"))
                                    .font(Hand.font(19))
                                    .foregroundColor(Theme.text(isDark))
                                Text(registeredLine.isEmpty ? tr("diagNoLine") : registeredLine)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(Theme.subtext(isDark))
                                    .textSelection(.enabled)
                                    .fixedSize(horizontal: false, vertical: true)
                                if !installer.status.isEmpty {
                                    Text(installer.status)
                                        .font(.system(size: 12))
                                        .foregroundColor(Theme.subtext(isDark))
                                }
                                HStack(spacing: 10) {
                                    Button(tr("extRedo")) {
                                        installer.install()
                                        DiagLog.add("panel reinstall requested")
                                    }
                                    .paButton(false)
                                    .disabled(installer.busy || !ExtensionInstaller.hasAppex)
                                    Button(tr("diagRemove")) {
                                        installer.remove { reload() }
                                    }
                                    .paButton(false)
                                    .disabled(installer.busy || !ExtensionInstaller.hasAppex)
                                }
                                Text(tr("diagPanelHelp"))
                                    .font(.system(size: 11))
                                    .foregroundColor(Theme.subtext(isDark))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        SolidCard(dark: isDark) {
                            VStack(alignment: .leading, spacing: 10) {
                                Text(tr("recTitle"))
                                    .font(Hand.font(19))
                                    .foregroundColor(Theme.text(isDark))
                                Text(tr("recSub"))
                                    .font(.system(size: 11))
                                    .foregroundColor(Theme.subtext(isDark))
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(recStatus)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.text(isDark))
                                HStack(spacing: 10) {
                                    Button(rec.recording ? tr("recStop") : tr("recStart")) {
                                        if rec.recording { rec.stop() } else { rec.start() }
                                        recCopied = false
                                    }
                                    .paButton(!rec.recording)
                                    Button(recCopied ? tr("recCopied") : tr("recCopy")) {
                                        rec.copy()
                                        recCopied = true
                                    }
                                    .paButton(false)
                                    .disabled(!rec.hasData)
                                    Button(tr("recSave")) { rec.save() }
                                        .paButton(false)
                                        .disabled(!rec.hasData)
                                    Button(tr("recClear")) {
                                        rec.clear()
                                        recCopied = false
                                    }
                                    .paButton(false)
                                    .disabled(!rec.hasData)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        SolidCard(dark: isDark) {
                            VStack(alignment: .leading, spacing: 10) {
                                Text(tr("diagLog"))
                                    .font(Hand.font(19))
                                    .foregroundColor(Theme.text(isDark))
                                Text(logLines.isEmpty ? tr("diagLogEmpty") : logLines.suffix(12).joined(separator: "\n"))
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(Theme.text(isDark))
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(10)
                                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(Theme.subtext(isDark).opacity(0.10)))
                                HStack(spacing: 10) {
                                    Button(copied ? tr("diagCopied") : tr("diagCopy")) {
                                        NSPasteboard.general.clearContents()
                                        NSPasteboard.general.setString(reportText(), forType: .string)
                                        copied = true
                                    }
                                    .paButton(true)
                                    Button(tr("diagClear")) {
                                        DiagLog.clear()
                                        reload()
                                    }
                                    .paButton(false)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 20)
                }
            }
        }
        .frame(width: 600, height: 640)
        .preferredColorScheme(isDark ? .dark : .light)
        .environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
        .onAppear { reload() }
    }

    private var recStatus: String {
        if rec.recording { return String(format: tr("recStatusOn"), rec.count) }
        if rec.collecting { return tr("recCollecting") }
        if rec.hasData { return String(format: tr("recStatusDone"), rec.count) }
        return tr("recStatusOff")
    }

    private func checkRow(ok: Bool, text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundColor(ok ? Color.green : Color.orange)
            Text(text)
                .font(.system(size: 13))
                .foregroundColor(Theme.text(isDark))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private func reload() {
        installer.refresh()
        ExtensionInstaller.registeredLine { line in registeredLine = line }
        logLines = DiagLog.lines()
        copied = false
    }

    private func reportText() -> String {
        var out = "FCP Archiver " + UpdateChecker.currentVersion + "\n"
        out += "macOS " + ProcessInfo.processInfo.operatingSystemVersionString + "\n"
        out += "Panel registered: " + (installer.ok ? "yes" : "no") + "\n"
        out += "Panel line: " + (registeredLine.isEmpty ? "-" : registeredLine) + "\n"
        out += "In Applications: " + (ExtensionInstaller.inApplications ? "yes" : "no") + "\n\n"
        out += logLines.suffix(40).joined(separator: "\n")
        return out
    }
}
