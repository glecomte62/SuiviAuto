import XCTest
@testable import SuiviAuto

final class CTReportTextParserTests: XCTestCase {
    let now = T.date("2026-12-08")
    func parse(_ s: String) -> CTReportExtraction { CTReportTextParser.parse(s, calendar: T.calendar, now: now) }

    func testFrenchFavorable() {
        let e = parse("""
        PROCÈS-VERBAL DE CONTRÔLE TECHNIQUE
        AUTOSUR Lille Centre - 12 rue Inventée
        Immatriculation AB-123-CD   Date de mise en circulation 15/03/2018
        Date du contrôle : 10/02/2024   Kilométrage : 60 123 km
        Résultat : FAVORABLE
        Date limite de validité : 09/02/2026
        Total TTC 79,90 €
        """)
        XCTAssertEqual(e.result, .favorable)
        XCTAssertEqual(e.invoice.date, T.date("2024-02-10"))
        XCTAssertEqual(e.invoice.mileage, 60_123)
        XCTAssertEqual(e.invoice.amountCents, 7_990)
        XCTAssertEqual(e.validUntil, T.date("2026-02-09"))
        XCTAssertEqual(e.center, "AUTOSUR Lille Centre - 12 rue Inventée")
        XCTAssertEqual(e.plate, "AB-123-CD")
        XCTAssertEqual(e.invoice.operations, [])
    }

    func testFrenchMajorAndCritical() {
        XCTAssertEqual(parse("Résultat : Défavorable pour défaillances majeures\nContre-visite avant le 10/04/2024").result, .defavorable)
        XCTAssertEqual(parse("Résultat du contrôle : Défavorable pour défaillance critique").result, .critique)
    }

    func testLegendDoesNotDecide() {
        // « critique » hors ligne de résultat (légende) : pas de conclusion.
        XCTAssertNil(parse("Défaillances critiques : 0\nDéfaillances majeures : 0").result)
        XCTAssertEqual(parse("Défaillances critiques : 0\nRésultat : favorable").result, .favorable)
    }

    func testBelgianCertificates() {
        XCTAssertEqual(parse("AIBV - Centre de Mons\nRésultat : certificat vert\nValable jusqu'au 01/06/2027").result, .favorable)
        XCTAssertEqual(parse("Résultat / Resultaat : rouge - revisite\nA représenter avant le 15/12/2026").result, .defavorable)
        XCTAssertEqual(parse("Resultaat : rood - verboden te rijden").result, .critique)
        XCTAssertEqual(parse("Résultat : rouge code 1 interdit à la circulation").result, .critique)
        let e = parse("Autosécurité Liège\nGeldig tot 01/06/2027\nKeuringsdatum 01/06/2026")
        XCTAssertEqual(e.validUntil, T.date("2027-06-01"))
        XCTAssertEqual(e.invoice.date, T.date("2026-06-01"))
        XCTAssertEqual(e.center, "Autosécurité Liège")
    }

    func testEmpty() {
        XCTAssertTrue(parse("bonjour").isEmpty)
    }

    func testResultReadsOnlyItsOwnColumn() {
        // Ligne fusionnée par TextLayout : la colonne voisine « contre-visite » ne décide pas.
        let e = parse("Résultat : FAVORABLE   Date limite de contre-visite : —")
        XCTAssertEqual(e.result, .favorable)
        XCTAssertEqual(parse("Kilométrage : 60 123 km   Résultat : DÉFAVORABLE").result, .defavorable)
        XCTAssertEqual(parse("Résultat du contrôle   Favorable").result, .favorable)
    }

    func testPaymentDeadlinesAreNotValidity() {
        XCTAssertNil(parse("Date limite de paiement : 20/02/2024").validUntil)
        XCTAssertEqual(parse("Valable jusqu'au 09/02/2026   Mode de paiement : CB").validUntil, T.date("2026-02-09"))
        XCTAssertNil(parse("Facture payable avant le 15/03/2024").validUntil)
        XCTAssertEqual(parse("A représenter avant le 15/12/2026").validUntil, T.date("2026-12-15"))
        XCTAssertEqual(parse("Date limite de contre-visite : 10/04/2024").validUntil, T.date("2024-04-10"))
    }
}
