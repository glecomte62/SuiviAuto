import Foundation

/// Infos de la fiche d'identité d'une voiture (résumé). Lecture seule du modèle.
struct CarIdentity {
    struct Watched: Equatable {
        let label: String
        let dueDate: Date?
        let remainingKm: Int?
        let status: DueStatus
    }

    struct Insurance: Equatable {
        let insurer: String
        let logoAsset: String?
        let watched: Watched
        /// Dernier document joint à l'échéance d'assurance (attestation, carte verte).
        var document: StoredDocument? = nil
    }

    struct UsualGarage {
        let garage: Garage
        let invoiceCount: Int
    }

    let ageYears: Int?
    let estimatedKm: Int?
    let insurance: Insurance?
    let technicalInspection: Watched?
    let nextMaintenance: Watched?
    let usualGarage: UsualGarage?
    let registrationDocument: StoredDocument?

    static func make(for car: Car, now: Date = .now, calendar: Calendar = .current) -> CarIdentity {
        let estimator = CarAnalytics.estimator(for: car, now: now, calendar: calendar)
        let km = estimator.estimatedCurrentMileage
        let items = DueAggregator.items(for: car, now: now, calendar: calendar)

        func remaining(_ dueKm: Int?) -> Int? {
            guard let dueKm, let km else { return nil }
            return dueKm - km
        }
        func watched(_ item: DueItem) -> Watched {
            Watched(label: item.label, dueDate: item.dueDate, remainingKm: remaining(item.dueKm), status: item.status)
        }

        let ct = items.first { $0.source == .technicalInspection }.map(watched)
        let maintenance = items.first { if case .rule = $0.source { return true } else { return false } }.map(watched)

        return CarIdentity(
            ageYears: age(of: car, now: now, calendar: calendar),
            estimatedKm: km,
            insurance: insurance(of: car, estimator: estimator, now: now, calendar: calendar),
            technicalInspection: ct,
            nextMaintenance: maintenance,
            usualGarage: usualGarage(of: car),
            registrationDocument: registrationDocument(of: car))
    }

    /// Années pleines depuis la 1re immatriculation ; nil si elle est dans le futur.
    static func age(of car: Car, now: Date, calendar: Calendar) -> Int? {
        guard car.firstRegistrationDate <= now else { return nil }
        return calendar.dateComponents([.year], from: car.firstRegistrationDate, to: now).year
    }

    static func ageText(years: Int) -> String {
        switch years {
        case ..<1: "moins d'un an"
        case 1: "1 an"
        default: "\(years) ans"
        }
    }

    /// Échéance avec assureur la plus proche.
    static func insurance(of car: Car, estimator: MileageEstimator, now: Date, calendar: Calendar) -> Insurance? {
        let candidates = car.deadlines.compactMap { d -> (name: String, deadline: Deadline, due: DeadlineDue)? in
            let name = d.insurer.trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { return nil }
            let due = DeadlineScheduler.due(mode: d.mode, dueDate: d.dueDate, targetMileage: d.targetMileage,
                                            estimator: estimator, now: now, calendar: calendar)
            return (name, d, due)
        }
        guard let best = candidates.min(by: {
            ($0.due.dueDate ?? .distantFuture, $0.deadline.uuid.uuidString) < ($1.due.dueDate ?? .distantFuture, $1.deadline.uuid.uuidString)
        }) else { return nil }
        return Insurance(insurer: best.name, logoAsset: InsurerCatalog.logoName(for: best.name),
                         watched: Watched(label: best.deadline.label, dueDate: best.due.dueDate,
                                          remainingKm: best.due.remainingKm, status: best.due.status),
                         document: best.deadline.documents.max { $0.addedAt < $1.addedAt })
    }

    /// Garage le plus fréquent parmi les factures reliées à une fiche ; égalité → facture la plus récente.
    static func usualGarage(of car: Car) -> UsualGarage? {
        let invoices = car.interventions.filter { $0.status == .facture && $0.garageRef != nil }
        let groups = Dictionary(grouping: invoices) { $0.garageRef!.persistentModelID }
        guard let best = groups.values.max(by: { a, b in
            (a.count, a.map(\.date).max()!) < (b.count, b.map(\.date).max()!)
        }), let garage = best.first?.garageRef else { return nil }
        return UsualGarage(garage: garage, invoiceCount: best.count)
    }

    /// Document du véhicule « Carte grise » (casse ignorée) le plus récent.
    static func registrationDocument(of car: Car) -> StoredDocument? {
        car.documents
            .filter { $0.label.trimmingCharacters(in: .whitespaces).localizedCaseInsensitiveCompare("Carte grise") == .orderedSame }
            .max { $0.addedAt < $1.addedAt }
    }

    /// Premières lettres des deux premiers mots contenant une lettre, en majuscules.
    static func initials(of name: String) -> String {
        name.split(whereSeparator: { $0.isWhitespace || $0 == "-" })
            .filter { $0.contains(where: \.isLetter) }
            .prefix(2)
            .compactMap { $0.first(where: \.isLetter).map { String($0).uppercased() } }
            .joined()
    }
}
