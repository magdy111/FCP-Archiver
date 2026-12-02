// Copyright © 2026 Magdy Matbooly

import Cocoa
import os

// Principal class of the Final Cut Pro Workflow Extension.
// It is only a front end: it never reads your libraries and never runs the engine.
// A dropped .dmg is handed to the main FCP Archiver app, which unpacks it and opens the library.
// The extension is sandboxed, so keep it this small.
//
// The view is plain AppKit (PanelView), not SwiftUI: on some systems SwiftUI hosting
// inside the extension process renders an empty window.
// No custom @objc name: Info.plist asks for <module>.ExtensionViewController, and a custom
// @objc name registers the class without the module prefix, so Final Cut could not find it
// ("The extension ... does not have a panel view controller").
final class ExtensionViewController: NSViewController {
    override init(nibName nibNameOrNil: NSNib.Name?, bundle nibBundleOrNil: Bundle?) {
        super.init(nibName: nibNameOrNil, bundle: nibBundleOrNil)
        os_log("panel controller init", log: .default, type: .info)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        os_log("panel controller init (coder)", log: .default, type: .info)
    }

    override func loadView() {
        os_log("panel loadView called", log: .default, type: .info)
        self.view = PanelView(frame: NSRect(x: 0, y: 0, width: 420, height: 480))
        self.view.autoresizingMask = [.width, .height]
    }
}
