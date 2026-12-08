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
        return v
    }
}
