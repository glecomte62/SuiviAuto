import SwiftData
import SwiftUI

/// Choix du garage dans le formulaire.
enum GarageChoice: Hashable {
    case none
    case legacyText          // ancien nom texte non converti, conservé tel quel
    case garage(Garage)
}

struct InterventionFormView: View {
    let car: Car
    let intervention: Intervention?
    /// Pré-saisie depuis « Fait ✓… » d'une échéance (création uniquement).
    var prefillDeadline: Deadline? = nil

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var garages: [Garage]

    @State private var date = Date.now
    @State private var mileageText = ""
    @State private var kind: InterventionKind = .entretien
    /// Type choisi par l'utilisateur (ou intervention existante) : la lecture d'une facture ne le change plus.
    @State private var kindChosen = false
    @State private var title = ""
    @State private var garageChoice: GarageChoice = .none
    @State private var creatingGarage = false
    @State private var amountText = ""
    @State private var status: InterventionStatus = .facture
    @State private var notes = ""
    @State private var ctResult: CTResult = .favorable
    @State private var ruleKey = ""
    @State private var showLowMileageWarning = false
    @State private var operations: Set<MaintenanceOperation> = []
    @State private var customOperation = ""
    /// Détail de la facture (2.1).
    @State private var invoiceLines: [InvoiceLineDraft] = []
    @State private var invoiceNumber = ""
    @State private var repairOrderNumber = ""
    @State private var amountHTText = ""
    @State private var vatText = ""
    /// Échéance à solder à CET enregistrement (jamais mémorisée : un nouvel enregistrement ne la solde pas deux fois).
    @State private var completingDeadline: Deadline?
    /// État de l'échéance au moment où elle a été choisie : une validation faite ailleurs entre-temps est refusée.
    @State private var completingSnapshot: DeadlineSnapshot?
    @State private var pending = PendingAttachments()
    @State private var showingDetected = false
    @State private var extraction: InvoiceExtraction?
    @State private var ctExtraction: CTReportExtraction?
    @State private var hasValidUntil = false
    @State private var ctValidUntil = Date.now
    @State private var analysisID = UUID()
    @State private var analysisTask: Task<Void, Never>?
    /// Fichier en cours d'analyse : son retrait annule la lecture.
    @State private var analyzedURL: URL?
    @State private var analysisFailure: String?
    /// Empêche un double enregistrement (double clic, Entrée répétée).
    @State private var saving = false
    @State private var saved = false
    @State private var errorMessage: String?
    /// `onAppear` se redéclenche à la fermeture d'une feuille imbriquée : ne charger qu'une fois.
    @State private var loaded = false

    /// Texte brut converti à la volée (voir `NumberInput`).
    private var mileage: Int? { NumberInput.parseInt(mileageText) }

    private var lastKnown: Int? {
        CarAnalytics.lastKnownMileage(for: car, onOrBefore: date, excluding: intervention)
    }

