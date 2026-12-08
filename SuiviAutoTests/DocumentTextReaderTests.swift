import Vision
import XCTest
@testable import SuiviAuto

final class DocumentTextReaderTests: XCTestCase {
    var dir: URL!
    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    func testReadsPDFTextLayer() async throws {
        let url = try DocumentFixtures.pdf("D.1 RENAULT\nE VF1AAAAA012345678", in: dir)
        let text = try await DocumentTextReader.read(fileAt: url) { $0.contains("RENAULT") }
        XCTAssertTrue(text.contains("VF1AAAAA012345678"), text)
    }

    func testReadsImageWithVision() async throws {
        let url = try DocumentFixtures.png("CERTIFICAT D'IMMATRICULATION\nD.1 PEUGEOT", in: dir)
        let text = try await DocumentTextReader.read(fileAt: url) { _ in true }
        XCTAssertTrue(text.uppercased().contains("PEUGEOT"), text)
    }

    func testUnreadableFileThrows() async throws {
        let url = dir.appendingPathComponent("abime.pdf")
        try Data("pas un pdf".utf8).write(to: url)
        do {
            _ = try await DocumentTextReader.read(fileAt: url) { _ in true }
            XCTFail("erreur attendue")
        } catch {
            XCTAssertTrue(error is DocumentTextReader.ReadError)
        }
    }

    func testAnalyzeAppliesParser() async throws {
        let url = try DocumentFixtures.pdf("Total TTC 10,00", in: dir)
        let value = try await DocumentTextReader.analyze(fileAt: url,
                                                         parse: { $0.contains("TTC") ? 1 : 0 },
                                                         isEmpty: { $0 == 0 })
        XCTAssertEqual(value, 1)
    }

    func testRecognitionLanguagesIncludeDutch() {
        let languages = DocumentTextReader.recognitionLanguages
        XCTAssertEqual(languages.first, "fr-FR")
        let supported = (try? VNRecognizeTextRequest().supportedRecognitionLanguages()) ?? []
        if supported.contains("nl-NL") { XCTAssertTrue(languages.contains("nl-NL")) }
    }
}
