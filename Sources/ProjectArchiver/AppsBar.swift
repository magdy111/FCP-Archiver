// Copyright © 2026 Magdy Matbooly

import SwiftUI
import AppKit

// One supported editing app: what to look for on disk, what its projects are called.
// Only apps found on this Mac are ever shown; nothing is listed greyed out.
struct EditingApp: Identifiable, Hashable {
    enum Company: Int, CaseIterable {
        case apple = 0, blackmagic, adobe

        var label: String {
            switch self {
            case .apple: return "Apple"
            case .blackmagic: return "Blackmagic Design"
            case .adobe: return "Adobe"
            }
        }
    }

    var id: String
    var name: String
    var company: Company
    var exts: [String]
    var path: String
    var version: String

    // The real icon, read from the installed app itself, never shipped artwork.
    var icon: NSImage { NSWorkspace.shared.icon(forFile: path) }
}

struct ProjectItem: Identifiable, Hashable {
    var path: String
    var name: String
    var date: Date?
    var size: Int64?
    var id: String { path }
}

enum EditingApps {
    struct Spec {
        var id: String
        var name: String
        var company: EditingApp.Company
        var prefixes: [String]
        var exts: [String]
    }

    // The apps the bar knows about, in the order they sit inside each company.
    static let specs: [Spec] = [
        Spec(id: "fcp", name: "Final Cut Pro", company: .apple,
             prefixes: ["com.apple.FinalCut"], exts: ["fcpbundle"]),
        Spec(id: "resolve", name: "DaVinci Resolve", company: .blackmagic,
             prefixes: ["com.blackmagic-design.DaVinciResolve"], exts: ["drp"]),
        Spec(id: "ae", name: "After Effects", company: .adobe,
             prefixes: ["com.adobe.AfterEffects"], exts: ["aep", "aepx"]),
        Spec(id: "premiere", name: "Premiere Pro", company: .adobe,
             prefixes: ["com.adobe.PremierePro"], exts: ["prproj"]),
    ]

    // Every installed app, in catalog order. Adobe installs its apps one level deep,
    // so a folder of apps is looked into as well. Nothing outside /Applications and
    // ~/Applications is touched.
    static func installed() -> [EditingApp] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        var bundles: [(path: String, id: String, version: String)] = []
        for root in ["/Applications", home + "/Applications"] {
            guard let items = try? fm.contentsOfDirectory(atPath: root) else { continue }
            for item in items {
                var paths: [String] = []
                if item.hasSuffix(".app") {
                    paths.append(root + "/" + item)
                } else if let inner = try? fm.contentsOfDirectory(atPath: root + "/" + item) {
                    for sub in inner where sub.hasSuffix(".app") {
                        paths.append(root + "/" + item + "/" + sub)
                    }
                }
                for p in paths {
                    guard let info = NSDictionary(contentsOfFile: p + "/Contents/Info.plist"),
                          let bid = info["CFBundleIdentifier"] as? String else { continue }
                    let ver = (info["CFBundleShortVersionString"] as? String) ?? "?"
                    bundles.append((p, bid, ver))
                }
            }
        }
        var found: [EditingApp] = []
        for spec in specs {
            let hits = bundles.filter { b in spec.prefixes.contains { b.id.hasPrefix($0) } }
            guard let best = hits.max(by: { FinalCutApps.compare($0.version, $1.version) < 0 }) else { continue }
            found.append(EditingApp(id: spec.id, name: spec.name, company: spec.company,
                                    exts: spec.exts, path: best.path, version: best.version))
        }
        return found
    }

    // Projects sitting in one folder: the folder itself and two levels inside it, so a
    // tidy Projects/Client/ layout is covered without walking a whole drive.
    static func projects(in folder: String, exts: [String]) -> [ProjectItem] {
        guard !folder.isEmpty else { return [] }
        let fm = FileManager.default
        let want = exts.map { "." + $0.lowercased() }
        guard let en = fm.enumerator(at: URL(fileURLWithPath: folder),
                                     includingPropertiesForKeys: [.contentModificationDateKey],
                                     options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return [] }
        var found: [ProjectItem] = []
        for case let url as URL in en {
            if en.level > 2 {
                en.skipDescendants()
                continue
            }
            let name = url.lastPathComponent
            let lower = name.lowercased()
            guard want.contains(where: { lower.hasSuffix($0) }) else { continue }
            let values = try? url.resourceValues(forKeys: [.contentModificationDateKey])
            found.append(ProjectItem(path: url.path,
                                     name: (name as NSString).deletingPathExtension,
                                     date: values?.contentModificationDate,
                                     size: nil))
            if found.count >= 400 { break }
        }
        return found.sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
    }

    // Bytes inside a project, summed off the main thread. A library with a huge number
    // of files gives up rather than holding the row, and the row simply shows no size.
    static func size(of path: String, limit: Int = 120_000) -> Int64? {
        let fm = FileManager.default
        guard let en = fm.enumerator(atPath: path) else { return nil }
        var total: Int64 = 0
        var count = 0
        for case let rel as String in en {
            count += 1
            if count > limit { return nil }
            if let attrs = try? fm.attributesOfItem(atPath: path + "/" + rel),
               let size = attrs[.size] as? NSNumber {
                total += size.int64Value
            }
        }
        return total
    }
}

