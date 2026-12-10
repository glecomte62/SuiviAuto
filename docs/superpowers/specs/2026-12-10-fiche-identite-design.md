# Fiche d'identité de la voiture — conception (2.2)

Demande : « dans l'interface Mac, plein d'infos au premier coup d'œil : logo marque, assurance, n° de châssis… ».
Choix validés avec maquettes (2026-12-10) : la fiche va dans le **résumé de la voiture** (colonne de droite quand aucune
intervention n'est sélectionnée), **logos de la marque et de l'assureur en grand**, style coloré en relief.

L'app iPhone (SideStore) est mise de côté : elle aura sa propre conception.

## 1. Ce que voit l'utilisateur

Dans `CarSummaryView`, la carte d'en-tête actuelle (petit logo, nom, « marque · modèle · plaque ») est remplacée par
`CarIdentityCard`, sous la photo. Le reste du résumé ne change pas (tuiles km et dépenses, pièces et main-d'œuvre,
échéances).

La carte, fond dégradé clair en relief, bande verticale de 6 pt à gauche à la couleur de la voiture :

1. **En-tête** : médaillon du **logo de la marque** (84 pt, cercle arrondi en relief, logo 66 pt), nom de la voiture
   (`title.bold`), « marque modèle » en secondaire.
2. **Plaque dessinée** (`LicensePlateView`) :
   - France : bande bleue à gauche avec ★ et « F », caractères noirs, bordure noire ;
   - Belgique : bande bleue avec « B », caractères et bordure rouges ;
   - plaque vide : rien n'est affiché.
3. **Identité** (grille libellé / valeur, libellés alignés à droite) :
   - **N° de châssis** : VIN en police à chasse fixe, sélectionnable, bouton **Copier** (presse-papiers) ;
   - **1re immat.** : date + âge en gras (« 7 ans », « 1 an », « moins d'un an ») ;
   - **Carburant** ;
   - **Pays** : seulement pour la Belgique, « Belgique · Wallonie » ;
   - **Km estimé** (si une estimation existe).
4. **À surveiller** (séparateur au-dessus) :
   - **Assurance** : encadré bleuté en relief, **logo de l'assureur 64 pt** (carré arrondi blanc, logo 52 pt), libellé
     « ASSURANCE », nom de l'assureur, « jusqu'au <date> », pastille d'état à droite. Sans assurance enregistrée :
     encadré gris « Aucune assurance enregistrée » (pas de pastille) ;
   - **Contrôle technique** : « Prochain avant le <date> », pastille ;
   - **Entretien le plus proche** : libellé de la règle et sa date ou son km restant, pastille.
5. **Pratique** (séparateur au-dessus) :
   - **Garage habituel** : nom (bouton lien → sélectionne le garage dans la barre latérale), « Garage habituel ·
     N interventions », bouton **Appeler** si le garage a un téléphone ;
   - **Carte grise** : « Dans les documents du véhicule », bouton **Ouvrir** (application par défaut).

**Logo inconnu** (marque ou assureur absent des catalogues, ou catalogue sans fichier) : le médaillon affiche les
**initiales** (une ou deux lettres majuscules du nom, ex. « Mutuelle Imaginaire » → « MI », « Dacia » → « D ») sur
fond de la couleur de la voiture pour la marque, bleu pour l'assureur. Marque vide : médaillon avec un pictogramme
voiture.

**Lignes masquées quand l'info manque** : VIN, km estimé, entretien (aucune règle), garage habituel (aucune facture
avec garage), carte grise (aucun document « Carte grise »). L'assurance reste toujours visible (encadré gris).

### Pastilles

Couleurs et seuils de `DueStatus` (vert / orange / rouge : 60 jours, 1 000 km), en dégradé avec ombre comme
`StatusBadge`. Texte :
- à jour : « ✓ » + durée restante arrondie (« 4 mois », « 3 sem. », « 12 j ») ou « ✓ 2 100 km » pour une règle au km ;
- bientôt : « dans 15 j » ou « 800 km » ;
- dépassé : « dépassé ».

Règle de choix : km restants s'ils sont connus **et** ≤ 1 000 km (c'est le km qui rend l'échéance proche), sinon la
date (qui est déjà la plus proche entre la date limite et la date estimée par le km), sinon les km restants. Échéance
le jour même : « aujourd'hui ».

## 2. Architecture

### Logique pure — `SuiviAuto/Logic/CarIdentity.swift`

```swift
struct CarIdentity {
    struct Watched: Equatable { let label: String; let dueDate: Date?; let remainingKm: Int?; let status: DueStatus }
    struct Insurance: Equatable { let insurer: String; let logoAsset: String?; let watched: Watched }
    struct UsualGarage { let garage: Garage; let invoiceCount: Int }
    let ageYears: Int?               // nil si 1re immat. dans le futur
    let estimatedKm: Int?
    let insurance: Insurance?
    let technicalInspection: Watched?
    let nextMaintenance: Watched?
    let usualGarage: UsualGarage?
    let registrationDocument: StoredDocument?

    static func make(for car: Car, now: Date = .now, calendar: Calendar = .current) -> CarIdentity
    static func initials(of name: String) -> String
    static func ageText(years: Int) -> String
}
```

Règles :
- **Âge** : années pleines entre la 1re immatriculation et `now` (`calendar.dateComponents([.year])`).
- **Assurance** : parmi les échéances de la voiture dont `insurer` n'est pas vide (après suppression des espaces),
  celle à la date d'échéance la plus proche ; statut calculé comme pour les autres échéances (`DueAggregator`).
- **Km restants** d'un élément : `dueKm − km estimé` quand les deux sont connus.
- **CT** : l'élément `.technicalInspection` de `DueAggregator.items(for:)`.
- **Entretien le plus proche** : le premier élément `.rule` de `DueAggregator.items(for:)` selon `DueItem.byDate`.
- **Garage habituel** : parmi les **factures** de la voiture reliées à une fiche garage (`garageRef`), le garage le
  plus fréquent ; égalité → celui de la facture la plus récente ; `invoiceCount` = nombre de ces factures.
- **Carte grise** : document du véhicule dont `label` vaut « Carte grise » (insensible à la casse), le plus récent
  (`addedAt`).
- **Initiales** : premières lettres des deux premiers mots contenant une lettre, en majuscules ; un seul mot → une
  lettre ; vide → "".
- **Texte d'âge** : 0 → « moins d'un an », 1 → « 1 an », n → « n ans ».

`CarIdentity.make` ne fait que lire le modèle : pas d'écriture, pas de réseau.

### Pastilles — `SuiviAuto/Logic/DueChipText.swift`

`static func text(status: DueStatus, dueDate: Date?, remainingKm: Int?, now: Date, calendar: Calendar) -> String`,
pure, selon les règles du § « Pastilles ». Arrondi de la durée : ≥ 365 jours → années entières ; ≥ 60 jours → mois entiers ; ≥ 14 jours → semaines ;
sinon jours.

### Vues

- `SuiviAuto/Views/Components/LicensePlateView.swift` — `LicensePlateView(plate:country:)`.
- `SuiviAuto/Views/Components/LogoMedallion.swift` — `LogoMedallion(asset:fallbackText:tint:size:shape:)` : logo
  (`LogoImage`) ou initiales, cercle (marque) ou carré arrondi (assureur), relief (dégradé, ombre, reflet).
- `SuiviAuto/Views/Car/CarIdentityCard.swift` — la carte ; reçoit `car` et `onOpenGarage: (Garage) -> Void`.
- `CarSummaryView` : remplace la carte d'en-tête par `CarIdentityCard` ; nouveau paramètre `onOpenGarage`, fourni par
  `ContentView` (`selection = .garage(garage)`).

Copier le VIN : `Pasteboard.copy` existant. Appeler : `ContactLinks.phoneURL`. Ouvrir la carte grise :
`NSWorkspace.shared.open(DocumentStore.shared.url(for:))`, comme `VehicleDocumentsCard`.

## 3. Hors périmètre

- Pas de changement du modèle de données ni de migration.
- Onglet **Infos**, barre latérale et tableau de bord inchangés.
- Pas de nouveaux logos (les catalogues actuels suffisent ; les initiales couvrent le reste).

## 4. Tests

- `CarIdentityTests` : âge (anniversaire la veille / le jour même, futur → nil) ; assurance (aucune, une, deux →
  la plus proche, assureur fait d'espaces ignoré) ; garage habituel (le plus fréquent, égalité → plus récent, devis
  ignorés, interventions sans fiche ignorées) ; carte grise (absente, plusieurs → plus récente, casse) ; entretien le
  plus proche ; initiales et texte d'âge.
- `DueChipTextTests` : chaque statut, arrondis mois / semaines / jours, règle au km.
- Pas de test d'interface ; vérification à l'œil dans l'app installée.

## 5. Livraison

Version **2.2** (`MARKETING_VERSION`, `CURRENT_PROJECT_VERSION` + 1), guide § 2 (« Découvrir la fenêtre ») et § 12
(résumé de la voiture) mis à jour, `.dmg` et release GitHub après accord ; commits avec l'adresse noreply.
