import Foundation

/// Garage proposé pour une facture du tableau d'import.
enum ImportGarageChoice: Hashable {
    case none
    case existing(UUID)
    /// Garage lu dans l'en-tête, à créer à l'import (un seul par nom dans un même import).
    case create(InvoiceHeader)

    /// Garage existant de même nom, sinon proposition de création ; rien sans nom lu.
    static func resolve(_ header: InvoiceHeader?, among garages: [GarageRef]) -> ImportGarageChoice {
        guard let header, !Garage.cleanedName(header.name).isEmpty else { return .none }
        if let id = GarageService.match(name: header.name, among: garages) { return .existing(id) }
        return .create(header)
    }
}

/// Une ligne du tableau d'import : ce qui a été lu, modifiable avant l'import.
struct ImportCandidate: Identifiable, Equatable {
    let id = UUID()
    let fileURL: URL
    let fingerprint: String?
    var type: ImportDocumentType
    var carID: UUID?
    var isSelected: Bool
    /// Facture : date ; PV : date du contrôle ; attestation : fin de validité.
    var date: Date?
    var mileage: Int?
    var amountCents: Int?
    var operations: [MaintenanceOperation] = []
    var isQuote = false
    var ctResult: CTResult?
    var ctValidUntil: Date?
    var center: String?
    var insurance: InsuranceExtraction?
    var registration: RegistrationExtraction?
    /// Détail de la facture (2.1).
    var title = ""
    var lines: [ParsedInvoiceLine] = []
    var amountHTCents: Int?
    var vatCents: Int?
    var invoiceNumber: String?
    var repairOrderNumber: String?
    var garageChoice: ImportGarageChoice = .none
    /// Garage lu à créer, gardé pour le menu même si un autre choix est fait ensuite.
    var proposedGarage: InvoiceHeader?
    /// Alertes informatives (non bloquantes).
    var warnings: [String] = []

    var fileName: String { fileURL.lastPathComponent }

    /// Alertes bloquantes : la ligne ne peut pas être importée tant qu'il en reste.
    var problems: [String] {
        var p: [String] = []
        if carID == nil { p.append("Voiture à choisir") }
        switch type {
        case .invoice:
            if mileage == nil { p.append("Kilométrage à saisir") }
        case .ctReport:
            if mileage == nil { p.append("Kilométrage à saisir") }
            if ctResult == nil { p.append("Résultat du CT à choisir") }
        case .insurance:
            if date == nil { p.append("Date de fin à saisir") }
        case .registration, .unknown:
            break
        }
        return p
    }

    var isImportable: Bool { isSelected && problems.isEmpty }

    static func make(url: URL, text: String, fingerprint: String?, isDuplicate: Bool, cars: [CarRef],
                     garages: [GarageRef] = [], defaultCar: UUID?, calendar: Calendar = .current, now: Date = .now) -> ImportCandidate {
        let type = DocumentClassifier.classify(text)
        var c = ImportCandidate(fileURL: url, fingerprint: fingerprint, type: type, carID: nil, isSelected: type != .unknown)
        var plates = Plate.detect(in: text).map(\.plate)
        var vin = VIN.find(in: text)

        // Toujours lire facture et PV (les valeurs restent si l'on change le type dans le tableau).
        let invoice = InvoiceTextParser.parse(text, calendar: calendar, now: now)
        c.date = invoice.date; c.mileage = invoice.mileage; c.amountCents = invoice.amountCents
        c.operations = invoice.operations
        c.isQuote = DocumentClassifier.isQuote(text)
        c.title = InterventionClassifier.title(operations: invoice.operations, sectionTitle: invoice.sectionTitle)
        c.lines = invoice.lines
        c.amountHTCents = invoice.amountHTCents; c.vatCents = invoice.vatCents
        c.invoiceNumber = invoice.invoiceNumber; c.repairOrderNumber = invoice.repairOrderNumber
        c.garageChoice = ImportGarageChoice.resolve(invoice.garage, among: garages)
        if case .create(let header) = c.garageChoice { c.proposedGarage = header }
        if type == .invoice, let warning = invoice.linesWarning { c.warnings.append(warning) }
        switch type {
        case .ctReport:
            let ct = CTReportTextParser.parse(text, calendar: calendar, now: now)
            c.date = ct.invoice.date ?? c.date; c.mileage = ct.invoice.mileage ?? c.mileage
            c.amountCents = ct.invoice.amountCents ?? c.amountCents
            c.operations = []
            c.ctResult = ct.result; c.ctValidUntil = ct.validUntil; c.center = ct.center
        case .insurance:
            let ins = InsuranceTextParser.parse(text, calendar: calendar, now: now)
            c.insurance = ins
            c.date = ins.endDate; c.mileage = nil; c.amountCents = nil; c.operations = []
        case .registration:
            let reg = RegistrationTextParser.parse(text, calendar: calendar)
            c.registration = reg
            if let p = reg.plate { plates.insert(p, at: 0) }
            vin = reg.vin ?? vin
            c.date = reg.firstRegistration; c.mileage = nil; c.amountCents = nil; c.operations = []
        case .invoice, .unknown:
            break
        }

        if let matched = CarMatcher.match(plates: plates, vin: vin, cars: cars) {
            c.carID = matched
        } else {
            c.carID = defaultCar
            if let p = plates.first { c.warnings.append("Plaque lue : \(p)") }
        }
        if isDuplicate { c.isSelected = false; c.warnings.append("Déjà importé") }
        return c
    }

    /// Fichier qui n'a pas pu être lu : proposé comme document du véhicule, décoché.
    static func unreadable(url: URL, fingerprint: String?, defaultCar: UUID?) -> ImportCandidate {
        ImportCandidate(fileURL: url, fingerprint: fingerprint, type: .unknown, carID: defaultCar, isSelected: false,
                        warnings: ["Illisible"])
    }
}
