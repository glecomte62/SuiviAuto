# Fiche d'identité de la voiture — plan de réalisation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** remplacer l'en-tête du résumé de la voiture par une fiche d'identité en relief (logos de la marque et de l'assureur en grand, plaque dessinée, VIN, âge, assurance, CT, entretien, garage habituel, carte grise).

**Architecture :** deux briques pures et testées (`DueChipText` pour le texte des pastilles, `CarIdentity` pour extraire les infos d'une `Car`), trois vues (`LicensePlateView`, `LogoMedallion`, `CarIdentityCard`) branchées dans `CarSummaryView`. Aucun changement de modèle.

**Tech Stack :** Swift 6, SwiftUI, SwiftData, XCTest, macOS 27. Projet généré par XcodeGen (`project.yml`) : tout nouveau fichier dans `SuiviAuto/` ou `SuiviAutoTests/` est pris en compte automatiquement.

Spec : `docs/superpowers/specs/2026-12-10-fiche-identite-design.md`.

**Conventions du dépôt :**
- Tests : `scripts/test.sh` (régénère le projet puis lance tous les tests ; affiche `TESTS OK`). Un seul fichier : `scripts/test.sh -only-testing:SuiviAutoTests/<Classe>`.
- Commits avec l'adresse noreply déjà configurée dans le dépôt ; terminer chaque message par une ligne vide puis `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Le dépôt est dans iCloud Drive : si la compilation échoue sur une « invalid redeclaration », chercher des doublons `* 2.swift` (`find . -name '* [0-9].*' -not -path '*/DerivedData/*'`), vérifier qu'ils sont identiques à l'original (`cmp`) et les retirer.
- Aides de test : `T.calendar` (grégorien UTC, fr_FR), `T.date("2026-01-10")`, `T.makeContext()` (SwiftData en mémoire).

## Fichiers

| Fichier | Rôle |
|---|---|
| Create `SuiviAuto/Logic/DueChipText.swift` | Texte d'une pastille (« ✓ 4 mois », « dans 15 j », « 800 km », « dépassé »). |
| Create `SuiviAuto/Logic/CarIdentity.swift` | Infos de la fiche calculées depuis une `Car` (âge, assurance, CT, entretien, garage, carte grise, initiales). |
| Create `SuiviAuto/Views/Components/LicensePlateView.swift` | Plaque française ou belge dessinée. |
| Create `SuiviAuto/Views/Components/LogoMedallion.swift` | Logo en relief, ou initiales, ou pictogramme. |
| Create `SuiviAuto/Views/Car/CarIdentityCard.swift` | La fiche. |
| Modify `SuiviAuto/Views/Car/CarSummaryView.swift` | Remplace la carte d'en-tête par la fiche ; paramètre `onOpenGarage`. |
| Modify `SuiviAuto/Views/ContentView.swift:48` | Fournit `onOpenGarage`. |
| Create `SuiviAutoTests/DueChipTextTests.swift`, `SuiviAutoTests/CarIdentityTests.swift` | Tests. |
| Modify `docs/GUIDE.md`, `README.md`, `project.yml` | Guide, nouveautés, version 2.2. |

---

### Task 1 : Texte des pastilles (`DueChipText`)

**Files :**
- Create : `SuiviAuto/Logic/DueChipText.swift`
- Test : `SuiviAutoTests/DueChipTextTests.swift`

- [ ] **Step 1 : Écrire les tests**

```swift
import XCTest
@testable import SuiviAuto

final class DueChipTextTests: XCTestCase {
    let now = T.date("2026-01-10")

    func text(_ status: DueStatus, _ date: String?, km: Int? = nil) -> String {
        DueChipText.text(status: status, dueDate: date.map { T.date($0) }, remainingKm: km, now: now, calendar: T.calendar)
    }

    func testOverdueAlwaysSaysOverdue() {
        XCTAssertEqual(text(.overdue, "2026-01-01"), "dépassé")
        XCTAssertEqual(text(.overdue, nil, km: -300), "dépassé")
    }

    func testOkUsesMonthsWeeksDays() {
        XCTAssertEqual(text(.ok, "2026-05-30"), "✓ 4 mois")      // 140 jours
        XCTAssertEqual(text(.ok, "2026-03-11"), "✓ 2 mois")      // 60 jours
    }

    func testSoonUsesWeeksOrDays() {
        XCTAssertEqual(text(.soon, "2026-02-07"), "dans 4 sem.") // 28 jours
        XCTAssertEqual(text(.soon, "2026-01-24"), "dans 2 sem.") // 14 jours
        XCTAssertEqual(text(.soon, "2026-01-23"), "dans 13 j")
        XCTAssertEqual(text(.soon, "2026-01-10"), "aujourd'hui")
    }

    func testKmWinsWhenItMakesTheDeadlineClose() {
        XCTAssertEqual(text(.soon, "2026-06-01", km: 800), Fmt.km(800))
    }

    func testDateWinsWhenKmIsFar() {
        XCTAssertEqual(text(.ok, "2026-05-30", km: 9_000), "✓ 4 mois")
    }

    func testKmOnlyWhenNoDate() {
        XCTAssertEqual(text(.ok, nil, km: 2_100), "✓ " + Fmt.km(2_100))
    }

    func testNothingKnownFallsBackToStatusLabel() {
        XCTAssertEqual(text(.ok, nil), DueStatus.ok.label)
    }
}
```

- [ ] **Step 2 : Vérifier l'échec**

Run : `scripts/test.sh -only-testing:SuiviAutoTests/DueChipTextTests`
Expected : échec de compilation (« cannot find 'DueChipText' in scope »).

- [ ] **Step 3 : Implémenter**

```swift
import Foundation

/// Texte court d'une pastille d'échéance : « ✓ 4 mois », « dans 15 j », « 800 km », « dépassé ».
enum DueChipText {
    /// Km restants s'ils sont connus et ≤ seuil (c'est le km qui rend l'échéance proche), sinon la date (déjà la plus
    /// proche entre date limite et date estimée par le km), sinon les km restants.
    static func text(status: DueStatus, dueDate: Date?, remainingKm: Int?, now: Date, calendar: Calendar = .current) -> String {
        if status == .overdue { return "dépassé" }
        let check = status == .ok ? "✓ " : ""
        if let km = remainingKm, km <= DueThresholds.soonKm || dueDate == nil {
            return check + Fmt.km(km)
        }
        guard let dueDate else { return status.label }
        let days = DueStatusEvaluator.daysBetween(now, dueDate, calendar: calendar)
        if days <= 0 { return "aujourd'hui" }
        let span = duration(days: days)
        return status == .ok ? "✓ \(span)" : "dans \(span)"
    }

    /// ≥ 60 jours : mois entiers (30 jours) ; ≥ 14 jours : semaines ; sinon jours.
    static func duration(days: Int) -> String {
        if days >= 60 { return "\(days / 30) mois" }
        if days >= 14 { return "\(days / 7) sem." }
        return "\(days) j"
    }
}
```

- [ ] **Step 4 : Vérifier le succès**

Run : `scripts/test.sh -only-testing:SuiviAutoTests/DueChipTextTests`
Expected : `TESTS OK`.

- [ ] **Step 5 : Commit**

```bash
git add SuiviAuto/Logic/DueChipText.swift SuiviAutoTests/DueChipTextTests.swift
git commit -m "feat: texte des pastilles d'échéance

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2 : Infos de la fiche (`CarIdentity`)

**Files :**
- Create : `SuiviAuto/Logic/CarIdentity.swift`
- Test : `SuiviAutoTests/CarIdentityTests.swift`

- [ ] **Step 1 : Écrire les tests**

```swift
import XCTest
import SwiftData
@testable import SuiviAuto

final class CarIdentityTests: XCTestCase {
    var ctx: ModelContext!
    var car: Car!
    let now = T.date("2026-01-10")

    override func setUpWithError() throws {
        ctx = try T.makeContext()
        car = Car(name: "Espace", firstRegistrationDate: T.date("2019-03-12"))
        ctx.insert(car)
        try ctx.save()
    }

    func identity() -> CarIdentity { CarIdentity.make(for: car, now: now, calendar: T.calendar) }

    @discardableResult
    func invoice(_ date: String, garage: Garage?, status: InterventionStatus = .facture) -> Intervention {
        let i = Intervention(date: T.date(date), mileage: 10_000, kind: .entretien, status: status)
        ctx.insert(i); i.car = car; i.garageRef = garage
        return i
    }

    func garage(_ name: String) -> Garage { let g = Garage(name: name); ctx.insert(g); return g }

    @discardableResult
    func deadline(_ label: String, _ date: String, insurer: String = "") -> Deadline {
        let d = Deadline(label: label, dueDate: T.date(date), repeatsYearly: true)
        d.insurer = insurer
        ctx.insert(d); d.car = car
        return d
    }

    @discardableResult
    func document(_ label: String, added: String) -> StoredDocument {
        let doc = StoredDocument(fileName: UUID().uuidString + ".pdf", originalName: "x.pdf", kind: .pdf, addedAt: T.date(added))
        doc.label = label
        ctx.insert(doc); doc.car = car
        return doc
    }

    // MARK: Âge

    func testAgeInFullYears() {
        XCTAssertEqual(identity().ageYears, 6)                       // 12/03/2019 → 10/01/2026
        car.firstRegistrationDate = T.date("2019-01-10")
        XCTAssertEqual(identity().ageYears, 7)                       // anniversaire le jour même
        car.firstRegistrationDate = T.date("2019-01-11")
        XCTAssertEqual(identity().ageYears, 6)                       // anniversaire demain
    }

    func testAgeInTheFutureIsNil() {
        car.firstRegistrationDate = T.date("2026-02-01")
        XCTAssertNil(identity().ageYears)
    }

    func testAgeText() {
        XCTAssertEqual(CarIdentity.ageText(years: 0), "moins d'un an")
        XCTAssertEqual(CarIdentity.ageText(years: 1), "1 an")
        XCTAssertEqual(CarIdentity.ageText(years: 7), "7 ans")
    }

    // MARK: Assurance

    func testNoInsurance() {
        deadline("Pneus hiver", "2026-11-01")
        deadline("Vide", "2026-02-01", insurer: "   ")
        XCTAssertNil(identity().insurance)
    }

    func testNearestInsuranceWins() throws {
        deadline("Assurance caravane", "2027-04-30", insurer: "AXA")
        deadline("Assurance voiture", "2026-06-30", insurer: " Ethias ")
        try ctx.save()
        let ins = try XCTUnwrap(identity().insurance)
        XCTAssertEqual(ins.insurer, "Ethias")
        XCTAssertEqual(ins.watched.dueDate, T.date("2026-06-30"))
        XCTAssertEqual(ins.watched.status, .ok)
        XCTAssertEqual(ins.logoAsset, InsurerCatalog.logoName(for: "Ethias"))
    }

    // MARK: CT et entretien

    func testTechnicalInspectionAndNextMaintenance() throws {
        car.addDefaultRules(in: ctx)
        try ctx.save()
        let id = identity()
        XCTAssertEqual(id.technicalInspection?.label, "Contrôle technique")
        let first = DueAggregator.items(for: car, now: now, calendar: T.calendar)
            .first { if case .rule = $0.source { return true } else { return false } }
        XCTAssertEqual(id.nextMaintenance?.label, first?.label)
        XCTAssertEqual(id.nextMaintenance?.dueDate, first?.dueDate)
    }

    func testNoRuleMeansNoMaintenance() {
        XCTAssertNil(identity().nextMaintenance)
    }

    // MARK: Garage habituel

    func testUsualGarageIsMostFrequent() throws {
        let nord = garage("Garage du Nord"), sud = garage("Garage du Sud")
        invoice("2024-01-01", garage: nord); invoice("2024-06-01", garage: nord)
        invoice("2025-12-01", garage: sud)
        invoice("2025-12-02", garage: sud, status: .devis)           // devis ignoré
        invoice("2025-12-03", garage: nil)                            // sans fiche ignoré
        try ctx.save()
        let usual = try XCTUnwrap(identity().usualGarage)
        XCTAssertEqual(usual.garage.name, "Garage du Nord")
        XCTAssertEqual(usual.invoiceCount, 2)
    }

    func testUsualGarageTieGoesToMostRecent() throws {
        let nord = garage("Garage du Nord"), sud = garage("Garage du Sud")
        invoice("2024-01-01", garage: nord)
        invoice("2025-01-01", garage: sud)
        try ctx.save()
        XCTAssertEqual(identity().usualGarage?.garage.name, "Garage du Sud")
    }

    func testNoGarage() {
        XCTAssertNil(identity().usualGarage)
    }

    // MARK: Carte grise

    func testRegistrationDocumentIsMostRecentCaseInsensitive() throws {
        document("Carte grise", added: "2024-01-01")
        let recent = document("carte GRISE", added: "2025-01-01")
        document("Certificat de conformité", added: "2026-01-01")
        try ctx.save()
        XCTAssertEqual(identity().registrationDocument?.fileName, recent.fileName)
    }

    func testNoRegistrationDocument() {
        document("Certificat de conformité", added: "2026-01-01")
        XCTAssertNil(identity().registrationDocument)
    }

    // MARK: Initiales

    func testInitials() {
        XCTAssertEqual(CarIdentity.initials(of: "Mutuelle Imaginaire"), "MI")
        XCTAssertEqual(CarIdentity.initials(of: "dacia"), "D")
        XCTAssertEqual(CarIdentity.initials(of: "Rolls-Royce Motor Cars"), "RR")
        XCTAssertEqual(CarIdentity.initials(of: "  "), "")
        XCTAssertEqual(CarIdentity.initials(of: "123 Assur"), "A")
    }
}
```

- [ ] **Step 2 : Vérifier l'échec**

Run : `scripts/test.sh -only-testing:SuiviAutoTests/CarIdentityTests`
Expected : échec de compilation (« cannot find 'CarIdentity' in scope »).

- [ ] **Step 3 : Implémenter**

```swift
import Foundation

/// Infos de la fiche d'identité d'une voiture (résumé). Lecture seule du modèle.
struct CarIdentity {
    struct Watched: Equatable {
        let label: String
        let dueDate: Date?
        let remainingKm: Int?
        let status: DueStatus
    }

    struct Insurance: Equatable {
        let insurer: String
        let logoAsset: String?
        let watched: Watched
    }

    struct UsualGarage {
        let garage: Garage
        let invoiceCount: Int
    }

    let ageYears: Int?
    let estimatedKm: Int?
    let insurance: Insurance?
    let technicalInspection: Watched?
    let nextMaintenance: Watched?
    let usualGarage: UsualGarage?
    let registrationDocument: StoredDocument?

    static func make(for car: Car, now: Date = .now, calendar: Calendar = .current) -> CarIdentity {
        let estimator = CarAnalytics.estimator(for: car, now: now, calendar: calendar)
        let km = estimator.estimatedCurrentMileage
        let items = DueAggregator.items(for: car, now: now, calendar: calendar)

        func remaining(_ dueKm: Int?) -> Int? {
            guard let dueKm, let km else { return nil }
            return dueKm - km
        }
        func watched(_ item: DueItem) -> Watched {
            Watched(label: item.label, dueDate: item.dueDate, remainingKm: remaining(item.dueKm), status: item.status)
        }

        let ct = items.first { $0.source == .technicalInspection }.map(watched)
        let maintenance = items.first { if case .rule = $0.source { return true } else { return false } }.map(watched)

        return CarIdentity(
            ageYears: age(of: car, now: now, calendar: calendar),
            estimatedKm: km,
            insurance: insurance(of: car, estimator: estimator, now: now, calendar: calendar),
            technicalInspection: ct,
            nextMaintenance: maintenance,
            usualGarage: usualGarage(of: car),
            registrationDocument: registrationDocument(of: car))
    }

    /// Années pleines depuis la 1re immatriculation ; nil si elle est dans le futur.
    static func age(of car: Car, now: Date, calendar: Calendar) -> Int? {
        guard car.firstRegistrationDate <= now else { return nil }
        return calendar.dateComponents([.year], from: car.firstRegistrationDate, to: now).year
    }

    static func ageText(years: Int) -> String {
        switch years {
        case ..<1: "moins d'un an"
        case 1: "1 an"
        default: "\(years) ans"
        }
    }

    /// Échéance avec assureur la plus proche.
    static func insurance(of car: Car, estimator: MileageEstimator, now: Date, calendar: Calendar) -> Insurance? {
        let candidates = car.deadlines.compactMap { d -> (name: String, deadline: Deadline, due: DeadlineDue)? in
            let name = d.insurer.trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { return nil }
            let due = DeadlineScheduler.due(mode: d.mode, dueDate: d.dueDate, targetMileage: d.targetMileage,
                                            estimator: estimator, now: now, calendar: calendar)
            return (name, d, due)
        }
        guard let best = candidates.min(by: {
            ($0.due.dueDate ?? .distantFuture, $0.deadline.uuid.uuidString) < ($1.due.dueDate ?? .distantFuture, $1.deadline.uuid.uuidString)
        }) else { return nil }
        return Insurance(insurer: best.name, logoAsset: InsurerCatalog.logoName(for: best.name),
                         watched: Watched(label: best.deadline.label, dueDate: best.due.dueDate,
                                          remainingKm: best.due.remainingKm, status: best.due.status))
    }

    /// Garage le plus fréquent parmi les factures reliées à une fiche ; égalité → facture la plus récente.
    static func usualGarage(of car: Car) -> UsualGarage? {
        let invoices = car.interventions.filter { $0.status == .facture && $0.garageRef != nil }
        let groups = Dictionary(grouping: invoices) { $0.garageRef!.persistentModelID }
        guard let best = groups.values.max(by: { a, b in
            (a.count, a.map(\.date).max()!) < (b.count, b.map(\.date).max()!)
        }), let garage = best.first?.garageRef else { return nil }
        return UsualGarage(garage: garage, invoiceCount: best.count)
    }

    /// Document du véhicule « Carte grise » (casse ignorée) le plus récent.
    static func registrationDocument(of car: Car) -> StoredDocument? {
        car.documents
            .filter { $0.label.trimmingCharacters(in: .whitespaces).localizedCaseInsensitiveCompare("Carte grise") == .orderedSame }
            .max { $0.addedAt < $1.addedAt }
    }

    /// Premières lettres des deux premiers mots contenant une lettre, en majuscules.
    static func initials(of name: String) -> String {
        name.split(whereSeparator: { $0.isWhitespace || $0 == "-" })
            .filter { $0.contains(where: \.isLetter) }
            .prefix(2)
            .compactMap { $0.first(where: \.isLetter).map { String($0).uppercased() } }
            .joined()
    }
}
```

- [ ] **Step 4 : Vérifier le succès**

Run : `scripts/test.sh -only-testing:SuiviAutoTests/CarIdentityTests`
Expected : `TESTS OK`. Si `testAgeInFullYears` échoue sur l'anniversaire, vérifier que `T.calendar` est bien passé (fuseau UTC).

- [ ] **Step 5 : Commit**

```bash
git add SuiviAuto/Logic/CarIdentity.swift SuiviAutoTests/CarIdentityTests.swift
git commit -m "feat: infos de la fiche d'identité de la voiture

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3 : Plaque et médaillon de logo

**Files :**
- Create : `SuiviAuto/Views/Components/LicensePlateView.swift`
- Create : `SuiviAuto/Views/Components/LogoMedallion.swift`

Vues sans logique : pas de test unitaire, la compilation suffit à cette étape (vérification à l'œil en Task 4).

- [ ] **Step 1 : `LicensePlateView`**

```swift
import SwiftUI

/// Plaque d'immatriculation dessinée : France (bande bleue « F », noir) ou Belgique (bande bleue « B », rouge).
struct LicensePlateView: View {
    let plate: String
    let country: Country

    private var ink: Color { country == .be ? Color(red: 0.72, green: 0.04, blue: 0.06) : .black }
    private static let euroBlue = Color(red: 0.04, green: 0.25, blue: 0.66)

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        HStack(spacing: 0) {
            VStack(spacing: 1) {
                Image(systemName: "star.circle").font(.system(size: 9, weight: .bold)).foregroundStyle(.yellow)
                Text(country == .be ? "B" : "F").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
            }
            .frame(width: 18)
            .frame(maxHeight: .infinity)
            .background(Self.euroBlue)
            Text(plate.uppercased())
                .font(.system(size: 17, weight: .bold, design: .monospaced))
                .tracking(1.5)
                .foregroundStyle(ink)
                .padding(.horizontal, 10).padding(.vertical, 4)
        }
        .fixedSize()
        .background(shape.fill(.white))
        .clipShape(shape)
        .overlay(shape.strokeBorder(ink, lineWidth: 2))
        .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
        .textSelection(.enabled)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Immatriculation \(plate)")
    }
}
```

- [ ] **Step 2 : `LogoMedallion`**

```swift
import SwiftUI

/// Grand logo en relief (marque ou assureur). Sans logo : initiales sur fond `tint`, ou pictogramme si pas de nom.
struct LogoMedallion: View {
    enum Outline { case circle, rounded }

    let asset: String?
    let fallbackText: String
    var fallbackSymbol: String = "car.fill"
    let tint: Color
    let size: CGFloat
    var outline: Outline = .circle

    private var shape: AnyShape {
        outline == .circle ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
    }

    var body: some View {
        ZStack {
            if let asset {
                shape.fill(LinearGradient(colors: [.white, Color(white: 0.9)], startPoint: .top, endPoint: .bottom))
                Image(asset).resizable().scaledToFit().padding(size * 0.11)
            } else {
                shape.fill(tint.gradient)
                if fallbackText.isEmpty {
                    Image(systemName: fallbackSymbol).font(.system(size: size * 0.4)).foregroundStyle(.white)
                } else {
                    Text(fallbackText)
                        .font(.system(size: size * 0.36, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.5)
                }
            }
        }
        .frame(width: size, height: size)
        .overlay(shape.stroke(.black.opacity(0.1), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.28), radius: 4, y: 2)
        .accessibilityHidden(true)
    }
}
```

- [ ] **Step 3 : Compiler**

Run : `scripts/build.sh`
Expected : `BUILD OK` (ou équivalent, sans erreur).

- [ ] **Step 4 : Commit**

```bash
git add SuiviAuto/Views/Components/LicensePlateView.swift SuiviAuto/Views/Components/LogoMedallion.swift
git commit -m "feat: plaque dessinée et médaillon de logo

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4 : La fiche et son branchement

**Files :**
- Create : `SuiviAuto/Views/Car/CarIdentityCard.swift`
- Modify : `SuiviAuto/Views/Car/CarSummaryView.swift` (carte d'en-tête, lignes 18-29)
- Modify : `SuiviAuto/Views/ContentView.swift:48`

- [ ] **Step 1 : `CarIdentityCard`**

```swift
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
            if let ins { DueChip(watched: ins.watched) }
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
                Button(g.garage.name) { onOpenGarage(g.garage) }.buttonStyle(.link).fontWeight(.semibold)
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
```

- [ ] **Step 2 : Brancher dans `CarSummaryView`**

Ajouter le paramètre sous `let car: Car` :

```swift
    var onOpenGarage: (Garage) -> Void = { _ in }
```

Remplacer la carte d'en-tête (le `Card(tint: tint) { HStack(spacing: 16) { … logo, nom, marque · modèle · plaque … } }` placé juste après `CarPhotoView(car: car)`) par :

```swift
                CarIdentityCard(car: car, onOpenGarage: onOpenGarage)
```

Le reste (`StatTile`, pièces et main-d'œuvre, échéances) ne change pas.

- [ ] **Step 3 : Brancher dans `ContentView`**

Ligne 48, remplacer `CarSummaryView(car: car)` par :

```swift
                    CarSummaryView(car: car, onOpenGarage: { selection = .garage($0) })
```

- [ ] **Step 4 : Tests et compilation**

Run : `scripts/test.sh`
Expected : `TESTS OK` (tous les tests, y compris Tasks 1-2).

- [ ] **Step 5 : Vérification à l'œil**

Run : `scripts/install.sh` puis ouvrir SuiviAuto, choisir une voiture, désélectionner toute intervention.
Vérifier : logo de marque 84 pt, plaque dessinée (essayer une voiture belge), bouton Copier du VIN, encadré assurance avec logo 64 pt ou « Aucune assurance enregistrée », pastilles colorées, clic sur le garage → fiche du garage, Ouvrir la carte grise ; en mode sombre aussi (Réglages Système > Apparence).

- [ ] **Step 6 : Commit**

```bash
git add SuiviAuto/Views/Car/CarIdentityCard.swift SuiviAuto/Views/Car/CarSummaryView.swift SuiviAuto/Views/ContentView.swift
git commit -m "feat: fiche d'identité dans le résumé de la voiture

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5 : Guide, version et livraison

**Files :** Modify `docs/GUIDE.md`, `README.md`, `project.yml`

- [ ] **Step 1 : Guide.** Dans `docs/GUIDE.md` :
  - dans l'encadré « Nouveautés » en tête, ajouter une ligne : `> **Nouveautés 2.2 :** fiche d'identité de la voiture dans le résumé (logos de la marque et de l'assureur, plaque, n° de châssis à copier, âge, assurance, CT, prochain entretien, garage habituel, carte grise).`
  - § 2, tableau, ligne « À droite (détail) » : remplacer « le résumé de la voiture » par « le résumé de la voiture, avec sa **fiche d'identité** (voir [§ 12](#12-le-tableau-de-bord)) » ;
  - § 12, remplacer le dernier paragraphe (« Le **résumé d'une voiture** … ») par :

```markdown
Le **résumé d'une voiture** (colonne de droite quand aucune intervention n'est sélectionnée) commence par sa **fiche d'identité** :

- le **logo de la marque** en grand, le nom et le modèle, et la **plaque** dessinée (française ou belge) ;
- le **n° de châssis** (bouton **Copier**), la 1re immatriculation et l'**âge**, le carburant, le km estimé ;
- l'**assurance** avec le **logo de l'assureur**, sa date de fin et une pastille (vert, orange, rouge) ; « Aucune assurance enregistrée » si aucune échéance n'a d'assureur (voir [§ 10](#10-les-échéances-assurance-pneus-courroie)) ;
- le **contrôle technique** et l'**entretien le plus proche**, avec leur pastille (« ✓ 4 mois », « dans 15 j », « 800 km », « dépassé ») ;
- le **garage habituel** (celui qui a le plus de factures ; clic sur son nom pour ouvrir sa fiche, bouton **Appeler**) et la **carte grise** si elle est rangée dans les documents du véhicule (bouton **Ouvrir**).

Une marque ou un assureur sans logo connu s'affiche avec ses initiales. Dessous : km estimé, dépenses de l'année et toutes les échéances de la voiture.
```

- [ ] **Step 2 : README.** Ajouter avant « **Nouveautés 2.1 :** » : `**Nouveautés 2.2 :** fiche d'identité de la voiture (logos marque et assureur en grand, plaque, VIN, âge, assurance, CT, entretien, garage habituel, carte grise).` suivi d'une ligne vide.

- [ ] **Step 3 : Version.** `project.yml` : `MARKETING_VERSION: "2.2"`, `CURRENT_PROJECT_VERSION: "6"`.

- [ ] **Step 4 :** `scripts/test.sh` → `TESTS OK`.

- [ ] **Step 5 : Commit** `docs: guide 2.2 et version 2.2`.

- [ ] **Step 6 : Livraison — demander l'accord de l'utilisateur avant** : fusion dans `main`, `git push origin main`, `scripts/make-dmg.sh`, `gh release create v2.2 dist/SuiviAuto-2.2.dmg --target main --title "SuiviAuto 2.2 — Fiche d'identité de la voiture" --notes "<nouveautés + installation, comme la 2.1>"`.

---

## Couverture de la spec

| Spec | Tâches |
|---|---|
| § 1 En-tête, logo 84 pt, plaque | 3, 4 |
| § 1 Identité (VIN + Copier, âge, carburant, pays, km) | 2, 4 |
| § 1 Assurance (logo 64 pt, encadré gris) | 2, 3, 4 |
| § 1 CT, entretien, pastilles | 1, 2, 4 |
| § 1 Garage habituel, carte grise | 2, 4 |
| § 1 Logo inconnu → initiales | 2, 3 |
| § 2 Architecture | 1-4 |
| § 4 Tests | 1, 2 |
| § 5 Livraison | 5 |
