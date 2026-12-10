import SwiftData
import SwiftUI

struct ReadingFormView: View {
    let car: Car
    /// Relevé à modifier ; nil pour un nouveau relevé.
    var reading: OdometerReading? = nil
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var date: Date
    @State private var mileageText: String
    @State private var showWarning = false
    @State private var errorMessage: String?

    /// nil si vide ou invalide (négatif, lettres…) : Enregistrer reste désactivé.
    private var mileage: Int? { NumberInput.parseInt(mileageText) }

    init(car: Car, reading: OdometerReading? = nil) {
        self.car = car
        self.reading = reading
        _date = State(initialValue: reading?.date ?? .now)
        _mileageText = State(initialValue: reading.map { String($0.mileage) } ?? "")
    }

    /// Plus grand km connu à la date choisie, sans compter le relevé en cours de modification.
    private var lastKnown: Int? {
        let day = Calendar.current.startOfDay(for: date)
        return CarAnalytics.mileageHistory(for: car)
            .filter { entry in
                if let reading, entry.source == .reading(reading) { return false }
                return Calendar.current.startOfDay(for: entry.date) <= day
            }
            .map(\.km).max()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(reading == nil ? "Nouveau relevé km" : "Modifier le relevé km") — \(car.name)").font(.title2.bold()).padding([.top, .horizontal])
            Form {
                DatePicker("Date", selection: $date, displayedComponents: .date)
                TextField("Kilométrage", text: $mileageText,
                          prompt: Text(lastKnown.map { "dernier : \(Fmt.km($0))" } ?? "km"))
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button("Annuler", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Enregistrer") {
                    if let m = mileage, let last = lastKnown, m < last { showWarning = true } else { save() }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(mileage == nil)
            }
            .padding()
        }
        .frame(width: 420)
        .confirmationDialog("Kilométrage inférieur au dernier connu", isPresented: $showWarning) {
            Button("Enregistrer quand même") { save() }
            Button("Corriger", role: .cancel) {}
        } message: { Text("Le dernier kilométrage connu est \(Fmt.km(lastKnown ?? 0)).") }
        .alert("Erreur", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(errorMessage ?? "") }
    }

    private func save() {
        let undo = ManualUndo()
        if let reading {
            let (oldDate, oldMileage) = (reading.date, reading.mileage)
            undo.onUndo { reading.date = oldDate; reading.mileage = oldMileage }
            reading.date = date
            reading.mileage = mileage ?? reading.mileage
        } else {
            let r = OdometerReading(date: date, mileage: mileage ?? 0)
            undo.insert(r, in: context)
            r.car = car
        }
        do {
            try DeletionService.saveOrUndo(context, undo: undo)
            dismiss()
        } catch {
            errorMessage = "Enregistrement impossible : \(error.localizedDescription)"
        }
    }
}