    private var ruleKeys: Set<String> { Set(car.rules.map(\.key)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(intervention == nil ? "Nouvelle intervention" : "Modifier l'intervention")
                .font(.title2.bold()).padding([.top, .horizontal])
            if showingDetected {
                DetectedValuesBanner(values: ctExtraction?.detectedValues ?? extraction?.detectedValues,
                                     warnings: ctWarnings + (ctExtraction == nil ? [extraction?.linesWarning].compactMap { $0 } : []),
                                     failureMessage: analysisFailure,
                                     extraActionTitle: garageToCreate.map { "Créer le garage “\(Garage.cleanedName($0.name))”" },
                                     onExtraAction: garageToCreate.map { header in { createGarage(from: header) } },
                                     onApply: applyExtraction, onDismiss: dismissExtraction)
                    .padding([.top, .horizontal])
            }
            Form {
                Section {
                    Picker("Type", selection: Binding(get: { kind }, set: { kind = $0; kindChosen = true })) {
                        ForEach(InterventionKind.allCases) { Label($0.label, systemImage: $0.symbol).tag($0) }
                    }
                    Picker("Statut", selection: $status) {
                        ForEach(InterventionStatus.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    TextField("Titre", text: $title, prompt: Text("ex. Vidange + filtres"))
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    TextField("Kilométrage", text: $mileageText, prompt: Text(lastKnown.map { "dernier : \(Fmt.km($0))" } ?? "km"))
                    HStack {
                        Picker("Garage", selection: $garageChoice) {
                            Text("Aucun").tag(GarageChoice.none)
                            if let legacy = intervention?.garage, intervention?.garageRef == nil,
                               !Garage.cleanedName(legacy).isEmpty {
                                Text("\(Garage.cleanedName(legacy)) (texte)").tag(GarageChoice.legacyText)
                            }
                            if !garages.isEmpty { Divider() }
                            ForEach(GarageService.sorted(garages)) { Text($0.name).tag(GarageChoice.garage($0)) }
                        }
                        Button("Nouveau garage…") { creatingGarage = true }
                    }
                    TextField("Montant (€)", text: $amountText, prompt: Text("ex. 189,90"))
                }
                Section("Opérations") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), alignment: .leading)],
                              alignment: .leading, spacing: 6) {
                        ForEach(MaintenanceOperation.allCases.filter { $0 != .autre }) { op in
                            Toggle(isOn: operationBinding(op)) { Label(op.label, systemImage: op.symbol) }
                                .toggleStyle(.checkbox)
                        }
                    }
                    TextField("Autre opération", text: $customOperation, prompt: Text("ex. Essuie-glaces"))
                }
                Section {
                    if kind == .controleTechnique {
                        Picker("Résultat du CT", selection: $ctResult) {
                            ForEach(CTResult.allCases) { Text($0.label).tag($0) }
                        }
                        Toggle("Date limite de validité indiquée", isOn: $hasValidUntil)
                        if hasValidUntil {
                            DatePicker("Valable jusqu'au", selection: $ctValidUntil, displayedComponents: .date)
                            Text("Prioritaire sur le calcul si elle est cohérente avec la date du contrôle.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Picker("Règle d'entretien", selection: $ruleKey) {
                        Text("Aucune").tag("")
                        ForEach(car.rules.sorted { $0.label < $1.label }) { Text($0.label).tag($0.key) }
                    }
                    .help("Relie cette intervention à une règle pour recalculer la prochaine échéance")
                    Picker("Solde l'échéance", selection: $completingDeadline) {
                        Text("Aucune").tag(Deadline?.none)
                        let deadlines = car.deadlines.sorted { $0.label.localizedStandardCompare($1.label) == .orderedAscending }
                        if !deadlines.isEmpty { Divider() }
                        ForEach(deadlines) { d in
                            Text("\(d.label) (\(DeadlineText.target(mode: d.mode, dueDate: d.dueDate, targetMileage: d.targetMileage)))")
                                .tag(Optional(d))
                        }
                    }
                    .help("À l'enregistrement, l'échéance est validée et ses documents rejoignent cette intervention")
                    .disabled(status == .devis)
                    if status == .devis && completingDeadline != nil {
                        Text("Un devis ne solde pas l'échéance : passez le statut à « Facture ».")
                            .font(.caption).foregroundStyle(.orange)
                    }
                    TextField("Notes", text: $notes, axis: .vertical).lineLimit(3...6)
                }
                InvoiceDetailSection(lines: $invoiceLines, invoiceNumber: $invoiceNumber,
                                     repairOrderNumber: $repairOrderNumber, amountHTText: $amountHTText,
                                     vatText: $vatText)
                AttachmentsSection(pending: pending, onAnalyze: analyze, onRemovePending: { url in
                    if url == analyzedURL { dismissExtraction() }
                })
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button("Annuler", role: .cancel) {
                    pending.discard()
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button("Enregistrer") { attemptSave() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(mileage == nil || saving)
            }
            .padding()
        }
        // Hauteur bornée : le formulaire groupé défile au lieu de dépasser de l'écran.
        .frame(minWidth: 760, idealWidth: 760, maxWidth: 760, minHeight: 420, idealHeight: 640, maxHeight: 760)
        .onAppear(perform: load)
        .onChange(of: completingDeadline) { _, new in completingSnapshot = new.map(DeadlineSnapshot.init) }
        // Ignoré quand c'est la feuille « Nouveau garage » qui masque ce formulaire.
        .onDisappear {
            guard !creatingGarage else { return }
            analysisTask?.cancel()
            if !saved { pending.discard() }
        }
        .confirmationDialog("Kilométrage inférieur au dernier connu", isPresented: $showLowMileageWarning) {
            Button("Enregistrer quand même") { save() }
            Button("Corriger", role: .cancel) {}
        } message: {
            Text("Le dernier kilométrage connu à cette date est \(Fmt.km(lastKnown ?? 0)).")
        }
        .alert("Erreur", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(errorMessage ?? "") }
        .sheet(isPresented: $creatingGarage) {
            GarageFormView(garage: nil) { newGarage in
                // Après la mise à jour de @Query, pour que le Picker connaisse déjà ce garage.
                DispatchQueue.main.async { garageChoice = .garage(newGarage) }
            }
                .tracksSheetPresentation()
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let i = intervention else {
            if let d = prefillDeadline {
                title = d.label
                for op in MaintenanceOperation.detect(in: d.label) { setOperation(op, checked: true) }
                completingDeadline = d
                completingSnapshot = DeadlineSnapshot(d)
            }
            return
        }
        date = i.date; mileageText = String(i.mileage); kind = i.kind; kindChosen = true; title = i.title
        invoiceLines = i.sortedInvoiceLines.map(InvoiceLineDraft.init)
        invoiceNumber = i.invoiceNumber; repairOrderNumber = i.repairOrderNumber
        amountHTText = i.amountHTCents.map(Money.editString(cents:)) ?? ""
        vatText = i.vatCents.map(Money.editString(cents:)) ?? ""
        if let linked = i.garageRef {
            garageChoice = .garage(linked)
        } else if !Garage.cleanedName(i.garage).isEmpty {
            garageChoice = .legacyText
        }
        amountText = i.amountCents.map(Money.editString(cents:)) ?? ""
        status = i.status; notes = i.notes; ctResult = i.ctResult ?? .favorable; ruleKey = i.ruleKey ?? ""
        if let v = i.ctValidUntil { hasValidUntil = true; ctValidUntil = v }
        operations = Set(i.operations); customOperation = i.customOperation
        // Règle supprimée entre-temps : on évite une sélection invalide dans le Picker.
        if !car.rules.contains(where: { $0.key == ruleKey }) { ruleKey = "" }
    }

    private func attemptSave() {
        guard !saving else { return }
        let trimmed = amountText.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty && Money.parse(trimmed) == nil {
            errorMessage = "Montant invalide. Exemple : 189,90"
            return
        }
        for (text, name) in [(amountHTText, "Montant HT"), (vatText, "TVA")] {
            let t = text.trimmingCharacters(in: .whitespaces)
            if !t.isEmpty && Money.parse(t) == nil {
                errorMessage = "\(name) invalide. Exemple : 189,90"
                return
            }
        }
        if let problem = InterventionDraft.invoiceLinesProblem(invoiceLines) {
            errorMessage = problem
            return
        }
        if let m = mileage, let last = lastKnown, m < last {
            showLowMileageWarning = true
        } else {
            save()
        }
    }

    private func save() {
        guard !saving else { return }
        if let deadline = completingDeadline {
            guard let snapshot = completingSnapshot,
                  DeadlineService.isStillPending(deadline, snapshot: snapshot, in: car) else {
                completingDeadline = nil
                errorMessage = DeadlineService.changedElsewhereMessage
                return
            }
        }
        // En cas d'échec : annulation manuelle, sans `context.rollback()` après une insertion (voir `ManualUndo`).
        let undo = ManualUndo()
        let target: Intervention
        if let intervention {
            target = intervention
            undo.remember(intervention)
        } else {
            target = Intervention(date: date, mileage: mileage ?? 0, kind: kind)
            undo.insert(target, in: context)
            target.car = car
        }
        target.date = date
        target.mileage = mileage ?? 0
        target.kind = kind
        target.title = title.trimmingCharacters(in: .whitespaces)
        switch garageChoice {
        case .none:
            target.garageRef = nil
            target.garage = ""
            target.garageTextMigrated = true
        case .legacyText:
            break // texte conservé tel quel
        case .garage(let chosen):
            target.garageRef = chosen
            target.garage = "" // le texte n'est gardé que tant qu'aucun garage n'est choisi
            target.garageTextMigrated = true
        }
        target.amountCents = Money.parse(amountText)
        target.status = status
        target.notes = notes
        target.ctResult = kind == .controleTechnique ? ctResult : nil
        target.ctValidUntil = kind == .controleTechnique && hasValidUntil ? ctValidUntil : nil
        target.ruleKey = ruleKey.isEmpty ? nil : ruleKey
        target.operations = InterventionDraft.storedOperations(operations, custom: customOperation)
        target.customOperation = customOperation.trimmingCharacters(in: .whitespacesAndNewlines)
        target.invoiceNumber = invoiceNumber.trimmingCharacters(in: .whitespaces)
        target.repairOrderNumber = repairOrderNumber.trimmingCharacters(in: .whitespaces)
        target.amountHTCents = Money.parse(amountHTText)
        target.vatCents = Money.parse(vatText)
        InterventionDraft.replaceInvoiceLines(of: target, with: invoiceLines, in: context, undo: undo)
        saving = true
        let attached = pending.attach(to: target, in: context, undo: undo)
        do {
            if let deadline = completingDeadline, status == .facture {
                try DeadlineService.complete(deadline, with: target, in: context, undo: undo)
            } else {
                try DeletionService.saveOrUndo(context, undo: undo)
            }
            completingDeadline = nil
            saved = true
            dismiss()
        } catch {
            // `complete` peut échouer avant d'enregistrer (autre voiture) : on annule aussi dans ce cas.
            // Après un échec d'enregistrement, l'annulation est déjà faite : `run` ne refait rien.
            undo.run(in: context)
            // Échéance supprimée puis restaurée : la copie remplace l'original.
            if let deadline = completingDeadline { completingDeadline = undo.current(deadline) }
            // Les documents insérés ont été retirés du contexte : on les remet en attente pour un nouvel essai.
            pending.restore(attached)
            saving = false
            errorMessage = "Enregistrement impossible : \(error.localizedDescription)"
        }
    }

    // MARK: - Opérations

    private func operationBinding(_ op: MaintenanceOperation) -> Binding<Bool> {
        Binding(get: { operations.contains(op) }, set: { setOperation(op, checked: $0) })
    }

    private func setOperation(_ op: MaintenanceOperation, checked: Bool) {
        if checked {
            operations.insert(op)
            ruleKey = InterventionDraft.ruleKey(afterChecking: op, current: ruleKey, available: ruleKeys)
        } else {
            operations.remove(op)
        }
    }

    // MARK: - Lecture automatique

    private func analyze(_ url: URL) {
        analysisTask?.cancel()
        let id = UUID()
        analysisID = id
        analyzedURL = url
        extraction = nil
        ctExtraction = nil
        analysisFailure = nil
        showingDetected = true
        let isCT = kind == .controleTechnique
        analysisTask = Task {
            var result: InvoiceExtraction?
            var ct: CTReportExtraction?
            do {
                if isCT {
                    let report = try await DocumentTextReader.analyze(fileAt: url, parse: { CTReportTextParser.parse($0) },
                                                                      isEmpty: { $0.isEmpty })
                    ct = report
                    result = report.invoice
                } else {
                    result = try await InvoiceOCRService.analyze(fileAt: url)
                }
            } catch is CancellationError {
                return
            } catch {
                result = nil; ct = nil
            }
            // Une analyse plus récente (ou « Ignorer ») a pris le relais.
            guard !Task.isCancelled, analysisID == id, showingDetected else { return }
            if let result {
                extraction = result
                ctExtraction = ct
                AccessibilityNotification.Announcement("Valeurs détectées").post()
            } else {
                analysisFailure = "Ce document ne peut pas être lu."
                AccessibilityNotification.Announcement("Ce document ne peut pas être lu.").post()
            }
        }
    }

    private var ctWarnings: [String] {
        guard let ct = ctExtraction else { return [] }
        return [DocumentConsistency.warning(documentPlate: ct.plate, documentVIN: ct.vin,
                                            carPlate: car.plate, carVIN: car.vin)].compactMap { $0 }
    }

    private func applyExtraction() {
        guard let extraction else { return }
        let fields = InterventionDraft.apply(
            extraction,
            to: .init(date: date, mileageText: mileageText, amountText: amountText, operations: operations, ruleKey: ruleKey,
                      title: title, kind: kind, kindChosen: kindChosen || ctExtraction != nil, invoiceLines: invoiceLines,
                      invoiceNumber: invoiceNumber, repairOrderNumber: repairOrderNumber, amountHTText: amountHTText,
                      vatText: vatText),
            availableRuleKeys: ruleKeys)
        date = fields.date; mileageText = fields.mileageText; amountText = fields.amountText
        operations = fields.operations; ruleKey = fields.ruleKey
        if ctExtraction == nil {
            title = fields.title; kind = fields.kind; invoiceLines = fields.invoiceLines
            invoiceNumber = fields.invoiceNumber; repairOrderNumber = fields.repairOrderNumber
            amountHTText = fields.amountHTText; vatText = fields.vatText
            // Garage reconnu : sélectionné s'il n'y en a pas déjà un (sinon, bouton « Créer le garage » de la bannière).
            if case .none = garageChoice,
               case .existing(let id) = ImportGarageChoice.resolve(extraction.garage, among: garageRefs),
               let g = garages.first(where: { $0.uuid == id }) {
                garageChoice = .garage(g)
            }
        }
        if let ct = ctExtraction {
            if let r = ct.result { ctResult = r }
            if let v = ct.validUntil { hasValidUntil = true; ctValidUntil = v }
            if let center = ct.center, case .none = garageChoice {
                if let g = GarageService.match(name: center, among: garages) { garageChoice = .garage(g) }
                else if notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { notes = "Centre : \(center)" }
            }
        }
        dismissExtraction()
    }

    private var garageRefs: [GarageRef] { garages.map { GarageRef(id: $0.uuid, name: $0.name) } }

    /// Garage lu sur la facture et inconnu : proposé à la création dans la bannière (si aucun garage n'est choisi).
    private var garageToCreate: InvoiceHeader? {
        guard ctExtraction == nil, case .create(let header) = ImportGarageChoice.resolve(extraction?.garage, among: garageRefs)
        else { return nil }
        if case .garage = garageChoice { return nil }
        return header
    }

    /// Crée le garage lu (nom, adresse, téléphone), l'enregistre et le sélectionne.
    private func createGarage(from header: InvoiceHeader) {
        let g = GarageService.makeGarage(from: header)
        context.insert(g)
        do {
            try context.save()
        } catch {
            context.delete(g)
            errorMessage = "Création du garage impossible : \(error.localizedDescription)"
            return
        }
        // Après la mise à jour de @Query, pour que le Picker connaisse déjà ce garage.
        DispatchQueue.main.async { garageChoice = .garage(g) }
    }

    private func dismissExtraction() {
        analysisTask?.cancel()
        analysisTask = nil
        analyzedURL = nil
        analysisFailure = nil
        analysisID = UUID()
        showingDetected = false
        extraction = nil
        ctExtraction = nil
    }
}

/// Section « Détail de la facture » : numéros, HT, TVA et lignes modifiables, avec sous-totaux et contrôle de somme.
private struct InvoiceDetailSection: View {
    @Binding var lines: [InvoiceLineDraft]
    @Binding var invoiceNumber: String
    @Binding var repairOrderNumber: String
    @Binding var amountHTText: String
    @Binding var vatText: String

    var body: some View {
        Section("Détail de la facture") {
            HStack {
                TextField("N° facture", text: $invoiceNumber)
                TextField("N° OR", text: $repairOrderNumber)
            }
            HStack {
                TextField("Montant HT (€)", text: $amountHTText, prompt: Text("ex. 157,50"))
                TextField("TVA (€)", text: $vatText, prompt: Text("ex. 31,50"))
            }
            if !lines.isEmpty {
                Grid(alignment: .leading, horizontalSpacing: 6, verticalSpacing: 4) {
                    GridRow {
                        Text("Référence"); Text("Libellé"); Text("Catégorie")
                        Text("Qté"); Text("PU"); Text("Rem. %"); Text("Montant HT"); Color.clear.frame(width: 1, height: 1)
                    }
                    .font(.caption).foregroundStyle(.secondary)
                    ForEach($lines) { $line in
                        GridRow {
                            TextField("Référence", text: $line.reference).frame(width: 90)
                            TextField("Libellé", text: $line.label).frame(minWidth: 140)
                            Picker("Catégorie", selection: $line.category) {
                                ForEach(InvoiceLineCategory.allCases) { Text($0.label).tag($0) }
                            }
                            .labelsHidden().frame(width: 115)
                            numberField("Qté", $line.quantityText, valid: line.quantityText.isEmpty || line.quantity != nil)
                                .frame(width: 45)
                            numberField("PU", $line.unitPriceText,
                                        valid: line.unitPriceText.isEmpty || line.unitPriceCents != nil)
                                .frame(width: 65)
                            numberField("%", $line.discountText,
                                        valid: line.discountText.isEmpty || line.discountPercent != nil)
                                .frame(width: 42)
                            numberField("€", $line.amountText, valid: line.amountText.isEmpty || line.amountCents != nil)
                                .frame(width: 72)
                            Button {
                                lines.removeAll { $0.id == line.id }
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.borderless)
                            .help("Supprimer cette ligne")
                        }
                        .labelsHidden()
                    }
                }
            }
            HStack {
                Button {
                    lines.append(InvoiceLineDraft())
                } label: {
                    Label("Ajouter une ligne", systemImage: "plus.circle")
                }
                .buttonStyle(.borderless)
                Spacer()
                let subtotals = InterventionDraft.subtotals(lines)
                if !subtotals.isEmpty {
                    Text(subtotals.map { "\($0.category.totalLabel) \(Money.format(cents: $0.cents))" }
                        .joined(separator: " · "))
                        .font(.callout).foregroundStyle(.secondary).monospacedDigit()
                }
            }
            if let warning = InterventionDraft.linesWarning(lines, amountHTText: amountHTText) {
                Label(warning, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange).font(.callout)
            }
        }
    }

    private func numberField(_ placeholder: String, _ text: Binding<String>, valid: Bool) -> some View {
        TextField(placeholder, text: text)
            .multilineTextAlignment(.trailing)
            .foregroundStyle(valid ? Color.primary : Color.red)
    }
}
