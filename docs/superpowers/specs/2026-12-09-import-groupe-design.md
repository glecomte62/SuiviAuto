# SuiviAuto 2.1 — Import groupé de documents — spécification

Date : 2026-12-09 · Statut : validé (brainstorming) · Livré dans la 2.1 (pas encore publiée).
S'appuie sur : `2026-12-08-v2-1-scans-vin-logos-design.md` (lecteurs carte grise, PV de CT, attestation, factures).

## Entrées
- Menu **Fichier > Importer des documents…** (⇧⌘I) : sélecteur acceptant plusieurs fichiers **et dossiers**.
- Bouton « Importer des documents » dans la barre d'outils de la fenêtre principale.
- Glisser-déposer de fichiers ou dossiers sur la fenêtre principale.
- Dossiers parcourus récursivement (fichiers cachés ignorés) ; formats PDF, JPEG, PNG, HEIC ; **200 fichiers maximum** par lot (au-delà : message, les 200 premiers par ordre de nom sont gardés).

## Lecture
- Fichier par fichier, hors ligne (`DocumentTextReader`), avec progression « 12 / 40 » et bouton **Arrêter** (les fichiers déjà lus restent dans le tableau).
- `DocumentClassifier` (pur) : carte grise / PV de CT / attestation d'assurance / facture-devis / inconnu, par mots-clés (FR et NL) ; puis le lecteur correspondant.
- Fichier illisible : ligne « inconnu » avec l'alerte « Illisible », décochée.
- **Voiture** (`CarMatcher`, pur) : plaque ou VIN lus sur le document ↔ voitures existantes ; sinon la voiture sélectionnée dans la barre latérale à l'ouverture ; sinon « À choisir ».
- **Doublons** : empreinte SHA-256 du contenu ; comparée aux fichiers des documents existants et aux autres fichiers du lot. Doublon → alerte « Déjà importé », décoché.

## Tableau
Une ligne par fichier : case, miniature (double-clic = ouvrir), nom, **type** (menu), **voiture** (menu), **date**, **km**, **montant**, résumé (opérations / résultat du CT / assureur / champs de carte grise), alertes. Type, voiture, date, km et montant modifiables ; pour un PV de CT, le résultat est choisi dans le résumé s'il n'a pas été lu.

Une ligne cochée n'est importable que si :
- une voiture est choisie ;
- facture/devis et PV de CT : km renseigné ;
- PV de CT : résultat connu ;
- attestation : date de fin connue (colonne date = fin de validité).
Sinon l'alerte bloquante est affichée en rouge et « Importer » indique le nombre de lignes à compléter.

## Import
| Type | Résultat |
|---|---|
| Facture / devis | Intervention : date, km, montant, opérations (règle d'entretien suggérée si elle existe), type « Pneus » si seule l'opération pneus, sinon « Entretien » ; statut **devis** si le document contient « devis / offerte », sinon facture ; fichier joint |
| PV de CT | Intervention « Contrôle technique » : date, km, montant, résultat, date de validité ; centre → garage de même nom, sinon « Centre : … » dans les notes ; fichier joint |
| Attestation | Échéance « Assurance… » existante de la voiture (libellé commençant par « Assurance » ou même assureur) **mise à jour** ; sinon créée (`InsuranceDraft`) ; fichier joint à l'échéance |
| Carte grise | Document du véhicule « Carte grise » ; champs **vides** de la fiche complétés (marque, modèle, plaque, VIN) |
| Inconnu | Document du véhicule sans libellé |

Tout est enregistré en **une seule fois** ; en cas d'échec, annulation complète et suppression des copies de fichiers. Fin : résumé « 12 documents importés : 7 interventions, 1 échéance mise à jour, 4 documents du véhicule ».

## Hors périmètre
Reconnaissance du garage sur les factures, dossier surveillé, import depuis la messagerie.

## Tests
Classifieur (textes inventés des 5 types, FR/NL), `CarMatcher`, collecte des fichiers (récursif, formats, limite), empreintes et doublons, construction des lignes et règles d'importabilité, `DocumentImporter` (base en mémoire : chaque type, mise à jour d'assurance, champs vides de la fiche, atomicité).
