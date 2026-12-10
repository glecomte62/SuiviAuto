# SuiviAuto 2.1 — Import groupé de documents — plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** importer d'un coup un lot de documents (fichiers ou dossiers), deviner leur type et leur voiture, les valider dans un tableau, puis créer interventions, échéances et documents du véhicule en un seul enregistrement.

**Architecture :** logique pure et testée (`DocumentClassifier`, `CarMatcher`, `ImportFileCollector`, `ImportCandidate`), service `DocumentImporter` (SwiftData), puis une session observable et une feuille `DocumentImportView`. Réutilise `DocumentTextReader`, les lecteurs (factures, PV de CT, attestation, carte grise), `InsuranceDraft`, `RegistrationDraft`, `GarageService.match`, `DocumentStore`.

**Tech Stack :** Swift 5 / SwiftUI / SwiftData, CryptoKit, XCTest. macOS 27.

**Spec :** `docs/superpowers/specs/2026-12-09-import-groupe-design.md`

**Règles du dépôt :** tests `scripts/test.sh` (→ `TESTS OK`) ; build `scripts/build.sh` ; branche `feature/v2.1`, pas de push ; ne pas toucher à la config git ; messages de commit terminés par `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` ; textes inventés uniquement.

---

### Task I1 : Type de document et classifieur

**Files :** Create `SuiviAuto/Logic/DocumentClassifier.swift`, `SuiviAutoTests/DocumentClassifierTests.swift` · Modify `SuiviAuto/Logic/CTReportTextParser.swift` (rendre la liste `networks` interne : `static let networks`)

- [ ] **Step 1 : Tests qui échouent.**

```swift
import XCTest
@testable import SuiviAuto

final class DocumentClassifierTests: XCTestCase {
    func c(_ s: String) -> ImportDocumentType { DocumentClassifier.classify(s) }

    func testRegistration() {
        XCTAssertEqual(c("RÉPUBLIQUE FRANÇAISE   CERTIFICAT D'IMMATRICULATION\nA AB-123-CD   B 15/03/2018\nD.1 RENAULT   D.3 CLIO\nE VF1AAAAA012345678\nP.3 GO"), .registration)
        XCTAssertEqual(c("KONINKRIJK BELGIË - Inschrijvingsbewijs\nA 1-ABC-234\nD.1 VOLKSWAGEN"), .registration)
    }

    func testCTReport() {
        XCTAssertEqual(c("PROCÈS-VERBAL DE CONTRÔLE TECHNIQUE\nAUTOSUR Lille\nRésultat : FAVORABLE\nTotal TTC 79,90 €"), .ctReport)
        XCTAssertEqual(c("AIBV - Certificat de visite\nRésultat : vert\nValable jusqu'au 01/06/2027"), .ctReport)
    }

    func testInsurance() {
        XCTAssertEqual(c("MAIF - Attestation d'assurance automobile\nContrat n° 1234567\nPériode de validité du 01/04/2026 au 31/03/2027"), .insurance)
        XCTAssertEqual(c("Internationaal verzekeringsbewijs\nVerzekeraar : Ethias\nGeldig van 01/01/2026 tot 31/12/2026"), .insurance)
    }

    func testInvoice() {
        XCTAssertEqual(c("GARAGE DU NORD\nFACTURE N° 2026-104 du 05/03/2026\nVidange + filtre à huile\nMain d'oeuvre 45,00\nTotal TTC 189,90 €"), .invoice)
        XCTAssertEqual(c("DEVIS n° 88\nRemplacement courroie de distribution\nNet à payer 650,00 €"), .invoice)
    }

    func testUnknown() {
        XCTAssertEqual(c("Bonjour, voici la photo de la voiture."), .unknown)
        XCTAssertEqual(c(""), .unknown)
    }

    func testCTInvoiceStaysCT() {
        // un PV de CT porte souvent un montant TTC : il reste un PV
        XCTAssertEqual(c("Contrôle technique périodique\nDate du contrôle : 10/02/2024\nRésultat : Défavorable\nFacture TTC 79,90"), .ctReport)
    }

    func testQuoteDetection() {
        XCTAssertTrue(DocumentClassifier.isQuote("DEVIS n° 88\nTotal 650,00"))
        XCTAssertTrue(DocumentClassifier.isQuote("OFFERTE nr 12"))
        XCTAssertFalse(DocumentClassifier.isQuote("FACTURE n° 12\nselon devis 88 accepté"))
    }
}
```

- [ ] **Step 2 :** run → échec de compilation.
- [ ] **Step 3 : Implémenter.**

