import Foundation
import SwiftData

enum InvoiceLineCategory: String, CaseIterable, Identifiable, Codable {
    case piece, mainOeuvre, taxe, autre
    var id: String { rawValue }
    var label: String {
        switch self {
        case .piece: "Pièce"
        case .mainOeuvre: "Main-d'œuvre"
        case .taxe: "Taxe"
        case .autre: "Autre"
        }
    }
    /// Libellé d'un sous-total (« Pièces », « Taxes »…).
    var totalLabel: String {
        switch self {
        case .piece: "Pièces"
        case .mainOeuvre: "Main-d'œuvre"
        case .taxe: "Taxes"
        case .autre: "Autre"
        }
    }
}

/// Ligne du détail d'une facture (2.1). Valeurs par défaut pour la migration légère.
@Model
final class InvoiceLine {
    /// Ordre d'affichage dans la facture.
    var position: Int = 0
    var reference: String = ""
    var label: String = ""
    /// Quantité ou temps facturé.
    var quantity: Double?
    var unitPriceCents: Int?
    var discountPercent: Double?
    /// Montant net HT de la ligne.
    var amountCents: Int?
    var categoryRaw: String = "piece"
    var intervention: Intervention?

    init(position: Int, reference: String = "", label: String, quantity: Double? = nil, unitPriceCents: Int? = nil,
         discountPercent: Double? = nil, amountCents: Int?, category: InvoiceLineCategory = .piece) {
        self.position = position
        self.reference = reference
        self.label = label
        self.quantity = quantity
        self.unitPriceCents = unitPriceCents
        self.discountPercent = discountPercent
        self.amountCents = amountCents
        self.categoryRaw = category.rawValue
    }

    var category: InvoiceLineCategory {
        get { InvoiceLineCategory(rawValue: categoryRaw) ?? .autre }
        set { categoryRaw = newValue.rawValue }
    }
}
