# SuiviAuto 2.1 — Détail des factures — spécification

Date : 2026-12-09 · Statut : validé · Livré dans la 2.1 (non publiée).
Origine : factures réelles d'un garage belge (mise en page « FACTURE ATELIER » : en-tête garage, bloc véhicule, tableau Référence / Description / Prix brut / Qtés / % rem. / Montant net HT / code TVA, totaux « TOTAL HT », « TVA », « A PAYER »). Les tests n'utilisent **que des répliques inventées** de ces mises en page.

## 1. Lignes de facture
- Modèle `InvoiceLine` (SwiftData) lié à `Intervention` (cascade) : `position`, `reference`, `label`, `quantity: Double?` (quantité ou temps), `unitPriceCents: Int?`, `discountPercent: Double?`, `amountCents: Int?` (net HT), `categoryRaw` (`piece`, `mainOeuvre`, `taxe`, `autre`).
- Lecture (`InvoiceLineParser`, pur) : zone du tableau entre la ligne d'en-tête (désignation / description / libellé + montant / prix / qté) et la première ligne de totaux (« total ht », « montant ht », « certifiee », « sous total », « tva » en tête de ligne…). Ligne = référence (premier segment de type code : chiffres/lettres avec au moins un chiffre, ou groupe « 77 11 574 043 »), libellé, nombres. Montant HT = dernier montant à 2 décimales de la ligne ; prix unitaire = premier ; quantité/temps et remise quand identifiables (remise = nombre suivi de % ou colonne « % » ≤ 100). Une ligne de nombres seuls (« 60,75 ») est rattachée à la ligne précédente sans montant ; une ligne isolée « 3 » (code TVA) ou négative d'arrondi (« -0,38 ») est ignorée. Une ligne de texte sans aucun nombre avant les articles = **titre de section** (ex. « Batterie 90Ah 900A VRLA »).
- Catégorie : `taxe` (bebat, recupel, eco participation, ecotaxe, contribution, recyclage, taxe), `mainOeuvre` (main d oeuvre, mo, depose, repose, pose, essai, controle, diagnostic, reprog, forfait, temps, heure, montage, equilibrage), sinon `piece`.
- Contrôle : somme des montants des lignes vs montant HT de la facture ; écart > 0,05 € → avertissement « Les lignes (x €) ne correspondent pas au total HT (y €) ».
- Affichage : tableau modifiable (ajout, suppression, réordonner non requis) dans le formulaire d'intervention ; tableau en lecture dans le détail avec sous-totaux Pièces / Main-d'œuvre / Taxes / Autre ; résumé de la voiture : dépenses pièces vs main-d'œuvre (interventions qui ont des lignes).

## 2. Opérations
- Nouvelles opérations (insérées avant `autre`) : `batterie`, `diagnostic` (diagnostic, électronique, calculateur, reprogrammation), `climatisation`, `embrayage`, `echappement`, `amortisseurs`, `geometrie` (géométrie, parallélisme — retiré des mots-clés de `pneus`), `essuieGlaces`, `eclairage` (ampoule, phare, feu), `adblue`.
- Type d'intervention déduit : uniquement des opérations d'entretien (vidange, filtres, courroie, liquide de frein) → Entretien ; uniquement pneus → Pneus ; CT → Contrôle technique ; sinon (au moins une autre opération) → Réparation ; rien → Entretien.
- Titre automatique : titre de section lu sur la facture, sinon « Remplacement batterie », « Diagnostic électronique », etc. (une opération) ; vide si plusieurs.

## 3. HT, TVA, numéros
- `Intervention` : `invoiceNumber`, `repairOrderNumber` (String, ""), `amountHTCents`, `vatCents` (Int?).
- Lecture : HT = « total ht / montant ht / totaal excl » ; TVA = montant sur la ligne « tva / btw » hors taux (21,00 / 20 %) et hors numéro de TVA ; si HT et TTC connus et TVA absente → TTC − HT. N° de facture : « facture n° », « n° fact », « factuur nr », ou nombre de 5 à 12 chiffres seul sur la ligne suivant « facture … ». N° d'OR : « or n° », « ordre de reparation ».
- Affichés dans le détail et le formulaire ; colonnes ajoutées à l'export CSV (N° facture, HT, TVA, Pièces, Main-d'œuvre).

## 4. Garage
- `InvoiceHeaderParser` : nom = première ligne non vide de l'en-tête, hors mots « facture », numéros, adresses ; si deux lignes consécutives répètent le même nom (avec/sans « SA, SPRL, SRL, SARL, SAS »), garder la forme sans forme juridique ; adresse = ligne avec un code postal (4 ou 5 chiffres) suivi d'une ville ; téléphone = après « tel / tél / gsm ».
- Rapprochement : `GarageService.match` ; sinon proposition « Créer “<nom>” » (nom, adresse, téléphone).
- Import groupé : colonne Garage (garages existants, « Créer “…” », Aucun). Formulaire d'intervention : la lecture d'une facture sélectionne le garage reconnu ou propose sa création dans la bannière.

## Migration
Nouvelle entité et champs optionnels : migration légère ; les interventions existantes n'ont pas de lignes. Test d'ouverture de la fixture v2.0. La sauvegarde copie le magasin : rien à changer.

## Tests
Opérations et type/titre déduits ; `InvoiceLineParser` (répliques des deux factures réelles + facture française classique) ; HT/TVA/numéros ; en-tête garage ; `DocumentImporter` (lignes, champs, garage créé/rattaché) ; analytics pièces/MO ; CSV.
