import XCTest
@testable import MakeReady

/// cover-designs D8: the date line's five formats.
final class CoverDateLineTests: XCTestCase {
    func testEachFormatOnAFixedDate() {
        let date = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 3, day: 1).date!
        XCTAssertEqual(CoverDateLine.text(format: .day, day: 3, date: date, uppercase: false), "Day 3")
        XCTAssertEqual(CoverDateLine.text(format: .monthDay, day: 3, date: date, uppercase: false), "Mar 1")
        XCTAssertEqual(CoverDateLine.text(format: .weekday, day: 3, date: date, uppercase: false), "Sunday")
        XCTAssertEqual(CoverDateLine.text(format: .year, day: 3, date: date, uppercase: false), "2026")
        XCTAssertEqual(CoverDateLine.text(format: .monthYear, day: 3, date: date, uppercase: true), "MAR 2026")
        XCTAssertNil(CoverDateLine.text(format: .day, day: nil, date: date, uppercase: false))
    }
}
