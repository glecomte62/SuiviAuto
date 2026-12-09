import Foundation

struct CTReportExtraction: Equatable {
    /// Date du contrôle, kilométrage, montant (règles des factures ; aucune opération).
    var invoice = InvoiceExtraction()
    var result: CTResult?
    var validUntil: Date?
    var center: String?
    var plate: String?
    var vin: String?

    var isEmpty: Bool { invoice.isEmpty && result == nil && validUntil == nil && center == nil }
}

extension CTReportExtraction: DetectedValuesConvertible {
    var detectedValues: [DetectedValue] {
        var v = invoice.detectedValues
        if let result { v.append(.init(label: "Résultat", value: result.label)) }
        if let validUntil { v.append(.init(label: "Valable jusqu'au", value: Fmt.date(validUntil))) }
        if let center { v.append(.init(label: "Centre", value: center)) }
        return v
    }
}

/// Lit un procès-verbal de contrôle technique (France) ou un certificat de visite (Belgique).
enum CTReportTextParser {
    private static let resultMarkers = ["resultat", "conclusion", "decision", "resultaat"]
    private static let validityMarkers = ["valable jusqu", "validite", "geldig tot", "date limite", "prochain controle",
                                          "a representer avant"]
    /// « Date limite de paiement » n'est pas une fin de validité.
    private static let paymentDeadline = try! Regex(#"date limite (?:de )?(?:paiement|reglement)"#)
    /// Réseaux et organismes de contrôle (forme `fold`).
    static let networks = ["dekra", "autosur", "securitest", "autovision", "norisko", "verif auto", "verifauto",
                                   "autosecurite", "aibv", "sbat", "autocontrole", "autoveiligheid", "goca",
                                   "bureau veritas", "applus", "centre de controle", "controle technique automobile"]

    static func parse(_ text: String, calendar: Calendar = .current, now: Date = .now) -> CTReportExtraction {
        var invoice = InvoiceTextParser.parse(text, calendar: calendar, now: now)
        invoice.operations = []
        // Un PV n'a ni tableau de lignes ni garage (le centre est lu à part).
        invoice.lines = []; invoice.sectionTitle = nil; invoice.linesWarning = nil; invoice.garage = nil
        let lines = text.components(separatedBy: .newlines)
        let folded = lines.map(MaintenanceOperation.fold)
        return CTReportExtraction(invoice: invoice,
                                  result: result(lines),
                                  validUntil: validUntil(lines, folded, calendar: calendar, now: now),
                                  center: center(lines, folded),
                                  plate: Plate.detect(in: text).first?.plate,
                                  vin: VIN.find(in: text))
    }

    /// Le résultat n'est lu que sur les lignes qui l'annoncent (les légendes « défaillances critiques : 0 » ne comptent pas),
    /// et seulement dans la colonne du marqueur, à partir de lui (« Résultat : FAVORABLE   Date limite de contre-visite »).
    private static func result(_ lines: [String]) -> CTResult? {
        var parts: [String] = []
        for line in lines {
            let columns = line.components(separatedBy: TextLayout.columnSeparator).map(MaintenanceOperation.fold)
            for (i, column) in columns.enumerated() {
                guard let r = resultMarkers.compactMap({ column.range(of: $0) }).min(by: { $0.lowerBound < $1.lowerBound })
                else { continue }
                var part = String(column[r.lowerBound...])
                // « Résultat du contrôle   Favorable » : la valeur est dans la colonne suivante.
                if verdict(" \(part) ") == nil, i + 1 < columns.count { part += " " + columns[i + 1] }
                parts.append(part)
            }
        }
        guard !parts.isEmpty else { return nil }
        return verdict(" " + parts.joined(separator: " ") + " ")
    }

    private static func verdict(_ t: String) -> CTResult? {
        func has(_ word: String) -> Bool { t.contains(" \(word)") }
        if has("interdit") || has("verboden") || has("code 1 ") || (has("defavorable") && has("critique")) { return .critique }
        if has("defavorable") || has("contre visite") || has("revisite") || has("herkeuring") || has("rouge")
            || has("rood") || has("code 2 ") { return .defavorable }
        if has("favorable") || has("vert") || has("groen") || has("goedgekeurd") { return .favorable }
        return nil
    }

    /// Date la plus lointaine d'une ligne de validité (ou de la ligne suivante si elle n'en porte pas).
    private static func validUntil(_ lines: [String], _ folded: [String], calendar: Calendar, now: Date) -> Date? {
        for (i, line) in folded.enumerated()
        where validityMarkers.contains(where: { line.replacing(paymentDeadline, with: "").contains($0) }) {
            var dates = InvoiceTextParser.allDates(in: lines[i], calendar: calendar, now: now)
            if dates.isEmpty, i + 1 < lines.count { dates = InvoiceTextParser.allDates(in: lines[i + 1], calendar: calendar, now: now) }
            if let last = dates.max() { return last }
        }
        return nil
    }

    private static func center(_ lines: [String], _ folded: [String]) -> String? {
        for (i, line) in folded.enumerated()
        where networks.contains(where: { (" " + line + " ").contains(" \($0) ") }) && !line.contains("proces verbal") {
            let first = lines[i].components(separatedBy: TextLayout.columnSeparator).first ?? lines[i]
            let name = first.trimmingCharacters(in: .whitespaces)
            return name.isEmpty ? nil : String(name.prefix(60))
        }
        return nil
    }
}
