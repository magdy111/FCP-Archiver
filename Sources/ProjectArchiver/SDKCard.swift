// Copyright © 2026 Magdy Matbooly

import SwiftUI
import AppKit
import UniformTypeIdentifiers

// The Workflow Extension SDK card (Settings). Only people who build the app
// from source need Apple's SDK; the ready-made app already includes the panel.
// Apple has no direct download link that works without signing in, so the card
// opens Apple's download page, then opens a downloaded .pkg in Installer.app,
// which asks for the admin password itself.
struct SDKCardView: View {
    let isDark: Bool
    @State private var installed = SDKCardView.sdkInstalled()

    static func sdkInstalled() -> Bool {
        FileManager.default.fileExists(atPath: "/Library/Developer/SDKs/WorkflowExtensionSDK.sdk")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(tr("sdkTitle"))
                    .font(Hand.font(22))
                    .foregroundColor(Theme.text(isDark))
                Spacer()
                HStack(spacing: 6) {
                    Circle()
                        .fill(installed ? Color.green : Color.orange)
                        .frame(width: 8, height: 8)
                    Text(tr(installed ? "sdkInstalled" : "sdkMissing"))
                        .font(.system(size: 12))
                        .foregroundColor(Theme.subtext(isDark))
                }
            }
            Text(tr("sdkBody"))
                .font(.system(size: 13))
                .foregroundColor(Theme.text(isDark))
                .fixedSize(horizontal: false, vertical: true)
            ForEach(1...4, id: \.self) { n in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(n).")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Theme.accent)
                    Text(tr("sdkStep\(n)"))
                        .font(.system(size: 12))
                        .foregroundColor(Theme.text(isDark))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 10) {
                Button(tr("sdkOpen")) {
                    if let url = URL(string: "https://developer.apple.com/download/all/?q=Workflow%20Extensions") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .paButton(true)
                Button(tr("sdkInstall")) { pickAndOpenPkg() }
                    .paButton(false)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { installed = SDKCardView.sdkInstalled() }
    }

    // Lets the user pick the downloaded .pkg and opens it in Installer.app.
    private func pickAndOpenPkg() {
        let panel = NSOpenPanel()
        panel.message = tr("sdkPick")
        if let pkg = UTType(filenameExtension: "pkg") {
            panel.allowedContentTypes = [pkg]
        }
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            NSWorkspace.shared.open(url)
        }
    }
}
