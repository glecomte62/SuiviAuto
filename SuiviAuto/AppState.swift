import Foundation
import Observation

@Observable
final class AppState {
    var showingNewCar = false
    var showingNewIntervention = false
    var showingNewReading = false
    var showingNewGarage = false
    var showingNewFuel = false
    var errorMessage: String?
    /// Message d'information (ex. rapport d'import des pleins de l'iPhone).
    var noticeMessage: String?
    /// Feuilles ouvertes localement par les vues (voir `tracksSheetPresentation()`).
    var localSheetCount = 0
    /// Fichiers ou dossiers à importer : la feuille d'import groupé est affichée tant que ce n'est pas nil.
    var importURLs: [URL]? = nil
    /// Actions lancées par les menus contextuels (clic droit), présentées par `ContentView`.
    var editingCar: Car?
    var editingGarage: Garage?
    var editingIntervention: Intervention?
    var carToDelete: Car?
    var garageToDelete: Garage?
    var interventionToDelete: Intervention?

    var isPresentingSheet: Bool {
        showingNewCar || showingNewIntervention || showingNewReading || showingNewGarage || showingNewFuel || importURLs != nil
            || editingCar != nil || editingGarage != nil || editingIntervention != nil
            || localSheetCount > 0
    }

    init(errorMessage: String? = nil) {
        self.errorMessage = errorMessage
    }
}
