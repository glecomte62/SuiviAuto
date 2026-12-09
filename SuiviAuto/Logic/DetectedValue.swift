import Foundation

/// Une ligne du bandeau « Valeurs détectées ».
struct DetectedValue: Equatable, Identifiable {
    let label: String
    let value: String
    var id: String { label }
}

protocol DetectedValuesConvertible {
    var detectedValues: [DetectedValue] { get }
}

extension InvoiceExtraction: DetectedValuesConvertible {
    var detectedValues: [DetectedValue] {
        var v: [DetectedValue] = []
        if let date { v.append(.init(label: "Date", value: Fmt.date(date))) }
        if let amountCents { v.append(.init(label: "Montant", value: Money.format(cents: amountCents))) }
        if let mileage { v.append(.init(label: "Kilométrage", value: Fmt.km(mileage))) }
        if !operations.isEmpty { v.append(.init(label: "Opérations", value: operations.map(\.label).joined(separator: ", "))) }
        if let invoiceNumber { v.append(.init(label: "N° facture", value: invoiceNumber)) }
        if let amountHTCents { v.append(.init(label: "Montant HT", value: Money.format(cents: amountHTCents))) }
        if let vatCents { v.append(.init(label: "TVA", value: Money.format(cents: vatCents))) }
        if let garage { v.append(.init(label: "Garage", value: garage.name)) }
        if !lines.isEmpty { v.append(.init(label: "Lignes", value: linesSummary)) }
        return v
    }

    /// « 3 lignes (pièces 336,19 €, main-d'œuvre 60,75 €) » : tout ce qui n'est pas de la main-d'œuvre
    /// (pièces, taxes, autre) est compté avec les pièces.
    private var linesSummary: String {
        let labour = lines.filter { $0.category == .mainOeuvre }
        let parts = lines.filter { $0.category != .mainOeuvre }
        var details: [String] = []
        if !parts.isEmpty { details.append("pièces " + Money.format(cents: parts.compactMap(\.amountCents).reduce(0, +))) }
        if !labour.isEmpty { details.append("main-d'œuvre " + Money.format(cents: labour.compactMap(\.amountCents).reduce(0, +))) }
        return "\(lines.count) ligne\(lines.count > 1 ? "s" : "") (" + details.joined(separator: ", ") + ")"
    }
}
