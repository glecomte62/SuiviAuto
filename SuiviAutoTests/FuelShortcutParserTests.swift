import XCTest
@testable import SuiviAuto

final class FuelShortcutParserTests: XCTestCase {
    let paris = TimeZone(identifier: "Europe/Paris")!

    func testSemicolonLine() throws {
        let l = try FuelShortcutParser.parseLine("Clio;2026-12-10T12:30:00+01:00;41 000;35,27;1,789;oui;carburant;Total Arras",
                                                 timeZone: paris).get()
        XCTAssertEqual(l.car, "Clio")
        XCTAssertEqual(l.km, 41_000)
        XCTAssertEqual(l.quantity, 35.27)
        XCTAssertEqual(l.unitPrice, 1.789)
        XCTAssertTrue(l.isFull)
        XCTAssertEqual(l.energy, .carburant)
        XCTAssertEqual(l.station, "Total Arras")
        XCTAssertEqual(l.date, ISO8601DateFormatter().date(from: "2026-12-10T11:30:00Z"))
    }

    func testMinimalLineAndFrenchDate() throws {
        let l = try FuelShortcutParser.parseLine(";10/12/2026;41000;30", timeZone: paris).get()
        XCTAssertEqual(l.car, "")
        XCTAssertNil(l.unitPrice)
        XCTAssertTrue(l.isFull)
        XCTAssertNil(l.energy)
        let c = Calendar(identifier: .gregorian)
        XCTAssertEqual(c.dateComponents(in: paris, from: l.date).day, 10)
    }

    func testPartialRecharge() throws {
        let l = try FuelShortcutParser.parseLine("Zoé;2026-12-10;12000;22,5;0,25;non;Recharge", timeZone: paris).get()
        XCTAssertFalse(l.isFull)
        XCTAssertEqual(l.energy, .electricite)
    }

    func testJSONLine() throws {
        let l = try FuelShortcutParser.parseLine(#"{"Voiture":"Clio","Date":"2026-12-10","Km":41000,"Quantité":"35,2","Prix":1.789,"Plein":false}"#,
                                                 timeZone: paris).get()
        XCTAssertEqual(l.car, "Clio")
        XCTAssertEqual(l.km, 41_000)
        XCTAssertEqual(l.quantity, 35.2)
        XCTAssertEqual(l.unitPrice, 1.789)
        XCTAssertFalse(l.isFull)
    }

    func testFailuresAreReportedAndCommentsSkipped() {
        let r = FuelShortcutParser.parse("""
        # voiture;date;km;quantité;prix;plein
        Clio;hier;41000;30
        Clio;2026-12-10;abc;30
        Clio;2026-12-10;41000;0
        Clio;2026-12-10
        Clio;2026-12-10;41000;30;1,8
        """, timeZone: paris)
        XCTAssertEqual(r.lines.count, 1)
        XCTAssertEqual(r.failures.map(\.failure), [.badDate("hier"), .badKm("abc"), .badQuantity("0"), .tooFewFields])
    }

    func testMatchCarByNamePlateOrVIN() {
        struct C { let name, plate, vin: String }
        let cars = [C(name: "Clio de Guillaume", plate: "AB-123-CD", vin: "VF1RJA00012345678"), C(name: "Zoé", plate: "", vin: "")]
        func match(_ t: String) -> String? {
            FuelShortcutParser.matchCar(t, in: cars, name: \.name, plate: \.plate, vin: \.vin)?.name
        }
        XCTAssertEqual(match("clio de guillaume"), "Clio de Guillaume")
        XCTAssertEqual(match("ab123cd"), "Clio de Guillaume")
        XCTAssertEqual(match("VF1RJA00012345678"), "Clio de Guillaume")
        XCTAssertEqual(match("ZOE"), "Zoé")
        XCTAssertNil(match(""), "plusieurs voitures : il faut préciser")
        XCTAssertNil(match("Twingo"))
        XCTAssertEqual(FuelShortcutParser.matchCar("", in: [cars[1]], name: \.name, plate: \.plate, vin: \.vin)?.name, "Zoé")
    }
}
