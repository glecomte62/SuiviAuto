import SwiftData
import SwiftUI

struct CarFormView: View {
    let car: Car?
    var onCreated: ((Car) -> Void)? = nil

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var allCars: [Car]

    @State private var name = ""
    @State private var brand = ""
    @State private var modelName = ""
    @State private var plate = ""
    @State private var vin = ""
    @State private var firstRegistrationDate = Date.now
    @State private var usedPurchase = false
    @State private var purchaseDate = Date.now
    @State private var purchaseMileageText = ""
    @State private var fuel: FuelType = .essence
    @State private var colorHex = CarPalette.colors[0]
    @State private var photo: Data?
    @State private var errorMessage: String?
    @State private var country: Country = .fr
    @State private var beRegion: BERegion?
    @State private var dateTouched = false
    @State private var fuelTouched = false
    @State private var replaceFilled = false
    @State private var keepRegistration = true
    @State private var pending = PendingAttachments()
    @State private var registrationScan = ScanSession<RegistrationExtraction>()
    @State private var vinScan = ScanSession<VINInfo>()
    @State private var importing = false
    /// Ce que le sélecteur de fichier doit remplir (lu dans sa closure, jamais remis à nil).
    @State private var importTarget: ImportTarget = .photo
    @State private var saved = false

    private enum ImportTarget: Identifiable { case photo, registration; var id: Self { self } }

