import Observation
import SwiftUI

/// Lecture d'un document (ou décodage du VIN) lancée depuis un formulaire : la plus récente l'emporte,
/// « Ignorer » l'annule, rien n'est appliqué sans action de l'utilisateur.
@MainActor
@Observable
final class ScanSession<Value> {
    private(set) var isShowing = false
    private(set) var value: Value?
    private(set) var failure: String?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var generation = UUID()

    func start(_ work: @escaping () async throws -> Value) {
        task?.cancel()
        let id = UUID()
        generation = id
        value = nil
        failure = nil
        isShowing = true
        task = Task { [weak self] in
            do {
                let result = try await work()
                guard let self, !Task.isCancelled, self.generation == id else { return }
                self.value = result
                AccessibilityNotification.Announcement("Valeurs détectées").post()
            } catch is CancellationError {
                return
            } catch {
                guard let self, !Task.isCancelled, self.generation == id else { return }
                let message = (error as? LocalizedError)?.errorDescription ?? "Ce document ne peut pas être lu."
                self.failure = message
                AccessibilityNotification.Announcement(message).post()
            }
        }
    }

    func dismiss() {
        task?.cancel()
        task = nil
        generation = UUID()
        isShowing = false
        value = nil
        failure = nil
    }

    /// Pour les tests : attend la fin de la lecture en cours.
    func waitForCompletion() async { await task?.value }
}
