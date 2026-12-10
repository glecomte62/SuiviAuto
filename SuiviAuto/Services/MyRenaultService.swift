import Foundation
import SwiftData

/// Liaison entre une voiture et son compte My Renault / My Dacia.
enum MyRenaultService {
    static let keychainService = "SuiviAuto.MyRenault"
    static let readingSource = "myrenault"

    /// Marques servies par l'API Renault (Kamereon).
    static func supports(_ car: Car) -> Bool {
        let key = LogoCatalog.key(car.brand)
        return ["renault", "dacia", "alpine"].contains(key) || !car.connectedEmail.isEmpty
    }

    static func country(of car: Car) -> String { car.country == .be ? "BE" : "FR" }

    static func status(of car: Car) -> ConnectedStatus? {
        car.connectedStatusData.flatMap { try? JSONDecoder().decode(ConnectedStatus.self, from: $0) }
    }

    /// Enregistre l'état et ajoute un relevé km s'il dépasse le dernier connu. Renvoie le relevé ajouté.
    @discardableResult
    static func apply(_ status: ConnectedStatus, to car: Car, context: ModelContext) throws -> OdometerReading? {
        let undo = ManualUndo()
        let oldData = car.connectedStatusData
        undo.onUndo { car.connectedStatusData = oldData }
        car.connectedStatusData = try JSONEncoder().encode(status)
        var added: OdometerReading?
        if let km = status.mileage, km > 0, km > (CarAnalytics.lastKnownMileage(for: car, onOrBefore: status.fetchedAt) ?? 0) {
            let r = OdometerReading(date: status.fetchedAt, mileage: km)
            r.source = readingSource
            undo.insert(r, in: context)
            r.car = car
            added = r
        }
        try DeletionService.saveOrUndo(context, undo: undo)
        return added
    }

    static func connect(_ car: Car, email: String, password: String, vehicle: MyRenaultClient.Vehicle,
                        context: ModelContext) throws {
        try Keychain.save(password, service: keychainService, account: email)
        let undo = ManualUndo()
        undo.remember(car)
        let oldEmail = car.connectedEmail
        undo.onUndo { car.connectedEmail = oldEmail }
        car.connectedEmail = email
        if car.vin.isEmpty { car.vin = vehicle.vin }
        if car.plate.isEmpty { car.plate = vehicle.plate }
        try DeletionService.saveOrUndo(context, undo: undo)
    }

    static func disconnect(_ car: Car, context: ModelContext) throws {
        let email = car.connectedEmail
        car.connectedEmail = ""
        car.connectedStatusData = nil
        try DeletionService.saveOrUndo(context)
        // Le mot de passe reste si une autre voiture utilise le même compte.
        let others = try context.fetch(FetchDescriptor<Car>()).filter { $0.connectedEmail == email }
        if others.isEmpty { Keychain.delete(service: keychainService, account: email) }
    }

    /// Connexion, recherche du véhicule par VIN, lecture de son état, puis enregistrement.
    @MainActor
    static func refresh(_ car: Car, context: ModelContext) async throws -> (ConnectedStatus, OdometerReading?) {
        let email = car.connectedEmail
        guard !email.isEmpty, let password = Keychain.read(service: keychainService, account: email) else {
            throw MyRenaultClient.ClientError.invalidCredentials
        }
        let client = MyRenaultClient(country: country(of: car))
        let session = try await client.login(email: email, password: password)
        let vehicles = try await client.vehicles(session)
        guard let vehicle = vehicles.first(where: { LogoCatalog.key($0.vin) == LogoCatalog.key(car.vin) }) ?? (vehicles.count == 1 ? vehicles.first : nil) else {
            throw MyRenaultClient.ClientError.unexpectedResponse("VIN \(car.vin) absent du compte")
        }
        let status = try await client.status(of: vehicle, session: session)
        let added = try apply(status, to: car, context: context)
        return (status, added)
    }
}
