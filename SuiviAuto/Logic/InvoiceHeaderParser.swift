import Foundation

/// Garage lu dans l'en-tête d'une facture (chaînes vides si absentes, comme `Garage`).
struct InvoiceHeader: Equatable {
    var name: String
    var address: String = ""
    var phone: String = ""
}

/// Lit le nom, l'adresse et le téléphone du garage en haut d'une facture.
///
/// Zone lue : les lignes avant la première ligne « facture / factuur / devis » (sinon les 12 premières).
/// Nom : première ligne qui n'est ni une adresse, ni un téléphone, ni un identifiant (TVA, IBAN…) ; si la ligne
/// suivante répète le même nom avec ou sans forme juridique (SA, SPRL, SARL…), la forme sans forme juridique est gardée.
/// Adresse : première colonne avec un code postal (4 ou 5 chiffres) suivi d'une ville. Téléphone : après « tél / gsm ».
/// Rien n'est rendu sans adresse ni téléphone (un nom seul n'est pas assez sûr).
enum InvoiceHeaderParser {
    private static let phone = try! Regex(#"(?:^|[^a-z])(?:t[ée]l[ée]phone|t[ée]l|gsm|phone)(?![a-z])\.?\s*:?\s*(\+?\d[\d .\/\-]{5,}\d)"#)
        .ignoresCase()
    private static let phoneLabel = try! Regex(#"(?:^|[^a-z])(?:t[ée]l[ée]phone|t[ée]l|gsm|phone|fax)(?![a-z])"#).ignoresCase()
    private static let postalCode = try! Regex(#"(?:^|[^\d./])\d{4,5}\s+\p{L}"#)
    private static let streetStart = try! Regex(#"^\d{4,5}\s+\p{L}"#)
    private static let legalForms: Set<String> = ["sa", "sprl", "srl", "sarl", "sas", "sasu", "eurl", "bv", "nv", "bvba",
                                                  "scrl", "sc", "snc"]
    private static let notNameWords = ["facture", "factuur", "devis", "tva", "btw", "iban", "bic", "rpm", "siret", "siren",
                                       "rcs", "www", "client", "date"]

    static func parse(_ text: String) -> InvoiceHeader? {
        let all = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        let stop = all.firstIndex { line in
            let f = " " + MaintenanceOperation.fold(line) + " "
            return [" facture ", " factuur ", " devis "].contains { f.contains($0) }
        }
        let zone = Array(all.prefix(stop.map { $0 > 0 ? $0 : 12 } ?? 12))

        var phoneValue = ""
        var addressValue = ""
        var addressLine: Int?
        for (i, line) in zone.enumerated() {
            if phoneValue.isEmpty {
                for column in columns(line) {
                    if let m = column.firstMatch(of: phone), let value = m.output[1].substring {
                        phoneValue = String(value); break
                    }
                }
            }
            if addressValue.isEmpty, let found = address(in: line) {
                addressValue = found
                addressLine = i
                // « 7000 Mons » seul : la rue est sur la ligne précédente.
                if found.firstMatch(of: streetStart) != nil, i > 0, address(in: zone[i - 1]) == nil,
                   zone[i - 1].contains(where: \.isNumber), isNameCandidate(zone[i - 1]) {
                    addressValue = cleaned(withoutPhone(zone[i - 1])) + ", " + found
                }
            }
        }
        guard !phoneValue.isEmpty || !addressValue.isEmpty else { return nil }

        guard let nameIndex = zone.indices.first(where: { i in
            (i != addressLine && isNameCandidate(zone[i])) || namePart(zone[i]) != nil
        }) else { return nil }
        var name = namePart(zone[nameIndex]) ?? firstColumn(zone[nameIndex])
        if nameIndex + 1 < zone.count, nameIndex + 1 != addressLine, isNameCandidate(zone[nameIndex + 1]) {
            let next = firstColumn(zone[nameIndex + 1])
            let (a, aHasForm) = withoutLegalForm(name), (b, bHasForm) = withoutLegalForm(next)
            if !a.isEmpty, a == b, aHasForm, !bHasForm { name = next }
        }
        guard !name.isEmpty else { return nil }
        return InvoiceHeader(name: name, address: addressValue, phone: phoneValue)
    }

    // MARK: - Aides

    private static func columns(_ line: String) -> [String] {
        line.components(separatedBy: TextLayout.columnSeparator)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private static func firstColumn(_ line: String) -> String { columns(line).first ?? "" }

    /// La ligne coupée avant « Tél. » / « Fax ».
    private static func withoutPhone(_ s: String) -> String {
        guard let m = s.firstMatch(of: phoneLabel) else { return s }
        return String(s[..<m.range.lowerBound])
    }

    private static func cleaned(_ s: String) -> String {
        s.trimmingCharacters(in: CharacterSet(charactersIn: " -–,;").union(.whitespaces))
    }

    /// Colonne avec un code postal suivi d'une ville ; « Garage - 12 rue … 59000 Lille » ne garde que l'adresse.
    private static func address(in line: String) -> String? {
        for column in columns(withoutPhone(line)) where column.firstMatch(of: postalCode) != nil {
            let folded = " " + MaintenanceOperation.fold(column) + " "
            if [" tva ", " btw ", " iban ", " client "].contains(where: folded.contains) { continue }
            let parts = column.components(separatedBy: " - ")
            if parts.count > 1, let first = parts.firstIndex(where: { $0.contains(where: \.isNumber) }) {
                return cleaned(parts[first...].joined(separator: " - "))
            }
            return cleaned(column)
        }
        return nil
    }

    /// Nom placé devant l'adresse sur la même ligne (« GARAGE DU NORD - 12 rue de la Paix 59000 Lille »).
    private static func namePart(_ line: String) -> String? {
        let first = firstColumn(line)
        let parts = first.components(separatedBy: " - ")
        guard parts.count > 1, !parts[0].contains(where: \.isNumber), address(in: line) != nil else { return nil }
        let name = cleaned(parts[0])
        return name.isEmpty ? nil : name
    }

    private static func isNameCandidate(_ line: String) -> Bool {
        let first = firstColumn(line)
        guard let c = first.first, !c.isNumber, first.contains(where: \.isLetter) else { return false }
        if address(in: line) != nil || line.firstMatch(of: phoneLabel) != nil { return false }
        let folded = " " + MaintenanceOperation.fold(first) + " "
        return !notNameWords.contains { folded.contains(" \($0) ") } && !first.contains("@")
    }

    /// Nom replié sans forme juridique, et si une forme juridique a été retirée.
    private static func withoutLegalForm(_ name: String) -> (String, Bool) {
        let words = MaintenanceOperation.fold(name).split(separator: " ").map(String.init)
        let kept = words.filter { !legalForms.contains($0) }
        return (kept.joined(separator: " "), kept.count != words.count)
    }
}
