import AppKit
import SwiftData
import SwiftUI

/// Documents rangés dans la fiche voiture (carte grise…) : ouvrir, ajouter, supprimer.
struct VehicleDocumentsCard: View {
    let car: Car
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @State private var importing = false
    @State private var deleting: StoredDocument?

    var body: some View {
        Card(tint: Color(hex: car.colorHex)) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Documents du véhicule", systemImage: "folder.fill").font(.headline)
                    Spacer()
                    Button { importing = true } label: { Label("Ajouter…", systemImage: "plus") }
                }
                if car.documents.isEmpty {
                    Text("Carte grise, certificat de conformité… (glissez un fichier ici)")
                        .font(.caption).foregroundStyle(.secondary)
                }
                ForEach(car.documents.sorted { $0.addedAt < $1.addedAt }) { doc in
                    HStack {
                        Image(systemName: doc.kind == .pdf ? "doc.richtext.fill" : "photo.fill")
                        Text(doc.label.isEmpty ? doc.originalName : "\(doc.label) — \(doc.originalName)")
                            .lineLimit(1).truncationMode(.middle)
                        Spacer()
                        Button { NSWorkspace.shared.open(DocumentStore.shared.url(for: doc)) } label: {
                            Label("Ouvrir", systemImage: "arrow.up.forward.square")
                        }
                        .buttonStyle(.borderless)
                        Button(role: .destructive) { deleting = doc } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Supprimer \(doc.originalName)")
                    }
                }
            }
        }
        .dropDestination(for: URL.self) { urls, _ in add(urls); return true }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf, .jpeg, .png, .heic],
                      allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { add(urls) }
        }
        .confirmationDialog("Supprimer « \(deleting?.originalName ?? "") » ?",
                            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            presenting: deleting) { doc in
            Button("Supprimer", role: .destructive) {
                deleting = nil
                do { try DeletionService.delete(doc, in: context) }
                catch { appState.errorMessage = "Suppression impossible : \(error.localizedDescription)" }
            }
        }
    }

    private func add(_ urls: [URL]) {
        do {
            let rejected = try VehicleDocuments.add(urls: urls, to: car, in: context)
            if !rejected.isEmpty { appState.errorMessage = rejected.joined(separator: "\n") }
        } catch {
            appState.errorMessage = "Ajout impossible : \(error.localizedDescription)"
        }
    }
}