// The bar of apps the Mac has, and the projects of the chosen one. Final Cut always
// reads ~/Movies. The other three have no default folder, so each asks for one folder
// once and remembers it.
struct AppsBar: View {
    var dark: Bool
    var onArchive: (String) -> Void

    @AppStorage("folderPremiere") private var folderPremiere = ""
    @AppStorage("folderAE") private var folderAE = ""
    @AppStorage("folderResolve") private var folderResolve = ""

    @State private var apps: [EditingApp] = []
    @State private var selected = "fcp"
    @State private var items: [ProjectItem] = []
    @State private var counts: [String: Int] = [:]
    @State private var loading = false

    private var movies: String {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Movies").path
    }

    private var current: EditingApp? {
        apps.first { $0.id == selected } ?? apps.first
    }

    private func stored(_ id: String) -> String {
        switch id {
        case "premiere": return folderPremiere
        case "ae": return folderAE
        case "resolve": return folderResolve
        default: return movies
        }
    }

    private func setStored(_ id: String, _ value: String) {
        switch id {
        case "premiere": folderPremiere = value
        case "ae": folderAE = value
        case "resolve": folderResolve = value
        default: break
        }
    }

    private var scanKey: String {
        selected + "|" + stored(selected)
    }

    var body: some View {
        VStack(spacing: 16) {
            if !apps.isEmpty {
                bar
                pane
            }
        }
        .task {
            if apps.isEmpty {
                let found = EditingApps.installed()
                apps = found
                if !found.isEmpty && !found.contains(where: { $0.id == selected }) {
                    selected = found[0].id
                }
            }
        }
        .task(id: scanKey) { await reload() }
    }

    // MARK: the bar

    private var chipFill: Color {
        dark ? Color.white.opacity(0.05) : Color.black.opacity(0.03)
    }

    private var groups: [[EditingApp]] {
        EditingApp.Company.allCases
            .map { co in apps.filter { $0.company == co } }
            .filter { !$0.isEmpty }
    }

