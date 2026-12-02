// Copyright © 2026 Magdy Matbooly

import SwiftUI

// The version history model, shared between the Changelog sheet and the
// What's New screen. Newest version first. Each entry is grouped
// (New / Improved / Fixed) and tagged with the area it touches
// (App / Extension / System).
enum ChangelogCat { case added, improved, fixed }
enum ChangelogArea { case app, ext, sys }
struct ChangelogChange { let key: String; let area: ChangelogArea }
struct ChangelogSection { let cat: ChangelogCat; let changes: [ChangelogChange] }
struct ChangelogRelease { let version: String; let sections: [ChangelogSection] }

enum ChangelogData {
    static let releases: [ChangelogRelease] = [
        ChangelogRelease(version: "1.1", sections: [
            ChangelogSection(cat: .added, changes: [
                ChangelogChange(key: "cl11a", area: .sys),
                ChangelogChange(key: "cl051a", area: .ext),
                ChangelogChange(key: "cl051b", area: .ext),
                ChangelogChange(key: "cl051c", area: .ext),
                ChangelogChange(key: "cl051g", area: .app),
                ChangelogChange(key: "cl051i", area: .app),
                ChangelogChange(key: "cl051t", area: .app),
                ChangelogChange(key: "cl051u", area: .app),
                ChangelogChange(key: "cl051x", area: .app)
            ]),
            ChangelogSection(cat: .improved, changes: [
                ChangelogChange(key: "cl051d", area: .ext),
                ChangelogChange(key: "cl051f", area: .ext),
                ChangelogChange(key: "cl051j", area: .app),
                ChangelogChange(key: "cl051h", area: .app),
                ChangelogChange(key: "cl051o", area: .app),
                ChangelogChange(key: "cl051p", area: .app),
                ChangelogChange(key: "cl051q", area: .app),
                ChangelogChange(key: "cl051r", area: .app),
                ChangelogChange(key: "cl07a", area: .app),
                ChangelogChange(key: "cl051v", area: .app),
                ChangelogChange(key: "cl051w", area: .app),
                ChangelogChange(key: "cl051k", area: .sys),
                ChangelogChange(key: "cl051l", area: .sys),
                ChangelogChange(key: "cl051m", area: .sys),
                ChangelogChange(key: "cl051n", area: .sys)
            ]),
            ChangelogSection(cat: .fixed, changes: [
                ChangelogChange(key: "cl051e", area: .ext)
            ])
        ]),
        ChangelogRelease(version: "1.0.1", sections: [
            ChangelogSection(cat: .added, changes: [
                ChangelogChange(key: "cl101a", area: .app)
            ])
        ]),
        ChangelogRelease(version: "1.0", sections: [
            ChangelogSection(cat: .added, changes: [
                ChangelogChange(key: "cl05a", area: .app),
                ChangelogChange(key: "cl05b", area: .app),
                ChangelogChange(key: "cl05c", area: .app),
                ChangelogChange(key: "cl05d", area: .ext)
            ]),
            ChangelogSection(cat: .improved, changes: [
                ChangelogChange(key: "cl05e", area: .app),
                ChangelogChange(key: "cl05f", area: .app),
                ChangelogChange(key: "cl05g", area: .app),
                ChangelogChange(key: "cl05h", area: .app),
                ChangelogChange(key: "cl05i", area: .app)
            ]),
            ChangelogSection(cat: .fixed, changes: [
                ChangelogChange(key: "cl05j", area: .ext),
                ChangelogChange(key: "cl05k", area: .app)
            ])
        ]),
        ChangelogRelease(version: "0.4.4", sections: [
            ChangelogSection(cat: .added, changes: [
                ChangelogChange(key: "cl044d", area: .app),
                ChangelogChange(key: "cl044e", area: .app),
                ChangelogChange(key: "cl044f", area: .app),
                ChangelogChange(key: "cl044g", area: .app),
                ChangelogChange(key: "cl044h", area: .app),
                ChangelogChange(key: "cl044i", area: .app)
            ]),
            ChangelogSection(cat: .improved, changes: [
                ChangelogChange(key: "cl044j", area: .app),
                ChangelogChange(key: "cl044b", area: .app)
            ]),
            ChangelogSection(cat: .fixed, changes: [
                ChangelogChange(key: "cl044c", area: .ext),
                ChangelogChange(key: "cl044a", area: .app)
            ])
        ]),
        ChangelogRelease(version: "0.4.3", sections: [
            ChangelogSection(cat: .improved, changes: [
                ChangelogChange(key: "cl043b", area: .app),
                ChangelogChange(key: "cl043c", area: .app),
                ChangelogChange(key: "cl043f", area: .ext),
                ChangelogChange(key: "cl043g", area: .app)
            ]),
            ChangelogSection(cat: .fixed, changes: [
                ChangelogChange(key: "cl043a", area: .app),
                ChangelogChange(key: "cl043d", area: .app),
                ChangelogChange(key: "cl043e", area: .ext)
            ])
        ]),
        ChangelogRelease(version: "0.4.2", sections: [
            ChangelogSection(cat: .improved, changes: [
                ChangelogChange(key: "cl042a", area: .app)
            ]),
            ChangelogSection(cat: .fixed, changes: [
                ChangelogChange(key: "cl042b", area: .app)
            ])
        ]),
        ChangelogRelease(version: "0.4.1", sections: [
            ChangelogSection(cat: .fixed, changes: [
                ChangelogChange(key: "cl041a", area: .sys),
                ChangelogChange(key: "cl041b", area: .app)
            ])
        ]),
        ChangelogRelease(version: "0.4", sections: [
            ChangelogSection(cat: .added, changes: [
                ChangelogChange(key: "cl04a", area: .app),
                ChangelogChange(key: "cl04b", area: .app),
                ChangelogChange(key: "cl04c", area: .app)
            ]),
        ]),
        ChangelogRelease(version: "0.3", sections: [
            ChangelogSection(cat: .improved, changes: [
                ChangelogChange(key: "cl03d", area: .app),
                ChangelogChange(key: "cl03f", area: .app),
                ChangelogChange(key: "cl03g", area: .ext)
            ]),
            ChangelogSection(cat: .fixed, changes: [
                ChangelogChange(key: "cl03a", area: .ext),
                ChangelogChange(key: "cl03b", area: .app),
                ChangelogChange(key: "cl03c", area: .app),
                ChangelogChange(key: "cl03e", area: .app)
            ])
        ]),
        ChangelogRelease(version: "0.2", sections: [
            ChangelogSection(cat: .added, changes: [
                ChangelogChange(key: "cl02a", area: .app),
                ChangelogChange(key: "cl02b", area: .app),
                ChangelogChange(key: "cl02d", area: .app),
                ChangelogChange(key: "cl02e", area: .app),
                ChangelogChange(key: "cl02g", area: .app),
                ChangelogChange(key: "cl02h", area: .app),
                ChangelogChange(key: "cl02i", area: .ext),
                ChangelogChange(key: "cl02j", area: .ext),
                ChangelogChange(key: "cl02k", area: .app),
                ChangelogChange(key: "cl02l", area: .app),
                ChangelogChange(key: "cl02m", area: .sys),
                ChangelogChange(key: "cl02p", area: .app),
                ChangelogChange(key: "cl02q", area: .app),
                ChangelogChange(key: "cl02s", area: .app),
                ChangelogChange(key: "cl02u", area: .app),
                ChangelogChange(key: "cl02v", area: .app),
                ChangelogChange(key: "cl02w", area: .sys),
                ChangelogChange(key: "cl02x", area: .ext),
                ChangelogChange(key: "cl02y", area: .app)
            ]),
            ChangelogSection(cat: .improved, changes: [
                ChangelogChange(key: "cl02c", area: .sys),
                ChangelogChange(key: "cl02f", area: .app),
                ChangelogChange(key: "cl02n", area: .app),
                ChangelogChange(key: "cl02o", area: .app),
                ChangelogChange(key: "cl02r", area: .sys),
                ChangelogChange(key: "cl02t", area: .app),
                ChangelogChange(key: "cl02z", area: .app)
            ])
        ]),
        ChangelogRelease(version: "0.1", sections: [
            ChangelogSection(cat: .added, changes: [
                ChangelogChange(key: "cl01a", area: .app),
                ChangelogChange(key: "cl01b", area: .sys),
                ChangelogChange(key: "cl01c", area: .app)
            ])
        ])
    ]

