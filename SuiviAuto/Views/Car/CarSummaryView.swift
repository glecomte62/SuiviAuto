import SwiftUI

/// Colonne de détail d'une voiture quand aucune intervention n'est sélectionnée.
struct CarSummaryView: View {
    let car: Car

    var body: some View {
        let tint = Color(hex: car.colorHex)
        let items = DueAggregator.items(for: car)
        let year = Calendar.current.component(.year, from: .now)
        let spent = CostSummary.total(CarAnalytics.costEntries(for: [car]), year: year)
        let km = CarAnalytics.estimator(for: car).estimatedCurrentMileage
        let lineSpending = CarAnalytics.lineSpending(for: car)

        ScrollView {
            VStack(spacing: 16) {
                CarPhotoView(car: car)
                Card(tint: tint) {
                    HStack(spacing: 16) {
                        HStack(spacing: 12) {
                            if let asset = BrandCatalog.logoName(for: car.brand) { LogoImage(asset: asset, size: 36) }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(car.name).font(.title.bold())
                                Text([car.brand, car.modelName, car.plate].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                    }
                }
                HStack(spacing: 14) {
                    StatTile(title: "Km estimé", value: km.map(Fmt.km) ?? "—", symbol: "speedometer", tint: tint)
                    StatTile(title: "Dépenses \(String(year))", value: Money.format(cents: spent), symbol: "eurosign.circle.fill", tint: .pink)
                }
                if let text = lineSpending.text {
                    Card(tint: .pink) {
                        VStack(alignment: .leading, spacing: 4) {
                            Label("Pièces et main-d'œuvre (HT)", systemImage: "list.bullet.rectangle.portrait").font(.headline)
                            Text(text).monospacedDigit()
                            if lineSpending.invoicesWithoutLines > 0 {
                                let n = lineSpending.invoicesWithoutLines, s = n > 1 ? "s" : ""
                                Text("\(n) facture\(s) sans détail non comptée\(s).").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                Card(tint: tint) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Échéances").font(.headline)
                        ForEach(items) { item in
                            DueItemRow(item: item, showCar: false)
                            Divider()
                        }
                    }
                }
            }
            .padding(20)
        }
    }
}
