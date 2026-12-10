import Foundation

/// Client de l'API **non officielle** My Renault / My Dacia (Gigya + Kamereon), d'après la bibliothèque
/// open source hacf-fr/renault-api (clés relevées le 2026-12-10). Renault peut la modifier à tout moment :
/// chaque appel de données est facultatif et une erreur n'empêche pas d'afficher le reste.
struct MyRenaultClient {
    static let gigyaURL = URL(string: "https://accounts.eu1.gigya.com")!
    static let gigyaKey = "3_VgdkgtIRH3AdHvJm-cjV2ug2EFE0lxt0IJzMC4MFqZjFpn_GYFXVdNZ19L7wZX0N"
    static let kamereonURL = URL(string: "https://api-wired-prod-1-euw1.wrd-aws.com")!
    static let kamereonKey = "YjkKtHmGfaceeuExUDKGxrLZGGvtVS0J"

    enum ClientError: LocalizedError, Equatable {
        case invalidCredentials
        case gigya(Int, String)
        case http(Int)
        case unexpectedResponse(String)
        case noAccount

        var errorDescription: String? {
            switch self {
            case .invalidCredentials: "Identifiant ou mot de passe My Renault incorrect."
            case .gigya(let code, let message): "Connexion My Renault refusée (\(code)) : \(message)"
            case .http(let code): "Le service My Renault a répondu par une erreur \(code)."
            case .unexpectedResponse(let what): "Réponse My Renault inattendue (\(what)). L'API non officielle a peut-être changé."
            case .noAccount: "Aucun compte My Renault / My Dacia trouvé pour cet identifiant."
            }
        }
    }

    /// Session ouverte : jeton JWT valable 15 min et comptes Kamereon.
    struct Session {
        let jwt: String
        let accountIDs: [String]
    }

    struct Vehicle: Equatable, Identifiable {
        let accountID: String
        let vin: String
        let brand: String
        let model: String
        let plate: String
        var id: String { vin }
    }

    let session: URLSession
    let country: String

    init(country: String = "FR", session: URLSession = .shared) {
        self.country = country
        self.session = session
    }

    // MARK: - Connexion

    func login(email: String, password: String) async throws -> Session {
        let login = try await gigya("accounts.login", ["loginID": email, "password": password])
        guard let token = (login["sessionInfo"] as? [String: Any])?["cookieValue"] as? String else {
            throw ClientError.unexpectedResponse("jeton de connexion")
        }
        let info = try await gigya("accounts.getAccountInfo", ["login_token": token])
        guard let personID = (info["data"] as? [String: Any])?["personId"] as? String else {
            throw ClientError.unexpectedResponse("personId")
        }
        let jwtResponse = try await gigya("accounts.getJWT", ["login_token": token,
                                                              "fields": "data.personId,data.gigyaDataCenter",
                                                              "expiration": "900"])
        guard let jwt = jwtResponse["id_token"] as? String else { throw ClientError.unexpectedResponse("id_token") }

        let person = try await kamereon("commerce/v1/persons/\(personID)", jwt: jwt)
        let accounts = (person["accounts"] as? [[String: Any]]) ?? []
        let ids = Self.accountIDs(accounts)
        guard !ids.isEmpty else { throw ClientError.noAccount }
        return Session(jwt: jwt, accountIDs: ids)
    }

    /// Comptes My Renault / My Dacia actifs d'abord ; à défaut, tous les comptes.
    static func accountIDs(_ accounts: [[String: Any]]) -> [String] {
        let usable = accounts.filter { a in
            let type = (a["accountType"] as? String ?? "").uppercased()
            let status = (a["accountStatus"] as? String ?? "ACTIVE").uppercased()
            return (type == "MYRENAULT" || type == "MYDACIA") && status == "ACTIVE"
        }
        return (usable.isEmpty ? accounts : usable).compactMap { $0["accountId"] as? String }
    }

    func vehicles(_ session: Session) async throws -> [Vehicle] {
        var result: [Vehicle] = []
        for account in session.accountIDs {
            let json = try await kamereon("commerce/v1/accounts/\(account)/vehicles", jwt: session.jwt)
            result += Self.parseVehicles(json, accountID: account)
        }
        return result
    }

    static func parseVehicles(_ json: [String: Any], accountID: String) -> [Vehicle] {
        ((json["vehicleLinks"] as? [[String: Any]]) ?? []).compactMap { link in
            let details = link["vehicleDetails"] as? [String: Any] ?? [:]
            guard let vin = (link["vin"] as? String) ?? (details["vin"] as? String) else { return nil }
            func label(_ key: String) -> String { ((details[key] as? [String: Any])?["label"] as? String) ?? "" }
            return Vehicle(accountID: accountID, vin: vin, brand: label("brand"), model: label("model"),
                           plate: details["registrationNumber"] as? String ?? "")
        }
    }

    // MARK: - État du véhicule

