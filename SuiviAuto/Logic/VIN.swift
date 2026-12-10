import Foundation

/// Numéro d'identification du véhicule (17 caractères, sans I, O ni Q).
enum VIN {
    private static let valid = try! Regex(#"^[A-HJ-NPR-Z0-9]{17}$"#)
    private static let candidate = try! Regex(#"(?:^|[^A-Z0-9])([A-Z0-9]{17})(?![A-Z0-9])"#)

    static func isValid(_ raw: String) -> Bool {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased().wholeMatch(of: valid) != nil
    }

    /// VIN sans espaces, en majuscules, avec les confusions de lecture corrigées (O→0, I→1, Q→0) ; nil si invalide.
    static func corrected(_ raw: String) -> String? {
        let compact = raw.uppercased().filter { !$0.isWhitespace }
        guard compact.count == 17 else { return nil }
        let fixed = String(compact.map { ch -> Character in
            switch ch {
            case "O", "Q": "0"
            case "I": "1"
            default: ch
            }
        })
        return isValid(fixed) ? fixed : nil
    }

    /// Premier VIN plausible d'un texte (au moins 3 chiffres, pour écarter les mots longs).
    static func find(in text: String) -> String? {
        for m in text.uppercased().matches(of: candidate) {
            let raw = String(m.output[1].substring ?? "")
            guard raw.filter(\.isNumber).count >= 3, let vin = corrected(raw) else { continue }
            return vin
        }
        return nil
    }
}
