import Foundation

/// Lit une facture ou un devis (PDF ou image), sur le Mac et hors ligne, puis l'analyse.
enum InvoiceOCRService {
    typealias OCRError = DocumentTextReader.ReadError
    static let maxPages = DocumentTextReader.maxPages
    static let minTextLayerCharsPerPage = DocumentTextReader.minTextLayerCharsPerPage

    static func analyze(fileAt url: URL, calendar: Calendar = .current) async throws -> InvoiceExtraction {
        try await DocumentTextReader.analyze(fileAt: url,
                                             parse: { InvoiceTextParser.parse($0, calendar: calendar) },
                                             isEmpty: { $0.isEmpty })
    }
}
