// Copyright © 2026 Magdy Matbooly

import SwiftUI
import AppKit

// A card with a solid fill (no material). Used inside Settings only: the
// blurred material renders with artifacts on his machine, so Settings cards
// stay solid while the rest of the app keeps the frosted paper look.
struct SolidCard<Content: View>: View {
    let dark: Bool
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.card(dark))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Theme.cardBorder(dark), lineWidth: 1)
            )
    }
}

// A switch drawn by hand (the native SwiftUI toggle stays invisible on his machine until it
// is clicked). The knob slides with a springy bounce. In Liquid Glass mode on macOS 26 the
// knob also widens and turns into a glass knob only while it is pressed, then goes back to a
// solid white knob. Anywhere else (older macOS, Simple mode) it is a plain spring slide.
// The knob sits on the ON side (trailing in English, leading in Arabic, like macOS).
struct PaperToggle: View {
    @Binding var isOn: Bool
    @State private var pressed = false
    @Environment(\.layoutDirection) private var layoutDirection

    private var glassOn: Bool { GFX.glassActive }

    var body: some View {
        let widen = pressed && glassOn
        ZStack(alignment: isOn ? .trailing : .leading) {
            Capsule()
                .fill(isOn ? Theme.accent : Color.gray.opacity(0.35))
            knob(glass: widen)
                .frame(width: widen ? 32 : 22, height: 22)
                .padding(3)
        }
        .frame(width: 46, height: 28)
        .contentShape(Rectangle())
        .animation(.spring(response: 0.34, dampingFraction: 0.62), value: isOn)
        .animation(.easeOut(duration: 0.14), value: pressed)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in if !pressed { pressed = true } }
                .onEnded { value in
                    pressed = false
                    let dx = value.translation.width
                    if abs(dx) < 4 {
                        isOn.toggle()
                    } else {
                        let towardsOn = (dx > 0) == (layoutDirection == .leftToRight)
                        if isOn != towardsOn { isOn = towardsOn }
                    }
                }
        )
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    @ViewBuilder private func knob(glass: Bool) -> some View {
        #if compiler(>=6.2)
        if glass, #available(macOS 26.0, *) {
            Capsule()
                .fill(Color.clear)
                .glassEffect(.regular.interactive(), in: Capsule())
        } else {
            solidKnob
        }
        #else
        solidKnob
        #endif
    }

    private var solidKnob: some View {
        Capsule()
            .fill(Color.white)
            .overlay(Capsule().strokeBorder(Color.black.opacity(0.15), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.2), radius: 1.5, y: 1)
    }
}

struct SettingsView: View {
    var inSheet: Bool = false
    var onClose: (() -> Void)? = nil

    @AppStorage("lang") private var lang = "en"
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("dest") private var dest = ""
    @AppStorage("inclFonts") private var inclFonts = true
    @AppStorage("inclTemplates") private var inclTemplates = true
    @AppStorage("usedOnly") private var usedOnly = true
    @AppStorage("packOne") private var packOne = false
    @AppStorage("deepCheck") private var deepCheck = false
    @AppStorage("encrypt") private var encrypt = false
    @AppStorage("openAfter") private var openAfter = false
    @AppStorage("openAfterUnpack") private var openAfterUnpack = true
    @AppStorage("dropStart") private var dropStart = false
    @AppStorage("notifyDone") private var notifyDone = true
    @AppStorage("showMenuBar") private var showMenuBar = true
    @AppStorage("nativeControls") private var nativeControls = true
    @AppStorage("gfxMode") private var gfxMode = ""
    @AppStorage("updAutoCheck") private var updAutoCheck = true
    @AppStorage("updAutoDownload") private var updAutoDownload = true
    @AppStorage("updAutoInstall") private var updAutoInstall = false
    @AppStorage("dmgIconStyle") private var dmgIconStyle = "frameName"
    @State private var whatsNewVersion = ""
    @State private var showUpdNew = false
    @State private var showDiag = false
    @ObservedObject private var updater = UpdateChecker.shared

    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var theme = SystemTheme.shared
    @Environment(\.dismiss) private var dismiss

    init(inSheet: Bool = false, onClose: (() -> Void)? = nil) {
        self.inSheet = inSheet
        self.onClose = onClose
    }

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

    private func close() {
        if let onClose = onClose { onClose() } else { dismiss() }
    }

