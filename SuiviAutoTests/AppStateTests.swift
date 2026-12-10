import XCTest
@testable import SuiviAuto

final class AppStateTests: XCTestCase {
    func testLocalSheetCountsAsPresentingSheet() {
        let state = AppState()
        XCTAssertFalse(state.isPresentingSheet)
        state.localSheetCount = 1
        XCTAssertTrue(state.isPresentingSheet)
    }

    func testNewGarageSheetCountsAsPresenting() {
        let state = AppState()
        XCTAssertFalse(state.isPresentingSheet)
        state.showingNewGarage = true
        XCTAssertTrue(state.isPresentingSheet)
    }

    func testImportSheetCountsAsPresenting() {
        let state = AppState()
        state.importURLs = [URL(fileURLWithPath: "/tmp/facture.pdf")]
        XCTAssertTrue(state.isPresentingSheet)
        state.importURLs = nil
        XCTAssertFalse(state.isPresentingSheet)
    }

    func testContextMenuEditSheetsCountAsPresenting() throws {
        let ctx = try T.makeContext()
        let car = Car(name: "Clio", firstRegistrationDate: .now)
        ctx.insert(car)
        let state = AppState()
        state.editingCar = car
        XCTAssertTrue(state.isPresentingSheet)
        state.editingCar = nil
        XCTAssertFalse(state.isPresentingSheet)
    }
}
