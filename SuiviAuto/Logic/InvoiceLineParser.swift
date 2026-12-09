import Foundation

/// Une ligne lue dans le tableau d'une facture (avant enregistrement en `InvoiceLine`).
struct ParsedInvoiceLine: Equatable {
    var reference: String = ""
    var label: String
    /// Quantité ou temps facturé.
    var quantity: Double?
    var unitPriceCents: Int?
    var discountPercent: Double?
    /// Montant net HT de la ligne.
    var amountCents: Int?
    var category: InvoiceLineCategory
}

/// Résultat de la lecture du tableau : lignes et titre de section éventuel.
struct InvoiceTable: Equatable {
    var lines: [ParsedInvoiceLine] = []
    var sectionTitle: String?
}

/// Lit le tableau des lignes d'une facture (texte remis en lignes, colonnes séparées par `TextLayout.columnSeparator`).
///
/// Zone lue : de la ligne d'en-tête (désignation / description / libellé + montant / prix / qté) à la première ligne
/// de totaux. Règles :
/// - une ligne de nombres seuls avec au moins un montant positif (« 60,75 ») complète la ligne précédente ;
/// - une ligne faite d'un seul montant négatif à deux décimales (« -0,38 ») est une remise : ligne « Remise »,
///   catégorie `autre`, montant négatif ;
/// - une autre ligne de nombres seuls sans montant positif est ignorée : code TVA (« 3 ») ou référence déplacée par
///   la lecture du scan (« 0311 », qu'on ne sait pas rattacher sûrement : elle est ignorée) ;
/// - une ligne de texte sans nombre avant les articles est le titre de section ; après, elle est ignorée ;
/// - une ligne avec des nombres mais sans montant à deux décimales est ignorée.
enum InvoiceLineParser {
    private struct Number {
        var cents: Int
        var value: Double
        var decimals: Int
        var isPercent: Bool
    }

    private struct Row {
        var text: [String]
        var numbers: [Number]
        var isDiscount = false
    }

    // MARK: - Lecture

    static func parse(_ text: String) -> InvoiceTable {
        let lines = text.components(separatedBy: .newlines)
        guard let headerIndex = lines.firstIndex(where: isHeader) else { return InvoiceTable() }

        var rows: [Row] = []
        for line in lines[(headerIndex + 1)...] {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }
            let folded = MaintenanceOperation.fold(trimmed)
            if isEnd(folded) { break }
            if isHeaderVocabulary(folded) { continue }
            let (textColumns, numbers) = split(trimmed)
            if textColumns.isEmpty {
                // Montant négatif seul : remise (ou arrondi) de la facture.
                if numbers.count == 1, let n = numbers.first, n.cents < 0, n.decimals == 2, !n.isPercent {
                    rows.append(Row(text: ["Remise"], numbers: numbers, isDiscount: true))
                    continue
                }
                // Ligne de nombres seuls : suite de la ligne précédente si elle porte un montant positif.
                if numbers.contains(where: { $0.decimals == 2 && !$0.isPercent && $0.cents > 0 }), !rows.isEmpty {
                    rows[rows.count - 1].numbers += numbers
                }
                continue
            }
            rows.append(Row(text: textColumns, numbers: numbers))
        }

