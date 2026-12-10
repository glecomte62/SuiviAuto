# SuiviAuto 2.1 — Détail des factures — plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:subagent-driven-development. TDD à chaque tâche : tests d'abord, les voir échouer, implémenter, `scripts/test.sh` → `TESTS OK`, commit.

**Spec :** `docs/superpowers/specs/2026-12-09-detail-factures-design.md`
**Règles :** branche `feature/v2.1`, pas de push, ne pas toucher à la config git, commits terminés par `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`, textes de test inventés uniquement (jamais de données réelles : noms, adresses, IBAN, plaques, VIN réels).

## Répliques inventées (à mettre dans `SuiviAutoTests/InvoiceFixtures.swift`, réutilisées par toutes les tâches)

Elles reproduisent la forme exacte du texte que produit la lecture (colonnes séparées par 3 espaces, lignes cassées par le scan).

```swift
enum InvoiceFixtures {
    /// Facture d'atelier belge : réparation électronique, montant total sur la ligne au-dessus de « A PAYER ».
    static let atelierReprog = """
    GARAGE DES TESTS SA
    Garage des Tests
    Rue de l'Exemple 12, 7000 Mons
    Tel. 065/00.00.00
    TVA BE 0123.456.789 RPM Mons
    BE00 0000 0000 0000   M. DUPONT Jean
    Rue Fictive 1
    7100 LA LOUVIERE
    FACTURE ATELIER
    26100001
    Date Facture   27/11/2026   N° Client 111.111   N° TVA
    Réceptionnaire   Paul Martin   OR N° 700001   DU 27/11/2026
    Marque   RENAULT   Immatriculation   1ABC234
    Modèle   ESPACE V   N° Chassis   VF1AAAAA012345678
    N° Fabr.   D000001   Km   74086
    Description   Prix Brut Qtes.   %   Montant Code
    Référence
    Unitaire Temps   Rem.   Net HT TVA
    N°Opération
    blocage adblue - reprog pour deblocage
    CTRL FCTIONNEL CALCULATEURS   104,13   0,30   31,24 3
    0311
    0145   ESSAI VEHICULE   95,45   0,30   28,64 3
    3
    1999   REPROG CALCULATEUR   86,78   0,20   17,36
    -0,38
    Participez à nos enquêtes, votre satisfaction est notre priorité.
    Certifiée sincère et véritable à la somme de quatre-vingt-treize euros
    Code/Taux TVA   Montant HT   Montant TVA   TOTAL HT   76,86
    TVA   16,14
    3   21,00   76,86   16,14   93,00 €
    A PAYER
    N° FACT:   26100001   N° CLIENT: 111111
    """
    // Attendu : HT 76,86 ; TVA 16,14 ; TTC 93,00 ; n° facture 26100001 ; OR 700001 ; titre de section
    // « blocage adblue - reprog pour deblocage » ; lignes :
    //   CTRL FCTIONNEL CALCULATEURS 31,24 (mainOeuvre), 0145 ESSAI VEHICULE 28,64 (mainOeuvre),
    //   1999 REPROG CALCULATEUR 17,36 (mainOeuvre) — somme 77,24 ≠ 76,86 : avertissement attendu
    //   (l'arrondi -0,38 est ignoré) ; opérations : diagnostic, adblue ; type : Réparation.

    /// Facture d'atelier belge : batterie, « 60,75 » cassé sur la ligne suivante, taxe Bebat.
    static let atelierBatterie = """
    GARAGE DES TESTS SA
    Garage des Tests
    Rue de l'Exemple 12, 7000 Mons
    Tel. 065/00.00.00
    FACTURE ATELIER
    26100002
    Date Facture   04/12/2026   N° Client 111.111   N° TVA
    Réceptionnaire   Paul Martin   OR N° 700002   DU 04/12/2026
    Marque   RENAULT   Immatriculation   1ABC234
    N° Fabr.   D000001   Km   74383
    Référence   Description   Prix Brut
    Qtes.   %   Montant Code
    N°Opération   Unitaire Temps   Rem.   Net HT TVA
    Batterie 90Ah 900A VRLA
    A1XQ   DEPOSE - REPOSE BATTERIE 12V   86,78   0,70
    60,75
    77 11 574 043   VRLA L5 90AH 900A   448,01   1 25,00   336,01   3
    BEBAT   0,18   1   0,18   3
    Participez à nos enquêtes, votre satisfaction est notre priorité.
    Code/Taux TVA   Montant HT   Montant TVA
    TOTAL HT   396,94
    21,00   396,94   83,36   TVA   83,36
    A PAYER   480,30€
    """
    // Attendu : HT 396,94 ; TVA 83,36 ; TTC 480,30 ; n° 26100002 ; OR 700002 ; titre « Batterie 90Ah 900A VRLA » ;
    // lignes : A1XQ DEPOSE - REPOSE BATTERIE 12V 60,75 (mainOeuvre, PU 86,78, temps 0,70),
    //   77 11 574 043 VRLA L5 90AH 900A 336,01 (piece, PU 448,01, qté 1, remise 25),
    //   BEBAT 0,18 (taxe) — somme 396,94 = HT : pas d'avertissement ; opérations : batterie ; type : Réparation ;
    // garage : nom « Garage des Tests », adresse « Rue de l'Exemple 12, 7000 Mons », tél « 065/00.00.00 ».

    /// Facture française classique (désignation / qté / PU / montant).
    static let francaise = """
    GARAGE DU NORD
    12 rue de la Paix 59000 Lille - Tél. 03 20 00 00 00
    FACTURE N° F2026-0142          Date : 05/03/2026
    Véhicule : Renault Clio AB-123-CD    Kilométrage : 45 230 km
    Désignation   Qté   P.U. HT   Montant HT
    Huile moteur 5W30   4,5   13,80   62,10
    Filtre à huile   1   14,90   14,90
    Main d'oeuvre vidange   0,5   80,00   40,00
    Total HT   117,00
    TVA 20 %   23,40
    Total TTC   140,40 €
    """
    // Attendu : n° F2026-0142 ; HT 117,00 ; TVA 23,40 ; lignes 62,10 piece / 14,90 piece / 40,00 mainOeuvre ;
    // garage « GARAGE DU NORD », adresse « 12 rue de la Paix 59000 Lille », tél « 03 20 00 00 00 » ;
    // opérations vidange, filtres ; type Entretien.
}
```

