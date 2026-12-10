import Foundation

enum DocumentConsistency {
    /// Avertissement si le document cite une plaque ou un VIN différents de ceux, déjà renseignés, de la voiture.
    static func warning(documentPlate: String?, documentVIN: String?, carPlate: String, carVIN: String) -> String? {
        if let p = documentPlate, !Plate.key(carPlate).isEmpty, Plate.key(p) != Plate.key(carPlate) {
            return "Ce document semble concerner \(p)."
        }
        // VIN comparés après correction des confusions de lecture (O→0, I→1) : une coquille n'avertit pas.
        func vinKey(_ raw: String) -> String { VIN.corrected(raw) ?? Plate.key(raw) }
        if let v = documentVIN, !Plate.key(carVIN).isEmpty, vinKey(v) != vinKey(carVIN) {
            return "Ce document semble concerner le VIN \(v)."
        }
        return nil
    }
}
