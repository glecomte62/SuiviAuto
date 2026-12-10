import AppKit
import SwiftData
import SwiftUI

/// Carte « My Renault » du résumé : connexion du compte et dernier état remonté par la voiture.
struct ConnectedServiceCard: View {
    let car: Car
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @State private var connecting = false
    @State private var refreshing = false
    @State private var confirmDisconnect = false

    var body: some View {
        Card(tint: .yellow) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("My Renault", systemImage: "antenna.radiowaves.left.and.right").font(.headline)
                    Spacer()
                    if !car.connectedEmail.isEmpty {
                        Button { Task { await refresh() } } label: {
                            if refreshing { ProgressView().controlSize(.small) } else { Label("Actualiser", systemImage: "arrow.clockwise") }
                        }
                        .disabled(refreshing)
                        Menu {
                            Button("Changer de compte ou de véhicule…") { connecting = true }
                            Button("Déconnecter", role: .destructive) { confirmDisconnect = true }
                        } label: { Image(systemName: "ellipsis.circle") }
                        .menuStyle(.borderlessButton).fixedSize()
                    }
                }
                if car.connectedEmail.isEmpty {
                    Text("Reliez votre compte My Renault / My Dacia pour remonter le kilométrage, l'autonomie, la batterie et la position de la voiture.")
                        .font(.callout).foregroundStyle(.secondary)
                    Button("Connecter My Renault…") { connecting = true }
                    Text("API non officielle : Renault peut la modifier sans prévenir.")
                        .font(.caption).foregroundStyle(.secondary)
                } else if let s = MyRenaultService.status(of: car) {
                    statusGrid(s)
                } else {
                    Text("Compte \(car.connectedEmail) relié. Cliquez sur Actualiser.").font(.callout).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .sheet(isPresented: $connecting) { ConnectMyRenaultView(car: car).tracksSheetPresentation() }
        .confirmationDialog("Déconnecter My Renault de « \(car.name) » ?", isPresented: $confirmDisconnect) {
            Button("Déconnecter", role: .destructive) {
                do { try MyRenaultService.disconnect(car, context: context) }
                catch { appState.errorMessage = error.localizedDescription }
            }
        } message: { Text("Les relevés km déjà remontés sont conservés.") }
    }

    private func statusGrid(_ s: ConnectedStatus) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 5) {
            if let km = s.mileage { row("Compteur", Fmt.km(km), "speedometer") }
            if s.fuelAutonomyKm != nil || s.fuelQuantityLiters != nil {
                row("Carburant", [s.fuelQuantityLiters.map { "\(NumberInput.editString($0, maxFractionDigits: 1)) L" },
                                  s.fuelAutonomyKm.map { "autonomie \(Fmt.km($0))" }].compactMap { $0 }.joined(separator: " · "),
                    "fuelpump.fill")
            }
            if let level = s.batteryLevel {
                row("Batterie", ["\(level) %", s.batteryAutonomyKm.map { "autonomie \(Fmt.km($0))" },
                                 s.isCharging == true ? "en charge" : (s.isPlugged == true ? "branchée" : nil)]
                        .compactMap { $0 }.joined(separator: " · "),
                    s.isCharging == true ? "bolt.batteryblock.fill" : "battery.75percent")
            }
            if let url = s.mapsURL {
                GridRow {
                    Image(systemName: "mappin.and.ellipse").foregroundStyle(.secondary)
                    Text("Position").foregroundStyle(.secondary)
                    Button("Voir sur le plan") { NSWorkspace.shared.open(url) }.controlSize(.small)
                }
            }
            GridRow {
                Color.clear.frame(width: 1, height: 1)
                Text("Mis à jour le \(Fmt.date(s.fetchedAt)) à \(s.fetchedAt.formatted(date: .omitted, time: .shortened))")
                    .font(.caption).foregroundStyle(.secondary).gridCellColumns(2)
            }
        }
    }

    private func row(_ title: String, _ value: String, _ symbol: String) -> some View {
        GridRow {
            Image(systemName: symbol).foregroundStyle(.secondary)
            Text(title).foregroundStyle(.secondary)
            Text(value).fontWeight(.medium).monospacedDigit()
        }
    }

    @MainActor
    private func refresh() async {
        refreshing = true
        defer { refreshing = false }
        do {
            let (_, added) = try await MyRenaultService.refresh(car, context: context)
            if let added { appState.noticeMessage = "Relevé My Renault ajouté : \(Fmt.km(added.mileage))." }
        } catch {
            appState.errorMessage = error.localizedDescription
        }
    }
}

/// Connexion au compte puis choix du véhicule.
struct ConnectMyRenaultView: View {
    let car: Car
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var password = ""
    @State private var vehicles: [MyRenaultClient.Vehicle] = []
    @State private var chosen: String?
    @State private var working = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("My Renault — \(car.name)").font(.title2.bold()).padding([.top, .horizontal])
            Form {
                Section {
                    TextField("E-mail du compte", text: $email).textContentType(.username)
                    SecureField("Mot de passe", text: $password).textContentType(.password)
                } footer: {
                    Text("Le mot de passe est rangé dans le trousseau de votre Mac, jamais dans les sauvegardes SuiviAuto. Il n'est envoyé qu'à Renault.")
                }
                if !vehicles.isEmpty {
                    Picker("Véhicule", selection: $chosen) {
                        ForEach(vehicles) { v in
                            Text([v.brand, v.model, v.plate, v.vin].filter { !$0.isEmpty }.joined(separator: " · ")).tag(Optional(v.vin))
                        }
                    }
                    .pickerStyle(.radioGroup)
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red).font(.callout)
                }
            }
            .formStyle(.grouped)
            HStack {
                if working { ProgressView().controlSize(.small) }
                Spacer()
                Button("Annuler", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                if vehicles.isEmpty {
                    Button("Se connecter") { Task { await signIn() } }
                        .keyboardShortcut(.defaultAction)
                        .disabled(email.isEmpty || password.isEmpty || working)
                } else {
                    Button("Relier ce véhicule") { Task { await link() } }
                        .keyboardShortcut(.defaultAction)
                        .disabled(chosen == nil || working)
                }
            }
            .padding()
        }
        .frame(width: 480)
        .onAppear { email = car.connectedEmail }
    }

    @MainActor
    private func signIn() async {
        working = true
        errorMessage = nil
        defer { working = false }
        do {
            let client = MyRenaultClient(country: MyRenaultService.country(of: car))
            let session = try await client.login(email: email.trimmingCharacters(in: .whitespaces), password: password)
            vehicles = try await client.vehicles(session)
            if vehicles.isEmpty { errorMessage = "Aucun véhicule sur ce compte." }
            chosen = vehicles.first { LogoCatalog.key($0.vin) == LogoCatalog.key(car.vin) }?.vin ?? vehicles.first?.vin
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func link() async {
        guard let vehicle = vehicles.first(where: { $0.vin == chosen }) else { return }
        working = true
        defer { working = false }
        do {
            try MyRenaultService.connect(car, email: email.trimmingCharacters(in: .whitespaces), password: password,
                                         vehicle: vehicle, context: context)
            _ = try? await MyRenaultService.refresh(car, context: context)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
