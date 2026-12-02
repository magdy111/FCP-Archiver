// Copyright © 2026 Magdy Matbooly

import SwiftUI
import AppKit

// The About item in the app menu, replacing the standard one.
struct AboutMenuButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(tr("aboutMenu")) {
            openWindow(id: "about")
        }
    }
}

struct AboutView: View {
    @AppStorage("lang") private var lang = "en"
    @AppStorage("appearance") private var appearance = "system"

    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var theme = SystemTheme.shared
    @State private var showLicense = false

    private var isDark: Bool {
        if appearance == "dark" { return true }
        if appearance == "light" { return false }
        return theme.dark
    }

    private var rtl: Bool { lang == "ar" }

    private var preferred: ColorScheme? {
        if appearance == "dark" { return .dark }
        if appearance == "light" { return .light }
        return theme.dark ? .dark : .light
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.1"
    }

    var body: some View {
        ZStack {
            GridBackground(dark: isDark).ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    TapeTitle(text: tr("aboutTitle"), width: 300)
                        .padding(.top, 6)

                    appCard
                    helpCard
                    creditsCard
                    usageCard
                }
                .padding(.horizontal, 22)
                .padding(.top, 12)
                .padding(.bottom, 22)
            }
        }
        .frame(width: 480, height: 700)
        .preferredColorScheme(preferred)
        .background(WindowNudge().frame(width: 0, height: 0))
        .environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
        .sheet(isPresented: $showLicense) {
            LicenseSheet(isDark: isDark, rtl: rtl)
        }
    }

    private var helpCard: some View {
        PaperCard(dark: isDark) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    Button(tr("reportProblem")) { reportProblem() }
                        .paButton(true)
                }

                Text(tr("reportHint"))
                    .font(.system(size: 11))
                    .foregroundColor(Theme.subtext(isDark))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // Report a problem opens a ready issue draft on the project's GitHub page.
    // The recent error log rides along, and the full log is copied so it can be pasted.
    private func reportProblem() {
        let os = ProcessInfo.processInfo.operatingSystemVersionString
        let title = "FCP Archiver \(version) - problem report"
        var body = "Version \(version) - macOS \(os)\n\n"
        var clip = body

        if let logURL = Engine.latestLogURL(),
           let text = try? String(contentsOf: logURL, encoding: .utf8),
           !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let redacted = LogSheet.redact(text)
            body += tr("reportLogIntro") + "\n" + LogSheet.lastLines(redacted, 25)
            clip += redacted
        }
        body += "\n\n" + tr("reportPasteNote")
        // Errors sit at the end of the log, so keep the tail if it gets long.
        if body.count > 1500 { body = String(body.suffix(1500)) }
        if clip.count > 200_000 { clip = String(clip.suffix(200_000)) }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(clip, forType: .string)

        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=+?#")
        if let encTitle = title.addingPercentEncoding(withAllowedCharacters: allowed),
           let encBody = body.addingPercentEncoding(withAllowedCharacters: allowed),
           let url = URL(string: "https://github.com/magdy111/FCP-Archiver/issues/new?title=\(encTitle)&body=\(encBody)") {
            NSWorkspace.shared.open(url)
        }
    }

    private var appCard: some View {
        PaperCard(dark: isDark) {
            VStack(spacing: 8) {
                Image(nsImage: NSApplication.shared.applicationIconImage ?? NSImage())
                    .resizable()
                    .frame(width: 76, height: 76)

                Text(tr("appName"))
                    .font(Hand.font(30))
                    .foregroundColor(Theme.text(isDark))

                Text(tr("version") + " " + version)
                    .font(.system(size: 13))
                    .foregroundColor(Theme.subtext(isDark))

                Text(tr("madeBy"))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.text(isDark))

                Text(tr("channel"))
                    .font(.system(size: 13))
                    .foregroundColor(Theme.subtext(isDark))

                Text(tr("instagram"))
                    .font(.system(size: 13))
                    .foregroundColor(Theme.subtext(isDark))
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var creditsCard: some View {
        PaperCard(dark: isDark) {
            VStack(alignment: .leading, spacing: 8) {
                Text(tr("credits"))
                    .font(Hand.font(20))
                    .foregroundColor(Theme.text(isDark))

                Text(tr("appLicense"))
                    .font(.system(size: 12))
                    .foregroundColor(Theme.text(isDark))
                    .fixedSize(horizontal: false, vertical: true)

                Text(tr("fontCredit"))
                    .font(.system(size: 12))
                    .foregroundColor(Theme.text(isDark))
                    .fixedSize(horizontal: false, vertical: true)

                Text(tr("engineCredit"))
                    .font(.system(size: 12))
                    .foregroundColor(Theme.text(isDark))
                    .fixedSize(horizontal: false, vertical: true)

                Button(tr("viewLicense")) { showLicense = true }
                    .buttonStyle(.link)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var usageCard: some View {
        PaperCard(dark: isDark) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Text(tr("usageTerms"))
                        .font(Hand.font(20))
                        .foregroundColor(Theme.text(isDark))

                    Spacer(minLength: 8)

                    Text(tr("usageDraft"))
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(Theme.ink)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Theme.tape)
                        )
                }

                Text(tr("usageText"))
                    .font(.system(size: 12))
                    .foregroundColor(Theme.text(isDark))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct LicenseSheet: View {
    let isDark: Bool
    let rtl: Bool

    @Environment(\.dismiss) private var dismiss

    private var licenseText: String {
        if let url = Bundle.main.url(forResource: "OFL-PlaypenSansArabic", withExtension: "txt"),
           let text = try? String(contentsOf: url, encoding: .utf8) {
            return text
        }
        return "SIL Open Font License 1.1"
    }

    var body: some View {
        ZStack {
            GridBackground(dark: isDark).ignoresSafeArea()

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(tr("licenseTitle"))
                        .font(Hand.font(22))
                        .foregroundColor(Theme.text(isDark))
                    Spacer()
                    Button(tr("done")) { dismiss() }
                        .paButton(true)
                        .keyboardShortcut(.cancelAction)
                }

                ScrollView {
                    Text(licenseText)
                        .font(.system(size: 11, design: .monospaced))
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
            }
            .padding(20)
        }
        .frame(width: 560, height: 520)
        .preferredColorScheme(isDark ? .dark : .light)
        .environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
    }
}
