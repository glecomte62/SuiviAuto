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
    private static let periodMarkers = ["valable", "validite", "periode", "geldig", "jusqu", "du ", "van "]
    private static let insurerLabels = try! Regex(#"(?i)^\s*(?:assureur|compagnie|soci[ée]t[ée] d'assurances?|verzekeraar|maatschappij)\s*:\s*(.+)$"#)
    private static let contractPattern = try! Regex(#"(?i)(?:contrat|police|polis)\s*(?:d'assurance\s*)?(?:n°|no\.?|n\.|num[ée]ro|nr\.?|nummer)?\s*[:.]?\s*([A-Z0-9][A-Z0-9/.\-]{2,}[A-Z0-9])"#)

    static func parse(_ text: String, calendar: Calendar = .current, now: Date = .now) -> InsuranceExtraction {
        let lines = text.components(separatedBy: .newlines)
        var e = InsuranceExtraction()
        e.insurer = InsurerCatalog.shared.entry(foundIn: text)?.name ?? labelledInsurer(lines)
        (e.startDate, e.endDate) = period(lines, calendar: calendar, now: now)
        e.contract = contract(lines)
        e.plate = Plate.detect(in: text).first?.plate
        e.vin = VIN.find(in: text)
        return e
    }

    private static func labelledInsurer(_ lines: [String]) -> String? {
        for line in lines {
            guard let m = line.firstMatch(of: insurerLabels), let raw = m.output[1].substring else { continue }
            let name = (String(raw).components(separatedBy: TextLayout.columnSeparator).first ?? "")
                .trimmingCharacters(in: .whitespaces)
            if !name.isEmpty { return String(name.prefix(60)) }
        }
        return nil
    }

    /// Première ligne de période : deux dates → début et fin ; une seule → fin.
    private static func period(_ lines: [String], calendar: Calendar, now: Date) -> (Date?, Date?) {
        for (i, line) in lines.enumerated() {
            let folded = " " + MaintenanceOperation.fold(line) + " "
            guard periodMarkers.contains(where: { folded.contains($0) }) else { continue }
            var dates = InvoiceTextParser.allDates(in: line, calendar: calendar, now: now)
            if dates.isEmpty, i + 1 < lines.count { dates = InvoiceTextParser.allDates(in: lines[i + 1], calendar: calendar, now: now) }
            if dates.count >= 2 { return (dates.min(), dates.max()) }
            if let only = dates.first { return (nil, only) }
        }
        return (nil, nil)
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
