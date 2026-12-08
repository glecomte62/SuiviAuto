# SuiviAuto 2.1 — Scans, VIN, logos et Belgique — plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** lire la carte grise, le PV de CT et l'attestation d'assurance (France et Belgique), compléter la fiche via le VIN, afficher les logos des marques et des assureurs, gérer les voitures belges (plaques, règles régionales du CT).

**Architecture :** la lecture de texte (PDFKit + Vision) est extraite d'`InvoiceOCRService` dans `DocumentTextReader` ; chaque document a son parseur pur et testé (`RegistrationTextParser`, `CTReportTextParser`, `InsuranceTextParser`) et un « brouillon » pur qui applique les valeurs au formulaire. L'UI réutilise le bandeau « Valeurs détectées » généralisé et une petite classe d'état `ScanSession`. Les logos sont des SVG dans le catalogue d'assets, choisis par `LogoCatalog`. Les règles du CT deviennent paramétrables (`CTRule`).

**Tech Stack :** Swift 5 / SwiftUI / SwiftData, macOS 27, PDFKit, Vision, URLSession (vPIC), XCTest, XcodeGen.

**Spec :** `docs/superpowers/specs/2026-12-08-v2-1-scans-vin-logos-design.md`

**Règles du dépôt :**
- Tests : `scripts/test.sh` (affiche `TESTS OK`). Un seul fichier : `scripts/test.sh -only-testing:SuiviAutoTests/<Classe>`.
- Commits avec l'adresse noreply déjà configurée dans le dépôt (ne pas la changer), message terminé par `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Jamais de vraie carte grise, attestation ou PV** dans le dépôt : uniquement des textes inventés (plaques `AB-123-CD`, `1-ABC-234`, VIN `VF1AAAAA012345678`…).
- Nouveaux fichiers dans `SuiviAuto/` ou `SuiviAutoTests/` : `xcodegen` (lancé par `scripts/test.sh`) les ajoute au projet.

---

## Structure des fichiers

| Fichier | Rôle |
|---|---|
| `SuiviAutoTests/Fixtures/v2_0/SuiviAuto.store` | base de référence 2.0 (Task 1) |
| `SuiviAuto/Models/Enums.swift` | + `Country`, `BERegion` |
| `SuiviAuto/Models/Car.swift`, `StoredDocument.swift`, `Deadline.swift`, `Intervention.swift` | nouveaux attributs (Task 2) |
| `SuiviAuto/Services/DocumentTextReader.swift` | lecture du texte d'un PDF / d'une image (extrait d'`InvoiceOCRService`) |
| `SuiviAuto/Logic/DetectedValue.swift` | ligne du bandeau + protocole `DetectedValuesConvertible` |
| `SuiviAuto/Logic/TextCase.swift` | « RENAULT » → « Renault », « E-TECH » → « E-Tech » |
| `SuiviAuto/Logic/Plate.swift`, `VIN.swift` | plaques FR/BE, VIN |
| `SuiviAuto/Logic/LogoCatalog.swift` | `LogoCatalog`, `BrandCatalog`, `InsurerCatalog` |
| `SuiviAuto/Logic/RegistrationTextParser.swift` | carte grise → `RegistrationExtraction` |
| `SuiviAuto/Logic/CTReportTextParser.swift` | PV de CT → `CTReportExtraction` |
| `SuiviAuto/Logic/InsuranceTextParser.swift` | attestation → `InsuranceExtraction` |
| `SuiviAuto/Logic/DocumentConsistency.swift` | avertissement plaque / VIN différents |
| `SuiviAuto/Logic/CTRule.swift` | règles du CT par pays / région |
| `SuiviAuto/Logic/RegistrationDraft.swift`, `InsuranceDraft.swift` | application des valeurs aux formulaires |
| `SuiviAuto/Services/VINDecoder.swift` | `VINInfo` + appel vPIC |
| `SuiviAuto/Services/VehicleDocuments.swift` | ajout de documents à la fiche voiture |
| `SuiviAuto/Views/Components/ScanSession.swift` | état d'une lecture en cours (annulation, dernière lecture gagnante) |
| `SuiviAuto/Views/Components/LogoImage.swift` | pastille de logo |
| `SuiviAuto/Views/Car/VehicleDocumentsCard.swift` | section « Documents du véhicule » |
| `SuiviAuto/Resources/Assets.xcassets/BrandLogos/`, `InsurerLogos/` | SVG |
| `scripts/add-logo.sh`, `docs/brand-logos-sources.md` | import des logos et provenance |

---

### Task 1 : Base de référence 2.0 (AVANT toute modification des modèles)

**Files :** Create (temporaire) `SuiviAutoTests/FixtureGeneratorV20.swift` · Create `SuiviAutoTests/Fixtures/v2_0/SuiviAuto.store`

- [ ] **Step 1 : Générateur.**

```swift
import SwiftData
import XCTest
@testable import SuiviAuto

/// Génère `Fixtures/v2_0/SuiviAuto.store` au schéma 2.0. À lancer une fois, puis supprimer ce fichier.
final class FixtureGeneratorV20: XCTestCase {
    func testGenerate() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SUIVIAUTO_GENERATE_FIXTURE_V20"] == "1")
        let fm = FileManager.default
        let out = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/v2_0")
        try fm.createDirectory(at: out, withIntermediateDirectories: true)
        let tmp = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }
        let store = tmp.appendingPathComponent("SuiviAuto.store")
        try autoreleasepool {
            let container = try ModelContainer(for: Schema(SchemaModels.all), configurations: ModelConfiguration(url: store))
            let ctx = ModelContext(container)
            let car = Car(name: "Clio", firstRegistrationDate: T.date("2018-03-01"))
            car.brand = "Renault"; car.plate = "AB-123-CD"
            ctx.insert(car)
            car.addDefaultRules(in: ctx)
            let garage = Garage(name: "Garage du Nord")
            ctx.insert(garage)
            let ct = Intervention(date: T.date("2024-02-10"), mileage: 60_000, kind: .controleTechnique)
            ctx.insert(ct); ct.car = car; ct.ctResult = .favorable; ct.amountCents = 7_990
            let oil = Intervention(date: T.date("2025-03-01"), mileage: 70_000, kind: .entretien, title: "Vidange")
            ctx.insert(oil); oil.car = car; oil.garageRef = garage; oil.garageTextMigrated = true
            oil.operations = [.vidange]
            let doc = StoredDocument(fileName: "fixture-facture.pdf", originalName: "facture.pdf", kind: .pdf)
            ctx.insert(doc); doc.intervention = oil
            let insurance = Deadline(label: "Assurance", dueDate: T.date("2026-06-01"), repeatsYearly: true)
            ctx.insert(insurance); insurance.car = car
            let belt = Deadline(label: "Courroie", dueDate: T.date("2026-01-01"), repeatsYearly: false)
            ctx.insert(belt); belt.car = car
            belt.mode = .km; belt.targetMileage = 120_000; belt.intervalKm = 120_000
            try ctx.save()
        }
        let dest = out.appendingPathComponent("SuiviAuto.store")
        for suffix in ["", "-wal", "-shm"] { try? fm.removeItem(atPath: dest.path + suffix) }
        try BackupService.copyStore(from: store, to: dest)
    }
}
```

- [ ] **Step 2 : Générer.** Run : `TEST_RUNNER_SUIVIAUTO_GENERATE_FIXTURE_V20=1 scripts/test.sh -only-testing:SuiviAutoTests/FixtureGeneratorV20`. Puis :
  - `sqlite3 SuiviAutoTests/Fixtures/v2_0/SuiviAuto.store 'PRAGMA integrity_check; SELECT COUNT(*) FROM ZINTERVENTION;'` → `ok` puis `2` ;
  - ne garder que `SuiviAuto.store` (supprimer `-wal`/`-shm` s'ils existent) ;
  - supprimer `SuiviAutoTests/FixtureGeneratorV20.swift`.
- [ ] **Step 3 : Commit.**

```bash
git add SuiviAutoTests/Fixtures/v2_0/SuiviAuto.store
git commit -m "test: base de référence au schéma 2.0

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2 : Modèles 2.1 et migration

**Files :** Modify `SuiviAuto/Models/Enums.swift`, `Car.swift`, `StoredDocument.swift`, `Deadline.swift`, `Intervention.swift`, `SuiviAuto/Services/DeletionService.swift` · Create `SuiviAutoTests/ModelV21Tests.swift` · Modify `SuiviAutoTests/UpgradeBackupTests.swift`, `SuiviAutoTests/DeletionServiceTests.swift`

- [ ] **Step 1 : Tests qui échouent** — `SuiviAutoTests/ModelV21Tests.swift` :

```swift
import SwiftData
import XCTest
@testable import SuiviAuto

final class ModelV21Tests: XCTestCase {
    func testOpensPreviousFixturesWithNewDefaults() throws {
        for name in ["v1_0", "v1_1", "v2_0"] {
            let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: tmp) }
            let store = try T.copyFixture(name, to: tmp)
            let container = try ModelContainer(for: Schema(SchemaModels.all), configurations: ModelConfiguration(url: store))
            let ctx = ModelContext(container)
            let cars = try ctx.fetch(FetchDescriptor<Car>())
            XCTAssertEqual(cars.count, 1, name)
            XCTAssertEqual(cars[0].country, .fr, name)
            XCTAssertNil(cars[0].beRegion, name)
            XCTAssertEqual(cars[0].documents, [], name)
            for d in try ctx.fetch(FetchDescriptor<Deadline>()) { XCTAssertEqual(d.insurer, "", name) }
            for i in try ctx.fetch(FetchDescriptor<Intervention>()) { XCTAssertNil(i.ctValidUntil, name) }
            for doc in try ctx.fetch(FetchDescriptor<StoredDocument>()) {
                XCTAssertNil(doc.car, name)
                XCTAssertEqual(doc.label, "", name)
            }
            if name == "v2_0" {
                XCTAssertEqual(cars[0].plate, "AB-123-CD")
                XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Intervention>()), 2)
                XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Deadline>()), 2)
                let docs = try ctx.fetch(FetchDescriptor<StoredDocument>())
                XCTAssertEqual(docs.count, 1)
                XCTAssertNotNil(docs[0].intervention)
            }
        }
    }

    func testCountryAndRegionRoundTrip() throws {
        let ctx = try T.makeContext()
        let car = Car(name: "Golf", firstRegistrationDate: T.date("2020-01-01"))
        ctx.insert(car)
        XCTAssertEqual(car.countryRaw, "fr")
        car.country = .be
        car.beRegion = .flandre
        try ctx.save()
        XCTAssertEqual(car.countryRaw, "be")
        XCTAssertEqual(car.beRegionRaw, "flandre")
        car.beRegion = nil
        XCTAssertNil(car.beRegionRaw)
    }

    func testCarDocumentsAreDeletedWithCar() throws {
        let ctx = try T.makeContext()
        let car = Car(name: "Clio", firstRegistrationDate: T.date("2020-01-01"))
        ctx.insert(car)
        let doc = StoredDocument(fileName: "cg.pdf", originalName: "carte grise.pdf", kind: .pdf)
        ctx.insert(doc); doc.car = car; doc.label = "Carte grise"
        try ctx.save()
        XCTAssertEqual(car.documents.count, 1)
        ctx.delete(car)
        try ctx.save()
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<StoredDocument>()), 0)
    }
}
```

Dans `UpgradeBackupTests`, ajouter :

```swift
    func testVersion20StoreIsDetectedAsNeedingMigration() throws {
        let store = try T.copyFixture("v2_0", to: base)
        XCTAssertFalse(try UpgradeBackup.isCompatibleWithCurrentModel(storeURL: store))
    }
```

Dans `DeletionServiceTests`, ajouter :

```swift
    func testDeleteCarRemovesVehicleDocumentFiles() throws {
        let (car, _, _) = try makeCarWithDocument()
        let src = root.appendingPathComponent("cg.pdf")
        try Data("cg".utf8).write(to: src)
        let doc = try store.importFile(at: src)
        ctx.insert(doc); doc.car = car
        try ctx.save()
        let url = store.url(for: doc)
        try DeletionService.delete(car, in: ctx, store: store)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }
```

- [ ] **Step 2 :** `scripts/test.sh -only-testing:SuiviAutoTests/ModelV21Tests` → échec de compilation (`country`, `documents`, `insurer`… inexistants).
- [ ] **Step 3 : Implémenter.**

`Enums.swift`, à la fin :

```swift
enum Country: String, CaseIterable, Identifiable, Codable {
    case fr, be
    var id: String { rawValue }
    var label: String {
        switch self {
        case .fr: "France"
        case .be: "Belgique"
        }
    }
}

enum BERegion: String, CaseIterable, Identifiable, Codable {
    case bruxelles, wallonie, flandre
    var id: String { rawValue }
    var label: String {
        switch self {
        case .bruxelles: "Bruxelles-Capitale"
        case .wallonie: "Wallonie"
        case .flandre: "Flandre"
        }
    }
}
```

`Car.swift` : après `var createdAt`, ajouter

```swift
    var countryRaw: String = "fr"
    var beRegionRaw: String?
```

après la relation `deadlines` :

```swift
    @Relationship(deleteRule: .cascade, inverse: \StoredDocument.car) var documents: [StoredDocument] = []
```

et après `var fuel` :

```swift
    var country: Country {
        get { Country(rawValue: countryRaw) ?? .fr }
        set { countryRaw = newValue.rawValue }
    }

    /// Région belge (rythme du CT). nil pour une voiture française.
    var beRegion: BERegion? {
        get { beRegionRaw.flatMap(BERegion.init(rawValue:)) }
        set { beRegionRaw = newValue?.rawValue }
    }
```

`StoredDocument.swift` : après `var deadline: Deadline?`

```swift
    var car: Car?
    /// Libellé facultatif (ex. « Carte grise ») pour les documents du véhicule.
    var label: String = ""
```

`Deadline.swift` : après `var intervalKm: Int?` → `var insurer: String = ""`.

`Intervention.swift` : après `var ctResultRaw: String?` →

```swift
    /// Date limite de validité imprimée sur le certificat de CT (prime sur le calcul).
    var ctValidUntil: Date?
```

`DeletionService.delete(_ car:)` : la liste des fichiers devient

```swift
        let names = car.interventions.flatMap { $0.documents.map(\.fileName) }
            + car.deadlines.flatMap { $0.documents.map(\.fileName) }
            + car.documents.map(\.fileName)
```

- [ ] **Step 4 :** `scripts/test.sh` → `TESTS OK` (dont `testOpensV10AndV11Fixtures` existant).
- [ ] **Step 5 : Commit** `feat: pays, région, documents du véhicule, assureur et validité du CT (modèles 2.1)`.

---

### Task 3 : `DocumentTextReader` (extraction de la lecture de texte)

**Files :** Create `SuiviAuto/Services/DocumentTextReader.swift` · Modify `SuiviAuto/Services/InvoiceOCRService.swift` · Create `SuiviAutoTests/DocumentFixtures.swift`, `SuiviAutoTests/DocumentTextReaderTests.swift`

- [ ] **Step 1 : Aides de test** — `SuiviAutoTests/DocumentFixtures.swift` :

```swift
import AppKit
import Foundation

/// Fabrique des documents de test (texte inventé) : PDF avec couche texte, image PNG.
enum DocumentFixtures {
    static func pdf(_ text: String, in dir: URL, name: String = "doc.pdf") throws -> URL {
        let url = dir.appendingPathComponent(name)
        var box = CGRect(x: 0, y: 0, width: 595, height: 842)
        let ctx = CGContext(url as CFURL, mediaBox: &box, nil)!
        ctx.beginPDFPage(nil)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        (text as NSString).draw(in: NSRect(x: 40, y: 300, width: 515, height: 500),
                                withAttributes: [.font: NSFont.systemFont(ofSize: 14)])
        NSGraphicsContext.restoreGraphicsState()
        ctx.endPDFPage()
        ctx.closePDF()
        return url
    }

