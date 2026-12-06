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
        let stamp = (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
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
        // A status file that stopped moving is a run that is gone: a crash, a force quit or a
        // reboot left state=running behind, and the panel showed it as a live job for ever.
        if s.state == "running", let stamp, Date().timeIntervalSince(stamp) > 90 { s.state = "idle"; s.message = "" }
        return s
    }
}

// Size and modified time of the two files the panel reads, to tell cheaply whether anything changed.
enum PanelFiles {
    static func signature() -> String {
        guard let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir else { return "" }
        let base = String(cString: dir) + "/Library/Application Support/Project Archiver/"
        var out = ""
        for name in ["extension-status.txt", "recent-archives.txt"] {
            let a = try? FileManager.default.attributesOfItem(atPath: base + name)
            let size = (a?[.size] as? NSNumber)?.intValue ?? -1
            let time = (a?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
            out += "\(size):\(time);"
        }
        return out
    }
}

struct PanelRecent: Hashable {
    var path: String
    var name: String
    var date: Date
    var sizeKB: Int64 = 0

    // The main app writes recent-archives.txt: path, name, seconds since 1970, size, version.
    static func read() -> [PanelRecent] {
        guard let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir else { return [] }
        let file = String(cString: dir) + "/Library/Application Support/Project Archiver/recent-archives.txt"
        guard let text = try? String(contentsOfFile: file, encoding: .utf8) else { return [] }
        var list: [PanelRecent] = []
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: "\t", omittingEmptySubsequences: false)
            if parts.count >= 3, let secs = Double(parts[2]) {
                let kb = parts.count >= 4 ? (Int64(parts[3]) ?? 0) : 0
                list.append(PanelRecent(path: String(parts[0]), name: String(parts[1]),
                                        date: Date(timeIntervalSince1970: secs), sizeKB: kb))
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
        let stack = NSStackView(views: [PanelStyle.tile(symbol: "arrow.down.to.line", size: 44), titleLabel, hintLabel])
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
        let inset = bounds.insetBy(dx: 4, dy: 4)
        let path = NSBezierPath(roundedRect: inset, xRadius: 20, yRadius: 20)
        PanelStyle.purple.withAlphaComponent(highlighted ? 0.22 : 0.10).setFill()
        path.fill()
        let dashes: [CGFloat] = [8, 6]
        path.setLineDash(dashes, count: 2, phase: 0)
        path.lineWidth = 1.5
        PanelStyle.purple.withAlphaComponent(highlighted ? 1.0 : 0.75).setStroke()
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

// Look shared by the panel: purple accent and glass-style cards.
// Everything is plain drawing (no layers, no effect views) so it renders on any GPU.
enum PanelStyle {
    static let purple = NSColor(calibratedRed: 0.557, green: 0.361, blue: 0.941, alpha: 1)

    // A purple rounded tile with a system symbol in it.
    static func tile(symbol: String, size: CGFloat) -> NSView {
        let v = TileView(symbol: symbol)
        v.translatesAutoresizingMaskIntoConstraints = false
        v.widthAnchor.constraint(equalToConstant: size).isActive = true
        v.heightAnchor.constraint(equalToConstant: size).isActive = true
        return v
    }

    static func label(_ size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor = .labelColor) -> NSTextField {
        let l = NSTextField(labelWithString: "")
        l.font = .systemFont(ofSize: size, weight: weight)
        l.textColor = color
        return l
    }

    static func button(primary: Bool) -> NSButton {
        let b = NSButton(title: "", target: nil, action: nil)
        b.bezelStyle = .rounded
        b.controlSize = .large
        if primary { b.bezelColor = purple; b.contentTintColor = .white }
        return b
    }
}

final class TileView: NSView {
    let symbol: String
    init(symbol: String) { self.symbol = symbol; super.init(frame: .zero) }
    required init?(coder: NSCoder) { fatalError("not used") }
    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds, xRadius: bounds.width * 0.28, yRadius: bounds.width * 0.28)
        let top = NSColor(calibratedRed: 0.67, green: 0.50, blue: 1.0, alpha: 1)
        let bottom = NSColor(calibratedRed: 0.47, green: 0.27, blue: 0.88, alpha: 1)
        NSGradient(starting: top, ending: bottom)?.draw(in: path, angle: 270)
        if let img = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) {
            let cfg = NSImage.SymbolConfiguration(pointSize: bounds.width * 0.46, weight: .semibold)
            let sym = img.withSymbolConfiguration(cfg) ?? img
            let tinted = NSImage(size: sym.size, flipped: false) { rect in
                sym.draw(in: rect)
                NSColor.white.set()
                rect.fill(using: .sourceAtop)
                return true
            }
            let r = NSRect(x: (bounds.width - tinted.size.width) / 2, y: (bounds.height - tinted.size.height) / 2,
                           width: tinted.size.width, height: tinted.size.height)
            tinted.draw(in: r)
        }
    }
}

