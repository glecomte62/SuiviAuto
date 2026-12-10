import XCTest
@testable import SuiviAuto

final class DueChipTextTests: XCTestCase {
    let now = T.date("2026-01-10")

    func text(_ status: DueStatus, _ date: String?, km: Int? = nil) -> String {
        DueChipText.text(status: status, dueDate: date.map { T.date($0) }, remainingKm: km, now: now, calendar: T.calendar)
    }

    func testOverdueAlwaysSaysOverdue() {
        XCTAssertEqual(text(.overdue, "2026-01-01"), "dépassé")
        XCTAssertEqual(text(.overdue, nil, km: -300), "dépassé")
    }

    func testOkUsesMonthsWeeksDays() {
        XCTAssertEqual(text(.ok, "2026-05-30"), "✓ 4 mois")      // 140 jours
        XCTAssertEqual(text(.ok, "2026-03-11"), "✓ 2 mois")      // 60 jours
    }

    func testYearsBeyondOneYear() {
        XCTAssertEqual(text(.ok, "2027-01-10"), "✓ 1 an")       // 365 jours
        XCTAssertEqual(text(.ok, "2028-07-10"), "✓ 2 ans")      // 912 jours
        XCTAssertEqual(text(.ok, "2027-01-09"), "✓ 12 mois")    // 364 jours
    }

    func testSoonUsesWeeksOrDays() {
        XCTAssertEqual(text(.soon, "2026-02-07"), "dans 4 sem.") // 28 jours
        XCTAssertEqual(text(.soon, "2026-01-24"), "dans 2 sem.") // 14 jours
        XCTAssertEqual(text(.soon, "2026-01-23"), "dans 13 j")
        XCTAssertEqual(text(.soon, "2026-01-10"), "aujourd'hui")
    }

    func testKmWinsWhenItMakesTheDeadlineClose() {
        XCTAssertEqual(text(.soon, "2026-06-01", km: 800), Fmt.km(800))
    }

    func testDateWinsWhenKmIsFar() {
        XCTAssertEqual(text(.ok, "2026-05-30", km: 9_000), "✓ 4 mois")
    }

    func testKmOnlyWhenNoDate() {
        XCTAssertEqual(text(.ok, nil, km: 2_100), "✓ " + Fmt.km(2_100))
    }

    func testNothingKnownFallsBackToStatusLabel() {
        XCTAssertEqual(text(.ok, nil), DueStatus.ok.label)
    }
}
