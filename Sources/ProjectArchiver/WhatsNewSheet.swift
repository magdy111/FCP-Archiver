// Copyright © 2026 Magdy Matbooly

import SwiftUI

// Shown once on the first launch after an update. Same shape as the
// RyzenStatus What's New window: a sidebar with the version pill and the
// feature areas (a dot on the ones that changed), and a main side with the
// summary, or the chosen area's entries. In Arabic the sidebar sits on the
// right, the way macOS mirrors these windows.
struct WhatsNewSheet: View {
    let isDark: Bool
    let rtl: Bool
    let fromVersion: String
    var previewVersion: String? = nil   // set when shown from the update card: the version that is available
    @Environment(\.dismiss) private var dismiss
    @State private var selected: ChangelogArea? = nil

    private var version: String { previewVersion ?? UpdateChecker.currentVersion }

    private var release: ChangelogRelease? {
        ChangelogData.releases.first(where: { $0.version == version }) ?? ChangelogData.releases.first
    }

    private var changeCount: Int {
        release?.sections.reduce(0) { $0 + $1.changes.count } ?? 0
    }

    private let areaOrder: [ChangelogArea] = [.app, .ext, .sys]

    private func changes(for area: ChangelogArea) -> [ChangelogChange] {
        guard let release = release else { return [] }
        return release.sections.flatMap { $0.changes }.filter { $0.area == area }
    }

    private var changedAreas: [ChangelogArea] {
        areaOrder.filter { !changes(for: $0).isEmpty }
    }

    private var unchangedAreas: [ChangelogArea] {
        areaOrder.filter { changes(for: $0).isEmpty }
    }

    var body: some View {
        ZStack {
            GridBackground(dark: isDark).ignoresSafeArea()
            HStack(spacing: 0) {
                sidebar
                mainPane
            }
        }
        .frame(width: 720, height: 480)
        .environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 9) {
                Image(nsImage: NSApplication.shared.applicationIconImage ?? NSImage())
                    .resizable()
                    .frame(width: 26, height: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(tr("appName"))
                        .font(.system(size: 13, weight: .bold))
                    Text(version + " · " + String(format: tr(previewVersion == nil ? "wnUpdatedFrom" : "wnYouHave"), fromVersion))
                        .font(.system(size: 11))
                        .opacity(0.85)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Theme.accent)
            )
            .foregroundColor(.white)

            Text(tr("wnSections"))
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(Theme.subtext(isDark))
                .padding(.top, 14)
                .padding(.horizontal, 4)

            ForEach(changedAreas, id: \.self) { area in
                sidebarItem(area, changed: true)
            }

            if !unchangedAreas.isEmpty {
                Text(tr("wnNoChanges"))
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(Theme.subtext(isDark))
                    .padding(.top, 14)
                    .padding(.horizontal, 4)
                ForEach(unchangedAreas, id: \.self) { area in
                    sidebarItem(area, changed: false)
                }
            }

            Spacer()
        }
        .padding(12)
        .frame(width: 235)
        .background(Theme.subtext(isDark).opacity(0.08))
    }

    private func sidebarItem(_ area: ChangelogArea, changed: Bool) -> some View {
        let isSelected = selected == area && changed
        return Button {
            selected = isSelected ? nil : (changed ? area : nil)
        } label: {
            HStack(spacing: 9) {
                Text(String(tr(ChangelogData.areaKey(area)).prefix(1)))
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 20, height: 20)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(ChangelogData.areaColor(area))
                    )
                Text(tr(ChangelogData.areaKey(area)))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.text(isDark))
                Spacer()
                if changed {
                    Circle()
                        .fill(Theme.accent)
                        .frame(width: 7, height: 7)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isSelected ? Theme.card(isDark) : Color.clear)
            )
        }
        .buttonStyle(.plain)
        .opacity(changed ? 1 : 0.45)
        .disabled(!changed)
    }

    private var mainPane: some View {
        VStack(spacing: 0) {
            if let area = selected {
                areaDetail(area)
            } else {
                summary
            }
            HStack {
                Spacer()
                Button(tr("done")) { dismiss() }
                    .paButton(true)
                    .controlSize(.large)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var summary: some View {
        VStack(spacing: 6) {
            Spacer()
            Image(nsImage: NSApplication.shared.applicationIconImage ?? NSImage())
                .resizable()
                .frame(width: 62, height: 62)
            Text(tr("appName") + " " + version)
                .font(Hand.font(24))
                .foregroundColor(Theme.text(isDark))
            Text(String(format: tr("wnUpdatedFrom"), fromVersion))
                .font(.system(size: 12))
                .foregroundColor(Theme.subtext(isDark))
            Text("\(changeCount)")
                .font(.system(size: 46, weight: .bold))
                .foregroundColor(Theme.text(isDark))
                .padding(.top, 8)
            Text(String(format: tr("wnChanges"), changeCount))
                .font(.system(size: 13))
                .foregroundColor(Theme.subtext(isDark))
            Text(tr("cl04Summary"))
                .font(.system(size: 13))
                .foregroundColor(Theme.text(isDark))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 400)
                .padding(.top, 8)
            Text(tr("wnHint"))
                .font(.system(size: 12))
                .foregroundColor(Theme.subtext(isDark))
                .padding(.top, 6)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 40)
    }

    private func areaDetail(_ area: ChangelogArea) -> some View {
        let entries = changes(for: area)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ChangelogData.areaTag(area)
                Text(tr("version") + " " + version)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.subtext(isDark))
            }
            .padding(.top, 18)
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(entries, id: \.key) { change in
                        Text(tr(change.key))
                            .font(.system(size: 13))
                            .foregroundColor(Theme.text(isDark))
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Theme.card(isDark))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(Theme.cardBorder(isDark), lineWidth: 1)
                            )
                    }
                }
            }
        }
        .padding(.horizontal, 18)
    }
}