```swift
import Foundation

/// Type de document deviné à l'import.
enum ImportDocumentType: String, CaseIterable, Identifiable {
    case invoice, ctReport, insurance, registration, unknown
    var id: String { rawValue }
    var label: String {
        switch self {
        case .invoice: "Facture / devis"
        case .ctReport: "PV de contrôle technique"
        case .insurance: "Attestation d'assurance"
        case .registration: "Carte grise"
        case .unknown: "Autre document"
        }
    }
    var symbol: String {
        switch self {
        case .invoice: "doc.text.fill"
        case .ctReport: "checkmark.seal.fill"
        case .insurance: "shield.lefthalf.filled"
        case .registration: "car.side.fill"
        case .unknown: "questionmark.folder.fill"
        }
    }
}

/// Devine le type d'un document à partir de son texte (mots-clés français et néerlandais).
enum DocumentClassifier {
    /// (expression `fold`, poids)
    private static let keywords: [ImportDocumentType: [(String, Int)]] = [
        .registration: [("certificat d immatriculation", 4), ("carte grise", 4), ("inschrijvingsbewijs", 4),
                        ("kentekenbewijs", 4), ("certificat d inscription", 3)],
        .ctReport: [("controle technique", 3), ("proces verbal", 2), ("certificat de visite", 4), ("keuring", 3),
                    ("contre visite", 3), ("date du controle", 3), ("defaillances", 2)],
        .insurance: [("attestation d assurance", 4), ("carte verte", 4), ("certificat international", 3),
                     ("verzekeringsbewijs", 4), ("responsabilite civile", 2), ("assure", 1), ("verzekeraar", 2),
                     ("assureur", 2), ("polis", 1)],
        .invoice: [("facture", 2), ("devis", 2), ("total ttc", 2), ("net a payer", 2), ("factuur", 2), ("offerte", 2),
                   ("main d oeuvre", 2), ("montant ht", 1), ("tva", 1)],
    ]
    /// Départage à score égal : le document le plus spécifique d'abord.
    private static let priority: [ImportDocumentType] = [.registration, .ctReport, .insurance, .invoice]
    private static let minimumScore = 2

    static func classify(_ text: String) -> ImportDocumentType {
        let folded = " " + MaintenanceOperation.fold(text) + " "
        var scores: [ImportDocumentType: Int] = [:]
        for (type, words) in keywords {
            scores[type] = words.reduce(0) { $0 + (folded.contains(" \($1.0) ") ? $1.1 : 0) }
        }
        // Au moins 4 rubriques (A, B, D.1, E…) : carte grise quasi certaine.
        if RegistrationTextParser.rubrics(in: text).count >= 4 { scores[.registration, default: 0] += 4 }
        if CTReportTextParser.networks.contains(where: { folded.contains(" \($0) ") }) { scores[.ctReport, default: 0] += 2 }
        let best = priority.max { a, b in
            let (sa, sb) = (scores[a] ?? 0, scores[b] ?? 0)
            return sa != sb ? sa < sb : priority.firstIndex(of: a)! > priority.firstIndex(of: b)!
        }
        guard let best, (scores[best] ?? 0) >= minimumScore else { return .unknown }
        return best
    }

    /// Devis (et non facture) : le mot « devis » / « offerte » apparaît en tête (5 premières lignes non vides)
    /// et aucun « facture » / « factuur » ne s'y trouve.
    static func isQuote(_ text: String) -> Bool {
        let head = text.components(separatedBy: .newlines)
            .map(MaintenanceOperation.fold).filter { !$0.isEmpty }.prefix(5)
            .joined(separator: " ")
        let padded = " " + head + " "
        let quote = padded.contains(" devis ") || padded.contains(" offerte ")
        let invoice = padded.contains(" facture ") || padded.contains(" factuur ")
        return quote && !invoice
    }
}
```

Dans `CTReportTextParser`, remplacer `private static let networks` par `static let networks`.