    /// Interroge les points de l'API qui existent pour ce véhicule ; ceux qui échouent sont ignorés.
    func status(of vehicle: Vehicle, session: Session, now: Date = .now) async throws -> ConnectedStatus {
        let base = "commerce/v1/accounts/\(vehicle.accountID)/kamereon/kca/car-adapter"
        async let cockpit = try? kamereon("\(base)/v1/cars/\(vehicle.vin)/cockpit", jwt: session.jwt)
        async let battery = try? kamereon("\(base)/v2/cars/\(vehicle.vin)/battery-status", jwt: session.jwt)
        async let location = try? kamereon("\(base)/v1/cars/\(vehicle.vin)/location", jwt: session.jwt)
        let (c, b, l) = await (cockpit, battery, location)
        guard c != nil || b != nil || l != nil else { throw ClientError.unexpectedResponse("aucune donnée du véhicule") }
        return ConnectedStatus.parse(cockpit: c, battery: b, location: l, fetchedAt: now)
    }

    // MARK: - HTTP

    private func gigya(_ method: String, _ fields: [String: String]) async throws -> [String: Any] {
        var request = URLRequest(url: Self.gigyaURL.appendingPathComponent(method))
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.formBody(["ApiKey": Self.gigyaKey].merging(fields) { a, _ in a }).data(using: .utf8)
        let json = try await send(request)
        let code = json["errorCode"] as? Int ?? 0
        if code == 403042 { throw ClientError.invalidCredentials }
        if code > 0 {
            throw ClientError.gigya(code, (json["errorDetails"] as? String) ?? (json["errorMessage"] as? String) ?? "")
        }
        return json
    }

    private func kamereon(_ path: String, jwt: String) async throws -> [String: Any] {
        var components = URLComponents(url: Self.kamereonURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "country", value: country)]
        var request = URLRequest(url: components.url!)
        request.setValue("application/vnd.api+json", forHTTPHeaderField: "Content-type")
        request.setValue(Self.kamereonKey, forHTTPHeaderField: "apikey")
        request.setValue(jwt, forHTTPHeaderField: "x-gigya-id_token")
        return try await send(request)
    }

    private func send(_ request: URLRequest) async throws -> [String: Any] {
        var request = request
        request.timeoutInterval = 20
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw ClientError.http(http.statusCode)
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ClientError.unexpectedResponse("JSON")
        }
        return json
    }

    /// Corps « application/x-www-form-urlencoded » (mot de passe avec &, +, = … correctement échappé).
    static func formBody(_ fields: [String: String]) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return fields.sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")" }
            .joined(separator: "&")
    }
}

/// Dernier état connu d'une voiture connectée (enregistré avec la voiture, affiché même hors connexion).
struct ConnectedStatus: Codable, Equatable {
    var fetchedAt: Date
    var mileage: Int?
    var fuelAutonomyKm: Int?
    var fuelQuantityLiters: Double?
    var batteryLevel: Int?
    var batteryAutonomyKm: Int?
    var isPlugged: Bool?
    var isCharging: Bool?
    var batteryUpdatedAt: Date?
    var latitude: Double?
    var longitude: Double?
    var locationUpdatedAt: Date?

    static func parse(cockpit: [String: Any]?, battery: [String: Any]?, location: [String: Any]?,
                      fetchedAt: Date) -> ConnectedStatus {
        func attributes(_ json: [String: Any]?) -> [String: Any] {
            ((json?["data"] as? [String: Any])?["attributes"] as? [String: Any]) ?? [:]
        }
        func number(_ dict: [String: Any], _ key: String) -> Double? { (dict[key] as? NSNumber)?.doubleValue }
        func date(_ dict: [String: Any], _ key: String) -> Date? {
            guard let s = dict[key] as? String else { return nil }
            let f = ISO8601DateFormatter()
            if let d = f.date(from: s) { return d }
            f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            return f.date(from: s)
        }
        let c = attributes(cockpit), b = attributes(battery), l = attributes(location)
        var s = ConnectedStatus(fetchedAt: fetchedAt)
        s.mileage = number(c, "totalMileage").map { Int($0.rounded()) }
        s.fuelAutonomyKm = number(c, "fuelAutonomy").map { Int($0.rounded()) }
        s.fuelQuantityLiters = number(c, "fuelQuantity")
        s.batteryLevel = number(b, "batteryLevel").map { Int($0.rounded()) }
        s.batteryAutonomyKm = number(b, "batteryAutonomy").map { Int($0.rounded()) }
        // plugStatus : 0 débranché, 1 branché ; chargingStatus : 1.0 en charge.
        s.isPlugged = number(b, "plugStatus").map { $0 >= 1 }
        s.isCharging = number(b, "chargingStatus").map { $0 == 1 }
        s.batteryUpdatedAt = date(b, "timestamp")
        s.latitude = number(l, "gpsLatitude")
        s.longitude = number(l, "gpsLongitude")
        s.locationUpdatedAt = date(l, "lastUpdateTime")
        return s
    }

    /// Plan Apple centré sur la dernière position connue.
    var mapsURL: URL? {
        guard let latitude, let longitude else { return nil }
        return URL(string: "https://maps.apple.com/?ll=\(latitude),\(longitude)&q=Ma%20voiture")
    }
}
