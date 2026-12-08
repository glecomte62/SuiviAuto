import Foundation

struct CTRecord: Equatable {
    var date: Date
    var result: CTResult
    /// Fin de validité imprimée sur le PV, si elle a été lue : elle prime sur le calcul quand elle est plausible.
    var validUntil: Date? = nil
}

struct CTDue: Equatable {
    let dueDate: Date
    let isCounterVisit: Bool
    let drivingForbidden: Bool
}

enum TechnicalInspectionCalculator {
    /// Écart maximal entre le CT et la fin de validité imprimée (au-delà, la date a sans doute été mal lue).
    static let maxFavorableValidityMonths = 26
    static let maxCounterVisitMonths = 3

    /// `records` : uniquement les CT facturés (les devis sont exclus par l'appelant).
    static func nextDue(firstRegistration: Date, records: [CTRecord], rule: CTRule = .france, calendar: Calendar = .current) -> CTDue {
        func add(_ component: Calendar.Component, _ value: Int, to date: Date) -> Date {
            calendar.date(byAdding: component, value: value, to: date)!
        }

        var due = CTDue(dueDate: add(.year, 4, to: firstRegistration), isCounterVisit: false, drivingForbidden: false)
        /// Date du CT initial défavorable dont la contre-visite est en attente.
        var anchor: Date?

        // Comparaisons au jour près : l'heure de saisie n'a pas d'importance.
        // Tri par date ; le même jour, les échecs passent avant le favorable (ordre déterministe).
        let sorted = records.map { CTRecord(date: calendar.startOfDay(for: $0.date), result: $0.result, validUntil: $0.validUntil) }.sorted {
            if $0.date != $1.date { return $0.date < $1.date }
            return $0.result != .favorable && $1.result == .favorable
        }

        /// Fin de validité imprimée, retenue seulement si elle suit le CT et reste dans un délai vraisemblable.
        func plausibleValidUntil(_ record: CTRecord) -> Date? {
            guard let v = record.validUntil.map(calendar.startOfDay) else { return nil }
            let months = record.result == .favorable ? maxFavorableValidityMonths : maxCounterVisitMonths
            return v > record.date && v <= add(.month, months, to: record.date) ? v : nil
        }

        for record in sorted {
            let withinWindow = anchor.map { record.date <= rule.counterVisitDeadline(after: $0, calendar: calendar) } ?? false
            switch record.result {
            case .favorable:
                let base = withinWindow ? anchor! : record.date
                due = CTDue(dueDate: plausibleValidUntil(record) ?? rule.nextAfterFavorable(base, calendar: calendar), isCounterVisit: false, drivingForbidden: false)
                anchor = nil
            case .defavorable, .critique:
                // Contre-visite défavorable dans le délai de la règle : on garde le CT initial ; sinon nouveau cycle.
                if !withinWindow { anchor = record.date }
                due = CTDue(dueDate: plausibleValidUntil(record) ?? rule.counterVisitDeadline(after: anchor!, calendar: calendar),
                            isCounterVisit: true,
                            drivingForbidden: record.result == .critique)
            }
        }
        return due
    }
}
