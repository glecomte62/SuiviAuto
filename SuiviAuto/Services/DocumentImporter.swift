import Foundation
import SwiftData

/// Bilan d'un import groupé, affiché à la fin.
struct ImportSummary: Equatable {
    var interventions = 0
    var deadlinesCreated = 0
    var deadlinesUpdated = 0
    var vehicleDocuments = 0
    var total: Int { interventions + deadlinesCreated + deadlinesUpdated + vehicleDocuments }

    var text: String {
        var parts: [String] = []
        func add(_ n: Int, _ one: String, _ many: String) { if n > 0 { parts.append("\(n) \(n > 1 ? many : one)") } }
        add(interventions, "intervention", "interventions")
        add(deadlinesCreated, "échéance créée", "échéances créées")
        add(deadlinesUpdated, "échéance mise à jour", "échéances mises à jour")
        add(vehicleDocuments, "document du véhicule", "documents du véhicule")
        let head = "\(total) document\(total > 1 ? "s" : "") importé\(total > 1 ? "s" : "")"
        return parts.isEmpty ? head : head + " : " + parts.joined(separator: ", ")
    }
}

/// Crée interventions, échéances et documents à partir des lignes validées, en un seul enregistrement.
enum DocumentImporter {
    /// Importe les lignes importables (cochées, sans alerte bloquante). En cas d'échec, rien n'est gardé :
    /// les objets créés (y compris lignes de facture et garages) sont supprimés, les objets existants retrouvent leurs valeurs et les fichiers déjà
    /// copiés sont supprimés.
    static func importCandidates(_ candidates: [ImportCandidate], cars: [Car], garages: [Garage],
                                 in context: ModelContext, store: DocumentStore = .shared,
                                 save: (ModelContext) throws -> Void = { try $0.save() }) throws -> ImportSummary {
        var summary = ImportSummary()
        var copied: [String] = []
        var undo = Undo()
        /// Garages créés pendant cet import, par nom normalisé : un seul par nom.
        var createdGarages: [String: Garage] = [:]
        do {
            for c in candidates where c.isImportable {
                guard let car = cars.first(where: { $0.uuid == c.carID }) else { continue }
                let doc = try store.importFile(at: c.fileURL)
                copied.append(doc.fileName)
                context.insert(doc)
                undo.created.append(doc)
                switch c.type {
                case .invoice:
                    let i = makeIntervention(c, car: car, kind: InterventionClassifier.kind(for: c.operations), in: context)
                    undo.created.append(i)
                    i.status = c.isQuote ? .devis : .facture
                    i.operations = c.operations
                    i.title = c.title.trimmingCharacters(in: .whitespaces)
                    i.amountHTCents = c.amountHTCents
                    i.vatCents = c.vatCents
                    i.invoiceNumber = c.invoiceNumber ?? ""
                    i.repairOrderNumber = c.repairOrderNumber ?? ""
                    for (position, parsed) in c.lines.enumerated() {
                        let line = InvoiceLine(position: position, reference: parsed.reference, label: parsed.label,
                                               quantity: parsed.quantity, unitPriceCents: parsed.unitPriceCents,
                                               discountPercent: parsed.discountPercent, amountCents: parsed.amountCents,
                                               category: parsed.category)
                        context.insert(line)
                        undo.created.append(line)
                        line.intervention = i
                    }
                    switch c.garageChoice {
                    case .none:
                        break
                    case .existing(let id):
                        i.garageRef = garages.first { $0.uuid == id }
                    case .create(let header):
                        let key = Garage.nameKey(header.name)
                        if let g = GarageService.match(name: header.name, among: garages) ?? createdGarages[key] {
                            i.garageRef = g
                        } else if !key.isEmpty {
                            let g = GarageService.makeGarage(from: header)
                            context.insert(g)
                            undo.created.append(g)
                            createdGarages[key] = g
                            i.garageRef = g
                        }
                    }
                    let available = Set(car.rules.map(\.key))
                    let key = c.operations.reduce("") {
                        InterventionDraft.ruleKey(afterChecking: $1, current: $0, available: available)
                    }
                    i.ruleKey = key.isEmpty ? nil : key
                    doc.intervention = i
                    summary.interventions += 1
                case .ctReport:
                    let i = makeIntervention(c, car: car, kind: .controleTechnique, in: context)
                    undo.created.append(i)
                    i.ctResult = c.ctResult
                    i.ctValidUntil = c.ctValidUntil
                    if let center = c.center {
                        if let g = GarageService.match(name: center, among: garages) {
                            i.garageRef = g
                        } else {
                            i.notes = "Centre : \(center)"
                        }
                    }
                    doc.intervention = i
                    summary.interventions += 1
                case .insurance:
                    var extraction = c.insurance ?? InsuranceExtraction()
                    // La date du tableau (fin de validité, éventuellement corrigée) prime sur celle lue.
                    extraction.endDate = c.date ?? extraction.endDate
                    if let existing = existingInsurance(of: car, insurer: extraction.insurer) {
                        undo.remember(existing)
                        let f = InsuranceDraft.apply(extraction, to: fields(of: existing))
                        apply(f, to: existing)
                        doc.deadline = existing
                        summary.deadlinesUpdated += 1
                    } else {
                        let f = InsuranceDraft.apply(extraction, to: .init(label: "", mode: .date, dueDate: c.date ?? .now,
                                                                           repeatsYearly: true, notes: "", insurer: ""))
                        let d = Deadline(label: f.label, dueDate: f.dueDate, repeatsYearly: f.repeatsYearly)
                        context.insert(d)
                        undo.created.append(d)
                        d.car = car
                        apply(f, to: d)
                        doc.deadline = d
                        summary.deadlinesCreated += 1
                    }
                case .registration:
                    doc.car = car
                    doc.label = "Carte grise"
                    if let reg = c.registration {
                        undo.remember(car)
                        fillEmptyFields(of: car, from: reg)
                    }
                    summary.vehicleDocuments += 1
                case .unknown:
                    doc.car = car
                    summary.vehicleDocuments += 1
                }
            }
            try save(context)
        } catch {
            undo.run(in: context)
            copied.forEach(store.delete(fileName:))
            throw error
        }
        return summary
    }

