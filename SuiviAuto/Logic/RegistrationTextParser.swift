import Foundation

struct RegistrationExtraction: Equatable {
    var plate: String?
    var firstRegistration: Date?
    var brand: String?
    var model: String?
    var vin: String?
    var fuel: FuelType?
    var country: Country?

    var isEmpty: Bool {
        plate == nil && firstRegistration == nil && brand == nil && model == nil && vin == nil && fuel == nil
    }
}

extension RegistrationExtraction: DetectedValuesConvertible {
    var detectedValues: [DetectedValue] {
        var v: [DetectedValue] = []
        if let plate { v.append(.init(label: "Immatriculation", value: plate)) }
        if let country { v.append(.init(label: "Pays", value: country.label)) }
        if let firstRegistration { v.append(.init(label: "1re immatriculation", value: Fmt.date(firstRegistration))) }
        if let brand { v.append(.init(label: "Marque", value: brand)) }
        if let model { v.append(.init(label: "Modèle", value: model)) }
        if let vin { v.append(.init(label: "N° VIN", value: vin)) }
        if let fuel { v.append(.init(label: "Carburant", value: fuel.label)) }
        return v
    }
}

/// Lit le certificat d'immatriculation (France, Belgique) par ses rubriques européennes (A, B, D.1, D.3, E, P.3).
enum RegistrationTextParser {
    /// Rubriques reconnues comme telles (les autres codes servent à ne pas prendre leur valeur pour celle d'une autre).
    static let knownCodes: Set<String> = [
        "A", "B", "C.1", "C.3", "C.4", "C.4.1", "D.1", "D.2", "D.2.1", "D.3", "E", "F.1", "F.2", "F.3", "G", "G.1",
        "H", "I", "I.1", "J", "J.1", "J.2", "J.3", "K", "P.1", "P.2", "P.3", "P.6", "Q", "S.1", "S.2",
        "U.1", "U.2", "V.7", "V.9", "X.1", "Y.1", "Y.2", "Y.3", "Y.4", "Y.5", "Y.6", "Z.1",
    ]
    /// Segment de colonne qui commence par un code : « D.1 RENAULT », « (E) VF1… », « P.3: GO », « A ».
    private static let codeSegment = try! Regex(#"^\(?([A-Z](?:\.\d{1,2}){0,3})\)?(?![\p{L}\p{N}.])\s*[:.]?\s*(.*)$"#)

    static func parse(_ text: String, calendar: Calendar = .current) -> RegistrationExtraction {
        let fields = rubrics(in: text)
        var e = RegistrationExtraction()
        if let a = fields["A"] { e.plate = Plate.detect(in: a).first?.plate ?? Plate.normalize(a)?.plate }
        if e.plate == nil { e.plate = Plate.detect(in: text).first?.plate }
        if let b = fields["B"] { e.firstRegistration = InvoiceTextParser.allDates(in: b, calendar: calendar).first }
        if let d1 = fields["D.1"], !d1.isEmpty { e.brand = BrandCatalog.displayName(for: d1) ?? TextCase.title(d1) }
        if let d3 = fields["D.3"], !d3.isEmpty { e.model = TextCase.title(d3) }
        e.vin = fields["E"].flatMap(VIN.corrected) ?? VIN.find(in: text)
        e.fuel = fuel(from: fields["P.3"])
        e.country = country(in: text, plate: e.plate)
        return e
    }

    /// Valeur de chaque rubrique : la suite du segment, sinon le premier segment sans code de la ligne suivante.
    static func rubrics(in text: String) -> [String: String] {
        var fields: [String: String] = [:]
        var waiting: [String] = []
        for line in text.components(separatedBy: .newlines) {
            var waitingNext: [String] = []
            let segments = line.components(separatedBy: TextLayout.columnSeparator)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            for segment in segments {
                if let m = segment.uppercased().wholeMatch(of: codeSegment),
                   let code = m.output[1].substring.map(String.init), knownCodes.contains(code) {
                    let value = String(segment.dropFirst(segment.count - (m.output[2].substring?.count ?? 0)))
                        .trimmingCharacters(in: .whitespaces)
                    if value.isEmpty { waitingNext.append(code) }
                    else if fields[code] == nil { fields[code] = value }
                } else if !waiting.isEmpty {
                    let code = waiting.removeFirst()
                    if fields[code] == nil { fields[code] = segment }
                }
            }
            waiting = waitingNext
        }
        return fields
    }

    static func fuel(from raw: String?) -> FuelType? {
        guard let raw, let token = MaintenanceOperation.fold(raw).split(separator: " ").first else { return nil }
        switch token {
        case "es", "essence", "benzine": return .essence
        case "go", "diesel", "gazole": return .diesel
        case "eh", "ee", "gh", "gl", "hybride", "hybrid": return .hybride
        case "el", "electricite", "elektriciteit", "electrique": return .electrique
        case "gp", "gpl", "lpg", "eg": return .gpl
        default: return nil
        }
    }

    private static func country(in text: String, plate: String?) -> Country? {
        let folded = MaintenanceOperation.fold(text)
        if folded.contains("royaume de belgique") || folded.contains("koninkrijk belgie") { return .be }
        if folded.contains("republique francaise") { return .fr }
        return plate.flatMap { Plate.normalize($0)?.country }
    }
}
