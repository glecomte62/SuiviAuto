import Foundation
import SwiftData

/// Documents rangés directement dans la fiche voiture (carte grise, certificat de conformité…).
enum VehicleDocuments {
    /// Copie, relie et enregistre ; renvoie les messages des fichiers refusés. En cas d'échec d'enregistrement,
    /// les copies sont supprimées et l'erreur est relancée.
    @discardableResult
    static func add(urls: [URL], to car: Car, in context: ModelContext, store: DocumentStore = .shared) throws -> [String] {
        let pending = PendingAttachments(store: store)
        let rejected = pending.add(urls: urls)
        let undo = ManualUndo()
        let snapshot = pending.attach(to: car, label: "", in: context, undo: undo)
        do {
            try DeletionService.saveOrUndo(context, undo: undo)
        } catch {
            snapshot.forEach { store.delete(fileName: $0.fileName) }
            throw error
        }
        return rejected
    }
}