    static func catKey(_ cat: ChangelogCat) -> String {
        switch cat {
        case .added: return "clCatNew"
        case .improved: return "clCatImproved"
        case .fixed: return "clCatFixed"
        }
    }

    static func areaKey(_ area: ChangelogArea) -> String {
        switch area {
        case .app: return "clAreaApp"
        case .ext: return "clAreaExt"
        case .sys: return "clAreaSys"
        }
    }

    static func areaColor(_ area: ChangelogArea) -> Color {
        switch area {
        case .app: return Theme.accent
        case .ext: return Color(red: 0.08, green: 0.72, blue: 0.65)
        case .sys: return Color(red: 0.85, green: 0.64, blue: 0.0)
        }
    }

    static func catColor(_ cat: ChangelogCat) -> Color {
        switch cat {
        case .added: return Color(red: 0.12, green: 0.62, blue: 0.33)
        case .improved: return Color(red: 0.11, green: 0.49, blue: 0.84)
        case .fixed: return Color(red: 0.91, green: 0.35, blue: 0.05)
        }
    }

    // The coloured pill for New / Improved / Fixed.
    static func catChip(_ cat: ChangelogCat, size: CGFloat) -> some View {
        Text(tr(catKey(cat)))
            .font(.system(size: size, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 2)
            .background(Capsule().fill(catColor(cat)))
    }

    static func areaTag(_ area: ChangelogArea) -> some View {
        Text(tr(areaKey(area)))
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(areaColor(area))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(areaColor(area).opacity(0.16)))
            .overlay(Capsule().strokeBorder(areaColor(area).opacity(0.4), lineWidth: 0.5))
    }
}

