import XCTest
@testable import SuiviAuto

final class ImportCandidateTests: XCTestCase {
    let clio = CarRef(id: UUID(), plate: "AB-123-CD", vin: "")
    let url = URL(fileURLWithPath: "/tmp/doc.pdf")
    func make(_ text: String, defaultCar: UUID? = nil, duplicate: Bool = false) -> ImportCandidate {
        ImportCandidate.make(url: url, text: text, fingerprint: "h", isDuplicate: duplicate, cars: [clio],
                             defaultCar: defaultCar, calendar: T.calendar, now: T.date("2026-12-09"))
    }

    func testInvoiceRow() {
        let c = make("GARAGE\nFACTURE du 05/03/2026\nVéhicule AB-123-CD\nVidange + filtre a huile\nKilometrage : 45 230 km\nTotal TTC 189,90 EUR")
        XCTAssertEqual(c.type, .invoice)
        XCTAssertEqual(c.carID, clio.id)
        XCTAssertEqual(c.date, T.date("2026-03-05"))
        XCTAssertEqual(c.mileage, 45_230)
        XCTAssertEqual(c.amountCents, 18_990)
        XCTAssertEqual(c.operations, [.vidange, .filtres])
        XCTAssertFalse(c.isQuote)
        XCTAssertTrue(c.isSelected)
        XCTAssertEqual(c.problems, [])
    }

    func testMissingCarAndMileageBlock() {
        let c = make("FACTURE du 05/03/2026\nTotal TTC 189,90 EUR")
        XCTAssertNil(c.carID)
        XCTAssertEqual(c.problems, ["Voiture à choisir", "Kilométrage à saisir"])
        XCTAssertEqual(make("FACTURE du 05/03/2026\nKm 1 000\nTotal TTC 1,00", defaultCar: clio.id).problems, [])
    }

    func testCTRowNeedsResult() {
        var c = make("Contrôle technique\nDate du contrôle : 10/02/2024\nKilométrage : 60 123 km", defaultCar: clio.id)
        XCTAssertEqual(c.type, .ctReport)
        XCTAssertEqual(c.problems, ["Résultat du CT à choisir"])
        c.ctResult = .favorable
        XCTAssertEqual(c.problems, [])
    }

    func testInsuranceUsesEndDate() {
        let c = make("Attestation d'assurance\nMAIF\nPériode de validité du 01/04/2026 au 31/03/2027", defaultCar: clio.id)
        XCTAssertEqual(c.type, .insurance)
        XCTAssertEqual(c.date, T.date("2027-03-31"))
        XCTAssertEqual(c.insurance?.insurer, "MAIF")
        XCTAssertEqual(c.problems, [])
    }

    func testChangingTypeKeepsReadValues() {
        var c = make("Attestation d'assurance\nMAIF\nPériode de validité du 01/04/2026 au 31/03/2027", defaultCar: clio.id)
        c.type = .unknown
        XCTAssertEqual(c.problems, [])
        c.type = .invoice
        XCTAssertEqual(c.problems, ["Kilométrage à saisir"])
    }

    func testDuplicateAndUnreadableAreUnchecked() {
        XCTAssertFalse(make("FACTURE du 05/03/2026", defaultCar: clio.id, duplicate: true).isSelected)
        XCTAssertTrue(make("FACTURE du 05/03/2026", defaultCar: clio.id, duplicate: true).warnings.contains("Déjà importé"))
        let unreadable = ImportCandidate.unreadable(url: url, fingerprint: nil, defaultCar: clio.id)
        XCTAssertEqual(unreadable.type, .unknown)
        XCTAssertFalse(unreadable.isSelected)
        XCTAssertEqual(unreadable.warnings, ["Illisible"])
        XCTAssertFalse(make("Bonjour", defaultCar: clio.id).isSelected) // inconnu : décoché
    }

    func testOtherCarWarning() {
        let c = make("FACTURE du 05/03/2026\nVéhicule EF-456-GH\nKm 1 000", defaultCar: clio.id)
        XCTAssertEqual(c.carID, clio.id)   // voiture par défaut
        XCTAssertTrue(c.warnings.contains("Plaque lue : EF-456-GH"))
    }
}
