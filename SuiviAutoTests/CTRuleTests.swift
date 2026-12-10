import XCTest
@testable import SuiviAuto

final class CTRuleTests: XCTestCase {
    let firstReg = T.date("2020-03-15")
    func due(_ rule: CTRule, _ records: [CTRecord]) -> CTDue {
        TechnicalInspectionCalculator.nextDue(firstRegistration: firstReg, records: records, rule: rule, calendar: T.calendar)
    }
    let brussels = CTRule.for(country: .be, region: .bruxelles)
    let wallonia = CTRule.for(country: .be, region: .wallonie)
    let flanders = CTRule.for(country: .be, region: .flandre)

    func testFirstInspectionAtFourYearsEverywhere() {
        for rule in [CTRule.france, brussels, wallonia, flanders] {
            XCTAssertEqual(due(rule, []).dueDate, T.date("2024-03-15"))
        }
    }

    func testBelgiumIsYearly() {
        XCTAssertEqual(due(brussels, [CTRecord(date: T.date("2024-03-10"), result: .favorable)]).dueDate, T.date("2025-03-10"))
        XCTAssertEqual(due(wallonia, [CTRecord(date: T.date("2026-10-01"), result: .favorable)]).dueDate, T.date("2027-10-01"))
    }

    func testFlandersBecomesBiennialFromSeptember2026() {
        XCTAssertEqual(due(flanders, [CTRecord(date: T.date("2026-08-31"), result: .favorable)]).dueDate, T.date("2027-08-31"))
        XCTAssertEqual(due(flanders, [CTRecord(date: T.date("2026-09-01"), result: .favorable)]).dueDate, T.date("2028-09-01"))
    }

    func testBelgianCounterVisitWindows() {
        let d = due(brussels, [CTRecord(date: T.date("2026-10-01"), result: .defavorable)])
        XCTAssertEqual(d, CTDue(dueDate: T.date("2026-10-16"), isCounterVisit: true, drivingForbidden: false))
        XCTAssertEqual(due(flanders, [CTRecord(date: T.date("2026-10-01"), result: .defavorable)]).dueDate, T.date("2026-12-01"))
        XCTAssertEqual(due(flanders, [CTRecord(date: T.date("2026-08-01"), result: .defavorable)]).dueDate, T.date("2026-08-16"))
        // revisite favorable dans les 15 jours : nouvelle validité à partir du contrôle initial
        let ok = due(wallonia, [CTRecord(date: T.date("2026-10-01"), result: .defavorable),
                                CTRecord(date: T.date("2026-10-10"), result: .favorable)])
        XCTAssertEqual(ok.dueDate, T.date("2027-10-01"))
    }

    func testPrintedValidityWins() {
        let d = due(wallonia, [CTRecord(date: T.date("2026-10-01"), result: .favorable, validUntil: T.date("2028-10-31"))])
        XCTAssertEqual(d.dueDate, T.date("2028-10-31"))
        let fr = due(.france, [CTRecord(date: T.date("2024-03-10"), result: .favorable, validUntil: T.date("2026-03-09"))])
        XCTAssertEqual(fr.dueDate, T.date("2026-03-09"))
    }

    func testBelgiumWithoutRegionIsYearly() {
        XCTAssertEqual(due(CTRule.for(country: .be, region: nil),
                           [CTRecord(date: T.date("2026-10-01"), result: .favorable)]).dueDate, T.date("2027-10-01"))
    }
}