    private var purchaseMileage: Int? { NumberInput.parseInt(purchaseMileageText) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(car == nil ? "Nouvelle voiture" : "Modifier la voiture")
                .font(.title2.bold()).padding([.top, .horizontal])
            if registrationScan.isShowing {
                DetectedValuesBanner(title: "Carte grise", values: registrationScan.value?.detectedValues,
                                     warnings: registrationWarnings, failureMessage: registrationScan.failure,
                                     onApply: applyRegistration, onDismiss: { registrationScan.dismiss() })
                    .padding([.top, .horizontal])
            } else if vinScan.isShowing {
                DetectedValuesBanner(title: "Informations du VIN", values: vinScan.value?.detectedValues,
                                     readingText: "Interrogation du service VIN…", failureMessage: vinScan.failure,
                                     onApply: applyVIN, onDismiss: { vinScan.dismiss() })
                    .padding([.top, .horizontal])
            }
            Form {
                Section {
                    HStack(spacing: 16) {
                        avatarPreview
                        VStack(alignment: .leading, spacing: 8) {
                            Button("Choisir une photo…") { importTarget = .photo; importing = true }
                            if photo != nil { Button("Retirer la photo", role: .destructive) { photo = nil } }
                            Text("ou glissez une image sur le cadre").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    HStack {
                        Text("Couleur")
                        Spacer()
                        ForEach(Array(CarPalette.colors.enumerated()), id: \.element) { index, hex in
                            Button { colorHex = hex } label: {
                                Circle().fill(Color(hex: hex).gradient)
                                    .frame(width: 22, height: 22)
                                    .overlay(Circle().strokeBorder(.primary, lineWidth: colorHex == hex ? 2.5 : 0))
                                    .shadow(radius: 1, y: 1)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Couleur \(index + 1)")
                            .accessibilityAddTraits(colorHex == hex ? .isSelected : [])
                        }
                    }
                }
                Section {
                    HStack {
                        Button { importTarget = .registration; importing = true } label: {
                            Label("Lire la carte grise…", systemImage: "text.viewfinder")
                        }
                        Spacer()
                        Text("ou glissez-la ici (PDF ou photo)").font(.caption).foregroundStyle(.secondary)
                    }
                    .dropDestination(for: URL.self) { urls, _ in readRegistration(urls); return !urls.isEmpty }
                    Toggle("Remplacer aussi les champs déjà remplis", isOn: $replaceFilled)
                    if !pending.isEmpty {
                        Toggle("Garder la carte grise dans la fiche", isOn: $keepRegistration)
                    }
                } header: {
                    Label("Carte grise / certificat d'immatriculation", systemImage: "doc.text.viewfinder")
                }
                Section {
                    TextField("Nom", text: $name, prompt: Text("ex. Clio de Marie"))
                    Picker("Pays d'immatriculation", selection: $country) {
                        ForEach(Country.allCases) { Text($0.label).tag($0) }
                    }
                    if country == .be {
                        Picker("Région", selection: $beRegion) {
                            Text("Choisir…").tag(BERegion?.none)
                            ForEach(BERegion.allCases) { Text($0.label).tag(Optional($0)) }
                        }
                        Text("La région fixe le rythme du contrôle technique.").font(.caption).foregroundStyle(.secondary)
                    }
                    TextField("Marque", text: $brand)
                    TextField("Modèle", text: $modelName)
                    TextField("Immatriculation", text: $plate, prompt: Text(country == .be ? "1-ABC-234" : "AB-123-CD"))
                    if !plate.isEmpty && !Plate.isValid(plate, country: country) {
                        Text("Format inhabituel pour ce pays (enregistrée telle quelle).")
                            .font(.caption).foregroundStyle(.orange)
                    }
                    HStack {
                        TextField("N° VIN", text: $vin)
                        Button("Compléter via le VIN") { decodeVIN() }
                            .disabled(!VIN.isValid(vin))
                            .help("Interroge un service public gratuit (NHTSA) en n'envoyant que ce numéro")
                    }
                    DatePicker("1re immatriculation", selection: $firstRegistrationDate, displayedComponents: .date)
                        .onChange(of: firstRegistrationDate) { dateTouched = true }
                    Toggle("Achetée d'occasion", isOn: $usedPurchase)
                    if usedPurchase {
                        DatePicker("Date d'achat", selection: $purchaseDate, displayedComponents: .date)
                        TextField("Km à l'achat", text: $purchaseMileageText, prompt: Text("obligatoire"))
                    }
                    Picker("Carburant", selection: $fuel) {
                        ForEach(FuelType.allCases) { Text($0.label).tag($0) }
                    }
                    .onChange(of: fuel) { fuelTouched = true }
                }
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
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty
                              || (country == .be && beRegion == nil)
                              || !PurchaseValidation.isComplete(usedPurchase: usedPurchase, mileage: purchaseMileage))
            }
            .padding()
        }
        .frame(minWidth: 560, idealWidth: 560, maxWidth: 560, minHeight: 420, idealHeight: 640, maxHeight: 760)
        .onAppear(perform: load)
        .onDisappear {
            registrationScan.dismiss()
            vinScan.dismiss()
            if !saved { pending.discard() }
        }
        // Un seul importeur : deux `.fileImporter` sur la même vue ne fonctionnent pas.
        .fileImporter(isPresented: $importing,
                      allowedContentTypes: importTarget == .registration ? [.pdf, .jpeg, .png, .heic] : [.image]) { result in
            guard case .success(let url) = result else { return }
            switch importTarget {
            case .registration: readRegistration([url])
            case .photo: loadPhoto(url)
            }
        }
        .alert("Erreur", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(errorMessage ?? "") }
    }

    private var avatarPreview: some View {
        let tint = Color(hex: colorHex)
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return ZStack {
            shape.fill(tint.gradient)
            if let photo, let image = NSImage(data: photo) {
                Image(nsImage: image).resizable().scaledToFit().padding(4)
            } else {
                Image(systemName: "car.fill").font(.system(size: 30)).foregroundStyle(.white)
            }
        }
        .frame(width: 160, height: 100)
        .clipShape(shape)
        .overlay(shape.strokeBorder(tint, lineWidth: 1.5))
        .shadow(color: tint.opacity(0.5), radius: 5, y: 3)
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            loadPhoto(url)
            return true
        }
    }

    private var registrationWarnings: [String] {
        guard let e = registrationScan.value else { return [] }
        return [DocumentConsistency.warning(documentPlate: e.plate, documentVIN: e.vin,
                                            carPlate: car?.plate ?? "", carVIN: car?.vin ?? "")].compactMap { $0 }
    }

    private var draftFields: RegistrationDraft.Fields {
        .init(name: name, brand: brand, modelName: modelName, plate: plate, vin: vin,
              firstRegistrationDate: firstRegistrationDate,
              firstRegistrationIsDefault: car == nil && !dateTouched,
              fuel: fuel, fuelIsDefault: car == nil && !fuelTouched, country: country)
    }

