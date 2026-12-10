import XCTest
@testable import SuiviAuto

final class PlateVINTests: XCTestCase {
    func testNormalizeFrenchAndBelgian() {
        XCTAssertEqual(Plate.normalize("ab 123 cd")?.plate, "AB-123-CD")
        XCTAssertEqual(Plate.normalize("AB123CD")?.country, .fr)
        XCTAssertEqual(Plate.normalize("1abc234")?.plate, "1-ABC-234")
        XCTAssertEqual(Plate.normalize("1-ABC-234")?.country, .be)
        XCTAssertEqual(Plate.normalize("ABC 123")?.plate, "ABC-123")   // ancienne plaque belge
        XCTAssertNil(Plate.normalize("AI-123-CD"))                        // I interdit en France
        XCTAssertNil(Plate.normalize("123 ABC 59"))
    }

    func testIsValidDependsOnCountry() {
        XCTAssertTrue(Plate.isValid("AB-123-CD", country: .fr))
        XCTAssertFalse(Plate.isValid("1-ABC-234", country: .fr))
        XCTAssertTrue(Plate.isValid("1-ABC-234", country: .be))
        XCTAssertTrue(Plate.isValid("ABC-123", country: .be))
    }

    func testDetectInText() {
        let found = Plate.detect(in: "Véhicule immatriculé AB-123-CD, ancien 2 XYZ 987.")
        XCTAssertEqual(found.map(\.plate), ["AB-123-CD", "2-XYZ-987"])
        XCTAssertEqual(found.map(\.country), [.fr, .be])
        XCTAssertEqual(Plate.detect(in: "VIN VF1AAAAA012345678").map(\.plate), [])   // jamais à l'intérieur d'un VIN
        XCTAssertEqual(Plate.detect(in: "TVA 123 456").map(\.plate), [])
    }

    func testKeyIgnoresSeparators() {
        XCTAssertEqual(Plate.key("ab-123 cd"), "AB123CD")
    }

    func testVINValidation() {
        XCTAssertTrue(VIN.isValid("VF1AAAAA012345678"))
        XCTAssertTrue(VIN.isValid(" vf1aaaaa012345678 "))
        XCTAssertFalse(VIN.isValid("VF1AAAAA01234567"))      // 16 caractères
        XCTAssertFalse(VIN.isValid("VF1AAAAO012345678"))     // O interdit
    }

    func testVINCorrection() {
        XCTAssertEqual(VIN.corrected("VF1AAAAA0I2345678"), "VF1AAAAA012345678")
        XCTAssertEqual(VIN.corrected("VF1 AAAAA 012345678"), "VF1AAAAA012345678")
        XCTAssertEqual(VIN.corrected("VF1AAAAAO12345678"), "VF1AAAAA012345678")
        XCTAssertNil(VIN.corrected("ABC"))
    }

    func testFindVINInText() {
        XCTAssertEqual(VIN.find(in: "E  VF1AAAAA012345678  F.1 1500"), "VF1AAAAA012345678")
        XCTAssertNil(VIN.find(in: "CERTIFICATDIMMATRICULATION"))   // pas assez de chiffres
    }

    func testCommonWordsAreNotBelgianPlates() {
        for text in ["garantie 5 ans 100 000 km", "1 EUR 100", "Remise 2 TTC 150", "TVA 6 PAR 100", "BTW 6 TVA 210"] {
            XCTAssertEqual(Plate.detect(in: text).map(\.plate), [], text)
        }
    }

    func testPlatesOnVehicleLinesComeFirst() {
        let found = Plate.detect(in: "Réf. pièce 2-ABC-123\nImmatriculation : 1-XYZ-789\nDevis AB-123-CD")
        XCTAssertEqual(found.map(\.plate), ["1-XYZ-789", "2-ABC-123", "AB-123-CD"])
        XCTAssertEqual(Plate.detect(in: "Atelier AB-123-CD\nKenteken 1-XYZ-789").first?.plate, "1-XYZ-789")
    }
}
