import Foundation

/// Application des valeurs lues (carte grise, VIN) au formulaire voiture.
enum RegistrationDraft {
    struct Fields: Equatable {
        var name: String
        var brand: String
        var modelName: String
        var plate: String
        var vin: String
        var firstRegistrationDate: Date
        /// Vrai tant que la date n'a pas été choisie par l'utilisateur (nouvelle voiture).
        var firstRegistrationIsDefault: Bool
        var fuel: FuelType
        var fuelIsDefault: Bool
        var country: Country
    }

    private static func isBlank(_ s: String) -> Bool { s.trimmingCharacters(in: .whitespaces).isEmpty }

    /// Remplit les champs vides (ou tous si `replaceFilled`) ; le nom n'est proposé que s'il est vide.
    static func apply(_ e: RegistrationExtraction, to fields: Fields, replaceFilled: Bool) -> Fields {
        var f = fields
        func fill(_ current: String, _ new: String?) -> String {
            guard let new, !new.isEmpty else { return current }
            return replaceFilled || isBlank(current) ? new : current
        }
        f.brand = fill(fields.brand, e.brand)
        f.modelName = fill(fields.modelName, e.model)
        f.plate = fill(fields.plate, e.plate)
        f.vin = fill(fields.vin, e.vin)
        if let d = e.firstRegistration, replaceFilled || fields.firstRegistrationIsDefault {
            f.firstRegistrationDate = d; f.firstRegistrationIsDefault = false
        }
        if let fuel = e.fuel, replaceFilled || fields.fuelIsDefault { f.fuel = fuel; f.fuelIsDefault = false }
        if let c = e.country, replaceFilled || isBlank(fields.plate) { f.country = c }
        if isBlank(fields.name) {
            let name = [f.brand, f.modelName].filter { !isBlank($0) }.joined(separator: " ")
            if !name.isEmpty { f.name = name }
        }
        return f
    }

    /// Le VIN ne complète que la marque et le modèle vides.
    static func apply(_ info: VINInfo, to fields: Fields) -> Fields {
        var f = fields
        if isBlank(f.brand), let make = info.make { f.brand = make }
        if isBlank(f.modelName), let model = info.model { f.modelName = model }
        return f
    }
}
