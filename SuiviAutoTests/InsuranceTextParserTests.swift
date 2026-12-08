import XCTest
@testable import SuiviAuto

final class InsuranceTextParserTests: XCTestCase {
    func parse(_ s: String) -> InsuranceExtraction { InsuranceTextParser.parse(s, calendar: T.calendar, now: T.date("2026-12-08")) }

    func testFrenchAttestation() {
        let e = parse("""
        MAIF - Attestation d'assurance automobile
        Contrat n° : 1234567 A
        Véhicule AB-123-CD
        Période de validité du 01/04/2026 au 31/03/2027
        """)
        XCTAssertEqual(e.insurer, "MAIF")
        XCTAssertEqual(e.startDate, T.date("2026-04-01"))
        XCTAssertEqual(e.endDate, T.date("2027-03-31"))
        XCTAssertEqual(e.contract, "1234567")
        XCTAssertEqual(e.plate, "AB-123-CD")
    }

    func testBelgianDutch() {
        let e = parse("""
        Internationaal verzekeringsbewijs
        Verzekeraar : Ethias
        Polis nr. 45/123.456
        Geldig van 01/01/2026 tot 31/12/2026
        """)
        XCTAssertEqual(e.insurer, "Ethias")
        XCTAssertEqual(e.endDate, T.date("2026-12-31"))
        XCTAssertEqual(e.contract, "45/123.456")
    }

    func testValidUntilAndUnknownInsurer() {
        let e = parse("Assureur : Mutuelle Imaginaire\nValable jusqu'au 30/06/2027")
        XCTAssertEqual(e.insurer, "Mutuelle Imaginaire")
        XCTAssertEqual(e.endDate, T.date("2027-06-30"))
        XCTAssertNil(e.startDate)
    }

    func testWordsWithoutDigitsAreNotContracts() {
        XCTAssertNil(parse("Police d'assurance automobile").contract)
    }

    func testEmpty() { XCTAssertTrue(parse("bonjour").isEmpty) }
}
