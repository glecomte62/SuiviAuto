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

    func testContractStartDateDoesNotHideValidityPeriod() {
        let e = parse("""
        MAIF - Attestation d'assurance automobile
        Date d'effet du contrat : 01/03/2019
        Conditions générales suivant avenant du 15/06/2024
        Période de validité du 01/04/2026 au 31/03/2027
        """)
        XCTAssertEqual(e.startDate, T.date("2026-04-01"))
        XCTAssertEqual(e.endDate, T.date("2027-03-31"))
    }

    func testDuLineNeedsTwoDates() {
        let e = parse("Date d'effet du contrat : 01/03/2019\nÉditée le 05/03/2026 avant envoi")
        XCTAssertNil(e.endDate)
        XCTAssertNil(e.startDate)
        let f = parse("Attestation n° 12\nDu 01/04/2026 au 31/03/2027")
        XCTAssertEqual(f.startDate, T.date("2026-04-01"))
        XCTAssertEqual(f.endDate, T.date("2027-03-31"))
    }

    /// Carte verte belge (texte réel anonymisé) : « V A L A B L E », « DU AU », ligne d'en-tête
    /// « Jour Mois Année », puis les deux dates en chiffres séparés par des espaces.
    func testBelgianGreenCardSpacedDatesBelowHeader() {
        let e = parse("""
        1. INTERNATIONAL MOTOR INSURANCE CARD   2. ÉMISE AVEC L'AUTORISATION DU
        1. CARTE INTERNATIONALE D'ASSURANCE AUTOMOBILE   BUREAU BELGE DES ASSUREURS AUTOMOBILES
        3.    V A L A B L E    4. Code pays/Code Assureur/Numéro
        DU AU
        Jour    Mois    Année    Jour    Mois    Année
        10    03    2026    30    04    2027   B / 0039 / 111 222 333
        (ces deux dates comprises)
        5. No. d'immatriculation (ou à défaut) No. châssis ou No. du moteur :    6. Catégorie du véhicule*    7. Marque du véhicule
        1-ABC-234   F   BURSTNER
        8. Validité territoriale
        Cette carte est valable pour les pays dont la case n'est pas rayée
        t 02 550 05 55
        10. Cette carte a été délivrée par :    11. Signature de l'assureur
        AXA Belgium
        """)
        XCTAssertEqual(e.startDate, T.date("2026-03-10"))
        XCTAssertEqual(e.endDate, T.date("2027-04-30"))
        XCTAssertEqual(e.insurer, "AXA")
    }

    func testSpacedDatesOnlyCountOnPeriodLines() {
        let e = parse("Assureur : AXA\nTél. 10 03 2026 99\nRéférence 30 04 2027")
        XCTAssertNil(e.endDate)
    }

    func testLabelledInsurerWinsOverFreeText() {
        let e = parse("Assureur : Mutuelle Imaginaire\nRèglement par prélèvement - paiement ING\nValable jusqu'au 30/06/2027")
        XCTAssertEqual(e.insurer, "Mutuelle Imaginaire")
        // Libellé reconnu par le catalogue : nom du catalogue.
        XCTAssertEqual(parse("Verzekeraar : AG").insurer, "AG Insurance")
        XCTAssertEqual(parse("Compagnie : allianz direct sa").insurer, "Allianz Direct")
    }

    func testAmbiguousAliasesAreNotSearchedInFreeText() {
        XCTAssertNil(parse("Geldig van 1 april 2026 tot 31 maart 2027").insurer)
        XCTAssertNil(parse("Virement ING - réf AG 2026 - CIC").insurer)
        XCTAssertEqual(parse("Certificat international - ETHIAS SA").insurer, "Ethias")
    }

    func testTypographicApostrophes() {
        let e = parse("Société d’assurances : Mutuelle Imaginaire\nPolice d’assurance n° 98765\nValable jusqu’au 30/06/2027")
        XCTAssertEqual(e.insurer, "Mutuelle Imaginaire")
        XCTAssertEqual(e.contract, "98765")
        XCTAssertEqual(e.endDate, T.date("2027-06-30"))
    }
}
