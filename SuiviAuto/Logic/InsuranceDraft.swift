import Foundation

/// Application d'une attestation d'assurance au formulaire d'échéance.
enum InsuranceDraft {
    struct Fields: Equatable {
        var label: String
        var mode: DeadlineMode
        var dueDate: Date
        var repeatsYearly: Bool
        var notes: String
        var insurer: String
    }

    static func apply(_ e: InsuranceExtraction, to fields: Fields) -> Fields {
        var f = fields
        if let insurer = e.insurer { f.insurer = insurer }
        let label = MaintenanceOperation.fold(fields.label)
        if label.isEmpty || label == "assurance" || (label.hasPrefix("assurance ") && fields.label.contains("–")) {
            f.label = f.insurer.isEmpty ? "Assurance" : "Assurance – \(f.insurer)"
        }
        if let end = e.endDate { f.mode = .date; f.dueDate = end; f.repeatsYearly = true }
        if let c = e.contract, !fields.notes.contains(c) {
            f.notes = fields.notes.isEmpty ? "Contrat n° \(c)" : fields.notes + "\nContrat n° \(c)"
        }
        return f
    }
}
