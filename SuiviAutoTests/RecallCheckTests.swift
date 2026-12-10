import XCTest
@testable import SuiviAuto

final class RecallCheckTests: XCTestCase {
    func testKnownBrandOpensManufacturerPage() {
        let r = RecallCheck.page(brand: "RENAULT", country: .fr)
        XCTAssertEqual(r.url.absoluteString, "https://www.renault.fr/rappel-renault.html")
        XCTAssertEqual(r.site, "Renault")
        XCTAssertTrue(r.acceptsVIN)
    }

    func testBelgianPageWhenAvailable() {
        XCTAssertEqual(RecallCheck.page(brand: "Kia", country: .be).url.host(), "www.kia.com")
        XCTAssertTrue(RecallCheck.page(brand: "Kia", country: .be).url.path().hasPrefix("/be/"))
    }

    func testFallsBackToFrenchPageForBelgianCar() {
        XCTAssertEqual(RecallCheck.page(brand: "Dacia", country: .be).url.absoluteString,
                       "https://www.dacia.fr/rappel-dacia.html")
    }

    func testVolkswagenAliasAndNoVINField() {
        let r = RecallCheck.page(brand: "VW", country: .fr)
        XCTAssertEqual(r.url.host(), "www.volkswagen.fr")
        XCTAssertFalse(r.acceptsVIN)
    }

    func testUnknownBrandFallsBackToRappelConso() {
        XCTAssertEqual(RecallCheck.page(brand: "Peugeot", country: .fr), .rappelConso)
        XCTAssertEqual(RecallCheck.page(brand: "", country: .fr), .rappelConso)
    }
}
