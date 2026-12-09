import Foundation
import SwiftData

/// Annulation manuelle des modifications d'un enregistrement qui a échoué.
///
/// `context.rollback()` n'est pas utilisable dès qu'un objet neuf a été relié à un objet existant : dans cette
/// version de SwiftData, la lecture ultérieure d'une relation de l'objet existant (ex. `car.documents`) fait
/// planter l'app (« Could not cast … DefaultStoreSnapshotValueFuture »), même si l'objet neuf a été détaché
/// avant. On note donc, au fil des modifications, ce qu'il faudra défaire :
/// - objets créés (`insert`) : détachés puis supprimés ;
/// - objets existants supprimés (`delete`) : réinsérés et reliés à nouveau (échéance : copie, voir `current`) ;
/// - objets existants modifiés (`remember` / `onUndo`) : valeurs d'origine remises.
/// Le contexte peut rester « modifié » : un enregistrement ultérieur ne change alors rien.
/// Les fichiers copiés ne sont pas concernés : l'appelant les supprime (ou les garde en attente).
final class ManualUndo {
    private var created: [any PersistentModel] = []
    private var restores: [() -> Void] = []
    private var replacements: [ObjectIdentifier: Deadline] = [:]
    /// Objets créés puis supprimés par `run` : jamais reliés à nouveau par une restauration.
    private var discarded: Set<ObjectIdentifier> = []

    /// Insère un objet neuf, supprimé si l'enregistrement échoue.
    func insert(_ model: some PersistentModel, in context: ModelContext) {
        context.insert(model)
        track(model)
    }

    /// Objet neuf déjà inséré (ex. règles par défaut d'une voiture).
    func track(_ model: some PersistentModel) {
        created.append(model)
    }

    /// Action de restauration libre (exécutée en ordre inverse d'enregistrement).
    func onUndo(_ restore: @escaping () -> Void) {
        restores.append(restore)
    }

    // MARK: - Suppressions d'objets existants

    func delete(_ line: InvoiceLine, in context: ModelContext) {
        let intervention = line.intervention
        line.intervention = nil
        context.delete(line)
        onUndo { context.insert(line); line.intervention = intervention }
    }

    func delete(_ doc: StoredDocument, in context: ModelContext) {
        let (car, intervention, deadline) = (doc.car, doc.intervention, doc.deadline)
        context.delete(doc)
        onUndo { context.insert(doc); doc.car = car; doc.intervention = intervention; doc.deadline = deadline }
    }

    /// Une échéance supprimée puis réinsérée perd le lien de ses documents à l'enregistrement : l'annulation
    /// la remplace donc par une copie (même uuid), à retrouver avec `current(_:)`.
    func delete(_ deadline: Deadline, in context: ModelContext) {
        let car = deadline.car
        context.delete(deadline)
        onUndo { [unowned self] in
            deadline.car = nil  // l'original reste supprimé : il ne doit plus figurer dans `car.deadlines`
            let copy = Deadline(label: deadline.label, dueDate: deadline.dueDate, repeatsYearly: deadline.repeatsYearly,
                                notes: deadline.notes)
            copy.uuid = deadline.uuid; copy.modeRaw = deadline.modeRaw; copy.insurer = deadline.insurer
            copy.targetMileage = deadline.targetMileage; copy.intervalKm = deadline.intervalKm
            context.insert(copy)
            copy.car = car
            replacements[ObjectIdentifier(deadline)] = copy
        }
    }

    /// L'échéance elle-même, ou sa copie si elle a été supprimée puis restaurée.
    func current(_ deadline: Deadline) -> Deadline {
        replacements[ObjectIdentifier(deadline)] ?? deadline
    }

    // MARK: - Modifications d'objets existants

