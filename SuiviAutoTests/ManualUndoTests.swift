import SwiftData
import XCTest
@testable import SuiviAuto

/// Enregistrement manqué des formulaires : annulation manuelle (sans `context.rollback()`, qui fait planter
/// la lecture des relations après l'insertion d'objets liés à des objets existants).
final class ManualUndoTests: XCTestCase {
    struct Boom: Error {}
    let failing: (ModelContext) throws -> Void = { _ in throw Boom() }

    var root: URL!
    var store: DocumentStore!
    var ctx: ModelContext!
    var car: Car!
    var garage: Garage!
    var existing: Intervention!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        store = DocumentStore(directory: root.appendingPathComponent("Documents"))
        ctx = try T.makeContext()
        car = Car(name: "Clio test", firstRegistrationDate: T.date("2020-01-01"))
        ctx.insert(car)
        garage = Garage(name: "Garage Exemple")
        ctx.insert(garage)
        existing = Intervention(date: T.date("2025-05-01"), mileage: 30_000, kind: .entretien, title: "Vidange")
        ctx.insert(existing); existing.car = car
        let line = InvoiceLine(position: 0, label: "Filtre à huile", amountCents: 1_500)
        ctx.insert(line); line.intervention = existing
        let carDoc = StoredDocument(fileName: "cg.pdf", originalName: "cg.pdf", kind: .pdf)
        ctx.insert(carDoc); carDoc.car = car
        try ctx.save()
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    func pendingWithFile() throws -> PendingAttachments {
        let url = root.appendingPathComponent("facture.pdf")
        try Data("contenu".utf8).write(to: url)
        let pending = PendingAttachments(store: store)
        pending.add(urls: [url])
        return pending
    }

    func drafts(_ labels: [String]) -> [InvoiceLineDraft] {
        labels.map { var d = InvoiceLineDraft(); d.label = $0; d.amountText = "10"; return d }
    }

    /// Relit la base enregistrée dans un contexte neuf.
    func persistedCount<M: PersistentModel>(_ type: M.Type) throws -> Int {
        try ModelContext(ctx.container).fetchCount(FetchDescriptor<M>())
    }

    func testFailedSaveOfNewInterventionRemovesItWithoutCrash() throws {
        let undo = ManualUndo()
        let i = Intervention(date: T.date("2026-01-10"), mileage: 40_000, kind: .reparation)
        undo.insert(i, in: ctx)
        i.car = car
        i.garageRef = garage
        InterventionDraft.replaceInvoiceLines(of: i, with: drafts(["Plaquettes", "Main-d'œuvre"]), in: ctx, undo: undo)
        let pending = try pendingWithFile()
        let attached = pending.attach(to: i, in: ctx, undo: undo)

        XCTAssertThrowsError(try DeletionService.saveOrUndo(ctx, undo: undo, save: failing)) { XCTAssertTrue($0 is Boom) }
        pending.restore(attached)

        XCTAssertEqual(car.interventions.map(\.title), ["Vidange"])
        XCTAssertEqual(existing.invoiceLines.map(\.label), ["Filtre à huile"])
        XCTAssertEqual(car.documents.map(\.fileName), ["cg.pdf"])
        XCTAssertEqual(garage.interventions.count, 0)
        XCTAssertEqual(car.readings.count, 0)
        XCTAssertEqual(car.deadlines.count, 0)
        XCTAssertTrue(pending.documents.allSatisfy { store.fileExists(for: $0) }, "fichiers gardés pour un nouvel essai")
        // Un enregistrement ultérieur ne fait rien réapparaître.
        try ctx.save()
        XCTAssertEqual(try persistedCount(Intervention.self), 1)
        XCTAssertEqual(try persistedCount(InvoiceLine.self), 1)
        XCTAssertEqual(try persistedCount(StoredDocument.self), 1)
        pending.discard()
    }

    func testFailedSaveOfEditedInterventionRestoresValuesAndLines() throws {
        let undo = ManualUndo()
        undo.remember(existing)
        existing.title = "Révision"
        existing.mileage = 31_000
        existing.garageRef = garage
        existing.invoiceNumber = "F-1"
        InterventionDraft.replaceInvoiceLines(of: existing, with: drafts(["Huile", "Filtre"]), in: ctx, undo: undo)
        let pending = try pendingWithFile()
        pending.attach(to: existing, in: ctx, undo: undo)

        XCTAssertThrowsError(try DeletionService.saveOrUndo(ctx, undo: undo, save: failing))

        XCTAssertEqual(car.interventions.count, 1)
        XCTAssertEqual(existing.title, "Vidange")
        XCTAssertEqual(existing.mileage, 30_000)
        XCTAssertNil(existing.garageRef)
        XCTAssertEqual(existing.invoiceNumber, "")
        XCTAssertEqual(existing.sortedInvoiceLines.map(\.label), ["Filtre à huile"])
        XCTAssertEqual(existing.documents.count, 0)
        XCTAssertEqual(car.documents.count, 1)
        XCTAssertEqual(garage.interventions.count, 0)
        try ctx.save()
        let fresh = ModelContext(ctx.container)
        let saved = try XCTUnwrap(try fresh.fetch(FetchDescriptor<Intervention>()).first)
        XCTAssertEqual(saved.invoiceLines.map(\.label), ["Filtre à huile"])
        XCTAssertEqual(saved.title, "Vidange")
        XCTAssertEqual(try persistedCount(InvoiceLine.self), 1)
        XCTAssertEqual(try persistedCount(StoredDocument.self), 1)
        pending.discard()
    }

