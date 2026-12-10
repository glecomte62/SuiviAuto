import XCTest
@testable import SuiviAuto

final class FuelStatsTests: XCTestCase {
    func fill(_ date: String, _ km: Int, _ q: Double, _ cents: Int? = nil, full: Bool = true) -> FuelFill {
        FuelFill(date: T.date(date), km: km, quantity: q, totalCents: cents, isFull: full)
    }

    func testFullToFullSegments() {
        let s = FuelStats.segments([
            fill("2026-01-01", 10_000, 40, 7_000),
            fill("2026-01-10", 10_600, 36, 6_300),
            fill("2026-01-20", 11_100, 30, 5_400),
        ])
        XCTAssertEqual(s.count, 2)
        XCTAssertEqual(s[0].distance, 600)
        XCTAssertEqual(s[0].per100km, 6, accuracy: 0.001)
        XCTAssertEqual(s[1].per100km, 6, accuracy: 0.001)
        XCTAssertEqual(FuelStats.averagePer100km(s)!, 6, accuracy: 0.001)
        XCTAssertEqual(FuelStats.centsPerKm(s)!, Double(6_300 + 5_400) / 1_100, accuracy: 0.001)
    }

    func testPartialFillsAccumulateUntilNextFull() {
        let s = FuelStats.segments([
            fill("2026-01-01", 10_000, 40),
            fill("2026-01-05", 10_300, 10, full: false),
            fill("2026-01-10", 10_800, 38),
        ])
        XCTAssertEqual(s.count, 1)
        XCTAssertEqual(s[0].quantity, 48)
        XCTAssertEqual(s[0].per100km, 6, accuracy: 0.001)
        XCTAssertNil(s[0].totalCents, "montants inconnus : pas de coût")
    }

    func testPartialBeforeFirstFullIsIgnoredAndUnsortedInputIsSorted() {
        let s = FuelStats.segments([
            fill("2026-02-01", 10_500, 30),
            fill("2025-12-20", 9_800, 20, full: false),
            fill("2026-01-01", 10_000, 40),
        ])
        XCTAssertEqual(s.map(\.distance), [500])
    }

    func testZeroDistanceIgnored() {
        XCTAssertTrue(FuelStats.segments([fill("2026-01-01", 10_000, 40), fill("2026-01-01", 10_000, 5)]).isEmpty)
        XCTAssertNil(FuelStats.averagePer100km([]))
    }

    func testAverageUnitPriceAndYearTotal() {
        let fills = [fill("2025-12-30", 1, 10, 1_800), fill("2026-01-02", 2, 30, 5_100), fill("2026-01-03", 3, 5)]
        XCTAssertEqual(FuelStats.averageUnitPrice(fills)!, 69.0 / 40, accuracy: 0.0001)
        XCTAssertEqual(FuelStats.totalCents(fills, year: 2026), 5_100)
        XCTAssertEqual(FuelStats.totalCents(quantity: 35.27, unitPrice: 1.789), 6_310)
    }
}
