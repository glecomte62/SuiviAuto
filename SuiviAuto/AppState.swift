import Foundation
import Observation

@Observable
final class AppState {
    var showingNewCar = false
    var showingNewIntervention = false
    var showingNewReading = false
    var showingNewGarage = false
    var errorMessage: String?
    /// Feuilles ouvertes localement par les vues (voir `tracksSheetPresentation()`).
    var localSheetCount = 0
    /// Fichiers ou dossiers à importer : la feuille d'import groupé est affichée tant que ce n'est pas nil.
    var importURLs: [URL]? = nil

    var isPresentingSheet: Bool {
        showingNewCar || showingNewIntervention || showingNewReading || showingNewGarage || importURLs != nil
            || localSheetCount > 0
    }

    init(errorMessage: String? = nil) {
        self.errorMessage = errorMessage
    }
}
