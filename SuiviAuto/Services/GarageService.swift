import Foundation
import SwiftData

/// Identité minimale d'un garage pour l'import (indépendante de SwiftData, testable).
struct GarageRef: Equatable, Identifiable {
    let id: UUID
    let name: String
}

enum GarageService {
    private static let locale = Locale(identifier: "fr_FR")

    /// Tri alphabétique français, insensible à la casse et aux accents.
    static func sorted(_ garages: [Garage]) -> [Garage] {
        garages.sorted {
            $0.name.compare($1.name, options: [.caseInsensitive, .diacriticInsensitive], range: nil, locale: locale)
                == .orderedAscending
        }
    }

    static func hasDuplicateName(_ name: String, among garages: [Garage], excluding: Garage?) -> Bool {
        let key = Garage.nameKey(name)
        guard !key.isEmpty else { return false }
        return garages.contains { $0 !== excluding && Garage.nameKey($0.name) == key }
    }

    /// Les interventions liées gardent le nom du garage en texte ; les contacts sont supprimés.
    static func delete(_ garage: Garage, in context: ModelContext) throws {
        for intervention in garage.interventions {
            intervention.garage = garage.name
            intervention.garageTextMigrated = true
            intervention.garageRef = nil
        }
        context.delete(garage)
        try DeletionService.saveOrRollback(context)
    }

    /// Toutes voitures confondues, de la plus récente à la plus ancienne.
    static func interventions(of garage: Garage) -> [Intervention] {
        garage.interventions.sorted { ($0.date, $0.mileage) > ($1.date, $1.mileage) }
    }

    /// Total des factures (devis exclus), en centimes.
    static func invoiceTotalCents(of garage: Garage) -> Int {
        garage.interventions
            .filter { $0.status == .facture }
            .compactMap(\.amountCents)
            .reduce(0, +)
    }

    /// Garage existant de même nom (insensible à la casse, aux accents et aux espaces), sinon nil.
    static func match(name: String, among garages: [Garage]) -> Garage? {
        let key = Garage.nameKey(name)
        guard !key.isEmpty else { return nil }
        return garages.first { Garage.nameKey($0.name) == key }
    }

    /// Même règle que `match(name:among:)`, sur des références de garages.
    static func match(name: String, among garages: [GarageRef]) -> UUID? {
        let key = Garage.nameKey(name)
        guard !key.isEmpty else { return nil }
        return garages.first { Garage.nameKey($0.name) == key }?.id
    }

    /// Nouveau garage (non inséré) à partir de l'en-tête d'une facture.
    static func makeGarage(from header: InvoiceHeader) -> Garage {
        let g = Garage(name: Garage.cleanedName(header.name))
        g.address = header.address.trimmingCharacters(in: .whitespaces)
        g.phone = header.phone.trimmingCharacters(in: .whitespaces)
        return g
    }
}
