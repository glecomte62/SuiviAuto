import SwiftData
import XCTest
@testable import SuiviAuto

final class VehicleDocumentsTests: XCTestCase {
    var root: URL!
    var store: DocumentStore!
    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        store = DocumentStore(directory: root.appendingPathComponent("Documents"))
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: root) }

    func testAddLinksDocumentsToCar() throws {
        let ctx = try T.makeContext()
        let car = Car(name: "Clio", firstRegistrationDate: T.date("2020-01-01"))
        ctx.insert(car)
        let pdf = root.appendingPathComponent("carte grise.pdf"); try Data("x".utf8).write(to: pdf)
        let doc = root.appendingPathComponent("notes.docx"); try Data("x".utf8).write(to: doc)
        let rejected = try VehicleDocuments.add(urls: [pdf, doc], to: car, in: ctx, store: store)
        XCTAssertEqual(rejected.count, 1)
        XCTAssertEqual(car.documents.map(\.originalName), ["carte grise.pdf"])
        XCTAssertTrue(store.fileExists(for: car.documents[0]))
    }
}
