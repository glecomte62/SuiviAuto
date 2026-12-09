import Foundation
import SwiftData

/// Règles de saisie du formulaire d'intervention (opérations, règle suggérée, valeurs détectées).
enum InterventionDraft {
    /// Règle proposée après avoir coché `operation` : la règle suggérée si aucune n'est choisie et qu'elle existe.
    static func ruleKey(afterChecking operation: MaintenanceOperation, current: String, available: Set<String>) -> String {
        guard current.isEmpty, let key = operation.suggestedRuleKey, available.contains(key) else { return current }
        return key
    }

    /// Champs du formulaire concernés par « Appliquer ».
    struct Fields: Equatable {
        var date: Date
        var mileageText: String
        var amountText: String
        var operations: Set<MaintenanceOperation>
        var ruleKey: String
        /// Détail de la facture (2.1).
        var title = ""
        var kind: InterventionKind = .entretien
        /// Type choisi par l'utilisateur (ou intervention existante) : la lecture d'une facture ne le change pas.
        var kindChosen = false
        var invoiceLines: [InvoiceLineDraft] = []
        var invoiceNumber = ""
        var repairOrderNumber = ""
        var amountHTText = ""
        var vatText = ""
    }

    /// Ne remplit que les champs détectés ; les opérations détectées s'ajoutent à celles déjà cochées.
    /// Le titre n'est rempli que s'il est vide, le type que si l'utilisateur ne l'a pas choisi ; les lignes lues
    /// remplacent celles du formulaire.
    static func apply(_ extraction: InvoiceExtraction, to fields: Fields, availableRuleKeys: Set<String>) -> Fields {
        var f = fields
        if let date = extraction.date { f.date = date }
        if let mileage = extraction.mileage { f.mileageText = String(mileage) }
        if let cents = extraction.amountCents { f.amountText = Money.editString(cents: cents) }
        for op in extraction.operations where !f.operations.contains(op) {
            f.operations.insert(op)
            f.ruleKey = ruleKey(afterChecking: op, current: f.ruleKey, available: availableRuleKeys)
        }
        if f.title.trimmingCharacters(in: .whitespaces).isEmpty {
            f.title = InterventionClassifier.title(operations: extraction.operations, sectionTitle: extraction.sectionTitle)
        }
        if !f.kindChosen, !extraction.operations.isEmpty {
            f.kind = InterventionClassifier.kind(for: MaintenanceOperation.allCases.filter(f.operations.contains))
        }
        if !extraction.lines.isEmpty { f.invoiceLines = extraction.lines.map(InvoiceLineDraft.init) }
        if let number = extraction.invoiceNumber { f.invoiceNumber = number }
        if let number = extraction.repairOrderNumber { f.repairOrderNumber = number }
        if let cents = extraction.amountHTCents { f.amountHTText = Money.editString(cents: cents) }
        if let cents = extraction.vatCents { f.vatText = Money.editString(cents: cents) }
        return f
    }

    // MARK: - Lignes de facture

    /// Premier problème de saisie des lignes (nil si tout est valide) ; les lignes vides sont ignorées.
    static func invoiceLinesProblem(_ lines: [InvoiceLineDraft]) -> String? {
        for (n, line) in lines.enumerated() where !line.isEmpty {
            let prefix = "Ligne \(n + 1) de la facture : "
            if !line.quantityText.isBlank, line.quantity == nil { return prefix + "quantité invalide. Exemple : 1,5" }
            if !line.unitPriceText.isBlank, line.unitPriceCents == nil {
                return prefix + "prix unitaire invalide. Exemple : 14,90"
            }
            if !line.discountText.isBlank, line.discountPercent == nil { return prefix + "remise invalide (0 à 100 %)" }
            if !line.amountText.isBlank, line.amountCents == nil { return prefix + "montant invalide. Exemple : 14,90" }
        }
        return nil
    }

    struct Subtotal: Equatable {
        var category: InvoiceLineCategory
        var cents: Int
    }

    /// Sous-totaux par catégorie, dans l'ordre des catégories (catégories présentes uniquement).
    static func subtotals(_ lines: [InvoiceLineDraft]) -> [Subtotal] {
        let filled = lines.filter { !$0.isEmpty }
        return InvoiceLineCategory.allCases.compactMap { category in
            let selected = filled.filter { $0.category == category }
            guard !selected.isEmpty else { return nil }
            return Subtotal(category: category, cents: selected.compactMap(\.amountCents).reduce(0, +))
        }
    }

    /// Contrôle de somme des lignes contre le montant HT saisi (voir `InvoiceLineParser.warning`).
    static func linesWarning(_ lines: [InvoiceLineDraft], amountHTText: String) -> String? {
        InvoiceLineParser.warning(lines: lines.filter { !$0.isEmpty }.map(\.parsed),
                                  amountHTCents: Money.parse(amountHTText))
    }

