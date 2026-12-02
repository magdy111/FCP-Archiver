// Copyright © 2026 Magdy Matbooly

import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ContentView: View {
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
    @AppStorage("simpleGraphics") private var simpleGraphics = true
    @AppStorage("liquidGlass") private var liquidGlass = false
    @AppStorage("nativeControls") private var nativeControls = true
    @State private var autoStart = false
    @AppStorage("fcpApp") private var fcpChoice = ""
    @State private var fcpApps: [FCPApp] = []
    @State private var fcpOverride: String? = nil
    @State private var showOlder = false
    @State private var olderOut = ""
    @State private var olderApp = ""
    @State private var olderText = ""
    @State private var olderBest = ""
    @State private var olderBestLabel = ""
    @State private var archiveInfo = ""

    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var theme = SystemTheme.shared
    @ObservedObject private var recorder = UIRecorder.shared
    @StateObject private var engine = Engine()
    @StateObject private var pre = Preflight()
    @StateObject private var recents = RecentArchives.shared
    @State private var tab = 0
    @State private var resumeLib = UserDefaults.standard.string(forKey: "resumeLib") ?? ""
    @State private var resumeDest = UserDefaults.standard.string(forKey: "resumeDest") ?? ""
    @State private var resumeOut = UserDefaults.standard.string(forKey: "resumeOut") ?? ""
    @State private var lastRunUnpack = false
    @State private var showMissingConfirm = false

    @State private var library = ""
    @State private var note = ""
    @State private var password = ""
    @State private var showSettings = false
    @State private var showReport = false
    @State private var showLog = false
    @AppStorage("extStepSeen") private var extStepSeen = false
    @State private var showExtStep = false
    @AppStorage("lastLaunchedVersion") private var lastLaunchedVersion = ""
    @State private var showWhatsNew = false
    @State private var whatsNewFrom = ""
    @State private var unpackImage = ""
    @State private var unpackPassword = ""
    @State private var alertText = ""
    @State private var showAlert = false
    @State private var isTargeted = false
    @State private var pendingOpen = false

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

    private var canRun: Bool {
        !library.isEmpty && !dest.isEmpty && !engine.running && !(encrypt && password.isEmpty)
    }

    private var showProgress: Bool { engine.state != .idle }

    private var logOutcome: String {
        if engine.state == .failed { return tr("failed") }
        return engine.wasDryRun ? tr("checkDone") : tr("finished")
    }

    private var progressTitle: String {
        if engine.running { return engine.wasDryRun ? tr("checking") : tr("copying") }
        if engine.state == .failed { return tr("failed") }
        if engine.wasDryRun { return tr("checkDone") }
        return engine.hadWarnings ? tr("finishedWarn") : tr("finished")
    }

    var body: some View {
        ZStack {
            GridBackground(dark: isDark).ignoresSafeArea()

            HStack(spacing: 0) {
                PASidebar(tab: $tab, dark: isDark, onSettings: { setSettings(true) })

                ScrollView {
                    VStack(spacing: 16) {
                        header
                        tabContent
                            .id(tab)
                            .transition(tabTransition)
                    }
                    .padding(.horizontal, 26)
                    .padding(.top, 18)
                    .padding(.bottom, 26)
                    .frame(maxWidth: 800)
                    .frame(maxWidth: .infinity)
                }
            }

            // Settings opens inside the window, over a dimmed background.
            // Fade + a small scale on the way in and out; opacity and scale are
            // cheap for the GPU, so this stays smooth on older graphics drivers.
            if showSettings {
                Color.black.opacity(0.28)
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .onTapGesture { setSettings(false) }
                SettingsView(inSheet: true, onClose: { setSettings(false) })
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Theme.cardBorder(isDark), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.35), radius: 24, y: 8)
                    .transition(settingsTransition)
            }
        }
        .frame(minWidth: 940, minHeight: 700)
        .tint(Theme.accent)
        .animation(GFX.anim(simpleGraphics), value: isDark)
        .onDrop(of: [UTType.fileURL.identifier], isTargeted: nil) { providers in
            handleDrop(providers)
        }
        .preferredColorScheme(preferred)
        .background(WindowNudge().frame(width: 0, height: 0))
        .environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
        .onChange(of: appearance) { _ in Appearance.apply() }
        .onChange(of: lang) { _ in Engine.syncLanguage() }
        .onChange(of: tab) { newTab in
            let names = [0: "archive", 1: "recent", 2: "unpack"]
            let name = names[newTab] ?? "?"
            UIRecorder.log("tab: " + UIRecorder.currentTab + " -> " + name, code: "TAB")
            UIRecorder.currentTab = name
        }
        .onChange(of: showSettings) { v in UIRecorder.log("settings " + (v ? "opened" : "closed"), code: "SHEET") }
        .onChange(of: showReport) { v in UIRecorder.log("report sheet " + (v ? "opened" : "closed"), code: "SHEET") }
        .onChange(of: showLog) { v in UIRecorder.log("log sheet " + (v ? "opened" : "closed"), code: "SHEET") }
        .onChange(of: showWhatsNew) { v in UIRecorder.log("what's new " + (v ? "opened" : "closed"), code: "SHEET") }
        .onChange(of: showExtStep) { v in UIRecorder.log("panel step " + (v ? "opened" : "closed"), code: "SHEET") }
        .onChange(of: showAlert) { v in
            if v { UIRecorder.problem("W-ALERT", "an alert was shown to the user") }
        }
        .sheet(isPresented: $showReport) {
            ReportSheet(text: engine.fullLog, isDark: isDark, rtl: rtl)
        }
        .sheet(isPresented: $showLog) {
            LogSheet(fullLog: engine.fullLog,
                     outcome: logOutcome,
                     isDark: isDark,
                     rtl: rtl)
        }
        .alert(tr("notice"), isPresented: $showAlert) {
            Button("OK") { }
        } message: {
            Text(alertText)
        }
        .alert(tr("fcpOlderTitle"), isPresented: $showOlder) {
            if !olderBest.isEmpty {
                Button(String(format: tr("fcpOpenIn"), olderBestLabel)) {
                    Engine.openInFinalCut(olderOut, app: olderBest)
                }
            }
            Button(tr("fcpOpenAnyway")) { Engine.openInFinalCut(olderOut, app: olderApp) }
            Button(tr("cancel"), role: .cancel) { }
        } message: {
            Text(olderText)
        }
        .alert(tr("preMissingTitle"), isPresented: $showMissingConfirm) {
            Button(tr("preContinue")) { startCopy(dry: false) }
            Button(tr("cancel"), role: .cancel) { }
        } message: {
            Text(String(format: tr("preMissingAsk"), pre.missing))
        }
        .onChange(of: preKey) { _ in refreshPreflight() }
        .onChange(of: engine.partialPath) { path in
            if let path = path { saveResume(lib: library, dest: dest, out: path) }
        }
        .onChange(of: pre.busy) { busy in
            if !busy && autoStart {
                autoStart = false
                if !engine.running { runCopy(dry: false) }
            }
        }
        .sheet(isPresented: $showExtStep) {
            ExtensionSheet(isDark: isDark, rtl: rtl) {
                extStepSeen = true
                showExtStep = false
                maybeShowWhatsNew()
            }
        }
        .sheet(isPresented: $showWhatsNew) {
            WhatsNewSheet(isDark: isDark, rtl: rtl, fromVersion: whatsNewFrom)
        }
        .onAppear {
            fcpApps = FinalCutApps.installed()
            DiagLog.add("launched · v" + UpdateChecker.currentVersion + " · macOS " + ProcessInfo.processInfo.operatingSystemVersionString)
            Engine.syncLanguage()
            if ExtensionInstaller.hasAppex {
                if !extStepSeen {
                    showExtStep = true
                } else {
                    // Later launches: offer again only while the panel is not registered.
                    ExtensionInstaller.checkRegistered { registered in
                        if !registered { showExtStep = true }
                    }
                }
            }
            consumePending()
            if !showExtStep { maybeShowWhatsNew() }
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("PALibraryDropped"))) { _ in
            consumePending()
        }
        .onChange(of: engine.state) { newValue in
            if newValue == .done && !engine.wasDryRun && !lastRunUnpack { clearResume() }
            if newValue == .failed { UIRecorder.problem("E-RUN-FAIL", "a run failed" + (engine.wasDryRun ? " (check only)" : ""), error: true) }
            if newValue == .done || newValue == .failed { DiagLog.add("run " + (newValue == .done ? "finished" : "failed") + (engine.wasDryRun ? " (check only)" : "")) }
            if newValue == .done && !engine.wasDryRun && !lastRunUnpack, let out = engine.outPath {
                let lib = (library as NSString).lastPathComponent
                let name = lib.hasSuffix(".fcpbundle") ? String(lib.dropLast(10)) : lib
                recents.add(RecentItem(path: out, name: name.isEmpty ? (out as NSString).lastPathComponent : name,
                                       date: Date(), sizeKB: pre.ready ? pre.sizeKB : 0,
                                       fcp: FinalCutApps.archiveVersion(outFolder: out) ?? "",
                                       verifiedOK: engine.verifyBad == 0 && !engine.hadWarnings,
                                       badFiles: engine.verifyBad))
            }
            if newValue == .done && pendingOpen {
                pendingOpen = false
                if let out = engine.outPath {
                    openLibrary(out)
                }
            }
        }
    }

    // The page for the selected sidebar item. It slides about 24 pt and fades when the
    // tab changes (a plain fade under Simple graphics).
    private var tabTransition: AnyTransition {
        if simpleGraphics { return AnyTransition.opacity }
        let dx: CGFloat = rtl ? -24 : 24
        let ins = AnyTransition.offset(x: dx, y: 0).combined(with: AnyTransition.opacity)
        let rem = AnyTransition.offset(x: -dx, y: 0).combined(with: AnyTransition.opacity)
        return AnyTransition.asymmetric(insertion: ins, removal: rem)
    }

    private var settingsTransition: AnyTransition {
        if simpleGraphics { return AnyTransition.opacity }
        return AnyTransition.opacity.combined(with: AnyTransition.scale(scale: 0.94))
    }

    @ViewBuilder private var tabContent: some View {
        if tab == 0 {
            VStack(spacing: 16) {
                if resumeAvailable { resumeCard }
                dropCard
                saveCard
                if !library.isEmpty && !dest.isEmpty { preflightCard }
                noteCard
                if encrypt { passwordCard }
                if showProgress { progressCard }
                buttons
            }
        } else if tab == 2 {
            VStack(spacing: 16) {
                unpackCard
                if showProgress { progressCard }
                linkRow
            }
        } else {
            VStack(spacing: 16) {
                recentList
            }
        }
    }

    // Shows the What's New screen once after each update. The very first
    // launch only records the version, so a fresh install shows nothing.
    private func maybeShowWhatsNew() {
        let v = UpdateChecker.currentVersion
        if lastLaunchedVersion.isEmpty {
            lastLaunchedVersion = v
        } else if lastLaunchedVersion != v {
            whatsNewFrom = lastLaunchedVersion
            lastLaunchedVersion = v
            showWhatsNew = true
        }
    }

    // MARK: pieces

    private var header: some View {
        HStack(spacing: 14) {
            Image(nsImage: NSApplication.shared.applicationIconImage ?? NSImage())
                .resizable()
                .frame(width: 54, height: 54)

            VStack(alignment: .leading, spacing: 2) {
                Text(tr("appName"))
                    .font(Hand.font(34))
                    .foregroundColor(Theme.text(isDark))
                Text(tr("tagline"))
                    .font(.system(size: 13))
                    .foregroundColor(Theme.subtext(isDark))
            }

            Spacer(minLength: 8)

            if recorder.recording {
                HStack(spacing: 5) {
                    Circle().fill(Color.red).frame(width: 8, height: 8)
                    Text(tr("recOn"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Theme.subtext(isDark))
                }
                .help(tr("recOnHelp"))
            }
        }
    }

    private var dropCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "arrow.down")
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 64, height: 46)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.tape))

            Text(tr("dropTitle"))
                .font(Hand.font(30))
                .foregroundColor(Theme.text(isDark))
                .multilineTextAlignment(.center)

            HStack(spacing: 6) {
                Text(tr("dropSub"))
                if !library.isEmpty {
                    Text("·")
                    Text((library as NSString).lastPathComponent)
                        .foregroundColor(Theme.text(isDark))
                }
            }
            .font(.system(size: 13))
            .foregroundColor(Theme.subtext(isDark))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
        .padding(.horizontal, 18)
        .background(CardFill(dark: isDark, radius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [8, 6]))
                .foregroundColor(isTargeted ? Theme.accent : Theme.accent.opacity(0.7))
        )
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .onTapGesture { pickLibrary() }
        .onDrop(of: [UTType.fileURL.identifier], isTargeted: $isTargeted) { providers in
            handleDrop(providers)
        }
    }

    private var saveCard: some View {
        PaperCard(dark: isDark) {
            VStack(alignment: .leading, spacing: 10) {
                Text(tr("saveTo"))
                    .font(Hand.font(22))
                    .foregroundColor(Theme.text(isDark))

                HStack(spacing: 12) {
                    Text(dest.isEmpty ? tr("noFolder") : dest)
                        .font(.system(size: 13))
                        .foregroundColor(dest.isEmpty ? Theme.subtext(isDark) : Theme.text(isDark))
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Spacer(minLength: 8)

                    Button(tr("choose")) { pickDest() }
                        .paButton(false)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var noteCard: some View {
        PaperCard(dark: isDark, padding: 12) {
            TextField(tr("notePlaceholder"), text: $note)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 13))
                .disabled(engine.running)
        }
    }

    private var passwordCard: some View {
        PaperCard(dark: isDark) {
            VStack(alignment: .leading, spacing: 8) {
                Text(tr("password"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.text(isDark))
                SecureField(tr("passwordHint"), text: $password)
                    .textFieldStyle(.roundedBorder)
                    .disabled(engine.running)
                Text(tr("encryptHint"))
                    .font(.system(size: 11))
                    .foregroundColor(Theme.subtext(isDark))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var progressCard: some View {
        PaperCard(dark: isDark) {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text(progressTitle)
                        .font(Hand.font(20))
                        .foregroundColor((engine.state == .failed || engine.hadWarnings)
                                         ? Color(red: 0.92, green: 0.45, blue: 0.40)
                                         : Theme.text(isDark))
                    Spacer(minLength: 8)
                    if engine.running, let eta = engine.etaSeconds {
                        Text(String(format: tr("etaLeft"), Engine.etaText(eta)))
                            .font(.system(size: 12))
                            .foregroundColor(Theme.subtext(isDark))
                    }
                    if engine.total > 0 {
                        Text("\(engine.done) / \(engine.total)")
                            .font(.system(size: 12).monospacedDigit())
                            .foregroundColor(Theme.subtext(isDark))
                    }
                }

                if engine.running && engine.total == 0 {
                    ProgressView()
                        .progressViewStyle(.linear)
                        .tint(Theme.accent)
                } else {
                    ProgressView(value: engine.fraction)
                        .progressViewStyle(.linear)
                        .tint(engine.state == .failed ? Color(red: 0.92, green: 0.45, blue: 0.40) : Theme.accent)
                }

                if let checked = engine.verifyChecked, checked > 0 || engine.verifyBad > 0, !engine.wasDryRun, !engine.running {
                    Text(engine.verifyBad == 0
                         ? String(format: tr("verifyOk"), checked)
                         : String(format: tr("verifyBad"), engine.verifyBad))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(engine.verifyBad == 0 ? Theme.subtext(isDark) : Color(red: 0.92, green: 0.45, blue: 0.40))
                }

                if let message = engine.lastMessage, !message.isEmpty {
                    Text(EngineText.localizeBlock(message))
                        .font(.system(size: 12))
                        .foregroundColor(Theme.subtext(isDark))
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var unpackCard: some View {
        PaperCard(dark: isDark) {
            VStack(alignment: .leading, spacing: 10) {
                Text(tr("unpackTitle"))
                    .font(Hand.font(22))
                    .foregroundColor(Theme.text(isDark))

                HStack(spacing: 12) {
                    Text(unpackImage.isEmpty ? tr("noImage") : (unpackImage as NSString).lastPathComponent)
                        .font(.system(size: 13))
                        .foregroundColor(unpackImage.isEmpty ? Theme.subtext(isDark) : Theme.text(isDark))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 8)
                    Button(tr("chooseImage")) {
                        if let path = Pickers.image() { unpackImage = path }
                    }
                    .paButton(false)
                }

                if !fcpApps.isEmpty {
                    HStack(spacing: 12) {
                        Text(tr("fcpOpenWith"))
                            .font(.system(size: 13))
                            .foregroundColor(Theme.text(isDark))
                        Picker("", selection: $fcpChoice) {
                            Text(tr("fcpAuto")).tag("")
                            ForEach(fcpApps) { app in
                                Text(app.label).tag(app.path)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 260)
                        Spacer(minLength: 0)
                    }
                }
                if !archiveInfo.isEmpty {
                    Text(archiveInfo)
                        .font(.system(size: 12))
                        .foregroundColor(Theme.subtext(isDark))
                }

                HStack(spacing: 12) {
                    Text(tr("saveTo"))
                        .font(.system(size: 13))
                        .foregroundColor(Theme.text(isDark))
                    Text(dest.isEmpty ? tr("needDest") : dest)
                        .font(.system(size: 12))
                        .foregroundColor(Theme.subtext(isDark))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 8)
                }

                HStack(spacing: 12) {
                    SecureField(tr("passwordIfAny"), text: $unpackPassword)
                        .textFieldStyle(.roundedBorder)
                    Button(tr("unpack")) { runUnpack() }
                        .paButton(true)
                        .disabled(unpackImage.isEmpty || dest.isEmpty || engine.running)
                }

                Text(tr("unpackHint"))
                    .font(.system(size: 11))
                    .foregroundColor(Theme.subtext(isDark))
                Text(tr("dropDmgHint"))
                    .font(.system(size: 11))
                    .foregroundColor(Theme.subtext(isDark))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var resumeAvailable: Bool {
        !resumeOut.isEmpty && !engine.running
            && FileManager.default.fileExists(atPath: resumeOut)
            && FileManager.default.fileExists(atPath: resumeLib)
    }

    private func saveResume(lib: String, dest: String, out: String) {
        resumeLib = lib; resumeDest = dest; resumeOut = out
        UserDefaults.standard.set(lib, forKey: "resumeLib")
        UserDefaults.standard.set(dest, forKey: "resumeDest")
        UserDefaults.standard.set(out, forKey: "resumeOut")
    }

    private func clearResume() { saveResume(lib: "", dest: "", out: "") }

    private var resumeCard: some View {
        PaperCard(dark: isDark) {
            VStack(alignment: .leading, spacing: 8) {
                Text(tr("resumeTitle"))
                    .font(Hand.font(22))
                    .foregroundColor(Theme.text(isDark))
                Text(String(format: tr("resumeBody"), (resumeLib as NSString).lastPathComponent))
                    .font(.system(size: 13))
                    .foregroundColor(Theme.subtext(isDark))
                HStack(spacing: 12) {
                    Button(tr("resumeGo")) { resumeNow() }
                        .paButton(true)
                    Button(tr("resumeForget")) { clearResume() }
                        .paButton(false)
                    Text(tr("resumeNote"))
                        .font(.system(size: 11.5))
                        .foregroundColor(Theme.subtext(isDark))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // Continues an interrupted archive in the same folder. Files already copied are skipped.
    private func resumeNow() {
        guard !engine.running else { return }
        guard FileManager.default.fileExists(atPath: resumeDest) else { notify(tr("resumeNoDrive")); return }
        if encrypt && password.isEmpty { notify(tr("needPass")); return }
        library = resumeLib
        dest = resumeDest
        startCopy(dry: false, resume: resumeOut)
    }

    private var recentList: some View {
        VStack(spacing: 12) {
            if recents.items.isEmpty {
                PaperCard(dark: isDark) {
                    Text(tr("recentEmpty"))
                        .font(.system(size: 13))
                        .foregroundColor(Theme.subtext(isDark))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            ForEach(recents.items) { item in
                recentRow(item)
            }
        }
    }

    private func recentRow(_ item: RecentItem) -> some View {
        let exists = FileManager.default.fileExists(atPath: item.path)
        let isImage = item.path.lowercased().hasSuffix(".dmg")
        return PaperCard(dark: isDark) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name)
                        .font(Hand.font(20))
                        .foregroundColor(Theme.text(isDark))
                        .lineLimit(1)
                    Text(recentDetail(item))
                        .font(.system(size: 12))
                        .foregroundColor(Theme.subtext(isDark))
                        .lineLimit(1)
                    Text(!exists ? tr("recentGone")
                         : (item.verifiedOK ? tr("recentVerified")
                            : String(format: tr("recentCheck"), item.badFiles)))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(!exists || !item.verifiedOK ? Color(red: 0.88, green: 0.55, blue: 0.24)
                                         : Color(red: 0.20, green: 0.67, blue: 0.35))
                }
                Spacer(minLength: 8)
                Button(tr("showInFinder")) { Engine.reveal(item.path) }
                    .paButton(false)
                    .disabled(!exists)
                if !isImage {
                    Button(tr("recentOpen")) { openLibrary(item.path) }
                        .paButton(false)
                        .disabled(!exists)
                }
                Button(tr("recentForget")) { recents.remove(item) }
                    .buttonStyle(.link)
            }
        }
    }

    private func recentDetail(_ item: RecentItem) -> String {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        var parts = [f.string(from: item.date)]
        if item.sizeKB > 0 { parts.append(Preflight.format(kb: item.sizeKB)) }
        if !item.fcp.isEmpty { parts.append("Final Cut Pro " + item.fcp) }
        return parts.joined(separator: "  ·  ")
    }

    private var preKey: String {
        "\(library)|\(dest)|\(deepCheck)|\(inclFonts)|\(inclTemplates)|\(usedOnly)"
    }

    private func refreshPreflight() {
        if library.isEmpty || dest.isEmpty { pre.reset(); return }
        pre.run(library: library, dest: dest, deep: deepCheck, fonts: inclFonts,
                templates: inclTemplates, usedOnly: usedOnly)
    }

    private var preflightCard: some View {
        PaperCard(dark: isDark) {
            VStack(alignment: .leading, spacing: 8) {
                Text(tr("preTitle"))
                    .font(Hand.font(22))
                    .foregroundColor(Theme.text(isDark))
                if pre.busy {
                    Text(tr("preChecking"))
                        .font(.system(size: 13))
                        .foregroundColor(Theme.subtext(isDark))
                } else if pre.ready {
                    Text(String(format: tr("preSize"), Preflight.format(kb: pre.sizeKB)))
                        .font(.system(size: 13))
                        .foregroundColor(Theme.text(isDark))
                    Text(String(format: tr("preFree"), Preflight.format(kb: pre.freeKB)))
                        .font(.system(size: 13))
                        .foregroundColor(Theme.subtext(isDark))
                    if pre.notEnoughSpace {
                        Text(tr("preNoSpace"))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Color(red: 0.92, green: 0.45, blue: 0.40))
                    }
                    if pre.missing == 0 {
                        Text(tr("preAllOk"))
                            .font(.system(size: 13))
                            .foregroundColor(Theme.subtext(isDark))
                    } else {
                        Text(String(format: tr("preMissing"), pre.missing))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Color(red: 0.92, green: 0.45, blue: 0.40))
                        ForEach(pre.missingNames, id: \.self) { name in
                            Text(name)
                                .font(.system(size: 12))
                                .foregroundColor(Theme.subtext(isDark))
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        if pre.missing > pre.missingNames.count {
                            Text(String(format: tr("preMore"), pre.missing - pre.missingNames.count))
                                .font(.system(size: 12))
                                .foregroundColor(Theme.subtext(isDark))
                        }
                    }
                } else {
                    Text(tr("preFailed"))
                        .font(.system(size: 13))
                        .foregroundColor(Theme.subtext(isDark))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // The run buttons plus the small links, for the Archive tab.
    private var buttons: some View {
        HStack(spacing: 12) {
            Button(action: { runCopy(dry: true) }) {
                Text(tr("checkFirst")).frame(minWidth: 100)
            }
            .paButton(false)
            .controlSize(.large)
            .disabled(!canRun)

            Button(action: { runCopy(dry: false) }) {
                Text(tr("startCopy")).frame(minWidth: 120)
            }
            .paButton(true)
            .controlSize(.large)
            .disabled(!canRun)

            Spacer(minLength: 8)

            links
        }
    }

    // The small links alone, centered, for the Unpack tab.
    private var linkRow: some View {
        HStack(spacing: 12) {
            Spacer(minLength: 0)
            links
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder private var links: some View {
        Button(tr("report")) { showReport = true }
            .buttonStyle(.link)
            .disabled(engine.fullLog.isEmpty)

        Button(tr("log")) { showLog = true }
            .buttonStyle(.link)
            .disabled(engine.fullLog.isEmpty)

        if let out = engine.outPath {
            Button(tr("showInFinder")) { Engine.reveal(out) }
                .buttonStyle(.link)
        }
    }

    // Smoothly opens or closes the Settings sheet. Opacity and scale only.
    private func setSettings(_ show: Bool) {
        let closing = Animation.easeIn(duration: 0.28)
        let chosen: Animation = (show || simpleGraphics) ? GFX.current : closing
        withAnimation(chosen) {
            showSettings = show
        }
    }

    // MARK: actions

    private func pickLibrary() {
        if let path = Pickers.library(start: library) {
            setLibrary(path)
        }
    }

    private func pickDest() {
        if let path = Pickers.folder(start: dest) {
            dest = path
        }
    }

    // Requests that came from the Final Cut panel or the Dock icon.
    private func consumePending() {
        if let path = Shared.pendingOpenPath {
            Shared.pendingOpenPath = nil
            fcpOverride = Shared.pendingFCP
            Shared.pendingFCP = nil
            NSApp.activate(ignoringOtherApps: true)
            openLibrary(path)
        }
        if let path = Shared.pendingLibrary {
            let force = Shared.pendingStart
            Shared.pendingLibrary = nil
            Shared.pendingStart = false
            fcpOverride = Shared.pendingFCP
            Shared.pendingFCP = nil
            if force { tab = 0; NSApp.activate(ignoringOtherApps: true) }
            setLibrary(path, fromDrop: true, force: force)
        }
    }

    private func setLibrary(_ path: String, fromDrop: Bool = false, force: Bool = false) {
        if path.lowercased().hasSuffix(".dmg") {
            // A packed archive: unpack it into the Save to folder and open the library.
            unpackImage = path
            runUnpack()
        } else if path.hasSuffix(".fcpbundle") {
            let same = (library == path)
            library = path
            if fromDrop && (dropStart || force) && !engine.running {
                if dest.isEmpty {
                    notify(tr("needDest"))
                } else if encrypt && password.isEmpty {
                    notify(tr("needPass"))
                } else {
                    autoStart = true
                    if same { refreshPreflight() }
                }
            }
        } else {
            notify(tr("notLib"))
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        guard provider.canLoadObject(ofClass: URL.self) else { return false }
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            guard let url = url else { return }
            DispatchQueue.main.async {
                setLibrary(url.path, fromDrop: true)
            }
        }
        return true
    }

    private func runCopy(dry: Bool) {
        guard !library.isEmpty else { notify(tr("needLib")); return }
        guard !dest.isEmpty else { notify(tr("needDest")); return }
        if encrypt && !dry && password.isEmpty { notify(tr("needPass")); return }

        if !dry && pre.ready && pre.missing > 0 && !showMissingConfirm {
            showMissingConfirm = true
            return
        }
        startCopy(dry: dry)
    }

    private func startCopy(dry: Bool, resume: String = "") {
        pendingOpen = openAfter && !dry
        lastRunUnpack = false

        let config = ArchiveConfig(library: library,
                                   dest: dest,
                                   note: note,
                                   lang: lang,
                                   deep: deepCheck,
                                   encrypt: encrypt,
                                   password: password,
                                   includeFonts: inclFonts,
                                   includeTemplates: inclTemplates,
                                   usedOnly: usedOnly,
                                   packOne: packOne,
                                   dryRun: dry,
                                   resume: resume)
        engine.start(config)
    }

    // Opens an unpacked library in the chosen Final Cut app. A library saved by a newer
    // Final Cut cannot be opened by an older one, so warn instead of failing silently.
    private func openLibrary(_ out: String) {
        let apps = FinalCutApps.installed()
        fcpApps = apps
        var chosen: FCPApp? = nil
        if let path = fcpOverride { chosen = apps.first { $0.path == path } }
        if chosen == nil, !fcpChoice.isEmpty { chosen = apps.first { $0.path == fcpChoice } }
        if chosen == nil { chosen = apps.first { $0.name == "Final Cut Pro" } ?? apps.first }
        fcpOverride = nil
        let made = FinalCutApps.archiveVersion(outFolder: out)
        archiveInfo = made.map { String(format: tr("fcpMadeWith"), $0) } ?? ""
        guard let app = chosen else {
            notify(String(format: tr("fcpNone"), out))
            return
        }
        if let made = made, FinalCutApps.compare(app.version, made) < 0 {
            olderOut = out
            olderApp = app.path
            let better = apps.first { FinalCutApps.compare($0.version, made) >= 0 }
            olderBest = better?.path ?? ""
            olderBestLabel = better?.label ?? ""
            olderText = String(format: tr("fcpOlderAsk"), made, app.label)
                + "\n\n" + (better == nil ? tr("fcpNoNewer") : tr("fcpHaveNewer"))
            showOlder = true
        } else {
            Engine.openInFinalCut(out, app: app.path)
        }
    }

    private func runUnpack() {
        tab = 2
        guard !unpackImage.isEmpty else { return }
        guard !dest.isEmpty else { notify(tr("needDest")); return }
        guard !engine.running else { return }
        pendingOpen = openAfterUnpack
        lastRunUnpack = true
        engine.startUnpack(image: unpackImage, to: dest, password: unpackPassword, lang: lang)
    }

    private func notify(_ text: String) {
        alertText = text
        showAlert = true
    }
}
