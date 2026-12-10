import AppKit
import Charts
import SwiftData
import SwiftUI

/// Onglet Carburant : pleins et recharges, consommation, coût au km.
struct FuelView: View {
    let car: Car
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @State private var editing: FuelEntry?
    @State private var deleting: FuelEntry?

    static func defaultEnergy(for car: Car) -> FuelEnergy { car.fuel == .electrique ? .electricite : .carburant }

    var body: some View {
        let tint = Color(hex: car.colorHex)
        let entries = car.fuelEntries.sorted { ($0.date, $0.mileage) > ($1.date, $1.mileage) }
        let energies = FuelEnergy.allCases.filter { e in entries.contains { $0.energy == e } }
        ScrollView {
            VStack(spacing: 14) {
                if entries.isEmpty {
                    ContentUnavailableView {
                        Label("Aucun plein", systemImage: "fuelpump")
                    } description: {
                        Text("Ajoutez vos pleins ou recharges (⌘L) pour suivre la consommation et le coût au km. Sur iPhone : le Raccourci « Plein SuiviAuto » (voir le guide).")
                    } actions: {
                        Button("Nouveau plein") { appState.showingNewFuel = true }.buttonStyle(.borderedProminent)
                    }
                    .padding(.top, 30)
                }
                ForEach(energies) { energy in
                    summary(energy, fills: entries.filter { $0.energy == energy }.map(\.fill), tint: tint)
                }
                if !entries.isEmpty {
                    Card(tint: tint) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Historique").font(.headline)
                            ForEach(entries) { e in
                                row(e)
                                Divider()
                            }
                            Text("Clic pour modifier · clic droit pour copier ou supprimer")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .padding(14)
        }
        .toolbar {
            ToolbarItemGroup {
                Button { FuelShortcutImporter.importNow(context: context, appState: appState) } label: {
                    Label("Importer les pleins de l'iPhone", systemImage: "iphone.and.arrow.forward")
                }
                .help("Importer les pleins saisis avec le Raccourci iPhone")
                Button { appState.showingNewFuel = true } label: { Label("Nouveau plein", systemImage: "plus") }
                    .help("Nouveau plein ou recharge (⌘L)")
            }
        }
        .sheet(item: $editing) { FuelFormView(car: car, entry: $0).tracksSheetPresentation() }
        .confirmationDialog("Supprimer ce \(deleting?.energy == .electricite ? "recharge" : "plein") ?",
                            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            presenting: deleting) { e in
            Button("Supprimer", role: .destructive) {
                deleting = nil
                DispatchQueue.main.async { remove(e) }
            }
        } message: { e in Text("\(Fmt.date(e.date)) · \(Fmt.km(e.mileage))") }
    }

    // MARK: - Synthèse

    private func summary(_ energy: FuelEnergy, fills: [FuelFill], tint: Color) -> some View {
        let segments = FuelStats.segments(fills)
        let year = Calendar.current.component(.year, from: .now)
        return Card(tint: tint) {
            VStack(alignment: .leading, spacing: 10) {
                Label(energy == .carburant ? "Carburant" : "Recharges électriques", systemImage: energy.symbol)
                    .font(.headline)
                HStack(spacing: 14) {
                    metric("Consommation moyenne",
                           FuelStats.averagePer100km(segments).map { "\(NumberInput.editString($0, maxFractionDigits: 1)) \(energy.unit)/100" } ?? "—")
                    metric("Coût au km",
                           FuelStats.centsPerKm(segments).map { "\(NumberInput.editString($0, maxFractionDigits: 1)) c€" } ?? "—")
                    metric("Prix moyen",
                           FuelStats.averageUnitPrice(fills).map { "\(NumberInput.editString($0)) €/\(energy.unit)" } ?? "—")
                    metric("Dépensé en \(String(year))", Money.format(cents: FuelStats.totalCents(fills, year: year)))
                }
                if segments.count >= 2 {
                    Chart(Array(segments.enumerated()), id: \.offset) { _, s in
                        BarMark(x: .value("Date", s.toDate, unit: .day), y: .value("\(energy.unit)/100 km", s.per100km))
                            .foregroundStyle(tint.gradient)
                            .cornerRadius(3)
                    }
                    .chartYAxisLabel("\(energy.unit)/100 km")
                    .frame(height: 160)
                } else {
                    Text("La consommation s'affiche à partir de deux pleins complets.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3.bold()).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Lignes

    private func row(_ e: FuelEntry) -> some View {
        Button { editing = e } label: {
            HStack(spacing: 10) {
                Image(systemName: e.energy.symbol).foregroundStyle(.secondary).frame(width: 20)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(Fmt.date(e.date))
                        if !e.isFull { StatusPill(text: "partiel", color: .gray) }
                        if e.importKey != nil {
                            Image(systemName: "iphone").font(.caption).foregroundStyle(.secondary).help("Saisi sur l'iPhone")
                        }
                    }
                    Text([Fmt.km(e.mileage), e.station.isEmpty ? nil : e.station].compactMap { $0 }.joined(separator: " · "))
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text("\(NumberInput.editString(e.quantity, maxFractionDigits: 2)) \(e.energy.unit)").monospacedDigit()
                    if let price = e.unitPrice {
                        Text("\(NumberInput.editString(price)) €/\(e.energy.unit)").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Text(e.totalCents.map { Money.format(cents: $0) } ?? "—")
                    .fontWeight(.medium).monospacedDigit().frame(minWidth: 70, alignment: .trailing)
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Modifier…") { editing = e }
            Button("Copier le kilométrage") { Pasteboard.copy(String(e.mileage)) }
            if let cents = e.totalCents { Button("Copier le montant") { Pasteboard.copy(Money.editString(cents: cents)) } }
            Divider()
            Button("Supprimer…", role: .destructive) { deleting = e }
        }
    }

    private func remove(_ e: FuelEntry) {
        do { try DeletionService.deleteRecord(e, in: context) }
        catch { appState.errorMessage = "Suppression impossible : \(error.localizedDescription)" }
    }
}

/// Saisie d'un plein (⌘L), message d'information et import automatique des pleins de l'iPhone
/// (au lancement et à chaque retour dans l'app).
struct FuelActions: ViewModifier {
    let selectedCar: Car?
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context

    func body(content: Content) -> some View {
        content
            .onChange(of: appState.showingNewFuel) { _, shown in
                if shown && selectedCar == nil {
                    appState.showingNewFuel = false
                    appState.errorMessage = "Sélectionnez d'abord une voiture dans la barre latérale."
                }
            }
            .sheet(isPresented: Binding(get: { appState.showingNewFuel && selectedCar != nil },
                                        set: { appState.showingNewFuel = $0 })) {
                if let car = selectedCar { FuelFormView(car: car) }
            }
            .alert("SuiviAuto", isPresented: Binding(get: { appState.noticeMessage != nil },
                                                     set: { if !$0 { appState.noticeMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(appState.noticeMessage ?? "")
            }
            .task {
                guard !SuiviAutoApp.isRunningTests else { return }
                FuelShortcutImporter.importNow(context: context, appState: appState, silent: true)
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                guard !SuiviAutoApp.isRunningTests, !appState.isPresentingSheet else { return }
                FuelShortcutImporter.importNow(context: context, appState: appState, silent: true)
            }
    }
}
