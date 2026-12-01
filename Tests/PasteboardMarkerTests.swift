import AppKit
import XCTest
@testable import Whispur

/// Clipboard managers are told to ignore a dictation that is on the clipboard
/// only while it is pasted. A private pasteboard keeps the real one untouched.
final class PasteboardMarkerTests: XCTestCase {
    private var pasteboard: NSPasteboard!

    override func setUp() {
        super.setUp()
        pasteboard = NSPasteboard.withUniqueName()
    }

    override func tearDown() {
        pasteboard.releaseGlobally()
        super.tearDown()
    }

    func testATemporaryWriteIsMarkedTransient() {
        TextInjector.write("Send it Friday.", to: pasteboard, isTemporary: true)
        XCTAssertEqual(pasteboard.string(forType: .string), "Send it Friday.")
        XCTAssertEqual(pasteboard.pasteboardItems?.count, 1, "The marker belongs to the text's item")
        XCTAssertTrue(pasteboard.pasteboardItems?.first?.types.contains(TextInjector.transientType) == true)
    }

    func testTextThatStaysOnTheClipboardIsNotMarked() {
        TextInjector.write("Old", to: pasteboard, isTemporary: true)
        TextInjector.write("Send it Friday.", to: pasteboard, isTemporary: false)
        XCTAssertEqual(pasteboard.string(forType: .string), "Send it Friday.")
        XCTAssertFalse(pasteboard.types?.contains(TextInjector.transientType) == true)
    }
}
