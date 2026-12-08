# SuiviAuto 2.1 — Scans, VIN, logos et Belgique — spécification

Date : 2026-12-08 · Statut : validé (brainstorming)
Complète : `2026-11-23-v2-design.md`.
Chantiers suivants, hors périmètre ici (une spec chacun) : recherche globale, fiche de revente, rappels constructeurs (RappelConso).

Écartés : connexion à My Renault (pas d'API publique, identifiants à stocker, une seule marque) et recherche par plaque (fichier SIV non ouvert, services payants).

Pays pris en charge : **France et Belgique** (§ 7). Tout ce qui suit vaut pour les deux pays sauf mention contraire.

Contraintes : les bases 1.0, 1.1 et 2.0 (et leurs sauvegardes `.zip`) s'ouvrent sans perte ; aucune donnée réelle (carte grise, attestation, PV) dans le dépôt public ; lecture des documents **sur le Mac, hors ligne**.

## 0. Lecture de texte commune

- On extrait d'`InvoiceOCRService` la partie « obtenir le texte » (couche texte PDF remise en lignes, sinon rendu + Vision, orientation des images, annulation, 3 pages max) dans `DocumentTextReader.read(fileAt:) async throws -> String`.
- `InvoiceOCRService` devient : `DocumentTextReader` puis `InvoiceTextParser`. Ses tests actuels restent verts sans modification de comportement.
- Le choix « couche texte ou OCR » reste celui d'aujourd'hui : on prend la couche texte si elle compte au moins 20 caractères par page **et** que le parseur appelant y trouve quelque chose. `DocumentTextReader` reçoit donc une fonction `isUseful(String) -> Bool` fournie par l'appelant.
- `DetectedValuesBanner` n'affiche plus une `InvoiceExtraction` mais une liste de lignes `[DetectedValue]` (`label`, `value`) plus des avertissements éventuels (§ 5). Chaque extraction fournit sa liste via un protocole `DetectedValuesConvertible`.

## 1. Carte grise → fiche voiture

### Entrées
- Formulaire voiture : bouton **« Lire la carte grise… »** (sélecteur de fichier PDF/image), et glisser-déposer d'un fichier sur le formulaire.

### Analyse (`RegistrationTextParser`, pur)
Repère les rubriques du certificat d'immatriculation (format SIV, depuis 2009) par leur code suivi de la valeur, sur la même ligne ou la suivante :

| Rubrique | Champ `Car` | Règle |
|---|---|---|
| A | `plate` | selon le pays (§ 7) : FR `AA-123-AA`, BE `1-ABC-234` (tirets ou espaces tolérés, normalisé avec tirets, majuscules) |
| B | `firstRegistrationDate` | `jj/mm/aaaa` |
| D.1 | `brand` | texte, mis en forme « Renault » (majuscule initiale, sauf sigles connus : BMW, DS, MG…) |
| D.3 | `modelName` | texte, même mise en forme |
| E | `vin` | 17 caractères valides (§ 2), O→0 et I→1 corrigés si cela rend le VIN valide |
| P.3 | `fuel` | ES→essence ; GO→diesel ; EH, EE, GH, GL (hybrides)→hybride ; EL→électrique ; GP, GPL, EG (bicarburation GPL)→gpl ; autre code→non renseigné |

Le certificat belge utilise les mêmes codes harmonisés européens (A, B, D.1, D.3, E, P.3) ; en P.3 il peut porter un libellé en clair au lieu d'un code : « Essence/Benzine », « Diesel », « Électricité/Elektriciteit », « Hybride/Hybrid », « LPG/GPL ». Le parseur détecte aussi le pays (format de la plaque, mentions « Royaume de Belgique », « DIV », « Koninkrijk België ») et le propose pour la fiche.

Résultat : `RegistrationExtraction` (tous champs optionnels, `isEmpty`). Une rubrique introuvable ou mal formée est simplement absente, jamais devinée.

### Application
- Bandeau « Valeurs détectées » : **Appliquer** remplit uniquement les champs **vides** du formulaire (ou encore à leur valeur par défaut : date de 1re immatriculation non modifiée, énergie « essence » par défaut d'une nouvelle voiture). Une case « Remplacer aussi les champs déjà remplis » permet d'écraser.
- Le nom de la voiture, s'il est vide, devient « Marque Modèle ».
- Le fichier lu est proposé comme **document du véhicule** (case cochée par défaut « Garder la carte grise dans la fiche »).

### Documents du véhicule
- Nouvelle relation `StoredDocument.car: Car?` et `Car.documents` (cascade), plus `StoredDocument.label: String = ""` (ex. « Carte grise »).
- Onglet **Infos** : section « Documents du véhicule » réutilisant `AttachmentsSection` (ajout, aperçu, suppression). Les documents suivent la voiture dans la sauvegarde/restauration et le nettoyage des fichiers orphelins.

## 2. Décodage du VIN

- `VIN.isValid(_:)` (pur) : 17 caractères, `A–Z` sauf I, O, Q, et `0–9`. Pas de vérification de la clé de contrôle (non obligatoire en Europe).
- Bouton **« Compléter via le VIN »** dans le formulaire voiture, actif seulement si le VIN est valide. **Jamais d'appel automatique.**
- `VINDecoder.decode(_ vin:) async throws -> VINInfo` : `GET https://vpic.nhtsa.dot.gov/api/vehicles/DecodeVinValues/<VIN>?format=json`, délai 10 s. Seul le VIN est envoyé.
- `VINInfo` : `make`, `model`, `modelYear`, `manufacturer`, `plantCountry` (chaînes vides de vPIC et « Not Applicable » → nil). Analyse JSON séparée et pure (`VINInfo.parse(Data)`).
- Affichage dans le même bandeau ; **Appliquer** ne remplit que marque et modèle s'ils sont vides. Année, constructeur et pays d'usine sont affichés à titre d'information.
- Erreurs : hors ligne / délai / réponse illisible / rien trouvé → message dans le bandeau (« Pas de connexion à Internet », « Aucune information pour ce VIN »), l'app reste utilisable.
- Guide (intro et FAQ) : « Rien n'est envoyé sur Internet, sauf le numéro VIN quand vous cliquez sur *Compléter via le VIN*. »

## 3. PV de contrôle technique

- Dans le formulaire d'intervention, quand le type est **Contrôle technique**, la lecture automatique d'un document joint utilise `CTReportTextParser` à la place d'`InvoiceTextParser` :
  - date du contrôle, kilométrage relevé (réutilise les règles de km et de date d'`InvoiceTextParser`, exposées en fonctions internes) ;
  - résultat : « favorable » → `favorable` ; « défavorable » + « majeure(s) » ou « contre-visite » → `defavorable` ; « critique(s) » → `critique` ;
  - nom du centre (première ligne contenant « contrôle technique » / « centre » avant les rubriques du véhicule) → champ garage s'il est vide ;
  - montant si présent (règles des factures).
- PV belge (certificat de visite, organismes GOCA : AIBV, Autosécurité, SBAT, Autocontrôle…) : certificat **vert**→`favorable` ; **rouge** (revisite, « code 2 »)→`defavorable` ; rouge « interdit à la circulation » / « code 1 » / « verboden »→`critique`. Le résultat n'est lu que sur les lignes « résultat / conclusion / décision / resultaat » ; sinon il reste à choisir ; la **date limite de validité** imprimée est lue et enregistrée (§ 7).
- Résultat : `CTReportExtraction`. Le prochain CT reste calculé par `TechnicalInspectionCalculator` à partir de l'intervention enregistrée.

## 4. Attestation d'assurance

- Formulaire d'échéance : bouton **« Lire l'attestation d'assurance… »** ; le fichier choisi rejoint les pièces jointes de l'échéance.
- `InsuranceTextParser` (pur) : assureur (ligne d'en-tête ou après « assureur »/« compagnie »), période « du jj/mm/aaaa au jj/mm/aaaa » (ou « valable jusqu'au »), numéro de contrat/police, plaque.
- Attestations belges (certificat international d'assurance / « carte verte », attestation de l'assureur) : mêmes informations, période « du … au … » / « van … tot … ».
- L'assureur reconnu est rattaché au catalogue des assureurs (§ 6 bis) et enregistré dans le nouveau champ `Deadline.insurer`.
- **Appliquer** : libellé « Assurance – *Assureur* » (ou « Assurance »), mode date, échéance = date de fin, **annuelle**, notes « Contrat n° … » ; le fichier lu est joint à l'échéance (mécanisme `PendingAttachments` existant).

## 5. Contrôle de cohérence

- Pour les §§ 1, 3, 4 : si le document contient une plaque ou un VIN différent de celui de la voiture (comparaison normalisée, sans tirets ni espaces), le bandeau affiche un avertissement orange « Ce document semble concerner AB-123-CD ». Aucun blocage. Pour la carte grise d'une voiture **nouvelle** (plaque et VIN vides), pas d'avertissement.

## 6. Logo du constructeur

- Une quarantaine de marques courantes en Europe : Abarth, Alfa Romeo, Alpine, Aston Martin, Audi, BMW, BYD, Citroën, Cupra, Dacia, DS, Ferrari, Fiat, Ford, Honda, Hyundai, Jaguar, Jeep, Kia, Lamborghini, Land Rover, Lexus, Lotus, Lynk & Co, Maserati, Mazda, Mercedes, MG, Mini, Mitsubishi, Nissan, Opel, Peugeot, Polestar, Porsche, Renault, Seat, Skoda, Smart, Subaru, Suzuki, Tesla, Toyota, Volkswagen, Volvo.
- Fichiers vectoriels (SVG convertis en PDF) dans `Assets.xcassets/BrandLogos/` ; provenance de chaque fichier (Wikimedia Commons, licence/statut) notée dans `docs/brand-logos-sources.md`. Marques déposées : usage d'identification uniquement, mention dans le README.
- `BrandCatalog.logoName(for brand: String) -> String?` (pur) : comparaison sans accents ni casse, espaces/tirets ignorés, alias (VW→Volkswagen, Mercedes-Benz→Mercedes, DS Automobiles→DS, Citroen→Citroën, Mini/BMW Mini→Mini, Skoda/Škoda…). Inconnue → nil.
- Affichage : en-tête de l'onglet **Infos** et du **résumé** (logo ≈ 32 pt à côté du nom), et pastille ronde blanche ≈ 40 % de la taille en bas à droite de `CarAvatar` (barre latérale). Marque inconnue : affichage inchangé. Un test vérifie que chaque nom renvoyé par `BrandCatalog` existe dans les assets.

## 6 bis. Logo de l'assureur (France et Belgique)

- Nouveau champ `Deadline.insurer: String = ""` (nom de l'assureur). Formulaire d'échéance : champ **« Assureur »** facultatif avec suggestions du catalogue ; pré-rempli par la lecture d'une attestation. Pour les échéances 2.0 existantes, le champ est vide ; au lancement, aucun remplissage automatique.
- `InsurerCatalog.logoName(for:)` (pur, même normalisation et principe d'alias que `BrandCatalog`).
- **France** : AXA, Allianz, Generali, Groupama, Gan, MAIF, MACIF, MAAF, MMA, GMF, Matmut, Pacifica (Crédit Agricole), Abeille Assurances, Direct Assurance, L'olivier Assurance, Leocare, Ornikar Assurance, Amaguiz, Allianz Direct, April, Thélem, Mutuelle de Poitiers, MAPA, MACSF, Assurances du Crédit Mutuel / CIC, BPCE Assurances (Banque Populaire, Caisse d'Épargne), LCL, Sogessur (Société Générale), Euro-Assurance, Swiss Life.
- **Belgique** : AG Insurance, AXA Belgium, Ethias, KBC Assurances, Belfius Assurances, DVV, P&V, Vivium, Baloise / Helvetia, Allianz Benelux, Fédérale Assurance, Corona Direct, Yuzzu, Touring Assurances, Argenta, Fidea, ING, Crelan, BNP Paribas Fortis (via AG).
- Alias : marques commerciales et noms de groupe (Crédit Agricole→Pacifica, Aviva→Abeille, Caisse d'Épargne→BPCE, Les Assurances Fédérales→Fédérale…). Inconnu → pas de logo.
- Fichiers dans `Assets.xcassets/InsurerLogos/`, provenance dans `docs/brand-logos-sources.md` (comme les logos de voitures).
- Affichage : à gauche du libellé de l'échéance dans l'onglet **Échéances**, la liste du **tableau de bord** et le formulaire d'échéance (≈ 24 pt) ; sans logo, l'icône actuelle.

## 7. Belgique

### Données
- `Car.countryRaw: String = "fr"` (`Country` : `fr`, `be`) et `Car.beRegionRaw: String?` (`BERegion` : `bruxelles`, `wallonie`, `flandre`). Formulaire voiture : « Pays d'immatriculation » (France / Belgique) et, pour la Belgique, « Région » (obligatoire, car elle fixe le rythme du CT).
- `Intervention.ctValidUntil: Date?` : date limite de validité lue sur un certificat de visite belge (ou saisie), prioritaire sur le calcul.

### Plaques
- `Plate.normalize(_:country:)` et `Plate.isValid(_:country:)` (purs) : FR `AA-123-AA` ; BE `1-ABC-234` (chiffre, trois lettres, trois chiffres), anciennes plaques belges `ABC-123` tolérées. Utilisé par la lecture de la carte grise et le contrôle de cohérence (§ 5). Une plaque non reconnue reste enregistrée telle que saisie (avertissement discret, pas de blocage).

### Contrôle technique
`TechnicalInspectionCalculator.nextDue` reçoit une règle `CTRule` selon le pays :

| | Premier CT | Après un CT favorable | Contre-visite |
|---|---|---|---|
| France (inchangé) | 4 ans | 2 ans | 2 mois |
| Belgique – Bruxelles | 4 ans | 1 an | 15 jours |
| Belgique – Wallonie | 4 ans | 1 an (la prolongation des voitures ≤ 8 ans / ≤ 110 000 km passe par la date imprimée) | 15 jours |
| Belgique – Flandre | 4 ans | 2 ans pour un CT passé depuis le 01/09/2026, 1 an avant | 2 mois depuis le 01/09/2026, 15 jours avant |

- Si le dernier CT favorable porte un `ctValidUntil`, c'est cette date qui fait foi (évite toute erreur de règle régionale).
- Vérifié le 08/12/2026 (presse et assureurs belges, pas de texte officiel consulté) : Wallonie et Bruxelles restent annuelles ; la réforme flamande (biennal, revisite 2 mois) s'applique depuis le 01/09/2026. Le formulaire d'intervention propose une « Date limite de validité » facultative, pré-remplie par la lecture, qui prime sur le tableau.
- Le guide précise que les règles belges dépendent de la région et que la date du certificat de visite prime.

### Interface et textes
- Libellés neutres là où la France était implicite (« carte grise / certificat d'immatriculation »). Aucune traduction en néerlandais de l'interface (hors périmètre) ; seuls les parseurs reconnaissent les mots néerlandais des documents.

## Migration et sécurité

- Ajouts uniquement (`StoredDocument.car`, `StoredDocument.label`, `Car.documents`, `Car.countryRaw` = « FR », `Car.beRegionRaw`, `Deadline.insurer`, `Intervention.ctValidUntil`) : migration légère. Les voitures existantes sont françaises par défaut.
- Copie de sécurité `SuiviAuto-avant-2.1-<date>` par `UpgradeBackup` (inchangé).
- Nouvelle fixture `SuiviAutoTests/Fixtures/v2_0/` générée **avant** la modification des modèles ; tests d'ouverture des fixtures 1.0, 1.1 et 2.0.
- Sauvegarde `.zip` : les documents du véhicule sont exportés et restaurés ; une sauvegarde 2.0 se restaure en 2.1.

## Tests

- `DocumentTextReader` (PDF avec texte, image → Vision) ; `InvoiceOCRService` inchangé (tests existants).
- `RegistrationTextParser` : textes OCR **fictifs** (plaque, VIN et noms inventés), rubriques sur une ou deux lignes, codes P.3, correction O/I du VIN, rubrique absente.
- `VIN.isValid`, `VINInfo.parse` sur une réponse JSON vPIC enregistrée (VIN fictif), erreurs réseau via un `URLProtocol` de test.
- `CTReportTextParser` (favorable, contre-visite, critique, centre, km), `InsuranceTextParser` (période, « jusqu'au », assureur, contrat).
- Contrôle de cohérence (normalisation plaque/VIN), `BrandCatalog` et `InsurerCatalog` (alias, accents, inconnue, assets présents).
- Belgique : `Plate` FR/BE, carte grise belge fictive (P.3 en clair, FR et NL), PV belge vert/orange/rouge et date de validité, attestation belge « van … tot … », `TechnicalInspectionCalculator` pour chaque région (dont la bascule flamande du 01/09/2026) et priorité de `ctValidUntil` ; les tests France existants restent inchangés.
- Migration fixtures 1.0/1.1/2.0 ; suppression d'une voiture avec ses documents. La sauvegarde copie tout le dossier `Documents` et le nettoyage des orphelins lit tous les `StoredDocument` : les documents du véhicule y sont inclus sans code nouveau.

## Livraison

Version **2.1** (`MARKETING_VERSION`), guide mis à jour (carte grise, VIN et mention Internet, PV de CT, attestation, documents du véhicule, logos des marques et des assureurs, Belgique et règles régionales du CT), DMG et release GitHub ; commits avec l'adresse noreply.
