// Copyright © 2026 Magdy Matbooly

import Foundation
import AppKit
import AVFoundation

// Gives a packed .dmg its own Finder icon: a frame from the project with the archive name and date.
// The frame comes from a poster image in the library if there is one, else from the first clip.
// The library is only read. The icon is set with NSWorkspace on the finished .dmg.
enum DmgIcon {
    private static let imageExts: Set<String> = ["jpg", "jpeg", "png", "heic", "tiff", "tif"]
    private static let videoExts: Set<String> = ["mov", "mp4", "m4v", "mxf"]

    static func apply(library: String, dmg: String, name: String, date: Date) {
        let style = UserDefaults.standard.string(forKey: "dmgIconStyle") ?? "frameName"
        DispatchQueue.global(qos: .utility).async {
            guard FileManager.default.fileExists(atPath: dmg) else { return }
            let frame = style == "fixed" ? nil : (posterImage(in: library) ?? firstClipFrame(in: library))
            let icon = render(frame: frame, name: name, date: date, style: style)
            DispatchQueue.main.async {
                NSWorkspace.shared.setIcon(icon, forFile: dmg, options: [])
            }
        }
    }

    private static func walk(_ root: String, limit: Int = 6000) -> [URL] {
        var out: [URL] = []
        let url = URL(fileURLWithPath: root)
        guard let en = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey],
                                                      options: [.skipsHiddenFiles]) else { return out }
        var n = 0
        for case let u as URL in en {
            n += 1
            if n > limit { break }
            out.append(u)
        }
        return out
    }

    private static func posterImage(in library: String) -> NSImage? {
        for u in walk(library) {
            let low = u.lastPathComponent.lowercased()
            if low.contains("poster") && imageExts.contains(u.pathExtension.lowercased()),
               let img = NSImage(contentsOf: u), img.size.width > 0 { return img }
        }
        return nil
    }

    private static func firstClipFrame(in library: String) -> NSImage? {
        let clips = walk(library, limit: 20000)
            .filter { videoExts.contains($0.pathExtension.lowercased()) }
            .sorted { $0.path < $1.path }
        for c in clips.prefix(5) {
            let gen = AVAssetImageGenerator(asset: AVURLAsset(url: c))
            gen.appliesPreferredTrackTransform = true
            gen.maximumSize = CGSize(width: 1024, height: 1024)
            for t in [1.0, 0.0] {
                if let cg = try? gen.copyCGImage(at: CMTime(seconds: t, preferredTimescale: 600), actualTime: nil) {
                    return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
                }
            }
        }
        return nil
    }

    // 512 x 512 icon: rounded frame, a darker band at the bottom with the name and the date.
    private static func render(frame: NSImage?, name: String, date: Date, style: String) -> NSImage {
        let size = NSSize(width: 512, height: 512)
        let img = NSImage(size: size)
        img.lockFocus()
        let rect = NSRect(x: 24, y: 24, width: 464, height: 464)
        let clip = NSBezierPath(roundedRect: rect, xRadius: 70, yRadius: 70)
        NSGraphicsContext.saveGraphicsState()
        clip.addClip()
        if let f = frame, f.size.width > 0, f.size.height > 0 {
            let s = max(rect.width / f.size.width, rect.height / f.size.height)
            let w = f.size.width * s, h = f.size.height * s
            f.draw(in: NSRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h))
        } else {
            NSGradient(colors: [NSColor(calibratedRed: 0.42, green: 0.21, blue: 0.85, alpha: 1),
                                NSColor(calibratedRed: 0.71, green: 0.56, blue: 1, alpha: 1)])?.draw(in: rect, angle: 90)
        }
        if style == "fixed" {
            // Fixed icon: the purple tile with a white archive box.
            let cfg = NSImage.SymbolConfiguration(pointSize: 200, weight: .regular)
            if let sym = NSImage(systemSymbolName: "archivebox.fill", accessibilityDescription: nil)?.withSymbolConfiguration(cfg) {
                let tinted = NSImage(size: sym.size)
                tinted.lockFocus()
                sym.draw(in: NSRect(origin: .zero, size: sym.size))
                NSColor.white.set()
                NSRect(origin: .zero, size: sym.size).fill(using: .sourceAtop)
                tinted.unlockFocus()
                let s = min(rect.width * 0.5 / tinted.size.width, rect.height * 0.5 / tinted.size.height)
                let w = tinted.size.width * s, h = tinted.size.height * s
                tinted.draw(in: NSRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h))
            }
            NSGraphicsContext.restoreGraphicsState()
            NSColor.white.withAlphaComponent(0.6).setStroke()
            clip.lineWidth = 3
            clip.stroke()
            img.unlockFocus()
            return img
        }
        if style == "frame" {
            NSGraphicsContext.restoreGraphicsState()
            NSColor.white.withAlphaComponent(0.6).setStroke()
            clip.lineWidth = 3
            clip.stroke()
            img.unlockFocus()
            return img
        }
        NSColor.black.withAlphaComponent(0.55).setFill()
        NSRect(x: rect.minX, y: rect.minY, width: rect.width, height: 130).fill()
        let para = NSMutableParagraphStyle()
        para.alignment = .center
        para.lineBreakMode = .byTruncatingTail
        let nameAttr: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 46, weight: .bold),
                                                       .foregroundColor: NSColor.white, .paragraphStyle: para]
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        df.locale = Locale(identifier: "en_US_POSIX")
        let dateAttr: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 32, weight: .medium),
                                                       .foregroundColor: NSColor.white.withAlphaComponent(0.85), .paragraphStyle: para]
        (name as NSString).draw(in: NSRect(x: rect.minX + 16, y: rect.minY + 62, width: rect.width - 32, height: 56), withAttributes: nameAttr)
        (df.string(from: date) as NSString).draw(in: NSRect(x: rect.minX + 16, y: rect.minY + 20, width: rect.width - 32, height: 40), withAttributes: dateAttr)
        NSGraphicsContext.restoreGraphicsState()
        NSColor.white.withAlphaComponent(0.6).setStroke()
        clip.lineWidth = 3
        clip.stroke()
        img.unlockFocus()
        return img
    }
}
