import Foundation
import Observation

/// Lecture des fichiers d'un import groupé : collecte, empreintes et lecture hors du fil principal,
/// lignes ajoutées une à une, dans l'ordre des fichiers.
@MainActor
@Observable
final class DocumentImportSession {
    typealias Reader = @Sendable (URL) async throws -> String

    /// Lignes du tableau, modifiables par la feuille.
    var candidates: [ImportCandidate] = []
    private(set) var total = 0
    private(set) var processed = 0
    private(set) var isReading = false
    private(set) var collectMessage: String?

    @ObservationIgnored private var task: Task<Void, Never>?
    /// URL racines dont l'accès (sécurisé) est ouvert : gardé jusqu'à `close()`, car les fichiers
    /// sont copiés au moment de l'import.
    @ObservationIgnored private var accessed: [URL] = []

    var importableCount: Int { candidates.filter(\.isImportable).count }
    /// Lignes cochées qui ne peuvent pas encore être importées.
    var blockedCount: Int { candidates.filter { $0.isSelected && !$0.problems.isEmpty }.count }

    func start(urls: [URL], cars: [CarRef], garages: [GarageRef] = [], defaultCar: UUID?, knownFingerprints: Set<String>,
               read: @escaping Reader = { try await DocumentTextReader.read(fileAt: $0) { _ in true } }) {
        task?.cancel()
        candidates = []
        total = 0
        processed = 0
        collectMessage = nil
        isReading = true
        for url in urls where !accessed.contains(url) {
            if url.startAccessingSecurityScopedResource() { accessed.append(url) }
        }
        task = Task { [weak self] in
            let collected = await Task.detached(priority: .userInitiated) { ImportFileCollector.collect(urls) }.value
            guard let self, !Task.isCancelled else { return }
            self.total = collected.files.count
            self.collectMessage = Self.message(for: collected)
            var seen = knownFingerprints
            for url in collected.files {
                guard !Task.isCancelled else { break }
                let fingerprint = try? await Task.detached(priority: .userInitiated) {
                    try FileFingerprint.sha256(of: url)
                }.value
                let isDuplicate = fingerprint.map { !seen.insert($0).inserted } ?? false
                let candidate: ImportCandidate
                do {
                    let text = try await read(url)
                    guard !Task.isCancelled else { break }
                    candidate = ImportCandidate.make(url: url, text: text, fingerprint: fingerprint,
                                                     isDuplicate: isDuplicate, cars: cars, garages: garages,
                                                     defaultCar: defaultCar)
                } catch {
                    guard !Task.isCancelled else { break }
                    var c = ImportCandidate.unreadable(url: url, fingerprint: fingerprint, defaultCar: defaultCar)
                    if isDuplicate { c.warnings.append("Déjà importé") }
                    candidate = c
                }
                self.candidates.append(candidate)
                self.processed += 1
            }
            // Une lecture arrêtée (ou remplacée par une nouvelle) ne touche plus à l'état.
            if !Task.isCancelled { self.isReading = false }
        }
    }

    /// Arrête la lecture ; les lignes déjà lues restent.
    func stop() {
        task?.cancel()
        isReading = false
    }

    /// Fermeture de la feuille : arrête la lecture et rend l'accès aux fichiers choisis.
    func close() {
        stop()
        for url in accessed { url.stopAccessingSecurityScopedResource() }
        accessed = []
    }

    /// Pour les tests : attend la fin de la lecture en cours.
    func waitForCompletion() async { await task?.value }

    nonisolated static func message(for result: ImportFileCollector.Result) -> String? {
        var parts: [String] = []
        if result.files.isEmpty {
            parts.append("Aucun document à importer (formats acceptés : PDF, JPEG, PNG, HEIC).")
        }
        if result.skipped > 0 {
            let s = result.skipped > 1 ? "s" : ""
            parts.append("\(result.skipped) fichier\(s) ignoré\(s) (format non pris en charge).")
        }
        if result.truncated {
            parts.append("Seuls les \(ImportFileCollector.defaultLimit) premiers fichiers sont proposés.")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }
}
