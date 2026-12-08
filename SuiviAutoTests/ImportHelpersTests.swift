import XCTest
@testable import SuiviAuto

final class ImportHelpersTests: XCTestCase {
    var dir: URL!
    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    let clio = CarRef(id: UUID(), plate: "AB-123-CD", vin: "VF1AAAAA012345678")
    let golf = CarRef(id: UUID(), plate: "1-ABC-234", vin: "")

    func testMatchByPlateThenVIN() {
        XCTAssertEqual(CarMatcher.match(plates: ["ab 123 cd"], vin: nil, cars: [clio, golf]), clio.id)
        XCTAssertEqual(CarMatcher.match(plates: [], vin: "VF1AAAAAO12345678", cars: [clio, golf]), clio.id) // O lu pour 0
        XCTAssertEqual(CarMatcher.match(plates: ["EF-456-GH", "1-ABC-234"], vin: nil, cars: [clio, golf]), golf.id)
        XCTAssertNil(CarMatcher.match(plates: ["EF-456-GH"], vin: nil, cars: [clio, golf]))
    }

    func touch(_ path: String) throws -> URL {
        let url = dir.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(path.utf8).write(to: url)
        return url
    }

    func testCollectRecursesFiltersAndSorts() throws {
        let a = try touch("b.pdf"), b = try touch("sous/a.JPG")
        _ = try touch("notes.docx"); _ = try touch(".cache.pdf"); _ = try touch("sous/.DS_Store")
        let result = ImportFileCollector.collect([dir])
        XCTAssertEqual(result.files.map(\.lastPathComponent), [a, b].map(\.lastPathComponent).sorted())
        XCTAssertEqual(result.skipped, 1)   // notes.docx (les fichiers cachés ne comptent pas)
        XCTAssertFalse(result.truncated)
    }

    func testCollectLimit() throws {
        for i in 0..<5 { _ = try touch("f\(i).pdf") }
        let result = ImportFileCollector.collect([dir], limit: 3)
        XCTAssertEqual(result.files.count, 3)
        XCTAssertTrue(result.truncated)
    }

    func testFingerprint() throws {
        let a = try touch("a.pdf"), b = try touch("b.pdf")
        try Data("même".utf8).write(to: a); try Data("même".utf8).write(to: b)
        XCTAssertEqual(try FileFingerprint.sha256(of: a), try FileFingerprint.sha256(of: b))
        try Data("autre".utf8).write(to: b)
        XCTAssertNotEqual(try FileFingerprint.sha256(of: a), try FileFingerprint.sha256(of: b))
    }
}
