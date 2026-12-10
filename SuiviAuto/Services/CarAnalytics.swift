import Foundation
import SwiftData

/// Conversion des modèles SwiftData en entrées pour la couche Logic.
enum CarAnalytics {
    /// Points km : relevés manuels + interventions facturées.
    static func mileagePoints(for car: Car, excluding: Intervention? = nil) -> [MileagePoint] {
        let readings = car.readings.map { MileagePoint(date: $0.date, km: $0.mileage) }
        let invoices = car.interventions
            .filter { $0.status == .facture && $0 != excluding }
            .map { MileagePoint(date: $0.date, km: $0.mileage) }
        let fuel = car.fuelEntries.map { MileagePoint(date: $0.date, km: $0.mileage) }
        var points = readings + invoices + fuel
        if let date = car.purchaseDate, let km = car.purchaseMileage {
            points.append(MileagePoint(date: date, km: km))
        }
        return points
    }

    /// Historique de tous les kilométrages connus (relevés, factures, achat), du plus récent au plus ancien,
    /// avec la distance parcourue depuis le point précédent. Même ordre que `MileageEstimator`.
    static func mileageHistory(for car: Car, calendar: Calendar = .current) -> [MileageHistoryEntry] {
        var items: [(date: Date, km: Int, source: MileageSource)] =
            car.readings.map { ($0.date, $0.mileage, .reading($0)) }
            + car.interventions.filter { $0.status == .facture }.map { ($0.date, $0.mileage, .invoice($0)) }
            + car.fuelEntries.map { ($0.date, $0.mileage, .fuel($0)) }
        if let date = car.purchaseDate, let km = car.purchaseMileage { items.append((date, km, .purchase)) }
        items.sort {
            (calendar.startOfDay(for: $0.date), $0.km, $0.date) < (calendar.startOfDay(for: $1.date), $1.km, $1.date)
        }
        var previous: Int?
        var result: [MileageHistoryEntry] = []
        for item in items {
            result.append(MileageHistoryEntry(date: item.date, km: item.km, source: item.source,
                                              delta: previous.map { item.km - $0 }))
            previous = item.km
        }
        return result.reversed()
    }

    /// Départ d'une règle jamais effectuée : achat (voiture d'occasion), sinon 1re immatriculation à 0 km.
    static func defaultRuleStart(for car: Car) -> MileagePoint {
        if let date = car.purchaseDate { return MileagePoint(date: date, km: car.purchaseMileage ?? 0) }
        return MileagePoint(date: car.firstRegistrationDate, km: 0)
    }

    static func estimator(for car: Car, now: Date = .now, calendar: Calendar = .current) -> MileageEstimator {
        MileageEstimator(points: mileagePoints(for: car), now: now, calendar: calendar)
    }

    /// Plus grand km connu à une date donnée, journée entière incluse (pour avertir d'une saisie incohérente).
    static func lastKnownMileage(for car: Car, onOrBefore date: Date, excluding: Intervention? = nil,
                                 calendar: Calendar = .current) -> Int? {
        let day = calendar.startOfDay(for: date)
        return mileagePoints(for: car, excluding: excluding)
            .filter { calendar.startOfDay(for: $0.date) <= day }.map(\.km).max()
    }

    static func costEntries(for cars: [Car]) -> [CostEntry] {
        cars.flatMap { car in
            car.interventions.compactMap { i -> CostEntry? in
                guard let cents = i.amountCents else { return nil }
                return CostEntry(carID: car.uuid.uuidString, carName: car.name, date: i.date, kind: i.kind, amountCents: cents, status: i.status)
            }
        }
        .sorted { $0.date < $1.date }
    }

    /// Répartition pièces / main-d'œuvre / taxes / autre des factures qui ont des lignes (devis exclus).
    static func lineSpending(for car: Car) -> LineSpending {
        var result = LineSpending()
        for i in car.interventions where i.status == .facture {
            guard !i.invoiceLines.isEmpty else { result.invoicesWithoutLines += 1; continue }
            result.detailedInvoices += 1
            result.totals.merge(i.lineTotals, uniquingKeysWith: +)
        }
        return result
    }
}

/// Origine d'un kilométrage de l'historique.
enum MileageSource: Equatable {
    case reading(OdometerReading)
    case invoice(Intervention)
    case fuel(FuelEntry)
    case purchase

    var label: String {
        switch self {
        case .reading(let r): r.source == "myrenault" ? "Relevé My Renault" : "Relevé manuel"
        case .invoice(let i): i.displayTitle
        case .fuel(let f): f.energy == .electricite ? "Recharge" : "Plein"
        case .purchase: "Achat"
        }
    }

    var symbol: String {
        switch self {
        case .reading: "gauge.with.needle"
        case .invoice(let i): i.kind.symbol
        case .fuel(let f): f.energy.symbol
        case .purchase: "key.fill"
        }
    }
}

struct MileageHistoryEntry: Identifiable {
    enum ID: Hashable {
        case reading(PersistentIdentifier)
        case invoice(PersistentIdentifier)
        case fuel(PersistentIdentifier)
        case purchase
    }

    let date: Date
    let km: Int
    let source: MileageSource
    /// Km parcourus depuis le point précédent (nil pour le plus ancien).
    let delta: Int?

    var id: ID {
        switch source {
        case .reading(let r): .reading(r.persistentModelID)
        case .invoice(let i): .invoice(i.persistentModelID)
        case .fuel(let f): .fuel(f.persistentModelID)
        case .purchase: .purchase
        }
    }
}