// A rounded glass-style card: soft fill and a hairline edge, drawn directly.
final class CardView: NSView {
    let stack = NSStackView()
    init(spacing: CGFloat = 8, insets: NSEdgeInsets = NSEdgeInsets(top: 10, left: 14, bottom: 10, right: 14)) {
        super.init(frame: .zero)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = spacing
        stack.edgeInsets = insets
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    override func draw(_ dirtyRect: NSRect) {
        let r = bounds.insetBy(dx: 0.5, dy: 0.5)
        let path = NSBezierPath(roundedRect: r, xRadius: 16, yRadius: 16)
        NSColor.labelColor.withAlphaComponent(0.07).setFill()
        path.fill()
        NSColor.labelColor.withAlphaComponent(0.14).setStroke()
        path.lineWidth = 1
        path.stroke()
    }
}

// Status chip: colored dot and text on a capsule.
final class ChipView: NSView {
    var text = "" { didSet { invalidateIntrinsicContentSize(); needsDisplay = true } }
    var dot = NSColor.systemGreen { didSet { needsDisplay = true } }
    private var attrs: [NSAttributedString.Key: Any] {
        [.font: NSFont.systemFont(ofSize: 12, weight: .semibold), .foregroundColor: NSColor.labelColor]
    }
    override var intrinsicContentSize: NSSize {
        let w = (text as NSString).size(withAttributes: attrs).width
        return NSSize(width: ceil(w) + 36, height: 24)
    }
    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: bounds.height / 2, yRadius: bounds.height / 2)
        NSColor.labelColor.withAlphaComponent(0.08).setFill()
        path.fill()
        NSColor.labelColor.withAlphaComponent(0.16).setStroke()
        path.stroke()
        let rtl = userInterfaceLayoutDirection == .rightToLeft
        let size = (text as NSString).size(withAttributes: attrs)
        let dotX: CGFloat = rtl ? bounds.width - 18 : 10
        dot.setFill()
        NSBezierPath(ovalIn: NSRect(x: dotX, y: bounds.midY - 4, width: 8, height: 8)).fill()
        let textX: CGFloat = rtl ? bounds.width - 18 - 6 - size.width : 24
        (text as NSString).draw(at: NSPoint(x: textX, y: bounds.midY - size.height / 2), withAttributes: attrs)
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

    private let titleLabel = PanelStyle.label(18, weight: .semibold)
    private let subLabel = PanelStyle.label(12, color: .secondaryLabelColor)
    private let chip = ChipView()
    private let dropZone = DropZoneView()
    private let archiveButton = PanelStyle.button(primary: true)
    private let unpackButton = PanelStyle.button(primary: false)
    private let buttonRow = NSStackView()
    private let jobCard = CardView()
    private let jobTitle = PanelStyle.label(13, weight: .semibold)
    private let jobPercent = PanelStyle.label(13, weight: .semibold, color: PanelStyle.purple)
    private let progress = NSProgressIndicator()
    private let jobSub = PanelStyle.label(12, color: .secondaryLabelColor)
    private let cancelButton = NSButton(title: "", target: nil, action: nil)
    private let statusLabel = NSTextField(wrappingLabelWithString: "")
    private let fcpCard = CardView()
    private let fcpLabel = PanelStyle.label(13)
    private let fcpPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let reminderCard = CardView()
    private let reminderLabel = PanelStyle.label(12)
    private let recentsTitle = PanelStyle.label(13, weight: .semibold)
    private let recentsCard = CardView(spacing: 4, insets: NSEdgeInsets(top: 6, left: 14, bottom: 6, right: 14))
    private let footerLabel = NSTextField(wrappingLabelWithString: "")
    private var root = NSStackView()

    private var ar: Bool { status.lang == "ar" }
    private func t(_ en: String, _ arText: String) -> String { ar ? arText : en }

    private func hstack(_ views: [NSView], spacing: CGFloat = 10) -> NSStackView {
        let h = NSStackView(views: views)
        h.orientation = .horizontal
        h.spacing = spacing
        h.alignment = .centerY
        return h
    }

