import Foundation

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
                     defaultCar: UUID?, calendar: Calendar = .current, now: Date = .now) -> ImportCandidate {
        let type = DocumentClassifier.classify(text)
        var c = ImportCandidate(fileURL: url, fingerprint: fingerprint, type: type, carID: nil, isSelected: type != .unknown)
        var plates = Plate.detect(in: text).map(\.plate)
        var vin = VIN.find(in: text)

        // Toujours lire facture et PV (les valeurs restent si l'on change le type dans le tableau).
        let invoice = InvoiceTextParser.parse(text, calendar: calendar, now: now)
        c.date = invoice.date; c.mileage = invoice.mileage; c.amountCents = invoice.amountCents
        c.operations = invoice.operations
        c.isQuote = DocumentClassifier.isQuote(text)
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