    static func png(_ text: String, in dir: URL, name: String = "doc.png") throws -> URL {
        let size = NSSize(width: 1400, height: 700)
        let image = NSImage(size: size)
        image.lockFocus()
        NSColor.white.setFill(); NSRect(origin: .zero, size: size).fill()
        (text as NSString).draw(in: NSRect(x: 40, y: 40, width: 1320, height: 620),
                                withAttributes: [.font: NSFont.systemFont(ofSize: 44), .foregroundColor: NSColor.black])
        image.unlockFocus()
        let rep = NSBitmapImageRep(data: image.tiffRepresentation!)!
        let url = dir.appendingPathComponent(name)
        try rep.representation(using: .png, properties: [:])!.write(to: url)
        return url
    }
}
```

- [ ] **Step 2 : Tests qui échouent** — `SuiviAutoTests/DocumentTextReaderTests.swift` :

```swift
import XCTest
@testable import SuiviAuto

final class DocumentTextReaderTests: XCTestCase {
    var dir: URL!
    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    func testReadsPDFTextLayer() async throws {
        let url = try DocumentFixtures.pdf("D.1 RENAULT\nE VF1AAAAA012345678", in: dir)
        let text = try await DocumentTextReader.read(fileAt: url) { $0.contains("RENAULT") }
        XCTAssertTrue(text.contains("VF1AAAAA012345678"), text)
    }

    func testReadsImageWithVision() async throws {
        let url = try DocumentFixtures.png("CERTIFICAT D'IMMATRICULATION\nD.1 PEUGEOT", in: dir)
        let text = try await DocumentTextReader.read(fileAt: url) { _ in true }
        XCTAssertTrue(text.uppercased().contains("PEUGEOT"), text)
    }

    func testUnreadableFileThrows() async throws {
        let url = dir.appendingPathComponent("abime.pdf")
        try Data("pas un pdf".utf8).write(to: url)
        do {
            _ = try await DocumentTextReader.read(fileAt: url) { _ in true }
            XCTFail("erreur attendue")
        } catch {
            XCTAssertTrue(error is DocumentTextReader.ReadError)
        }
    }

    func testAnalyzeAppliesParser() async throws {
        let url = try DocumentFixtures.pdf("Total TTC 10,00", in: dir)
        let value = try await DocumentTextReader.analyze(fileAt: url,
                                                         parse: { $0.contains("TTC") ? 1 : 0 },
                                                         isEmpty: { $0 == 0 })
        XCTAssertEqual(value, 1)
    }
}
```

- [ ] **Step 3 :** `scripts/test.sh -only-testing:SuiviAutoTests/DocumentTextReaderTests` → échec de compilation.
- [ ] **Step 4 : Implémenter** — `SuiviAuto/Services/DocumentTextReader.swift`. Déplacer **tel quel** depuis `InvoiceOCRService` : `maxPages`, `minTextLayerCharsPerPage`, `maxRenderSide`, `textLayer(_:)`, `render(_:scale:)`, `recognize(_:orientation:)`. Puis :

```swift
import AppKit
import PDFKit
import UniformTypeIdentifiers
import Vision

/// Lit le texte d'un PDF ou d'une image, sur le Mac et hors ligne (couche texte du PDF, sinon Vision).
enum DocumentTextReader {
    enum ReadError: LocalizedError {
        case unreadable
        var errorDescription: String? { "Ce document ne peut pas être lu." }
    }

    static let maxPages = 3
    /// En dessous de ce nombre moyen de caractères par page, la couche texte d'un PDF est un simple filigrane : on lit l'image.
    static let minTextLayerCharsPerPage = 20
    private static let maxRenderSide: CGFloat = 4000

    /// `isUseful` : vrai si le texte contient ce que l'appelant cherche. La couche texte d'un PDF n'est retenue
    /// que si elle est utile et assez fournie ; sinon on lit l'image, sauf si cette lecture n'apporte rien d'utile.
    /// Lève `CancellationError` si l'appelant est annulé, `ReadError.unreadable` (ou l'erreur de Vision) sinon.
    static func read(fileAt url: URL, isUseful: @escaping @Sendable (String) -> Bool) async throws -> String {
        try Task.checkCancellation()
        let task = Task.detached(priority: .userInitiated) { try extract(at: url, isUseful: isUseful) }
        let result = try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
        try Task.checkCancellation()
        return result
    }

    /// Lecture + analyse : `parse` est appliqué au meilleur texte (voir `read`).
    static func analyze<Value>(fileAt url: URL, parse: @escaping @Sendable (String) -> Value,
                               isEmpty: @escaping @Sendable (Value) -> Bool) async throws -> Value {
        let text = try await read(fileAt: url) { !isEmpty(parse($0)) }
        return parse(text)
    }

    private static func extract(at url: URL, isUseful: (String) -> Bool) throws -> String {
        let type = UTType(filenameExtension: url.pathExtension)
        if type?.conforms(to: .pdf) == true {
            guard let doc = PDFDocument(url: url) else { throw ReadError.unreadable }
            let pages = (0..<min(doc.pageCount, maxPages)).compactMap { doc.page(at: $0) }
            let layer = pages.map(textLayer).joined(separator: "\n")
            let chars = layer.filter { !$0.isWhitespace }.count
            let layerUseful = isUseful(layer)
            if layerUseful, chars >= minTextLayerCharsPerPage * max(pages.count, 1) { return layer }
            var parts: [String] = []
            for page in pages {
                try Task.checkCancellation()
                let text: String? = autoreleasepool {
                    guard let image = render(page) else { return nil }
                    return try? recognize(image, orientation: .up)
                }
                if let text { parts.append(text) }
            }
            let ocr = parts.joined(separator: "\n")
            return (!isUseful(ocr) && layerUseful) ? layer : ocr
        }
        guard type?.conforms(to: .image) == true,
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw ReadError.unreadable }
        let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let orientation = (props?[kCGImagePropertyOrientation] as? UInt32).flatMap(CGImagePropertyOrientation.init) ?? .up
        try Task.checkCancellation()
        return try recognize(image, orientation: orientation)
    }

    // textLayer(_:), render(_:scale:), recognize(_:orientation:) : copiés sans changement depuis InvoiceOCRService.
}
```

`InvoiceOCRService.swift` devient :

```swift
import Foundation

/// Lit une facture ou un devis (PDF ou image), sur le Mac et hors ligne, puis l'analyse.
enum InvoiceOCRService {
    typealias OCRError = DocumentTextReader.ReadError
    static let maxPages = DocumentTextReader.maxPages
    static let minTextLayerCharsPerPage = DocumentTextReader.minTextLayerCharsPerPage

    static func analyze(fileAt url: URL, calendar: Calendar = .current) async throws -> InvoiceExtraction {
        try await DocumentTextReader.analyze(fileAt: url,
                                             parse: { InvoiceTextParser.parse($0, calendar: calendar) },
                                             isEmpty: { $0.isEmpty })
    }
}
```

- [ ] **Step 5 :** `scripts/test.sh` → `TESTS OK` ; `InvoiceOCRServiceTests` doit passer **sans modification**.
- [ ] **Step 6 : Commit** `refactor: lecture de texte des documents commune (DocumentTextReader)`.

---

### Task 4 : Bandeau « Valeurs détectées » générique

**Files :** Create `SuiviAuto/Logic/DetectedValue.swift`, `SuiviAutoTests/DetectedValueTests.swift` · Modify `SuiviAuto/Views/Components/DetectedValuesBanner.swift`, `SuiviAuto/Views/Interventions/InterventionFormView.swift`

- [ ] **Step 1 : Test qui échoue.**

```swift
import XCTest
@testable import SuiviAuto

final class DetectedValueTests: XCTestCase {
    func testInvoiceDetectedValuesInOrder() {
        let e = InvoiceExtraction(date: T.date("2026-03-05"), amountCents: 18_990, mileage: 45_230, operations: [.vidange])
        XCTAssertEqual(e.detectedValues.map(\.label), ["Date", "Montant", "Kilométrage", "Opérations"])
        XCTAssertEqual(e.detectedValues.last?.value, "Vidange")
        XCTAssertEqual(InvoiceExtraction().detectedValues, [])
    }
}
```

- [ ] **Step 2 :** run → échec de compilation.
- [ ] **Step 3 : Implémenter** `SuiviAuto/Logic/DetectedValue.swift` :

```swift
import Foundation

/// Une ligne du bandeau « Valeurs détectées ».
struct DetectedValue: Equatable, Identifiable {
    let label: String
    let value: String
    var id: String { label }
}

protocol DetectedValuesConvertible {
    var detectedValues: [DetectedValue] { get }
}

extension InvoiceExtraction: DetectedValuesConvertible {
    var detectedValues: [DetectedValue] {
        var v: [DetectedValue] = []
        if let date { v.append(.init(label: "Date", value: Fmt.date(date))) }
        if let amountCents { v.append(.init(label: "Montant", value: Money.format(cents: amountCents))) }
        if let mileage { v.append(.init(label: "Kilométrage", value: Fmt.km(mileage))) }
        if !operations.isEmpty { v.append(.init(label: "Opérations", value: operations.map(\.label).joined(separator: ", "))) }
        return v
    }
}
```

Dans `DetectedValuesBanner`, remplacer `let extraction: InvoiceExtraction?` par :

```swift
    var title = "Valeurs détectées"
    /// nil pendant la lecture.
    let values: [DetectedValue]?
    /// Avertissements (ex. document d'une autre voiture), affichés en orange au-dessus des valeurs.
    var warnings: [String] = []
    var readingText = "Lecture du document…"
