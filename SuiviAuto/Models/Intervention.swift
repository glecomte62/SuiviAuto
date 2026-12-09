import Foundation
import SwiftData

@Model
final class Intervention {
    var date: Date = Date.now
    var mileage: Int = 0
    var kindRaw: String = "entretien"
    var title: String = ""
    var garage: String = ""
    /// Garage lié (1.1). `garage` reste le nom texte historique.
    var garageRef: Garage?
    /// Vrai quand le texte `garage` a déjà été traité (converti ou recopié à la suppression d'un garage).
    var garageTextMigrated: Bool = false
    var amountCents: Int?
    var statusRaw: String = "facture"
    var notes: String = ""
    var ctResultRaw: String?
    /// Date limite de validité imprimée sur le certificat de CT (prime sur le calcul).
    var ctValidUntil: Date?
    var ruleKey: String?
    var car: Car?
    var operationsRaw: String = ""
    var customOperation: String = ""
    /// Détail de la facture (2.1).
    var invoiceNumber: String = ""
    var repairOrderNumber: String = ""
    var amountHTCents: Int?
    var vatCents: Int?

    @Relationship(deleteRule: .cascade, inverse: \StoredDocument.intervention) var documents: [StoredDocument] = []
    @Relationship(deleteRule: .cascade, inverse: \InvoiceLine.intervention) var invoiceLines: [InvoiceLine] = []

    init(date: Date, mileage: Int, kind: InterventionKind, title: String = "", status: InterventionStatus = .facture) {
        self.date = date
        self.mileage = mileage
        self.kindRaw = kind.rawValue
        self.title = title
        self.statusRaw = status.rawValue
    }

    var kind: InterventionKind {
        get { InterventionKind(rawValue: kindRaw) ?? .autre }
        set { kindRaw = newValue.rawValue }
    }

    var status: InterventionStatus {
        // Valeur inconnue : on retient « devis » par prudence (jamais compté comme dépense ni comme entretien fait).
        get { InterventionStatus(rawValue: statusRaw) ?? .devis }
        set { statusRaw = newValue.rawValue }
    }

    var ctResult: CTResult? {
        get { ctResultRaw.flatMap(CTResult.init(rawValue:)) }
        set { ctResultRaw = newValue?.rawValue }
    }

    var operations: [MaintenanceOperation] {
        get { MaintenanceOperation.decode(operationsRaw) }
        set { operationsRaw = MaintenanceOperation.encode(newValue) }
    }

    /// « Vidange, Filtres, <saisie libre> » ; vide si aucune opération.
    var operationsSummary: String {
        let custom = customOperation.trimmingCharacters(in: .whitespacesAndNewlines)
        return (operations.filter { $0 != .autre }.map(\.label) + (custom.isEmpty ? [] : [custom]))
            .joined(separator: ", ")
    }

    var sortedInvoiceLines: [InvoiceLine] { invoiceLines.sorted { $0.position < $1.position } }

    /// Somme des montants HT des lignes par catégorie (catégories présentes uniquement ; vide sans lignes).
    var lineTotals: [InvoiceLineCategory: Int] {
        invoiceLines.reduce(into: [:]) { $0[$1.category, default: 0] += $1.amountCents ?? 0 }
    }

    var displayTitle: String { title.isEmpty ? kind.label : title }
    var garageDisplayName: String { garageRef?.name ?? garage }
}
