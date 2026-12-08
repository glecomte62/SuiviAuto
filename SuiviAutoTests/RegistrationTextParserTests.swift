import XCTest
@testable import SuiviAuto

final class RegistrationTextParserTests: XCTestCase {
    /// Carte grise française inventée, telle que sortie de TextLayout (colonnes séparées par 3 espaces).
    let french = """
    RÉPUBLIQUE FRANÇAISE   CERTIFICAT D'IMMATRICULATION
    A AB-123-CD   B 15/03/2018
    C.1 DUPONT JEAN
    D.1 RENAULT   D.2 RJA1B5   D.3 CLIO
    E VF1AAAAA012345678   F.1 1650
    P.1 1461   P.3 GO   P.6 5
    """

    func testFrenchRegistration() {
        let e = RegistrationTextParser.parse(french, calendar: T.calendar)
        XCTAssertEqual(e.plate, "AB-123-CD")
        XCTAssertEqual(e.firstRegistration, T.date("2018-03-15"))
        XCTAssertEqual(e.brand, "Renault")
        XCTAssertEqual(e.model, "Clio")
        XCTAssertEqual(e.vin, "VF1AAAAA012345678")
        XCTAssertEqual(e.fuel, .diesel)
        XCTAssertEqual(e.country, .fr)
    }

    func testValueOnFollowingLine() {
        let text = "D.1\nPEUGEOT\nD.3\n308 SW\nP.3\nES"
        let e = RegistrationTextParser.parse(text, calendar: T.calendar)
        XCTAssertEqual(e.brand, "Peugeot")
        XCTAssertEqual(e.model, "308 SW")
        XCTAssertEqual(e.fuel, .essence)
    }

    func testBelgianRegistrationWithFuelInWords() {
        let text = """
        ROYAUME DE BELGIQUE - KONINKRIJK BELGIË
        A 1-ABC-234   B 02/05/2019
        D.1 VOLKSWAGEN   D.3 GOLF
        E WVWZZZAAAAA123456
        P.3 Essence/Benzine
        """
        let e = RegistrationTextParser.parse(text, calendar: T.calendar)
        XCTAssertEqual(e.plate, "1-ABC-234")
        XCTAssertEqual(e.country, .be)
        XCTAssertEqual(e.brand, "Volkswagen")
        XCTAssertEqual(e.fuel, .essence)
        XCTAssertEqual(e.vin, "WVWZZZAAAAA123456")
    }

    func testFuelCodes() {
        let cases: [(String, FuelType?)] = [("ES", .essence), ("GO", .diesel), ("EH", .hybride), ("EE", .hybride),
                                            ("EL", .electrique), ("Elektriciteit", .electrique), ("GP", .gpl),
                                            ("LPG", .gpl), ("EG", .gpl), ("FE", nil)]
        for (raw, expected) in cases {
            XCTAssertEqual(RegistrationTextParser.fuel(from: raw), expected, raw)
        }
    }

    func testOCRConfusionInVINIsCorrected() {
        let e = RegistrationTextParser.parse("E VF1AAAAAO12345678", calendar: T.calendar)
        XCTAssertEqual(e.vin, "VF1AAAAA012345678")
    }

    func testMissingFieldsStayNil() {
        let e = RegistrationTextParser.parse("D.1 RENAULT", calendar: T.calendar)
        XCTAssertEqual(e.brand, "Renault")
        XCTAssertNil(e.plate); XCTAssertNil(e.vin); XCTAssertNil(e.firstRegistration); XCTAssertNil(e.fuel)
        XCTAssertTrue(RegistrationTextParser.parse("bonjour", calendar: T.calendar).isEmpty)
    }

    func testValueWordsAreNotTakenForCodes() {
        // « ES » ne doit pas être lu comme la rubrique E.
        let e = RegistrationTextParser.parse("P.3 ES", calendar: T.calendar)
        XCTAssertNil(e.vin)
        XCTAssertEqual(e.fuel, .essence)
    }

    func testDetectedValues() {
        let e = RegistrationTextParser.parse(french, calendar: T.calendar)
        XCTAssertEqual(e.detectedValues.map(\.label),
                       ["Immatriculation", "Pays", "1re immatriculation", "Marque", "Modèle", "N° VIN", "Carburant"])
    }
}