        var table = InvoiceTable()
        for row in rows {
            if row.numbers.isEmpty {
                if table.lines.isEmpty, table.sectionTitle == nil {
                    table.sectionTitle = row.text.joined(separator: " ")
                }
                continue
            }
            if row.isDiscount {
                table.lines.append(ParsedInvoiceLine(label: "Remise", amountCents: row.numbers[0].cents, category: .autre))
            } else if let line = interpret(row) {
                table.lines.append(line)
            }
        }
        return table
    }

    /// Avertissement si la somme des lignes s'écarte de plus de 0,05 € du total HT.
    static func warning(lines: [ParsedInvoiceLine], amountHTCents: Int?) -> String? {
        guard let amountHTCents, !lines.isEmpty else { return nil }
        let sum = lines.compactMap(\.amountCents).reduce(0, +)
        guard abs(sum - amountHTCents) > 5 else { return nil }
        return "Les lignes (\(Money.format(cents: sum))) ne correspondent pas au total HT (\(Money.format(cents: amountHTCents)))"
    }

    // MARK: - Catégorie

    private static let taxWords = ["bebat", "recupel", "eco participation", "ecoparticipation", "ecotaxe", "eco taxe",
                                   "contribution", "recyclage", "taxe"]
    private static let labourWords = ["main d oeuvre", "main d œuvre", "main oeuvre", "mo", "m o", "depose", "repose",
                                      "pose", "essai", "controle", "ctrl", "diagnostic", "reprog", "reprogrammation",
                                      "forfait", "temps", "heure", "heures", "montage", "demontage", "equilibrage"]

    static func category(for label: String) -> InvoiceLineCategory {
        let folded = " " + MaintenanceOperation.fold(label).replacingOccurrences(of: "œ", with: "oe") + " "
        if taxWords.contains(where: { folded.contains(" \($0) ") }) { return .taxe }
        if labourWords.contains(where: { folded.contains(" \($0) ") }) { return .mainOeuvre }
        return .piece
    }

    // MARK: - Zone du tableau

    private static let labelHeaders: Set<String> = ["designation", "description", "libelle", "article"]
    private static let valueHeaders: Set<String> = ["montant", "prix", "qte", "qtes", "quantite", "pu", "total"]

    private static func isHeader(_ line: String) -> Bool {
        let folded = MaintenanceOperation.fold(line)
        let words = Set(folded.split(separator: " ").map(String.init))
        return !words.isDisjoint(with: labelHeaders)
            && (!words.isDisjoint(with: valueHeaders) || (" " + folded + " ").contains(" p u "))
    }

    /// Mots des lignes d'en-tête de colonnes, parfois éclatées sur plusieurs lignes par la lecture du scan.
    private static let headerVocabulary: Set<String> = [
        "reference", "ref", "description", "designation", "libelle", "article", "prix", "brut", "unitaire", "qte", "qtes",
        "quantite", "qty", "temps", "rem", "remise", "montant", "net", "ht", "ttc", "tva", "code", "n", "no", "operation",
        "p", "u", "pu", "taux", "total",
    ]

    private static func isHeaderVocabulary(_ folded: String) -> Bool {
        let words = folded.split(separator: " ").map(String.init)
        return !words.isEmpty && words.allSatisfy(headerVocabulary.contains)
    }

    private static let endPrefixes = ["total", "sous total", "tva", "btw", "montant ht", "montant tva", "net a payer",
                                      "a payer", "totaal", "certifie", "code taux", "base ht", "te betalen"]

    private static func isEnd(_ folded: String) -> Bool {
        let padded = " " + folded + " "
        return endPrefixes.contains { padded.hasPrefix(" \($0) ") }
            || padded.contains(" total ht ") || padded.contains(" certifiee ")
    }

    // MARK: - Découpage d'une ligne

    private static let numberToken = try! Regex(#"^([\-−]?)(\d{1,3}(?:\.\d{3})+|\d+)(?:[,.](\d+))?(%?)$"#)
    private static let thousandsColumn = try! Regex(#"^\d{1,3}(?: \d{3})+[,.]\d{2}\s*€?$"#)
    private static let unitTokens: Set<String> = ["%", "€", "eur", "l", "h", "x", "u", "pc", "pcs"]

    /// Colonnes de texte (avant les nombres) et nombres de fin de ligne.
    private static func split(_ line: String) -> (text: [String], numbers: [Number]) {
        let columns = line.components(separatedBy: TextLayout.columnSeparator)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        func isNumeric(_ tokens: [Substring]) -> Bool {
            !tokens.isEmpty && tokens.allSatisfy { isNumberToken($0) || unitTokens.contains($0.lowercased()) }
                && tokens.contains { isNumberToken($0) }
        }
        var tailTokens: [Substring] = []
        var text = columns
        if columns.count > 1 {
            // Dernière colonne « 1 250,00 » : séparateur de milliers en espace (une quantité et un prix dans la même
            // colonne, « 2 100,00 », seraient lus comme 2 100,00 € : le contrôle de somme le signale).
            if let last = text.last, (try? thousandsColumn.wholeMatch(in: last)) != nil {
                tailTokens = [Substring(last.filter { !$0.isWhitespace && $0 != "€" })]
                text.removeLast()
            }
            while let last = text.last, isNumeric(tokens(last)) {
                tailTokens = tokens(last) + tailTokens
                text.removeLast()
            }
        } else if let only = columns.first {
            // Ligne sans séparateur de colonnes : nombres en fin de ligne.
            var words = tokens(only)
            while let last = words.last, isNumberToken(last) || unitTokens.contains(last.lowercased()) {
                tailTokens.insert(last, at: 0)
                words.removeLast()
            }
            if !tailTokens.contains(where: { isNumberToken($0) }) {
                tailTokens = []
                words = tokens(only)
            }
            text = words.isEmpty ? [] : [words.joined(separator: " ")]
        }
        return (text, numbers(from: tailTokens))
    }

    private static func tokens(_ s: String) -> [Substring] {
        s.split(whereSeparator: \.isWhitespace).map { token in
            var t = token
            if t.count > 1, t.hasSuffix("€") { t = t.dropLast() }
            return t
        }
    }

    private static func isNumberToken(_ token: Substring) -> Bool { (try? numberToken.wholeMatch(in: token)) != nil }

    private static func numbers(from tokens: [Substring]) -> [Number] {
        var result: [Number] = []
        for token in tokens {
            if token == "%" {
                if !result.isEmpty { result[result.count - 1].isPercent = true }
                continue
            }
            guard let m = try? numberToken.wholeMatch(in: token) else { continue }
            let negative = !(m.output[1].substring?.isEmpty ?? true)
            let whole = (m.output[2].substring ?? "").filter(\.isNumber)
            let fraction = String(m.output[3].substring ?? "")
            guard whole.count <= 9, let euros = Int(whole) else { continue }
            let value = Double(whole + "." + (fraction.isEmpty ? "0" : fraction)) ?? Double(euros)
            let centsPart = fraction.isEmpty ? 0 : Int((fraction + "00").prefix(2)) ?? 0
            let sign = negative ? -1 : 1
            result.append(Number(cents: sign * (euros * 100 + centsPart), value: Double(sign) * value,
                                 decimals: fraction.count, isPercent: !(m.output[4].substring?.isEmpty ?? true)))
        }
        return result
    }

    // MARK: - Interprétation

    private static func interpret(_ row: Row) -> ParsedInvoiceLine? {
        guard let amountIndex = row.numbers.lastIndex(where: { $0.decimals == 2 && !$0.isPercent }) else { return nil }
        var before = Array(row.numbers[..<amountIndex])
        var unitPrice: Int?
        if let i = before.firstIndex(where: { $0.decimals == 2 && !$0.isPercent }) {
            unitPrice = before[i].cents
            before.remove(at: i)
        }
        var discount = before.first(where: \.isPercent)?.value
        let others = before.filter { !$0.isPercent }
        let quantity = others.first?.value
        if discount == nil, others.count >= 2, (0...100).contains(others[1].value) { discount = others[1].value }

        let (reference, label) = referenceAndLabel(row.text)
        return ParsedInvoiceLine(reference: reference, label: label, quantity: quantity, unitPriceCents: unitPrice,
                                 discountPercent: discount, amountCents: row.numbers[amountIndex].cents,
                                 category: category(for: label))
    }

    private static let codeToken = try! Regex(#"^[A-Z0-9][A-Z0-9.\-/]*$"#)

    /// Référence : premier segment de type code (lettres capitales et chiffres, au moins un chiffre), y compris un
    /// groupe « 77 11 574 043 » ; le reste est le libellé.
    private static func referenceAndLabel(_ text: [String]) -> (String, String) {
        func isCode<S: StringProtocol>(_ s: S) -> Bool {
            let words = s.split(whereSeparator: \.isWhitespace)
            return !words.isEmpty && s.contains(where: \.isNumber)
                && words.allSatisfy { (try? codeToken.wholeMatch(in: String($0))) != nil }
        }
        if text.count > 1, isCode(text[0]) {
            return (text[0], text.dropFirst().joined(separator: " "))
        }
        let joined = text.joined(separator: " ")
        let words = joined.split(whereSeparator: \.isWhitespace)
        if text.count == 1, words.count > 1, words[0].count >= 3, isCode(words[0]) {
            return (String(words[0]), words.dropFirst().joined(separator: " "))
        }
        return ("", joined)
    }
}
