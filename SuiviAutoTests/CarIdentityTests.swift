import XCTest
import SwiftData
@testable import SuiviAuto

final class CarIdentityTests: XCTestCase {
    var ctx: ModelContext!
    var car: Car!
    let now = T.date("2026-01-10")

    override func setUpWithError() throws {
        ctx = try T.makeContext()
        car = Car(name: "Espace", firstRegistrationDate: T.date("2019-03-12"))
        ctx.insert(car)
        try ctx.save()
    }

    func identity() -> CarIdentity { CarIdentity.make(for: car, now: now, calendar: T.calendar) }

    @discardableResult
    func invoice(_ date: String, garage: Garage?, status: InterventionStatus = .facture) -> Intervention {
        let i = Intervention(date: T.date(date), mileage: 10_000, kind: .entretien, status: status)
        ctx.insert(i); i.car = car; i.garageRef = garage
        return i
    }

    func garage(_ name: String) -> Garage { let g = Garage(name: name); ctx.insert(g); return g }

    @discardableResult
    func deadline(_ label: String, _ date: String, insurer: String = "") -> Deadline {
        let d = Deadline(label: label, dueDate: T.date(date), repeatsYearly: true)
        d.insurer = insurer
        ctx.insert(d); d.car = car
        return d
    }

    @discardableResult
    func document(_ label: String, added: String) -> StoredDocument {
        let doc = StoredDocument(fileName: UUID().uuidString + ".pdf", originalName: "x.pdf", kind: .pdf, addedAt: T.date(added))
        doc.label = label
        ctx.insert(doc); doc.car = car
        return doc
    }

    // MARK: Âge

    func testAgeInFullYears() {
        XCTAssertEqual(identity().ageYears, 6)                       // 12/03/2019 → 10/01/2026
        car.firstRegistrationDate = T.date("2019-01-10")
        XCTAssertEqual(identity().ageYears, 7)                       // anniversaire le jour même
        car.firstRegistrationDate = T.date("2019-01-11")
        XCTAssertEqual(identity().ageYears, 6)                       // anniversaire demain
    }

    func testAgeInTheFutureIsNil() {
        car.firstRegistrationDate = T.date("2026-02-01")
        XCTAssertNil(identity().ageYears)
    }

    func testAgeText() {
        XCTAssertEqual(CarIdentity.ageText(years: 0), "moins d'un an")
        XCTAssertEqual(CarIdentity.ageText(years: 1), "1 an")
        XCTAssertEqual(CarIdentity.ageText(years: 7), "7 ans")
    }

    // MARK: Assurance

    func testNoInsurance() {
        deadline("Pneus hiver", "2026-11-01")
        deadline("Vide", "2026-02-01", insurer: "   ")
        XCTAssertNil(identity().insurance)
    }

    func testNearestInsuranceWins() throws {
        deadline("Assurance caravane", "2027-04-30", insurer: "AXA")
        deadline("Assurance voiture", "2026-06-30", insurer: " Ethias ")
        try ctx.save()
        let ins = try XCTUnwrap(identity().insurance)
        XCTAssertEqual(ins.insurer, "Ethias")
        XCTAssertEqual(ins.watched.dueDate, T.date("2026-06-30"))
        XCTAssertEqual(ins.watched.status, .ok)
        XCTAssertEqual(ins.logoAsset, InsurerCatalog.logoName(for: "Ethias"))
    }

    // MARK: CT et entretien

    func testTechnicalInspectionAndNextMaintenance() throws {
        car.addDefaultRules(in: ctx)
        try ctx.save()
        let id = identity()
        XCTAssertEqual(id.technicalInspection?.label, "Contrôle technique")
        let first = DueAggregator.items(for: car, now: now, calendar: T.calendar)
            .first { if case .rule = $0.source { return true } else { return false } }
        XCTAssertEqual(id.nextMaintenance?.label, first?.label)
        XCTAssertEqual(id.nextMaintenance?.dueDate, first?.dueDate)
    }

    func testNoRuleMeansNoMaintenance() {
        XCTAssertNil(identity().nextMaintenance)
    }

    // MARK: Garage habituel

    func testUsualGarageIsMostFrequent() throws {
        let nord = garage("Garage du Nord"), sud = garage("Garage du Sud")
        invoice("2024-01-01", garage: nord); invoice("2024-06-01", garage: nord)
        invoice("2025-12-01", garage: sud)
        invoice("2025-12-02", garage: sud, status: .devis)           // devis ignoré
        invoice("2025-12-03", garage: nil)                            // sans fiche ignoré
        try ctx.save()
        let usual = try XCTUnwrap(identity().usualGarage)
        XCTAssertEqual(usual.garage.name, "Garage du Nord")
        XCTAssertEqual(usual.invoiceCount, 2)
    }

    func testUsualGarageTieGoesToMostRecent() throws {
        let nord = garage("Garage du Nord"), sud = garage("Garage du Sud")
        invoice("2024-01-01", garage: nord)
        invoice("2025-01-01", garage: sud)
        try ctx.save()
        XCTAssertEqual(identity().usualGarage?.garage.name, "Garage du Sud")
    }

    func testNoGarage() {
        XCTAssertNil(identity().usualGarage)
    }

    // MARK: Carte grise

    func testRegistrationDocumentIsMostRecentCaseInsensitive() throws {
        document("Carte grise", added: "2024-01-01")
        let recent = document("carte GRISE", added: "2025-01-01")
        document("Certificat de conformité", added: "2026-01-01")
        try ctx.save()
        XCTAssertEqual(identity().registrationDocument?.fileName, recent.fileName)
    }

    func testNoRegistrationDocument() {
        document("Certificat de conformité", added: "2026-01-01")
        XCTAssertNil(identity().registrationDocument)
    }

    // MARK: Initiales

    func testInitials() {
        XCTAssertEqual(CarIdentity.initials(of: "Mutuelle Imaginaire"), "MI")
        XCTAssertEqual(CarIdentity.initials(of: "dacia"), "D")
        XCTAssertEqual(CarIdentity.initials(of: "Rolls-Royce Motor Cars"), "RR")
        XCTAssertEqual(CarIdentity.initials(of: "  "), "")
        XCTAssertEqual(CarIdentity.initials(of: "123 Assur"), "A")
    }
}
