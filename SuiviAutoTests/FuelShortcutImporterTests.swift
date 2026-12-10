import SwiftData
import XCTest
@testable import SuiviAuto

final class FuelShortcutImporterTests: XCTestCase {
    var ctx: ModelContext!
    var clio: Car!
    var zoe: Car!
    var folder: URL!

    override func setUpWithError() throws {
        ctx = try T.makeContext()
        clio = Car(name: "Clio", firstRegistrationDate: T.date("2020-01-01"))
        zoe = Car(name: "Zoé", firstRegistrationDate: T.date("2021-01-01"))
        zoe.fuelRaw = FuelType.electrique.rawValue
        ctx.insert(clio); ctx.insert(zoe)
        try ctx.save()
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func write(_ text: String) throws {
        try text.write(to: folder.appendingPathComponent(FuelShortcutImporter.pendingName), atomically: true, encoding: .utf8)
    }

    func read(_ name: String) throws -> String {
        try String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)
    }

    func testImportsArchivesAndKeepsRejectedLines() throws {
        try write("""
        Clio;2026-12-01;41000;35,2;1,789;oui
        zoe;2026-12-02;12000;20;0,25;non
        Twingo;2026-12-03;5000;30
        Clio;hier;41500;10
        """)
        let report = try FuelShortcutImporter.importPending(folder: folder, cars: [clio, zoe], context: ctx)
        XCTAssertEqual(report.imported, 2)
        XCTAssertEqual(report.rejected.count, 2)

        XCTAssertEqual(clio.fuelEntries.count, 1)
        let f = try XCTUnwrap(clio.fuelEntries.first)
        XCTAssertEqual(f.totalCents, 6_297)
        XCTAssertEqual(f.energy, .carburant)
        XCTAssertNotNil(f.importKey)
        XCTAssertEqual(zoe.fuelEntries.first?.energy, .electricite, "énergie par défaut d'une voiture électrique")
        XCTAssertEqual(zoe.fuelEntries.first?.isFull, false)

        let pending = try read(FuelShortcutImporter.pendingName)
        XCTAssertTrue(pending.contains("Twingo") && pending.contains("hier"))
        XCTAssertFalse(pending.contains("41000"))
        XCTAssertEqual(try read(FuelShortcutImporter.archiveName).split(separator: "\n").count, 2)
    }

    func testSameLineIsNeverImportedTwice() throws {
        try write("Clio;2026-12-01;41000;35,2;1,789\n")
        _ = try FuelShortcutImporter.importPending(folder: folder, cars: [clio, zoe], context: ctx)
        try write("Clio;2026-12-01;41000;35,2;1,789\n")
        let second = try FuelShortcutImporter.importPending(folder: folder, cars: [clio, zoe], context: ctx)
        XCTAssertEqual(second.imported, 0)
        XCTAssertEqual(second.duplicates, 1)
        XCTAssertEqual(clio.fuelEntries.count, 1)
    }

    func testNoFileGivesEmptyReport() throws {
        XCTAssertTrue(try FuelShortcutImporter.importPending(folder: folder, cars: [clio], context: ctx).isEmpty)
    }

    func testWritesCarList() throws {
        try FuelShortcutImporter.writeCarList([clio, zoe], folder: folder)
        XCTAssertEqual(try read(FuelShortcutImporter.carsName), "Clio\nZoé\n")
    }
}