    private func setFields(_ f: RegistrationDraft.Fields) {
        name = f.name; brand = f.brand; modelName = f.modelName; plate = f.plate; vin = f.vin
        firstRegistrationDate = f.firstRegistrationDate; fuel = f.fuel
        if f.country != country { country = f.country; if country == .fr { beRegion = nil } }
    }

    private func readRegistration(_ urls: [URL]) {
        let before = pending.documents.count
        let rejected = pending.add(urls: Array(urls.prefix(1)))
        if let message = rejected.first { errorMessage = message; return }
        guard pending.documents.count > before, let doc = pending.documents.last else { return }
        // une seule carte grise en attente : la précédente est retirée
        pending.documents.dropLast().forEach(pending.remove)
        let url = pending.url(for: doc)
        vinScan.dismiss()
        registrationScan.start {
            try await DocumentTextReader.analyze(fileAt: url, parse: { RegistrationTextParser.parse($0) }, isEmpty: { $0.isEmpty })
        }
    }

    private func applyRegistration() {
        guard let e = registrationScan.value else { return }
        setFields(RegistrationDraft.apply(e, to: draftFields, replaceFilled: replaceFilled))
        if e.firstRegistration != nil { dateTouched = true }
        if e.fuel != nil { fuelTouched = true }
        registrationScan.dismiss()
    }

    private func decodeVIN() {
        let value = vin.trimmingCharacters(in: .whitespaces).uppercased()
        registrationScan.dismiss()
        vinScan.start { try await VINDecoder.decode(value) }
    }

    private func applyVIN() {
        guard let info = vinScan.value else { return }
        setFields(RegistrationDraft.apply(info, to: draftFields))
        vinScan.dismiss()
    }

    private func loadPhoto(_ url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        if let data = ImageResizer.jpegData(from: url) { photo = data } else { errorMessage = "Image illisible." }
    }

    private func load() {
        guard let car else {
            colorHex = CarPalette.color(forIndex: allCars.count)
            return
        }
        name = car.name; brand = car.brand; modelName = car.modelName; plate = car.plate; vin = car.vin
        firstRegistrationDate = car.firstRegistrationDate; fuel = car.fuel; colorHex = car.colorHex; photo = car.photo
        country = car.country; beRegion = car.beRegion
        usedPurchase = car.isUsedPurchase
        purchaseDate = car.purchaseDate ?? Date.now
        purchaseMileageText = car.purchaseMileage.map(String.init) ?? ""
    }

    private func save() {
        if usedPurchase && !PurchaseValidation.isDateValid(purchase: purchaseDate, firstRegistration: firstRegistrationDate) {
            errorMessage = "La date d'achat doit être le jour de la 1re immatriculation ou après."
            return
        }
        // En cas d'échec : annulation manuelle, sans `context.rollback()` après une insertion (voir `ManualUndo`).
        let undo = ManualUndo()
        let target: Car
        if let car {
            target = car
            undo.remember(car)
        } else {
            target = Car(name: name, firstRegistrationDate: firstRegistrationDate, colorHex: colorHex)
            undo.insert(target, in: context)
            target.addDefaultRules(in: context)
            target.rules.forEach(undo.track)
        }
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.brand = brand; target.modelName = modelName; target.plate = plate.uppercased(); target.vin = vin.uppercased()
        target.firstRegistrationDate = firstRegistrationDate; target.fuel = fuel; target.colorHex = colorHex; target.photo = photo
        target.country = country
        target.beRegion = country == .be ? beRegion : nil
        target.purchaseDate = usedPurchase ? purchaseDate : nil
        target.purchaseMileage = usedPurchase ? purchaseMileage : nil
        let attached = keepRegistration ? pending.attach(to: target, label: "Carte grise", in: context, undo: undo) : []
        do {
            try DeletionService.saveOrUndo(context, undo: undo)
            if !keepRegistration { pending.discard() }
            saved = true
            if car == nil { onCreated?(target) }
            dismiss()
        } catch {
            // Insertion (voiture + règles) ou modifications déjà annulées : rien de partiellement créé ne reste.
            pending.restore(attached)
            errorMessage = error.localizedDescription
        }
    }
}
