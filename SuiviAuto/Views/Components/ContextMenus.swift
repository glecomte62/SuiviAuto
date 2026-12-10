import AppKit
import SwiftData
import SwiftUI

/// Menus contextuels (clic droit) partagés. Les feuilles et confirmations sont présentées par `ContentView`
/// via `AppState` (`editing…` / `…ToDelete`).

struct CarContextMenu: View {
    let car: Car
    /// Sélectionne la voiture (et éventuellement un onglet) avant une action qui en dépend.
    let select: (CarTab?) -> Void
    @Environment(AppState.self) private var appState

    var body: some View {
        Button("Modifier…") { appState.editingCar = car }
        Divider()
        Button("Nouvelle intervention…") { select(.interventions); appState.showingNewIntervention = true }
        Button("Nouveau relevé km…") { select(.kilometrage); appState.showingNewReading = true }
        Button("Nouveau plein ou recharge…") { select(.carburant); appState.showingNewFuel = true }
        Divider()
        Button("Interventions") { select(.interventions) }
        Button("Carnet") { select(.carnet) }
        Button("Kilométrage") { select(.kilometrage) }
        Button("Carburant") { select(.carburant) }
        Button("Échéances") { select(.echeances) }
        recallButton
        if !car.plate.isEmpty || !car.vin.isEmpty {
            Divider()
            if !car.plate.isEmpty { Button("Copier la plaque") { Pasteboard.copy(car.plate) } }
            if !car.vin.isEmpty { Button("Copier le VIN") { Pasteboard.copy(car.vin) } }
        }
        Divider()
        Button("Supprimer…", role: .destructive) { appState.carToDelete = car }
    }
}

extension CarContextMenu {
    /// Ouvre la page de rappels du constructeur ; le VIN est copié pour être collé dans son formulaire.
    @ViewBuilder var recallButton: some View {
        let check = RecallCheck.page(brand: car.brand, country: car.country)
        Divider()
        Button(check.acceptsVIN && !car.vin.isEmpty
               ? "Vérifier les rappels (\(check.site), VIN copié)"
               : "Vérifier les rappels sur \(check.site)") {
            if check.acceptsVIN && !car.vin.isEmpty { Pasteboard.copy(car.vin) }
            NSWorkspace.shared.open(check.url)
        }
    }
}

struct GarageContextMenu: View {
    let garage: Garage
    @Environment(AppState.self) private var appState

    var body: some View {
        Button("Modifier…") { appState.editingGarage = garage }
        if !garage.phone.isEmpty || !garage.email.isEmpty || !garage.address.isEmpty {
            Divider()
            if !garage.phone.isEmpty { Button("Copier le téléphone") { Pasteboard.copy(garage.phone) } }
            if !garage.email.isEmpty { Button("Copier l'e-mail") { Pasteboard.copy(garage.email) } }
            if !garage.address.isEmpty { Button("Copier l'adresse") { Pasteboard.copy(garage.address) } }
        }
        Divider()
        Button("Supprimer…", role: .destructive) { appState.garageToDelete = garage }
    }
}

struct InterventionContextMenu: View {
    let intervention: Intervention
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context

    var body: some View {
        Button("Modifier…") { appState.editingIntervention = intervention }
        if intervention.status == .devis {
            Button("Transformer en facture") { convertToInvoice() }
        }
        Divider()
        Button("Copier le titre") { Pasteboard.copy(intervention.displayTitle) }
        Button("Copier le kilométrage") { Pasteboard.copy(String(intervention.mileage)) }
        if !intervention.invoiceNumber.isEmpty {
            Button("Copier le n° de facture") { Pasteboard.copy(intervention.invoiceNumber) }
        }
        Divider()
        Button("Supprimer…", role: .destructive) { appState.interventionToDelete = intervention }
    }

    private func convertToInvoice() {
        let undo = ManualUndo()
        undo.remember(intervention)
        intervention.status = .facture
        do { try DeletionService.saveOrUndo(context, undo: undo) }
        catch { appState.errorMessage = "Enregistrement impossible : \(error.localizedDescription)" }
    }
}

/// Feuilles et confirmations des actions lancées depuis les menus contextuels.
struct ContextMenuActions: ViewModifier {
    let deleteCar: (Car) -> Void
    let deleteGarage: (Garage) -> Void
    let deleteIntervention: (Intervention) -> Void
    @Environment(AppState.self) private var appState

    func body(content: Content) -> some View {
        @Bindable var appState = appState
        content
            .sheet(item: $appState.editingCar) { CarFormView(car: $0) }
            .sheet(item: $appState.editingGarage) { GarageFormView(garage: $0) }
            .sheet(item: $appState.editingIntervention) { i in
                if let car = i.car { InterventionFormView(car: car, intervention: i) }
            }
            .confirmationDialog("Supprimer « \(appState.carToDelete?.name ?? "") » ?",
                                isPresented: Binding(get: { appState.carToDelete != nil },
                                                     set: { if !$0 { appState.carToDelete = nil } }),
                                presenting: appState.carToDelete) { car in
                Button("Supprimer définitivement", role: .destructive) { deleteCar(car) }
            } message: { _ in
                Text("Toutes ses interventions, documents, relevés, règles et échéances seront supprimés.")
            }
            .confirmationDialog("Supprimer « \(appState.garageToDelete?.name ?? "") » ?",
                                isPresented: Binding(get: { appState.garageToDelete != nil },
                                                     set: { if !$0 { appState.garageToDelete = nil } }),
                                presenting: appState.garageToDelete) { garage in
                Button("Supprimer le garage", role: .destructive) { deleteGarage(garage) }
            } message: { garage in
                Text("\(garage.interventions.count) intervention(s) liée(s) garderont le nom du garage. Ses \(garage.contacts.count) contact(s) seront supprimés.")
            }
            .confirmationDialog("Supprimer cette intervention et ses \(appState.interventionToDelete?.documents.count ?? 0) document(s) ?",
                                isPresented: Binding(get: { appState.interventionToDelete != nil },
                                                     set: { if !$0 { appState.interventionToDelete = nil } }),
                                presenting: appState.interventionToDelete) { i in
                Button("Supprimer", role: .destructive) { deleteIntervention(i) }
            }
    }
}
