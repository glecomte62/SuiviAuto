import Foundation

/// Plaques d'immatriculation françaises (SIV) et belges.
enum Plate {
    /// Lettres SIV : sans I, O, U.
    private static let fr = try! Regex(#"^([A-HJ-NP-TV-Z]{2})(\d{3})([A-HJ-NP-TV-Z]{2})$"#)
    private static let be = try! Regex(#"^([1-9])([A-Z]{3})(\d{3})$"#)
    private static let beOld = try! Regex(#"^([A-Z]{3})(\d{3})$"#)
    private static let frInText = try! Regex(#"(?:^|[^A-Z0-9])([A-HJ-NP-TV-Z]{2})[- ]?(\d{3})[- ]?([A-HJ-NP-TV-Z]{2})(?![A-Z0-9])"#)
    private static let beInText = try! Regex(#"(?:^|[^A-Z0-9])([1-9])[- ]?([A-Z]{3})[- ]?(\d{3})(?![A-Z0-9])"#)

    /// Clé de comparaison : majuscules, lettres et chiffres ASCII seulement.
    static func key(_ raw: String) -> String {
        String(MaintenanceOperation.foldCaseAndAccents(raw).uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) })
    }

    /// Plaque mise en forme avec tirets et son pays, ou nil si le format n'est pas reconnu.
    static func normalize(_ raw: String) -> (plate: String, country: Country)? {
        let k = key(raw)
        if let m = k.wholeMatch(of: fr) { return (parts(m.output, 3).joined(separator: "-"), .fr) }
        if let m = k.wholeMatch(of: be) { return (parts(m.output, 3).joined(separator: "-"), .be) }
        if let m = k.wholeMatch(of: beOld) { return (parts(m.output, 2).joined(separator: "-"), .be) }
        return nil
    }

    static func isValid(_ raw: String, country: Country) -> Bool { normalize(raw)?.country == country }

    /// Plaques trouvées dans un texte, dans l'ordre d'apparition (les anciennes plaques belges ne sont pas cherchées :
    /// trop de faux positifs, ex. « TVA 123 »).
    static func detect(in text: String) -> [(plate: String, country: Country)] {
        let upper = MaintenanceOperation.foldCaseAndAccents(text).uppercased()
        var found: [(index: String.Index, plate: String, country: Country)] = []
        for m in upper.matches(of: frInText) {
            found.append((m.output[1].range!.lowerBound, parts(m.output, 3).joined(separator: "-"), .fr))
        }
        for m in upper.matches(of: beInText) {
            found.append((m.output[1].range!.lowerBound, parts(m.output, 3).joined(separator: "-"), .be))
        }
        return found.sorted { $0.index < $1.index }.map { ($0.plate, $0.country) }
    }

    private static func parts(_ output: AnyRegexOutput, _ count: Int) -> [String] {
        (1...count).map { String(output[$0].substring ?? "") }
    }
}