> Les mots `fold` sont sans accents, en minuscules, la ponctuation remplacée par des espaces (« d'assurance » → « d assurance »). Si un test échoue, ajuster les poids/mots sans affaiblir les tests et le signaler.

- [ ] **Step 4 :** run → PASS ; `scripts/test.sh` → `TESTS OK`.
- [ ] **Step 5 : Commit** `feat: classement automatique des documents importés`.

---

### Task I2 : Voiture, fichiers, empreintes

**Files :** Create `SuiviAuto/Logic/CarMatcher.swift`, `SuiviAuto/Services/ImportFileCollector.swift`, `SuiviAuto/Services/FileFingerprint.swift`, `SuiviAutoTests/ImportHelpersTests.swift`

- [ ] **Step 1 : Tests qui échouent.**

```swift
import XCTest
@testable import SuiviAuto

final class ImportHelpersTests: XCTestCase {
    var dir: URL!
    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    let clio = CarRef(id: UUID(), plate: "AB-123-CD", vin: "VF1AAAAA012345678")
    let golf = CarRef(id: UUID(), plate: "1-ABC-234", vin: "")

    func testMatchByPlateThenVIN() {
        XCTAssertEqual(CarMatcher.match(plates: ["ab 123 cd"], vin: nil, cars: [clio, golf]), clio.id)
        XCTAssertEqual(CarMatcher.match(plates: [], vin: "VF1AAAAAO12345678", cars: [clio, golf]), clio.id) // O lu pour 0
        XCTAssertEqual(CarMatcher.match(plates: ["EF-456-GH", "1-ABC-234"], vin: nil, cars: [clio, golf]), golf.id)
        XCTAssertNil(CarMatcher.match(plates: ["EF-456-GH"], vin: nil, cars: [clio, golf]))
    }

    func touch(_ path: String) throws -> URL {
        let url = dir.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(path.utf8).write(to: url)
        return url
    }

    func testCollectRecursesFiltersAndSorts() throws {
        let a = try touch("b.pdf"), b = try touch("sous/a.JPG")
        _ = try touch("notes.docx"); _ = try touch(".cache.pdf"); _ = try touch("sous/.DS_Store")
        let result = ImportFileCollector.collect([dir])
        XCTAssertEqual(result.files.map(\.lastPathComponent), [a, b].map(\.lastPathComponent).sorted())
        XCTAssertEqual(result.skipped, 1)   // notes.docx (les fichiers cachés ne comptent pas)
        XCTAssertFalse(result.truncated)
    }

    func testCollectLimit() throws {
        for i in 0..<5 { _ = try touch("f\(i).pdf") }
        let result = ImportFileCollector.collect([dir], limit: 3)
        XCTAssertEqual(result.files.count, 3)
        XCTAssertTrue(result.truncated)
    }

    func testFingerprint() throws {
        let a = try touch("a.pdf"), b = try touch("b.pdf")
        try Data("même".utf8).write(to: a); try Data("même".utf8).write(to: b)
        XCTAssertEqual(try FileFingerprint.sha256(of: a), try FileFingerprint.sha256(of: b))
        try Data("autre".utf8).write(to: b)
        XCTAssertNotEqual(try FileFingerprint.sha256(of: a), try FileFingerprint.sha256(of: b))
    }
}
```

- [ ] **Step 2 :** run → échec de compilation.
- [ ] **Step 3 : Implémenter.**

`CarMatcher.swift` :

```swift
import Foundation

/// Identité minimale d'une voiture pour l'import (indépendante de SwiftData, testable).
struct CarRef: Equatable, Identifiable {
    let id: UUID
    let plate: String
    let vin: String
}

enum CarMatcher {
    /// Voiture dont la plaque (dans l'ordre des plaques trouvées) ou le VIN correspond ; nil sinon.
    static func match(plates: [String], vin: String?, cars: [CarRef]) -> UUID? {
        for plate in plates {
            let key = Plate.key(plate)
            if let car = cars.first(where: { !Plate.key($0.plate).isEmpty && Plate.key($0.plate) == key }) { return car.id }
        }
        if let vin, let wanted = VIN.corrected(vin) {
            if let car = cars.first(where: { (VIN.corrected($0.vin) ?? Plate.key($0.vin)) == wanted }) { return car.id }
        }
        return nil
    }
}
```

`ImportFileCollector.swift` :

```swift
import Foundation

/// Liste les fichiers à importer : fichiers donnés et contenu des dossiers (récursif), formats acceptés seulement.
enum ImportFileCollector {
    struct Result: Equatable {
        var files: [URL]
        /// Fichiers visibles d'un format non pris en charge.
        var skipped: Int
        /// Vrai si la limite a été atteinte.
        var truncated: Bool
    }

    static let defaultLimit = 200

    static func collect(_ urls: [URL], limit: Int = defaultLimit) -> Result {
        let fm = FileManager.default
        var found: [URL] = []
        var skipped = 0
        func consider(_ url: URL) {
            guard !url.lastPathComponent.hasPrefix(".") else { return }
            if DocumentStore.allowedExtensions[url.pathExtension.lowercased()] != nil { found.append(url) } else { skipped += 1 }
        }
        for url in urls {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }
            guard isDir.boolValue else { consider(url); continue }
            let items = fm.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey],
                                      options: [.skipsHiddenFiles, .skipsPackageDescendants])
            while let item = items?.nextObject() as? URL {
                if (try? item.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true { consider(item) }
            }
        }
        let sorted = found.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        return Result(files: Array(sorted.prefix(limit)), skipped: skipped, truncated: sorted.count > limit)
    }
}
```

`FileFingerprint.swift` :

```swift
import CryptoKit
import Foundation

enum FileFingerprint {
    /// Empreinte SHA-256 du contenu (hexadécimal), lue par blocs.
    static func sha256(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty { hasher.update(data: chunk) }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
```

- [ ] **Step 4 :** run → PASS.
- [ ] **Step 5 : Commit** `feat: voiture, fichiers et empreintes pour l'import`.

---

### Task I3 : Ligne d'import (`ImportCandidate`)

**Files :** Create `SuiviAuto/Logic/ImportCandidate.swift`, `SuiviAutoTests/ImportCandidateTests.swift`

- [ ] **Step 1 : Tests qui échouent.**

```swift
import XCTest
@testable import SuiviAuto

final class ImportCandidateTests: XCTestCase {
    let clio = CarRef(id: UUID(), plate: "AB-123-CD", vin: "")
    let url = URL(fileURLWithPath: "/tmp/doc.pdf")
    func make(_ text: String, defaultCar: UUID? = nil, duplicate: Bool = false) -> ImportCandidate {
        ImportCandidate.make(url: url, text: text, fingerprint: "h", isDuplicate: duplicate, cars: [clio],
                             defaultCar: defaultCar, calendar: T.calendar, now: T.date("2026-12-09"))
    }

    func testInvoiceRow() {
        let c = make("GARAGE\nFACTURE du 05/03/2026\nVéhicule AB-123-CD\nVidange + filtre a huile\nKilometrage : 45 230 km\nTotal TTC 189,90 EUR")
        XCTAssertEqual(c.type, .invoice)
        XCTAssertEqual(c.carID, clio.id)
        XCTAssertEqual(c.date, T.date("2026-03-05"))
        XCTAssertEqual(c.mileage, 45_230)
        XCTAssertEqual(c.amountCents, 18_990)
        XCTAssertEqual(c.operations, [.vidange, .filtres])
        XCTAssertFalse(c.isQuote)
        XCTAssertTrue(c.isSelected)
        XCTAssertEqual(c.problems, [])
    }

    func testMissingCarAndMileageBlock() {
        let c = make("FACTURE du 05/03/2026\nTotal TTC 189,90 EUR")
        XCTAssertNil(c.carID)
        XCTAssertEqual(c.problems, ["Voiture à choisir", "Kilométrage à saisir"])
        XCTAssertEqual(make("FACTURE du 05/03/2026\nKm 1 000\nTotal TTC 1,00", defaultCar: clio.id).problems, [])
    }

    func testCTRowNeedsResult() {
        var c = make("Contrôle technique\nDate du contrôle : 10/02/2024\nKilométrage : 60 123 km", defaultCar: clio.id)
        XCTAssertEqual(c.type, .ctReport)
        XCTAssertEqual(c.problems, ["Résultat du CT à choisir"])
        c.ctResult = .favorable
        XCTAssertEqual(c.problems, [])
    }

    func testInsuranceUsesEndDate() {
        let c = make("Attestation d'assurance\nMAIF\nPériode de validité du 01/04/2026 au 31/03/2027", defaultCar: clio.id)
        XCTAssertEqual(c.type, .insurance)
        XCTAssertEqual(c.date, T.date("2027-03-31"))
        XCTAssertEqual(c.insurance?.insurer, "MAIF")
        XCTAssertEqual(c.problems, [])
    }

    func testChangingTypeKeepsReadValues() {
        var c = make("Attestation d'assurance\nMAIF\nPériode de validité du 01/04/2026 au 31/03/2027", defaultCar: clio.id)
        c.type = .unknown
        XCTAssertEqual(c.problems, [])
        c.type = .invoice
        XCTAssertEqual(c.problems, ["Kilométrage à saisir"])
    }

    func testDuplicateAndUnreadableAreUnchecked() {
        XCTAssertFalse(make("FACTURE du 05/03/2026", defaultCar: clio.id, duplicate: true).isSelected)
        XCTAssertTrue(make("FACTURE du 05/03/2026", defaultCar: clio.id, duplicate: true).warnings.contains("Déjà importé"))
        let unreadable = ImportCandidate.unreadable(url: url, fingerprint: nil, defaultCar: clio.id)
        XCTAssertEqual(unreadable.type, .unknown)
        XCTAssertFalse(unreadable.isSelected)
        XCTAssertEqual(unreadable.warnings, ["Illisible"])
        XCTAssertFalse(make("Bonjour", defaultCar: clio.id).isSelected) // inconnu : décoché
    }

    func testOtherCarWarning() {
        let c = make("FACTURE du 05/03/2026\nVéhicule EF-456-GH\nKm 1 000", defaultCar: clio.id)
        XCTAssertEqual(c.carID, clio.id)   // voiture par défaut
        XCTAssertTrue(c.warnings.contains("Plaque lue : EF-456-GH"))
    }
}
```

- [ ] **Step 2 :** run → échec.
- [ ] **Step 3 : Implémenter.**

```swift
import Foundation

/// Une ligne du tableau d'import : ce qui a été lu, modifiable avant l'import.
struct ImportCandidate: Identifiable, Equatable {
    let id = UUID()
    let fileURL: URL
    let fingerprint: String?
    var type: ImportDocumentType
    var carID: UUID?
    var isSelected: Bool
    /// Facture : date ; PV : date du contrôle ; attestation : fin de validité.
    var date: Date?
    var mileage: Int?
    var amountCents: Int?
    var operations: [MaintenanceOperation] = []
    var isQuote = false
    var ctResult: CTResult?
    var ctValidUntil: Date?
    var center: String?
    var insurance: InsuranceExtraction?
    var registration: RegistrationExtraction?
    /// Alertes informatives (non bloquantes).
    var warnings: [String] = []

    var fileName: String { fileURL.lastPathComponent }

    /// Alertes bloquantes : la ligne ne peut pas être importée tant qu'il en reste.
    var problems: [String] {
        var p: [String] = []
        if carID == nil { p.append("Voiture à choisir") }
        switch type {
        case .invoice:
            if mileage == nil { p.append("Kilométrage à saisir") }
        case .ctReport:
            if mileage == nil { p.append("Kilométrage à saisir") }
            if ctResult == nil { p.append("Résultat du CT à choisir") }
        case .insurance:
            if date == nil { p.append("Date de fin à saisir") }
        case .registration, .unknown:
            break
        }
        return p
    }

    var isImportable: Bool { isSelected && problems.isEmpty }

    static func make(url: URL, text: String, fingerprint: String?, isDuplicate: Bool, cars: [CarRef],
                     defaultCar: UUID?, calendar: Calendar = .current, now: Date = .now) -> ImportCandidate {
        let type = DocumentClassifier.classify(text)
        var c = ImportCandidate(fileURL: url, fingerprint: fingerprint, type: type, carID: nil, isSelected: type != .unknown)
        var plates = Plate.detect(in: text).map(\.plate)
        var vin = VIN.find(in: text)

        // Toujours lire facture et PV (les valeurs restent si l'on change le type dans le tableau).
        let invoice = InvoiceTextParser.parse(text, calendar: calendar, now: now)
        c.date = invoice.date; c.mileage = invoice.mileage; c.amountCents = invoice.amountCents
        c.operations = invoice.operations
        c.isQuote = DocumentClassifier.isQuote(text)
        switch type {
        case .ctReport:
            let ct = CTReportTextParser.parse(text, calendar: calendar, now: now)
            c.date = ct.invoice.date ?? c.date; c.mileage = ct.invoice.mileage ?? c.mileage
            c.amountCents = ct.invoice.amountCents ?? c.amountCents
            c.operations = []
            c.ctResult = ct.result; c.ctValidUntil = ct.validUntil; c.center = ct.center
        case .insurance:
            let ins = InsuranceTextParser.parse(text, calendar: calendar, now: now)
            c.insurance = ins
            c.date = ins.endDate; c.mileage = nil; c.amountCents = nil; c.operations = []
        case .registration:
            let reg = RegistrationTextParser.parse(text, calendar: calendar)
            c.registration = reg
            if let p = reg.plate { plates.insert(p, at: 0) }
            vin = reg.vin ?? vin
            c.date = reg.firstRegistration; c.mileage = nil; c.amountCents = nil; c.operations = []
        case .invoice, .unknown:
            break
        }

        if let matched = CarMatcher.match(plates: plates, vin: vin, cars: cars) {
            c.carID = matched
        } else {
            c.carID = defaultCar
            if let p = plates.first { c.warnings.append("Plaque lue : \(p)") }
        }
        if isDuplicate { c.isSelected = false; c.warnings.append("Déjà importé") }
        return c
    }

    /// Fichier qui n'a pas pu être lu : proposé comme document du véhicule, décoché.
    static func unreadable(url: URL, fingerprint: String?, defaultCar: UUID?) -> ImportCandidate {
        ImportCandidate(fileURL: url, fingerprint: fingerprint, type: .unknown, carID: defaultCar, isSelected: false,
                        warnings: ["Illisible"])
    }
}
```

> `ImportCandidate(fileURL:fingerprint:type:carID:isSelected:…)` est l'initialiseur membre à membre : `id` a une valeur par défaut et n'y figure pas. Si le compilateur refuse l'ordre des arguments, utiliser l'ordre des propriétés.
> Le test `testInvoiceRow` suppose que « Vidange + filtre a huile » donne `[.vidange, .filtres]` : vérifier avec `MaintenanceOperation.detect` et adapter l'attendu à ce que donne réellement ce détecteur (déjà testé ailleurs), sans changer le détecteur.

- [ ] **Step 4 :** run → PASS.
- [ ] **Step 5 : Commit** `feat: lignes du tableau d'import`.

---

### Task I4 : `DocumentImporter` (création en un seul enregistrement)

**Files :** Create `SuiviAuto/Services/DocumentImporter.swift`, `SuiviAutoTests/DocumentImporterTests.swift`

- [ ] **Step 1 : Tests qui échouent** (base en mémoire, `DocumentStore` dans un dossier temporaire, voir `DeletionServiceTests` pour le modèle). Cas :
  1. Facture (vidange) → 1 intervention `.entretien`, statut `.facture`, date/km/montant, opérations, `ruleKey` = règle vidange (la voiture a les règles par défaut via `addDefaultRules`), 1 document joint dont le fichier existe dans le store.
  2. Devis (`isQuote = true`) → statut `.devis`.
  3. Facture avec seule opération `.pneus` → kind `.pneus`.
  4. PV de CT → kind `.controleTechnique`, `ctResult`, `ctValidUntil` ; centre « Garage du Nord » existant → `garageRef` lié ; centre inconnu → notes « Centre : Dekra Arras ».
  5. Attestation avec une échéance existante « Assurance » → **mise à jour** (date de fin, annuelle, `insurer`, note du contrat), aucune nouvelle échéance, document joint à l'échéance existante. Sans échéance existante → création « Assurance – MAIF ».
  6. Carte grise → document du véhicule `label == "Carte grise"` ; marque vide complétée, plaque déjà remplie conservée.
  7. Inconnu → document du véhicule `label == ""`.
  8. Lignes non importables (décochées ou avec `problems`) ignorées.
  9. Atomicité : si l'enregistrement échoue (injecter un `save` qui lève : paramètre `save: (ModelContext) throws -> Void = { try $0.save() }`), aucun objet ne reste (`rollback`) et les fichiers copiés sont supprimés du store.
  10. `ImportSummary.text` : « 3 documents importés : 2 interventions, 1 document du véhicule ».

- [ ] **Step 2 :** run → échec.
- [ ] **Step 3 : Implémenter.**

```swift
import Foundation
import SwiftData

struct ImportSummary: Equatable {
    var interventions = 0
    var deadlinesCreated = 0
    var deadlinesUpdated = 0
    var vehicleDocuments = 0
    var total: Int { interventions + deadlinesCreated + deadlinesUpdated + vehicleDocuments }

    var text: String {
        var parts: [String] = []
        func add(_ n: Int, _ one: String, _ many: String) { if n > 0 { parts.append("\(n) \(n > 1 ? many : one)") } }
        add(interventions, "intervention", "interventions")
        add(deadlinesCreated, "échéance créée", "échéances créées")
        add(deadlinesUpdated, "échéance mise à jour", "échéances mises à jour")
        add(vehicleDocuments, "document du véhicule", "documents du véhicule")
        let head = "\(total) document\(total > 1 ? "s" : "") importé\(total > 1 ? "s" : "")"
        return parts.isEmpty ? head : head + " : " + parts.joined(separator: ", ")
    }
}

/// Crée interventions, échéances et documents à partir des lignes validées, en un seul enregistrement.
enum DocumentImporter {
    static func importCandidates(_ candidates: [ImportCandidate], cars: [Car], garages: [Garage],
                                 in context: ModelContext, store: DocumentStore = .shared,
                                 save: (ModelContext) throws -> Void = { try $0.save() }) throws -> ImportSummary {
        var summary = ImportSummary()
        var copied: [String] = []
        do {
            for c in candidates where c.isImportable {
                guard let car = cars.first(where: { $0.uuid == c.carID }) else { continue }
                let doc = try store.importFile(at: c.fileURL)
                copied.append(doc.fileName)
                context.insert(doc)
                switch c.type {
                case .invoice:
                    let i = makeIntervention(c, car: car, kind: c.operations == [.pneus] ? .pneus : .entretien, in: context)
                    i.status = c.isQuote ? .devis : .facture
                    i.operations = c.operations
                    if let op = c.operations.first {
                        let key = InterventionDraft.ruleKey(afterChecking: op, current: "", available: Set(car.rules.map(\.key)))
                        i.ruleKey = key.isEmpty ? nil : key
                    }
                    doc.intervention = i
                    summary.interventions += 1
                case .ctReport:
                    let i = makeIntervention(c, car: car, kind: .controleTechnique, in: context)
                    i.ctResult = c.ctResult
                    i.ctValidUntil = c.ctValidUntil
                    if let center = c.center {
                        if let g = GarageService.match(name: center, among: garages) {
                            i.garageRef = g; i.garageTextMigrated = true
                        } else {
                            i.notes = "Centre : \(center)"
                        }
                    }
                    doc.intervention = i
                    summary.interventions += 1
                case .insurance:
                    let ins = c.insurance ?? InsuranceExtraction()
                    var extraction = ins
                    extraction.endDate = c.date ?? ins.endDate
                    if let existing = existingInsurance(of: car, insurer: ins.insurer) {
                        let f = InsuranceDraft.apply(extraction, to: .init(label: existing.label, mode: existing.mode,
                                                                           dueDate: existing.dueDate, repeatsYearly: existing.repeatsYearly,
                                                                           notes: existing.notes, insurer: existing.insurer))
                        apply(f, to: existing)
                        doc.deadline = existing
                        summary.deadlinesUpdated += 1
                    } else {
                        let f = InsuranceDraft.apply(extraction, to: .init(label: "", mode: .date, dueDate: c.date ?? .now,
                                                                           repeatsYearly: true, notes: "", insurer: ""))
                        let d = Deadline(label: f.label, dueDate: f.dueDate, repeatsYearly: f.repeatsYearly)
                        context.insert(d)
                        d.car = car
                        apply(f, to: d)
                        doc.deadline = d
                        summary.deadlinesCreated += 1
                    }
                case .registration:
                    doc.car = car
                    doc.label = "Carte grise"
                    if let reg = c.registration { fillEmptyFields(of: car, from: reg) }
                    summary.vehicleDocuments += 1
                case .unknown:
                    doc.car = car
                    summary.vehicleDocuments += 1
                }
            }
            try save(context)
        } catch {
            context.rollback()
            copied.forEach(store.delete(fileName:))
            throw error
        }
        return summary
    }

    private static func makeIntervention(_ c: ImportCandidate, car: Car, kind: InterventionKind,
                                         in context: ModelContext) -> Intervention {
        let i = Intervention(date: c.date ?? .now, mileage: c.mileage ?? 0, kind: kind)
        context.insert(i)
        i.car = car
        i.amountCents = c.amountCents
        i.garageTextMigrated = true
        return i
    }

    /// Échéance d'assurance existante : même assureur, sinon libellé commençant par « Assurance ».
    static func existingInsurance(of car: Car, insurer: String?) -> Deadline? {
        if let insurer, let key = Optional(LogoCatalog.key(insurer)), !key.isEmpty,
           let same = car.deadlines.first(where: { LogoCatalog.key($0.insurer) == key }) { return same }
        return car.deadlines.first { MaintenanceOperation.fold($0.label).hasPrefix("assurance") }
    }

    private static func apply(_ f: InsuranceDraft.Fields, to d: Deadline) {
        d.label = f.label; d.mode = f.mode; d.dueDate = f.dueDate; d.repeatsYearly = f.repeatsYearly
        d.notes = f.notes; d.insurer = f.insurer
        if f.mode == .date { d.targetMileage = nil; d.intervalKm = nil }
    }

    /// Complète seulement les champs vides (jamais le nom, la date ni le carburant d'une fiche existante).
    private static func fillEmptyFields(of car: Car, from reg: RegistrationExtraction) {
        let fields = RegistrationDraft.apply(reg, to: .init(name: car.name, brand: car.brand, modelName: car.modelName,
                                                            plate: car.plate, vin: car.vin,
                                                            firstRegistrationDate: car.firstRegistrationDate,
                                                            firstRegistrationIsDefault: false, fuel: car.fuel,
                                                            fuelIsDefault: false, country: car.country),
                                             replaceFilled: false)
        car.brand = fields.brand; car.modelName = fields.modelName
        car.plate = fields.plate.uppercased(); car.vin = fields.vin.uppercased()
    }
}
```

> Ne pas changer le pays de la voiture à l'import (pas de choix de région possible ici).

- [ ] **Step 4 :** run → PASS ; `scripts/test.sh` → `TESTS OK`.
- [ ] **Step 5 : Commit** `feat: création des éléments importés en un seul enregistrement`.

---

### Task I5 : Session, feuille d'import et points d'entrée

**Files :** Create `SuiviAuto/Views/Import/DocumentImportSession.swift`, `SuiviAuto/Views/Import/DocumentImportView.swift`, `SuiviAutoTests/DocumentImportSessionTests.swift` · Modify `SuiviAuto/AppState.swift`, `SuiviAuto/SuiviAutoApp.swift`, `SuiviAuto/Views/ContentView.swift`

- [ ] **Step 1 : Session** (`@MainActor @Observable final class DocumentImportSession`) :
  - état : `candidates: [ImportCandidate]`, `total: Int`, `processed: Int`, `isReading: Bool`, `collectMessage: String?` (ex. « 3 fichiers ignorés (format non pris en charge). Seuls les 200 premiers fichiers sont proposés. »).
  - `start(urls: [URL], cars: [CarRef], defaultCar: UUID?, knownFingerprints: Set<String>, read: @escaping (URL) async throws -> String = { try await DocumentTextReader.read(fileAt: $0) { _ in true } })` : collecte (`ImportFileCollector`), puis pour chaque fichier, **dans l'ordre**, empreinte (`FileFingerprint`, hors du fil principal) → doublon si dans `knownFingerprints` ou déjà vue dans le lot → lecture → `ImportCandidate.make` (ou `.unreadable` en cas d'erreur) ajoutée à `candidates` au fur et à mesure ; `processed += 1`. Accès aux fichiers choisis via `startAccessingSecurityScopedResource` sur les URL racines pendant toute la lecture.
  - `stop()` : annule la tâche ; les lignes déjà lues restent.
  - `importableCount`, `blockedCount` (cochées avec `problems`).
  - Tests (`DocumentImportSessionTests`, `@MainActor`) avec un `read` injecté : 3 fichiers temporaires (deux identiques) → 3 lignes dans l'ordre des noms, la 2ᵉ identique marquée « Déjà importé » ; un `read` qui lève → ligne « Illisible » ; `stop()` pendant la lecture garde les lignes déjà lues.

