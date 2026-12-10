import Foundation

/// Énergie d'un plein : carburant (litres) ou recharge électrique (kWh).
enum FuelEnergy: String, CaseIterable, Identifiable, Codable {
    case carburant, electricite
    var id: String { rawValue }
    var label: String {
        switch self {
        case .carburant: "Carburant"
        case .electricite: "Recharge"
        }
    }
    var unit: String {
        switch self {
        case .carburant: "L"
        case .electricite: "kWh"
        }
    }
    var symbol: String {
        switch self {
        case .carburant: "fuelpump.fill"
        case .electricite: "bolt.car.fill"
        }
    }
}

/// Plein ou recharge, indépendant de SwiftData (calculs testables).
struct FuelFill: Equatable {
    let date: Date
    let km: Int
    let quantity: Double
    let totalCents: Int?
    /// Plein complet (réservoir plein / batterie chargée à la même cible) : borne d'un calcul de conso.
    let isFull: Bool
}

/// Tronçon entre deux pleins complets : la quantité remise au second plein (et aux pleins partiels entre les deux)
/// correspond à la distance parcourue.
struct FuelSegment: Equatable {
    let fromDate: Date
    let toDate: Date
    let distance: Int
    let quantity: Double
    let totalCents: Int?

    /// L (ou kWh) aux 100 km.
    var per100km: Double { quantity / Double(distance) * 100 }
}

enum FuelStats {
    /// Tri chronologique ; même jour : le km le plus faible d'abord.
    static func sorted(_ fills: [FuelFill], calendar: Calendar = .current) -> [FuelFill] {
        fills.sorted {
            (calendar.startOfDay(for: $0.date), $0.km, $0.date) < (calendar.startOfDay(for: $1.date), $1.km, $1.date)
        }
    }

    /// Méthode « plein à plein » : chaque plein complet ferme un tronçon ouvert par le plein complet précédent.
    /// Les tronçons de distance nulle ou négative (erreur de saisie) sont ignorés.
    static func segments(_ fills: [FuelFill], calendar: Calendar = .current) -> [FuelSegment] {
        var result: [FuelSegment] = []
        var start: FuelFill?
        var quantity = 0.0
        var cents: Int? = 0
        for fill in sorted(fills, calendar: calendar) {
            guard let open = start else {
                if fill.isFull { start = fill }
                continue
            }
            quantity += fill.quantity
            cents = cents.flatMap { c in fill.totalCents.map { c + $0 } }
            guard fill.isFull else { continue }
            let distance = fill.km - open.km
            if distance > 0, quantity > 0 {
                result.append(FuelSegment(fromDate: open.date, toDate: fill.date, distance: distance,
                                          quantity: quantity, totalCents: cents))
            }
            start = fill
            quantity = 0
            cents = 0
        }
        return result
    }

    /// Consommation moyenne sur tous les tronçons (L ou kWh / 100 km).
    static func averagePer100km(_ segments: [FuelSegment]) -> Double? {
        let distance = segments.reduce(0) { $0 + $1.distance }
        guard distance > 0 else { return nil }
        return segments.reduce(0) { $0 + $1.quantity } / Double(distance) * 100
    }

    /// Coût moyen au km (en centimes), sur les tronçons dont tous les montants sont connus.
    static func centsPerKm(_ segments: [FuelSegment]) -> Double? {
        let priced = segments.filter { $0.totalCents != nil }
        let distance = priced.reduce(0) { $0 + $1.distance }
        guard distance > 0 else { return nil }
        return Double(priced.reduce(0) { $0 + ($1.totalCents ?? 0) }) / Double(distance)
    }

    /// Prix moyen à l'unité (€/L ou €/kWh), pondéré par les quantités.
    static func averageUnitPrice(_ fills: [FuelFill]) -> Double? {
        let priced = fills.filter { $0.totalCents != nil && $0.quantity > 0 }
        let quantity = priced.reduce(0) { $0 + $1.quantity }
        guard quantity > 0 else { return nil }
        return Double(priced.reduce(0) { $0 + ($1.totalCents ?? 0) }) / 100 / quantity
    }

    /// Montant total (centimes) des pleins d'une année.
    static func totalCents(_ fills: [FuelFill], year: Int, calendar: Calendar = .current) -> Int {
        fills.filter { calendar.component(.year, from: $0.date) == year }.reduce(0) { $0 + ($1.totalCents ?? 0) }
    }

    /// Total à payer : quantité × prix unitaire, arrondi au centime.
    static func totalCents(quantity: Double, unitPrice: Double) -> Int {
        Int((quantity * unitPrice * 100).rounded())
    }
}
