import Foundation

/// Dépenses HT par catégorie de ligne (pièces, main-d'œuvre, taxes, autre) sur les factures détaillées.
struct LineSpending: Equatable {
    /// Totaux HT des catégories présentes (« Autre » peut être négatif : remises).
    var totals: [InvoiceLineCategory: Int] = [:]
    /// Factures (pas les devis) qui ont des lignes.
    var detailedInvoices = 0
    /// Factures sans lignes : non comptées dans `totals`.
    var invoicesWithoutLines = 0

    /// « Pièces 1 234,00 € · Main-d'œuvre 567,00 € (sur 5 factures détaillées) » ; nil sans montant.
    var text: String? {
        guard let summary = Self.summary(totals) else { return nil }
        let s = detailedInvoices > 1 ? "s" : ""
        return "\(summary) (sur \(detailedInvoices) facture\(s) détaillée\(s))"
    }

    /// « Pièces x € · Main-d'œuvre y € » dans l'ordre des catégories, montants nuls omis ; nil si rien.
    static func summary(_ totals: [InvoiceLineCategory: Int],
                        categories: [InvoiceLineCategory] = InvoiceLineCategory.allCases) -> String? {
        let parts = categories.compactMap { c -> String? in
            guard let cents = totals[c], cents != 0 else { return nil }
            return "\(c.totalLabel) \(Money.format(cents: cents))"
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
