import Foundation

/// Lecture des pleins écrits par le Raccourci iPhone dans iCloud Drive.
///
/// Une ligne par plein, champs séparés par « ; » :
/// `voiture;date;km;quantité;prix unitaire;plein;énergie;station`
/// - voiture : nom, plaque ou VIN ; vide si une seule voiture ;
/// - date : ISO 8601 (« 2026-12-10T12:30:00+01:00 »), « 2026-12-10 », « 10/12/2026 » ou « 10/12/2026 12:30 » ;
/// - quantité et prix : virgule ou point ; prix facultatif ;
/// - plein : oui/non (facultatif, oui par défaut) ; énergie : carburant/recharge (facultatif) ; station facultative.
/// Une ligne JSON `{"voiture": …, "date": …, "km": …, "quantite": …, "prix": …, "plein": …}` est aussi acceptée.
enum FuelShortcutParser {
    struct Line: Equatable {
        /// Ligne brute normalisée : identifiant d'import (jamais importée deux fois).
        let key: String
        let car: String
        let date: Date
        let km: Int
        let quantity: Double
        let unitPrice: Double?
        let isFull: Bool
        let energy: FuelEnergy?
        let station: String
    }

    enum Failure: Error, Equatable {
        case badDate(String), badKm(String), badQuantity(String), badPrice(String), tooFewFields
    }

    struct Result {
        var lines: [Line] = []
        var failures: [(raw: String, failure: Failure)] = []
    }

    static func parse(_ text: String, timeZone: TimeZone = .current) -> Result {
        var result = Result()
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty, !line.hasPrefix("#") else { continue }
            switch parseLine(line, timeZone: timeZone) {
            case .success(let l): result.lines.append(l)
            case .failure(let f): result.failures.append((line, f))
            }
        }
        return result
    }

    static func parseLine(_ line: String, timeZone: TimeZone = .current) -> Swift.Result<Line, Failure> {
        let fields: [String]
        if line.hasPrefix("{"), let json = jsonFields(line) {
            fields = json
        } else {
            fields = line.components(separatedBy: ";").map { $0.trimmingCharacters(in: .whitespaces) }
        }
        guard fields.count >= 4 else { return .failure(.tooFewFields) }
        func field(_ i: Int) -> String { i < fields.count ? fields[i] : "" }

        guard let date = parseDate(field(1), timeZone: timeZone) else { return .failure(.badDate(field(1))) }
        guard let km = NumberInput.parseInt(field(2)) else { return .failure(.badKm(field(2))) }
        guard let quantity = NumberInput.parseDecimal(field(3)), quantity > 0 else { return .failure(.badQuantity(field(3))) }
        var price: Double?
        if !field(4).isEmpty {
            guard let p = NumberInput.parseDecimal(field(4).replacingOccurrences(of: "€", with: "")) else {
                return .failure(.badPrice(field(4)))
            }
            price = p
        }
        let full = MaintenanceOperation.fold(field(5))
        let energyText = MaintenanceOperation.fold(field(6))
        let energy: FuelEnergy? = energyText.isEmpty ? nil
            : (["recharge", "electricite", "electrique", "kwh"].contains(energyText) ? .electricite : .carburant)
        return .success(Line(key: line, car: field(0), date: date, km: km, quantity: quantity, unitPrice: price,
                             isFull: !["non", "no", "false", "0", "partiel"].contains(full),
                             energy: energy, station: field(7)))
    }

    /// Champs d'une ligne JSON, dans l'ordre du format « ; ».
    private static func jsonFields(_ line: String) -> [String]? {
        guard let data = line.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let folded = Dictionary(object.map { (MaintenanceOperation.fold($0.key).replacingOccurrences(of: " ", with: ""), $0.value) },
                                uniquingKeysWith: { a, _ in a })
        func value(_ keys: String...) -> String {
            for k in keys {
                switch folded[k] {
                case let s as String: return s
                case let n as NSNumber where CFGetTypeID(n) == CFBooleanGetTypeID(): return n.boolValue ? "oui" : "non"
                case let n as NSNumber: return n.stringValue
                default: continue
                }
            }
            return ""
        }
        return [value("voiture", "car"), value("date"), value("km", "kilometrage"), value("quantite", "litres", "kwh"),
                value("prix", "prixunitaire"), value("plein", "pleincomplet"), value("energie"), value("station")]
    }

    static func parseDate(_ text: String, timeZone: TimeZone) -> Date? {
        let t = text.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        for options: ISO8601DateFormatter.Options in [[.withInternetDateTime], [.withInternetDateTime, .withFractionalSeconds]] {
            iso.formatOptions = options
            if let d = iso.date(from: t) { return d }
        }
        let f = DateFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.timeZone = timeZone
        for format in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd", "dd/MM/yyyy HH:mm", "dd/MM/yyyy à HH:mm", "dd/MM/yyyy"] {
            f.dateFormat = format
            if let d = f.date(from: t) { return d }
        }
        return nil
    }

    /// Voiture désignée par son nom, sa plaque ou son VIN (sans casse, accents, espaces ni tirets).
    /// Vide : la seule voiture s'il n'y en a qu'une.
    static func matchCar<C>(_ text: String, in cars: [C], name: (C) -> String, plate: (C) -> String, vin: (C) -> String) -> C? {
        let k = LogoCatalog.key(text)
        guard !k.isEmpty else { return cars.count == 1 ? cars.first : nil }
        return cars.first { LogoCatalog.key(name($0)) == k }
            ?? cars.first { !plate($0).isEmpty && LogoCatalog.key(plate($0)) == k }
            ?? cars.first { !vin($0).isEmpty && LogoCatalog.key(vin($0)) == k }
    }
}
