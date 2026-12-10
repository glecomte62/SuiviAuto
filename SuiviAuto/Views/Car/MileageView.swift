import Charts
import SwiftData
import SwiftUI

struct MileageView: View {
    let car: Car
    /// Ouvre une facture dans l'onglet Interventions.
    let onOpenIntervention: (Intervention) -> Void
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @State private var editingReading: OdometerReading?
    @State private var editingFuel: FuelEntry?
    @State private var readingToDelete: OdometerReading?
    @State private var chartDate: Date?

    var body: some View {
        let estimator = CarAnalytics.estimator(for: car)
        let history = CarAnalytics.mileageHistory(for: car)
        let tint = Color(hex: car.colorHex)
        ScrollView {
            VStack(spacing: 14) {
                Card(tint: tint) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Kilométrage estimé aujourd'hui").font(.caption).foregroundStyle(.secondary)
                            Text(estimator.estimatedCurrentMileage.map(Fmt.km) ?? "—")
                                .font(.system(size: 28, weight: .bold, design: .rounded)).monospacedDigit()
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("Moyenne").font(.caption).foregroundStyle(.secondary)
                            Text(estimator.kmPerDay.flatMap { $0 > 0 ? "\(Fmt.km(Int(($0 * 365).rounded()))) / an" : nil } ?? "—")
                                .font(.title3.bold()).monospacedDigit()
                        }
                    }
                }

                if history.count >= 2 {
                    Card(tint: tint) { chart(history, tint: tint) }
                }

                Card(tint: tint) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Historique des kilométrages").font(.headline)
                            Spacer()
                            Button { appState.showingNewReading = true } label: { Label("Nouveau relevé", systemImage: "plus") }
                                .help("⌘K")
                        }
                        if history.isEmpty {
                            Text("Aucun kilométrage. Ajoutez un relevé : les kilométrages des factures et de l'achat apparaissent aussi ici.")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                        ForEach(history) { entry in
                            row(entry)
                            Divider()
                        }
                        if !history.isEmpty {
                            Text("Clic pour ouvrir · clic droit pour copier ou supprimer")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .padding(14)
        }
        .sheet(item: $editingReading) { ReadingFormView(car: car, reading: $0).tracksSheetPresentation() }
        .sheet(item: $editingFuel) { FuelFormView(car: car, entry: $0).tracksSheetPresentation() }
        .confirmationDialog("Supprimer le relevé du \(readingToDelete.map { Fmt.date($0.date) } ?? "") ?",
                            isPresented: Binding(get: { readingToDelete != nil }, set: { if !$0 { readingToDelete = nil } }),
                            presenting: readingToDelete) { r in
            Button("Supprimer", role: .destructive) {
                readingToDelete = nil
                DispatchQueue.main.async { remove(r) }
            }
        } message: { r in Text(Fmt.km(r.mileage)) }
    }

    // MARK: - Graphique

    private func chart(_ history: [MileageHistoryEntry], tint: Color) -> some View {
        let selected = chartDate.flatMap { nearest(to: $0, in: history) }
        return Chart {
            ForEach(history) { e in
                LineMark(x: .value("Date", e.date), y: .value("Km", e.km))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(tint.gradient)
                PointMark(x: .value("Date", e.date), y: .value("Km", e.km))
                    .foregroundStyle(by: .value("Origine", e.source.kindLabel))
                    .symbolSize(selected?.id == e.id ? 120 : 40)
            }
            if let selected {
                RuleMark(x: .value("Date", selected.date))
                    .foregroundStyle(.secondary.opacity(0.4))
                    .annotation(position: .top, overflowResolution: .init(x: .fit, y: .disabled)) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(Fmt.km(selected.km)).font(.caption.bold()).monospacedDigit()
                            Text("\(Fmt.date(selected.date)) · \(selected.source.label)")
                                .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .padding(5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(.background).shadow(radius: 2))
                    }
            }
        }
        .chartForegroundStyleScale(["Relevé": Color.teal, "Facture": Color.blue, "Plein": Color.green, "Achat": Color.orange])
        .chartOverlay { proxy in
            GeometryReader { geo in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    // Survol : info-bulle du point le plus proche ; clic : ouvre ce point.
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let location): chartDate = date(at: location, proxy: proxy, geo: geo)
                        case .ended: chartDate = nil
                        }
                    }
                    .onTapGesture { location in
                        guard let date = date(at: location, proxy: proxy, geo: geo),
                              let nearest = nearest(to: date, in: history) else { return }
                        open(nearest)
                    }
            }
        }
        .frame(height: 220)
        .help("Survolez pour voir un relevé, cliquez pour l'ouvrir")
    }

    private func date(at location: CGPoint, proxy: ChartProxy, geo: GeometryProxy) -> Date? {
        guard let plotFrame = proxy.plotFrame else { return nil }
        return proxy.value(atX: location.x - geo[plotFrame].origin.x)
    }

    private func nearest(to date: Date, in history: [MileageHistoryEntry]) -> MileageHistoryEntry? {
        history.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }

    // MARK: - Historique

    private func row(_ entry: MileageHistoryEntry) -> some View {
        Button { open(entry) } label: {
            HStack(spacing: 10) {
                Image(systemName: entry.source.symbol)
                    .foregroundStyle(.secondary)
                    .frame(width: 20)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(Fmt.date(entry.date))
                    Text(entry.source.label).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                if let delta = entry.delta {
                    Text(delta >= 0 ? "+\(Fmt.km(delta))" : "−\(Fmt.km(-delta))")
                        .font(.caption).monospacedDigit()
                        .foregroundStyle(delta >= 0 ? Color.secondary : Color.orange)
                        .help(delta >= 0 ? "Parcourus depuis le point précédent" : "Inférieur au point précédent : à vérifier")
                }
                Text(Fmt.km(entry.km)).monospacedDigit().fontWeight(.medium)
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(openHelp(entry.source))
        .contextMenu {
            Button(openHelp(entry.source)) { open(entry) }
            Button("Copier le kilométrage") { Pasteboard.copy(String(entry.km)) }
            if case .reading(let r) = entry.source {
                Divider()
                Button("Supprimer le relevé…", role: .destructive) { readingToDelete = r }
            }
        }
    }

    private func openHelp(_ source: MileageSource) -> String {
        switch source {
        case .reading: "Modifier le relevé"
        case .invoice: "Ouvrir la facture"
        case .fuel: "Modifier le plein"
        case .purchase: "Modifier la voiture (achat)"
        }
    }

    private func open(_ entry: MileageHistoryEntry) {
        switch entry.source {
        case .reading(let r): editingReading = r
        case .invoice(let i): onOpenIntervention(i)
        case .fuel(let f): editingFuel = f
        case .purchase: appState.editingCar = car
        }
    }

    private func remove(_ reading: OdometerReading) {
        do { try DeletionService.deleteRecord(reading, in: context) }
        catch { appState.errorMessage = "Suppression impossible : \(error.localizedDescription)" }
    }
}

private extension MileageSource {
    /// Légende du graphique.
    var kindLabel: String {
        switch self {
        case .reading: "Relevé"
        case .invoice: "Facture"
        case .fuel: "Plein"
        case .purchase: "Achat"
        }
    }
}
