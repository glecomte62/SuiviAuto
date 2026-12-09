import Foundation
import SwiftData

/// Convertit les noms de garage texte (1.0) en fiches Garage. Idempotent ; ne modifie jamais le texte d'origine.
enum GarageMigrator {
    struct Result: Equatable {
        let created: Int
        let linked: Int
    }

    @discardableResult
    static func run(in context: ModelContext) throws -> Result {
        // Tri date puis km : la première graphie retenue est déterministe.
        let pending = try context.fetch(FetchDescriptor<Intervention>(
            predicate: #Predicate { !$0.garageTextMigrated },
            sortBy: [SortDescriptor(\.date), SortDescriptor(\.mileage)]))
        guard !pending.isEmpty else { return Result(created: 0, linked: 0) }

        var byKey: [String: Garage] = [:]
        for garage in try context.fetch(FetchDescriptor<Garage>(sortBy: [SortDescriptor(\.createdAt)])) {
            let key = Garage.nameKey(garage.name)
            if byKey[key] == nil { byKey[key] = garage }
        }

        var created = 0
        var linked = 0
        let undo = ManualUndo()
        for intervention in pending {
            let (wasMigrated, previousRef) = (intervention.garageTextMigrated, intervention.garageRef)
            undo.onUndo { intervention.garageTextMigrated = wasMigrated; intervention.garageRef = previousRef }
            intervention.garageTextMigrated = true
            // Déjà liée (ex. choisie dans le formulaire) : seulement marquée, pour ne plus être relue.
            guard intervention.garageRef == nil else { continue }
            let cleaned = Garage.cleanedName(intervention.garage)
            guard !cleaned.isEmpty else { continue }
            let key = Garage.nameKey(cleaned)
            let garage: Garage
            if let existing = byKey[key] {
                garage = existing
            } else {
                garage = Garage(name: cleaned)
                undo.insert(garage, in: context)
                byKey[key] = garage
                created += 1
            }
            intervention.garageRef = garage
            linked += 1
        }
        try DeletionService.saveOrUndo(context, undo: undo)
        return Result(created: created, linked: linked)
    }
}
