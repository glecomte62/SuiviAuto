import XCTest
@testable import SuiviAuto

@MainActor
final class DocumentImportSessionTests: XCTestCase {
    var dir: URL!
    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    let clio = CarRef(id: UUID(), plate: "AB-123-CD", vin: "")
    let invoiceText = "GARAGE\nFACTURE du 05/03/2026\nVidange + filtre a huile\nKilometrage : 45 230 km\nTotal TTC 189,90 EUR"

    @discardableResult
    func write(_ name: String, _ content: String) throws -> URL {
        let url = dir.appendingPathComponent(name)
        try Data(content.utf8).write(to: url)
        return url
    }

    /// Attend (au plus ~3 s) qu'une condition soit vraie.
    func waitUntil(_ condition: @escaping () -> Bool) async {
        for _ in 0..<300 {
            if condition() { return }
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    func testReadsInOrderAndMarksDuplicates() async throws {
        try write("c.pdf", "contenu C")
        try write("a.pdf", "contenu identique")
        try write("b.pdf", "contenu identique")
        try write("notes.txt", "ignoré")
        let s = DocumentImportSession()
        let text = invoiceText
        s.start(urls: [dir], cars: [clio], defaultCar: clio.id, knownFingerprints: []) { _ in text }
        XCTAssertTrue(s.isReading)
        await s.waitForCompletion()
        XCTAssertFalse(s.isReading)
        XCTAssertEqual(s.total, 3)
        XCTAssertEqual(s.processed, 3)
        XCTAssertEqual(s.candidates.map(\.fileName), ["a.pdf", "b.pdf", "c.pdf"])
        XCTAssertFalse(s.candidates[0].warnings.contains("Déjà importé"))
        XCTAssertTrue(s.candidates[1].warnings.contains("Déjà importé"))
        XCTAssertFalse(s.candidates[1].isSelected)
        XCTAssertEqual(s.candidates[0].type, .invoice)
        XCTAssertEqual(s.collectMessage, "1 fichier ignoré (format non pris en charge).")
        XCTAssertEqual(s.importableCount, 2)
        XCTAssertEqual(s.blockedCount, 0)
    }

    func testKnownFingerprintIsDuplicate() async throws {
        let url = try write("a.pdf", "déjà là")
        let known = try FileFingerprint.sha256(of: url)
        let s = DocumentImportSession()
        let text = invoiceText
        s.start(urls: [url], cars: [clio], defaultCar: nil, knownFingerprints: [known]) { _ in text }
        await s.waitForCompletion()
        XCTAssertEqual(s.candidates.count, 1)
        XCTAssertTrue(s.candidates[0].warnings.contains("Déjà importé"))
        XCTAssertEqual(s.candidates[0].fingerprint, known)
        XCTAssertNil(s.collectMessage)
    }

    func testReadFailureGivesUnreadableRow() async throws {
        struct Boom: Error {}
        try write("a.pdf", "x")
        let s = DocumentImportSession()
        s.start(urls: [dir], cars: [clio], defaultCar: clio.id, knownFingerprints: []) { _ in throw Boom() }
        await s.waitForCompletion()
        XCTAssertEqual(s.candidates.count, 1)
        XCTAssertEqual(s.candidates[0].warnings, ["Illisible"])
        XCTAssertFalse(s.candidates[0].isSelected)
        XCTAssertEqual(s.importableCount, 0)
    }

    func testBlockedCountsSelectedRowsWithProblems() async throws {
        try write("a.pdf", "x")
        let s = DocumentImportSession()
        let text = "FACTURE du 05/03/2026\nTotal TTC 189,90 EUR"   // ni voiture ni kilométrage
        s.start(urls: [dir], cars: [clio], defaultCar: nil, knownFingerprints: []) { _ in text }
        await s.waitForCompletion()
        XCTAssertEqual(s.importableCount, 0)
        XCTAssertEqual(s.blockedCount, 1)
    }

    func testStopKeepsRowsAlreadyRead() async throws {
        try write("a.pdf", "1")
        try write("b.pdf", "2")
        try write("c.pdf", "3")
        let s = DocumentImportSession()
        let text = invoiceText
        s.start(urls: [dir], cars: [clio], defaultCar: clio.id, knownFingerprints: []) { url in
            if url.lastPathComponent != "a.pdf" { try await Task.sleep(for: .seconds(30)) }
            return text
        }
        await waitUntil { s.candidates.count == 1 }
        s.stop()
        await s.waitForCompletion()
        XCTAssertFalse(s.isReading)
        XCTAssertEqual(s.candidates.map(\.fileName), ["a.pdf"])
        XCTAssertEqual(s.processed, 1)
    }

    func testCollectMessageForLimitAndNothingFound() async throws {
        let s = DocumentImportSession()
        s.start(urls: [dir], cars: [], defaultCar: nil, knownFingerprints: []) { _ in "" }
        await s.waitForCompletion()
        XCTAssertTrue(s.candidates.isEmpty)
        XCTAssertEqual(s.collectMessage, "Aucun document à importer (formats acceptés : PDF, JPEG, PNG, HEIC).")

        XCTAssertEqual(DocumentImportSession.message(for: .init(files: [dir], skipped: 3, truncated: true)),
                       "3 fichiers ignorés (format non pris en charge). Seuls les 200 premiers fichiers sont proposés.")
    }
}
