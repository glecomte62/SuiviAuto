import XCTest
import SwiftData
@testable import SuiviAuto

final class DocumentImporterTests: XCTestCase {
    var root: URL!
    var store: DocumentStore!
    var ctx: ModelContext!
    var car: Car!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        store = DocumentStore(directory: root.appendingPathComponent("Documents"))
        ctx = try T.makeContext()
        car = Car(name: "Clio", firstRegistrationDate: T.date("2020-01-01"))
        ctx.insert(car)
        car.addDefaultRules(in: ctx)
        try ctx.save()
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    /// Ligne cochée, voiture choisie, avec un vrai fichier source.
    func candidate(_ type: ImportDocumentType, name: String = "doc.pdf") throws -> ImportCandidate {
        let dir = root.appendingPathComponent("Sources/\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(name)
        try Data("contenu \(UUID())".utf8).write(to: url)
        return ImportCandidate(fileURL: url, fingerprint: nil, type: type, carID: car.uuid, isSelected: true)
    }

    func invoice(_ operations: [MaintenanceOperation] = [.vidange]) throws -> ImportCandidate {
        var c = try candidate(.invoice)
        c.date = T.date("2026-03-05"); c.mileage = 45_230; c.amountCents = 18_990; c.operations = operations
        return c
    }

    func ctReport(center: String?) throws -> ImportCandidate {
        var c = try candidate(.ctReport)
        c.date = T.date("2024-02-10"); c.mileage = 60_123; c.amountCents = 7_890
        c.ctResult = .favorable; c.ctValidUntil = T.date("2026-02-09"); c.center = center
        return c
    }

    func insurance() throws -> ImportCandidate {
        var c = try candidate(.insurance)
        c.date = T.date("2027-03-31")
        c.insurance = InsuranceExtraction(insurer: "MAIF", startDate: T.date("2026-04-01"), endDate: T.date("2027-03-31"),
                                          contract: "AB123456")
        return c
    }

    @discardableResult
    func run(_ candidates: [ImportCandidate], garages: [Garage] = [],
             save: (ModelContext) throws -> Void = { try $0.save() }) throws -> ImportSummary {
        try DocumentImporter.importCandidates(candidates, cars: [car], garages: garages, in: ctx, store: store, save: save)
    }

    func storedFiles() -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: store.directory.path)) ?? []
    }

    // 1
    func testInvoiceCreatesMaintenanceWithAttachedFile() throws {
        let summary = try run([try invoice([.vidange, .filtres])])
        XCTAssertEqual(summary.interventions, 1)
        XCTAssertEqual(car.interventions.count, 1)
        let i = try XCTUnwrap(car.interventions.first)
        XCTAssertEqual(i.kind, .entretien)
        XCTAssertEqual(i.status, .facture)
        XCTAssertEqual(i.date, T.date("2026-03-05"))
        XCTAssertEqual(i.mileage, 45_230)
        XCTAssertEqual(i.amountCents, 18_990)
        XCTAssertEqual(i.operations, [.vidange, .filtres])
        XCTAssertEqual(i.ruleKey, "vidange")
        XCTAssertEqual(i.documents.count, 1)
        let doc = try XCTUnwrap(i.documents.first)
        XCTAssertTrue(store.fileExists(for: doc))
        XCTAssertEqual(doc.originalName, "doc.pdf")
        XCTAssertFalse(ctx.hasChanges)
    }

    // 2
    func testQuoteCreatesQuoteStatus() throws {
        var c = try invoice()
        c.isQuote = true
        try run([c])
        XCTAssertEqual(car.interventions.first?.status, .devis)
    }

    // 3
    func testTyresOnlyInvoiceIsTyresKind() throws {
        try run([try invoice([.pneus])])
        XCTAssertEqual(car.interventions.first?.kind, .pneus)
        XCTAssertEqual(car.interventions.first?.operations, [.pneus])
    }

    // 4
    func testCTReportLinksKnownCenter() throws {
        let garage = Garage(name: "Garage du Nord")
        ctx.insert(garage)
        try ctx.save()
        try run([try ctReport(center: "garage du  nord")], garages: [garage])
        let i = try XCTUnwrap(car.interventions.first)
        XCTAssertEqual(i.kind, .controleTechnique)
        XCTAssertEqual(i.ctResult, .favorable)
        XCTAssertEqual(i.ctValidUntil, T.date("2026-02-09"))
        XCTAssertEqual(i.mileage, 60_123)
        XCTAssertTrue(i.garageRef === garage)
        XCTAssertEqual(i.notes, "")
        XCTAssertEqual(i.documents.count, 1)
    }

    func testCTReportUnknownCenterGoesToNotes() throws {
        let garage = Garage(name: "Garage du Nord")
        ctx.insert(garage)
        try run([try ctReport(center: "Dekra Arras")], garages: [garage])
        let i = try XCTUnwrap(car.interventions.first)
        XCTAssertNil(i.garageRef)
        XCTAssertEqual(i.notes, "Centre : Dekra Arras")
    }

    // 5
    func testInsuranceUpdatesExistingDeadlineOnly() throws {
        let existing = Deadline(label: "Assurance", dueDate: T.date("2026-03-31"), repeatsYearly: false, notes: "Agence de Lens")
        ctx.insert(existing); existing.car = car
        let other = Deadline(label: "Vignette Crit'Air", dueDate: T.date("2026-06-01"), repeatsYearly: false, notes: "x")
        ctx.insert(other); other.car = car
        try ctx.save()

        let summary = try run([try insurance()])
        XCTAssertEqual(summary.deadlinesUpdated, 1)
        XCTAssertEqual(summary.deadlinesCreated, 0)
        XCTAssertEqual(car.deadlines.count, 2)
        XCTAssertEqual(existing.label, "Assurance – MAIF")
        XCTAssertEqual(existing.insurer, "MAIF")
        XCTAssertEqual(existing.dueDate, T.date("2027-03-31"))
        XCTAssertEqual(existing.mode, .date)
        XCTAssertTrue(existing.repeatsYearly)
        XCTAssertEqual(existing.notes, "Agence de Lens\nContrat n° AB123456")
        XCTAssertEqual(existing.documents.count, 1)
        // Échéance sans rapport : inchangée.
        XCTAssertEqual(other.label, "Vignette Crit'Air")
        XCTAssertEqual(other.dueDate, T.date("2026-06-01"))
        XCTAssertFalse(other.repeatsYearly)
        XCTAssertEqual(other.notes, "x")
        XCTAssertEqual(other.insurer, "")
        XCTAssertEqual(other.documents.count, 0)
    }

    func testInsuranceMatchesSameInsurerWhateverTheLabel() throws {
        let existing = Deadline(label: "Contrat auto", dueDate: T.date("2026-03-31"), repeatsYearly: true)
        ctx.insert(existing); existing.car = car; existing.insurer = "Maif"
        try ctx.save()
        let summary = try run([try insurance()])
        XCTAssertEqual(summary.deadlinesUpdated, 1)
        XCTAssertEqual(car.deadlines.count, 1)
        XCTAssertEqual(existing.dueDate, T.date("2027-03-31"))
        XCTAssertEqual(existing.documents.count, 1)
    }

    func testInsuranceCreatesDeadlineWhenNone() throws {
        let summary = try run([try insurance()])
        XCTAssertEqual(summary.deadlinesCreated, 1)
        let d = try XCTUnwrap(car.deadlines.first)
        XCTAssertEqual(car.deadlines.count, 1)
        XCTAssertEqual(d.label, "Assurance – MAIF")
        XCTAssertEqual(d.insurer, "MAIF")
        XCTAssertEqual(d.dueDate, T.date("2027-03-31"))
        XCTAssertEqual(d.mode, .date)
        XCTAssertTrue(d.repeatsYearly)
        XCTAssertEqual(d.notes, "Contrat n° AB123456")
        XCTAssertEqual(d.documents.count, 1)
    }

    // 6
    func testRegistrationFillsOnlyEmptyFields() throws {
        car.plate = "AB-123-CD"
        car.fuel = .diesel
        car.country = .fr
        try ctx.save()
        var c = try candidate(.registration, name: "cg.pdf")
        c.registration = RegistrationExtraction(plate: "EF-456-GH", firstRegistration: T.date("2019-05-02"),
                                                brand: "RENAULT", model: "CLIO", vin: "VF1RJA00012345678",
                                                fuel: .essence, country: .be)
        let summary = try run([c])
        XCTAssertEqual(summary.vehicleDocuments, 1)
        XCTAssertEqual(car.documents.count, 1)
        XCTAssertEqual(car.documents.first?.label, "Carte grise")
        XCTAssertEqual(car.brand, "RENAULT")
        XCTAssertEqual(car.modelName, "CLIO")
        XCTAssertEqual(car.vin, "VF1RJA00012345678")
        XCTAssertEqual(car.plate, "AB-123-CD")
        XCTAssertEqual(car.name, "Clio")
        XCTAssertEqual(car.fuel, .diesel)
        XCTAssertEqual(car.country, .fr)
        XCTAssertEqual(car.firstRegistrationDate, T.date("2020-01-01"))
    }

    // 7
    func testUnknownBecomesUnlabelledVehicleDocument() throws {
        let summary = try run([try candidate(.unknown, name: "divers.png")])
        XCTAssertEqual(summary.vehicleDocuments, 1)
        let doc = try XCTUnwrap(car.documents.first)
        XCTAssertEqual(doc.label, "")
        XCTAssertEqual(doc.kind, .image)
        XCTAssertTrue(store.fileExists(for: doc))
    }

    // 8
    func testNonImportableRowsAreIgnored() throws {
        var unchecked = try invoice()
        unchecked.isSelected = false
        var noMileage = try invoice()
        noMileage.mileage = nil
        var noCar = try candidate(.unknown)
        noCar.carID = nil
        var ctNoResult = try ctReport(center: nil)
        ctNoResult.ctResult = nil
        let summary = try run([unchecked, noMileage, noCar, ctNoResult])
        XCTAssertEqual(summary.total, 0)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Intervention>()), 0)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<StoredDocument>()), 0)
        XCTAssertEqual(storedFiles(), [])
    }

    // 9
    func testFailedSaveLeavesNothing() throws {
        let existing = Deadline(label: "Assurance", dueDate: T.date("2026-03-31"), repeatsYearly: false)
        ctx.insert(existing); existing.car = car
        try ctx.save()
        struct Boom: Error {}
        let reg: ImportCandidate = {
            var c = try! candidate(.registration)
            c.registration = RegistrationExtraction(brand: "RENAULT")
            return c
        }()
        XCTAssertThrowsError(try run([try invoice(), try ctReport(center: "Dekra Arras"), try insurance(),
                                      reg, try candidate(.unknown)],
                                     save: { _ in throw Boom() })) { XCTAssertTrue($0 is Boom) }
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Intervention>()), 0)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<StoredDocument>()), 0)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Deadline>()), 1)
        XCTAssertEqual(car.interventions.count, 0)
        XCTAssertEqual(car.documents.count, 0)
        XCTAssertEqual(car.deadlines.count, 1)
        XCTAssertEqual(existing.label, "Assurance")
        XCTAssertEqual(existing.dueDate, T.date("2026-03-31"))
        XCTAssertEqual(existing.documents.count, 0)
        XCTAssertEqual(existing.insurer, "")
        XCTAssertFalse(existing.repeatsYearly)
        XCTAssertEqual(car.brand, "")
        XCTAssertEqual(storedFiles(), [])
        // Un enregistrement ultérieur ne fait rien réapparaître.
        try ctx.save()
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Intervention>()), 0)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<StoredDocument>()), 0)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Deadline>()), 1)
        XCTAssertEqual(car.documents.count, 0)
    }

    func testFailedSaveRestoresDeadlineUpdatedTwice() throws {
        let existing = Deadline(label: "Assurance", dueDate: T.date("2026-03-31"), repeatsYearly: false, notes: "n")
        ctx.insert(existing); existing.car = car
        try ctx.save()
        struct Boom: Error {}
        var second = try insurance()
        second.date = T.date("2028-03-31")
        XCTAssertThrowsError(try run([try insurance(), second], save: { _ in throw Boom() }))
        XCTAssertEqual(existing.label, "Assurance")
        XCTAssertEqual(existing.dueDate, T.date("2026-03-31"))
        XCTAssertEqual(existing.notes, "n")
        XCTAssertEqual(existing.documents.count, 0)
    }

    func testFailedFileCopyRemovesEarlierCopies() throws {
        var missing = try candidate(.unknown)
        try FileManager.default.removeItem(at: missing.fileURL)
        missing.type = .unknown
        XCTAssertThrowsError(try run([try invoice(), missing]))
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Intervention>()), 0)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<StoredDocument>()), 0)
        XCTAssertEqual(storedFiles(), [])
    }

    // 10
    func testSummaryText() throws {
        let summary = try run([try invoice(), try ctReport(center: nil), try candidate(.unknown)])
        XCTAssertEqual(summary.text, "3 documents importés : 2 interventions, 1 document du véhicule")
        XCTAssertEqual(ImportSummary(deadlinesUpdated: 1).text, "1 document importé : 1 échéance mise à jour")
        XCTAssertEqual(ImportSummary(interventions: 7, deadlinesCreated: 2, deadlinesUpdated: 1, vehicleDocuments: 4).text,
                       "14 documents importés : 7 interventions, 2 échéances créées, 1 échéance mise à jour, 4 documents du véhicule")
        XCTAssertEqual(ImportSummary().text, "0 document importé")
    }
}
