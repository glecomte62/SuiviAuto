import SwiftData
import XCTest
@testable import SuiviAuto

final class MyRenaultTests: XCTestCase {
    func json(_ s: String) -> [String: Any] {
        try! JSONSerialization.jsonObject(with: Data(s.utf8)) as! [String: Any]
    }

    func testParseStatus() {
        let s = ConnectedStatus.parse(
            cockpit: json(#"{"data":{"type":"Car","id":"VF1","attributes":{"totalMileage":41234.6,"fuelAutonomy":320.0,"fuelQuantity":28.0}}}"#),
            battery: json(#"{"data":{"attributes":{"timestamp":"2026-12-10T10:15:00Z","batteryLevel":80,"batteryAutonomy":210,"plugStatus":1,"chargingStatus":1.0}}}"#),
            location: json(#"{"data":{"attributes":{"gpsLatitude":50.29,"gpsLongitude":2.78,"lastUpdateTime":"2026-12-10T09:00:00Z"}}}"#),
            fetchedAt: T.date("2026-12-10"))
        XCTAssertEqual(s.mileage, 41_235)
        XCTAssertEqual(s.fuelAutonomyKm, 320)
        XCTAssertEqual(s.fuelQuantityLiters, 28)
        XCTAssertEqual(s.batteryLevel, 80)
        XCTAssertEqual(s.batteryAutonomyKm, 210)
        XCTAssertEqual(s.isPlugged, true)
        XCTAssertEqual(s.isCharging, true)
        XCTAssertNotNil(s.batteryUpdatedAt)
        XCTAssertEqual(s.mapsURL?.absoluteString, "https://maps.apple.com/?ll=50.29,2.78&q=Ma%20voiture")
    }

    func testMissingEndpointsGiveNil() {
        let s = ConnectedStatus.parse(cockpit: nil, battery: nil, location: nil, fetchedAt: .now)
        XCTAssertNil(s.mileage)
        XCTAssertNil(s.mapsURL)
    }

    func testParseVehiclesAndAccounts() {
        let v = MyRenaultClient.parseVehicles(json(#"""
        {"vehicleLinks":[{"vin":"VF1AAA","vehicleDetails":{"vin":"VF1AAA","registrationNumber":"AB-123-CD",
          "brand":{"label":"RENAULT"},"model":{"label":"CLIO V"}}}]}
        """#), accountID: "acc")
        XCTAssertEqual(v, [.init(accountID: "acc", vin: "VF1AAA", brand: "RENAULT", model: "CLIO V", plate: "AB-123-CD")])

        let ids = MyRenaultClient.accountIDs([
            ["accountId": "a1", "accountType": "SFDC", "accountStatus": "ACTIVE"],
            ["accountId": "a2", "accountType": "MYRENAULT", "accountStatus": "ACTIVE"],
            ["accountId": "a3", "accountType": "MYDACIA", "accountStatus": "INACTIVE"],
        ])
        XCTAssertEqual(ids, ["a2"])
        XCTAssertEqual(MyRenaultClient.accountIDs([["accountId": "x", "accountType": "OTHER"]]), ["x"])
    }

    func testFormBodyEscapesPassword() {
        XCTAssertEqual(MyRenaultClient.formBody(["password": "a&b=c+d é", "ApiKey": "k"]),
                       "ApiKey=k&password=a%26b%3Dc%2Bd%20%C3%A9")
    }

    func testApplyAddsReadingOnlyWhenMileageIncreases() throws {
        let ctx = try T.makeContext()
        let car = Car(name: "Clio", firstRegistrationDate: T.date("2020-01-01"))
        ctx.insert(car)
        let r = OdometerReading(date: T.date("2026-11-01"), mileage: 40_000)
        ctx.insert(r); r.car = car

        var status = ConnectedStatus(fetchedAt: T.date("2026-12-10"))
        status.mileage = 41_235
        let added = try MyRenaultService.apply(status, to: car, context: ctx)
        XCTAssertEqual(added?.mileage, 41_235)
        XCTAssertEqual(added?.source, "myrenault")
        XCTAssertEqual(MyRenaultService.status(of: car), status)

        XCTAssertNil(try MyRenaultService.apply(status, to: car, context: ctx), "même km : pas de doublon")
        XCTAssertEqual(car.readings.count, 2)
        XCTAssertEqual(CarAnalytics.mileageHistory(for: car).first?.source.label, "Relevé My Renault")
    }

    func testSupportedBrands() {
        let car = Car(name: "x", firstRegistrationDate: .now)
        car.brand = "Dacia"
        XCTAssertTrue(MyRenaultService.supports(car))
        car.brand = "Peugeot"
        XCTAssertFalse(MyRenaultService.supports(car))
    }
}
