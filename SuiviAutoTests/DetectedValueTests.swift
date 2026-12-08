import XCTest
@testable import SuiviAuto

final class DetectedValueTests: XCTestCase {
    func testInvoiceDetectedValuesInOrder() {
        let e = InvoiceExtraction(date: T.date("2026-03-05"), amountCents: 18_990, mileage: 45_230, operations: [.vidange])
        XCTAssertEqual(e.detectedValues.map(\.label), ["Date", "Montant", "Kilométrage", "Opérations"])
        XCTAssertEqual(e.detectedValues.last?.value, "Vidange")
        XCTAssertEqual(InvoiceExtraction().detectedValues, [])
    }
}
