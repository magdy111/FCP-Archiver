// Copyright © 2026 Magdy Matbooly

import SwiftUI
import AppKit

extension Notification.Name {
    static let paAboutPage = Notification.Name("PAAboutPage")
}

// The About item in the app menu: brings the main window forward on the About page.
struct AboutMenuButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(tr("aboutMenu")) {
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
            NotificationCenter.default.post(name: .paAboutPage, object: nil)
        }
    }
}

// The About page, a sidebar item with three sections: the app, the developer,
// and the licenses.
struct AboutView: View {
    @AppStorage("lang") private var lang = "en"
    @AppStorage("appearance") private var appearance = "system"

    @ObservedObject private var theme = SystemTheme.shared
    @State private var section = 0
    @State private var showLicense = false
    @State private var showWhatsNew = false

    private var isDark: Bool {
        if appearance == "dark" { return true }
        if appearance == "light" { return false }
        return theme.dark
    }

    private var rtl: Bool { lang == "ar" }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.1"
    }

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                Text(tr("about"))
                    .font(Hand.font(24))
                    .foregroundColor(Theme.text(isDark))
                Spacer(minLength: 8)
                PASegmented(options: [(0, tr("aboutTabApp")), (1, tr("aboutTabDev")), (2, tr("aboutTabLic"))], selection: $section)
            }

            if section == 0 {
                appSection
            } else if section == 1 {
                devSection
            } else {
                licSection
            }
        }
        .sheet(isPresented: $showLicense) {
            LicenseSheet(isDark: isDark, rtl: rtl)
        }
        .sheet(isPresented: $showWhatsNew) {
            WhatsNewSheet(isDark: isDark, rtl: rtl, fromVersion: version)
        }
    }

    // The app section: icon, name and version, What's new and Report a problem,
    // and the usage terms (still a draft until he confirms the text).
    private var appSection: some View {
        VStack(spacing: 16) {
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

                    HStack(spacing: 12) {
                        Button(tr("wnTitle")) { showWhatsNew = true }
                            .paButton(false)
                        Button(tr("reportProblem")) { reportProblem() }
                            .paButton(true)
                    }
                    .padding(.top, 4)

                    Text(tr("reportHint"))
                        .font(.system(size: 11))
                        .foregroundColor(Theme.subtext(isDark))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
            }

            usageCard
        }
    }

    // The developer section: his name and the GitHub profile.
    private var devSection: some View {
        VStack(spacing: 16) {
            PaperCard(dark: isDark) {
                VStack(spacing: 6) {
                    Text("Magdy Matbooly")
                        .font(Hand.font(26))
                        .foregroundColor(Theme.text(isDark))

                    Text(tr("devSubtitle"))
                        .font(.system(size: 13))
                        .foregroundColor(Theme.subtext(isDark))
                }
                .frame(maxWidth: .infinity)
            }

            PaperCard(dark: isDark) {
                Button {
                    NSWorkspace.shared.open(URL(string: "https://github.com/magdy111")!)
                } label: {
                    HStack(spacing: 10) {
                        Text("GitHub")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.text(isDark))
                        Text("magdy111")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.subtext(isDark))
                        Spacer(minLength: 8)
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(Theme.accent)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // The licenses section: the bundled font and its license, and a note that
    // everything else in the app was written for this project.
    private var licSection: some View {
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

    // Report a problem drafts a GitHub issue on the project's page: the recent
    // error log rides along, and the full log is copied so the user can paste it.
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
