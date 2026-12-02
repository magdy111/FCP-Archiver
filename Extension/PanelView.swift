// Copyright © 2026 Magdy Matbooly

import AppKit
import os

// Status written by the main app: ~/Library/Application Support/Project Archiver/extension-status.txt
struct ArchiverStatus {
    var state = "idle"
    var done = 0
    var total = 0
    var eta = 0
    var lang = ""
    var message = ""

    static func read() -> ArchiverStatus {
        var s = ArchiverStatus()
        // The sandbox gives the extension its own home folder, so ask the system for the real one.
        guard let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir else { return s }
        let home = String(cString: dir)
        let path = home + "/Library/Application Support/Project Archiver/extension-status.txt"
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return s }
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2 else { continue }
            let value = String(parts[1])
            switch parts[0] {
            case "state": s.state = value
            case "done": s.done = Int(value) ?? 0
            case "total": s.total = Int(value) ?? 0
            case "eta": s.eta = Int(value) ?? 0
            case "lang": s.lang = value
            case "message": s.message = value
            default: break
            }
        }
        return s
    }
}

struct PanelRecent: Hashable {
    var path: String
    var name: String
    var date: Date

    // The main app writes recent-archives.txt: path, name, seconds since 1970, size, version.
    static func read() -> [PanelRecent] {
        guard let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir else { return [] }
        let file = String(cString: dir) + "/Library/Application Support/Project Archiver/recent-archives.txt"
        guard let text = try? String(contentsOfFile: file, encoding: .utf8) else { return [] }
        var list: [PanelRecent] = []
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: "\t", omittingEmptySubsequences: false)
            if parts.count >= 3, let secs = Double(parts[2]) {
                list.append(PanelRecent(path: String(parts[0]), name: String(parts[1]),
                                        date: Date(timeIntervalSince1970: secs)))
            }
        }
        return list
    }
}

struct PanelFCP: Hashable {
    var path: String
    var label: String

    // The main app writes fcp-apps.txt: path, version, name on each line.
    static func read() -> [PanelFCP] {
        guard let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir else { return [] }
        let path = String(cString: dir) + "/Library/Application Support/Project Archiver/fcp-apps.txt"
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return [] }
        var list: [PanelFCP] = []
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: "\t", omittingEmptySubsequences: false)
            if parts.count == 3 { list.append(PanelFCP(path: String(parts[0]), label: String(parts[2]) + " " + String(parts[1]))) }
        }
        return list
    }
}

// The drop area. Plain NSView drawing, no layer backing, so it renders anywhere.
final class DropZoneView: NSView {
    var onDrop: ((URL) -> Void)?
    var highlighted = false { didSet { needsDisplay = true } }
    let titleLabel = NSTextField(labelWithString: "")
    let hintLabel = NSTextField(wrappingLabelWithString: "")

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
        titleLabel.alignment = .center
        titleLabel.font = .systemFont(ofSize: 14, weight: .medium)
        hintLabel.alignment = .center
        hintLabel.font = .systemFont(ofSize: 11)
        hintLabel.textColor = .secondaryLabelColor
        let stack = NSStackView(views: [titleLabel, hintLabel])
        stack.orientation = .vertical
        stack.spacing = 6
        stack.alignment = .centerX
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -14),
        ])
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let inset = bounds.insetBy(dx: 6, dy: 6)
        let path = NSBezierPath(roundedRect: inset, xRadius: 12, yRadius: 12)
        NSColor.labelColor.withAlphaComponent(highlighted ? 0.12 : 0.06).setFill()
        path.fill()
        let dashes: [CGFloat] = [8, 6]
        path.setLineDash(dashes, count: 2, phase: 0)
        path.lineWidth = 2
        (highlighted ? NSColor.controlAccentColor : NSColor.secondaryLabelColor).setStroke()
        path.stroke()
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        highlighted = true
        return .copy
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        highlighted = false
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        highlighted = false
        guard let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: nil) as? [URL],
              let url = urls.first else { return false }
        onDrop?(url)
        return true
    }
}

