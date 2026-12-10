import Foundation

/// Texte court d'une pastille d'échéance : « ✓ 4 mois », « dans 15 j », « 800 km », « dépassé ».
enum DueChipText {
    /// Km restants s'ils sont connus et ≤ seuil (c'est le km qui rend l'échéance proche), sinon la date (déjà la plus
    /// proche entre date limite et date estimée par le km), sinon les km restants.
    static func text(status: DueStatus, dueDate: Date?, remainingKm: Int?, now: Date, calendar: Calendar = .current) -> String {
        if status == .overdue { return "dépassé" }
        let check = status == .ok ? "✓ " : ""
        if let km = remainingKm, km <= DueThresholds.soonKm || dueDate == nil {
            return check + Fmt.km(km)
        }
        guard let dueDate else { return status.label }
        let days = DueStatusEvaluator.daysBetween(now, dueDate, calendar: calendar)
        if days <= 0 { return "aujourd'hui" }
        let span = duration(days: days)
        return status == .ok ? "✓ \(span)" : "dans \(span)"
    }

    /// ≥ 365 jours : années entières ; ≥ 60 jours : mois entiers (30 jours) ; ≥ 14 jours : semaines ; sinon jours.
    static func duration(days: Int) -> String {
        if days >= 365 { let y = days / 365; return y == 1 ? "1 an" : "\(y) ans" }
        if days >= 60 { return "\(days / 30) mois" }
        if days >= 14 { return "\(days / 7) sem." }
        return "\(days) j"
    }
}
