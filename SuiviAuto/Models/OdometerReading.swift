import Foundation
import SwiftData

@Model
final class OdometerReading {
    var date: Date = Date.now
    var mileage: Int = 0
    /// Origine : vide = saisi à la main ; « myrenault » = remonté par My Renault.
    var source: String = ""
    var car: Car?

    init(date: Date, mileage: Int) {
        self.date = date
        self.mileage = mileage
    }
}
