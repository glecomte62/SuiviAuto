import XCTest
@testable import SuiviAuto

final class InvoiceHeaderParserTests: XCTestCase {
    func testBelgianHeaderKeepsNameWithoutLegalForm() {
        let expected = InvoiceHeader(name: "Garage des Tests", address: "Rue de l'Exemple 12, 7000 Mons", phone: "065/00.00.00")
        XCTAssertEqual(InvoiceHeaderParser.parse(InvoiceFixtures.atelierBatterie), expected)
        // L'adresse du client (« 7100 LA LOUVIERE ») et le numéro de TVA ne remplacent pas ceux du garage.
        XCTAssertEqual(InvoiceHeaderParser.parse(InvoiceFixtures.atelierReprog), expected)
    }

    func testFrenchHeaderWithPhoneOnAddressLine() {
        XCTAssertEqual(InvoiceHeaderParser.parse(InvoiceFixtures.francaise),
                       InvoiceHeader(name: "GARAGE DU NORD", address: "12 rue de la Paix 59000 Lille", phone: "03 20 00 00 00"))
    }

    func testNameAndAddressOnSameLine() {
        XCTAssertEqual(InvoiceHeaderParser.parse("GARAGE DU NORD - 12 rue de la Paix 59000 Lille\nTél. 03 20 00 00 00\nFACTURE N° 12345"),
                       InvoiceHeader(name: "GARAGE DU NORD", address: "12 rue de la Paix 59000 Lille", phone: "03 20 00 00 00"))
    }

    func testOnlyLegalFormVariantsAreMerged() {
        XCTAssertEqual(InvoiceHeaderParser.parse("AUTO SERVICE SPRL\nGarage du Centre\nRue Inventée 3, 6000 Charleroi")?.name,
                       "AUTO SERVICE SPRL")
        XCTAssertEqual(InvoiceHeaderParser.parse("Garage Exemple\nGARAGE EXEMPLE SARL\n3 rue Inventée 62000 Arras")?.name,
                       "Garage Exemple")
    }

    func testNoHeader() {
        XCTAssertNil(InvoiceHeaderParser.parse("Merci de votre visite"))
        XCTAssertNil(InvoiceHeaderParser.parse(""))
        XCTAssertNil(InvoiceHeaderParser.parse("FACTURE N° 12345\nTotal TTC 10,00"))
    }
}
