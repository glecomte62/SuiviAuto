import SwiftData
import XCTest
@testable import SuiviAuto

final class CarAnalyticsTests: XCTestCase {
    var ctx: ModelContext!
    var car: Car!

    override func setUpWithError() throws {
        ctx = try T.makeContext()
        car = Car(name: "Clio test", firstRegistrationDate: T.date("2020-01-01"))
        ctx.insert(car)
    }

    @discardableResult
    func intervention(_ status: InterventionStatus = .facture,
                      lines: [(InvoiceLineCategory, Int?)] = []) -> Intervention {
        let i = Intervention(date: T.date("2026-01-10"), mileage: 40_000, kind: .reparation, status: status)
        ctx.insert(i); i.car = car
        for (n, (category, cents)) in lines.enumerated() {
            let l = InvoiceLine(position: n, label: "Ligne \(n)", amountCents: cents, category: category)
            ctx.insert(l); l.intervention = i
        }
        return i
    }

    func testLineSpendingSumsDetailedInvoicesByCategory() {
        intervention(lines: [(.piece, 10_000), (.mainOeuvre, 5_000), (.taxe, 150)])
        intervention(lines: [(.piece, 2_345), (.piece, 100), (.autre, -38)])
        intervention()                                   // facture sans lignes
        intervention(.devis, lines: [(.piece, 99_999)])  // devis : jamais compté

        let s = CarAnalytics.lineSpending(for: car)
        XCTAssertEqual(s.totals, [.piece: 12_445, .mainOeuvre: 5_000, .taxe: 150, .autre: -38])
        XCTAssertEqual(s.detailedInvoices, 2)
        XCTAssertEqual(s.invoicesWithoutLines, 1)
    }

    func testLineSpendingEmptyWithoutLines() {
        intervention()
        let s = CarAnalytics.lineSpending(for: car)
        XCTAssertEqual(s.totals, [:])
        XCTAssertEqual(s.detailedInvoices, 0)
        XCTAssertEqual(s.invoicesWithoutLines, 1)
        XCTAssertNil(s.text)
    }

    func testLineWithoutAmountCountsAsDetailed() {
        intervention(lines: [(.mainOeuvre, nil)])
        let s = CarAnalytics.lineSpending(for: car)
        XCTAssertEqual(s.detailedInvoices, 1)
        XCTAssertEqual(s.totals, [.mainOeuvre: 0])
    }

    func testSummaryText() {
        let pieces = Money.format(cents: 123_400), mo = Money.format(cents: 56_700), taxes = Money.format(cents: 150)
        let s = LineSpending(totals: [.piece: 123_400, .mainOeuvre: 56_700, .taxe: 150, .autre: 0],
                             detailedInvoices: 5, invoicesWithoutLines: 2)
        XCTAssertEqual(s.text, "Pièces \(pieces) · Main-d'œuvre \(mo) · Taxes \(taxes) (sur 5 factures détaillées)")
        let one = LineSpending(totals: [.mainOeuvre: 56_700], detailedInvoices: 1, invoicesWithoutLines: 0)
        XCTAssertEqual(one.text, "Main-d'œuvre \(mo) (sur 1 facture détaillée)")
    }

    func testCategorySummaryKeepsOrderAndSkipsZero() {
        let totals: [InvoiceLineCategory: Int] = [.mainOeuvre: 5_000, .piece: 10_000, .taxe: 0]
        XCTAssertEqual(LineSpending.summary(totals),
                       "Pièces \(Money.format(cents: 10_000)) · Main-d'œuvre \(Money.format(cents: 5_000))")
        XCTAssertEqual(LineSpending.summary([.taxe: 150, .piece: 100], categories: [.piece, .mainOeuvre]),
                       "Pièces \(Money.format(cents: 100))")
        XCTAssertNil(LineSpending.summary([.taxe: 150], categories: [.piece, .mainOeuvre]))
        XCTAssertNil(LineSpending.summary([:]))
    }
}
