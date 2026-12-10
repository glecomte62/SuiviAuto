import AppKit
import QuickLookThumbnailing
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Choix des fichiers ou dossiers à importer (menu Fichier et barre d'outils).
enum DocumentImportPanel {
    @MainActor
    static func choose(appState: AppState) {
        guard !appState.isPresentingSheet else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.pdf, .jpeg, .png, .heic, .folder]
        panel.message = "Choisissez des documents ou un dossier"
        panel.prompt = "Importer"
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }
        appState.importURLs = panel.urls
    }
}

/// Feuille d'import groupé : lecture des fichiers, tableau modifiable, puis import en un seul enregistrement.
struct DocumentImportView: View {
    let urls: [URL]
    let defaultCar: UUID?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Car.createdAt) private var cars: [Car]
    @Query private var garages: [Garage]

    @State private var session = DocumentImportSession()
    @State private var isPreparing = true
    @State private var summaryText: String?
    @State private var errorMessage: String?

    private var isBusy: Bool { isPreparing || session.isReading }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            table
            footer
        }
        .padding(20)
        .frame(minWidth: 1100, idealWidth: 1240, minHeight: 520, idealHeight: 680)
        .task { await begin() }
        .onDisappear { session.close() }
        .alert("Import terminé", isPresented: Binding(get: { summaryText != nil },
                                                      set: { if !$0 { summaryText = nil } })) {
            Button("OK") { dismiss() }
        } message: {
            Text(summaryText ?? "")
        }
        .alert("L'import a échoué", isPresented: Binding(get: { errorMessage != nil },
                                                         set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: - En-tête et pied

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Text("Importer des documents").font(.title2.bold())
                Spacer()
                if isPreparing {
                    ProgressView().controlSize(.small)
                    Text("Préparation…").foregroundStyle(.secondary)
                } else if session.isReading {
                    ProgressView(value: Double(session.processed), total: Double(max(session.total, 1)))
                        .frame(width: 200)
                    Text("Lecture \(session.processed) / \(session.total)")
                        .monospacedDigit().foregroundStyle(.secondary)
                    Button("Arrêter") { session.stop() }
                }
            }
            if let message = session.collectMessage {
                Label(message, systemImage: "info.circle").font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var footer: some View {
        HStack {
            Text("\(session.importableCount) à importer · \(session.blockedCount) à compléter")
                .monospacedDigit().foregroundStyle(.secondary)
            Button("Tout cocher") { setAllSelected(true) }.disabled(session.candidates.isEmpty)
            Button("Tout décocher") { setAllSelected(false) }.disabled(session.candidates.isEmpty)
            Spacer()
            Button("Annuler", role: .cancel) { dismiss() }
                .keyboardShortcut(.cancelAction)
            Button("Importer") { runImport() }
                .keyboardShortcut(.defaultAction)
                .disabled(session.importableCount == 0 || isBusy)
        }
    }

    // MARK: - Tableau

    private var table: some View {
        Table(session.candidates) {
            // Case et miniature dans la même colonne (un tableau accepte au plus 10 colonnes par groupe).
            TableColumn("") { (c: ImportCandidate) in
                HStack(spacing: 6) {
                    Toggle("Importer", isOn: binding(c).isSelected).labelsHidden()
                        .help("Importer cette ligne")
                    ImportFileThumbnail(url: c.fileURL)
                }
            }
            .width(62)
            TableColumn("Fichier") { (c: ImportCandidate) in
                Text(c.fileName).lineLimit(2).truncationMode(.middle).help(c.fileURL.path)
            }
            .width(min: 90, ideal: 140)
            TableColumn("Type") { (c: ImportCandidate) in
                Picker("Type", selection: binding(c).type) {
                    ForEach(ImportDocumentType.allCases) { Label($0.label, systemImage: $0.symbol).tag($0) }
                }
                .labelsHidden()
            }
            .width(min: 120, ideal: 160)
            TableColumn("Voiture") { (c: ImportCandidate) in
                carCell(c)
            }
            .width(min: 120, ideal: 150)
            TableColumn("Date") { (c: ImportCandidate) in
                dateCell(c)
            }
            .width(min: 100, ideal: 120)
            TableColumn("Km") { (c: ImportCandidate) in
                if usesMileage(c.type) {
                    MileageCell(value: binding(c).mileage)
                } else {
                    Text("—").foregroundStyle(.tertiary)
                }
            }
            .width(min: 60, ideal: 80)
            TableColumn("Montant") { (c: ImportCandidate) in
                if usesMileage(c.type) {
                    AmountCell(value: binding(c).amountCents)
                } else {
                    Text("—").foregroundStyle(.tertiary)
                }
            }
            .width(min: 60, ideal: 85)
            TableColumn("Garage") { (c: ImportCandidate) in
                garageCell(c)
            }
            .width(min: 110, ideal: 150)
            TableColumn("Résumé") { (c: ImportCandidate) in
                summaryCell(c)
            }
            .width(min: 100, ideal: 180)
            TableColumn("Alertes") { (c: ImportCandidate) in
                alertsCell(c)
            }
            .width(min: 100, ideal: 150)
        }
        .tableStyle(.inset(alternatesRowBackgrounds: true))
    }

    private func carCell(_ c: ImportCandidate) -> some View {
        HStack(spacing: 6) {
            if let car = cars.first(where: { $0.uuid == c.carID }) {
                CarAvatar(car: car, size: 18)
            }
            Picker("Voiture", selection: binding(c).carID) {
                Text("À choisir").tag(UUID?.none)
                ForEach(cars) { car in
                    Text(car.plate.isEmpty ? car.name : "\(car.name) · \(car.plate)").tag(Optional(car.uuid))
                }
            }
            .labelsHidden()
        }
    }

    @ViewBuilder
    private func dateCell(_ c: ImportCandidate) -> some View {
        if c.date != nil {
            DatePicker("Date", selection: Binding(get: { c.date ?? .now }, set: { binding(c).date.wrappedValue = $0 }),
                       displayedComponents: .date)
                .labelsHidden()
                .datePickerStyle(.compact)
        } else {
            Button("+ date") { binding(c).date.wrappedValue = Calendar.current.startOfDay(for: .now) }
                .buttonStyle(.link)
        }
    }

    @ViewBuilder
    private func summaryCell(_ c: ImportCandidate) -> some View {
        switch c.type {
        case .invoice:
            let ops = c.operations.map(\.label).joined(separator: ", ")
            let lines = c.lines.isEmpty ? nil : "\(c.lines.count) ligne\(c.lines.count > 1 ? "s" : "")"
            let title = c.title.isEmpty ? nil : c.title
            let text = [c.isQuote ? "Devis" : nil, title, ops.isEmpty ? nil : ops, lines]
                .compactMap { $0 }.joined(separator: " · ")
            Text(text.isEmpty ? "—" : text).lineLimit(2).help(text)
        case .ctReport:
            Picker("Résultat", selection: binding(c).ctResult) {
                Text("Résultat à choisir").tag(CTResult?.none)
                ForEach(CTResult.allCases) { Text($0.label).tag(Optional($0)) }
            }
            .labelsHidden()
        case .insurance:
            Text(c.insurance?.insurer ?? "Assureur non lu").lineLimit(2)
                .foregroundStyle(c.insurance?.insurer == nil ? .secondary : .primary)
        case .registration:
            let r = c.registration
            let text = [r?.plate, [r?.brand, r?.model].compactMap { $0 }.joined(separator: " "), r?.vin]
                .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
            Text(text.isEmpty ? "—" : text).lineLimit(2).help(text)
        case .unknown:
            Text("Document du véhicule").foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func garageCell(_ c: ImportCandidate) -> some View {
        if c.type == .invoice {
            Picker("Garage", selection: binding(c).garageChoice) {
                Text("Aucun").tag(ImportGarageChoice.none)
                if let header = c.proposedGarage {
                    Text("Créer “\(Garage.cleanedName(header.name))”").tag(ImportGarageChoice.create(header))
                }
                if !garages.isEmpty { Divider() }
                ForEach(GarageService.sorted(garages)) { Text($0.name).tag(ImportGarageChoice.existing($0.uuid)) }
            }
            .labelsHidden()
            .help(garageHelp(c.garageChoice))
        } else {
            Text("—").foregroundStyle(.tertiary)
        }
    }

    private func garageHelp(_ choice: ImportGarageChoice) -> String {
        guard case .create(let h) = choice else { return "Garage de l'intervention" }
        return (["Garage créé à l'import : \(Garage.cleanedName(h.name))", h.address, h.phone])
            .filter { !$0.isEmpty }.joined(separator: "\n")
    }

    private func alertsCell(_ c: ImportCandidate) -> some View {
        let problems = c.problems
        let all = (problems + c.warnings).joined(separator: "\n")
        return VStack(alignment: .leading, spacing: 1) {
            ForEach(problems, id: \.self) { Text($0).foregroundStyle(.red) }
            ForEach(c.warnings, id: \.self) { Text($0).foregroundStyle(.orange) }
        }
        .font(.caption)
        .lineLimit(1)
        .help(all)
    }

    // MARK: - Actions

    private func usesMileage(_ type: ImportDocumentType) -> Bool { type == .invoice || type == .ctReport }

    /// Liaison vers la ligne de la session (par identifiant : les lignes continuent d'arriver pendant la lecture).
    private func binding(_ row: ImportCandidate) -> Binding<ImportCandidate> {
        Binding(
            get: { session.candidates.first { $0.id == row.id } ?? row },
            set: { new in
                if let i = session.candidates.firstIndex(where: { $0.id == row.id }) { session.candidates[i] = new }
            })
    }

    private func setAllSelected(_ selected: Bool) {
        for i in session.candidates.indices { session.candidates[i].isSelected = selected }
    }

    /// Empreintes des documents déjà enregistrés (en tâche de fond), puis lecture des fichiers choisis.
    private func begin() async {
        let stored = (try? context.fetch(FetchDescriptor<StoredDocument>())) ?? []
        let files = stored.map { DocumentStore.shared.url(for: $0) }
        let known = await Task.detached(priority: .userInitiated) {
            Set(files.compactMap { url -> String? in
                guard FileManager.default.fileExists(atPath: url.path) else { return nil }
                return try? FileFingerprint.sha256(of: url)
            })
        }.value
        guard !Task.isCancelled else { return }
        isPreparing = false
        let refs = cars.map { CarRef(id: $0.uuid, plate: $0.plate, vin: $0.vin) }
        let garageRefs = garages.map { GarageRef(id: $0.uuid, name: $0.name) }
        session.start(urls: urls, cars: refs, garages: garageRefs, defaultCar: defaultCar, knownFingerprints: known)
    }

    private func runImport() {
        do {
            let summary = try DocumentImporter.importCandidates(session.candidates, cars: cars, garages: garages,
                                                                in: context)
            summaryText = summary.text
        } catch {
            errorMessage = "Rien n'a été importé : \(error.localizedDescription)"
        }
    }
}

// MARK: - Cellules

/// Miniature du fichier ; double-clic pour l'ouvrir.
private struct ImportFileThumbnail: View {
    let url: URL
    @State private var image: NSImage?

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().scaledToFit()
            } else {
                Image(systemName: "doc").foregroundStyle(.secondary)
            }
        }
        .frame(width: 26, height: 30)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { NSWorkspace.shared.open(url) }
        .help("Double-cliquez pour ouvrir le fichier")
        .task(id: url) {
            let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 26, height: 30),
                                                       scale: 2, representationTypes: .thumbnail)
            image = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).nsImage
            if image == nil { image = NSWorkspace.shared.icon(forFile: url.path) }
        }
    }
}

/// Kilométrage : texte brut gardé pendant la saisie, converti à la volée.
private struct MileageCell: View {
    @Binding var value: Int?
    @State private var text = ""

    var body: some View {
        TextField("km", text: $text)
            .multilineTextAlignment(.trailing)
            .foregroundStyle(!text.isEmpty && NumberInput.parseInt(text) == nil ? .red : .primary)
            .onAppear { text = value.map { $0.formatted(.number.locale(Money.locale)) } ?? "" }
            .onChange(of: text) { value = NumberInput.parseInt(text) }
    }
}

/// Montant en euros : texte brut gardé pendant la saisie, converti à la volée.
private struct AmountCell: View {
    @Binding var value: Int?
    @State private var text = ""

    var body: some View {
        TextField("€", text: $text)
            .multilineTextAlignment(.trailing)
            .foregroundStyle(!text.isEmpty && Money.parse(text) == nil ? .red : .primary)
            .onAppear { text = value.map(Money.editString(cents:)) ?? "" }
            .onChange(of: text) { value = Money.parse(text) }
    }
}