    func testFailedDeadlineCompletionRestoresRemovedDeadlineAndDocuments() throws {
        let deadline = Deadline(label: "Garantie", dueDate: T.date("2026-03-01"), repeatsYearly: false)
        ctx.insert(deadline); deadline.car = car
        let doc = StoredDocument(fileName: "g.pdf", originalName: "g.pdf", kind: .pdf)
        ctx.insert(doc); doc.deadline = deadline
        try ctx.save()

        let undo = ManualUndo()
        let i = Intervention(date: T.date("2026-02-20"), mileage: 41_000, kind: .entretien)
        undo.insert(i, in: ctx)
        i.car = car
        XCTAssertThrowsError(try DeadlineService.complete(deadline, with: i, in: ctx, undo: undo, save: failing))

        // L'échéance supprimée revient sous forme de copie (même uuid) : la réinsertion perd ses documents.
        let restored = undo.current(deadline)
        XCTAssertEqual(restored.uuid, deadline.uuid)
        XCTAssertEqual(car.interventions.count, 1)
        XCTAssertEqual(car.deadlines.map(\.label), ["Garantie"])
        XCTAssertEqual(restored.documents.map(\.fileName), ["g.pdf"])
        XCTAssertEqual(restored.dueDate, T.date("2026-03-01"))
        XCTAssertNil(doc.intervention)
        XCTAssertEqual(car.documents.count, 1)
        try ctx.save()
        XCTAssertEqual(try persistedCount(Deadline.self), 1)
        XCTAssertEqual(try persistedCount(Intervention.self), 1)
        let fc = ModelContext(ctx.container)
        let fresh = try XCTUnwrap(try fc.fetch(FetchDescriptor<Deadline>()).first)
        XCTAssertEqual(fresh.documents.map(\.fileName), ["g.pdf"])
    }

    func testFailedSaveWithoutUndoDiscardsInsertedLinkedObjects() throws {
        let r = OdometerReading(date: T.date("2026-01-01"), mileage: 35_000)
        ctx.insert(r); r.car = car
        XCTAssertThrowsError(try DeletionService.saveOrUndo(ctx, save: failing))
        XCTAssertEqual(car.readings.count, 0)
        XCTAssertEqual(car.documents.count, 1)
        XCTAssertEqual(car.interventions.count, 1)
        try ctx.save()
        XCTAssertEqual(try persistedCount(OdometerReading.self), 0)
    }

    func testFailedSaveWithoutInsertionStillRollsBackEdits() throws {
        existing.title = "Autre"
        XCTAssertThrowsError(try DeletionService.saveOrUndo(ctx, save: failing))
        XCTAssertEqual(existing.title, "Vidange")
        XCTAssertFalse(ctx.hasChanges)
    }

    func testFailedSaveWithOnlyRemovalsRollsBackAndForgetsUndo() throws {
        let undo = ManualUndo()
        undo.remember(existing)
        existing.title = "Révision"
        InterventionDraft.replaceInvoiceLines(of: existing, with: [], in: ctx, undo: undo)
        XCTAssertThrowsError(try DeletionService.saveOrUndo(ctx, undo: undo, save: failing))
        undo.run(in: ctx)   // le formulaire l'appelle aussi : sans effet après le rollback
        XCTAssertEqual(existing.title, "Vidange")
        XCTAssertEqual(existing.invoiceLines.map(\.label), ["Filtre à huile"])
        try ctx.save()
        XCTAssertEqual(try persistedCount(InvoiceLine.self), 1)
    }

    func testFailedSaveOfEditedCarRestoresFieldsAndRemovesAttachedDocument() throws {
        let undo = ManualUndo()
        undo.remember(car)
        car.name = "Autre nom"; car.plate = "AB-123-CD"; car.purchaseMileage = 12
        let pending = try pendingWithFile()
        pending.attach(to: car, label: "Carte grise", in: ctx, undo: undo)
        XCTAssertThrowsError(try DeletionService.saveOrUndo(ctx, undo: undo, save: failing))
        XCTAssertEqual(car.name, "Clio test")
        XCTAssertEqual(car.plate, "")
        XCTAssertNil(car.purchaseMileage)
        XCTAssertEqual(car.documents.map(\.fileName), ["cg.pdf"])
    }

    func testFailedSaveRestoresDeletedDocument() throws {
        let deadline = Deadline(label: "Assurance", dueDate: T.date("2026-06-01"), repeatsYearly: true)
        ctx.insert(deadline); deadline.car = car
        let doc = StoredDocument(fileName: "a.pdf", originalName: "a.pdf", kind: .pdf)
        ctx.insert(doc); doc.deadline = deadline
        try ctx.save()
        let undo = ManualUndo()
        let pending = try pendingWithFile()
        pending.attach(to: deadline, in: ctx, undo: undo)
        XCTAssertThrowsError(try DeletionService.save(ctx, deleting: [doc], undo: undo, store: store, save: failing))
        XCTAssertEqual(deadline.documents.map(\.fileName), ["a.pdf"])
        XCTAssertEqual(car.documents.count, 1)
        try ctx.save()
        XCTAssertEqual(try persistedCount(StoredDocument.self), 2)
        let fresh = try XCTUnwrap(try ModelContext(ctx.container).fetch(FetchDescriptor<Deadline>()).first)
        XCTAssertEqual(fresh.documents.map(\.fileName), ["a.pdf"])
        pending.discard()
    }
}