    override init(frame: NSRect) {
        super.init(frame: frame)

        titleLabel.stringValue = "FCP Archiver"
        let titles = NSStackView(views: [titleLabel, subLabel])
        titles.orientation = .vertical
        titles.alignment = .leading
        titles.spacing = 1
        titles.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let header = hstack([PanelStyle.tile(symbol: "archivebox.fill", size: 44), titles, spacer, chip], spacing: 12)

        dropZone.translatesAutoresizingMaskIntoConstraints = false
        dropZone.heightAnchor.constraint(equalToConstant: 170).isActive = true
        dropZone.onDrop = { [weak self] url in self?.handleDrop(url) }

        archiveButton.target = self
        archiveButton.action = #selector(pickArchive)
        unpackButton.target = self
        unpackButton.action = #selector(pickUnpack)
        buttonRow.orientation = .horizontal
        buttonRow.distribution = .fillEqually
        buttonRow.spacing = 10
        buttonRow.addArrangedSubview(archiveButton)
        buttonRow.addArrangedSubview(unpackButton)

        // Running job card
        progress.style = .bar
        progress.isDisplayedWhenStopped = true
        progress.controlSize = .regular
        progress.translatesAutoresizingMaskIntoConstraints = false
        cancelButton.bezelStyle = .rounded
        cancelButton.controlSize = .small
        cancelButton.target = self
        cancelButton.action = #selector(cancelRun)
        let jobTop = hstack([jobTitle, NSView(), jobPercent])
        let jobBottom = hstack([jobSub, NSView(), cancelButton])
        jobCard.stack.addArrangedSubview(jobTop)
        jobCard.stack.addArrangedSubview(progress)
        jobCard.stack.addArrangedSubview(jobBottom)
        for v in [jobTop, progress, jobBottom] { v.widthAnchor.constraint(equalTo: jobCard.stack.widthAnchor, constant: -28).isActive = true }

        statusLabel.font = .systemFont(ofSize: 12, weight: .medium)
        statusLabel.alignment = .center
        statusLabel.maximumNumberOfLines = 3

        fcpPopup.font = .systemFont(ofSize: 12)
        let fcpRow = hstack([fcpLabel, NSView(), fcpPopup])
        fcpCard.stack.addArrangedSubview(fcpRow)
        fcpRow.widthAnchor.constraint(equalTo: fcpCard.stack.widthAnchor, constant: -28).isActive = true

        reminderCard.stack.addArrangedSubview(reminderLabel)

        recentsCard.stack.alignment = .leading

        footerLabel.font = .systemFont(ofSize: 10)
        footerLabel.textColor = .secondaryLabelColor
        footerLabel.alignment = .center
        footerLabel.maximumNumberOfLines = 3

        root = NSStackView(views: [header, dropZone, buttonRow, jobCard, statusLabel, fcpCard,
                                   reminderCard, recentsTitle, recentsCard, footerLabel])
        root.orientation = .vertical
        root.spacing = 10
        root.alignment = .centerX
        root.edgeInsets = NSEdgeInsets(top: 16, left: 18, bottom: 16, right: 18)
        root.translatesAutoresizingMaskIntoConstraints = false
        addSubview(root)
        let inner = root.widthAnchor
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: topAnchor),
            root.leadingAnchor.constraint(equalTo: leadingAnchor),
            root.trailingAnchor.constraint(equalTo: trailingAnchor),
            root.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor),
            header.widthAnchor.constraint(equalTo: inner, constant: -36),
            dropZone.widthAnchor.constraint(equalTo: inner, constant: -36),
            buttonRow.widthAnchor.constraint(equalTo: inner, constant: -36),
            jobCard.widthAnchor.constraint(equalTo: inner, constant: -36),
            statusLabel.widthAnchor.constraint(equalTo: inner, constant: -36),
            fcpCard.widthAnchor.constraint(equalTo: inner, constant: -36),
            reminderCard.widthAnchor.constraint(equalTo: inner, constant: -36),
            recentsCard.widthAnchor.constraint(equalTo: inner, constant: -36),
            footerLabel.widthAnchor.constraint(equalTo: inner, constant: -36),
        ])

        status = ArchiverStatus.read()
        fcpList = PanelFCP.read()
        recents = PanelRecent.read()
        refresh()
        os_log("panel view init done, frame %{public}@", log: .default, type: .info, NSStringFromRect(frame))
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        bounds.fill()
        super.draw(dirtyRect)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        os_log("panel moved to window: %{public}@", log: .default, type: .info, window == nil ? "none" : "attached")
        timer?.invalidate()
        timer = nil
        if window != nil {
            timer = Timer.scheduledTimer(timeInterval: 1.0, target: self,
                                         selector: #selector(tick), userInfo: nil, repeats: true)
            timer?.tolerance = 0.3
            refresh()
        }
    }

    deinit { timer?.invalidate() }

    private func applyDirection(_ view: NSView, _ dir: NSUserInterfaceLayoutDirection) {
        view.userInterfaceLayoutDirection = dir
        for sub in view.subviews { applyDirection(sub, dir) }
    }

    // Timer entry: does nothing while the panel is hidden, or when neither data file nor the
    // date changed since the last redraw. Every other caller refreshes right away.
    private var lastTickSig = ""
    @objc private func tick() {
        if let w = window, !w.occlusionState.contains(.visible) { return }
        let sig = PanelFiles.signature() + "|" + hintText + "|" + String(Int(Date().timeIntervalSince1970 / 3600))
        if sig == lastTickSig { return }
        lastTickSig = sig
        refresh()
    }

    @objc private func refresh() {
        status = ArchiverStatus.read()
        recents = PanelRecent.read()
        let wasRTL = userInterfaceLayoutDirection == .rightToLeft
        if wasRTL != ar || recentsSignature.isEmpty {
            // Language changed: rebuild the recent rows too.
            recentsSignature = ""
        }

        subLabel.stringValue = t("Final Cut Pro panel", "لوحة فاينل كت برو")
        dropZone.titleLabel.stringValue = t("Drop a library or a packed .dmg here",
                                            "اسحب مكتبة أو ملف DMG مجمّعاً إلى هنا")
        dropZone.hintLabel.stringValue = t(
            "A .fcpbundle is archived. A .dmg is unpacked and opens in Final Cut. Final Cut does not tell this panel which library is open, so drag it from Finder.",
            "تُؤرشف مكتبة .fcpbundle، ويُفكّ ملف DMG ويُفتح في فاينل كت. لا يخبر فاينل كت هذه اللوحة بالمكتبة المفتوحة، فاسحبها من Finder.")
        archiveButton.title = t("Archive library", "أرشفة المكتبة")
        unpackButton.title = t("Unpack DMG", "فكّ ملف DMG")
        cancelButton.title = t("Cancel", "إلغاء")
        fcpLabel.stringValue = t("Open with", "افتح بـ")
        footerLabel.stringValue = t("The work is done by the Project Archiver app. Keep it installed in Applications.",
                                    "يتم العمل داخل تطبيق Project Archiver. أبقِه مثبّتاً في Applications.")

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
        fcpCard.isHidden = fcpList.isEmpty

        // Status: chip, job card, messages
        let running = status.state == "running" && hintText.isEmpty
        jobCard.isHidden = !running
        dropZone.isHidden = running
        buttonRow.isHidden = running
        statusLabel.stringValue = ""
        if !hintText.isEmpty {
            chip.text = t("Ready", "جاهز"); chip.dot = .systemOrange
            statusLabel.stringValue = hintText
            statusLabel.textColor = .systemOrange
        } else if running {
            chip.text = t("Archiving", "جارٍ الأرشفة"); chip.dot = .systemOrange
            jobTitle.stringValue = status.message.isEmpty ? t("Working…", "قيد العمل…") : status.message
            jobTitle.lineBreakMode = .byTruncatingTail
            if status.total > 0 {
                progress.isIndeterminate = false
                progress.maxValue = Double(max(status.total, 1))
                progress.doubleValue = Double(status.done)
                let pct = Int((Double(status.done) / Double(max(status.total, 1)) * 100).rounded())
                jobPercent.stringValue = "\(min(100, max(0, pct)))%"
            } else {
                progress.isIndeterminate = true
                jobPercent.stringValue = ""
            }
            progress.startAnimation(nil)
            jobSub.stringValue = status.eta > 0
                ? t("about \(max(1, (status.eta + 30) / 60)) min left", "المتبقي نحو \(max(1, (status.eta + 30) / 60)) دقيقة")
                : ""
        } else {
            progress.stopAnimation(nil)
            if status.state == "done" {
                chip.text = t("Finished", "اكتمل"); chip.dot = .systemGreen
                statusLabel.stringValue = t("Finished.", "اكتمل.")
                statusLabel.textColor = .systemGreen
            } else if status.state == "failed" {
                chip.text = t("Stopped", "توقف"); chip.dot = .systemRed
                statusLabel.stringValue = status.message.isEmpty
                    ? t("Failed. Open the app and see Log.", "فشلت العملية. افتح التطبيق واطّلع على السجل.")
                    : status.message
                statusLabel.textColor = .systemRed
            } else {
                chip.text = t("Ready", "جاهز"); chip.dot = .systemGreen
            }
        }

        // Reminder
        if let newest = recents.first {
            let days = Calendar.current.dateComponents([.day], from: newest.date, to: Date()).day ?? 0
            if days >= 14 {
                reminderLabel.stringValue = t("Your last archive was \(days) days ago.", "كان آخر أرشيف قبل \(days) يوماً.")
                reminderLabel.textColor = .systemOrange
                reminderCard.isHidden = false
            } else {
                reminderCard.isHidden = true
            }
        } else {
            reminderLabel.stringValue = t("No archive made yet.", "لم تُنشئ أي أرشيف بعد.")
            reminderLabel.textColor = .secondaryLabelColor
            reminderCard.isHidden = false
        }

        // Recent archives (rebuilt only when they change)
        let sig = recents.prefix(3).map { $0.path }.joined(separator: "|") + (ar ? "|ar" : "|en")
        if sig != recentsSignature {
            recentsSignature = sig
            for sub in recentsCard.stack.arrangedSubviews { recentsCard.stack.removeArrangedSubview(sub); sub.removeFromSuperview() }
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            formatter.locale = Locale(identifier: ar ? "ar" : "en")
            for item in recents.prefix(3) {
                let name = PanelStyle.label(13, weight: .semibold)
                name.stringValue = item.name
                name.lineBreakMode = .byTruncatingMiddle
                let date = PanelStyle.label(11, color: .secondaryLabelColor)
                date.stringValue = formatter.string(from: item.date)
                if item.sizeKB > 0 {
                    date.stringValue += " · " + ByteCountFormatter.string(fromByteCount: item.sizeKB * 1024, countStyle: .file)
                }
                let texts = NSStackView(views: [name, date])
                texts.orientation = .vertical
                texts.alignment = .leading
                texts.spacing = 1
                texts.setContentHuggingPriority(.defaultLow, for: .horizontal)
                let open = NSButton(title: t("Open", "افتح"), target: self, action: #selector(openRecent(_:)))
                open.bezelStyle = .rounded
                open.controlSize = .small
                open.identifier = NSUserInterfaceItemIdentifier(item.path)
                let show = NSButton(title: "", target: self, action: #selector(revealRecent(_:)))
                show.bezelStyle = .rounded
                show.controlSize = .small
                show.image = NSImage(systemSymbolName: "folder", accessibilityDescription: t("Show in Finder", "أظهره في Finder"))
                show.toolTip = t("Show in Finder", "أظهره في Finder")
                show.identifier = NSUserInterfaceItemIdentifier(item.path)
                let row = hstack([PanelStyle.tile(symbol: "film", size: 28), texts, NSView(), show, open], spacing: 6)
                recentsCard.stack.addArrangedSubview(row)
                row.widthAnchor.constraint(equalTo: recentsCard.stack.widthAnchor, constant: -28).isActive = true
            }
        }
        recentsTitle.stringValue = t("Last archives", "آخر الأرشيفات")
        recentsTitle.isHidden = recents.isEmpty
        recentsCard.isHidden = recents.isEmpty

        applyDirection(self, ar ? .rightToLeft : .leftToRight)
        chip.needsDisplay = true
    }

    private var chosenFCP: String {
        (fcpPopup.selectedItem?.representedObject as? String) ?? ""
    }

    private func openApp(host: String) {
        var comps = URLComponents()
        comps.scheme = "projectarchiver"
        comps.host = host
        if let link = comps.url { NSWorkspace.shared.open(link) }
    }

    @objc private func pickArchive() { openApp(host: "pickArchive") }
    @objc private func pickUnpack() { openApp(host: "pickUnpack") }
    @objc private func cancelRun() { openApp(host: "cancel") }

    @objc private func revealRecent(_ sender: NSButton) {
        guard let path = sender.identifier?.rawValue else { return }
        var comps = URLComponents()
        comps.scheme = "projectarchiver"
        comps.host = "reveal"
        comps.queryItems = [URLQueryItem(name: "path", value: path)]
        if let link = comps.url { NSWorkspace.shared.open(link) }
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
            hintText = t("Drop a .fcpbundle library or a packed .dmg.", "اسحب مكتبة .fcpbundle أو ملف .dmg مجمّعاً.")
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
