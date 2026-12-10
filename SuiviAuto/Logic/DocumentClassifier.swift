import Foundation

/// Type de document deviné à l'import.
enum ImportDocumentType: String, CaseIterable, Identifiable {
    case invoice, ctReport, insurance, registration, unknown
    var id: String { rawValue }
    var label: String {
        switch self {
        case .invoice: "Facture / devis"
        case .ctReport: "PV de contrôle technique"
        case .insurance: "Attestation d'assurance"
        case .registration: "Carte grise"
        case .unknown: "Autre document"
        }
    }
    var symbol: String {
        switch self {
        case .invoice: "doc.text.fill"
        case .ctReport: "checkmark.seal.fill"
        case .insurance: "shield.lefthalf.filled"
        case .registration: "car.side.fill"
        case .unknown: "questionmark.folder.fill"
        }
    }
}

/// Devine le type d'un document à partir de son texte (mots-clés français et néerlandais).
enum DocumentClassifier {
    /// (expression `fold`, poids)
    private static let keywords: [ImportDocumentType: [(String, Int)]] = [
        .registration: [("certificat d immatriculation", 4), ("carte grise", 4), ("inschrijvingsbewijs", 4),
                        ("kentekenbewijs", 4), ("certificat d inscription", 3)],
        .ctReport: [("controle technique", 3), ("proces verbal", 2), ("certificat de visite", 4), ("keuring", 3),
                    ("contre visite", 3), ("date du controle", 3), ("defaillances", 2)],
        .insurance: [("attestation d assurance", 4), ("carte verte", 4), ("certificat international", 3),
                     ("verzekeringsbewijs", 4), ("responsabilite civile", 2), ("assure", 1), ("verzekeraar", 2),
                     ("assureur", 2), ("polis", 1)],
        .invoice: [("facture", 2), ("devis", 2), ("total ttc", 2), ("net a payer", 2), ("factuur", 2), ("offerte", 2),
                   ("main d oeuvre", 2), ("montant ht", 1), ("tva", 1)],
    ]
    /// Départage à score égal : le document le plus spécifique d'abord.
    private static let priority: [ImportDocumentType] = [.registration, .ctReport, .insurance, .invoice]
    private static let minimumScore = 2

    static func classify(_ text: String) -> ImportDocumentType {
        let folded = " " + MaintenanceOperation.fold(text) + " "
        var scores: [ImportDocumentType: Int] = [:]
        for (type, words) in keywords {
            scores[type] = words.reduce(0) { $0 + (folded.contains(" \($1.0) ") ? $1.1 : 0) }
        }
        // Au moins 4 rubriques (A, B, D.1, E…) : carte grise quasi certaine.
        if RegistrationTextParser.rubrics(in: text).count >= 4 { scores[.registration, default: 0] += 4 }
        if CTReportTextParser.networks.contains(where: { folded.contains(" \($0) ") }) { scores[.ctReport, default: 0] += 2 }
        let best = priority.max { a, b in
            let (sa, sb) = (scores[a] ?? 0, scores[b] ?? 0)
            return sa != sb ? sa < sb : priority.firstIndex(of: a)! > priority.firstIndex(of: b)!
        }
        guard let best, (scores[best] ?? 0) >= minimumScore else { return .unknown }
        return best
    }

    /// Devis (et non facture) : le mot « devis » / « offerte » apparaît en tête (5 premières lignes non vides)
    /// et aucun « facture » / « factuur » ne s'y trouve.
    static func isQuote(_ text: String) -> Bool {
        let head = text.components(separatedBy: .newlines)
            .map(MaintenanceOperation.fold).filter { !$0.isEmpty }.prefix(5)
            .joined(separator: " ")
        let padded = " " + head + " "
        let quote = padded.contains(" devis ") || padded.contains(" offerte ")
        let invoice = padded.contains(" facture ") || padded.contains(" factuur ")
        return quote && !invoice
    }
}
