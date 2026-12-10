import SwiftUI
import AppKit

/// Fiche d'identité de la voiture en tête du résumé (voir la spec 2026-12-10).
struct CarIdentityCard: View {
    let car: Car
    var onOpenGarage: (Garage) -> Void = { _ in }

    var body: some View {
        let id = CarIdentity.make(for: car)
        let tint = Color(hex: car.colorHex)
        VStack(alignment: .leading, spacing: 12) {
            header(tint: tint)
            if !car.plate.isEmpty { LicensePlateView(plate: car.plate, country: car.country) }
            identityGrid(id)
            Divider()
            insuranceBox(id.insurance)
            if let ct = id.technicalInspection {
                watchRow(ct, symbol: "checkmark.seal.fill",
                         subtitle: ct.dueDate.map { "Prochain avant le \(Fmt.date($0))" })
            }
            if let m = id.nextMaintenance {
                watchRow(m, symbol: "wrench.and.screwdriver.fill", subtitle: "Entretien le plus proche")
            }
            if id.usualGarage != nil || id.registrationDocument != nil { Divider() }
            if let g = id.usualGarage { garageRow(g) }
            if let doc = id.registrationDocument { documentRow(doc) }
        }
        .padding(16)
        .padding(.leading, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background(tint))
    }

    // MARK: En-tête et identité

    private func header(tint: Color) -> some View {
        HStack(spacing: 14) {
            LogoMedallion(asset: BrandCatalog.logoName(for: car.brand),
                          fallbackText: CarIdentity.initials(of: car.brand), tint: tint, size: 84)
            VStack(alignment: .leading, spacing: 4) {
                Text(car.name).font(.title.bold()).lineLimit(2)
                let sub = [car.brand, car.modelName].filter { !$0.isEmpty }.joined(separator: " ")
                if !sub.isEmpty { Text(sub).foregroundStyle(.secondary) }
            }
        }
    }

    private func identityGrid(_ id: CarIdentity) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
            if !car.vin.isEmpty {
                GridRow {
                    key("N° de châssis")
                    HStack(spacing: 6) {
                        Text(car.vin).font(.system(.body, design: .monospaced)).textSelection(.enabled)
                        Button("Copier") { Pasteboard.copy(car.vin) }.controlSize(.small)
                    }
                }
            }
            GridRow {
                key("1re immat.")
                HStack(spacing: 0) {
                    Text(Fmt.date(car.firstRegistrationDate))
                    if let years = id.ageYears { Text(" · " + CarIdentity.ageText(years: years)).bold() }
                }
            }
            GridRow { key("Carburant"); Text(car.fuel.label) }
            if car.country == .be {
                GridRow {
                    key("Pays")
                    Text([car.country.label, car.beRegion?.label].compactMap { $0 }.joined(separator: " · "))
                }
            }
            if let km = id.estimatedKm {
                GridRow { key("Km estimé"); Text(Fmt.km(km)).bold() }
            }
        }
    }

    private func key(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(.secondary).gridColumnAlignment(.trailing)
    }

    // MARK: À surveiller

    private func insuranceBox(_ ins: CarIdentity.Insurance?) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let tint: Color = ins == nil ? .gray : .blue
        return HStack(spacing: 12) {
            LogoMedallion(asset: ins?.logoAsset, fallbackText: ins.map { CarIdentity.initials(of: $0.insurer) } ?? "",
                          fallbackSymbol: "shield.lefthalf.filled", tint: tint, size: 64, outline: .rounded)
            VStack(alignment: .leading, spacing: 2) {
                Text("ASSURANCE").font(.caption2.bold()).foregroundStyle(.secondary)
                if let ins {
                    Text(ins.insurer).font(.title3.bold())
                    if let date = ins.watched.dueDate {
                        Text("jusqu'au \(Fmt.date(date))").font(.caption).foregroundStyle(.secondary)
                    }
                } else {
                    Text("Aucune assurance enregistrée").foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            if let ins {
                VStack(alignment: .trailing, spacing: 6) {
                    DueChip(watched: ins.watched)
                    if let doc = ins.document {
                        Button { NSWorkspace.shared.open(DocumentStore.shared.url(for: doc)) } label: {
                            Label("Carte d'assurance", systemImage: "doc.text.fill")
                        }
                        .controlSize(.small)
                        .help("Ouvrir \(doc.originalName)")
                    }
                }
            }
        }
        .padding(10)
        .background(shape.fill(tint.opacity(0.08)).shadow(color: .black.opacity(0.12), radius: 3, y: 2))
        .overlay(shape.strokeBorder(tint.opacity(0.25)))
    }

    private func watchRow(_ w: CarIdentity.Watched, symbol: String, subtitle: String?) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).font(.title3).foregroundStyle(w.status.color.gradient).frame(width: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(w.label).fontWeight(.semibold)
                if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 0)
            DueChip(watched: w)
        }
    }

    // MARK: Pratique

    private func garageRow(_ g: CarIdentity.UsualGarage) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "wrench.adjustable.fill").font(.title3).foregroundStyle(.secondary).frame(width: 28)
            VStack(alignment: .leading, spacing: 1) {
                Button { onOpenGarage(g.garage) } label: {
                    Text(g.garage.name).fontWeight(.semibold).underline().foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.plain)
                .help("Ouvrir la fiche du garage")
                Text("Garage habituel · \(g.invoiceCount) intervention\(g.invoiceCount > 1 ? "s" : "")")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if let url = ContactLinks.phoneURL(g.garage.phone) {
                Button { NSWorkspace.shared.open(url) } label: { Label("Appeler", systemImage: "phone.fill") }
                    .controlSize(.small)
            }
        }
    }

    private func documentRow(_ doc: StoredDocument) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "doc.text.fill").font(.title3).foregroundStyle(.secondary).frame(width: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text("Carte grise").fontWeight(.semibold)
                Text("Dans les documents du véhicule").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Button("Ouvrir") { NSWorkspace.shared.open(DocumentStore.shared.url(for: doc)) }.controlSize(.small)
        }
    }

    // MARK: Fond en relief

    private func background(_ tint: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return shape
            .fill(LinearGradient(colors: [Color(nsColor: .controlBackgroundColor), Color(nsColor: .underPageBackgroundColor)],
                                 startPoint: .top, endPoint: .bottom))
            .overlay(alignment: .leading) { Rectangle().fill(tint.gradient).frame(width: 6) }
            .clipShape(shape)
            .overlay(shape.strokeBorder(.black.opacity(0.08)))
            .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
    }
}

/// Pastille colorée d'une échéance (texte de `DueChipText`).
private struct DueChip: View {
    let watched: CarIdentity.Watched

    var body: some View {
        Text(DueChipText.text(status: watched.status, dueDate: watched.dueDate, remainingKm: watched.remainingKm, now: .now))
            .font(.caption.bold())
            .padding(.horizontal, 9).padding(.vertical, 4)
            .background(Capsule().fill(watched.status.color.gradient))
            .foregroundStyle(.white)
            .shadow(color: watched.status.color.opacity(0.4), radius: 3, y: 2)
            .fixedSize()
    }
}
