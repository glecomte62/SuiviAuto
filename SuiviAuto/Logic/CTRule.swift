import Foundation

/// Rythme du contrôle technique selon le pays (et la région en Belgique).
struct CTRule: Equatable {
    let country: Country
    let region: BERegion?

    static let france = CTRule(country: .fr, region: nil)
    static func `for`(country: Country, region: BERegion?) -> CTRule {
        CTRule(country: country, region: country == .be ? region : nil)
    }

    /// Réforme flamande : CT biennal et revisite à 2 mois pour les contrôles à partir du 1er septembre 2026.
    private func isFlemishReform(_ date: Date, _ calendar: Calendar) -> Bool {
        guard country == .be, region == .flandre,
              let reform = calendar.date(from: DateComponents(year: 2026, month: 9, day: 1)) else { return false }
        return calendar.startOfDay(for: date) >= reform
    }

    /// Échéance suivante après un CT favorable passé (ou ouvert) le `date`.
    func nextAfterFavorable(_ date: Date, calendar: Calendar) -> Date {
        let years = country == .fr || isFlemishReform(date, calendar) ? 2 : 1
        return calendar.date(byAdding: .year, value: years, to: date)!
    }

    /// Date limite de la contre-visite après un CT défavorable le `date`.
    func counterVisitDeadline(after date: Date, calendar: Calendar) -> Date {
        if country == .fr || isFlemishReform(date, calendar) { return calendar.date(byAdding: .month, value: 2, to: date)! }
        return calendar.date(byAdding: .day, value: 15, to: date)!
    }
}
