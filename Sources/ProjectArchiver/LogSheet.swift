// Copyright © 2026 Magdy Matbooly

import SwiftUI
import AppKit

// A short, redacted view of the engine log. The button opens a ready error-log
// issue draft on the project's GitHub page; the user presses submit himself.
struct LogSheet: View {
    let fullLog: String
    let outcome: String
    let isDark: Bool
    let rtl: Bool

    @Environment(\.dismiss) private var dismiss

    private var redacted: String { LogSheet.redact(fullLog) }
    private var trimmed: String { LogSheet.lastLines(redacted, 40) }

    private var messageBody: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.4.4"
        let os = ProcessInfo.processInfo.operatingSystemVersionString
        var body = "FCP Archiver \(version) - \(outcome) - macOS \(os)\n" + trimmed
        // Errors sit at the end of the log, so keep the tail if it gets long.
        if body.count > 1800 { body = String(body.suffix(1800)) }
        return body
    }

    var body: some View {
        ZStack {
            GridBackground(dark: isDark).ignoresSafeArea()

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(tr("logTitle"))
                        .font(Hand.font(24))
                        .foregroundColor(Theme.text(isDark))
                    Spacer()
                    Button(tr("done")) { dismiss() }
                        .paButton(false)
                        .keyboardShortcut(.cancelAction)
                }

                ScrollView {
                    Text(trimmed.isEmpty ? tr("noReport") : trimmed)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(Theme.text(isDark))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(4)
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Theme.card(isDark))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Theme.cardBorder(isDark), lineWidth: 1)
                )

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        Button(action: sendErrorLog) {
                            Text(tr("sendErrorLog")).frame(minWidth: 140)
                        }
                        .paButton(true)
                        .controlSize(.large)

                        Text(tr("reportHint"))
                            .font(.system(size: 11))
                            .foregroundColor(Theme.subtext(isDark))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(20)
        }
        .frame(width: 700, height: 560)
        .preferredColorScheme(isDark ? .dark : .light)
        .environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
    }

    // Opens a ready issue draft with the log on the project's GitHub page; the user presses submit himself.
    private func sendErrorLog() {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.4.4"
        let os = ProcessInfo.processInfo.operatingSystemVersionString
        let title = "FCP Archiver \(version) - error log"
        var body = "Version \(version) - \(outcome) - macOS \(os)\n\n" + trimmed + "\n\n" + tr("reportPasteNote")
        if body.count > 1500 { body = String(body.suffix(1500)) }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(messageBody, forType: .string)

        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=+?#")
        if let encTitle = title.addingPercentEncoding(withAllowedCharacters: allowed),
           let encBody = body.addingPercentEncoding(withAllowedCharacters: allowed),
           let url = URL(string: "https://github.com/magdy111/FCP-Archiver/issues/new?title=\(encTitle)&body=\(encBody)") {
            NSWorkspace.shared.open(url)
        }
    }

    static func redact(_ text: String) -> String {
        var result = text.replacingOccurrences(of: NSHomeDirectory(), with: "~")
        result = result.replacingOccurrences(of: "/Users/\(NSUserName())", with: "~")
        return result
    }

    static func lastLines(_ text: String, _ count: Int) -> String {
        let lines = text.split(separator: "\n").map { String($0) }
        return lines.suffix(count).joined(separator: "\n")
    }
}
