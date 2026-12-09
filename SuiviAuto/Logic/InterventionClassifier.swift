import Foundation

/// Type et titre d'intervention déduits des opérations reconnues (import et lecture de facture).
enum InterventionClassifier {
    /// Opérations d'entretien courant.
    static let maintenanceOperations: Set<MaintenanceOperation> = [.vidange, .filtres, .courroie, .liquideFrein]

    /// Rien → Entretien ; CT → Contrôle technique ; uniquement de l'entretien → Entretien ;
    /// uniquement des pneus (éventuellement avec la géométrie) → Pneus ; sinon → Réparation.
    static func kind(for operations: [MaintenanceOperation]) -> InterventionKind {
        let ops = Set(operations)
        if ops.isEmpty { return .entretien }
        if ops.contains(.controleTechnique) { return .controleTechnique }
        if ops.isSubset(of: maintenanceOperations) { return .entretien }
        if ops.contains(.pneus), ops.isSubset(of: [.pneus, .geometrie]) { return .pneus }
        return .reparation
    }

    /// Titre de section lu sur la facture s'il existe ; sinon le titre de l'unique opération ; sinon vide.
    static func title(operations: [MaintenanceOperation], sectionTitle: String?) -> String {
        let section = (sectionTitle ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        if let first = section.first { return first.uppercased() + section.dropFirst() }
        let ops = Array(Set(operations))
        guard ops.count == 1 else { return "" }
        return title(for: ops[0])
    }

    static func title(for operation: MaintenanceOperation) -> String {
        switch operation {
        case .batterie: "Remplacement batterie"
        case .diagnostic: "Diagnostic électronique"
        case .climatisation: "Entretien climatisation"
        case .embrayage: "Remplacement embrayage"
        case .echappement: "Échappement"
        case .amortisseurs: "Remplacement amortisseurs"
        case .geometrie: "Géométrie / parallélisme"
        case .essuieGlaces: "Essuie-glaces"
        case .eclairage: "Éclairage"
        case .adblue: "Système AdBlue"
        default: operation.label
        }
    }
}
