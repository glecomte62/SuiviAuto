import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @Query(sort: \Car.createdAt) private var cars: [Car]
    @Query private var garages: [Garage]

    @State private var selection: SidebarItem? = .dashboard
    @State private var selectedIntervention: Intervention?
    @State private var carTab: CarTab = .interventions
    @State private var rescheduleTask: Task<Void, Never>?

    private var selectedCar: Car? {
        if case .car(let car) = selection { return car }
        return nil
    }

    private var selectedGarage: Garage? {
        if case .garage(let garage) = selection { return garage }
        return nil
    }

    var body: some View {
        @Bindable var appState = appState
        NavigationSplitView {
            SidebarView(cars: cars, garages: GarageService.sorted(garages), selection: $selection, carTab: $carTab)
                .navigationSplitViewColumnWidth(min: 200, ideal: 230)
        } content: {
            Group {
                if let car = selectedCar {
                    CarContentView(car: car, tab: $carTab, selectedIntervention: $selectedIntervention,
                                   onDeleteCar: { delete(car) })
                } else if let garage = selectedGarage {
                    GarageContentView(garage: garage, onDelete: { delete(garage) })
                } else {
                    DueListView(items: DueAggregator.items(for: cars), cars: cars, onOpen: open)
                }
            }
            .navigationSplitViewColumnWidth(min: 340, ideal: 420)
        } detail: {
            if let car = selectedCar {
                if carTab == .interventions || carTab == .carnet, let i = selectedIntervention, i.car == car {
                    InterventionDetailView(intervention: i, onDelete: { delete(i) })
                        .id(i.persistentModelID)
                } else {
                    CarSummaryView(car: car, onOpenGarage: { selection = .garage($0) })
                }
            } else if let garage = selectedGarage {
                GarageInterventionsView(garage: garage)
            } else {
                DashboardChartsView(cars: cars, onOpen: open)
            }
        }
        .toolbar {
            ToolbarItem {
                Button { DocumentImportPanel.choose(appState: appState) } label: {
                    Label("Importer des documents", systemImage: "square.and.arrow.down.on.square")
                }
                .help("Importer des documents (⇧⌘I)")
                .disabled(appState.isPresentingSheet)
            }
        }
        // Dépôt n'importe où dans la fenêtre : les zones de dépôt plus profondes (photo de la voiture,
        // pièces jointes, documents du véhicule) gardent la priorité. Ignoré si une feuille est ouverte.
        .dropDestination(for: URL.self) { urls, _ in
            let files = urls.filter(\.isFileURL)
            guard !files.isEmpty, !appState.isPresentingSheet else { return false }
            appState.importURLs = files
            return true
        }
        .onChange(of: selection) { selectedIntervention = nil }
        // Une sélection d'un onglet peut être absente de l'autre (ex. un devis n'est pas dans le carnet).
        // L'onglet Interventions contient toutes les interventions : la sélection y est gardée
        // (ouverture d'une facture depuis l'historique km).
        .onChange(of: carTab) { _, tab in if tab != .interventions { selectedIntervention = nil } }
        .onChange(of: appState.showingNewIntervention) { _, shown in
            if shown && selectedCar == nil {
                appState.showingNewIntervention = false
                appState.errorMessage = "Sélectionnez d'abord une voiture dans la barre latérale."
            }
        }
        .onChange(of: appState.showingNewReading) { _, shown in
            if shown && selectedCar == nil {
                appState.showingNewReading = false
                appState.errorMessage = "Sélectionnez d'abord une voiture dans la barre latérale."
            }
        }
        .sheet(isPresented: $appState.showingNewCar) {
            CarFormView(car: nil) { newCar in selection = .car(newCar) }
        }
        .sheet(isPresented: $appState.showingNewGarage) {
            GarageFormView(garage: nil) { newGarage in selection = .garage(newGarage) }
        }
        .sheet(isPresented: Binding(get: { appState.showingNewIntervention && selectedCar != nil },
                                    set: { appState.showingNewIntervention = $0 })) {
            if let car = selectedCar { InterventionFormView(car: car, intervention: nil) }
        }
        .sheet(isPresented: Binding(get: { appState.showingNewReading && selectedCar != nil },
                                    set: { appState.showingNewReading = $0 })) {
            if let car = selectedCar { ReadingFormView(car: car) }
        }
        .modifier(FuelActions(selectedCar: selectedCar))
        .modifier(ContextMenuActions(deleteCar: delete, deleteGarage: delete, deleteIntervention: delete))
        .sheet(isPresented: Binding(get: { appState.importURLs != nil },
                                    set: { if !$0 { appState.importURLs = nil } })) {
            if let urls = appState.importURLs {
                DocumentImportView(urls: urls, defaultCar: selectedCar?.uuid)
            }
        }
        .alert("Erreur", isPresented: Binding(get: { appState.errorMessage != nil },
                                               set: { if !$0 { appState.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(appState.errorMessage ?? "")
        }
        .task {
            guard !SuiviAutoApp.isRunningTests else { return }
            await NotificationScheduler.requestAuthorization()
            reschedule()
        }
        .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave)) { _ in
            guard !SuiviAutoApp.isRunningTests else { return }
            reschedule()
        }
    }

    /// Une seule replanification à la fois : la précédente est annulée et attendue avant de recommencer.
    private func reschedule() {
        let previous = rescheduleTask
        previous?.cancel()
        rescheduleTask = Task {
            await previous?.value
            guard !Task.isCancelled else { return }
            await NotificationScheduler.reschedule(context: context)
        }
    }

    /// Ouvre une voiture sur un onglet (depuis le tableau de bord).
    private func open(_ car: Car, tab: CarTab) {
        selection = .car(car)
        carTab = tab
    }

    /// On désélectionne d'abord, puis on supprime au tour suivant pour ne pas afficher un objet supprimé.
    private func delete(_ intervention: Intervention) {
        selectedIntervention = nil
        DispatchQueue.main.async {
            do { try DeletionService.delete(intervention, in: context) }
            catch { appState.errorMessage = "Suppression impossible : \(error.localizedDescription)" }
        }
    }

    private func delete(_ garage: Garage) {
        selection = .dashboard
        DispatchQueue.main.async {
            do { try GarageService.delete(garage, in: context) }
            catch { appState.errorMessage = "Suppression impossible : \(error.localizedDescription)" }
        }
    }

    private func delete(_ car: Car) {
        selectedIntervention = nil
        selection = .dashboard
        carTab = .interventions
        DispatchQueue.main.async {
            do { try DeletionService.delete(car, in: context) }
            catch { appState.errorMessage = "Suppression impossible : \(error.localizedDescription)" }
        }
    }
}
