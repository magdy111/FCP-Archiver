import XCTest
@testable import ProjectArchiver

final class ReadinessTests: XCTestCase {
    // The one that was wrong: with Encrypt on and the password box empty, both run buttons went
    // dead and nothing on the screen said a password was missing. The alert that says it could
    // never fire, because the button that would have shown it was disabled.
    func testEncryptWithNoPasswordLeavesTheButtonsLive() {
        XCTAssertTrue(Readiness.canRun(library: "/tmp/Edit.fcpbundle", dest: "/tmp/out",
                                       running: false, encrypt: true, password: ""))
    }

    func testEncryptWithAPasswordIsLive() {
        XCTAssertTrue(Readiness.canRun(library: "/tmp/Edit.fcpbundle", dest: "/tmp/out",
                                       running: false, encrypt: true, password: "hunter2"))
    }

    func testNoLibraryKeepsThemOff() {
        XCTAssertFalse(Readiness.canRun(library: "", dest: "/tmp/out",
                                        running: false, encrypt: false, password: ""))
    }

    func testNoDestinationKeepsThemOff() {
        XCTAssertFalse(Readiness.canRun(library: "/tmp/Edit.fcpbundle", dest: "",
                                        running: false, encrypt: false, password: ""))
    }

    func testARunningArchiveKeepsThemOff() {
        XCTAssertFalse(Readiness.canRun(library: "/tmp/Edit.fcpbundle", dest: "/tmp/out",
                                        running: true, encrypt: false, password: ""))
    }
}
