import XCTest
@testable import SuiviAuto

final class DocumentClassifierTests: XCTestCase {
    func c(_ s: String) -> ImportDocumentType { DocumentClassifier.classify(s) }

    func testRegistration() {
        XCTAssertEqual(c("RÉPUBLIQUE FRANÇAISE   CERTIFICAT D'IMMATRICULATION\nA AB-123-CD   B 15/03/2018\nD.1 RENAULT   D.3 CLIO\nE VF1AAAAA012345678\nP.3 GO"), .registration)
        XCTAssertEqual(c("KONINKRIJK BELGIË - Inschrijvingsbewijs\nA 1-ABC-234\nD.1 VOLKSWAGEN"), .registration)
    }

    func testCTReport() {
        XCTAssertEqual(c("PROCÈS-VERBAL DE CONTRÔLE TECHNIQUE\nAUTOSUR Lille\nRésultat : FAVORABLE\nTotal TTC 79,90 €"), .ctReport)
        XCTAssertEqual(c("AIBV - Certificat de visite\nRésultat : vert\nValable jusqu'au 01/06/2027"), .ctReport)
    }

    func testInsurance() {
        XCTAssertEqual(c("MAIF - Attestation d'assurance automobile\nContrat n° 1234567\nPériode de validité du 01/04/2026 au 31/03/2027"), .insurance)
        XCTAssertEqual(c("Internationaal verzekeringsbewijs\nVerzekeraar : Ethias\nGeldig van 01/01/2026 tot 31/12/2026"), .insurance)
    }

    func testInvoice() {
        XCTAssertEqual(c("GARAGE DU NORD\nFACTURE N° 2026-104 du 05/03/2026\nVidange + filtre à huile\nMain d'oeuvre 45,00\nTotal TTC 189,90 €"), .invoice)
        XCTAssertEqual(c("DEVIS n° 88\nRemplacement courroie de distribution\nNet à payer 650,00 €"), .invoice)
    }

    func testUnknown() {
        XCTAssertEqual(c("Bonjour, voici la photo de la voiture."), .unknown)
        XCTAssertEqual(c(""), .unknown)
    }

    func testCTInvoiceStaysCT() {
        // un PV de CT porte souvent un montant TTC : il reste un PV
        XCTAssertEqual(c("Contrôle technique périodique\nDate du contrôle : 10/02/2024\nRésultat : Défavorable\nFacture TTC 79,90"), .ctReport)
    }

    func testQuoteDetection() {
        XCTAssertTrue(DocumentClassifier.isQuote("DEVIS n° 88\nTotal 650,00"))
        XCTAssertTrue(DocumentClassifier.isQuote("OFFERTE nr 12"))
        XCTAssertFalse(DocumentClassifier.isQuote("FACTURE n° 12\nselon devis 88 accepté"))
    }
}