    func remember(_ i: Intervention) {
        let (date, mileage, kindRaw, title, garage) = (i.date, i.mileage, i.kindRaw, i.title, i.garage)
        let (garageRef, migrated, amount, statusRaw, notes) = (i.garageRef, i.garageTextMigrated, i.amountCents, i.statusRaw, i.notes)
        let (ctResultRaw, ctValidUntil, ruleKey, car) = (i.ctResultRaw, i.ctValidUntil, i.ruleKey, i.car)
        let (operationsRaw, customOperation, invoiceNumber, orNumber) = (i.operationsRaw, i.customOperation, i.invoiceNumber, i.repairOrderNumber)
        let (amountHT, vat) = (i.amountHTCents, i.vatCents)
        onUndo {
            i.date = date; i.mileage = mileage; i.kindRaw = kindRaw; i.title = title; i.garage = garage
            i.garageRef = garageRef; i.garageTextMigrated = migrated; i.amountCents = amount; i.statusRaw = statusRaw
            i.notes = notes; i.ctResultRaw = ctResultRaw; i.ctValidUntil = ctValidUntil; i.ruleKey = ruleKey; i.car = car
            i.operationsRaw = operationsRaw; i.customOperation = customOperation
            i.invoiceNumber = invoiceNumber; i.repairOrderNumber = orNumber; i.amountHTCents = amountHT; i.vatCents = vat
        }
    }

    /// Valeurs de l'échéance et rattachement de ses documents.
    func remember(_ deadline: Deadline) {
        let d = deadline
        let (label, modeRaw, dueDate, repeatsYearly) = (d.label, d.modeRaw, d.dueDate, d.repeatsYearly)
        let (notes, insurer, targetMileage, intervalKm, car) = (d.notes, d.insurer, d.targetMileage, d.intervalKm, d.car)
        let documents = d.documents.map { ($0, $0.intervention) }
        onUndo { [unowned self] in
            let d = current(deadline)
            d.label = label; d.modeRaw = modeRaw; d.dueDate = dueDate; d.repeatsYearly = repeatsYearly
            d.notes = notes; d.insurer = insurer; d.targetMileage = targetMileage; d.intervalKm = intervalKm; d.car = car
            // Un document créé pendant l'opération (noté lors d'un second `remember`) reste supprimé.
            for (doc, intervention) in documents where !discarded.contains(ObjectIdentifier(doc)) {
                doc.intervention = intervention; doc.deadline = d
            }
        }
    }

    func remember(_ car: Car) {
        let (name, brand, modelName, plate, vin) = (car.name, car.brand, car.modelName, car.plate, car.vin)
        let (firstReg, purchaseDate, purchaseMileage, fuelRaw) = (car.firstRegistrationDate, car.purchaseDate, car.purchaseMileage, car.fuelRaw)
        let (colorHex, photo, countryRaw, beRegionRaw) = (car.colorHex, car.photo, car.countryRaw, car.beRegionRaw)
        onUndo {
            car.name = name; car.brand = brand; car.modelName = modelName; car.plate = plate; car.vin = vin
            car.firstRegistrationDate = firstReg; car.purchaseDate = purchaseDate; car.purchaseMileage = purchaseMileage
            car.fuelRaw = fuelRaw; car.colorHex = colorHex; car.photo = photo; car.countryRaw = countryRaw
            car.beRegionRaw = beRegionRaw
        }
    }

    // MARK: - Exécution

    /// Défait tout : objets créés détachés et supprimés, puis restaurations en ordre inverse
    /// (un objet modifié deux fois retrouve sa toute première valeur).
    func run(in context: ModelContext) {
        discarded.formUnion(created.map { ObjectIdentifier($0) })
        Self.discard(created, in: context)
        created = []
        for restore in restores.reversed() { restore() }
        restores = []
    }

    /// Oublie ce qui était noté (modifications déjà annulées autrement, par `context.rollback()`).
    func forget() {
        created = []
        restores = []
    }

    /// Détache (côté à-un des relations) puis supprime des objets neufs.
    static func discard(_ models: [any PersistentModel], in context: ModelContext) {
        for object in models.reversed() {
            switch object {
            case let d as StoredDocument: d.car = nil; d.intervention = nil; d.deadline = nil
            // Enfants détachés aussi : la suppression en cascade emporterait sinon un document existant
            // transféré entre-temps (ex. depuis une échéance soldée), même rattaché à nouveau ensuite.
            case let i as Intervention:
                i.car = nil; i.garageRef = nil
                i.documents.forEach { $0.intervention = nil }; i.invoiceLines.forEach { $0.intervention = nil }
            case let d as Deadline: d.car = nil; d.documents.forEach { $0.deadline = nil }
            case let l as InvoiceLine: l.intervention = nil
            case let r as OdometerReading: r.car = nil
            case let r as MaintenanceRule: r.car = nil
            case let c as GarageContact: c.garage = nil
            case let g as Garage: g.interventions.forEach { $0.garageRef = nil }
            default: break
            }
        }
        for object in models { context.delete(object) }
    }
}
