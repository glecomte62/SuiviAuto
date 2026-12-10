import Foundation
import SwiftData

/// Échange de fichiers avec le Raccourci iPhone « Plein SuiviAuto », dans iCloud Drive > Raccourcis > SuiviAuto :
/// - `voitures.txt` (écrit par le Mac) : noms des voitures, pour le menu du Raccourci ;
/// - `pleins.txt` (complété par l'iPhone) : une ligne par plein (voir `FuelShortcutParser`) ;
/// - `pleins-importés.txt` : lignes déjà importées, archivées.
/// Les lignes illisibles ou dont la voiture est inconnue restent dans `pleins.txt`, à corriger dans l'app Fichiers.
enum FuelShortcutImporter {
    static let pendingName = "pleins.txt"
    static let archiveName = "pleins-importés.txt"
    static let carsName = "voitures.txt"

    /// Dossier iCloud Drive des Raccourcis (« iCloud Drive > Raccourcis » sur l'iPhone).
    static var folderURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Mobile Documents/iCloud~is~workflow~my~workflows/Documents/SuiviAuto", isDirectory: true)
    }

    struct Report: Equatable {
        var imported = 0
        var duplicates = 0
        /// Lignes restées dans `pleins.txt`, avec la raison.
        var rejected: [String] = []

        var isEmpty: Bool { imported == 0 && duplicates == 0 && rejected.isEmpty }

        var text: String {
            var parts: [String] = []
            if imported > 0 { parts.append("\(imported) plein\(imported > 1 ? "s" : "") importé\(imported > 1 ? "s" : "") depuis l'iPhone.") }
            if imported == 0 && rejected.isEmpty { parts.append("Aucun nouveau plein à importer.") }
            if !rejected.isEmpty {
                parts.append("\(rejected.count) ligne\(rejected.count > 1 ? "s" : "") non importée\(rejected.count > 1 ? "s" : "") (à corriger dans iCloud Drive > Raccourcis > SuiviAuto > \(pendingName)) :\n"
                             + rejected.prefix(5).joined(separator: "\n"))
            }
            return parts.joined(separator: "\n\n")
        }
    }

    /// Écrit la liste des voitures pour le Raccourci (une par ligne).
    static func writeCarList(_ cars: [Car], folder: URL = folderURL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let text = cars.map(\.name).joined(separator: "\n") + "\n"
        try coordinatedWrite(text, to: folder.appendingPathComponent(carsName))
    }

    /// Importe `pleins.txt` du dossier. Sans fichier : rapport vide.
    static func importPending(folder: URL = folderURL, cars: [Car], context: ModelContext) throws -> Report {
        let pending = folder.appendingPathComponent(pendingName)
        let fm = FileManager.default
        try? fm.startDownloadingUbiquitousItem(at: pending)
        guard fm.fileExists(atPath: pending.path) else { return Report() }
        let text = try coordinatedRead(pending)

        var report = Report()
        var kept: [String] = []
        var archived: [String] = []
        let parsed = FuelShortcutParser.parse(text)
        for (raw, failure) in parsed.failures {
            kept.append(raw)
            report.rejected.append("« \(raw) » : \(describe(failure))")
        }
        let knownKeys = Set(cars.flatMap(\.fuelEntries).compactMap(\.importKey))
        let undo = ManualUndo()
        for line in parsed.lines {
            if knownKeys.contains(line.key) {
                report.duplicates += 1
                archived.append(line.key)
                continue
            }
            guard let car = FuelShortcutParser.matchCar(line.car, in: cars, name: \.name, plate: \.plate, vin: \.vin) else {
                kept.append(line.key)
                report.rejected.append("« \(line.key) » : voiture « \(line.car) » inconnue")
                continue
            }
            let total = line.unitPrice.map { FuelStats.totalCents(quantity: line.quantity, unitPrice: $0) }
            let entry = FuelEntry(date: line.date, mileage: line.km, energy: line.energy ?? FuelView.defaultEnergy(for: car),
                                  quantity: line.quantity, unitPrice: line.unitPrice, totalCents: total, isFull: line.isFull)
            entry.station = line.station
            entry.importKey = line.key
            undo.insert(entry, in: context)
            entry.car = car
            report.imported += 1
            archived.append(line.key)
        }
        guard !archived.isEmpty else { return report }
        try DeletionService.saveOrUndo(context, undo: undo)

        // Enregistré dans la base : on archive, puis on ne garde que les lignes à corriger.
        let archive = folder.appendingPathComponent(archiveName)
        let previous = (try? coordinatedRead(archive)) ?? ""
        try coordinatedWrite(previous + archived.map { $0 + "\n" }.joined(), to: archive)
        try coordinatedWrite(kept.map { $0 + "\n" }.joined(), to: pending)
        return report
    }

    /// Import manuel (bouton) ou automatique (au lancement / au retour dans l'app) : silencieux s'il n'y a rien.
    @MainActor
    static func importNow(context: ModelContext, appState: AppState, silent: Bool = false) {
        do {
            let cars = try context.fetch(FetchDescriptor<Car>(sortBy: [SortDescriptor(\.createdAt)]))
            try? writeCarList(cars)
            let report = try importPending(cars: cars, context: context)
            if !silent || report.imported > 0 || !report.rejected.isEmpty {
                appState.noticeMessage = report.text
            }
        } catch {
            if !silent { appState.errorMessage = "Import des pleins impossible : \(error.localizedDescription)" }
        }
    }

    private static func describe(_ f: FuelShortcutParser.Failure) -> String {
        switch f {
        case .badDate(let t): "date « \(t) » illisible"
        case .badKm(let t): "kilométrage « \(t) » illisible"
        case .badQuantity(let t): "quantité « \(t) » illisible"
        case .badPrice(let t): "prix « \(t) » illisible"
        case .tooFewFields: "il faut au moins voiture;date;km;quantité"
        }
    }

    // MARK: - Fichiers iCloud (coordination avec la synchro)

    private static func coordinatedRead(_ url: URL) throws -> String {
        var result: Result<String, Error> = .success("")
        var coordError: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordError) { u in
            result = Result { try String(contentsOf: u, encoding: .utf8) }
        }
        if let coordError { throw coordError }
        return try result.get()
    }

    private static func coordinatedWrite(_ text: String, to url: URL) throws {
        var result: Result<Void, Error> = .success(())
        var coordError: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &coordError) { u in
            result = Result { try text.write(to: u, atomically: true, encoding: .utf8) }
        }
        if let coordError { throw coordError }
        try result.get()
    }
}
