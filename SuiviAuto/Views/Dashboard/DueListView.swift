import AppKit
import SwiftUI

struct DueListView: View {
    let items: [DueItem]
    let cars: [Car]
    /// Ouvre la voiture sur un onglet.
    let onOpen: (Car, CarTab) -> Void
    @Environment(AppState.self) private var appState

    private var hasCars: Bool { !cars.isEmpty }

    var body: some View {
        let cards = cars.compactMap { car -> (car: Car, insurance: CarIdentity.Insurance, doc: StoredDocument)? in
            let estimator = CarAnalytics.estimator(for: car)
            guard let ins = CarIdentity.insurance(of: car, estimator: estimator, now: .now, calendar: .current),
                  let doc = ins.document else { return nil }
            return (car, ins, doc)
        }
        List {
            if !cards.isEmpty {
                Section("Cartes d'assurance") {
                    ForEach(cards, id: \.car.persistentModelID) { card in
                        InsuranceCardRow(car: card.car, insurance: card.insurance, document: card.doc)
                    }
                }
            }
            let urgent = items.filter { $0.status != .ok }
            let later = items.filter { $0.status == .ok }
            if !urgent.isEmpty {
                Section("À surveiller") {
                    ForEach(urgent) { row($0) }
                }
            }
            if !later.isEmpty {
                Section("Plus tard") {
                    ForEach(later) { row($0) }
                }
            }
        }
        .navigationTitle("Prochaines échéances")
        .overlay {
            if !hasCars {
                ContentUnavailableView {
                    Label("Aucune voiture", systemImage: "car.2.fill")
                } description: {
                    Text("Ajoutez votre première voiture pour suivre son entretien.")
                } actions: {
                    Button("Ajouter une voiture") { appState.showingNewCar = true }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
    }

    private func row(_ item: DueItem) -> some View {
        let car = cars.first { $0.uuid == item.carUUID }
        return Button { if let car { onOpen(car, item.tab) } } label: {
            HStack {
                DueItemRow(item: item)
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Ouvrir dans l'onglet \(item.tab.label) de \(item.carName)")
        .contextMenu {
            if let car {
                Button("Ouvrir \(item.tab.label)") { onOpen(car, item.tab) }
                Button("Kilométrage de \(car.name)") { onOpen(car, .kilometrage) }
                Button("Carburant de \(car.name)") { onOpen(car, .carburant) }
            }
        }
    }
}

/// Ligne « carte d'assurance » : assureur, échéance et ouverture du document joint.
struct InsuranceCardRow: View {
    let car: Car
    let insurance: CarIdentity.Insurance
    let document: StoredDocument

    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(Color(hex: car.colorHex).gradient).frame(width: 12, height: 12)
            if let asset = insurance.logoAsset { LogoImage(asset: asset, size: 22) }
            VStack(alignment: .leading, spacing: 2) {
                Text(insurance.insurer).fontWeight(.semibold)
                Text([car.name, insurance.watched.dueDate.map { "jusqu'au \(Fmt.date($0))" }].compactMap { $0 }
                        .joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button { NSWorkspace.shared.open(DocumentStore.shared.url(for: document)) } label: {
                Label("Carte d'assurance", systemImage: "doc.text.fill")
            }
            .controlSize(.small)
            .help("Ouvrir \(document.originalName)")
        }
        .padding(.vertical, 3)
    }
}
