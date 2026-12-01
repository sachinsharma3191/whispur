import XCTest
@testable import Whispur

/// The cap history, diagnostics and request logs share: the newest items
/// always stay, and so do a limited number of older pinned ones.
final class PinnedTrimTests: XCTestCase {
    private struct Entry: Equatable {
        let id: Int
        let pinned: Bool
    }

    /// Newest first, like the stores. Ids at or above `count` are never used.
    private func entries(_ count: Int, pinned: Set<Int> = []) -> [Entry] {
        (0..<count).map { Entry(id: $0, pinned: pinned.contains($0)) }
    }

    private func trim(_ items: [Entry], maxItems: Int, maxPinnedItems: Int) -> (kept: [Int], dropped: [Int]) {
        let result = PinnedTrim.trim(items, maxItems: maxItems, maxPinnedItems: maxPinnedItems, isPinned: \.pinned)
        return (result.kept.map(\.id), result.dropped.map(\.id))
    }

    func testNothingIsTrimmedAtOrUnderTheCap() {
        let items = entries(5, pinned: [1, 4])
        let atCap = PinnedTrim.trim(items, maxItems: 5, maxPinnedItems: 2, isPinned: \.pinned)
        XCTAssertEqual(atCap.kept, items)
        XCTAssertTrue(atCap.dropped.isEmpty)

        let underCap = PinnedTrim.trim(items, maxItems: 8, maxPinnedItems: 2, isPinned: \.pinned)
        XCTAssertEqual(underCap.kept, items)
        XCTAssertTrue(underCap.dropped.isEmpty)
    }

    func testWithoutPinnedItemsOnlyTheNewestAreKept() {
        let result = trim(entries(6), maxItems: 3, maxPinnedItems: 2)
        XCTAssertEqual(result.kept, [0, 1, 2])
        XCTAssertEqual(result.dropped, [3, 4, 5])
    }

    func testOlderPinnedItemsSurviveABurstOfNormalOnes() {
        // Ids 4 and 7 are old failures; 0...2 are the newest.
        let result = trim(entries(9, pinned: [4, 7]), maxItems: 3, maxPinnedItems: 2)
        XCTAssertEqual(result.kept, [0, 1, 2, 4, 7])
        XCTAssertEqual(result.dropped, [3, 5, 6, 8])
    }

    func testOnlyTheNewestPinnedItemsFitTheirOwnCap() {
        let result = trim(entries(8, pinned: [3, 4, 5, 6]), maxItems: 2, maxPinnedItems: 2)
        XCTAssertEqual(result.kept, [0, 1, 3, 4])
        XCTAssertEqual(result.dropped, [2, 5, 6, 7])
    }

    func testPinnedItemsInsideTheNewestWindowDoNotUseThePinnedCap() {
        // Id 1 is already kept as one of the newest, so both older pinned
        // items still fit.
        let result = trim(entries(7, pinned: [1, 4, 5]), maxItems: 3, maxPinnedItems: 2)
        XCTAssertEqual(result.kept, [0, 1, 2, 4, 5])
        XCTAssertEqual(result.dropped, [3, 6])
    }

    func testZeroPinnedCapDropsEveryOlderItem() {
        let result = trim(entries(5, pinned: [3, 4]), maxItems: 2, maxPinnedItems: 0)
        XCTAssertEqual(result.kept, [0, 1])
        XCTAssertEqual(result.dropped, [2, 3, 4])
    }

    func testKeptAndDroppedStayNewestFirstAndCoverEveryItem() {
        let items = entries(12, pinned: [2, 5, 6, 9, 11])
        let result = trim(items, maxItems: 4, maxPinnedItems: 3)
        XCTAssertEqual(result.kept, result.kept.sorted())
        XCTAssertEqual(result.dropped, result.dropped.sorted())
        XCTAssertEqual((result.kept + result.dropped).sorted(), items.map(\.id))
    }

    func testEmptyInput() {
        let result = PinnedTrim.trim([Entry](), maxItems: 3, maxPinnedItems: 2, isPinned: \.pinned)
        XCTAssertTrue(result.kept.isEmpty)
        XCTAssertTrue(result.dropped.isEmpty)
    }
}
