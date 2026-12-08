import Foundation

/// Informations publiques déduites du VIN par vPIC (NHTSA). Partielles pour les voitures européennes.
struct VINInfo: Equatable {
    var make: String?
    var model: String?
    var modelYear: String?
    var manufacturer: String?
    var plantCountry: String?

    var isEmpty: Bool { make == nil && model == nil && modelYear == nil && manufacturer == nil && plantCountry == nil }

    static func parse(_ data: Data) throws -> VINInfo {
        struct Response: Decodable { let Results: [[String: String?]] }
        let row = try JSONDecoder().decode(Response.self, from: data).Results.first ?? [:]
        func clean(_ key: String) -> String? {
            guard let raw = row[key] ?? nil else { return nil }
            let v = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return (v.isEmpty || v == "0" || v.caseInsensitiveCompare("Not Applicable") == .orderedSame) ? nil : v
        }
        return VINInfo(make: clean("Make").map { BrandCatalog.displayName(for: $0) ?? TextCase.title($0) },
                       model: clean("Model").map(TextCase.title),
                       modelYear: clean("ModelYear"),
                       manufacturer: clean("Manufacturer"),
                       plantCountry: clean("PlantCountry").map(TextCase.title))
    }
}

extension VINInfo: DetectedValuesConvertible {
    var detectedValues: [DetectedValue] {
        var v: [DetectedValue] = []
        if let make { v.append(.init(label: "Marque", value: make)) }
        if let model { v.append(.init(label: "Modèle", value: model)) }
        if let modelYear { v.append(.init(label: "Année", value: modelYear)) }
        if let manufacturer { v.append(.init(label: "Constructeur", value: manufacturer)) }
        if let plantCountry { v.append(.init(label: "Pays de l'usine", value: plantCountry)) }
        return v
    }
}

/// Seul accès à Internet de l'app, et uniquement sur demande : envoie le VIN, rien d'autre.
enum VINDecoder {
    enum DecodeError: LocalizedError, Equatable {
        case invalid, offline, failed, noInformation
        var errorDescription: String? {
            switch self {
            case .invalid: "Ce numéro VIN n'est pas valide."
            case .offline: "Pas de connexion à Internet."
            case .failed: "Le service de décodage ne répond pas. Réessayez plus tard."
            case .noInformation: "Aucune information pour ce VIN."
            }
        }
    }

    static func url(for vin: String) -> URL {
        URL(string: "https://vpic.nhtsa.dot.gov/api/vehicles/DecodeVinValues/\(vin)?format=json")!
    }

    /// Session éphémère : ni cache, ni cookies, ni identifiants conservés.
    static let defaultSession = URLSession(configuration: .ephemeral)

    /// Lève `.invalid` sans aucune requête si le VIN n'a pas le bon format.
    static func decode(_ raw: String, session: URLSession = defaultSession) async throws -> VINInfo {
        guard VIN.isValid(raw) else { throw DecodeError.invalid }
        let vin = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let request = URLRequest(url: url(for: vin), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch let error as URLError where [.notConnectedToInternet, .networkConnectionLost, .cannotFindHost,
                                             .cannotConnectToHost, .dataNotAllowed, .timedOut].contains(error.code) {
            throw error.code == .timedOut ? DecodeError.failed : DecodeError.offline
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw DecodeError.failed
        }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw DecodeError.failed }
        guard let info = try? VINInfo.parse(data) else { throw DecodeError.failed }
        guard !info.isEmpty else { throw DecodeError.noInformation }
        return info
    }
}
