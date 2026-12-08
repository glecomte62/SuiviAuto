import XCTest
@testable import SuiviAuto

final class LogoCatalogTests: XCTestCase {
    func testTitleCase() {
        XCTAssertEqual(TextCase.title("CLIO"), "Clio")
        XCTAssertEqual(TextCase.title("MEGANE E-TECH"), "Megane E-Tech")
        XCTAssertEqual(TextCase.title("308 SW GT"), "308 SW GT")
        XCTAssertEqual(TextCase.title("  c3   aircross "), "C3 Aircross")
    }

    func testBrandMatching() {
        XCTAssertEqual(BrandCatalog.logoName(for: "RENAULT"), "brand-renault")
        XCTAssertEqual(BrandCatalog.logoName(for: "vw"), "brand-volkswagen")
        XCTAssertEqual(BrandCatalog.logoName(for: "Mercedes"), "brand-mercedes-benz")
        XCTAssertEqual(BrandCatalog.logoName(for: "citroen"), "brand-citroen")
        XCTAssertEqual(BrandCatalog.logoName(for: "Škoda"), "brand-skoda")
        XCTAssertEqual(BrandCatalog.logoName(for: "DS Automobiles"), "brand-ds")
        XCTAssertNil(BrandCatalog.logoName(for: "Trabant"))
        XCTAssertNil(BrandCatalog.logoName(for: ""))
        XCTAssertEqual(BrandCatalog.displayName(for: "MERCEDES BENZ"), "Mercedes-Benz")
        XCTAssertEqual(BrandCatalog.displayName(for: "CITROEN"), "Citroën")
    }

    func testInsurerMatching() {
        XCTAssertEqual(InsurerCatalog.logoName(for: "maif"), "insurer-maif")
        XCTAssertEqual(InsurerCatalog.logoName(for: "Crédit Agricole"), "insurer-pacifica")
        XCTAssertEqual(InsurerCatalog.logoName(for: "AG"), "insurer-ag-insurance")
        XCTAssertEqual(InsurerCatalog.logoName(for: "P&V"), "insurer-p-and-v")
        XCTAssertNil(InsurerCatalog.logoName(for: "Assurances Inconnues"))
    }

    func testFindInsurerInText() {
        let text = "ATTESTATION D'ASSURANCE\nAllianz Direct - 1 cours Michelet\nContrat n° 123456"
        XCTAssertEqual(InsurerCatalog.shared.entry(foundIn: text)?.name, "Allianz Direct")   // le plus long à position égale
        XCTAssertEqual(InsurerCatalog.shared.entry(foundIn: "Certificat international - ETHIAS SA")?.name, "Ethias")
        XCTAssertNil(InsurerCatalog.shared.entry(foundIn: "Attestation"))
    }

    func testCatalogsHaveUniqueAssetsAndKeys() {
        for catalog in [BrandCatalog.shared, InsurerCatalog.shared] {
            let assets = catalog.entries.map(\.asset)
            XCTAssertEqual(Set(assets).count, assets.count)
            let keys = catalog.entries.flatMap { [$0.name] + $0.aliases }.map(LogoCatalog.key)
            XCTAssertEqual(Set(keys).count, keys.count, "alias en double")
        }
    }
}
