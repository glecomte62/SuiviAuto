import Foundation

/// Saisie d'entiers dans un champ texte (km, intervalles).
/// Sur macOS, `TextField(value:format:)` ne met à jour la valeur qu'en fin d'édition :
/// on garde donc le texte brut et on le convertit à la volée.
enum NumberInput {
    /// "15 000" -> 15000. Espaces, espaces insécables et fines insécables ignorés.
    /// nil si vide, négatif, non numérique ou plus de 9 chiffres.
    static func parseInt(_ text: String) -> Int? {
        let digits = text.filter { $0 != " " && $0 != "\u{00A0}" && $0 != "\u{202F}" }
        guard !digits.isEmpty, digits.count <= 9,
              digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return Int(digits)
    }

    /// "35,27" ou "35.27" -> 35.27 (litres, kWh, prix unitaire). nil si vide, négatif ou non numérique.
    static func parseDecimal(_ text: String) -> Double? {
        let cleaned = text.filter { $0 != " " && $0 != "\u{00A0}" && $0 != "\u{202F}" }
            .replacingOccurrences(of: ",", with: ".")
        guard !cleaned.isEmpty, cleaned.count <= 12,
              cleaned.allSatisfy({ ($0.isASCII && $0.isNumber) || $0 == "." }),
              cleaned.filter({ $0 == "." }).count <= 1,
              let value = Double(cleaned) else { return nil }
        return value
    }

    /// Saisie d'un décimal : virgule française, sans zéros inutiles (35.2 -> "35,2").
    static func editString(_ value: Double, maxFractionDigits: Int = 3) -> String {
        value.formatted(.number.precision(.fractionLength(0...maxFractionDigits)).grouping(.never)
            .locale(Locale(identifier: "fr_FR")))
    }
}

