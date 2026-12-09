import Foundation
import SwiftData

/// Suppression des objets ET des fichiers associés sur le disque.
enum DeletionService {
    static func delete(_ car: Car, in context: ModelContext, store: DocumentStore = .shared) throws {
        let names = car.interventions.flatMap { $0.documents.map(\.fileName) }
            + car.deadlines.flatMap { $0.documents.map(\.fileName) }
            + car.documents.map(\.fileName)
        context.delete(car)
        try saveOrUndo(context)
        names.forEach(store.delete(fileName:))
    }

    static func delete(_ intervention: Intervention, in context: ModelContext, store: DocumentStore = .shared) throws {
        let names = intervention.documents.map(\.fileName)
        context.delete(intervention)
        try saveOrUndo(context)
        names.forEach(store.delete(fileName:))
    }

    static func delete(_ deadline: Deadline, in context: ModelContext, store: DocumentStore = .shared) throws {
        let names = deadline.documents.map(\.fileName)
        context.delete(deadline)
        try saveOrUndo(context)
        names.forEach(store.delete(fileName:))
    }

    /// Enregistre ; en cas d'échec, annule les modifications en attente pour ne pas laisser le contexte incohérent.
    /// `context.rollback()` n'est utilisé que si aucun objet n'a été inséré (voir `ManualUndo`) ; sinon `undo` est
    /// exécuté, ou à défaut les objets insérés sont détachés et supprimés (les autres modifications restent alors).
    static func saveOrUndo(_ context: ModelContext, undo: ManualUndo? = nil,
                           save: (ModelContext) throws -> Void = { try $0.save() }) throws {
        do { try save(context) } catch {
            if context.insertedModelsArray.isEmpty {
                context.rollback()
                undo?.forget()
            } else if let undo {
                undo.run(in: context)
            } else {
                ManualUndo.discard(context.insertedModelsArray, in: context)
            }
            throw error
        }
    }

    /// Suppression d'un objet sans fichier associé (relevé, règle).
    /// Nom distinct des surcharges ci-dessus pour ne jamais court-circuiter la suppression des fichiers.
    static func deleteRecord(_ model: some PersistentModel, in context: ModelContext) throws {
        context.delete(model)
        try saveOrUndo(context)
    }

    /// Interventions de la même voiture rattachées à cette règle.
    static func linkedInterventions(of rule: MaintenanceRule) -> [Intervention] {
        (rule.car?.interventions ?? []).filter { $0.ruleKey == rule.key }
    }

    /// Détache les interventions liées puis supprime la règle, en un seul enregistrement.
    static func delete(_ rule: MaintenanceRule, in context: ModelContext) throws {
        linkedInterventions(of: rule).forEach { $0.ruleKey = nil }
        context.delete(rule)
        try saveOrUndo(context)
    }

    /// Enregistre les modifications en cours en supprimant au passage ces documents ; fichiers effacés après succès.
    static func save(_ context: ModelContext, deleting documents: [StoredDocument], undo: ManualUndo? = nil,
                     store: DocumentStore = .shared, save: (ModelContext) throws -> Void = { try $0.save() }) throws {
        let names = documents.map(\.fileName)
        let undo = undo ?? ManualUndo()
        documents.forEach { undo.delete($0, in: context) }
        try saveOrUndo(context, undo: undo, save: save)
        names.forEach(store.delete(fileName:))
    }

    static func delete(_ document: StoredDocument, in context: ModelContext, store: DocumentStore = .shared) throws {
        let name = document.fileName
        context.delete(document)
        try saveOrUndo(context)
        store.delete(fileName: name)
    }
}