// The Final Cut panel, built from plain AppKit views (no SwiftUI, no layers)
// so it renders even where SwiftUI/Metal fails inside the extension process.
final class PanelView: NSView {
    private var status = ArchiverStatus()
    private var fcpList: [PanelFCP] = []
    private var recents: [PanelRecent] = []
    private var timer: Timer?
    private var hintText = ""
    private var recentsSignature = ""
    private var fcpSignature = ""

    private let titleLabel = NSTextField(labelWithString: "FCP Archiver")
    private let readyLabel = NSTextField(labelWithString: "")
    private let dropZone = DropZoneView()
    private let fcpLabel = NSTextField(labelWithString: "")
    private let fcpPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let fcpRow = NSStackView()
    private let progress = NSProgressIndicator()
    private let statusLabel = NSTextField(wrappingLabelWithString: "")
    private let reminderLabel = NSTextField(labelWithString: "")
    private let recentsTitle = NSTextField(labelWithString: "")
    private let recentsBox = NSStackView()
    private let footerLabel = NSTextField(wrappingLabelWithString: "")

    private var ar: Bool { status.lang == "ar" }
    private func t(_ en: String, _ arText: String) -> String { ar ? arText : en }

    override init(frame: NSRect) {
        super.init(frame: frame)

        titleLabel.font = .systemFont(ofSize: 18, weight: .semibold)
        titleLabel.alignment = .center

        readyLabel.font = .systemFont(ofSize: 10)
        readyLabel.textColor = .tertiaryLabelColor
        readyLabel.alignment = .center

        dropZone.translatesAutoresizingMaskIntoConstraints = false
        dropZone.heightAnchor.constraint(equalToConstant: 150).isActive = true
        dropZone.onDrop = { [weak self] url in self?.handleDrop(url) }

        fcpLabel.font = .systemFont(ofSize: 12)
        fcpPopup.font = .systemFont(ofSize: 12)
        fcpRow.orientation = .horizontal
        fcpRow.spacing = 8
        fcpRow.alignment = .centerY
        fcpRow.addArrangedSubview(fcpLabel)
        fcpRow.addArrangedSubview(fcpPopup)

        progress.style = .bar
        progress.isDisplayedWhenStopped = false
        progress.controlSize = .small

        statusLabel.font = .systemFont(ofSize: 11)
        statusLabel.alignment = .center
        statusLabel.maximumNumberOfLines = 3

        reminderLabel.font = .systemFont(ofSize: 12)
        reminderLabel.alignment = .center

        recentsTitle.font = .systemFont(ofSize: 12, weight: .semibold)
        recentsBox.orientation = .vertical
        recentsBox.spacing = 6
        recentsBox.alignment = .leading

        footerLabel.font = .systemFont(ofSize: 10)
        footerLabel.textColor = .secondaryLabelColor
        footerLabel.alignment = .center
        footerLabel.maximumNumberOfLines = 3

        let root = NSStackView(views: [titleLabel, readyLabel, dropZone, fcpRow, progress, statusLabel,
                                       reminderLabel, recentsTitle, recentsBox, footerLabel])
        root.orientation = .vertical
        root.spacing = 10
        root.alignment = .centerX
        root.edgeInsets = NSEdgeInsets(top: 16, left: 20, bottom: 16, right: 20)
        root.translatesAutoresizingMaskIntoConstraints = false
        addSubview(root)
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: topAnchor),
            root.leadingAnchor.constraint(equalTo: leadingAnchor),
            root.trailingAnchor.constraint(equalTo: trailingAnchor),
            root.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor),
            dropZone.widthAnchor.constraint(equalTo: root.widthAnchor, constant: -40),
            progress.widthAnchor.constraint(equalTo: root.widthAnchor, constant: -80),
            recentsBox.widthAnchor.constraint(equalTo: root.widthAnchor, constant: -40),
        ])

        status = ArchiverStatus.read()
        fcpList = PanelFCP.read()
        recents = PanelRecent.read()
        refresh()
        os_log("panel view init done, frame %{public}@", log: .default, type: .info, NSStringFromRect(frame))
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    // Diagnostic marker (0.4.3): paint the panel background and a marker string directly.
    // If this shows but the labels do not, subviews are the problem; if nothing shows,
    // the extension process renders nothing at all on this GPU.
    override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        bounds.fill()
        let marker = "PANEL OK · v0.4.4" as NSString
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13, weight: .bold),
            .foregroundColor: NSColor.systemBlue,
        ]
        marker.draw(at: NSPoint(x: 12, y: bounds.height - 24), withAttributes: attrs)
        os_log("panel draw called, bounds %{public}@", log: .default, type: .info, NSStringFromRect(bounds))
        super.draw(dirtyRect)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        os_log("panel moved to window: %{public}@", log: .default, type: .info, window == nil ? "none" : "attached")
        timer?.invalidate()
        timer = nil
        if window != nil {
            timer = Timer.scheduledTimer(timeInterval: 1.0, target: self,
                                         selector: #selector(refresh), userInfo: nil, repeats: true)
            refresh()
        }
    }

    deinit { timer?.invalidate() }

    @objc private func refresh() {
        status = ArchiverStatus.read()
        recents = PanelRecent.read()
        userInterfaceLayoutDirection = ar ? .rightToLeft : .leftToRight

        readyLabel.stringValue = t("panel loaded · v0.4.4", "اللوحة اشتغلت · v0.4.4")
        dropZone.titleLabel.stringValue = t("Drop a library or a packed .dmg here",
                                            "اسحب مكتبة أو ملف .dmg المجمّع هنا")
        dropZone.hintLabel.stringValue = t(
            "A .fcpbundle is archived. A .dmg is unpacked and opens in Final Cut. Final Cut does not tell this panel which library is open, so drag it from Finder.",
            "مكتبة .fcpbundle بتتأرشف. وملف .dmg بيتفك وبيتفتح في فاينل كت. فاينل كت ما بيقولش للوحة دي أنهي مكتبة مفتوحة، فاسحبها من الفايندر.")
        fcpLabel.stringValue = t("Open with", "افتح بـ")
        footerLabel.stringValue = t("The work is done by the FCP Archiver app. Keep it installed in Applications.",
                                    "الشغل بيتعمل في تطبيق FCP Archiver. سيبه متسطّب في Applications.")

        // Final Cut picker
        let fcpSig = fcpList.map { $0.path }.joined(separator: "|")
        if fcpSig != fcpSignature {
            fcpSignature = fcpSig
            fcpPopup.removeAllItems()
            fcpPopup.addItem(withTitle: t("Automatic", "تلقائي"))
            fcpPopup.lastItem?.representedObject = ""
            for app in fcpList {
                fcpPopup.addItem(withTitle: app.label)
                fcpPopup.lastItem?.representedObject = app.path
            }
        }
        fcpRow.isHidden = fcpList.isEmpty

        // Status area
        if !hintText.isEmpty {
            progress.stopAnimation(nil)
            statusLabel.stringValue = hintText
            statusLabel.textColor = .systemOrange
        } else if status.state == "running" {
            if status.total > 0 {
                progress.isIndeterminate = false
                progress.maxValue = Double(max(status.total, 1))
                progress.doubleValue = Double(status.done)
            } else {
                progress.isIndeterminate = true
            }
            progress.startAnimation(nil)
            statusLabel.stringValue = status.eta > 0
                ? t("about \(max(1, (status.eta + 30) / 60)) min left", "فاضل حوالي \(max(1, (status.eta + 30) / 60)) دقيقة")
                : status.message
            statusLabel.textColor = .secondaryLabelColor
        } else {
            progress.stopAnimation(nil)
            if status.state == "done" {
                statusLabel.stringValue = t("Finished.", "خلص.")
                statusLabel.textColor = .systemGreen
            } else if status.state == "failed" {
                statusLabel.stringValue = status.message.isEmpty
                    ? t("Failed. Open the app and see Log.", "فشل. افتح التطبيق وشوف السجل.")
                    : status.message
                statusLabel.textColor = .systemRed
            } else {
                statusLabel.stringValue = ""
            }
        }

        // Reminder
        if let newest = recents.first {
            let days = Calendar.current.dateComponents([.day], from: newest.date, to: Date()).day ?? 0
            if days >= 14 {
                reminderLabel.stringValue = t("Your last archive was \(days) days ago.", "آخر أرشيف كان من \(days) يوم.")
                reminderLabel.textColor = .systemOrange
                reminderLabel.isHidden = false
            } else {
                reminderLabel.isHidden = true
            }
        } else {
            reminderLabel.stringValue = t("No archive made yet.", "لسه ما عملتش أرشيف.")
            reminderLabel.textColor = .secondaryLabelColor
            reminderLabel.isHidden = false
        }

        // Recent archives (rebuilt only when they change)
        let sig = recents.prefix(3).map { $0.path }.joined(separator: "|")
        if sig != recentsSignature {
            recentsSignature = sig
            for sub in recentsBox.arrangedSubviews { recentsBox.removeArrangedSubview(sub); sub.removeFromSuperview() }
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            for item in recents.prefix(3) {
                let name = NSTextField(labelWithString: item.name)
                name.font = .systemFont(ofSize: 12)
                name.lineBreakMode = .byTruncatingMiddle
                name.setContentHuggingPriority(.defaultLow, for: .horizontal)
                let date = NSTextField(labelWithString: formatter.string(from: item.date))
                date.font = .systemFont(ofSize: 11)
                date.textColor = .secondaryLabelColor
                let open = NSButton(title: t("Open", "افتح"), target: self, action: #selector(openRecent(_:)))
                open.controlSize = .small
                open.identifier = NSUserInterfaceItemIdentifier(item.path)
                let row = NSStackView(views: [name, date, open])
                row.orientation = .horizontal
                row.spacing = 8
                row.alignment = .centerY
                recentsBox.addArrangedSubview(row)
                row.widthAnchor.constraint(equalTo: recentsBox.widthAnchor).isActive = true
            }
        }
        recentsTitle.stringValue = t("Last archives", "آخر الأرشيفات")
        recentsTitle.isHidden = recents.isEmpty
    }

    private var chosenFCP: String {
        (fcpPopup.selectedItem?.representedObject as? String) ?? ""
    }

    @objc private func openRecent(_ sender: NSButton) {
        guard let path = sender.identifier?.rawValue else { return }
        var comps = URLComponents()
        comps.scheme = "projectarchiver"
        comps.host = "open"
        var items = [URLQueryItem(name: "path", value: path)]
        if !chosenFCP.isEmpty { items.append(URLQueryItem(name: "fcp", value: chosenFCP)) }
        comps.queryItems = items
        if let link = comps.url { NSWorkspace.shared.open(link) }
    }

    private func handleDrop(_ url: URL) {
        let ext = url.pathExtension.lowercased()
        guard ext == "dmg" || ext == "fcpbundle" else {
            hintText = t("Drop a .fcpbundle library or a packed .dmg.", "اسحب مكتبة .fcpbundle أو ملف .dmg مجمّع.")
            refresh()
            return
        }
        hintText = ""
        var comps = URLComponents()
        comps.scheme = "projectarchiver"
        comps.host = ext == "dmg" ? "unpack" : "archive"
        var items = [URLQueryItem(name: "path", value: url.path)]
        if ext == "dmg" && !chosenFCP.isEmpty { items.append(URLQueryItem(name: "fcp", value: chosenFCP)) }
        comps.queryItems = items
        if let link = comps.url { NSWorkspace.shared.open(link) }
        refresh()
    }
}
