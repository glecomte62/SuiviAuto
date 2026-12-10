import SwiftData
import XCTest
@testable import SuiviAuto

final class MileageHistoryTests: XCTestCase {
    var ctx: ModelContext!
    var car: Car!

    override func setUpWithError() throws {
        ctx = try T.makeContext()
        car = Car(name: "Clio test", firstRegistrationDate: T.date("2020-01-01"))
        ctx.insert(car)
    }

    @discardableResult
    func reading(_ date: String, _ km: Int) -> OdometerReading {
        let r = OdometerReading(date: T.date(date), mileage: km)
        ctx.insert(r); r.car = car
        return r
    }

    @discardableResult
    func invoice(_ date: String, _ km: Int, status: InterventionStatus = .facture) -> Intervention {
        let i = Intervention(date: T.date(date), mileage: km, kind: .entretien, status: status)
        ctx.insert(i); i.car = car
        return i
    }

    func testMergesSourcesMostRecentFirstWithDeltas() {
        car.purchaseDate = T.date("2024-01-01"); car.purchaseMileage = 30_000
        let r = reading("2025-06-01", 41_000)
        let i = invoice("2025-01-15", 35_500)

        let h = CarAnalytics.mileageHistory(for: car)
        XCTAssertEqual(h.map(\.km), [41_000, 35_500, 30_000])
        XCTAssertEqual(h.map(\.delta), [5_500, 5_500, nil])
        XCTAssertEqual(h[0].source, .reading(r))
        XCTAssertEqual(h[1].source, .invoice(i))
        XCTAssertEqual(h[2].source, .purchase)
    }

    func testQuotesAreIgnored() {
        invoice("2025-01-15", 35_500, status: .devis)
        XCTAssertTrue(CarAnalytics.mileageHistory(for: car).isEmpty)
    }

    func testSameDayOrderedByKmLikeEstimator() {
        reading("2025-06-01", 41_200)
        invoice("2025-06-01", 41_000)
        let h = CarAnalytics.mileageHistory(for: car)
        XCTAssertEqual(h.map(\.km), [41_200, 41_000])
        XCTAssertEqual(h.map(\.delta), [200, nil])
    }

    func testIDsAreUnique() {
        reading("2025-06-01", 41_000)
        reading("2025-06-02", 41_100)
        invoice("2025-06-01", 41_000)
        let ids = CarAnalytics.mileageHistory(for: car).map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
    }
}