---

### Task D1 : Opérations, type et titre déduits
**Files :** `SuiviAuto/Logic/MaintenanceOperation.swift`, nouveau `SuiviAuto/Logic/InterventionClassifier.swift`, tests `MaintenanceOperationTests` (existant : ajouter), `InterventionClassifierTests`.
- Ajouter les 10 opérations de la spec §2 **avant** `autre` (labels, symboles SF Symbols existants, mots-clés `fold`). Retirer « parallelisme » de `pneus` (→ `geometrie`). Vérifier que les tests existants passent toujours (ordre d'encodage inchangé pour les anciens codes).
- Attention aux faux positifs : « feu » seul est trop vague (utiliser « feu arriere », « feu avant », « ampoule », « phare », « optique ») ; « calculateur » → diagnostic ; « clim » / « climatisation » / « recharge gaz » ; « embrayage » ; « echappement », « silencieux », « catalyseur », « fap » ; « amortisseur » ; « essuie glace », « balai » ; « adblue », « ad blue » ; « batterie » (mais pas « batterie » dans « témoin de batterie » ? garder simple : « batterie »).
- Les vues qui listent les opérations (grille de cases dans `InterventionFormView`, filtres éventuels) doivent rester lisibles avec 18 opérations : vérifier la mise en page (grille adaptative).
- `InterventionClassifier.kind(for operations:) -> InterventionKind` et `title(operations:sectionTitle:) -> String` selon la spec. Titres : batterie « Remplacement batterie », diagnostic « Diagnostic électronique », climatisation « Entretien climatisation », embrayage « Remplacement embrayage », echappement « Échappement », amortisseurs « Remplacement amortisseurs », geometrie « Géométrie / parallélisme », essuieGlaces « Essuie-glaces », eclairage « Éclairage », adblue « Système AdBlue » ; anciennes opérations : leur `label`. Titre de section : nettoyé (espaces), première lettre en majuscule.
- Commit `feat: nouvelles opérations, type et titre déduits`.

### Task D2 : Modèle (lignes, HT, TVA, numéros)
**Files :** nouveau `SuiviAuto/Models/InvoiceLine.swift`, `Intervention.swift`, `SchemaModels.swift`, `DeletionService` si nécessaire, `BackupService.csv`, tests `ModelV21Tests` (ajouter), `DeletionServiceTests`, CSV.
- `enum InvoiceLineCategory: String, CaseIterable { piece, mainOeuvre, taxe, autre }` (labels « Pièce », « Main-d'œuvre », « Taxe », « Autre »).
- `@Model InvoiceLine` (champs de la spec, valeurs par défaut pour la migration), relation `intervention: Intervention?`; `Intervention.invoiceLines` cascade (inverse), `sortedInvoiceLines`, `invoiceNumber`, `repairOrderNumber`, `amountHTCents`, `vatCents`, et `lineTotals: [InvoiceLineCategory: Int]`.
- Ajouter `InvoiceLine.self` à `SchemaModels.all`. Test : ouvrir la fixture `SuiviAutoTests/Fixtures/v2_0/SuiviAuto.store` (copie temporaire, voir les tests de migration existants) → interventions intactes, `invoiceLines` vides.
- CSV : colonnes ajoutées en fin (N° facture, Montant HT, TVA, Pièces, Main-d'œuvre) ; mettre à jour le test CSV existant.
- Commit `feat: lignes de facture, HT, TVA et numéros dans le modèle`.

### Task D3 : Lecture des lignes, totaux, numéros, en-tête garage
**Files :** nouveaux `SuiviAuto/Logic/InvoiceLineParser.swift`, `SuiviAuto/Logic/InvoiceHeaderParser.swift`, `SuiviAuto/Logic/InvoiceTextParser.swift` (étendre `InvoiceExtraction`), `SuiviAutoTests/InvoiceFixtures.swift`, `InvoiceLineParserTests`, `InvoiceHeaderParserTests`, `InvoiceTextParserTests` (ajouter).
- `struct ParsedInvoiceLine: Equatable { reference, label, quantity, unitPriceCents, discountPercent, amountCents, category }`.
- `InvoiceExtraction` gagne : `lines: [ParsedInvoiceLine]`, `sectionTitle: String?`, `amountHTCents`, `vatCents`, `invoiceNumber`, `repairOrderNumber`, `garage: InvoiceHeader?` (`name`, `address`, `phone`), et `linesWarning: String?` (contrôle de somme). `isEmpty` inchangé dans son esprit (ne pas considérer vide une facture qui n'a que des lignes). Les opérations détectées doivent maintenant aussi tenir compte du titre de section.
- Tests avec les trois répliques : chaque valeur « Attendu » ci-dessus. Plus : facture sans tableau reconnaissable → `lines == []` sans plantage ; référence groupée « 77 11 574 043 » ; ligne « -0,38 » ignorée ; ne pas prendre l'IBAN/numéro de TVA/n° client comme n° de facture ni comme montant.
- `DetectedValuesConvertible` de `InvoiceExtraction` : ajouter N° facture, HT, TVA, Garage, « 3 lignes (pièces 336,19 €, main-d'œuvre 60,75 €) ».
- Si une valeur attendue est impossible à obtenir proprement, le signaler plutôt que d'affaiblir le test.
- Commit `feat: lecture des lignes, totaux, numéros et garage des factures`.

### Task D4 : Import groupé et formulaire
**Files :** `ImportCandidate.swift`, `DocumentImporter.swift`, `Views/Import/DocumentImportView.swift`, `Views/Interventions/InterventionFormView.swift`, `Logic/InterventionDraft.swift` si pertinent, tests `ImportCandidateTests`, `DocumentImporterTests`.
- `ImportCandidate` : lignes, HT, TVA, numéros, titre, `garageChoice: GarageChoice` (`.none`, `.existing(UUID)`, `.create(InvoiceHeader)`), initialisé par `GarageService.match` (passer une liste `GarageRef(id,name)` testable).
- `DocumentImporter` : type déduit (`InterventionClassifier`) au lieu de `.entretien`/`.pneus` ; titre ; lignes `InvoiceLine` créées ; HT/TVA/numéros ; garage existant rattaché, ou créé (un seul garage créé si plusieurs lignes du lot proposent le même nom). Annulation en cas d'échec : supprimer aussi les lignes et garages créés (rappel : pas de `context.rollback()`).
- Tableau d'import : colonne Garage (menu) ; le résumé affiche le titre et « n lignes ».
- Formulaire d'intervention : la lecture d'une facture remplit aussi titre, type (si l'utilisateur n'a rien choisi), lignes, HT/TVA/numéros et garage (existant sélectionné, ou bouton « Créer le garage “…” » dans la bannière) ; section « Détail de la facture » : tableau modifiable (référence, libellé, catégorie, qté, PU, remise, montant), boutons + / −, sous-totaux, avertissement de somme ; champs N° facture, N° OR, HT, TVA.
- Commit `feat: détail des factures dans l'import et le formulaire`.

### Task D5 : Affichage et analyses
**Files :** `InterventionDetailView.swift`, `CarAnalytics.swift` (+ vue résumé qui l'affiche), `CarnetPDFExporter.swift` (une ligne « Pièces / MO » si lignes), tests `CarAnalyticsTests`.
- Détail : section « Détail de la facture » (tableau lecture, sous-totaux par catégorie, HT / TVA / TTC, n° facture / OR) affichée seulement s'il y a des données.
- Analyses : `CarAnalytics` expose dépenses pièces / main-d'œuvre / taxes (factures avec lignes, statut facture) ; affichées dans le résumé de la voiture.
- Commit `feat: détail des factures dans la fiche et les analyses`.