    /// Remplace les lignes de l'intervention par celles du formulaire (lignes vides ignorées), sans enregistrer.
    /// Rien n'est touché si les lignes n'ont pas changé.
    static func replaceInvoiceLines(of intervention: Intervention, with drafts: [InvoiceLineDraft],
                                    in context: ModelContext, undo: ManualUndo = ManualUndo()) {
        let wanted = drafts.filter { !$0.isEmpty }
        guard intervention.sortedInvoiceLines.map({ InvoiceLineDraft($0).parsed }) != wanted.map(\.parsed) else { return }
        for old in intervention.invoiceLines {
            undo.delete(old, in: context)
        }
        for (position, draft) in wanted.enumerated() {
            let p = draft.parsed
            let line = InvoiceLine(position: position, reference: p.reference, label: p.label, quantity: p.quantity,
                                   unitPriceCents: p.unitPriceCents, discountPercent: p.discountPercent,
                                   amountCents: p.amountCents, category: p.category)
            undo.insert(line, in: context)
            line.intervention = intervention
        }
    }

    /// Opérations à enregistrer : « Autre » est coché exactement quand une opération libre est saisie.
    static func storedOperations(_ checked: Set<MaintenanceOperation>, custom: String) -> [MaintenanceOperation] {
        var ops = checked
        if custom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { ops.remove(.autre) } else { ops.insert(.autre) }
        return MaintenanceOperation.allCases.filter { ops.contains($0) }
    }
}

/// Ligne modifiable du détail de la facture : textes bruts convertis à la volée.
struct InvoiceLineDraft: Identifiable, Equatable {
    let id = UUID()
    var reference = ""
    var label = ""
    var category: InvoiceLineCategory = .piece
    var quantityText = ""
    var unitPriceText = ""
    var discountText = ""
    var amountText = ""

    init(reference: String = "", label: String = "", category: InvoiceLineCategory = .piece, quantityText: String = "",
         unitPriceText: String = "", discountText: String = "", amountText: String = "") {
        self.reference = reference
        self.label = label
        self.category = category
        self.quantityText = quantityText
        self.unitPriceText = unitPriceText
        self.discountText = discountText
        self.amountText = amountText
    }

    init(_ p: ParsedInvoiceLine) {
        self.init(reference: p.reference, label: p.label, category: p.category,
                  quantityText: p.quantity.map(Self.decimalString) ?? "",
                  unitPriceText: p.unitPriceCents.map(Money.editString(cents:)) ?? "",
                  discountText: p.discountPercent.map(Self.decimalString) ?? "",
                  amountText: p.amountCents.map(Money.editString(cents:)) ?? "")
    }

    init(_ line: InvoiceLine) {
        self.init(ParsedInvoiceLine(reference: line.reference, label: line.label, quantity: line.quantity,
                                    unitPriceCents: line.unitPriceCents, discountPercent: line.discountPercent,
                                    amountCents: line.amountCents, category: line.category))
    }

    /// Ligne sans aucune saisie : ignorée à l'enregistrement.
    var isEmpty: Bool {
        [reference, label, quantityText, unitPriceText, discountText, amountText].allSatisfy(\.isBlank)
    }

    var quantity: Double? { Self.parseDecimal(quantityText) }
    var unitPriceCents: Int? { Money.parse(unitPriceText) }
    var discountPercent: Double? { Self.parseDecimal(discountText).flatMap { $0 <= 100 ? $0 : nil } }
    /// Montant net HT, négatif pour une remise (« -0,38 »).
    var amountCents: Int? { Self.parseSignedCents(amountText) }

    var parsed: ParsedInvoiceLine {
        ParsedInvoiceLine(reference: reference.trimmingCharacters(in: .whitespaces),
                          label: label.trimmingCharacters(in: .whitespaces), quantity: quantity,
                          unitPriceCents: unitPriceCents, discountPercent: discountPercent, amountCents: amountCents,
                          category: category)
    }

    /// « 0,7 », « 1 », « 25 » : nombre positif, virgule ou point décimal.
    static func parseDecimal(_ text: String) -> Double? {
        let cleaned = text.filter { !$0.isWhitespace }.replacingOccurrences(of: ",", with: ".")
        guard !cleaned.isEmpty, cleaned.wholeMatch(of: /[0-9]{1,6}(\.[0-9]{1,3})?/) != nil else { return nil }
        return Double(cleaned)
    }

    static func parseSignedCents(_ text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard let first = trimmed.first, first == "-" || first == "−" else { return Money.parse(trimmed) }
        return Money.parse(String(trimmed.dropFirst())).map { -$0 }
    }

    static func decimalString(_ value: Double) -> String {
        value.formatted(.number.locale(Money.locale).grouping(.never).precision(.fractionLength(0...3)))
    }
}

private extension String {
    var isBlank: Bool { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}
