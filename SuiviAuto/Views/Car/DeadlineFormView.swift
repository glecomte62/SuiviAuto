import SwiftData
import SwiftUI

struct DeadlineFormView: View {
    let car: Car
    let deadline: Deadline?
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var label = ""
    @State private var mode: DeadlineMode = .date
    @State private var dueDate = Date.now
    @State private var repeatsYearly = true
    @State private var targetMileageText = ""
    @State private var intervalKmText = ""
    @State private var notes = ""
    @State private var pending = PendingAttachments()
    /// Documents existants retirés : supprimés seulement à l'enregistrement (« Annuler » les conserve).
    @State private var removedExisting: [StoredDocument] = []
    @State private var saved = false
    @State private var loaded = false
    @State private var errorMessage: String?
    /// Empêche un double enregistrement (double clic, Entrée répétée).
    @State private var saving = false
    @State private var insurer = ""
    @State private var insuranceScan = ScanSession<InsuranceExtraction>()
    @State private var pickingAttestation = false

    private var targetMileage: Int? { NumberInput.parseInt(targetMileageText) }
    private var intervalKm: Int? { NumberInput.parseInt(intervalKmText) }

    private var isValid: Bool {
        guard !label.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        guard mode == .km else { return true }
        let intervalBlankOrValid = intervalKmText.trimmingCharacters(in: .whitespaces).isEmpty || intervalKm != nil
        return targetMileage != nil && intervalBlankOrValid
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(deadline == nil ? "Nouvelle échéance" : "Modifier l'échéance").font(.title2.bold()).padding([.top, .horizontal])
            if insuranceScan.isShowing {
                DetectedValuesBanner(title: "Attestation d'assurance", values: insuranceScan.value?.detectedValues,
                                     warnings: insuranceWarnings, failureMessage: insuranceScan.failure,
                                     onApply: applyInsurance, onDismiss: { insuranceScan.dismiss() })
                    .padding([.top, .horizontal])
            }
            Form {
                Section {
                    TextField("Libellé", text: $label, prompt: Text("ex. Assurance, pneus hiver, courroie"))
                    HStack {
                        TextField("Assureur", text: $insurer, prompt: Text("facultatif, ex. MAIF, Ethias"))
                            .textInputSuggestions {
                                ForEach(InsurerCatalog.shared.entries.map(\.name).filter {
                                    !insurer.isEmpty && $0.localizedCaseInsensitiveContains(insurer)
                                }, id: \.self) { Text($0).textInputCompletion($0) }
                            }
                        if let asset = InsurerCatalog.logoName(for: insurer) { LogoImage(asset: asset, size: 24) }
                    }
                    Button { pickingAttestation = true } label: {
                        Label("Lire l'attestation d'assurance…", systemImage: "text.viewfinder")
                    }
                    .fileImporter(isPresented: $pickingAttestation, allowedContentTypes: [.pdf, .jpeg, .png, .heic]) { result in
                        if case .success(let url) = result { readAttestation(url) }
                    }
                    Picker("Type d'échéance", selection: $mode) {
                        ForEach(DeadlineMode.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    switch mode {
                    case .date:
                        DatePicker("Date", selection: $dueDate, displayedComponents: .date)
                        Toggle("Se répète chaque année", isOn: $repeatsYearly)
                    case .km:
                        TextField("Kilométrage cible", text: $targetMileageText, prompt: Text("obligatoire, ex. 90 000"))
                        TextField("Puis tous les … km (facultatif)", text: $intervalKmText, prompt: Text("ex. 15 000"))
                        Text("Kilométrage estimé aujourd'hui : "
                             + (CarAnalytics.estimator(for: car).estimatedCurrentMileage.map(Fmt.km) ?? "inconnu"))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    TextField("Notes", text: $notes, axis: .vertical).lineLimit(2...4)
                }
                AttachmentsSection(pending: pending,
                                   existing: (deadline?.documents ?? []).filter { doc in !removedExisting.contains { $0 === doc } },
                                   onDeleteExisting: { removedExisting.append($0) })
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button("Annuler", role: .cancel) {
                    pending.discard()
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button("Enregistrer") { save() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!isValid || saving)
            }
            .padding()
        }
        .frame(minWidth: 480, idealWidth: 480, maxWidth: 480, minHeight: 340, idealHeight: 480, maxHeight: 680)
        .onAppear(perform: load)
        .onDisappear {
            insuranceScan.dismiss()
            if !saved { pending.discard() }
        }
        .alert("Erreur", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(errorMessage ?? "") }
    }

    private var insuranceWarnings: [String] {
        guard let e = insuranceScan.value else { return [] }
        return [DocumentConsistency.warning(documentPlate: e.plate, documentVIN: e.vin,
                                            carPlate: car.plate, carVIN: car.vin)].compactMap { $0 }
    }

    private func readAttestation(_ url: URL) {
        let before = pending.documents.count
        if let message = pending.add(urls: [url]).first { errorMessage = message; return }
        guard pending.documents.count > before, let doc = pending.documents.last else { return }
        let copy = pending.url(for: doc)
        insuranceScan.start {
            try await DocumentTextReader.analyze(fileAt: copy, parse: { InsuranceTextParser.parse($0) }, isEmpty: { $0.isEmpty })
        }
    }

    private func applyInsurance() {
        guard let e = insuranceScan.value else { return }
        let f = InsuranceDraft.apply(e, to: .init(label: label, mode: mode, dueDate: dueDate, repeatsYearly: repeatsYearly,
                                                   notes: notes, insurer: insurer))
        label = f.label; mode = f.mode; dueDate = f.dueDate; repeatsYearly = f.repeatsYearly; notes = f.notes; insurer = f.insurer
        insuranceScan.dismiss()
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let deadline else { return }
        insurer = deadline.insurer
        label = deadline.label; mode = deadline.mode; dueDate = deadline.dueDate
        repeatsYearly = deadline.repeatsYearly; notes = deadline.notes
        targetMileageText = deadline.targetMileage.map(String.init) ?? ""
        intervalKmText = deadline.intervalKm.map(String.init) ?? ""
    }

    private func save() {
        guard !saving else { return }
        if let deadline, !DeadlineService.isStillPresent(deadline, in: car) {
            errorMessage = DeadlineService.changedElsewhereMessage
            return
        }
        // En cas d'échec : annulation manuelle, sans `context.rollback()` après une insertion (voir `ManualUndo`).
        let undo = ManualUndo()
        let target: Deadline
        if let deadline {
            target = deadline
            undo.remember(deadline)
        } else {
            target = Deadline(label: label, dueDate: dueDate, repeatsYearly: repeatsYearly)
            undo.insert(target, in: context)
            target.car = car
        }
        target.label = label.trimmingCharacters(in: .whitespaces)
        target.mode = mode
        target.notes = notes
        target.insurer = insurer.trimmingCharacters(in: .whitespaces)
        switch mode {
        case .date:
            target.dueDate = dueDate
            target.repeatsYearly = repeatsYearly
            target.targetMileage = nil
            target.intervalKm = nil
        case .km:
            target.targetMileage = targetMileage
            target.intervalKm = (intervalKm ?? 0) > 0 ? intervalKm : nil
            target.repeatsYearly = false
        }
        saving = true
        let attached = pending.attach(to: target, in: context, undo: undo)
        do {
            try DeletionService.save(context, deleting: removedExisting, undo: undo)
            removedExisting = []
            saved = true
            dismiss()
        } catch {
            // Annulation déjà faite : les documents ajoutés repassent en attente, les retraits restent à appliquer.
            pending.restore(attached)
            saving = false
            errorMessage = "Enregistrement impossible : \(error.localizedDescription)"
        }
    }
}
