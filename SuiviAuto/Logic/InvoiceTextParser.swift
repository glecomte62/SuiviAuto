import Foundation

struct InvoiceExtraction: Equatable {
    var date: Date?
    var amountCents: Int?
    var mileage: Int?
    var operations: [MaintenanceOperation] = []
    /// Détail (2.1) : lignes du tableau, titre de section, totaux HT et TVA, numéros, garage de l'en-tête.
    var lines: [ParsedInvoiceLine] = []
    var sectionTitle: String?
    var amountHTCents: Int?
    var vatCents: Int?
    var invoiceNumber: String?
    var repairOrderNumber: String?
    var garage: InvoiceHeader?
    /// Contrôle de somme : les lignes ne correspondent pas au total HT.
    var linesWarning: String?

    var isEmpty: Bool {
        date == nil && amountCents == nil && mileage == nil && operations.isEmpty && lines.isEmpty && amountHTCents == nil
    }
}

/// Extrait date, montant TTC, kilométrage et opérations d'un texte de facture ou de devis.
enum InvoiceTextParser {
    private static let thousands = "[ \u{00A0}\u{202F}.]"
    private static let numericDate = try! Regex(#"(?:^|\D)(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{4}|\d{2})(?!\d)"#)
    private static let textDate = try! Regex(#"(?:^|\D)(\d{1,2})(?:er)?\s+(janvier|janv|jan|fevrier|fevr|fev|mars|mar|avril|avr|mai|juin|juillet|juil|aout|septembre|sept|sep|octobre|oct|novembre|nov|decembre|dec)\.?\s+(\d{4})"#)
    /// Mois abrégés ou complets, reconnus par leur début.
    private static let monthPrefixes = ["jan", "fev", "mar", "avr", "mai", "juin", "juil", "aou", "sep", "oct", "nov", "dec"]
    /// Mots qui annoncent une autre date que celle de la facture (mise en circulation, échéance, validité, téléphone).
    private static let otherDateWords = try! Regex(#"circulation|\bmec\b|immatric|echeance|valable|validite|jusqu|\btel\b|telephone|portable|\bfax\b|mobile|geldig|inschrijving|ingebruikname|vervaldatum"#)
        .wordBoundaryKind(.simple)
    private static let invoiceDateMarker = try! Regex(#"date|facture|devis|, le "#)

    private static let money = try! Regex(#"(?:^|[^\d,.\-−])([\-−]?)(\d{1,3}(?:"# + thousands + #"\d{3})*|\d+)[,.](\d{2})(?!\d)"#)
    private static let moneyWithoutCents = try! Regex(#"(?:^|[^\d,.\-−])([\-−]?)(\d{1,3}(?:"# + thousands + #"\d{3})*|\d+)\s*(?:€|eur\b)"#)

    private static let kmValue = #"(\d{1,3}(?:"# + thousands + #"\d{3})+|\d{3,7})(?![\d,])"#
    private static let kmLabel = #"(?:^|[^a-z0-9])(?:kilom\w*\.?|kms?(?:\s+(?:au\s+)?compteur|\s+entree|\s+releve)?|compteur)"#
    private static let kmAfterLabel = try! Regex(kmLabel + #"[^\d\n]{0,12}?"# + kmValue)
    private static let kmLabelAtLineEnd = try! Regex(kmLabel + #"[^\d]{0,12}$"#)
    private static let kmValueAtLineStart = try! Regex(#"^\s*"# + kmValue)
    private static let kmAfterNumber = try! Regex(#"(?:^|[^\d,.])"# + kmValue + #"\s*kms?\b"#)
    /// Lignes qui parlent d'un kilométrage futur ou théorique, pas du relevé du jour.
    private static let futureMileageWords = ["prochain", "tous les", "a faire", "garantie"]

    static func parse(_ text: String, calendar: Calendar = .current, now: Date = .now) -> InvoiceExtraction {
        let lines = text.components(separatedBy: .newlines)
        let folded = lines.map { MaintenanceOperation.foldCaseAndAccents($0) }
        let table = InvoiceLineParser.parse(text)
        let amount = findAmount(folded)
        let ht = findAmountHT(folded)
        var vat = findVAT(folded)
        if vat == nil, let amount, let ht, amount > ht { vat = amount - ht }
        // Le texte entier contient déjà le titre de section ; l'ajout explicite garde la règle si la lecture change.
        let operations = MaintenanceOperation.detect(in: text + "\n" + (table.sectionTitle ?? ""))
        return InvoiceExtraction(date: findDate(folded, calendar: calendar, now: now),
                                 amountCents: amount,
                                 mileage: findMileage(folded),
                                 operations: operations,
                                 lines: table.lines,
                                 sectionTitle: table.sectionTitle,
                                 amountHTCents: ht,
                                 vatCents: vat,
                                 invoiceNumber: findInvoiceNumber(lines),
                                 repairOrderNumber: findRepairOrderNumber(lines),
                                 garage: InvoiceHeaderParser.parse(text),
                                 linesWarning: InvoiceLineParser.warning(lines: table.lines, amountHTCents: ht))
    }

    // MARK: - HT, TVA, numéros

    private static func labelRegex(_ labels: [String]) -> Regex<AnyRegexOutput> {
        let alternatives = labels.map { $0.split(separator: " ").joined(separator: #"[\s.]+"#) }.joined(separator: "|")
        return try! Regex(#"(?:^|[^a-z0-9])(?:"# + alternatives + #")(?![a-z])"#)
    }

    /// Libellés du total hors taxes, du plus sûr au moins sûr.
    private static let htLabelGroups = [
        labelRegex(["total ht", "total htva", "total hors taxes?", "totaal excl", "totaal exclusief", "total h t"]),
        labelRegex(["montant ht", "montant htva", "net ht", "sous total ht", "base ht"]),
    ]

    /// Montant HT : premier montant après le libellé, sur la même ligne (le plus grand si plusieurs lignes).
    private static func findAmountHT(_ lines: [String]) -> Int? {
        for regex in htLabelGroups {
            let found = lines.compactMap { line -> Int? in
                guard let m = line.matches(of: regex).last else { return nil }
                return amounts(in: String(line[m.range.upperBound...])).first
            }
            if let best = found.max() { return best }
        }
        return nil
    }

    private static let vatLabel = try! Regex(#"(?:^|[^a-z0-9])(?:tva|btw)(?![a-z])([^a-z]*)"#)
    private static let vatQualifier = try! Regex(#"(?:excl|incl|exclusief|inclusief|hors|compris)\.?\s*$"#)
    private static let moneyOrRate = try! Regex(#"(?:^|[^\d,.\-−])(\d{1,3}(?:"# + thousands + #"\d{3})*|\d+)[,.](\d{2})(?!\d)(\s*%)?"#)

    /// TVA : dernier montant qui suit « tva / btw » sans autre mot entre les deux, hors taux (« 21,00 % ») ;
    /// jamais un numéro de TVA (« TVA BE 0123… ») ni « excl. btw / hors TVA ».
    private static func findVAT(_ lines: [String]) -> Int? {
        for line in lines {
            for m in line.matches(of: vatLabel) {
                if line[..<m.range.lowerBound].firstMatch(of: vatQualifier) != nil { continue }
                guard let segment = m.output[1].substring else { continue }
                let values = segment.matches(of: moneyOrRate).compactMap { v -> Int? in
                    guard v.output[3].substring == nil || v.output[3].substring!.isEmpty,
                          let euros = Int((v.output[1].substring ?? "").filter(\.isNumber)),
                          let cents = Int(v.output[2].substring ?? "") else { return nil }
                    return euros * 100 + cents
                }
                if let last = values.last { return last }
            }
        }
        return nil
    }

    private static let numberToken = #"([a-z0-9][a-z0-9\-/.]*[a-z0-9]|[0-9])"#
    private static let labelledInvoiceNumbers = [
        try! Regex(#"(?:^|[^a-z])(?:facture|factuur|fact)\.?\s*(?:n\s*[°º]|no(?![a-z])\.?|nr(?![a-z])\.?|num[ée]ro|num\.|#)\s*[:.]?\s*"#
                   + numberToken).ignoresCase(),
        try! Regex(#"(?:^|[^a-z])(?:n\s*[°º]|no\.?|nr\.?|num[ée]ro)\s*(?:de\s+)?(?:facture|factuur|fact)\.?\s*[:.]?\s*"#
                   + numberToken).ignoresCase(),
    ]
    private static let repairOrderNumbers = [
        try! Regex(#"(?:^|[^a-z])(?:ordre\s+de\s+r[ée]paration|o\.?r\.?)\s*(?:n\s*[°º]|no(?![a-z])\.?|nr(?![a-z])\.?)\s*[:.]?\s*"#
                   + numberToken).ignoresCase(),
        try! Regex(#"(?:^|[^a-z])ordre\s+de\s+r[ée]paration\s*[:.]?\s*"# + numberToken).ignoresCase(),
    ]
    private static let loneInvoiceNumber = try! Regex(#"^\s*(\d{5,12})\s*$"#)
    private static let dateLike = try! Regex(#"^\d{1,2}[/.\-]\d{1,2}[/.\-]\d{2,4}$"#)

    private static func labelled(_ regexes: [Regex<AnyRegexOutput>], in lines: [String]) -> String? {
        for regex in regexes {
            for line in lines {
                for m in line.matches(of: regex) {
                    guard let raw = m.output[1].substring else { continue }
                    let value = String(raw)
                    if value.contains(where: \.isNumber), value.firstMatch(of: dateLike) == nil { return value }
                }
            }
        }
        return nil
    }

    /// « Facture n° … », « N° fact. … », « Factuur nr … » ; sinon un nombre de 5 à 12 chiffres seul sur la ligne
    /// qui suit « FACTURE … ». Jamais le n° client, le n° de TVA ni l'IBAN (non annoncés par « facture »).
    private static func findInvoiceNumber(_ lines: [String]) -> String? {
        if let found = labelled(labelledInvoiceNumbers, in: lines) { return found }
        for (i, line) in lines.enumerated().dropLast() {
            let folded = " " + MaintenanceOperation.fold(line) + " "
            guard folded.contains(" facture ") || folded.contains(" factuur ") else { continue }
            if let m = lines[i + 1].firstMatch(of: loneInvoiceNumber), let value = m.output[1].substring { return String(value) }
        }
        return nil
    }

    /// « OR N° … », « Ordre de réparation n° … ».
    private static func findRepairOrderNumber(_ lines: [String]) -> String? {
        labelled(repairOrderNumbers, in: lines)
    }

    // MARK: - Date

    /// Première date de facture : d'abord sur une ligne qui l'annonce (date, facture, devis, « Lille, le »),
    /// sinon la première trouvée ; jamais une date de mise en circulation, d'échéance, de validité ou un téléphone,
    /// ni une date à plus d'un an dans le futur.
    private static func findDate(_ lines: [String], calendar: Calendar, now: Date) -> Date? {
        let limit = calendar.date(byAdding: .year, value: 1, to: now) ?? now
        var preferred: [Date] = [], others: [Date] = []
        for line in lines {
            var previousEnd = line.startIndex
            for found in dates(in: line, calendar: calendar, now: now) {
                var context = line[previousEnd..<found.range.lowerBound]
                previousEnd = max(previousEnd, found.range.upperBound)
                if let marker = context.matches(of: invoiceDateMarker).last { context = context[marker.range.upperBound...] }
                guard let date = found.date, date <= limit, context.firstMatch(of: otherDateWords) == nil else { continue }
                if line[..<found.range.lowerBound].firstMatch(of: invoiceDateMarker) != nil {
                    preferred.append(date)
                } else {
                    others.append(date)
                }
            }
        }
        return preferred.first ?? others.first
    }

    /// Toutes les dates valides d'une ligne (texte brut), dans l'ordre. Sans filtre de contexte ni de date limite.
    static func allDates(in line: String, calendar: Calendar = .current, now: Date = .now) -> [Date] {
        dates(in: MaintenanceOperation.foldCaseAndAccents(line), calendar: calendar, now: now).compactMap(\.date)
    }

    /// Dates d'une ligne dans l'ordre où elles apparaissent (`date` nil si la date est invalide).
    private static func dates(in line: String, calendar: Calendar, now: Date) -> [(range: Range<String.Index>, date: Date?)] {
        let currentShortYear = calendar.component(.year, from: now) % 100
        var result: [(range: Range<String.Index>, date: Date?)] = []
        for m in line.matches(of: numericDate) {
            guard let start = m.output[1].range?.lowerBound,
                  let d = Int(m.output[1].substring ?? ""), let mo = Int(m.output[2].substring ?? ""),
                  var y = Int(m.output[3].substring ?? "") else { continue }
            if y < 100 { y += y > currentShortYear + 1 ? 1900 : 2000 }
            result.append((start..<m.range.upperBound, validDate(y, mo, d, calendar)))
        }
        for m in line.matches(of: textDate) {
            guard let start = m.output[1].range?.lowerBound,
                  let d = Int(m.output[1].substring ?? ""), let name = m.output[2].substring,
                  let mo = monthPrefixes.firstIndex(where: { name.hasPrefix($0) }),
                  let y = Int(m.output[3].substring ?? "") else { continue }
            result.append((start..<m.range.upperBound, validDate(y, mo + 1, d, calendar)))
        }
        return result.sorted { $0.range.lowerBound < $1.range.lowerBound }
    }

    private static func validDate(_ y: Int, _ m: Int, _ d: Int, _ calendar: Calendar) -> Date? {
        guard (1990...2100).contains(y), (1...12).contains(m), (1...31).contains(d) else { return nil }
        let comps = DateComponents(year: y, month: m, day: d)
        guard let date = calendar.date(from: comps) else { return nil }
        let back = calendar.dateComponents([.year, .month, .day], from: date)
        return (back.year == y && back.month == m && back.day == d) ? date : nil
    }

    // MARK: - Montant

    /// Libellés du montant toutes taxes comprises (France, Belgique, néerlandais), du plus sûr au moins sûr.
    private static let totalLabelGroups: [[String]] = [
        ["ttc", "tvac", "tva comprise", "tva incluse", "incl btw", "btw inbegrepen"],
        ["net a payer", "a payer", "te betalen"],
    ]
    private static let excludedTotalWords = ["ht", "htva", "hors taxe", "hors tva", "excl", "exclusief"]

    private static func findAmount(_ lines: [String]) -> Int? {
        // Mots séparés par une seule espace, ponctuation retirée, pour comparer les libellés.
        let words = lines.map { " " + $0.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: " ") + " " }
        func has(_ index: Int, _ label: String) -> Bool { words[index].contains(" \(label) ") }

        /// Montants des lignes portant un libellé ; un libellé seul sur sa ligne prend les montants des lignes voisines
        /// (libellé et montant séparés par la lecture du scan).
        func labelledAmounts(where matches: (Int) -> Bool) -> [Int] {
            lines.indices.filter(matches).flatMap { index -> [Int] in
                let own = amounts(in: lines[index])
                if !own.isEmpty { return own }
                return [index - 1, index + 1].filter(lines.indices.contains).flatMap { amounts(in: lines[$0]) }
            }
        }

        for group in totalLabelGroups {
            if let best = labelledAmounts(where: { i in group.contains { has(i, $0) } }).max() { return best }
        }
        let total = labelledAmounts(where: { i in
            (has(i, "total") || has(i, "totaal")) && !excludedTotalWords.contains { has(i, $0) }
        })
        return total.max()
    }

    /// Montants positifs d'une ligne, en centimes (« 189,90 », « 1 250,00 », « 190 € ») ; les avoirs (« -50,00 ») sont ignorés.
    private static func amounts(in line: String) -> [Int] {
        let withCents = line.matches(of: money).compactMap { m -> Int? in
            guard m.output[1].substring?.isEmpty ?? true,
                  let whole = m.output[2].substring, let cents = m.output[3].substring else { return nil }
            let digits = whole.filter(\.isNumber)
            guard digits.count <= 9, let euros = Int(digits), let c = Int(cents) else { return nil }
            return euros * 100 + c
        }
        let withoutCents = line.matches(of: moneyWithoutCents).compactMap { m -> Int? in
            guard m.output[1].substring?.isEmpty ?? true, let whole = m.output[2].substring else { return nil }
            let digits = whole.filter(\.isNumber)
            guard digits.count <= 9, let euros = Int(digits) else { return nil }
            return euros * 100
        }
        return withCents + withoutCents
    }

    // MARK: - Kilométrage

    /// Kilométrage relevé : d'abord après un libellé (« Kilométrage : », « Km entrée », « Compteur »…, éventuellement
    /// au début de la ligne suivante), sinon un nombre suivi de « km ». Les lignes « prochaine vidange à 60 000 km »,
    /// « tous les », « à faire », « garantie » sont ignorées.
    private static func findMileage(_ lines: [String]) -> Int? {
        func value(_ raw: Substring?) -> Int? {
            guard let raw, let v = Int(raw.filter(\.isNumber)), (100...2_000_000).contains(v) else { return nil }
            return v
        }
        let usable = lines.map { line in !futureMileageWords.contains { line.contains($0) } }
        for (index, line) in lines.enumerated() where usable[index] {
            for m in line.matches(of: kmAfterLabel) {
                if let v = value(m.output[1].substring) { return v }
            }
            if line.firstMatch(of: kmLabelAtLineEnd) != nil, index + 1 < lines.count, usable[index + 1],
               let m = lines[index + 1].firstMatch(of: kmValueAtLineStart), let v = value(m.output[1].substring) {
                return v
            }
        }
        for (index, line) in lines.enumerated() where usable[index] {
            for m in line.matches(of: kmAfterNumber) {
                if let v = value(m.output[1].substring) { return v }
            }
        }
        return nil
    }
}
