import AppKit
import PDFKit
import UniformTypeIdentifiers
import Vision

/// Lit le texte d'un PDF ou d'une image, sur le Mac et hors ligne (couche texte du PDF, sinon Vision).
enum DocumentTextReader {
    enum ReadError: LocalizedError {
        case unreadable
        var errorDescription: String? { "Ce document ne peut pas être lu." }
    }

    static let maxPages = 3
    /// En dessous de ce nombre moyen de caractères par page, la couche texte d'un PDF est un simple filigrane
    /// (« Numérisé avec CamScanner »…) : on lit l'image.
    static let minTextLayerCharsPerPage = 20
    private static let maxRenderSide: CGFloat = 4000
    /// Langues de Vision : français d'abord, néerlandais pour les documents belges (si Vision le prend en charge).
    static let recognitionLanguages: [String] = {
        let wanted = ["fr-FR", "nl-NL"]
        guard let supported = try? VNRecognizeTextRequest().supportedRecognitionLanguages() else { return ["fr-FR"] }
        let kept = wanted.filter(supported.contains)
        return kept.first == "fr-FR" ? kept : ["fr-FR"]
    }()

    /// `isUseful` : vrai si le texte contient ce que l'appelant cherche. La couche texte d'un PDF n'est retenue
    /// que si elle est utile et assez fournie ; sinon on lit l'image, sauf si cette lecture n'apporte rien d'utile.
    /// Lève `CancellationError` si l'appelant est annulé (même quand la lecture a fini entre-temps),
    /// `ReadError.unreadable` (ou l'erreur de Vision) si le fichier ne peut pas être lu.
    static func read(fileAt url: URL, isUseful: @escaping @Sendable (String) -> Bool) async throws -> String {
        try Task.checkCancellation()
        let task = Task.detached(priority: .userInitiated) { try extract(at: url, isUseful: isUseful) }
        let result = try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
        try Task.checkCancellation()
        return result
    }

    /// Lecture + analyse : `parse` est appliqué au meilleur texte (voir `read`).
    static func analyze<Value>(fileAt url: URL, parse: @escaping @Sendable (String) -> Value,
                               isEmpty: @escaping @Sendable (Value) -> Bool) async throws -> Value {
        let text = try await read(fileAt: url) { !isEmpty(parse($0)) }
        return parse(text)
    }

    private static func extract(at url: URL, isUseful: (String) -> Bool) throws -> String {
        let type = UTType(filenameExtension: url.pathExtension)
        if type?.conforms(to: .pdf) == true {
            guard let doc = PDFDocument(url: url) else { throw ReadError.unreadable }
            let pages = (0..<min(doc.pageCount, maxPages)).compactMap { doc.page(at: $0) }
            let layer = pages.map(textLayer).joined(separator: "\n")
            let chars = layer.filter { !$0.isWhitespace }.count
            let layerUseful = isUseful(layer)
            if layerUseful, chars >= minTextLayerCharsPerPage * max(pages.count, 1) { return layer }
            var parts: [String] = []
            for page in pages {
                try Task.checkCancellation()
                let text: String? = autoreleasepool {
                    guard let image = render(page) else { return nil }
                    return try? recognize(image, orientation: .up)
                }
                if let text { parts.append(text) }
            }
            let ocr = parts.joined(separator: "\n")
            return (!isUseful(ocr) && layerUseful) ? layer : ocr
        }
        guard type?.conforms(to: .image) == true,
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw ReadError.unreadable }
        let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let orientation = (props?[kCGImagePropertyOrientation] as? UInt32).flatMap(CGImagePropertyOrientation.init) ?? .up
        try Task.checkCancellation()
        return try recognize(image, orientation: orientation)
    }

    /// Couche texte d'une page, remise en lignes (les PDF de garage sont souvent écrits colonne par colonne).
    private static func textLayer(_ page: PDFPage) -> String {
        let lines = page.selection(for: page.bounds(for: .cropBox))?.selectionsByLine() ?? []
        let fragments = lines.compactMap { line -> (text: String, rect: CGRect)? in
            guard let s = line.string else { return nil }
            return (s, line.bounds(for: page))
        }
        return TextLayout.rows(fragments, yAxisUp: true)
    }

    /// Image de la page telle qu'affichée (boîte de recadrage, rotation appliquée), plus grand côté ≤ 4000 px.
    private static func render(_ page: PDFPage, scale: CGFloat = 2.5) -> CGImage? {
        let bounds = page.bounds(for: .cropBox)
        var size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        if page.rotation % 180 != 0 { size = CGSize(width: size.height, height: size.width) }
        let longest = max(size.width, size.height)
        guard longest > 0 else { return nil }
        let k = min(1, maxRenderSide / longest)
        size = CGSize(width: (size.width * k).rounded(), height: (size.height * k).rounded())
        return page.thumbnail(of: size, for: .cropBox).cgImage(forProposedRect: nil, context: nil, hints: nil)
    }

    private static func recognize(_ image: CGImage, orientation: CGImagePropertyOrientation) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = recognitionLanguages
        request.usesLanguageCorrection = true
        try VNImageRequestHandler(cgImage: image, orientation: orientation, options: [:]).perform([request])
        let fragments = (request.results ?? []).compactMap { obs -> (text: String, rect: CGRect)? in
            guard let s = obs.topCandidates(1).first?.string else { return nil }
            return (s, obs.boundingBox)
        }
        return TextLayout.rows(fragments, yAxisUp: true)
    }
}