    var body: some View {
        ZStack {
            GridBackground(dark: isDark)

            VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 16) {
                    TapeTitle(text: tr("settingsTitle"), width: 190)
                        .padding(.top, 10)
                        .padding(.bottom, 6)

                    generalCard
                    graphicsCard
                    dmgIconCard
                    updatesCard
                    runCard

                    SolidCard(dark: isDark) {
                        ExtensionStepView(isDark: isDark)
                    }

                    SolidCard(dark: isDark) {
                        SDKCardView(isDark: isDark)
                    }

                    SolidCard(dark: isDark) {
                        row(tr("diagTitle"), caption: tr("diagSub")) {
                            Button(tr("diagOpen")) { showDiag = true }
                                .paButton(false)
                        }
                    }

                    Text(tr("mediaAlways"))
                        .font(.system(size: 12))
                        .foregroundColor(Theme.subtext(isDark))
                        .multilineTextAlignment(.center)

                    banner

                }
                .padding(.horizontal, 22)
                .padding(.top, 12)
                .padding(.bottom, 16)
            }
            if inSheet {
                HStack {
                    Spacer()
                    Button(tr("done")) { close() }
                        .paButton(true)
                        .controlSize(.large)
                        .keyboardShortcut(.cancelAction)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
                .background(Theme.subtext(isDark).opacity(0.08))
            }
            }
        }
        .frame(width: 560, height: 664)
        .sheet(isPresented: $showUpdNew) {
            WhatsNewSheet(isDark: isDark, rtl: lang == "ar", fromVersion: UpdateChecker.currentVersion, previewVersion: whatsNewVersion)
        }
        .sheet(isPresented: $showDiag) {
            DiagnosticsSheet(isDark: isDark, rtl: rtl)
        }
        .preferredColorScheme(preferred)
        .background(WindowNudge().frame(width: 0, height: 0))
        .environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
    }

    private var generalCard: some View {
        SolidCard(dark: isDark) {
            VStack(spacing: 0) {
                HStack {
                    Text(tr("general"))
                        .font(Hand.font(20))
                        .foregroundColor(Theme.text(isDark))
                    Spacer()
                }
                .padding(.bottom, 10)

                row(tr("language"), caption: tr("capLanguage")) {
                    PASegmented(options: [("en", "EN"), ("ar", "AR")], selection: $lang)
                }

                separator

                row(tr("appearance"), caption: tr("capAppearance")) {
                    PASegmented(options: [("system", tr("auto")), ("light", tr("light")), ("dark", tr("dark"))],
                                selection: $appearance)
                }

                separator

                row(tr("saveLocation"), caption: tr("capSaveLocation")) {
                    HStack(spacing: 8) {
                        Text(dest.isEmpty ? tr("noFolder") : (dest as NSString).lastPathComponent)
                            .font(.system(size: 12))
                            .foregroundColor(Theme.subtext(isDark))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .frame(maxWidth: 150, alignment: .trailing)
                        Button(tr("choose")) {
                            if let path = Pickers.folder(start: dest) { dest = path }
                        }
                        .paButton(false)
                    }
                }
            }
        }
    }

    private var graphicsCard: some View {
        SolidCard(dark: isDark) {
            VStack(spacing: 0) {
                HStack {
                    Text(tr("gfxTitle"))
                        .font(Hand.font(20))
                        .foregroundColor(Theme.text(isDark))
                    Spacer()
                }
                .padding(.bottom, 10)

                PASegmented(options: [("simple", tr("gfxModeSimple")), ("glass", tr("gfxModeGlass"))],
                            selection: Binding(get: { GFX.mode }, set: { GFX.apply($0) }),
                            fill: true)
                    .padding(.bottom, 8)
                Text(GFX.mode == "glass" ? tr("capGfxModeGlass") : tr("capGfxModeSimple"))
                    .font(.system(size: 12))
                    .foregroundColor(Theme.text(isDark))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(GFX.glassAvailable ? tr("capGfxDefault") : tr("capGfxGlassNo"))
                    .font(.system(size: 11))
                    .foregroundColor(Theme.subtext(isDark))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 6)
            }
            .id(gfxMode)
        }
    }

    private var dmgIconCard: some View {
        SolidCard(dark: isDark) {
            VStack(spacing: 0) {
                HStack {
                    Text(tr("dmgIconTitle"))
                        .font(Hand.font(20))
                        .foregroundColor(Theme.text(isDark))
                    Spacer()
                }
                .padding(.bottom, 10)
                PASegmented(options: [("fixed", tr("dmgIconFixed")), ("frame", tr("dmgIconFrame")), ("frameName", tr("dmgIconFrameName"))],
                            selection: $dmgIconStyle, fill: true)
                Text(tr("capDmgIcon"))
                    .font(.system(size: 11))
                    .foregroundColor(Theme.subtext(isDark))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 6)
            }
        }
    }

    // The Updates card: status and buttons. Checks read the public GitHub repo,
    // no token or setup is needed.
    private var updatesCard: some View {
        SolidCard(dark: isDark) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(tr("updTitle"))
                        .font(Hand.font(20))
                        .foregroundColor(Theme.text(isDark))
                    Spacer()
                }

                switch updater.state {
                case .checking:
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text(tr("updChecking"))
                            .font(.system(size: 13))
                            .foregroundColor(Theme.text(isDark))
                    }
                case .upToDate:
                    Text(tr("updNone"))
                        .font(.system(size: 13))
                        .foregroundColor(.green)
                    updateButtons
                case .found(let release):
                    HStack(spacing: 7) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 8, height: 8)
                        Text(String(format: tr("updNewVersion"), release.version))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.green)
                    }
                    Text(String(format: tr("updSize"), ByteCountFormatter.string(fromByteCount: release.assetSize, countStyle: .file)))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Theme.text(isDark))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Theme.subtext(isDark).opacity(0.12))
                        )
                    if !release.notes.isEmpty {
                        Text(release.notes)
                            .font(.system(size: 12))
                            .foregroundColor(Theme.text(isDark))
                            .fixedSize(horizontal: false, vertical: true)
                            .lineLimit(6)
                    }
                    HStack(spacing: 10) {
                        Button(tr("updDownload")) { updater.download(release) }
                            .paButton(true)
                        if ChangelogData.releases.contains(where: { $0.version == release.version }) {
                            Button(tr("updWhatsNew")) { whatsNewVersion = release.version; showUpdNew = true }
                                .paButton(false)
                        }
                        Button(tr("updLater")) { updater.reset() }
                            .paButton(false)
                    }
                case .downloading:
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text(tr("updDownloading"))
                            .font(.system(size: 13))
                            .foregroundColor(Theme.text(isDark))
                    }
                case .downloaded(let release, let zipPath):
                    HStack(spacing: 7) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 8, height: 8)
                        Text(String(format: tr("updReady"), release.version))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.green)
                    }
                    Text(tr("updReadyHint"))
                        .font(.system(size: 12))
                        .foregroundColor(Theme.subtext(isDark))
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        Button(tr("updInstallNow")) { updater.installNow(zipPath: zipPath) }
                            .paButton(true)
                        if ChangelogData.releases.contains(where: { $0.version == release.version }) {
                            Button(tr("updWhatsNew")) { whatsNewVersion = release.version; showUpdNew = true }
                                .paButton(false)
                        }
                        Button(tr("updLater")) { updater.reset() }
                            .paButton(false)
                    }
                case .installing:
                    Text(tr("updInstalling"))
                        .font(.system(size: 13))
                        .foregroundColor(Theme.text(isDark))
                case .failed(let message):
                    Text(message)
                        .font(.system(size: 12))
                        .foregroundColor(.red)
                        .fixedSize(horizontal: false, vertical: true)
                    updateButtons
                case .idle:
                    updateButtons
                }
                toggleRow(tr("updAutoCheck"), caption: tr("capUpdAutoCheck"), isOn: $updAutoCheck)
                toggleRow(tr("updAutoDownload"), caption: tr("capUpdAutoDownload"), isOn: $updAutoDownload)
                toggleRow(tr("updAutoInstall"), caption: tr("capUpdAutoInstall"), isOn: $updAutoInstall)
                ChangelogInline(isDark: isDark)
            }
        }
    }

    private var updateButtons: some View {
        HStack(spacing: 10) {
            Button(tr("updUpdate")) { updater.check() }
                .paButton(true)
            Button(tr("updCheck")) { updater.check() }
                .paButton(false)
        }
    }

    private var runCard: some View {
        SolidCard(dark: isDark) {
            VStack(spacing: 0) {
                HStack {
                    Text(tr("whenItRuns"))
                        .font(Hand.font(20))
                        .foregroundColor(Theme.text(isDark))
                    Spacer()
                }
                .padding(.bottom, 10)

                toggleRow(tr("openAfter"), caption: tr("capOpenAfter"), isOn: $openAfter)
                separator
                toggleRow(tr("openAfterUnpack"), caption: tr("capOpenAfterUnpack"), isOn: $openAfterUnpack)
                separator
                toggleRow(tr("dropStart"), caption: tr("capDropStart"), isOn: $dropStart)
                separator
                toggleRow(tr("notifyDone"), caption: tr("capNotifyDone"), isOn: $notifyDone)
                separator
                toggleRow(tr("showMenuBar"), caption: tr("capShowMenuBar"), isOn: $showMenuBar)
            }
        }
    }

    private var banner: some View {
        Text(tr("originalsBanner"))
            .font(Hand.font(19))
            .foregroundColor(Theme.ink)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.tape.opacity(0.92))
            )
    }

    private var separator: some View {
        Divider().opacity(0.35).padding(.vertical, 7)
    }

    private func row<Content: View>(_ label: String, caption: String, @ViewBuilder control: () -> Content) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(size: 13))
                    .foregroundColor(Theme.text(isDark))
                Text(caption)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.subtext(isDark))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            control()
                .fixedSize()
        }
    }

    private func toggleRow(_ label: String, caption: String, isOn: Binding<Bool>) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(size: 13))
                    .foregroundColor(Theme.text(isDark))
                Text(caption)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.subtext(isDark))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            PaperToggle(isOn: isOn)
        }
    }
}
