import XCTest
@testable import SuiviAuto

final class DraftTests: XCTestCase {
    func testConsistency() {
        XCTAssertNil(DocumentConsistency.warning(documentPlate: "AB-123-CD", documentVIN: nil, carPlate: "ab 123 cd", carVIN: ""))
        XCTAssertNil(DocumentConsistency.warning(documentPlate: "AB-123-CD", documentVIN: nil, carPlate: "", carVIN: ""))
        XCTAssertEqual(DocumentConsistency.warning(documentPlate: "EF-456-GH", documentVIN: nil, carPlate: "AB-123-CD", carVIN: ""),
                       "Ce document semble concerner EF-456-GH.")
        XCTAssertEqual(DocumentConsistency.warning(documentPlate: nil, documentVIN: "VF1AAAAA012345678",
                                                   carPlate: "", carVIN: "VF1AAAAA099999999"),
                       "Ce document semble concerner le VIN VF1AAAAA012345678.")
        // Confusions de lecture O/0, I/1 : même VIN, pas d'avertissement.
        XCTAssertNil(DocumentConsistency.warning(documentPlate: nil, documentVIN: "VF1AAAAAO12345678",
                                                 carPlate: "", carVIN: "VF1AAAAA012345678"))
        XCTAssertNil(DocumentConsistency.warning(documentPlate: nil, documentVIN: "VF1AAAAA012345678",
                                                 carPlate: "", carVIN: "vf1 aaaaa 0I2345678"))
    }

    var emptyCar: RegistrationDraft.Fields {
        .init(name: "", brand: "", modelName: "", plate: "", vin: "", firstRegistrationDate: T.date("2026-12-08"),
              firstRegistrationIsDefault: true, fuel: .essence, fuelIsDefault: true, country: .fr)
    }
    let registration = RegistrationExtraction(plate: "1-ABC-234", firstRegistration: T.date("2019-05-02"), brand: "Volkswagen",
                                              model: "Golf", vin: "WVWZZZAAAAA123456", fuel: .diesel, country: .be)

    func testRegistrationFillsEmptyCar() {
        let f = RegistrationDraft.apply(registration, to: emptyCar, replaceFilled: false)
        XCTAssertEqual(f.name, "Volkswagen Golf")
        XCTAssertEqual(f.plate, "1-ABC-234")
        XCTAssertEqual(f.firstRegistrationDate, T.date("2019-05-02"))
        XCTAssertEqual(f.fuel, .diesel)
        XCTAssertEqual(f.country, .be)
    }

    func testRegistrationKeepsFilledFieldsUnlessAsked() {
        var car = emptyCar
        car.name = "La Golf"; car.brand = "VW"; car.plate = "AB-123-CD"
        car.firstRegistrationIsDefault = false; car.fuelIsDefault = false
        let kept = RegistrationDraft.apply(registration, to: car, replaceFilled: false)
        XCTAssertEqual(kept.name, "La Golf")
        XCTAssertEqual(kept.brand, "VW")
        XCTAssertEqual(kept.plate, "AB-123-CD")
        XCTAssertEqual(kept.country, .fr)
        XCTAssertEqual(kept.fuel, .essence)
        XCTAssertEqual(kept.modelName, "Golf")       // était vide
        let replaced = RegistrationDraft.apply(registration, to: car, replaceFilled: true)
        XCTAssertEqual(replaced.brand, "Volkswagen")
        XCTAssertEqual(replaced.plate, "1-ABC-234")
        XCTAssertEqual(replaced.country, .be)
        XCTAssertEqual(replaced.name, "La Golf")     // le nom n'est jamais remplacé
    }

    func testVINInfoFillsOnlyEmptyBrandAndModel() {
        var car = emptyCar
        car.brand = "Renault"
        let f = RegistrationDraft.apply(VINInfo(make: "Dacia", model: "Sandero"), to: car)
        XCTAssertEqual(f.brand, "Renault")
        XCTAssertEqual(f.modelName, "Sandero")
    }

    var emptyDeadline: InsuranceDraft.Fields {
        .init(label: "", mode: .km, dueDate: T.date("2026-12-08"), repeatsYearly: false, notes: "", insurer: "")
    }

    func testInsuranceDraft() {
        let e = InsuranceExtraction(insurer: "MAIF", endDate: T.date("2027-03-31"), contract: "1234567")
        let f = InsuranceDraft.apply(e, to: emptyDeadline)
        XCTAssertEqual(f.label, "Assurance – MAIF")
        XCTAssertEqual(f.mode, .date)
        XCTAssertEqual(f.dueDate, T.date("2027-03-31"))
        XCTAssertTrue(f.repeatsYearly)
        XCTAssertEqual(f.notes, "Contrat n° 1234567")
        XCTAssertEqual(f.insurer, "MAIF")
        // Libellé personnalisé conservé ; contrat déjà noté pas répété.
        var custom = f; custom.label = "Assurance Clio"
        XCTAssertEqual(InsuranceDraft.apply(e, to: custom).label, "Assurance Clio")
        XCTAssertEqual(InsuranceDraft.apply(e, to: f).notes, "Contrat n° 1234567")
    }

    func testGarageMatchByName() throws {
        let ctx = try T.makeContext()
        let g = Garage(name: "Autosur Lille Centre")
        ctx.insert(g)
        XCTAssertTrue(GarageService.match(name: "AUTOSUR  lille centre", among: [g]) === g)
        XCTAssertNil(GarageService.match(name: "Dekra Arras", among: [g]))
    }
}
