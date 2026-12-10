import Foundation

/// Plaques d'immatriculation françaises (SIV) et belges.
enum Plate {
    /// Lettres SIV : sans I, O, U.
    private static let fr = try! Regex(#"^([A-HJ-NP-TV-Z]{2})(\d{3})([A-HJ-NP-TV-Z]{2})$"#)
    private static let be = try! Regex(#"^([1-9])([A-Z]{3})(\d{3})$"#)
    private static let beOld = try! Regex(#"^([A-Z]{3})(\d{3})$"#)
    private static let frInText = try! Regex(#"(?:^|[^A-Z0-9])([A-HJ-NP-TV-Z]{2})[- ]?(\d{3})[- ]?([A-HJ-NP-TV-Z]{2})(?![A-Z0-9])"#)
    private static let beInText = try! Regex(#"(?:^|[^A-Z0-9])([1-9])[- ]?([A-Z]{3})[- ]?(\d{3})(?![A-Z0-9])"#)
    /// Mots de trois lettres courants entre deux nombres (« garantie 5 ans 100 000 km », « 1 EUR 100 ») :
    /// jamais les lettres d'une plaque belge trouvée dans un texte.
    private static let beStopWords: Set<String> = [
        "ANS", "EUR", "TTC", "HTC", "TVA", "BTW", "KMS", "LES", "DES", "PAR", "AUX", "SUR", "VOS", "NOS", "UNE",
        "DAY", "JRS", "MIN", "MAX", "PCS", "PCE", "QTE", "QTY", "REF", "NUM", "TEL", "FAX", "MOD", "UNI",
        "LIT", "LTR", "MOI", "JAN", "FEV", "MAR", "AVR", "MAI", "JUN", "JUL", "AOU", "AUG", "SEP", "OCT", "NOV",
        "DEC", "VAN", "TOT", "MET", "PER", "UUR", "EEN",
    ]
    /// Lignes qui annoncent une plaque : leurs plaques passent en premier.
    private static let plateLineWords = ["IMMATRIC", "PLAQUE", "NUMMERPLAAT", "KENTEKEN", "VEHICULE", "INSCHRIJVING"]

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

    /// Plaques trouvées dans un texte : d'abord celles des lignes qui annoncent une plaque (immatriculation, plaque,
    /// kenteken, véhicule…), puis les autres, chacune dans l'ordre d'apparition. Les anciennes plaques belges ne sont
    /// pas cherchées (trop de faux positifs, ex. « TVA 123 »), ni les plaques belges dont les lettres sont un mot courant.
    static func detect(in text: String) -> [(plate: String, country: Country)] {
        var announced: [(plate: String, country: Country)] = [], others: [(plate: String, country: Country)] = []
        for line in text.components(separatedBy: .newlines) {
            let upper = MaintenanceOperation.foldCaseAndAccents(line).uppercased()
            var found: [(index: String.Index, plate: String, country: Country)] = []
            for m in upper.matches(of: frInText) {
                found.append((m.output[1].range!.lowerBound, parts(m.output, 3).joined(separator: "-"), .fr))
            }
            for m in upper.matches(of: beInText) where !beStopWords.contains(String(m.output[2].substring ?? "")) {
                found.append((m.output[1].range!.lowerBound, parts(m.output, 3).joined(separator: "-"), .be))
            }
            let plates = found.sorted { $0.index < $1.index }.map { (plate: $0.plate, country: $0.country) }
            if plateLineWords.contains(where: { upper.contains($0) }) { announced += plates } else { others += plates }
        }
        return announced + others
    }

    private static func parts(_ output: AnyRegexOutput, _ count: Int) -> [String] {
        (1...count).map { String(output[$0].substring ?? "") }
    }
}
