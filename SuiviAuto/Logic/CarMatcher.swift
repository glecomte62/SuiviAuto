import Foundation

/// Identité minimale d'une voiture pour l'import (indépendante de SwiftData, testable).
struct CarRef: Equatable, Identifiable {
    let id: UUID
    let plate: String
    let vin: String
}

enum CarMatcher {
    /// Voiture dont la plaque (dans l'ordre des plaques trouvées) ou le VIN correspond ; nil sinon.
    static func match(plates: [String], vin: String?, cars: [CarRef]) -> UUID? {
        for plate in plates {
            let key = Plate.key(plate)
            if let car = cars.first(where: { !Plate.key($0.plate).isEmpty && Plate.key($0.plate) == key }) { return car.id }
        }
        if let vin, let wanted = VIN.corrected(vin) {
            if let car = cars.first(where: { (VIN.corrected($0.vin) ?? Plate.key($0.vin)) == wanted }) { return car.id }
        }
        return nil
    }
}
