import Foundation

struct InsuranceExtraction: Equatable {
    var insurer: String?
    var startDate: Date?
    var endDate: Date?
    var contract: String?
    var plate: String?
    var vin: String?

    var isEmpty: Bool { insurer == nil && endDate == nil && contract == nil }
}

extension InsuranceExtraction: DetectedValuesConvertible {
    var detectedValues: [DetectedValue] {
        var v: [DetectedValue] = []
        if let insurer { v.append(.init(label: "Assureur", value: insurer)) }
        if let startDate { v.append(.init(label: "Valable du", value: Fmt.date(startDate))) }
        if let endDate { v.append(.init(label: "Valable jusqu'au", value: Fmt.date(endDate))) }
        if let contract { v.append(.init(label: "Contrat", value: contract)) }
        return v
    }
}

/// Lit une attestation d'assurance (France) ou un certificat d'assurance / « carte verte » (Belgique).
enum InsuranceTextParser {
    /// Mots qui annoncent à coup sûr la période (début de mot, forme `fold`).
    private static let strongPeriodMarkers = ["valable", "validite", "periode", "jusqu", "geldig"]
    /// Mots entiers ambigus (« Date d'effet du contrat ») : la ligne ne compte que si elle porte deux dates.
    private static let weakPeriodMarkers = ["du", "van"]
    private static let insurerLabels = try! Regex(#"(?i)^\s*(?:assureur|compagnie|soci[ée]t[ée] d'assurances?|verzekeraar|maatschappij)\s*:\s*(.+)$"#)
    private static let contractPattern = try! Regex(#"(?i)(?:contrat|police|polis)\s*(?:d'assurance\s*)?(?:n°|no\.?|n\.|num[ée]ro|nr\.?|nummer)?\s*[:.]?\s*([A-Z0-9][A-Z0-9/.\-]{2,}[A-Z0-9])"#)

    static func parse(_ text: String, calendar: Calendar = .current, now: Date = .now) -> InsuranceExtraction {
        // Apostrophes typographiques (’ ‘ ʼ) → apostrophe droite, pour les expressions régulières.
        let text = text.replacingOccurrences(of: "[\u{2019}\u{2018}\u{02BC}]", with: "'", options: .regularExpression)
        let lines = text.components(separatedBy: .newlines)
        var e = InsuranceExtraction()
        e.insurer = labelledInsurer(lines) ?? InsurerCatalog.shared.entry(foundIn: text)?.name
        (e.startDate, e.endDate) = period(lines, calendar: calendar, now: now)
        e.contract = contract(lines)
        e.plate = Plate.detect(in: text).first?.plate
        e.vin = VIN.find(in: text)
        return e
    }

    /// Valeur d'une ligne « Assureur : … » : nom du catalogue s'il la reconnaît, sinon la valeur telle quelle.
    private static func labelledInsurer(_ lines: [String]) -> String? {
        for line in lines {
            guard let m = line.firstMatch(of: insurerLabels), let raw = m.output[1].substring else { continue }
            let name = (String(raw).components(separatedBy: TextLayout.columnSeparator).first ?? "")
                .trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { continue }
            let known = InsurerCatalog.shared.entry(for: name) ?? InsurerCatalog.shared.entry(foundIn: name, includingExactOnly: true)
            return known?.name ?? String(name.prefix(60))
        }
        return nil
    }

    /// Lignes qui annoncent la période (« valable », « période »… avant « du », « van ») : deux dates → début et fin ;
    /// une seule → fin. Une ligne « du »/« van » ne compte qu'avec deux dates.
    private static func period(_ lines: [String], calendar: Calendar, now: Date) -> (Date?, Date?) {
        let words = lines.map { " " + MaintenanceOperation.fold($0) + " " }
        func lineDates(_ line: String) -> [Date] {
            let found = InvoiceTextParser.allDates(in: line, calendar: calendar, now: now)
            return found.isEmpty ? spacedDates(in: line, calendar: calendar) : found
        }
        /// Dates de la ligne, sinon de la première ligne suivante qui contient un chiffre, en sautant les lignes
        /// sans chiffre (« DU AU », « Jour Mois Année » de la carte verte), au plus `lookAhead` lignes.
        func dates(at i: Int) -> [Date] {
            let found = lineDates(lines[i])
            guard found.isEmpty else { return found }
            for j in (i + 1)..<min(i + 1 + lookAhead, lines.count) where lines[j].contains(where: \.isNumber) {
                return lineDates(lines[j])
            }
            return []
        }
        for (i, w) in words.enumerated() where strongPeriodMarkers.contains(where: { w.contains(" \($0)") }) {
            let found = dates(at: i)
            if found.count >= 2 { return (found.min(), found.max()) }
            if let only = found.first { return (nil, only) }
        }
        for (i, w) in words.enumerated() where weakPeriodMarkers.contains(where: { w.contains(" \($0) ") }) {
            let found = dates(at: i)
            if found.count >= 2 { return (found.min(), found.max()) }
        }
        return (nil, nil)
    }

    /// Lignes suivantes examinées quand la ligne de période ne porte pas elle-même les dates.
    private static let lookAhead = 3
    /// Date en chiffres séparés par des espaces, jour mois année (`10 03 2026`, carte verte belge)
    /// ou année mois jour (`2026 03 10`, modèle international). Lu seulement sur les lignes de période.
    private static let spacedDate = try! Regex(#"(?:^|\D)(\d{4}|\d{1,2})\s+(\d{1,2})\s+(\d{4}|\d{1,2})(?!\d)"#)

    private static func spacedDates(in line: String, calendar: Calendar) -> [Date] {
        line.matches(of: spacedDate).compactMap { m in
            guard let a = m.output[1].substring, let b = Int(m.output[2].substring ?? ""),
                  let c = m.output[3].substring, let first = Int(a), let last = Int(c) else { return nil }
            let (y, d): (Int, Int)
            switch (a.count, c.count) {
            case (1...2, 4): (y, d) = (last, first)
            case (4, 1...2): (y, d) = (first, last)
            default: return nil
            }
            guard (1990...2100).contains(y), (1...12).contains(b), (1...31).contains(d),
                  let date = calendar.date(from: DateComponents(year: y, month: b, day: d)),
                  calendar.component(.day, from: date) == d else { return nil }
            return date
        }
    }

    /// Premier numéro de contrat contenant au moins un chiffre ; s'arrête au premier espace.
    private static func contract(_ lines: [String]) -> String? {
        for line in lines {
            for m in line.matches(of: contractPattern) {
                guard let raw = m.output[1].substring.map(String.init), raw.contains(where: \.isNumber) else { continue }
                return raw
            }
        }
        return nil
    }
}