struct ChangelogSheet: View {
    let isDark: Bool
    let rtl: Bool
    @Environment(\.dismiss) private var dismiss

    private var current: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.4"
    }

    var body: some View {
        ZStack {
            GridBackground(dark: isDark).ignoresSafeArea()
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(tr("changelogTitle"))
                            .font(Hand.font(26))
                            .foregroundColor(Theme.text(isDark))
                        ForEach(ChangelogData.releases, id: \.version) { rel in
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text(tr("version") + " " + rel.version)
                                        .font(.system(size: 15, weight: .semibold))
                                    if rel.version == current {
                                        Text(tr("clNewest"))
                                            .font(.system(size: 11))
                                            .foregroundColor(Theme.subtext(isDark))
                                    }
                                }
                                ForEach(Array(rel.sections.enumerated()), id: \.offset) { _, section in
                                    VStack(alignment: .leading, spacing: 6) {
                                        ChangelogData.catChip(section.cat, size: 12)
                                        ForEach(section.changes, id: \.key) { change in
                                            HStack(alignment: .top, spacing: 8) {
                                                ChangelogData.areaTag(change.area)
                                                    .padding(.top, 1)
                                                Text(tr(change.key))
                                                    .font(.system(size: 13))
                                                    .foregroundColor(Theme.text(isDark))
                                                    .fixedSize(horizontal: false, vertical: true)
                                                    .frame(maxWidth: .infinity, alignment: .leading)
                                            }
                                        }
                                    }
                                }
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Theme.card(isDark))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(Theme.cardBorder(isDark), lineWidth: 1)
                            )
                        }
                    }
                    .padding(22)
                }
                HStack {
                    Spacer()
                    Button(tr("done")) { dismiss() }
                        .paButton(true)
                        .controlSize(.large)
                        .keyboardShortcut(.cancelAction)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
            }
        }
        .frame(width: 560, height: 560)
        .environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
    }
}

// The changelog inside the Settings Updates card: collapsed by default,
// shows the last two releases, with a link to expand the full history.
struct ChangelogInline: View {
    let isDark: Bool
    @State private var open = false
    @State private var showAll = false

    private var current: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.4"
    }

    private var shown: [ChangelogRelease] {
        showAll ? ChangelogData.releases : Array(ChangelogData.releases.prefix(2))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()
            Button {
                open.toggle()
            } label: {
                HStack {
                    Text(tr("changelog"))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.text(isDark))
                    Spacer()
                    Image(systemName: open ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Theme.subtext(isDark))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if open {
                ForEach(shown, id: \.version) { rel in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Text(rel.version)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Theme.text(isDark))
                            if rel.version == current {
                                Text(tr("clNewest"))
                                    .font(.system(size: 11))
                                    .foregroundColor(Theme.subtext(isDark))
                            }
                        }
                        ForEach(Array(rel.sections.enumerated()), id: \.offset) { _, section in
                            VStack(alignment: .leading, spacing: 5) {
                                ChangelogData.catChip(section.cat, size: 11)
                                ForEach(section.changes, id: \.key) { change in
                                    HStack(alignment: .top, spacing: 8) {
                                        ChangelogData.areaTag(change.area)
                                            .padding(.top, 1)
                                        Text(tr(change.key))
                                            .font(.system(size: 12))
                                            .foregroundColor(Theme.text(isDark))
                                            .fixedSize(horizontal: false, vertical: true)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                }
                            }
                        }
                    }
                }
                if ChangelogData.releases.count > 2 {
                    Button(tr(showAll ? "clShowLess" : "clShowAll")) { showAll.toggle() }
                        .buttonStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundColor(Theme.accent)
                }
            }
        }
    }
}
