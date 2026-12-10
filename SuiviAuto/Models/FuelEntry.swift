import Foundation
import SwiftData

/// Plein de carburant ou recharge électrique.
@Model
final class FuelEntry {
    var uuid: UUID = UUID()
    var date: Date = Date.now
    var mileage: Int = 0
    var energyRaw: String = FuelEnergy.carburant.rawValue
    /// Litres ou kWh.
    var quantity: Double = 0
    /// € par litre ou par kWh.
    var unitPrice: Double?
    var totalCents: Int?
    /// Plein complet (ou recharge jusqu'à la même cible) : sert au calcul de consommation.
    var isFull: Bool = true
    var station: String = ""
    var notes: String = ""
    /// Saisi sur l'iPhone (Raccourci) : identifiant de la ligne importée, pour ne jamais l'importer deux fois.
    var importKey: String?
    var car: Car?

    init(date: Date, mileage: Int, energy: FuelEnergy, quantity: Double, unitPrice: Double?, totalCents: Int?,
         isFull: Bool = true) {
        self.date = date
        self.mileage = mileage
        self.energyRaw = energy.rawValue
        self.quantity = quantity
        self.unitPrice = unitPrice
        self.totalCents = totalCents
        self.isFull = isFull
    }

    var energy: FuelEnergy {
        get { FuelEnergy(rawValue: energyRaw) ?? .carburant }
        set { energyRaw = newValue.rawValue }
    }

    var fill: FuelFill { FuelFill(date: date, km: mileage, quantity: quantity, totalCents: totalCents, isFull: isFull) }
}
