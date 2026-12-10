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

    // MARK: - Détail des factures (2.1)

    func makeDetail(_ text: String, garages: [GarageRef]) -> ImportCandidate {
        ImportCandidate.make(url: url, text: text, fingerprint: "h", isDuplicate: false, cars: [clio], garages: garages,
                             defaultCar: clio.id, calendar: T.calendar, now: T.date("2026-12-09"))
    }

    func testInvoiceDetailAndKnownGarage() {
        let known = GarageRef(id: UUID(), name: "GARAGE  des tests")
        let c = makeDetail(InvoiceFixtures.atelierBatterie, garages: [GarageRef(id: UUID(), name: "Autre"), known])
        XCTAssertEqual(c.type, .invoice)
        XCTAssertEqual(c.lines.map(\.amountCents), [6_075, 33_601, 18])
        XCTAssertEqual(c.amountHTCents, 39_694)
        XCTAssertEqual(c.vatCents, 8_336)
        XCTAssertEqual(c.invoiceNumber, "26100002")
        XCTAssertEqual(c.repairOrderNumber, "700002")
        XCTAssertEqual(c.title, "Batterie 90Ah 900A VRLA")
        XCTAssertEqual(c.garageChoice, .existing(known.id))
        XCTAssertNil(c.proposedGarage)
        XCTAssertFalse(c.warnings.contains { $0.hasPrefix("Les lignes") })
    }

    func testUnknownGarageIsProposedForCreation() {
        let c = makeDetail(InvoiceFixtures.francaise, garages: [GarageRef(id: UUID(), name: "Garage du Sud")])
        XCTAssertEqual(c.garageChoice, .create(InvoiceHeader(name: "GARAGE DU NORD", address: "12 rue de la Paix 59000 Lille",
                                                             phone: "03 20 00 00 00")))
        XCTAssertEqual(c.proposedGarage?.name, "GARAGE DU NORD")
        XCTAssertEqual(c.title, "")   // deux opérations : pas de titre automatique
    }

    func testNoHeaderMeansNoGarage() {
        let c = makeDetail("FACTURE du 05/03/2026\nRemplacement batterie\nKm 1 000\nTotal TTC 150,00", garages: [])
        XCTAssertEqual(c.garageChoice, .none)
        XCTAssertEqual(c.title, "Remplacement batterie")
        XCTAssertEqual(c.lines, [])
    }

    func testSumWarningOnInvoiceRow() {
        let text = "FACTURE du 05/03/2026\nKm 1 000\nDésignation   Montant\nPlaquettes   80,00\nTotal HT   100,00\nTotal TTC 120,00"
        let c = makeDetail(text, garages: [])
        XCTAssertEqual(c.lines.count, 1)
        XCTAssertTrue(c.warnings.contains { $0.hasPrefix("Les lignes") })
    }

    func testGarageChoiceResolution() {
        let id = UUID()
        let refs = [GarageRef(id: id, name: "Garage des Tests")]
        XCTAssertEqual(ImportGarageChoice.resolve(nil, among: refs), .none)
        XCTAssertEqual(ImportGarageChoice.resolve(InvoiceHeader(name: "  "), among: refs), .none)
        XCTAssertEqual(ImportGarageChoice.resolve(InvoiceHeader(name: "garage des  TESTS"), among: refs), .existing(id))
        XCTAssertEqual(ImportGarageChoice.resolve(InvoiceHeader(name: "Autre"), among: refs), .create(InvoiceHeader(name: "Autre")))
    }
}
