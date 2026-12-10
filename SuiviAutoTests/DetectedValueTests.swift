import XCTest
@testable import SuiviAuto

final class DetectedValueTests: XCTestCase {
    func testInvoiceDetectedValuesInOrder() {
        let e = InvoiceExtraction(date: T.date("2026-03-05"), amountCents: 18_990, mileage: 45_230, operations: [.vidange])
        XCTAssertEqual(e.detectedValues.map(\.label), ["Date", "Montant", "Kilométrage", "Opérations"])
        XCTAssertEqual(e.detectedValues.last?.value, "Vidange")
        XCTAssertEqual(InvoiceExtraction().detectedValues, [])
    }

    func testInvoiceDetailDetectedValues() {
        let e = InvoiceTextParser.parse(InvoiceFixtures.atelierBatterie, calendar: T.calendar, now: T.date("2026-12-09"))
        let byLabel = Dictionary(uniqueKeysWithValues: e.detectedValues.map { ($0.label, $0.value) })
        XCTAssertEqual(byLabel["N° facture"], "26100002")
        XCTAssertEqual(byLabel["Montant HT"], Money.format(cents: 39_694))
        XCTAssertEqual(byLabel["TVA"], Money.format(cents: 8_336))
        XCTAssertEqual(byLabel["Garage"], "Garage des Tests")
        XCTAssertEqual(byLabel["Lignes"],
                       "3 lignes (pièces \(Money.format(cents: 33_619)), main-d'œuvre \(Money.format(cents: 6_075)))")
    }

    func testInvoiceLinesSummaryWithDiscount() {
        let e = InvoiceTextParser.parse(InvoiceFixtures.atelierReprog, calendar: T.calendar, now: T.date("2026-12-09"))
        let byLabel = Dictionary(uniqueKeysWithValues: e.detectedValues.map { ($0.label, $0.value) })
        XCTAssertEqual(byLabel["Lignes"],
                       "4 lignes (main-d'œuvre \(Money.format(cents: 7_724)), remise \(Money.format(cents: -38)))")
    }
}
