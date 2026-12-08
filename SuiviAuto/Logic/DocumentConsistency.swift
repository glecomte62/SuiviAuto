import Foundation

enum DocumentConsistency {
    /// Avertissement si le document cite une plaque ou un VIN différents de ceux, déjà renseignés, de la voiture.
    static func warning(documentPlate: String?, documentVIN: String?, carPlate: String, carVIN: String) -> String? {
        if let p = documentPlate, !Plate.key(carPlate).isEmpty, Plate.key(p) != Plate.key(carPlate) {
            return "Ce document semble concerner \(p)."
        }
        if let v = documentVIN, !Plate.key(carVIN).isEmpty, Plate.key(v) != Plate.key(carVIN) {
            return "Ce document semble concerner le VIN \(v)."
        }
        return nil
    }
}
