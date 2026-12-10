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
            for i in try ctx.fetch(FetchDescriptor<Intervention>()) {
                XCTAssertNil(i.ctValidUntil, name)
                XCTAssertEqual(i.invoiceLines, [], name)
                XCTAssertEqual(i.invoiceNumber, "", name)
                XCTAssertEqual(i.repairOrderNumber, "", name)
                XCTAssertNil(i.amountHTCents, name)
                XCTAssertNil(i.vatCents, name)
                XCTAssertEqual(i.lineTotals, [:], name)
            }
            XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<InvoiceLine>()), 0, name)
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

    func testInvoiceLineCategories() {
        XCTAssertEqual(InvoiceLineCategory.allCases.map(\.rawValue), ["piece", "mainOeuvre", "taxe", "autre"])
        XCTAssertEqual(InvoiceLineCategory.allCases.map(\.label), ["Pièce", "Main-d'œuvre", "Taxe", "Autre"])
    }

    func testInvoiceLinesFieldsOrderAndTotals() throws {
        let ctx = try T.makeContext()
        let i = Intervention(date: T.date("2026-12-04"), mileage: 74_383, kind: .reparation)
        ctx.insert(i)
        i.invoiceNumber = "26100002"
        i.repairOrderNumber = "700002"
        i.amountHTCents = 39_694
        i.vatCents = 8_336
        let bebat = InvoiceLine(position: 2, reference: "BEBAT", label: "BEBAT", quantity: 1, unitPriceCents: 18,
                                amountCents: 18, category: .taxe)
        let pose = InvoiceLine(position: 0, reference: "A1XQ", label: "DEPOSE - REPOSE BATTERIE 12V", quantity: 0.7,
                               unitPriceCents: 8_678, amountCents: 6_075, category: .mainOeuvre)
        let battery = InvoiceLine(position: 1, reference: "77 11 574 043", label: "VRLA L5 90AH 900A", quantity: 1,
                                  unitPriceCents: 44_801, discountPercent: 25, amountCents: 33_601)
        let noAmount = InvoiceLine(position: 3, label: "Remarque", amountCents: nil, category: .autre)
        for line in [bebat, pose, battery, noAmount] { ctx.insert(line); line.intervention = i }
        try ctx.save()

        XCTAssertEqual(battery.category, .piece)
        XCTAssertEqual(battery.categoryRaw, "piece")
        battery.category = .autre
        XCTAssertEqual(battery.categoryRaw, "autre")
        battery.category = .piece
        battery.categoryRaw = "inconnu"
        XCTAssertEqual(battery.category, .autre)
        battery.category = .piece

        XCTAssertEqual(i.invoiceLines.count, 4)
        XCTAssertEqual(i.sortedInvoiceLines.map(\.position), [0, 1, 2, 3])
        XCTAssertEqual(i.lineTotals, [.piece: 33_601, .mainOeuvre: 6_075, .taxe: 18, .autre: 0])
        XCTAssertEqual(battery.discountPercent, 25)
        XCTAssertEqual(pose.quantity, 0.7)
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