    /// Annulation d'un import qui a échoué. `context.rollback()` n'est pas utilisé : dans cette version de
    /// SwiftData, après l'annulation d'une intervention et d'un document insérés et liés à une voiture
    /// existante, la lecture de `car.documents` fait planter l'app (relation inverse périmée). On détache et
    /// on supprime donc les objets créés, puis on remet les valeurs d'origine des objets existants modifiés.
    /// Le contexte peut rester « modifié » : un enregistrement ultérieur ne change alors rien.
    private struct Undo {
        var created: [any PersistentModel] = []
        private var restores: [() -> Void] = []

        mutating func remember(_ d: Deadline) {
            let (label, modeRaw, dueDate, repeatsYearly) = (d.label, d.modeRaw, d.dueDate, d.repeatsYearly)
            let (notes, insurer, targetMileage, intervalKm) = (d.notes, d.insurer, d.targetMileage, d.intervalKm)
            restores.append {
                d.label = label; d.modeRaw = modeRaw; d.dueDate = dueDate; d.repeatsYearly = repeatsYearly
                d.notes = notes; d.insurer = insurer; d.targetMileage = targetMileage; d.intervalKm = intervalKm
            }
        }

        mutating func remember(_ car: Car) {
            let (brand, modelName, plate, vin) = (car.brand, car.modelName, car.plate, car.vin)
            restores.append { car.brand = brand; car.modelName = modelName; car.plate = plate; car.vin = vin }
        }

        func run(in context: ModelContext) {
            for object in created.reversed() {
                switch object {
                case let d as StoredDocument: d.car = nil; d.intervention = nil; d.deadline = nil
                case let i as Intervention: i.car = nil; i.garageRef = nil
                case let d as Deadline: d.car = nil
                case let l as InvoiceLine: l.intervention = nil
                default: break
                }
            }
            for object in created { context.delete(object) }
            // Ordre inverse : une même fiche modifiée deux fois retrouve sa toute première valeur.
            for restore in restores.reversed() { restore() }
        }
    }

    private static func makeIntervention(_ c: ImportCandidate, car: Car, kind: InterventionKind,
                                         in context: ModelContext) -> Intervention {
        let i = Intervention(date: c.date ?? .now, mileage: c.mileage ?? 0, kind: kind)
        context.insert(i)
        i.car = car
        i.amountCents = c.amountCents
        // Pas de texte de garage historique à convertir.
        i.garageTextMigrated = true
        return i
    }

    /// Échéance d'assurance existante : même assureur, sinon libellé commençant par « Assurance ».
    static func existingInsurance(of car: Car, insurer: String?) -> Deadline? {
        let key = LogoCatalog.key(insurer ?? "")
        if !key.isEmpty, let same = car.deadlines.first(where: { LogoCatalog.key($0.insurer) == key }) { return same }
        return car.deadlines.first { MaintenanceOperation.fold($0.label).hasPrefix("assurance") }
    }

    private static func fields(of d: Deadline) -> InsuranceDraft.Fields {
        .init(label: d.label, mode: d.mode, dueDate: d.dueDate, repeatsYearly: d.repeatsYearly,
              notes: d.notes, insurer: d.insurer)
    }

    private static func apply(_ f: InsuranceDraft.Fields, to d: Deadline) {
        d.label = f.label; d.mode = f.mode; d.dueDate = f.dueDate; d.repeatsYearly = f.repeatsYearly
        d.notes = f.notes; d.insurer = f.insurer
        if f.mode == .date { d.targetMileage = nil; d.intervalKm = nil }
    }

    /// Complète seulement les champs vides (marque, modèle, plaque, VIN) ; jamais le nom, la date,
    /// le carburant ni le pays d'une fiche existante (pas de choix de région possible ici).
    private static func fillEmptyFields(of car: Car, from reg: RegistrationExtraction) {
        let f = RegistrationDraft.apply(reg, to: .init(name: car.name, brand: car.brand, modelName: car.modelName,
                                                       plate: car.plate, vin: car.vin,
                                                       firstRegistrationDate: car.firstRegistrationDate,
                                                       firstRegistrationIsDefault: false, fuel: car.fuel,
                                                       fuelIsDefault: false, country: car.country),
                                        replaceFilled: false)
        if f.brand != car.brand { car.brand = f.brand }
        if f.modelName != car.modelName { car.modelName = f.modelName }
        if f.plate != car.plate { car.plate = f.plate.uppercased() }
        if f.vin != car.vin { car.vin = f.vin.uppercased() }
    }
}
