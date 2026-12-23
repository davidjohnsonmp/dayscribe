import XCTest
@testable import DayScribe

final class DayScribeTests: XCTestCase {
    func testTimecodeSupportsSixteenHourRecordings() {
        XCTAssertEqual(Timecode.string(from: 57_600), "16:00:00")
        XCTAssertEqual(Timecode.srt(3_661.234), "01:01:01,234")
    }

    func testChunkerPreservesEverySegmentAndOrder() {
        let segments = (0..<30).map { index in
            TranscriptSegment(start: Double(index * 10), end: Double(index * 10 + 5),
                              text: String(repeating: "word ", count: 90), language: "ko")
        }
        let chunks = TranscriptChunker.chunks(segments, characterLimit: 2_000)
        XCTAssertGreaterThan(chunks.count, 1)
        XCTAssertEqual(chunks.flatMap { $0 }.map(\.id), segments.map(\.id))
    }

    func testChunkerReturnsEmptyForEmptyInput() {
        XCTAssertTrue(TranscriptChunker.chunks([]).isEmpty)
    }
}
