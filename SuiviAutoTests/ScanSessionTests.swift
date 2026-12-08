import XCTest
@testable import SuiviAuto

@MainActor
final class ScanSessionTests: XCTestCase {
    func testValueThenDismiss() async {
        let s = ScanSession<Int>()
        s.start { 42 }
        XCTAssertTrue(s.isShowing)
        await s.waitForCompletion()
        XCTAssertEqual(s.value, 42)
        s.dismiss()
        XCTAssertFalse(s.isShowing)
        XCTAssertNil(s.value)
    }

    func testNewerScanWins() async {
        let s = ScanSession<Int>()
        s.start { try await Task.sleep(for: .milliseconds(300)); return 1 }
        s.start { 2 }
        await s.waitForCompletion()
        try? await Task.sleep(for: .milliseconds(400))
        XCTAssertEqual(s.value, 2)
    }

    func testFailureMessage() async {
        struct Boom: LocalizedError { var errorDescription: String? { "Pas de connexion à Internet." } }
        let s = ScanSession<Int>()
        s.start { throw Boom() }
        await s.waitForCompletion()
        XCTAssertEqual(s.failure, "Pas de connexion à Internet.")
        XCTAssertNil(s.value)
    }
}