- [ ] **Step 2 : Feuille `DocumentImportView`** (≈ 1100 × 680, redimensionnable) :
  - En-tête : titre « Importer des documents », pendant la lecture `ProgressView(value: processed, total: total)` + « Lecture 12 / 40 » + bouton « Arrêter » ; `collectMessage` en dessous.
  - `Table(session.candidates)` avec colonnes : case (`Toggle` lié à `isSelected`), miniature (réutiliser `DocumentThumbnail` de `Views/Interventions/DocumentThumbnail.swift` si son API le permet, sinon icône du type ; double-clic → `NSWorkspace.shared.open(fileURL)`), Fichier, Type (`Picker` sur `ImportDocumentType.allCases` avec `label`), Voiture (`Picker` « À choisir » + voitures, avec `CarAvatar` taille 18 si possible), Date (`DatePicker` compact, optionnel : bouton « + date » si nil), Km (`TextField` via `NumberInput.parseInt`), Montant (`TextField` via `Money.parse` / `Money.editString`), Résumé (opérations, ou `Picker` du résultat de CT si nil, ou assureur, ou champs de carte grise), Alertes (problèmes en rouge, avertissements en orange).
  - Pied : « 12 à importer · 2 à compléter », boutons « Tout cocher / Tout décocher », « Annuler » (`.cancelAction`), « Importer » (`.defaultAction`, désactivé si `importableCount == 0` ou lecture en cours).
  - Importer : `DocumentImporter.importCandidates(session.candidates, cars:garages:in:)` ; succès → alerte avec `summary.text` puis fermeture ; échec → message d'erreur, la feuille reste ouverte.
  - Empreintes connues : à l'ouverture, calculer en tâche de fond `FileFingerprint.sha256` des fichiers de tous les `StoredDocument` existants (`DocumentStore.shared.url(for:)`, fichiers manquants ignorés) avant de lancer `start`.
  - Fermeture pendant la lecture : `stop()`.

