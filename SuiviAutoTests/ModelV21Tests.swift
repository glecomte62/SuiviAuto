import SwiftData
import XCTest
@testable import SuiviAuto

final class ModelV21Tests: XCTestCase {
    func testOpensPreviousFixturesWithNewDefaults() throws {
        for name in ["v1_0", "v1_1", "v2_0"] {
            let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: tmp) }
            let store = try T.copyFixture(name, to: tmp)
            let container = try ModelContainer(for: Schema(SchemaModels.all), configurations: ModelConfiguration(url: store))
            let ctx = ModelContext(container)
            let cars = try ctx.fetch(FetchDescriptor<Car>())
            XCTAssertEqual(cars.count, 1, name)
            XCTAssertEqual(cars[0].country, .fr, name)
            XCTAssertNil(cars[0].beRegion, name)
            XCTAssertEqual(cars[0].documents, [], name)
            for d in try ctx.fetch(FetchDescriptor<Deadline>()) { XCTAssertEqual(d.insurer, "", name) }
            for i in try ctx.fetch(FetchDescriptor<Intervention>()) { XCTAssertNil(i.ctValidUntil, name) }
            for doc in try ctx.fetch(FetchDescriptor<StoredDocument>()) {
                XCTAssertNil(doc.car, name)
                XCTAssertEqual(doc.label, "", name)
            }
            if name == "v2_0" {
                XCTAssertEqual(cars[0].plate, "AB-123-CD")
                XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Intervention>()), 2)
                XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Deadline>()), 2)
                let docs = try ctx.fetch(FetchDescriptor<StoredDocument>())
                XCTAssertEqual(docs.count, 1)
                XCTAssertNotNil(docs[0].intervention)
            }
        }
    }

    func testCountryAndRegionRoundTrip() throws {
        let ctx = try T.makeContext()
        let car = Car(name: "Golf", firstRegistrationDate: T.date("2020-01-01"))
        ctx.insert(car)
        XCTAssertEqual(car.countryRaw, "fr")
        car.country = .be
        car.beRegion = .flandre
        try ctx.save()
        XCTAssertEqual(car.countryRaw, "be")
        XCTAssertEqual(car.beRegionRaw, "flandre")
        car.beRegion = nil
        XCTAssertNil(car.beRegionRaw)
    }

    func testCarDocumentsAreDeletedWithCar() throws {
        let ctx = try T.makeContext()
        let car = Car(name: "Clio", firstRegistrationDate: T.date("2020-01-01"))
        ctx.insert(car)
        let doc = StoredDocument(fileName: "cg.pdf", originalName: "carte grise.pdf", kind: .pdf)
        ctx.insert(doc); doc.car = car; doc.label = "Carte grise"
        try ctx.save()
        XCTAssertEqual(car.documents.count, 1)
        ctx.delete(car)
        try ctx.save()
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<StoredDocument>()), 0)
    }
}