```

Corps : `Text(title)` ; après le message d'échec, `ForEach(warnings, id: \.self) { Label($0, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }` ; `if let values { if values.isEmpty { Text("Aucune information reconnue dans ce document")… } else { Grid { ForEach(values) { line($0.label, $0.value) } }.font(.callout) } } else { ProgressView + Text(readingText) }` ; bouton « Appliquer » visible si `values?.isEmpty == false`.

`InterventionFormView` : `DetectedValuesBanner(values: extraction?.detectedValues, failureMessage: analysisFailure, onApply: applyExtraction, onDismiss: dismissExtraction)`.

- [ ] **Step 4 :** `scripts/test.sh` → `TESTS OK`. Lancer l'app (`scripts/build.sh` puis ouvrir), glisser une facture dans une intervention : le bandeau s'affiche comme avant.
- [ ] **Step 5 : Commit** `refactor: bandeau de valeurs détectées générique`.

---

### Task 5 : Plaques et VIN

**Files :** Create `SuiviAuto/Logic/Plate.swift`, `SuiviAuto/Logic/VIN.swift`, `SuiviAutoTests/PlateVINTests.swift`

- [ ] **Step 1 : Tests qui échouent.**

```swift
import XCTest
@testable import SuiviAuto

final class PlateVINTests: XCTestCase {
    func testNormalizeFrenchAndBelgian() {
        XCTAssertEqual(Plate.normalize("ab 123 cd")?.plate, "AB-123-CD")
        XCTAssertEqual(Plate.normalize("AB123CD")?.country, .fr)
        XCTAssertEqual(Plate.normalize("1abc234")?.plate, "1-ABC-234")
        XCTAssertEqual(Plate.normalize("1-ABC-234")?.country, .be)
        XCTAssertEqual(Plate.normalize("ABC 123")?.plate, "ABC-123")   // ancienne plaque belge
        XCTAssertNil(Plate.normalize("AI-123-CD"))                        // I interdit en France
        XCTAssertNil(Plate.normalize("123 ABC 59"))
    }

    func testIsValidDependsOnCountry() {
        XCTAssertTrue(Plate.isValid("AB-123-CD", country: .fr))
        XCTAssertFalse(Plate.isValid("1-ABC-234", country: .fr))
        XCTAssertTrue(Plate.isValid("1-ABC-234", country: .be))
        XCTAssertTrue(Plate.isValid("ABC-123", country: .be))
    }

    func testDetectInText() {
        let found = Plate.detect(in: "Véhicule immatriculé AB-123-CD, ancien 2 XYZ 987.")
        XCTAssertEqual(found.map(\.plate), ["AB-123-CD", "2-XYZ-987"])
        XCTAssertEqual(found.map(\.country), [.fr, .be])
        XCTAssertEqual(Plate.detect(in: "VIN VF1AAAAA012345678"), [])   // jamais à l'intérieur d'un VIN
        XCTAssertEqual(Plate.detect(in: "TVA 123 456"), [])
    }

    func testKeyIgnoresSeparators() {
        XCTAssertEqual(Plate.key("ab-123 cd"), "AB123CD")
    }

    func testVINValidation() {
        XCTAssertTrue(VIN.isValid("VF1AAAAA012345678"))
        XCTAssertTrue(VIN.isValid(" vf1aaaaa012345678 "))
        XCTAssertFalse(VIN.isValid("VF1AAAAA01234567"))      // 16 caractères
        XCTAssertFalse(VIN.isValid("VF1AAAAO012345678"))     // O interdit
    }

    func testVINCorrection() {
        XCTAssertEqual(VIN.corrected("VF1AAAAA0I2345678"), "VF1AAAAA012345678")
        XCTAssertEqual(VIN.corrected("VF1 AAAAA 012345678"), "VF1AAAAA012345678")
        XCTAssertEqual(VIN.corrected("VF1AAAAAO12345678"), "VF1AAAAA012345678")
        XCTAssertNil(VIN.corrected("ABC"))
    }

    func testFindVINInText() {
        XCTAssertEqual(VIN.find(in: "E  VF1AAAAA012345678  F.1 1500"), "VF1AAAAA012345678")
        XCTAssertNil(VIN.find(in: "CERTIFICATDIMMATRICULATION"))   // pas assez de chiffres
    }
}
```

- [ ] **Step 2 :** run → échec de compilation.
- [ ] **Step 3 : Implémenter** `Plate.swift` :

```swift
import Foundation

/// Plaques d'immatriculation françaises (SIV) et belges.
enum Plate {
    /// Lettres SIV : sans I, O, U.
    private static let fr = try! Regex(#"^([A-HJ-NP-TV-Z]{2})(\d{3})([A-HJ-NP-TV-Z]{2})$"#)
    private static let be = try! Regex(#"^([1-9])([A-Z]{3})(\d{3})$"#)
    private static let beOld = try! Regex(#"^([A-Z]{3})(\d{3})$"#)
    private static let frInText = try! Regex(#"(?:^|[^A-Z0-9])([A-HJ-NP-TV-Z]{2})[- ]?(\d{3})[- ]?([A-HJ-NP-TV-Z]{2})(?![A-Z0-9])"#)
    private static let beInText = try! Regex(#"(?:^|[^A-Z0-9])([1-9])[- ]?([A-Z]{3})[- ]?(\d{3})(?![A-Z0-9])"#)

    /// Clé de comparaison : majuscules, lettres et chiffres ASCII seulement.
    static func key(_ raw: String) -> String {
        String(MaintenanceOperation.foldCaseAndAccents(raw).uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) })
    }

    /// Plaque mise en forme avec tirets et son pays, ou nil si le format n'est pas reconnu.
    static func normalize(_ raw: String) -> (plate: String, country: Country)? {
        let k = key(raw)
        if let m = k.wholeMatch(of: fr) { return (parts(m.output, 3).joined(separator: "-"), .fr) }
        if let m = k.wholeMatch(of: be) { return (parts(m.output, 3).joined(separator: "-"), .be) }
        if let m = k.wholeMatch(of: beOld) { return (parts(m.output, 2).joined(separator: "-"), .be) }
        return nil
    }

    static func isValid(_ raw: String, country: Country) -> Bool { normalize(raw)?.country == country }

    /// Plaques trouvées dans un texte, dans l'ordre d'apparition (les anciennes plaques belges ne sont pas cherchées :
    /// trop de faux positifs, ex. « TVA 123 »).
    static func detect(in text: String) -> [(plate: String, country: Country)] {
        let upper = MaintenanceOperation.foldCaseAndAccents(text).uppercased()
        var found: [(index: String.Index, plate: String, country: Country)] = []
        for m in upper.matches(of: frInText) {
            found.append((m.output[1].range!.lowerBound, parts(m.output, 3).joined(separator: "-"), .fr))
        }
        for m in upper.matches(of: beInText) {
            found.append((m.output[1].range!.lowerBound, parts(m.output, 3).joined(separator: "-"), .be))
        }
        return found.sorted { $0.index < $1.index }.map { ($0.plate, $0.country) }
    }

    private static func parts(_ output: AnyRegexOutput, _ count: Int) -> [String] {
        (1...count).map { String(output[$0].substring ?? "") }
    }
}
```

`VIN.swift` :

```swift
import Foundation

/// Numéro d'identification du véhicule (17 caractères, sans I, O ni Q).
enum VIN {
    private static let valid = try! Regex(#"^[A-HJ-NPR-Z0-9]{17}$"#)
    private static let candidate = try! Regex(#"(?:^|[^A-Z0-9])([A-Z0-9]{17})(?![A-Z0-9])"#)

    static func isValid(_ raw: String) -> Bool {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased().wholeMatch(of: valid) != nil
    }

    /// VIN sans espaces, en majuscules, avec les confusions de lecture corrigées (O→0, I→1, Q→0) ; nil si invalide.
    static func corrected(_ raw: String) -> String? {
        let compact = raw.uppercased().filter { !$0.isWhitespace }
        guard compact.count == 17 else { return nil }
        let fixed = String(compact.map { ch -> Character in
            switch ch {
            case "O", "Q": "0"
            case "I": "1"
            default: ch
            }
        })
        return isValid(fixed) ? fixed : nil
    }

    /// Premier VIN plausible d'un texte (au moins 3 chiffres, pour écarter les mots longs).
    static func find(in text: String) -> String? {
        for m in text.uppercased().matches(of: candidate) {
            let raw = String(m.output[1].substring ?? "")
            guard raw.filter(\.isNumber).count >= 3, let vin = corrected(raw) else { continue }
            return vin
        }
        return nil
    }
}
```

- [ ] **Step 4 :** `scripts/test.sh -only-testing:SuiviAutoTests/PlateVINTests` → PASS. Si Swift Regex refuse une syntaxe, garder le comportement testé (pas de lookbehind : d'où les groupes `(?:^|[^A-Z0-9])`).
- [ ] **Step 5 : Commit** `feat: plaques françaises et belges, VIN`.

---

### Task 6 : Mise en forme des noms et catalogues de logos (logique)

**Files :** Create `SuiviAuto/Logic/TextCase.swift`, `SuiviAuto/Logic/LogoCatalog.swift`, `SuiviAutoTests/LogoCatalogTests.swift`

- [ ] **Step 1 : Tests qui échouent.**

```swift
import XCTest
@testable import SuiviAuto

final class LogoCatalogTests: XCTestCase {
    func testTitleCase() {
        XCTAssertEqual(TextCase.title("CLIO"), "Clio")
        XCTAssertEqual(TextCase.title("MEGANE E-TECH"), "Megane E-Tech")
        XCTAssertEqual(TextCase.title("308 SW GT"), "308 SW GT")
        XCTAssertEqual(TextCase.title("  c3   aircross "), "C3 Aircross")
    }

    func testBrandMatching() {
        XCTAssertEqual(BrandCatalog.logoName(for: "RENAULT"), "brand-renault")
        XCTAssertEqual(BrandCatalog.logoName(for: "vw"), "brand-volkswagen")
        XCTAssertEqual(BrandCatalog.logoName(for: "Mercedes"), "brand-mercedes-benz")
        XCTAssertEqual(BrandCatalog.logoName(for: "citroen"), "brand-citroen")
        XCTAssertEqual(BrandCatalog.logoName(for: "Škoda"), "brand-skoda")
        XCTAssertEqual(BrandCatalog.logoName(for: "DS Automobiles"), "brand-ds")
        XCTAssertNil(BrandCatalog.logoName(for: "Trabant"))
        XCTAssertNil(BrandCatalog.logoName(for: ""))
        XCTAssertEqual(BrandCatalog.displayName(for: "MERCEDES BENZ"), "Mercedes-Benz")
        XCTAssertEqual(BrandCatalog.displayName(for: "CITROEN"), "Citroën")
    }

    func testInsurerMatching() {
        XCTAssertEqual(InsurerCatalog.logoName(for: "maif"), "insurer-maif")
        XCTAssertEqual(InsurerCatalog.logoName(for: "Crédit Agricole"), "insurer-pacifica")
        XCTAssertEqual(InsurerCatalog.logoName(for: "AG"), "insurer-ag-insurance")
        XCTAssertEqual(InsurerCatalog.logoName(for: "P&V"), "insurer-p-and-v")
        XCTAssertNil(InsurerCatalog.logoName(for: "Assurances Inconnues"))
    }

    func testFindInsurerInText() {
        let text = "ATTESTATION D'ASSURANCE\nAllianz Direct - 1 cours Michelet\nContrat n° 123456"
        XCTAssertEqual(InsurerCatalog.shared.entry(foundIn: text)?.name, "Allianz Direct")   // le plus long à position égale
        XCTAssertEqual(InsurerCatalog.shared.entry(foundIn: "Certificat international - ETHIAS SA")?.name, "Ethias")
        XCTAssertNil(InsurerCatalog.shared.entry(foundIn: "Attestation"))
    }

    func testCatalogsHaveUniqueAssetsAndKeys() {
        for catalog in [BrandCatalog.shared, InsurerCatalog.shared] {
            let assets = catalog.entries.map(\.asset)
            XCTAssertEqual(Set(assets).count, assets.count)
            let keys = catalog.entries.flatMap { [$0.name] + $0.aliases }.map(LogoCatalog.key)
            XCTAssertEqual(Set(keys).count, keys.count, "alias en double")
        }
    }
}
```

- [ ] **Step 2 :** run → échec de compilation.
- [ ] **Step 3 : Implémenter** `TextCase.swift` :

```swift
import Foundation

enum TextCase {
    /// « RENAULT » → « Renault » ; mots de 3 lettres ou moins et mots avec chiffres gardés en majuscules (GT, SW, C3, 308).
    static func title(_ raw: String) -> String {
        raw.split(whereSeparator: \.isWhitespace).map { word in
            word.split(separator: "-", omittingEmptySubsequences: false).map { part -> String in
                let p = String(part)
                if p.contains(where: \.isNumber) || p.count <= 3 { return p.uppercased() }
                return p.prefix(1).uppercased() + p.dropFirst().lowercased()
            }.joined(separator: "-")
        }.joined(separator: " ")
    }
}
```

> Note : « c3 » → « C3 » ; « DS » reste « DS » ; « EL » (2 lettres) reste en majuscules : sans importance, le carburant n'est pas mis en forme par cette fonction.

`LogoCatalog.swift` :

```swift
import Foundation

struct LogoEntry: Equatable {
    /// Nom de l'image dans Assets.xcassets.
    let asset: String
    /// Nom affiché.
    let name: String
    let aliases: [String]
}

struct LogoCatalog {
    let entries: [LogoEntry]

    /// Clé de comparaison : sans accents ni casse, lettres et chiffres seulement (« Lynk & Co » → « lynkco »).
    static func key(_ s: String) -> String {
        String(MaintenanceOperation.foldCaseAndAccents(s).filter { $0.isLetter || $0.isNumber })
    }

    func entry(for name: String) -> LogoEntry? {
        let k = Self.key(name)
        guard !k.isEmpty else { return nil }
        return entries.first { e in ([e.name] + e.aliases).contains { Self.key($0) == k } }
    }

    /// Entrée dont le nom (ou un alias) apparaît le plus tôt dans le texte, en mots entiers ;
    /// à position égale, la plus longue (« Allianz Direct » plutôt qu'« Allianz »).
    func entry(foundIn text: String) -> LogoEntry? {
        let haystack = " " + MaintenanceOperation.fold(text) + " "
        var best: (offset: Int, length: Int, entry: LogoEntry)?
        for e in entries {
            for alias in [e.name] + e.aliases {
                let needle = " " + MaintenanceOperation.fold(alias) + " "
                guard needle.count > 2, let r = haystack.range(of: needle) else { continue }
                let offset = haystack.distance(from: haystack.startIndex, to: r.lowerBound)
                if best == nil || offset < best!.offset || (offset == best!.offset && needle.count > best!.length) {
                    best = (offset, needle.count, e)
                }
            }
        }
        return best?.entry
    }
}

enum BrandCatalog {
    static let shared = LogoCatalog(entries: [
        .init(asset: "brand-abarth", name: "Abarth", aliases: []),
        .init(asset: "brand-alfa-romeo", name: "Alfa Romeo", aliases: []),
        .init(asset: "brand-alpine", name: "Alpine", aliases: []),
        .init(asset: "brand-aston-martin", name: "Aston Martin", aliases: []),
        .init(asset: "brand-audi", name: "Audi", aliases: []),
        .init(asset: "brand-bmw", name: "BMW", aliases: []),
        .init(asset: "brand-byd", name: "BYD", aliases: []),
        .init(asset: "brand-citroen", name: "Citroën", aliases: []),
        .init(asset: "brand-cupra", name: "Cupra", aliases: []),
        .init(asset: "brand-dacia", name: "Dacia", aliases: []),
        .init(asset: "brand-ds", name: "DS", aliases: ["DS Automobiles"]),
        .init(asset: "brand-ferrari", name: "Ferrari", aliases: []),
        .init(asset: "brand-fiat", name: "Fiat", aliases: []),
        .init(asset: "brand-ford", name: "Ford", aliases: []),
        .init(asset: "brand-honda", name: "Honda", aliases: []),
        .init(asset: "brand-hyundai", name: "Hyundai", aliases: []),
        .init(asset: "brand-jaguar", name: "Jaguar", aliases: []),
        .init(asset: "brand-jeep", name: "Jeep", aliases: []),
        .init(asset: "brand-kia", name: "Kia", aliases: []),
        .init(asset: "brand-lamborghini", name: "Lamborghini", aliases: []),
        .init(asset: "brand-land-rover", name: "Land Rover", aliases: ["Range Rover"]),
        .init(asset: "brand-lexus", name: "Lexus", aliases: []),
        .init(asset: "brand-lotus", name: "Lotus", aliases: []),
        .init(asset: "brand-lynk-co", name: "Lynk & Co", aliases: []),
        .init(asset: "brand-maserati", name: "Maserati", aliases: []),
        .init(asset: "brand-mazda", name: "Mazda", aliases: []),
        .init(asset: "brand-mercedes-benz", name: "Mercedes-Benz", aliases: ["Mercedes", "Daimler"]),
        .init(asset: "brand-mg", name: "MG", aliases: ["MG Motor"]),
        .init(asset: "brand-mini", name: "Mini", aliases: ["BMW Mini"]),
        .init(asset: "brand-mitsubishi", name: "Mitsubishi", aliases: []),
        .init(asset: "brand-nissan", name: "Nissan", aliases: []),
        .init(asset: "brand-opel", name: "Opel", aliases: []),
        .init(asset: "brand-peugeot", name: "Peugeot", aliases: []),
        .init(asset: "brand-polestar", name: "Polestar", aliases: []),
        .init(asset: "brand-porsche", name: "Porsche", aliases: []),
        .init(asset: "brand-renault", name: "Renault", aliases: []),
        .init(asset: "brand-seat", name: "Seat", aliases: []),
        .init(asset: "brand-skoda", name: "Škoda", aliases: []),
        .init(asset: "brand-smart", name: "Smart", aliases: []),
        .init(asset: "brand-subaru", name: "Subaru", aliases: []),
        .init(asset: "brand-suzuki", name: "Suzuki", aliases: []),
        .init(asset: "brand-tesla", name: "Tesla", aliases: ["Tesla Motors"]),
        .init(asset: "brand-toyota", name: "Toyota", aliases: []),
        .init(asset: "brand-volkswagen", name: "Volkswagen", aliases: ["VW"]),
        .init(asset: "brand-volvo", name: "Volvo", aliases: []),
    ])

    static func logoName(for brand: String) -> String? { shared.entry(for: brand)?.asset }
    /// Nom de marque bien écrit si la marque est connue (« CITROEN » → « Citroën »).
    static func displayName(for raw: String) -> String? { shared.entry(for: raw)?.name }
}

enum InsurerCatalog {
    static let shared = LogoCatalog(entries: [
        // France
        .init(asset: "insurer-axa", name: "AXA", aliases: ["AXA France", "AXA Belgium"]),
        .init(asset: "insurer-allianz", name: "Allianz", aliases: ["Allianz IARD", "Allianz Benelux"]),
        .init(asset: "insurer-allianz-direct", name: "Allianz Direct", aliases: []),
        .init(asset: "insurer-generali", name: "Generali", aliases: []),
        .init(asset: "insurer-groupama", name: "Groupama", aliases: []),
        .init(asset: "insurer-gan", name: "Gan", aliases: ["Gan Assurances"]),
        .init(asset: "insurer-maif", name: "MAIF", aliases: []),
        .init(asset: "insurer-macif", name: "MACIF", aliases: []),
        .init(asset: "insurer-maaf", name: "MAAF", aliases: []),
        .init(asset: "insurer-mma", name: "MMA", aliases: []),
        .init(asset: "insurer-gmf", name: "GMF", aliases: []),
        .init(asset: "insurer-matmut", name: "Matmut", aliases: []),
        .init(asset: "insurer-pacifica", name: "Pacifica", aliases: ["Crédit Agricole", "Crédit Agricole Assurances"]),
        .init(asset: "insurer-abeille", name: "Abeille Assurances", aliases: ["Abeille", "Aviva"]),
        .init(asset: "insurer-direct-assurance", name: "Direct Assurance", aliases: []),
        .init(asset: "insurer-lolivier", name: "L'olivier Assurance", aliases: ["L'olivier"]),
        .init(asset: "insurer-leocare", name: "Leocare", aliases: []),
        .init(asset: "insurer-ornikar", name: "Ornikar Assurance", aliases: ["Ornikar"]),
        .init(asset: "insurer-amaguiz", name: "Amaguiz", aliases: []),
        .init(asset: "insurer-april", name: "April", aliases: []),
        .init(asset: "insurer-thelem", name: "Thélem", aliases: ["Thélem Assurances"]),
        .init(asset: "insurer-mutuelle-de-poitiers", name: "Mutuelle de Poitiers", aliases: []),
        .init(asset: "insurer-mapa", name: "MAPA", aliases: []),
        .init(asset: "insurer-macsf", name: "MACSF", aliases: []),
        .init(asset: "insurer-credit-mutuel", name: "Assurances du Crédit Mutuel", aliases: ["Crédit Mutuel", "ACM", "CIC"]),
        .init(asset: "insurer-bpce", name: "BPCE Assurances", aliases: ["Banque Populaire", "Caisse d'Épargne"]),
        .init(asset: "insurer-lcl", name: "LCL", aliases: []),
        .init(asset: "insurer-sogessur", name: "Sogessur", aliases: ["Société Générale Assurances"]),
        .init(asset: "insurer-euro-assurance", name: "Euro-Assurance", aliases: []),
        .init(asset: "insurer-swisslife", name: "Swiss Life", aliases: ["SwissLife"]),
        // Belgique
        .init(asset: "insurer-ag-insurance", name: "AG Insurance", aliases: ["AG", "BNP Paribas Fortis"]),
        .init(asset: "insurer-ethias", name: "Ethias", aliases: []),
        .init(asset: "insurer-kbc", name: "KBC Assurances", aliases: ["KBC", "KBC Verzekeringen"]),
        .init(asset: "insurer-belfius", name: "Belfius Assurances", aliases: ["Belfius"]),
        .init(asset: "insurer-dvv", name: "DVV", aliases: ["Les AP", "DVV Verzekeringen"]),
        .init(asset: "insurer-p-and-v", name: "P&V", aliases: ["P&V Assurances"]),
        .init(asset: "insurer-vivium", name: "Vivium", aliases: []),
        .init(asset: "insurer-baloise", name: "Baloise", aliases: ["Baloise Insurance", "Helvetia"]),
        .init(asset: "insurer-federale", name: "Fédérale Assurance", aliases: ["Federale Verzekering", "Les Assurances Fédérales"]),
        .init(asset: "insurer-corona-direct", name: "Corona Direct", aliases: []),
        .init(asset: "insurer-yuzzu", name: "Yuzzu", aliases: []),
        .init(asset: "insurer-touring", name: "Touring Assurances", aliases: ["Touring"]),
        .init(asset: "insurer-argenta", name: "Argenta", aliases: []),
        .init(asset: "insurer-fidea", name: "Fidea", aliases: []),
        .init(asset: "insurer-ing", name: "ING", aliases: ["ING Assurances"]),
        .init(asset: "insurer-crelan", name: "Crelan", aliases: []),
    ])

    static func logoName(for insurer: String) -> String? { shared.entry(for: insurer)?.asset }
}
```

- [ ] **Step 4 :** run → PASS.
- [ ] **Step 5 : Commit** `feat: catalogues des marques et des assureurs`.

---

### Task 7 : Lecture de la carte grise

**Files :** Modify `SuiviAuto/Logic/InvoiceTextParser.swift` (aide de dates) · Create `SuiviAuto/Logic/RegistrationTextParser.swift`, `SuiviAutoTests/RegistrationTextParserTests.swift`

- [ ] **Step 1 : Tests qui échouent.**

```swift
import XCTest
@testable import SuiviAuto

final class RegistrationTextParserTests: XCTestCase {
    /// Carte grise française inventée, telle que sortie de TextLayout (colonnes séparées par 3 espaces).
    let french = """
    RÉPUBLIQUE FRANÇAISE   CERTIFICAT D'IMMATRICULATION
    A AB-123-CD   B 15/03/2018
    C.1 DUPONT JEAN
    D.1 RENAULT   D.2 RJA1B5   D.3 CLIO
    E VF1AAAAA012345678   F.1 1650
    P.1 1461   P.3 GO   P.6 5
    """

    func testFrenchRegistration() {
        let e = RegistrationTextParser.parse(french, calendar: T.calendar)
        XCTAssertEqual(e.plate, "AB-123-CD")
        XCTAssertEqual(e.firstRegistration, T.date("2018-03-15"))
        XCTAssertEqual(e.brand, "Renault")
        XCTAssertEqual(e.model, "Clio")
        XCTAssertEqual(e.vin, "VF1AAAAA012345678")
        XCTAssertEqual(e.fuel, .diesel)
        XCTAssertEqual(e.country, .fr)
    }

    func testValueOnFollowingLine() {
        let text = "D.1\nPEUGEOT\nD.3\n308 SW\nP.3\nES"
        let e = RegistrationTextParser.parse(text, calendar: T.calendar)
        XCTAssertEqual(e.brand, "Peugeot")
        XCTAssertEqual(e.model, "308 SW")
        XCTAssertEqual(e.fuel, .essence)
    }

    func testBelgianRegistrationWithFuelInWords() {
        let text = """
        ROYAUME DE BELGIQUE - KONINKRIJK BELGIË
        A 1-ABC-234   B 02/05/2019
        D.1 VOLKSWAGEN   D.3 GOLF
        E WVWZZZAAAAA123456
        P.3 Essence/Benzine
        """
        let e = RegistrationTextParser.parse(text, calendar: T.calendar)
        XCTAssertEqual(e.plate, "1-ABC-234")
        XCTAssertEqual(e.country, .be)
        XCTAssertEqual(e.brand, "Volkswagen")
        XCTAssertEqual(e.fuel, .essence)
        XCTAssertEqual(e.vin, "WVWZZZAAAAA123456")
    }

    func testFuelCodes() {
        let cases: [(String, FuelType?)] = [("ES", .essence), ("GO", .diesel), ("EH", .hybride), ("EE", .hybride),
                                            ("EL", .electrique), ("Elektriciteit", .electrique), ("GP", .gpl),
                                            ("LPG", .gpl), ("EG", .gpl), ("FE", nil)]
        for (raw, expected) in cases {
            XCTAssertEqual(RegistrationTextParser.fuel(from: raw), expected, raw)
        }
    }

    func testOCRConfusionInVINIsCorrected() {
        let e = RegistrationTextParser.parse("E VF1AAAAAO12345678", calendar: T.calendar)
        XCTAssertEqual(e.vin, "VF1AAAAA012345678")
    }

    func testMissingFieldsStayNil() {
        let e = RegistrationTextParser.parse("D.1 RENAULT", calendar: T.calendar)
        XCTAssertEqual(e.brand, "Renault")
        XCTAssertNil(e.plate); XCTAssertNil(e.vin); XCTAssertNil(e.firstRegistration); XCTAssertNil(e.fuel)
        XCTAssertTrue(RegistrationTextParser.parse("bonjour", calendar: T.calendar).isEmpty)
    }

    func testValueWordsAreNotTakenForCodes() {
        // « ES » ne doit pas être lu comme la rubrique E.
        let e = RegistrationTextParser.parse("P.3 ES", calendar: T.calendar)
        XCTAssertNil(e.vin)
        XCTAssertEqual(e.fuel, .essence)
    }

    func testDetectedValues() {
        let e = RegistrationTextParser.parse(french, calendar: T.calendar)
        XCTAssertEqual(e.detectedValues.map(\.label),
                       ["Immatriculation", "Pays", "1re immatriculation", "Marque", "Modèle", "N° VIN", "Carburant"])
    }
}
```

- [ ] **Step 2 :** run → échec de compilation.
- [ ] **Step 3 : Implémenter.** Dans `InvoiceTextParser`, ajouter (section Date) :

```swift
    /// Toutes les dates valides d'une ligne (texte brut), dans l'ordre. Sans filtre de contexte ni de date limite.
    static func allDates(in line: String, calendar: Calendar = .current, now: Date = .now) -> [Date] {
        dates(in: MaintenanceOperation.foldCaseAndAccents(line), calendar: calendar, now: now).compactMap(\.date)
    }
```

et ajouter `|geldig` à la fin de l'alternative `otherDateWords` (date de validité belge en néerlandais).

`RegistrationTextParser.swift` :

```swift
import Foundation

struct RegistrationExtraction: Equatable {
    var plate: String?
    var firstRegistration: Date?
    var brand: String?
    var model: String?
    var vin: String?
    var fuel: FuelType?
    var country: Country?

    var isEmpty: Bool {
        plate == nil && firstRegistration == nil && brand == nil && model == nil && vin == nil && fuel == nil
    }
}

extension RegistrationExtraction: DetectedValuesConvertible {
    var detectedValues: [DetectedValue] {
        var v: [DetectedValue] = []
        if let plate { v.append(.init(label: "Immatriculation", value: plate)) }
        if let country { v.append(.init(label: "Pays", value: country.label)) }
        if let firstRegistration { v.append(.init(label: "1re immatriculation", value: Fmt.date(firstRegistration))) }
        if let brand { v.append(.init(label: "Marque", value: brand)) }
        if let model { v.append(.init(label: "Modèle", value: model)) }
        if let vin { v.append(.init(label: "N° VIN", value: vin)) }
        if let fuel { v.append(.init(label: "Carburant", value: fuel.label)) }
        return v
    }
}

/// Lit le certificat d'immatriculation (France, Belgique) par ses rubriques européennes (A, B, D.1, D.3, E, P.3).
enum RegistrationTextParser {
    /// Rubriques reconnues comme telles (les autres codes servent à ne pas prendre leur valeur pour celle d'une autre).
    static let knownCodes: Set<String> = [
        "A", "B", "C.1", "C.3", "C.4", "C.4.1", "D.1", "D.2", "D.2.1", "D.3", "E", "F.1", "F.2", "F.3", "G", "G.1",
        "H", "I", "I.1", "J", "J.1", "J.2", "J.3", "K", "P.1", "P.2", "P.3", "P.6", "Q", "S.1", "S.2",
        "U.1", "U.2", "V.7", "V.9", "X.1", "Y.1", "Y.2", "Y.3", "Y.4", "Y.5", "Y.6", "Z.1",
    ]
    /// Segment de colonne qui commence par un code : « D.1 RENAULT », « (E) VF1… », « P.3: GO », « A ».
    private static let codeSegment = try! Regex(#"^\(?([A-Z](?:\.\d{1,2}){0,3})\)?(?![\p{L}\p{N}.])\s*[:.]?\s*(.*)$"#)

    static func parse(_ text: String, calendar: Calendar = .current) -> RegistrationExtraction {
        let fields = rubrics(in: text)
        var e = RegistrationExtraction()
        if let a = fields["A"] { e.plate = Plate.detect(in: a).first?.plate ?? Plate.normalize(a)?.plate }
        if e.plate == nil { e.plate = Plate.detect(in: text).first?.plate }
        if let b = fields["B"] { e.firstRegistration = InvoiceTextParser.allDates(in: b, calendar: calendar).first }
        if let d1 = fields["D.1"], !d1.isEmpty { e.brand = BrandCatalog.displayName(for: d1) ?? TextCase.title(d1) }
        if let d3 = fields["D.3"], !d3.isEmpty { e.model = TextCase.title(d3) }
        e.vin = fields["E"].flatMap(VIN.corrected) ?? VIN.find(in: text)
        e.fuel = fuel(from: fields["P.3"])
        e.country = country(in: text, plate: e.plate)
        return e
    }

    /// Valeur de chaque rubrique : la suite du segment, sinon le premier segment sans code de la ligne suivante.
    static func rubrics(in text: String) -> [String: String] {
        var fields: [String: String] = [:]
        var waiting: [String] = []
        for line in text.components(separatedBy: .newlines) {
            var waitingNext: [String] = []
            let segments = line.components(separatedBy: TextLayout.columnSeparator)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            for segment in segments {
                if let m = segment.uppercased().wholeMatch(of: codeSegment),
                   let code = m.output[1].substring.map(String.init), knownCodes.contains(code) {
                    let value = String(segment.dropFirst(segment.count - (m.output[2].substring?.count ?? 0)))
                        .trimmingCharacters(in: .whitespaces)
                    if value.isEmpty { waitingNext.append(code) }
                    else if fields[code] == nil { fields[code] = value }
                } else if !waiting.isEmpty {
                    let code = waiting.removeFirst()
                    if fields[code] == nil { fields[code] = segment }
                }
            }
            waiting = waitingNext
        }
        return fields
    }

    static func fuel(from raw: String?) -> FuelType? {
        guard let raw, let token = MaintenanceOperation.fold(raw).split(separator: " ").first else { return nil }
        switch token {
        case "es", "essence", "benzine": return .essence
        case "go", "diesel", "gazole": return .diesel
        case "eh", "ee", "gh", "gl", "hybride", "hybrid": return .hybride
        case "el", "electricite", "elektriciteit", "electrique": return .electrique
        case "gp", "gpl", "lpg", "eg": return .gpl
        default: return nil
        }
    }

    private static func country(in text: String, plate: String?) -> Country? {
        let folded = MaintenanceOperation.fold(text)
        if folded.contains("royaume de belgique") || folded.contains("koninkrijk belgie") { return .be }
        if folded.contains("republique francaise") { return .fr }
        return plate.flatMap { Plate.normalize($0)?.country }
    }
}
```

> Note : la valeur est reprise dans le segment **d'origine** (pas en majuscules) en retirant le préfixe reconnu : on garde la casse pour « Essence/Benzine ».

- [ ] **Step 4 :** run `RegistrationTextParserTests` → PASS ; `scripts/test.sh` → `TESTS OK` (le mot `geldig` ne change pas les tests de factures).
- [ ] **Step 5 : Commit** `feat: lecture de la carte grise (France, Belgique)`.

---

### Task 8 : Décodage du VIN (vPIC)

**Files :** Create `SuiviAuto/Services/VINDecoder.swift`, `SuiviAutoTests/VINDecoderTests.swift`

- [ ] **Step 1 : Tests qui échouent.**

```swift
import XCTest
@testable import SuiviAuto

/// Réponses réseau simulées (aucun appel réel pendant les tests).
final class StubURLProtocol: URLProtocol {
    nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            let (response, data) = try Self.handler!(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }
    override func stopLoading() {}
}

final class VINDecoderTests: XCTestCase {
    var session: URLSession!
    override func setUp() {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        session = URLSession(configuration: config)
    }

    /// Extrait d'une réponse vPIC (VIN inventé).
    let sample = Data(#"{"Count":1,"Results":[{"Make":"RENAULT","Model":"","ModelYear":"2018","Manufacturer":"RENAULT S.A.","PlantCountry":"FRANCE","ErrorCode":"0"}]}"#.utf8)

    func testParseCleansEmptyValues() throws {
        let info = try VINInfo.parse(sample)
        XCTAssertEqual(info.make, "Renault")
        XCTAssertNil(info.model)
        XCTAssertEqual(info.modelYear, "2018")
        XCTAssertEqual(info.manufacturer, "RENAULT S.A.")
        XCTAssertEqual(info.plantCountry, "France")
        XCTAssertEqual(info.detectedValues.map(\.label), ["Marque", "Année", "Constructeur", "Pays de l'usine"])
    }

    func testParseNotApplicable() throws {
        let data = Data(#"{"Results":[{"Make":"Not Applicable","Model":null,"ModelYear":"0"}]}"#.utf8)
        XCTAssertTrue(try VINInfo.parse(data).isEmpty)
    }

    func testDecodeSendsOnlyTheVIN() async throws {
        StubURLProtocol.handler = { request in
            XCTAssertEqual(request.url?.absoluteString,
                           "https://vpic.nhtsa.dot.gov/api/vehicles/DecodeVinValues/VF1AAAAA012345678?format=json")
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, self.sample)
        }
        let info = try await VINDecoder.decode("VF1AAAAA012345678", session: session)
        XCTAssertEqual(info.make, "Renault")
    }

    func testOfflineError() async {
        StubURLProtocol.handler = { _ in throw URLError(.notConnectedToInternet) }
        do { _ = try await VINDecoder.decode("VF1AAAAA012345678", session: session); XCTFail() }
        catch { XCTAssertEqual(error as? VINDecoder.DecodeError, .offline) }
    }

    func testServerErrorAndEmptyAnswer() async {
        StubURLProtocol.handler = { r in (HTTPURLResponse(url: r.url!, statusCode: 500, httpVersion: nil, headerFields: nil)!, Data()) }
        do { _ = try await VINDecoder.decode("VF1AAAAA012345678", session: session); XCTFail() }
        catch { XCTAssertEqual(error as? VINDecoder.DecodeError, .failed) }

        StubURLProtocol.handler = { r in
            (HTTPURLResponse(url: r.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data(#"{"Results":[{"Make":""}]}"#.utf8))
        }
        do { _ = try await VINDecoder.decode("VF1AAAAA012345678", session: session); XCTFail() }
        catch { XCTAssertEqual(error as? VINDecoder.DecodeError, .noInformation) }
    }
}
```

> Si `nonisolated(unsafe)` n'est pas accepté en Swift 5, utiliser `static var handler` simple.

- [ ] **Step 2 :** run → échec de compilation.
- [ ] **Step 3 : Implémenter** `VINDecoder.swift` :

```swift
import Foundation

/// Informations publiques déduites du VIN par vPIC (NHTSA). Partielles pour les voitures européennes.
struct VINInfo: Equatable {
    var make: String?
    var model: String?
    var modelYear: String?
    var manufacturer: String?
    var plantCountry: String?

    var isEmpty: Bool { make == nil && model == nil && modelYear == nil && manufacturer == nil && plantCountry == nil }

    static func parse(_ data: Data) throws -> VINInfo {
        struct Response: Decodable { let Results: [[String: String?]] }
        let row = try JSONDecoder().decode(Response.self, from: data).Results.first ?? [:]
        func clean(_ key: String) -> String? {
            guard let raw = row[key] ?? nil else { return nil }
            let v = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return (v.isEmpty || v == "0" || v.caseInsensitiveCompare("Not Applicable") == .orderedSame) ? nil : v
        }
        return VINInfo(make: clean("Make").map { BrandCatalog.displayName(for: $0) ?? TextCase.title($0) },
                       model: clean("Model").map(TextCase.title),
                       modelYear: clean("ModelYear"),
                       manufacturer: clean("Manufacturer"),
                       plantCountry: clean("PlantCountry").map(TextCase.title))
    }
}

extension VINInfo: DetectedValuesConvertible {
    var detectedValues: [DetectedValue] {
        var v: [DetectedValue] = []
        if let make { v.append(.init(label: "Marque", value: make)) }
        if let model { v.append(.init(label: "Modèle", value: model)) }
        if let modelYear { v.append(.init(label: "Année", value: modelYear)) }
        if let manufacturer { v.append(.init(label: "Constructeur", value: manufacturer)) }
        if let plantCountry { v.append(.init(label: "Pays de l'usine", value: plantCountry)) }
        return v
    }
}

/// Seul accès à Internet de l'app, et uniquement sur demande : envoie le VIN, rien d'autre.
enum VINDecoder {
    enum DecodeError: LocalizedError, Equatable {
        case offline, failed, noInformation
        var errorDescription: String? {
            switch self {
            case .offline: "Pas de connexion à Internet."
            case .failed: "Le service de décodage ne répond pas. Réessayez plus tard."
            case .noInformation: "Aucune information pour ce VIN."
            }
        }
    }

    static func url(for vin: String) -> URL {
        URL(string: "https://vpic.nhtsa.dot.gov/api/vehicles/DecodeVinValues/\(vin)?format=json")!
    }

    static func decode(_ vin: String, session: URLSession = .shared) async throws -> VINInfo {
        let request = URLRequest(url: url(for: vin), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch let error as URLError where [.notConnectedToInternet, .networkConnectionLost, .cannotFindHost,
                                             .cannotConnectToHost, .dataNotAllowed, .timedOut].contains(error.code) {
            throw error.code == .timedOut ? DecodeError.failed : DecodeError.offline
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw DecodeError.failed
        }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw DecodeError.failed }
        guard let info = try? VINInfo.parse(data) else { throw DecodeError.failed }
        guard !info.isEmpty else { throw DecodeError.noInformation }
        return info
    }
}
```

- [ ] **Step 4 :** run → PASS.
- [ ] **Step 5 : Commit** `feat: décodage du VIN via vPIC (sur demande)`.

---

### Task 9 : Lecture du PV de contrôle technique

**Files :** Create `SuiviAuto/Logic/CTReportTextParser.swift`, `SuiviAutoTests/CTReportTextParserTests.swift`

- [ ] **Step 1 : Tests qui échouent.**

```swift
import XCTest
@testable import SuiviAuto

final class CTReportTextParserTests: XCTestCase {
    let now = T.date("2026-12-08")
    func parse(_ s: String) -> CTReportExtraction { CTReportTextParser.parse(s, calendar: T.calendar, now: now) }

    func testFrenchFavorable() {
        let e = parse("""
        PROCÈS-VERBAL DE CONTRÔLE TECHNIQUE
        AUTOSUR Lille Centre - 12 rue Inventée
        Immatriculation AB-123-CD   Date de mise en circulation 15/03/2018
        Date du contrôle : 10/02/2024   Kilométrage : 60 123 km
        Résultat : FAVORABLE
        Date limite de validité : 09/02/2026
        Total TTC 79,90 €
        """)
        XCTAssertEqual(e.result, .favorable)
        XCTAssertEqual(e.invoice.date, T.date("2024-02-10"))
        XCTAssertEqual(e.invoice.mileage, 60_123)
        XCTAssertEqual(e.invoice.amountCents, 7_990)
        XCTAssertEqual(e.validUntil, T.date("2026-02-09"))
        XCTAssertEqual(e.center, "AUTOSUR Lille Centre - 12 rue Inventée")
        XCTAssertEqual(e.plate, "AB-123-CD")
        XCTAssertEqual(e.invoice.operations, [])
    }

    func testFrenchMajorAndCritical() {
        XCTAssertEqual(parse("Résultat : Défavorable pour défaillances majeures\nContre-visite avant le 10/04/2024").result, .defavorable)
        XCTAssertEqual(parse("Résultat du contrôle : Défavorable pour défaillance critique").result, .critique)
    }

    func testLegendDoesNotDecide() {
        // « critique » hors ligne de résultat (légende) : pas de conclusion.
        XCTAssertNil(parse("Défaillances critiques : 0\nDéfaillances majeures : 0").result)
        XCTAssertEqual(parse("Défaillances critiques : 0\nRésultat : favorable").result, .favorable)
    }

    func testBelgianCertificates() {
        XCTAssertEqual(parse("AIBV - Centre de Mons\nRésultat : certificat vert\nValable jusqu'au 01/06/2027").result, .favorable)
        XCTAssertEqual(parse("Résultat / Resultaat : rouge - revisite\nA représenter avant le 15/12/2026").result, .defavorable)
        XCTAssertEqual(parse("Resultaat : rood - verboden te rijden").result, .critique)
        XCTAssertEqual(parse("Résultat : rouge code 1 interdit à la circulation").result, .critique)
        let e = parse("Autosécurité Liège\nGeldig tot 01/06/2027\nKeuringsdatum 01/06/2026")
        XCTAssertEqual(e.validUntil, T.date("2027-06-01"))
        XCTAssertEqual(e.invoice.date, T.date("2026-06-01"))
        XCTAssertEqual(e.center, "Autosécurité Liège")
    }

    func testEmpty() {
        XCTAssertTrue(parse("bonjour").isEmpty)
    }
}
```

- [ ] **Step 2 :** run → échec de compilation.
- [ ] **Step 3 : Implémenter** `CTReportTextParser.swift` :

```swift
import Foundation

struct CTReportExtraction: Equatable {
    /// Date du contrôle, kilométrage, montant (règles des factures ; aucune opération).
    var invoice = InvoiceExtraction()
    var result: CTResult?
    var validUntil: Date?
    var center: String?
    var plate: String?
    var vin: String?

    var isEmpty: Bool { invoice.isEmpty && result == nil && validUntil == nil && center == nil }
}

extension CTReportExtraction: DetectedValuesConvertible {
    var detectedValues: [DetectedValue] {
        var v = invoice.detectedValues
        if let result { v.append(.init(label: "Résultat", value: result.label)) }
        if let validUntil { v.append(.init(label: "Valable jusqu'au", value: Fmt.date(validUntil))) }
        if let center { v.append(.init(label: "Centre", value: center)) }
        return v
    }
}

/// Lit un procès-verbal de contrôle technique (France) ou un certificat de visite (Belgique).
enum CTReportTextParser {
    private static let resultMarkers = ["resultat", "conclusion", "decision", "resultaat"]
    private static let validityMarkers = ["valable jusqu", "validite", "geldig tot", "date limite", "prochain controle",
                                          "a representer avant", "avant le"]
    /// Réseaux et organismes de contrôle (forme `fold`).
    private static let networks = ["dekra", "autosur", "securitest", "autovision", "norisko", "verif auto", "verifauto",
                                   "autosecurite", "aibv", "sbat", "autocontrole", "autoveiligheid", "goca",
                                   "bureau veritas", "applus", "centre de controle", "controle technique automobile"]

    static func parse(_ text: String, calendar: Calendar = .current, now: Date = .now) -> CTReportExtraction {
        var invoice = InvoiceTextParser.parse(text, calendar: calendar, now: now)
        invoice.operations = []
        let lines = text.components(separatedBy: .newlines)
        let folded = lines.map(MaintenanceOperation.fold)
        return CTReportExtraction(invoice: invoice,
                                  result: result(folded),
                                  validUntil: validUntil(lines, folded, calendar: calendar, now: now),
                                  center: center(lines, folded),
                                  plate: Plate.detect(in: text).first?.plate,
                                  vin: VIN.find(in: text))
    }

    /// Le résultat n'est lu que sur les lignes qui l'annoncent (les légendes « défaillances critiques : 0 » ne comptent pas).
    private static func result(_ folded: [String]) -> CTResult? {
        let lines = folded.filter { line in resultMarkers.contains { line.contains($0) } }
        guard !lines.isEmpty else { return nil }
        let t = " " + lines.joined(separator: " ") + " "
        func has(_ word: String) -> Bool { t.contains(" \(word)") }
        if has("interdit") || has("verboden") || has("code 1 ") || (has("defavorable") && has("critique")) { return .critique }
        if has("defavorable") || has("contre visite") || has("revisite") || has("herkeuring") || has("rouge")
            || has("rood") || has("code 2 ") { return .defavorable }
        if has("favorable") || has("vert") || has("groen") || has("goedgekeurd") { return .favorable }
        return nil
    }

    /// Date la plus lointaine d'une ligne de validité (ou de la ligne suivante si elle n'en porte pas).
    private static func validUntil(_ lines: [String], _ folded: [String], calendar: Calendar, now: Date) -> Date? {
        for (i, line) in folded.enumerated() where validityMarkers.contains(where: { line.contains($0) }) {
            var dates = InvoiceTextParser.allDates(in: lines[i], calendar: calendar, now: now)
            if dates.isEmpty, i + 1 < lines.count { dates = InvoiceTextParser.allDates(in: lines[i + 1], calendar: calendar, now: now) }
            if let last = dates.max() { return last }
        }
        return nil
    }

    private static func center(_ lines: [String], _ folded: [String]) -> String? {
        for (i, line) in folded.enumerated()
        where networks.contains(where: { (" " + line + " ").contains(" \($0) ") }) && !line.contains("proces verbal") {
            let first = lines[i].components(separatedBy: TextLayout.columnSeparator).first ?? lines[i]
            let name = first.trimmingCharacters(in: .whitespaces)
            return name.isEmpty ? nil : String(name.prefix(60))
        }
        return nil
    }
}
```

> Vérifier dans `testFrenchFavorable` que la date du contrôle n'est pas la date de validité ni la mise en circulation : `InvoiceTextParser` écarte déjà « circulation » et « validite ».

- [ ] **Step 4 :** run → PASS. Ajuster les listes de mots si un cas échoue, **sans** affaiblir `testLegendDoesNotDecide`.
- [ ] **Step 5 : Commit** `feat: lecture du PV de contrôle technique (France, Belgique)`.

---

### Task 10 : Lecture de l'attestation d'assurance

**Files :** Create `SuiviAuto/Logic/InsuranceTextParser.swift`, `SuiviAutoTests/InsuranceTextParserTests.swift`

- [ ] **Step 1 : Tests qui échouent.**

```swift
import XCTest
@testable import SuiviAuto

final class InsuranceTextParserTests: XCTestCase {
    func parse(_ s: String) -> InsuranceExtraction { InsuranceTextParser.parse(s, calendar: T.calendar, now: T.date("2026-12-08")) }

    func testFrenchAttestation() {
        let e = parse("""
        MAIF - Attestation d'assurance automobile
        Contrat n° : 1234567 A
        Véhicule AB-123-CD
        Période de validité du 01/04/2026 au 31/03/2027
        """)
        XCTAssertEqual(e.insurer, "MAIF")
        XCTAssertEqual(e.startDate, T.date("2026-04-01"))
        XCTAssertEqual(e.endDate, T.date("2027-03-31"))
        XCTAssertEqual(e.contract, "1234567")
        XCTAssertEqual(e.plate, "AB-123-CD")
    }

    func testBelgianDutch() {
        let e = parse("""
        Internationaal verzekeringsbewijs
        Verzekeraar : Ethias
        Polis nr. 45/123.456
        Geldig van 01/01/2026 tot 31/12/2026
        """)
        XCTAssertEqual(e.insurer, "Ethias")
        XCTAssertEqual(e.endDate, T.date("2026-12-31"))
        XCTAssertEqual(e.contract, "45/123.456")
    }

    func testValidUntilAndUnknownInsurer() {
        let e = parse("Assureur : Mutuelle Imaginaire\nValable jusqu'au 30/06/2027")
        XCTAssertEqual(e.insurer, "Mutuelle Imaginaire")
        XCTAssertEqual(e.endDate, T.date("2027-06-30"))
        XCTAssertNil(e.startDate)
    }

    func testWordsWithoutDigitsAreNotContracts() {
        XCTAssertNil(parse("Police d'assurance automobile").contract)
    }

    func testEmpty() { XCTAssertTrue(parse("bonjour").isEmpty) }
}
```

- [ ] **Step 2 :** run → échec de compilation.
- [ ] **Step 3 : Implémenter** `InsuranceTextParser.swift` :

```swift
import Foundation

struct InsuranceExtraction: Equatable {
    var insurer: String?
    var startDate: Date?
    var endDate: Date?
    var contract: String?
    var plate: String?
    var vin: String?

    var isEmpty: Bool { insurer == nil && endDate == nil && contract == nil }
}

extension InsuranceExtraction: DetectedValuesConvertible {
    var detectedValues: [DetectedValue] {
        var v: [DetectedValue] = []
        if let insurer { v.append(.init(label: "Assureur", value: insurer)) }
        if let startDate { v.append(.init(label: "Valable du", value: Fmt.date(startDate))) }
        if let endDate { v.append(.init(label: "Valable jusqu'au", value: Fmt.date(endDate))) }
        if let contract { v.append(.init(label: "Contrat", value: contract)) }
        return v
    }
}

/// Lit une attestation d'assurance (France) ou un certificat d'assurance / « carte verte » (Belgique).
enum InsuranceTextParser {
    private static let periodMarkers = ["valable", "validite", "periode", "geldig", "jusqu", "du ", "van "]
    private static let insurerLabels = try! Regex(#"(?i)^\s*(?:assureur|compagnie|soci[ée]t[ée] d'assurances?|verzekeraar|maatschappij)\s*:\s*(.+)$"#)
    private static let contractPattern = try! Regex(#"(?i)(?:contrat|police|polis)\s*(?:d'assurance\s*)?(?:n°|no\.?|n\.|num[ée]ro|nr\.?|nummer)?\s*[:.]?\s*([A-Z0-9][A-Z0-9/.\-]{2,}[A-Z0-9])"#)

    static func parse(_ text: String, calendar: Calendar = .current, now: Date = .now) -> InsuranceExtraction {
        let lines = text.components(separatedBy: .newlines)
        var e = InsuranceExtraction()
        e.insurer = InsurerCatalog.shared.entry(foundIn: text)?.name ?? labelledInsurer(lines)
        (e.startDate, e.endDate) = period(lines, calendar: calendar, now: now)
        e.contract = contract(lines)
        e.plate = Plate.detect(in: text).first?.plate
        e.vin = VIN.find(in: text)
        return e
    }

    private static func labelledInsurer(_ lines: [String]) -> String? {
        for line in lines {
            guard let m = line.firstMatch(of: insurerLabels), let raw = m.output[1].substring else { continue }
            let name = (String(raw).components(separatedBy: TextLayout.columnSeparator).first ?? "")
                .trimmingCharacters(in: .whitespaces)
            if !name.isEmpty { return String(name.prefix(60)) }
        }
        return nil
    }

    /// Première ligne de période : deux dates → début et fin ; une seule → fin.
    private static func period(_ lines: [String], calendar: Calendar, now: Date) -> (Date?, Date?) {
        for (i, line) in lines.enumerated() {
            let folded = " " + MaintenanceOperation.fold(line) + " "
            guard periodMarkers.contains(where: { folded.contains($0) }) else { continue }
            var dates = InvoiceTextParser.allDates(in: line, calendar: calendar, now: now)
            if dates.isEmpty, i + 1 < lines.count { dates = InvoiceTextParser.allDates(in: lines[i + 1], calendar: calendar, now: now) }
            if dates.count >= 2 { return (dates.min(), dates.max()) }
            if let only = dates.first { return (nil, only) }
        }
        return (nil, nil)
    }

    /// Premier numéro de contrat contenant au moins un chiffre ; s'arrête au premier espace.
    private static func contract(_ lines: [String]) -> String? {
        for line in lines {
            for m in line.matches(of: contractPattern) {
                guard let raw = m.output[1].substring.map(String.init), raw.contains(where: \.isNumber) else { continue }
                return raw
            }
        }
        return nil
    }
}
```

> Dans `testFrenchAttestation`, « 1234567 A » donne « 1234567 » : la capture s'arrête à l'espace (voulu : la lettre isolée est souvent une autre rubrique).

- [ ] **Step 4 :** run → PASS.
- [ ] **Step 5 : Commit** `feat: lecture de l'attestation d'assurance (France, Belgique)`.

---

### Task 11 : Cohérence, brouillons de formulaires, rapprochement du centre

**Files :** Create `SuiviAuto/Logic/DocumentConsistency.swift`, `SuiviAuto/Logic/RegistrationDraft.swift`, `SuiviAuto/Logic/InsuranceDraft.swift`, `SuiviAutoTests/DraftTests.swift` · Modify `SuiviAuto/Services/GarageService.swift`

- [ ] **Step 1 : Tests qui échouent.**

```swift
import XCTest
@testable import SuiviAuto

final class DraftTests: XCTestCase {
    func testConsistency() {
        XCTAssertNil(DocumentConsistency.warning(documentPlate: "AB-123-CD", documentVIN: nil, carPlate: "ab 123 cd", carVIN: ""))
        XCTAssertNil(DocumentConsistency.warning(documentPlate: "AB-123-CD", documentVIN: nil, carPlate: "", carVIN: ""))
        XCTAssertEqual(DocumentConsistency.warning(documentPlate: "EF-456-GH", documentVIN: nil, carPlate: "AB-123-CD", carVIN: ""),
                       "Ce document semble concerner EF-456-GH.")
        XCTAssertEqual(DocumentConsistency.warning(documentPlate: nil, documentVIN: "VF1AAAAA012345678",
                                                   carPlate: "", carVIN: "VF1AAAAA099999999"),
                       "Ce document semble concerner le VIN VF1AAAAA012345678.")
    }

    var emptyCar: RegistrationDraft.Fields {
        .init(name: "", brand: "", modelName: "", plate: "", vin: "", firstRegistrationDate: T.date("2026-12-08"),
              firstRegistrationIsDefault: true, fuel: .essence, fuelIsDefault: true, country: .fr)
    }
    let registration = RegistrationExtraction(plate: "1-ABC-234", firstRegistration: T.date("2019-05-02"), brand: "Volkswagen",
                                              model: "Golf", vin: "WVWZZZAAAAA123456", fuel: .diesel, country: .be)

    func testRegistrationFillsEmptyCar() {
        let f = RegistrationDraft.apply(registration, to: emptyCar, replaceFilled: false)
        XCTAssertEqual(f.name, "Volkswagen Golf")
        XCTAssertEqual(f.plate, "1-ABC-234")
        XCTAssertEqual(f.firstRegistrationDate, T.date("2019-05-02"))
        XCTAssertEqual(f.fuel, .diesel)
        XCTAssertEqual(f.country, .be)
    }

    func testRegistrationKeepsFilledFieldsUnlessAsked() {
        var car = emptyCar
        car.name = "La Golf"; car.brand = "VW"; car.plate = "AB-123-CD"
        car.firstRegistrationIsDefault = false; car.fuelIsDefault = false
        let kept = RegistrationDraft.apply(registration, to: car, replaceFilled: false)
        XCTAssertEqual(kept.name, "La Golf")
        XCTAssertEqual(kept.brand, "VW")
        XCTAssertEqual(kept.plate, "AB-123-CD")
        XCTAssertEqual(kept.country, .fr)
        XCTAssertEqual(kept.fuel, .essence)
        XCTAssertEqual(kept.modelName, "Golf")       // était vide
        let replaced = RegistrationDraft.apply(registration, to: car, replaceFilled: true)
        XCTAssertEqual(replaced.brand, "Volkswagen")
        XCTAssertEqual(replaced.plate, "1-ABC-234")
        XCTAssertEqual(replaced.country, .be)
        XCTAssertEqual(replaced.name, "La Golf")     // le nom n'est jamais remplacé
    }

    func testVINInfoFillsOnlyEmptyBrandAndModel() {
        var car = emptyCar
        car.brand = "Renault"
        let f = RegistrationDraft.apply(VINInfo(make: "Dacia", model: "Sandero"), to: car)
        XCTAssertEqual(f.brand, "Renault")
        XCTAssertEqual(f.modelName, "Sandero")
    }

    var emptyDeadline: InsuranceDraft.Fields {
        .init(label: "", mode: .km, dueDate: T.date("2026-12-08"), repeatsYearly: false, notes: "", insurer: "")
    }

    func testInsuranceDraft() {
        let e = InsuranceExtraction(insurer: "MAIF", endDate: T.date("2027-03-31"), contract: "1234567")
        let f = InsuranceDraft.apply(e, to: emptyDeadline)
        XCTAssertEqual(f.label, "Assurance – MAIF")
        XCTAssertEqual(f.mode, .date)
        XCTAssertEqual(f.dueDate, T.date("2027-03-31"))
        XCTAssertTrue(f.repeatsYearly)
        XCTAssertEqual(f.notes, "Contrat n° 1234567")
        XCTAssertEqual(f.insurer, "MAIF")
        // Libellé personnalisé conservé ; contrat déjà noté pas répété.
        var custom = f; custom.label = "Assurance Clio"
        XCTAssertEqual(InsuranceDraft.apply(e, to: custom).label, "Assurance Clio")
        XCTAssertEqual(InsuranceDraft.apply(e, to: f).notes, "Contrat n° 1234567")
    }

    func testGarageMatchByName() throws {
        let ctx = try T.makeContext()
        let g = Garage(name: "Autosur Lille Centre")
        ctx.insert(g)
        XCTAssertTrue(GarageService.match(name: "AUTOSUR  lille centre", among: [g]) === g)
        XCTAssertNil(GarageService.match(name: "Dekra Arras", among: [g]))
    }
}
```

- [ ] **Step 2 :** run → échec de compilation.
- [ ] **Step 3 : Implémenter.**

`DocumentConsistency.swift` :

```swift
import Foundation

enum DocumentConsistency {
    /// Avertissement si le document cite une plaque ou un VIN différents de ceux, déjà renseignés, de la voiture.
    static func warning(documentPlate: String?, documentVIN: String?, carPlate: String, carVIN: String) -> String? {
        if let p = documentPlate, !Plate.key(carPlate).isEmpty, Plate.key(p) != Plate.key(carPlate) {
            return "Ce document semble concerner \(p)."
        }
        if let v = documentVIN, !Plate.key(carVIN).isEmpty, Plate.key(v) != Plate.key(carVIN) {
            return "Ce document semble concerner le VIN \(v)."
        }
        return nil
    }
}
```

`RegistrationDraft.swift` :

```swift
import Foundation

/// Application des valeurs lues (carte grise, VIN) au formulaire voiture.
enum RegistrationDraft {
    struct Fields: Equatable {
        var name: String
        var brand: String
        var modelName: String
        var plate: String
        var vin: String
        var firstRegistrationDate: Date
        /// Vrai tant que la date n'a pas été choisie par l'utilisateur (nouvelle voiture).
        var firstRegistrationIsDefault: Bool
        var fuel: FuelType
        var fuelIsDefault: Bool
        var country: Country
    }

    private static func isBlank(_ s: String) -> Bool { s.trimmingCharacters(in: .whitespaces).isEmpty }

    /// Remplit les champs vides (ou tous si `replaceFilled`) ; le nom n'est proposé que s'il est vide.
    static func apply(_ e: RegistrationExtraction, to fields: Fields, replaceFilled: Bool) -> Fields {
        var f = fields
        func fill(_ current: String, _ new: String?) -> String {
            guard let new, !new.isEmpty else { return current }
            return replaceFilled || isBlank(current) ? new : current
        }
        f.brand = fill(fields.brand, e.brand)
        f.modelName = fill(fields.modelName, e.model)
        f.plate = fill(fields.plate, e.plate)
        f.vin = fill(fields.vin, e.vin)
        if let d = e.firstRegistration, replaceFilled || fields.firstRegistrationIsDefault {
            f.firstRegistrationDate = d; f.firstRegistrationIsDefault = false
        }
        if let fuel = e.fuel, replaceFilled || fields.fuelIsDefault { f.fuel = fuel; f.fuelIsDefault = false }
        if let c = e.country, replaceFilled || isBlank(fields.plate) { f.country = c }
        if isBlank(fields.name) {
            let name = [f.brand, f.modelName].filter { !isBlank($0) }.joined(separator: " ")
            if !name.isEmpty { f.name = name }
        }
        return f
    }

    /// Le VIN ne complète que la marque et le modèle vides.
    static func apply(_ info: VINInfo, to fields: Fields) -> Fields {
        var f = fields
        if isBlank(f.brand), let make = info.make { f.brand = make }
        if isBlank(f.modelName), let model = info.model { f.modelName = model }
        return f
    }
}
```

`InsuranceDraft.swift` :

```swift
import Foundation

/// Application d'une attestation d'assurance au formulaire d'échéance.
enum InsuranceDraft {
    struct Fields: Equatable {
        var label: String
        var mode: DeadlineMode
        var dueDate: Date
        var repeatsYearly: Bool
        var notes: String
        var insurer: String
    }

    static func apply(_ e: InsuranceExtraction, to fields: Fields) -> Fields {
        var f = fields
        if let insurer = e.insurer { f.insurer = insurer }
        let label = MaintenanceOperation.fold(fields.label)
        if label.isEmpty || label == "assurance" || (label.hasPrefix("assurance ") && fields.label.contains("–")) {
            f.label = f.insurer.isEmpty ? "Assurance" : "Assurance – \(f.insurer)"
        }
        if let end = e.endDate { f.mode = .date; f.dueDate = end; f.repeatsYearly = true }
        if let c = e.contract, !fields.notes.contains(c) {
            f.notes = fields.notes.isEmpty ? "Contrat n° \(c)" : fields.notes + "\nContrat n° \(c)"
        }
        return f
    }
}
```

> Libellé : remplacé s'il est vide, « Assurance », ou déjà de la forme « Assurance – X » (lecture précédente) ; un libellé saisi (« Assurance Clio ») est gardé.

`GarageService.swift`, ajouter :

```swift
    /// Garage existant de même nom (insensible à la casse, aux accents et aux espaces), sinon nil.
    static func match(name: String, among garages: [Garage]) -> Garage? {
        let key = Garage.nameKey(name)
        guard !key.isEmpty else { return nil }
        return garages.first { Garage.nameKey($0.name) == key }
    }
```

- [ ] **Step 4 :** run → PASS.
- [ ] **Step 5 : Commit** `feat: cohérence des documents et application des valeurs lues`.

---

### Task 12 : Règles du CT par pays et région

**Files :** Create `SuiviAuto/Logic/CTRule.swift`, `SuiviAutoTests/CTRuleTests.swift` · Modify `SuiviAuto/Logic/TechnicalInspectionCalculator.swift`, `SuiviAuto/Services/DueAggregator.swift`

- [ ] **Step 1 : Tests qui échouent** (les tests France existants ne changent pas).

```swift
import XCTest
@testable import SuiviAuto

final class CTRuleTests: XCTestCase {
    let firstReg = T.date("2020-03-15")
    func due(_ rule: CTRule, _ records: [CTRecord]) -> CTDue {
        TechnicalInspectionCalculator.nextDue(firstRegistration: firstReg, records: records, rule: rule, calendar: T.calendar)
    }
    let brussels = CTRule.for(country: .be, region: .bruxelles)
    let wallonia = CTRule.for(country: .be, region: .wallonie)
    let flanders = CTRule.for(country: .be, region: .flandre)

    func testFirstInspectionAtFourYearsEverywhere() {
        for rule in [CTRule.france, brussels, wallonia, flanders] {
            XCTAssertEqual(due(rule, []).dueDate, T.date("2024-03-15"))
        }
    }

    func testBelgiumIsYearly() {
        XCTAssertEqual(due(brussels, [CTRecord(date: T.date("2024-03-10"), result: .favorable)]).dueDate, T.date("2025-03-10"))
        XCTAssertEqual(due(wallonia, [CTRecord(date: T.date("2026-10-01"), result: .favorable)]).dueDate, T.date("2027-10-01"))
    }

    func testFlandersBecomesBiennialFromSeptember2026() {
        XCTAssertEqual(due(flanders, [CTRecord(date: T.date("2026-08-31"), result: .favorable)]).dueDate, T.date("2027-08-31"))
        XCTAssertEqual(due(flanders, [CTRecord(date: T.date("2026-09-01"), result: .favorable)]).dueDate, T.date("2028-09-01"))
    }

    func testBelgianCounterVisitWindows() {
        let d = due(brussels, [CTRecord(date: T.date("2026-10-01"), result: .defavorable)])
        XCTAssertEqual(d, CTDue(dueDate: T.date("2026-10-16"), isCounterVisit: true, drivingForbidden: false))
        XCTAssertEqual(due(flanders, [CTRecord(date: T.date("2026-10-01"), result: .defavorable)]).dueDate, T.date("2026-12-01"))
        XCTAssertEqual(due(flanders, [CTRecord(date: T.date("2026-08-01"), result: .defavorable)]).dueDate, T.date("2026-08-16"))
        // revisite favorable dans les 15 jours : nouvelle validité à partir du contrôle initial
        let ok = due(wallonia, [CTRecord(date: T.date("2026-10-01"), result: .defavorable),
                                CTRecord(date: T.date("2026-10-10"), result: .favorable)])
        XCTAssertEqual(ok.dueDate, T.date("2027-10-01"))
    }

    func testPrintedValidityWins() {
        let d = due(wallonia, [CTRecord(date: T.date("2026-10-01"), result: .favorable, validUntil: T.date("2028-10-31"))])
        XCTAssertEqual(d.dueDate, T.date("2028-10-31"))
        let fr = due(.france, [CTRecord(date: T.date("2024-03-10"), result: .favorable, validUntil: T.date("2026-03-09"))])
        XCTAssertEqual(fr.dueDate, T.date("2026-03-09"))
    }

    func testBelgiumWithoutRegionIsYearly() {
        XCTAssertEqual(due(CTRule.for(country: .be, region: nil),
                           [CTRecord(date: T.date("2026-10-01"), result: .favorable)]).dueDate, T.date("2027-10-01"))
    }
}
```

Dans `DueAggregatorTests`, ajouter un test : voiture belge (Flandre) avec un CT favorable le 2026-09-10 → l'élément CT a `dueDate == 2028-09-10` (calendrier `T.calendar`) ; et une intervention CT avec `ctValidUntil` → `dueDate` égale à cette date. Reprendre la façon dont les tests existants du fichier créent voiture et interventions.

- [ ] **Step 2 :** run → échec de compilation.
- [ ] **Step 3 : Implémenter** `CTRule.swift` :

```swift
import Foundation

/// Rythme du contrôle technique selon le pays (et la région en Belgique).
struct CTRule: Equatable {
    let country: Country
    let region: BERegion?

    static let france = CTRule(country: .fr, region: nil)
    static func `for`(country: Country, region: BERegion?) -> CTRule {
        CTRule(country: country, region: country == .be ? region : nil)
    }

    /// Réforme flamande : CT biennal et revisite à 2 mois pour les contrôles à partir du 1er septembre 2026.
    private func isFlemishReform(_ date: Date, _ calendar: Calendar) -> Bool {
        guard country == .be, region == .flandre,
              let reform = calendar.date(from: DateComponents(year: 2026, month: 9, day: 1)) else { return false }
        return calendar.startOfDay(for: date) >= reform
    }

    /// Échéance suivante après un CT favorable passé (ou ouvert) le `date`.
    func nextAfterFavorable(_ date: Date, calendar: Calendar) -> Date {
        let years = country == .fr || isFlemishReform(date, calendar) ? 2 : 1
        return calendar.date(byAdding: .year, value: years, to: date)!
    }

    /// Date limite de la contre-visite après un CT défavorable le `date`.
    func counterVisitDeadline(after date: Date, calendar: Calendar) -> Date {
        if country == .fr || isFlemishReform(date, calendar) { return calendar.date(byAdding: .month, value: 2, to: date)! }
        return calendar.date(byAdding: .day, value: 15, to: date)!
    }
}
```

`TechnicalInspectionCalculator.swift` :
- `CTRecord` : ajouter `var validUntil: Date? = nil` (après `result`, et passer de `let` à `var` pour les trois propriétés afin de garder l'initialiseur membre à membre avec valeur par défaut).
- Signature : `static func nextDue(firstRegistration: Date, records: [CTRecord], rule: CTRule = .france, calendar: Calendar = .current) -> CTDue`.
- Dans le tri, conserver `validUntil` : `CTRecord(date: calendar.startOfDay(for: $0.date), result: $0.result, validUntil: $0.validUntil)`.
- `withinWindow` : `anchor.map { record.date <= rule.counterVisitDeadline(after: $0, calendar: calendar) } ?? false`.
- Favorable : `due = CTDue(dueDate: record.validUntil ?? rule.nextAfterFavorable(base, calendar: calendar), isCounterVisit: false, drivingForbidden: false)`.
- Défavorable / critique : `dueDate: record.validUntil ?? rule.counterVisitDeadline(after: anchor!, calendar: calendar)`.
- Le premier CT reste `add(.year, 4, to: firstRegistration)`.

`DueAggregator.ctDue` :

```swift
        let records = car.interventions.compactMap { i -> CTRecord? in
            guard i.status == .facture, i.kind == .controleTechnique, let result = i.ctResult else { return nil }
            return CTRecord(date: i.date, result: result, validUntil: i.ctValidUntil)
        }
        return TechnicalInspectionCalculator.nextDue(firstRegistration: car.firstRegistrationDate, records: records,
                                                     rule: .for(country: car.country, region: car.beRegion),
                                                     calendar: calendar)
```

- [ ] **Step 4 :** `scripts/test.sh` → `TESTS OK` (dont `TechnicalInspectionTests` inchangé).
- [ ] **Step 5 : Commit** `feat: règles du contrôle technique en Belgique (Bruxelles, Wallonie, Flandre)`.

---

### Task 13 : Documents du véhicule (service et pièces jointes)

**Files :** Create `SuiviAuto/Services/VehicleDocuments.swift`, `SuiviAutoTests/VehicleDocumentsTests.swift` · Modify `SuiviAuto/Services/PendingAttachments.swift`, `SuiviAutoTests/PendingAttachmentsTests.swift`

- [ ] **Step 1 : Tests qui échouent.**

`VehicleDocumentsTests.swift` :

```swift
import SwiftData
import XCTest
@testable import SuiviAuto

final class VehicleDocumentsTests: XCTestCase {
    var root: URL!
    var store: DocumentStore!
    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        store = DocumentStore(directory: root.appendingPathComponent("Documents"))
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: root) }

    func testAddLinksDocumentsToCar() throws {
        let ctx = try T.makeContext()
        let car = Car(name: "Clio", firstRegistrationDate: T.date("2020-01-01"))
        ctx.insert(car)
        let pdf = root.appendingPathComponent("carte grise.pdf"); try Data("x".utf8).write(to: pdf)
        let doc = root.appendingPathComponent("notes.docx"); try Data("x".utf8).write(to: doc)
        let rejected = try VehicleDocuments.add(urls: [pdf, doc], to: car, in: ctx, store: store)
        XCTAssertEqual(rejected.count, 1)
        XCTAssertEqual(car.documents.map(\.originalName), ["carte grise.pdf"])
        XCTAssertTrue(store.fileExists(for: car.documents[0]))
    }
}
```

Dans `PendingAttachmentsTests`, ajouter :

```swift
    func testAttachToCarWithLabelAndRestore() throws {
        let ctx = try T.makeContext()
        let car = Car(name: "Clio", firstRegistrationDate: T.date("2020-01-01"))
        ctx.insert(car)
        let pending = PendingAttachments(store: store)
        pending.add(urls: [try makeFile("cg.pdf")])
        let snapshot = pending.attach(to: car, label: "Carte grise", in: ctx)
        XCTAssertEqual(car.documents.map(\.label), ["Carte grise"])
        XCTAssertEqual(snapshot.map(\.label), ["Carte grise"])
        pending.restore(snapshot)
        XCTAssertEqual(pending.documents.map(\.label), ["Carte grise"])
    }
```

- [ ] **Step 2 :** run → échec de compilation.
- [ ] **Step 3 : Implémenter.**

`PendingAttachments` :
- `Snapshot` : ajouter `let label: String`.
- Dans `attach(in:link:)`, construire `Snapshot(fileName:…, addedAt: $0.addedAt, label: $0.label)`.
- Dans `restore`, créer le document puis `doc.label = $0.label` :

```swift
    func restore(_ snapshot: [Snapshot]) {
        documents.append(contentsOf: snapshot.map {
            let doc = StoredDocument(fileName: $0.fileName, originalName: $0.originalName, kind: $0.kind, addedAt: $0.addedAt)
            doc.label = $0.label
            return doc
        })
    }
```

- Ajouter :

```swift
    @discardableResult
    func attach(to car: Car, label: String, in context: ModelContext) -> [Snapshot] {
        documents.forEach { $0.label = label }
        return attach(in: context) { $0.car = car }
    }
```

`VehicleDocuments.swift` :

```swift
import Foundation
import SwiftData

/// Documents rangés directement dans la fiche voiture (carte grise, certificat de conformité…).
enum VehicleDocuments {
    /// Copie, relie et enregistre ; renvoie les messages des fichiers refusés. En cas d'échec d'enregistrement,
    /// les copies sont supprimées et l'erreur est relancée.
    @discardableResult
    static func add(urls: [URL], to car: Car, in context: ModelContext, store: DocumentStore = .shared) throws -> [String] {
        let pending = PendingAttachments(store: store)
        let rejected = pending.add(urls: urls)
        let snapshot = pending.attach(to: car, label: "", in: context)
        do {
            try DeletionService.saveOrRollback(context)
        } catch {
            snapshot.forEach { store.delete(fileName: $0.fileName) }
            throw error
        }
        return rejected
    }
}
```

- [ ] **Step 4 :** run → PASS.
- [ ] **Step 5 : Commit** `feat: documents du véhicule`.

---

### Task 14 : `ScanSession` et pastille de logo

**Files :** Create `SuiviAuto/Views/Components/ScanSession.swift`, `SuiviAuto/Views/Components/LogoImage.swift`, `SuiviAutoTests/ScanSessionTests.swift`

- [ ] **Step 1 : Tests qui échouent.**

```swift
import XCTest
@testable import SuiviAuto

@MainActor
final class ScanSessionTests: XCTestCase {
    func testValueThenDismiss() async {
        let s = ScanSession<Int>()
        s.start { 42 }
        XCTAssertTrue(s.isShowing)
        await s.waitForCompletion()
        XCTAssertEqual(s.value, 42)
        s.dismiss()
        XCTAssertFalse(s.isShowing)
        XCTAssertNil(s.value)
    }

    func testNewerScanWins() async {
        let s = ScanSession<Int>()
        s.start { try await Task.sleep(for: .milliseconds(300)); return 1 }
        s.start { 2 }
        await s.waitForCompletion()
        try? await Task.sleep(for: .milliseconds(400))
        XCTAssertEqual(s.value, 2)
    }

    func testFailureMessage() async {
        struct Boom: LocalizedError { var errorDescription: String? { "Pas de connexion à Internet." } }
        let s = ScanSession<Int>()
        s.start { throw Boom() }
        await s.waitForCompletion()
        XCTAssertEqual(s.failure, "Pas de connexion à Internet.")
        XCTAssertNil(s.value)
    }
}
```

- [ ] **Step 2 :** run → échec de compilation.
- [ ] **Step 3 : Implémenter.**

```swift
import Observation
import SwiftUI

/// Lecture d'un document (ou décodage du VIN) lancée depuis un formulaire : la plus récente l'emporte,
/// « Ignorer » l'annule, rien n'est appliqué sans action de l'utilisateur.
@MainActor
@Observable
final class ScanSession<Value> {
    private(set) var isShowing = false
    private(set) var value: Value?
    private(set) var failure: String?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var generation = UUID()

    func start(_ work: @escaping () async throws -> Value) {
        task?.cancel()
        let id = UUID()
        generation = id
        value = nil
        failure = nil
        isShowing = true
        task = Task { [weak self] in
            do {
                let result = try await work()
                guard let self, !Task.isCancelled, self.generation == id else { return }
                self.value = result
                AccessibilityNotification.Announcement("Valeurs détectées").post()
            } catch is CancellationError {
                return
            } catch {
                guard let self, !Task.isCancelled, self.generation == id else { return }
                let message = (error as? LocalizedError)?.errorDescription ?? "Ce document ne peut pas être lu."
                self.failure = message
                AccessibilityNotification.Announcement(message).post()
            }
        }
    }

    func dismiss() {
        task?.cancel()
        task = nil
        generation = UUID()
        isShowing = false
        value = nil
        failure = nil
    }

    /// Pour les tests : attend la fin de la lecture en cours.
    func waitForCompletion() async { await task?.value }
}
```

Créer aussi la pastille de logo, utilisée à partir de la Task 17 (les images arrivent à la Task 19 ; d'ici là `Image(asset)` est simplement vide) :

`SuiviAuto/Views/Components/LogoImage.swift` :

```swift
import SwiftUI

/// Logo de marque ou d'assureur dans une pastille blanche en relief.
struct LogoImage: View {
    let asset: String
    var size: CGFloat = 24

    var body: some View {
        Image(asset)
            .resizable()
            .scaledToFit()
            .padding(size * 0.14)
            .frame(width: size, height: size)
            .background(Circle().fill(.white).shadow(color: .black.opacity(0.25), radius: 1.5, y: 1))
            .overlay(Circle().strokeBorder(.black.opacity(0.08), lineWidth: 0.5))
            .accessibilityHidden(true)
    }
}
```

- [ ] **Step 4 :** run → PASS.
- [ ] **Step 5 : Commit** `feat: état commun des lectures de documents et pastille de logo`.

---

### Task 15 : Formulaire voiture (pays, carte grise, VIN)

**Files :** Modify `SuiviAuto/Views/Car/CarFormView.swift`, `SuiviAuto/Views/Car/CarInfoView.swift`

- [ ] **Step 1 : États à ajouter** dans `CarFormView` :

```swift
    @State private var country: Country = .fr
    @State private var beRegion: BERegion?
    @State private var initialDate = Date.now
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
```

Supprimer `pickingPhoto` : le bouton photo fait `importTarget = .photo; importing = true`. Un **seul** `.fileImporter` (deux importeurs sur la même vue ne fonctionnent pas) :

```swift
        .fileImporter(isPresented: $importing,
                      allowedContentTypes: importTarget == .registration ? [.pdf, .jpeg, .png, .heic] : [.image]) { result in
            guard case .success(let url) = result else { return }
            switch importTarget {
            case .registration: readRegistration([url])
            case .photo: loadPhoto(url)
            }
        }
```

- [ ] **Step 2 : Bandeau** (sous le titre, comme dans le formulaire d'intervention) :

```swift
            if registrationScan.isShowing {
                DetectedValuesBanner(title: "Carte grise", values: registrationScan.value?.detectedValues,
                                     warnings: registrationWarnings, failureMessage: registrationScan.failure,
                                     onApply: applyRegistration, onDismiss: { registrationScan.dismiss() })
                    .padding([.top, .horizontal])
            } else if vinScan.isShowing {
                DetectedValuesBanner(title: "Informations du VIN", values: vinScan.value?.detectedValues,
                                     failureMessage: vinScan.failure, readingText: "Interrogation du service VIN…",
                                     onApply: applyVIN, onDismiss: { vinScan.dismiss() })
                    .padding([.top, .horizontal])
            }
```

avec

```swift
    private var registrationWarnings: [String] {
        guard let e = registrationScan.value else { return [] }
        return [DocumentConsistency.warning(documentPlate: e.plate, documentVIN: e.vin,
                                            carPlate: car?.plate ?? "", carVIN: car?.vin ?? "")].compactMap { $0 }
    }
```

- [ ] **Step 3 : Sections du formulaire.** Avant la section d'identité, ajouter :

```swift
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
```

Dans la section d'identité :
- après « Nom » : `Picker("Pays d'immatriculation", selection: $country) { ForEach(Country.allCases) { Text($0.label).tag($0) } }` et, si `country == .be`, `Picker("Région", selection: $beRegion) { Text("Choisir…").tag(BERegion?.none); ForEach(BERegion.allCases) { Text($0.label).tag(Optional($0)) } }` avec la note `Text("La région fixe le rythme du contrôle technique.").font(.caption).foregroundStyle(.secondary)` ;
- plaque : `TextField("Immatriculation", text: $plate, prompt: Text(country == .be ? "1-ABC-234" : "AB-123-CD"))`, et si `!plate.isEmpty && !Plate.isValid(plate, country: country)` : `Text("Format inhabituel pour ce pays (enregistrée telle quelle).").font(.caption).foregroundStyle(.orange)` ;
- VIN : 

```swift
                    HStack {
                        TextField("N° VIN", text: $vin)
                        Button("Compléter via le VIN") { decodeVIN() }
                            .disabled(!VIN.isValid(vin))
                            .help("Interroge un service public gratuit (NHTSA) en n'envoyant que ce numéro")
                    }
```

- `DatePicker(...).onChange(of: firstRegistrationDate) { dateTouched = true }` et `Picker("Carburant"...).onChange(of: fuel) { fuelTouched = true }` — remettre `dateTouched`/`fuelTouched` à `false` à la fin de `applyRegistration` est inutile : `RegistrationDraft` renvoie `…IsDefault = false` et on positionne `dateTouched = true`, `fuelTouched = true` après application (les onChange le feraient aussi).

- [ ] **Step 4 : Actions.**

```swift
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
```

`load()` : `country = car.country; beRegion = car.beRegion` (et pour une nouvelle voiture, rien).

`save()` :
- bouton Enregistrer désactivé aussi si `country == .be && beRegion == nil` ;
- `target.country = country; target.beRegion = country == .be ? beRegion : nil` ;
- avant `context.save()` : `let attached = keepRegistration ? pending.attach(to: target, label: "Carte grise", in: context) : []` ;
- succès : `if !keepRegistration { pending.discard() }`, `saved = true`, puis comme avant ;
- échec : `context.rollback()`, `pending.restore(attached)`, message.
- `.onDisappear { registrationScan.dismiss(); vinScan.dismiss(); if !saved { pending.discard() } }` et « Annuler » appelle `pending.discard()`.

Largeur : passer `.frame(width: 520)` à `.frame(minWidth: 560, idealWidth: 560, maxWidth: 560, minHeight: 420, idealHeight: 640, maxHeight: 760)` (le formulaire grandit).

`CarInfoView` : ajouter les lignes `row("Pays", car.country.label)` et, si `car.country == .be`, `row("Région", car.beRegion?.label ?? "—")`.

- [ ] **Step 5 : Vérifier.** `scripts/test.sh` → `TESTS OK`. Puis `scripts/build.sh` et ouvrir l'app (`open build/…/SuiviAuto.app` selon la sortie du script) :
  1. Nouvelle voiture → « Lire la carte grise… » avec un PDF **inventé** créé pour l'occasion (TextEdit → Exporter en PDF le texte `french` de `RegistrationTextParserTests`) → le bandeau liste les valeurs → Appliquer → champs remplis, nom « Renault Clio ».
  2. VIN `VF1AAAAA012345678` → « Compléter via le VIN » : un bandeau s'affiche (résultat ou message « Aucune information »). Couper le Wi-Fi : message « Pas de connexion à Internet. ».
  3. Pays Belgique sans région : Enregistrer grisé.
  4. Enregistrer avec « Garder la carte grise » : le fichier apparaît ensuite dans la fiche (Task 18).
- [ ] **Step 6 : Commit** `feat: formulaire voiture — pays, lecture de la carte grise et du VIN`.

---

### Task 16 : Formulaire d'intervention — PV de CT et date de validité

**Files :** Modify `SuiviAuto/Views/Interventions/InterventionFormView.swift`

- [ ] **Step 1 : États.** Ajouter :

```swift
    @State private var ctExtraction: CTReportExtraction?
    @State private var hasValidUntil = false
    @State private var ctValidUntil = Date.now
```

- [ ] **Step 2 : Champ de validité**, dans la section où se trouve « Résultat du CT » (si `kind == .controleTechnique`) :

```swift
                        Toggle("Date limite de validité indiquée", isOn: $hasValidUntil)
                        if hasValidUntil {
                            DatePicker("Valable jusqu'au", selection: $ctValidUntil, displayedComponents: .date)
                        }
```

`load()` : `if let v = i.ctValidUntil { hasValidUntil = true; ctValidUntil = v }`.
`save()` : `target.ctValidUntil = kind == .controleTechnique && hasValidUntil ? ctValidUntil : nil`.

- [ ] **Step 3 : Lecture.** Dans `analyze(_:)`, capturer `let isCT = kind == .controleTechnique` avant la tâche, remettre `ctExtraction = nil`, et remplacer l'appel d'analyse par :

```swift
            let invoice: InvoiceExtraction?
            let ct: CTReportExtraction?
            do {
                if isCT {
                    ct = try await DocumentTextReader.analyze(fileAt: url, parse: { CTReportTextParser.parse($0) },
                                                              isEmpty: { $0.isEmpty })
                    invoice = ct?.invoice
                } else {
                    ct = nil
                    invoice = try await InvoiceOCRService.analyze(fileAt: url)
                }
            } catch is CancellationError {
                return
            } catch {
                invoice = nil; ct = nil
            }
            guard !Task.isCancelled, analysisID == id, showingDetected else { return }
            if let invoice {
                extraction = invoice
                ctExtraction = ct
                AccessibilityNotification.Announcement("Valeurs détectées").post()
            } else { … inchangé … }
```

Bandeau :

```swift
                DetectedValuesBanner(values: ctExtraction?.detectedValues ?? extraction?.detectedValues,
                                     warnings: ctWarnings, failureMessage: analysisFailure,
                                     onApply: applyExtraction, onDismiss: dismissExtraction)
```

avec

```swift
    private var ctWarnings: [String] {
        guard let ct = ctExtraction else { return [] }
        return [DocumentConsistency.warning(documentPlate: ct.plate, documentVIN: ct.vin,
                                            carPlate: car.plate, carVIN: car.vin)].compactMap { $0 }
    }
```

`applyExtraction()` : après l'application existante, ajouter

```swift
        if let ct = ctExtraction {
            if let r = ct.result { ctResult = r }
            if let v = ct.validUntil { hasValidUntil = true; ctValidUntil = v }
            if let center = ct.center, case .none = garageChoice {
                if let g = GarageService.match(name: center, among: garages) { garageChoice = .garage(g) }
                else if notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { notes = "Centre : \(center)" }
            }
        }
```

et `dismissExtraction()` remet `ctExtraction = nil`.

- [ ] **Step 4 : Vérifier.** `scripts/test.sh` → `TESTS OK`. App : nouvelle intervention, type « Contrôle technique », glisser un PDF inventé contenant le texte de `testFrenchFavorable` → bandeau avec Résultat, Valable jusqu'au, Centre → Appliquer → champs remplis ; l'échéance CT de la voiture suit la date de validité. Une facture d'entretien est toujours lue comme avant.
- [ ] **Step 5 : Commit** `feat: lecture du PV de CT dans le formulaire d'intervention`.

---

### Task 17 : Formulaire d'échéance — assureur et attestation

**Files :** Modify `SuiviAuto/Views/Car/DeadlineFormView.swift`

- [ ] **Step 1 : États.**

```swift
    @State private var insurer = ""
    @State private var insuranceScan = ScanSession<InsuranceExtraction>()
    @State private var pickingAttestation = false
```

- [ ] **Step 2 : Interface.** Sous le titre :

```swift
            if insuranceScan.isShowing {
                DetectedValuesBanner(title: "Attestation d'assurance", values: insuranceScan.value?.detectedValues,
                                     warnings: insuranceWarnings, failureMessage: insuranceScan.failure,
                                     onApply: applyInsurance, onDismiss: { insuranceScan.dismiss() })
                    .padding([.top, .horizontal])
            }
```

Dans la première section, après « Libellé » :

```swift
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
```


- [ ] **Step 3 : Actions.**

```swift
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
```

`load()` : `insurer = deadline.insurer`. `save()` : `target.insurer = insurer.trimmingCharacters(in: .whitespaces)`. `.onDisappear` : ajouter `insuranceScan.dismiss()`.

- [ ] **Step 4 : Vérifier.** `scripts/test.sh` → `TESTS OK`. App : nouvelle échéance → « Lire l'attestation… » avec un PDF inventé (texte de `testFrenchAttestation`) → Appliquer → libellé « Assurance – MAIF », date 31/03/2027, annuelle, note du contrat ; le fichier figure dans les pièces jointes ; enregistrer.
- [ ] **Step 5 : Commit** `feat: assureur et lecture de l'attestation dans les échéances`.

---

### Task 18 : Section « Documents du véhicule »

**Files :** Create `SuiviAuto/Views/Car/VehicleDocumentsCard.swift` · Modify `SuiviAuto/Views/Car/CarInfoView.swift`

- [ ] **Step 1 : Vue.**

```swift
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
```

- [ ] **Step 2 :** `CarInfoView` : insérer `VehicleDocumentsCard(car: car)` après la carte des informations. Dans le message de suppression de la voiture, le texte « documents » couvre déjà ces fichiers.
- [ ] **Step 3 : Vérifier.** `scripts/test.sh` → `TESTS OK`. App : onglet Infos → ajouter un PDF, l'ouvrir, le supprimer ; supprimer une voiture de test avec un document → le fichier disparaît de `~/Library/Application Support/SuiviAuto/Documents` (chemin exact : `AppPaths.documentsURL`).
- [ ] **Step 4 : Commit** `feat: section Documents du véhicule`.

---

### Task 19 : Logos — fichiers, affichage

**Files :** Create `scripts/add-logo.sh`, `docs/brand-logos-sources.md`, `SuiviAuto/Resources/Assets.xcassets/BrandLogos/Contents.json`, `…/InsurerLogos/Contents.json`, les `*.imageset`, `SuiviAutoTests/LogoAssetsTests.swift` · Modify `SuiviAuto/Views/Components/CarAvatar.swift`, `CarInfoView.swift`, `CarSummaryView.swift`, `DeadlinesView.swift`, `SuiviAuto/Views/Components/Badges.swift` (`DueItemRow`), `SuiviAuto/Services/DueAggregator.swift`, `README.md`

- [ ] **Step 1 : Test qui échoue** — `LogoAssetsTests.swift` :

```swift
import AppKit
import XCTest
@testable import SuiviAuto

final class LogoAssetsTests: XCTestCase {
    func testEveryCatalogEntryHasAnImage() {
        for entry in BrandCatalog.shared.entries + InsurerCatalog.shared.entries {
            XCTAssertNotNil(NSImage(named: entry.asset), "image manquante : \(entry.asset)")
        }
    }

    func testDeadlineItemsCarryInsurerLogo() throws {
        let ctx = try T.makeContext()
        let car = Car(name: "Clio", firstRegistrationDate: T.date("2020-01-01"))
        ctx.insert(car)
        let d = Deadline(label: "Assurance", dueDate: T.date("2027-01-01"), repeatsYearly: true)
        ctx.insert(d); d.car = car; d.insurer = "MAIF"
        let item = DueAggregator.items(for: car, now: T.date("2026-12-08"), calendar: T.calendar).first { $0.source == .deadline }
        XCTAssertEqual(item?.logoAsset, "insurer-maif")
    }
}
```

- [ ] **Step 2 : Script** `scripts/add-logo.sh` (rendre exécutable) :

```zsh
#!/bin/zsh
# Usage : scripts/add-logo.sh BrandLogos brand-renault "Renault 2021 Text.svg"
# Télécharge un SVG de Wikimedia Commons dans le catalogue d'assets et note sa provenance.
set -euo pipefail
cd "$(dirname "$0")/.."
folder=$1; asset=$2; file=$3
ua="SuiviAuto-logo-fetch/1.0"
title="File:${file// /_}"
dir="SuiviAuto/Resources/Assets.xcassets/$folder/$asset.imageset"
mkdir -p "$dir"
curl -fsSL -A "$ua" -o "$dir/$asset.svg" "https://commons.wikimedia.org/wiki/Special:FilePath/${file// /_}"
if ! head -c 400 "$dir/$asset.svg" | grep -qi "<svg"; then echo "pas un SVG : $file" >&2; rm -rf "$dir"; exit 1; fi
cat > "$dir/Contents.json" <<EOF
{
  "images" : [ { "filename" : "$asset.svg", "idiom" : "universal" } ],
  "info" : { "author" : "xcode", "version" : 1 },
  "properties" : { "preserves-vector-representation" : true }
}
EOF
license=$(curl -fsSL -A "$ua" "https://commons.wikimedia.org/w/api.php?action=query&format=json&prop=imageinfo&iiprop=extmetadata&titles=${title// /_}" \
  | python3 -I -c 'import json,sys; p=next(iter(json.load(sys.stdin)["query"]["pages"].values())); print(p.get("imageinfo",[{}])[0].get("extmetadata",{}).get("LicenseShortName",{}).get("value","?"))')
echo "| $asset | [$file](https://commons.wikimedia.org/wiki/${title}) | $license |" >> docs/brand-logos-sources.md
echo "ok $asset ($license)"
```

`Contents.json` des deux dossiers de groupe : `{ "info" : { "author" : "xcode", "version" : 1 } }` (sans espace de noms : les images s'appellent `brand-renault`, pas `BrandLogos/brand-renault`).

`docs/brand-logos-sources.md` :

```markdown
# Provenance des logos

Logos des constructeurs et des assureurs, utilisés uniquement pour identifier la marque de la voiture ou l'assureur
de l'utilisateur. Ce sont des marques déposées de leurs propriétaires respectifs ; SuiviAuto n'est affilié à aucun d'eux.
Fichiers issus de Wikimedia Commons (licence ou statut indiqué ci-dessous).

| Asset | Fichier | Licence / statut |
|---|---|---|
```

- [ ] **Step 3 : Récupérer les logos.** Pour chaque entrée des deux catalogues, trouver le fichier SVG sur Commons :
  `curl -s -A "SuiviAuto-logo-fetch/1.0" "https://commons.wikimedia.org/w/api.php?action=query&list=search&srnamespace=6&format=json&srlimit=10&srsearch=Renault%20logo%20svg" | python3 -I -m json.tool | grep title`
  puis `scripts/add-logo.sh BrandLogos brand-renault "<titre sans File:>"`. Choisir le logo actuel, de préférence l'emblème seul (lisible en petit). **Si aucun SVG convenable n'existe, retirer l'entrée du catalogue** (Task 6) plutôt que d'ajouter une image approximative ; le noter dans le compte rendu.
  Requêtes à Wikimedia : uniquement le nom de la marque et l'agent générique ci-dessus, aucune donnée personnelle.

`LogoImage` a été créé à la Task 14.

- [ ] **Step 4 : Affichage.**
  - `CarAvatar` : après `.shadow(...)`, avant `.accessibilityHidden(true)` :

```swift
        .overlay(alignment: .bottomTrailing) {
            if size >= 24, let asset = BrandCatalog.logoName(for: car.brand) {
                LogoImage(asset: asset, size: size * 0.42).offset(x: size * 0.12, y: size * 0.12)
            }
        }
```

  - `CarInfoView` (carte du nom) et `CarSummaryView` (carte d'en-tête) : entourer le `VStack` du nom d'un `HStack(spacing: 12)` précédé de `if let asset = BrandCatalog.logoName(for: car.brand) { LogoImage(asset: asset, size: 36) }`.
  - `DueItem` : ajouter `var logoAsset: String? = nil` (dernière propriété). Dans `DueAggregator.items(for:)`, pour les échéances : `DueItem(…, source: .deadline, logoAsset: InsurerCatalog.logoName(for: deadline.insurer))`.
  - `DueItemRow` : après le petit cercle de couleur, `if let asset = item.logoAsset { LogoImage(asset: asset, size: 22) }`.
  - `DeadlinesView` : dans la ligne, après l'icône ronde, `if let asset = InsurerCatalog.logoName(for: d.insurer) { LogoImage(asset: asset, size: 24) }`.
  - `README.md` : section « Logos » reprenant le paragraphe de `docs/brand-logos-sources.md` (marques déposées, usage d'identification, provenance).
- [ ] **Step 5 : Vérifier.** `scripts/test.sh` → `TESTS OK` (dont `LogoAssetsTests`). App : une voiture « Renault » affiche le logo dans la barre latérale (pastille en bas à droite), l'onglet Infos et le résumé ; une échéance avec assureur « MAIF » l'affiche dans l'onglet Échéances et au tableau de bord ; une marque inconnue ne change rien. Vérifier en mode sombre que la pastille blanche reste lisible.
- [ ] **Step 6 : Commit** `feat: logos des marques et des assureurs` (inclure les SVG, le script et `docs/brand-logos-sources.md`).

---

### Task 20 : Guide, version et livraison

**Files :** Modify `GUIDE.md`, `project.yml`, `README.md` (si besoin)

- [ ] **Step 1 : Guide** (`GUIDE.md`) — mettre à jour :
  - Intro : « Toutes vos données restent sur votre Mac : rien n'est envoyé sur Internet, **sauf le numéro VIN quand vous cliquez sur *Compléter via le VIN*** (service public gratuit de la NHTSA). »
  - § 3 « Ajouter une voiture » : pays et région (la région belge fixe le rythme du CT) ; « Lire la carte grise… » (rubriques lues : A, B, D.1, D.3, E, P.3 ; seuls les champs vides sont remplis, sauf case « Remplacer ») ; « Garder la carte grise dans la fiche » ; « Compléter via le VIN » (résultats partiels pour les voitures européennes) ; l'avertissement orange si le document concerne une autre plaque.
  - § 4 Interventions : pour un CT, la lecture du PV (résultat, date limite de validité, centre) ; le champ « Date limite de validité », prioritaire sur le calcul.
  - § 9 Contrôle technique : tableau France / Bruxelles / Wallonie / Flandre (repris de la spec § 7), et « la date imprimée sur votre certificat prime toujours ».
  - § 10 Échéances : champ « Assureur » et son logo ; « Lire l'attestation d'assurance… ».
  - Nouveau paragraphe dans § 2 ou § 3 : « Documents du véhicule » (onglet Infos).
  - § 16 FAQ : « Pourquoi le VIN ne donne-t-il presque rien ? » (base américaine, partielle en Europe) ; « Le logo de ma marque ou de mon assureur n'apparaît pas » (liste fournie ; écrire le nom tel quel : VW, Mercedes… sont reconnus).
- [ ] **Step 2 : Version.** `project.yml` : `MARKETING_VERSION: "2.1"`, `CURRENT_PROJECT_VERSION: "4"`.
- [ ] **Step 3 :** `scripts/test.sh` → `TESTS OK`. Lancer l'app installée sur une **copie** de la base réelle n'est pas nécessaire : la copie de sécurité `SuiviAuto-avant-2.1-<date>` est faite automatiquement (vérifier qu'elle apparaît au premier lancement de la 2.1 via `scripts/install.sh`).
- [ ] **Step 4 : Commit** `docs: guide 2.1 et version 2.1`.
- [ ] **Step 5 : Livraison — demander l'accord de l'utilisateur avant** : `git push`, `scripts/make-dmg.sh`, `gh release create v2.1 dist/SuiviAuto-2.1.dmg --title "SuiviAuto 2.1" --notes "<résumé des nouveautés>"`.

---

## Couverture de la spec

| Spec | Tâches |
|---|---|
| § 0 Lecture commune, bandeau générique | 3, 4, 14 |
| § 1 Carte grise, documents du véhicule | 2, 7, 11, 13, 15, 18 |
| § 2 VIN | 5, 8, 11, 15, 20 (guide) |
| § 3 PV de CT | 9, 16 |
| § 4 Attestation | 10, 11, 17 |
| § 5 Cohérence | 11, 15, 16, 17 |
| § 6 / 6 bis Logos | 6, 19 |
| § 7 Belgique (pays, plaques, CT) | 2, 5, 12, 15 |
| Migration | 1, 2 |
| Livraison | 20 |