- [ ] **Step 3 : Points d'entrée.**
  - `AppState` : `var importURLs: [URL]? = nil` ; `isPresentingSheet` inclut `importURLs != nil`.
  - `SuiviAutoApp`, dans `CommandGroup(replacing: .importExport)`, en tête : `Button("Importer des documents…") { … }.keyboardShortcut("i", modifiers: [.command, .shift]).disabled(appState.isPresentingSheet)` qui ouvre un `NSOpenPanel` (`canChooseFiles`, `canChooseDirectories`, `allowsMultipleSelection`, types PDF/JPEG/PNG/HEIC + dossiers, message « Choisissez des documents ou un dossier ») puis `appState.importURLs = panel.urls`. Puis `Divider()` avant les entrées de sauvegarde existantes.
  - `ContentView` : bouton de barre d'outils `Label("Importer des documents", systemImage: "square.and.arrow.down.on.square")` (même action, via une fonction partagée, par ex. `DocumentImportPanel.choose(appState:)` dans `DocumentImportView.swift`) ; `.dropDestination(for: URL.self)` sur la vue racine du `NavigationSplitView` → `appState.importURLs = urls` (si aucune feuille n'est ouverte) ; `.sheet(item:)` ou `.sheet(isPresented:)` qui présente `DocumentImportView(urls:defaultCar: selectedCar?.uuid)` et remet `importURLs = nil` à la fermeture.
  - Ne pas interférer avec les zones de dépôt existantes (photo de voiture, pièces jointes, documents du véhicule) : ce sont des feuilles ou des vues plus profondes, qui gardent la priorité.

- [ ] **Step 4 :** `scripts/test.sh` → `TESTS OK` ; `scripts/build.sh` sans nouvel avertissement. Vérifications manuelles à lister (glisser un dossier mixte, doublon, plaque inconnue, modification d'une ligne, import, résumé, annulation).
- [ ] **Step 5 : Commit** `feat: import groupé de documents`.

---

## Couverture de la spec
| Spec | Tâches |
|---|---|
| Entrées (menu, barre d'outils, dépôt, dossiers, limite) | I2, I5 |
| Lecture, classement, voiture, doublons | I1, I2, I3, I5 |
| Tableau et règles d'importabilité | I3, I5 |
| Import par type, atomicité, résumé | I4, I5 |