    private var bar: some View {
        PaperCard(dark: dark) {
            VStack(alignment: .leading, spacing: 10) {
                Text(tr("appsTitle"))
                    .font(Hand.font(22))
                    .foregroundColor(Theme.text(dark))
                Text(tr("appsSub"))
                    .font(.system(size: 12))
                    .foregroundColor(Theme.subtext(dark))

                HStack(spacing: 14) {
                    ForEach(Array(groups.enumerated()), id: \.offset) { pair in
                        if pair.offset > 0 {
                            Rectangle()
                                .fill(Theme.cardBorder(dark))
                                .frame(width: 1, height: 46)
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            Text(pair.element[0].company.label)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(Theme.subtext(dark))
                            HStack(spacing: 8) {
                                ForEach(pair.element) { app in chip(app) }
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func chip(_ app: EditingApp) -> some View {
        let on = app.id == (current?.id ?? "")
        let count = counts[app.id]
        return HStack(spacing: 9) {
            Image(nsImage: app.icon)
                .resizable()
                .frame(width: 22, height: 22)
            Text(app.name)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(Theme.text(dark))
                .lineLimit(1)
            if let count {
                Text("\(count)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(on ? Theme.accent : Theme.subtext(dark))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(on ? Theme.accent.opacity(0.16) : chipFill))
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 40)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(on ? Theme.accent.opacity(0.10) : chipFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(on ? Theme.accent : Theme.cardBorder(dark), lineWidth: on ? 1.5 : 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .onTapGesture {
            if !on {
                selected = app.id
                items = []
            }
        }
    }

    // MARK: the projects of the chosen app

    @ViewBuilder private var pane: some View {
        if let app = current {
            let folder = stored(app.id)
            PaperCard(dark: dark) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(String(format: tr("projectsOfFmt"), app.name))
                                .font(Hand.font(20))
                                .foregroundColor(Theme.text(dark))
                                .lineLimit(1)
                            caption(app, folder: folder)
                        }
                        Spacer(minLength: 8)
                        if app.id != "fcp" && !folder.isEmpty {
                            Button(tr("changeFolder")) { pick(app) }
                                .paButton(false)
                        }
                    }
                    if folder.isEmpty {
                        empty(folder: nil, app: app)
                    } else if loading && items.isEmpty {
                        Text(tr("searching"))
                            .font(.system(size: 12))
                            .foregroundColor(Theme.subtext(dark))
                            .padding(.vertical, 18)
                    } else if items.isEmpty {
                        empty(folder: folder, app: app)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(items) { item in row(item, app: app) }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    @ViewBuilder private func caption(_ app: EditingApp, folder: String) -> some View {
        if folder.isEmpty {
            Text(tr("noDefaultFolder"))
                .font(.system(size: 12))
                .foregroundColor(Theme.subtext(dark))
        } else {
            HStack(spacing: 5) {
                Text(app.id == "fcp" ? tr("defaultFolder") : tr("folderLabel"))
                    .font(.system(size: 12))
                    .foregroundColor(Theme.subtext(dark))
                Text(short(folder))
                    .font(.system(size: 12))
                    .foregroundColor(Theme.subtext(dark))
                    .environment(\.layoutDirection, .leftToRight)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
    }

    private func empty(folder: String?, app: EditingApp) -> some View {
        let exts = app.exts.map { "." + $0 }.joined(separator: ", ")
        return VStack(spacing: 10) {
            Text(folder == nil ? String(format: tr("pickOnceFmt"), exts) : tr("noProjects"))
                .font(.system(size: 12.5))
                .foregroundColor(Theme.subtext(dark))
                .multilineTextAlignment(.center)
            // Final Cut always reads ~/Movies, so there is nothing to pick there.
            if folder == nil {
                Button(tr("chooseFolder")) { pick(app) }
                    .paButton(true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
    }

    private func row(_ item: ProjectItem, app: EditingApp) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "folder")
                .font(.system(size: 15))
                .foregroundColor(Theme.accent.opacity(0.9))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.text(dark))
                    .lineLimit(1)
                Text(meta(item))
                    .font(.system(size: 11.5))
                    .foregroundColor(Theme.subtext(dark))
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if app.id == "fcp" {
                Button(tr("archiveOne")) { onArchive(item.path) }
                    .paButton(true)
            } else {
                Button(tr("showInFinder")) { Engine.reveal(item.path) }
                    .paButton(false)
            }
        }
        .padding(.vertical, 9)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.cardBorder(dark))
                .frame(height: 1)
        }
    }

    private func meta(_ item: ProjectItem) -> String {
        var parts: [String] = []
        if let date = item.date {
            let f = DateFormatter()
            f.dateFormat = "dd/MM/yyyy"
            parts.append(f.string(from: date))
        }
        if let size = item.size, size > 0 {
            parts.append(Preflight.format(kb: size / 1024))
        }
        return parts.joined(separator: "  ·  ")
    }

    private func short(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path == home { return "~" }
        if path.hasPrefix(home + "/") { return "~" + path.dropFirst(home.count) }
        return path
    }

    // MARK: work

    private func pick(_ app: EditingApp) {
        guard let path = Pickers.folder(start: stored(app.id)) else { return }
        setStored(app.id, path)
        counts[app.id] = nil
    }

    private func reload() async {
        guard let app = current else {
            items = []
            return
        }
        let folder = stored(app.id)
        guard !folder.isEmpty else {
            items = []
            return
        }
        let exts = app.exts
        loading = true
        let found = await Task.detached(priority: .userInitiated) {
            EditingApps.projects(in: folder, exts: exts)
        }.value
        guard !Task.isCancelled else { return }
        items = found
        counts[app.id] = found.count
        loading = false

        // Sizes arrive one row at a time so a very large library never holds the list.
        for item in found {
            let path = item.path
            let size = await Task.detached(priority: .utility) {
                EditingApps.size(of: path)
            }.value
            if Task.isCancelled { return }
            if let size, let index = items.firstIndex(where: { $0.path == path }) {
                items[index].size = size
            }
        }
    }
}
