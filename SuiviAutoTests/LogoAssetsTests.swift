import AppKit
import XCTest
@testable import SuiviAuto

final class LogoAssetsTests: XCTestCase {
    func testEveryCatalogEntryHasAnImage() {
        for entry in BrandCatalog.shared.entries + InsurerCatalog.shared.entries {
            XCTAssertNotNil(NSImage(named: entry.asset), "image manquante : \(entry.asset)")
        }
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
