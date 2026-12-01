import XCTest
@testable import Whispur

/// "Learn from my edits" compares a paste with the whole field it went into,
/// which can be a long document, on the main thread.
@MainActor
final class LearningDiffTests: XCTestCase {
    /// `count` distinct words that appear in no pasted text.
    private func filler(_ count: Int) -> [String] { (0..<count).map { "filler\($0)" } }

    private func pairs(pasted: [String], field: [String]) -> [String] {
        TranscriptLearning.wordSubstitutions(
            pasted: pasted.joined(separator: " "),
            fullValueBefore: "",
            fullValueAfter: field.joined(separator: " ")
        ).map { "\($0.from)>\($0.to)" }
    }

    func testALongDocumentIsComparedQuickly() {
        let pasted = (0..<150).map { "word\($0)" }
        var edited = pasted
        edited[70] = "Sophiie"
        let started = Date()
        XCTAssertEqual(pairs(pasted: pasted, field: edited + filler(30_000)), ["word70>Sophiie"])
        // Generous for a slow CI machine: this took many seconds when every
        // window length was rescored from scratch.
        XCTAssertLessThan(Date().timeIntervalSince(started), 5)
    }

    /// What learning reports when `pasted` went between `lead` and `tail`
    /// and the user then changed it to `edited`.
    private func corrections(_ pasted: String, _ edited: String, lead: String = "", tail: String = "") -> [String] {
        func field(_ middle: String) -> String { [lead, middle, tail].filter { !$0.isEmpty }.joined(separator: " ") }
        return TranscriptLearning.wordSubstitutions(
            pasted: pasted,
            fullValueBefore: field(pasted),
            fullValueAfter: field(edited)
        ).map { "\($0.from)>\($0.to)" }
    }

    func testACorrectionIsFoundWithTextAroundThePaste() {
        let pasted = "please send the numbers to Sophie before Friday"
        let edited = "please send the numbers to Sophiie before Friday"
        for (lead, tail) in [("", ""), ("", "Thanks again."), ("Hi", ""),
                             ("Hi team, hope you are well.", "Thanks again for all of your help.")] {
            XCTAssertEqual(corrections(pasted, edited, lead: lead, tail: tail), ["Sophie>Sophiie"],
                           "Lead: \(lead), tail: \(tail)")
        }
    }

    func testCorrectingTheFirstOrLastWordIsFound() {
        let lead = "Hi team, hope you are well."
        XCTAssertEqual(corrections("Sophie sent the numbers", "Sophiie sent the numbers", lead: lead), ["Sophie>Sophiie"])
        XCTAssertEqual(corrections("send the numbers to Sophie", "send the numbers to Sophiie", lead: lead), ["Sophie>Sophiie"])
    }

    func testDeletingTheFirstWordSuggestsNothing() {
        XCTAssertEqual(corrections("really please send it", "please send it", lead: "Hi there."), [])
    }

    func testAPasteThatCannotBeFoundInALongDocumentSuggestsNothing() {
        let pasted = (0..<150).map { "word\($0)" }
        var field = filler(30_000)
        for (index, word) in pasted.enumerated() { field[index * 200] = word }
        let started = Date()
        XCTAssertEqual(pairs(pasted: pasted, field: field), [])
        XCTAssertLessThan(Date().timeIntervalSince(started), 5)
    }
}
