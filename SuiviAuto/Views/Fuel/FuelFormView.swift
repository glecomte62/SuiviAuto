import SwiftData
import SwiftUI

/// Saisie ou modification d'un plein / d'une recharge.
struct FuelFormView: View {
    let car: Car
    var entry: FuelEntry? = nil
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var date: Date
    @State private var mileageText: String
    @State private var energy: FuelEnergy
    @State private var quantityText: String
    @State private var priceText: String
    @State private var totalText: String
    /// Vrai dès que l'utilisateur a tapé le total : il n'est plus recalculé.
    @State private var totalEdited: Bool
    @State private var isFull: Bool
    @State private var station: String
    @State private var notes: String
    @State private var showWarning = false
    @State private var errorMessage: String?

    init(car: Car, entry: FuelEntry? = nil) {
        self.car = car
        self.entry = entry
        _date = State(initialValue: entry?.date ?? .now)
        _mileageText = State(initialValue: entry.map { String($0.mileage) } ?? "")
        _energy = State(initialValue: entry?.energy ?? FuelView.defaultEnergy(for: car))
        _quantityText = State(initialValue: entry.map { NumberInput.editString($0.quantity, maxFractionDigits: 2) } ?? "")
        _priceText = State(initialValue: entry?.unitPrice.map { NumberInput.editString($0) } ?? "")
        _totalText = State(initialValue: entry?.totalCents.map { Money.editString(cents: $0) } ?? "")
        _totalEdited = State(initialValue: entry?.totalCents != nil && entry?.unitPrice == nil)
        _isFull = State(initialValue: entry?.isFull ?? true)
        _station = State(initialValue: entry?.station ?? "")
        _notes = State(initialValue: entry?.notes ?? "")
    }

    private var mileage: Int? { NumberInput.parseInt(mileageText) }
    private var quantity: Double? { NumberInput.parseDecimal(quantityText).flatMap { $0 > 0 ? $0 : nil } }
    private var unitPrice: Double? { NumberInput.parseDecimal(priceText) }
    private var computedTotal: Int? {
        guard let quantity, let unitPrice else { return nil }
        return FuelStats.totalCents(quantity: quantity, unitPrice: unitPrice)
    }
    private var totalCents: Int? { totalEdited ? Money.parse(totalText) : computedTotal }

    private var lastKnown: Int? {
        let day = Calendar.current.startOfDay(for: date)
        return CarAnalytics.mileageHistory(for: car)
            .filter { e in
                if let entry, e.source == .fuel(entry) { return false }
                return Calendar.current.startOfDay(for: e.date) <= day
            }
            .map(\.km).max()
    }

    private var canChooseEnergy: Bool { car.fuel == .hybride || car.fuel == .autre }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(entry == nil ? "Nouveau" : "Modifier le") \(energy == .electricite ? "recharge" : "plein") — \(car.name)")
                .font(.title2.bold()).padding([.top, .horizontal])
            Form {
                if canChooseEnergy {
                    Picker("Énergie", selection: $energy) {
                        ForEach(FuelEnergy.allCases) { Label($0.label, systemImage: $0.symbol).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                DatePicker("Date", selection: $date, displayedComponents: [.date, .hourAndMinute])
                TextField("Kilométrage", text: $mileageText,
                          prompt: Text(lastKnown.map { "dernier : \(Fmt.km($0))" } ?? "km au compteur"))
                TextField("Quantité (\(energy.unit))", text: $quantityText, prompt: Text(energy == .carburant ? "ex. 42,35" : "ex. 38,5"))
                TextField("Prix (€/\(energy.unit))", text: $priceText, prompt: Text(energy == .carburant ? "ex. 1,789" : "ex. 0,25"))
                TextField("Total (€)", text: Binding(
                    get: { totalEdited ? totalText : (computedTotal.map { Money.editString(cents: $0) } ?? "") },
                    set: { totalText = $0; totalEdited = true }),
                          prompt: Text("calculé automatiquement"))
                Toggle(energy == .carburant ? "Plein complet" : "Recharge jusqu'à la cible habituelle", isOn: $isFull)
                    .help("Nécessaire au calcul de consommation (méthode plein à plein)")
                TextField(energy == .carburant ? "Station" : "Borne / lieu", text: $station)
                TextField("Notes", text: $notes, axis: .vertical).lineLimit(1...3)
            }
            .formStyle(.grouped)
            HStack {
                if totalEdited {
                    Button("Recalculer le total") { totalEdited = false; totalText = "" }
                        .disabled(computedTotal == nil)
                }
                Spacer()
                Button("Annuler", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Enregistrer") {
                    if let m = mileage, let last = lastKnown, m < last { showWarning = true } else { save() }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(mileage == nil || quantity == nil)
            }
            .padding()
        }
        .frame(width: 460)
        .confirmationDialog("Kilométrage inférieur au dernier connu", isPresented: $showWarning) {
            Button("Enregistrer quand même") { save() }
            Button("Corriger", role: .cancel) {}
        } message: { Text("Le dernier kilométrage connu est \(Fmt.km(lastKnown ?? 0)).") }
        .alert("Erreur", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(errorMessage ?? "") }
    }

    private func save() {
        guard let mileage, let quantity else { return }
        let undo = ManualUndo()
        let target: FuelEntry
        if let entry {
            let old = (entry.date, entry.mileage, entry.energyRaw, entry.quantity, entry.unitPrice, entry.totalCents,
                       entry.isFull, entry.station, entry.notes)
            undo.onUndo {
                (entry.date, entry.mileage, entry.energyRaw, entry.quantity, entry.unitPrice, entry.totalCents,
                 entry.isFull, entry.station, entry.notes) = old
            }
            target = entry
        } else {
            target = FuelEntry(date: date, mileage: mileage, energy: energy, quantity: quantity,
                               unitPrice: unitPrice, totalCents: totalCents)
            undo.insert(target, in: context)
            target.car = car
        }
        target.date = date
        target.mileage = mileage
        target.energy = energy
        target.quantity = quantity
        target.unitPrice = unitPrice
        target.totalCents = totalCents
        target.isFull = isFull
        target.station = station.trimmingCharacters(in: .whitespaces)
        target.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try DeletionService.saveOrUndo(context, undo: undo)
            dismiss()
        } catch {
            errorMessage = "Enregistrement impossible : \(error.localizedDescription)"
        }
    }
}
