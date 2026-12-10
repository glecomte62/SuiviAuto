import AppKit
import XCTest
@testable import SuiviAuto

final class LogoAssetsTests: XCTestCase {
    private var allEntries: [LogoEntry] { BrandCatalog.shared.entries + InsurerCatalog.shared.entries }

    func testEveryDeclaredAssetHasAnImage() {
        for asset in allEntries.compactMap(\.asset) {
            XCTAssertNotNil(NSImage(named: asset), "image manquante : \(asset)")
        }
    }

    /// Aucune image orpheline : chaque dossier .imageset est référencé par une entrée du catalogue.
    func testNoOrphanImages() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("SuiviAuto/Resources/Assets.xcassets")
        let used = Set(allEntries.compactMap(\.asset))
        var found = 0
        for group in ["BrandLogos", "InsurerLogos"] {
            let dir = root.appendingPathComponent(group)
            let names = try FileManager.default.contentsOfDirectory(atPath: dir.path)
                .filter { $0.hasSuffix(".imageset") }.map { String($0.dropLast(".imageset".count)) }
            for n in names { found += 1; XCTAssertTrue(used.contains(n), "image orpheline : \(n)") }
        }
        XCTAssertGreaterThan(found, 0)
    }

    func testDeadlineItemsCarryInsurerLogo() throws {
        let ctx = try T.makeContext()
        let car = Car(name: "Clio", firstRegistrationDate: T.date("2020-01-01"))
        ctx.insert(car)
        let d = Deadline(label: "Assurance", dueDate: T.date("2027-01-01"), repeatsYearly: true)
        ctx.insert(d); d.car = car; d.insurer = "MAIF"
        let item = DueAggregator.items(for: car, now: T.date("2026-12-08"), calendar: T.calendar).first { $0.source == .deadline }
        XCTAssertEqual(item?.logoAsset, "insurer-maif")
    }
}
