# Guide d'utilisation de SuiviAuto

SuiviAuto vous aide à suivre l'entretien de vos voitures sur Mac. Vous y rangez les factures et les devis, l'app calcule le prochain contrôle technique, estime le kilométrage et vous rappelle les vidanges, la courroie ou l'assurance avant qu'il soit trop tard.

*Créé par Guillaume LECOMTE.* Toutes vos données restent sur votre Mac : rien n'est envoyé sur Internet, **sauf** le numéro VIN quand vous cliquez sur *Compléter via le VIN* (service public gratuit de la NHTSA), et votre identifiant My Renault si vous reliez une voiture à ce service ([§ 19](#19-my-renault-voiture-connectée)).

> **Nouveautés 2.4 :** **tableau de bord cliquable** et **cartes d'assurance** à portée de clic ([§ 12](#12-le-tableau-de-bord)) ; onglet **Carburant** : pleins, recharges, consommation et coût au km ([§ 18](#18-les-pleins-et-la-consommation)), avec saisie sur **iPhone** par un Raccourci ; **My Renault** : kilométrage, autonomie, batterie et position remontés de la voiture ([§ 19](#19-my-renault-voiture-connectée)).
>
> **Nouveautés 2.3 :** **clic droit** sur les voitures, garages et interventions ([§ 2](#le-clic-droit)) ; **Vérifier les rappels** du constructeur ; onglet Km avec l'**historique complet** des kilométrages, **cliquable**, et courbe interactive ([§ 7](#longlet-km)).
>
> **Nouveautés 2.2 :** fiche d'identité de la voiture dans le résumé (logos de la marque et de l'assureur, plaque, n° de châssis à copier, âge, assurance, CT, prochain entretien, garage habituel, carte grise).
>
> **Nouveautés 2.1 :** lecture de la carte grise, du PV de contrôle technique et de l'attestation d'assurance ; voitures belges (plaques, règles du CT par région) ; logos des marques et des assureurs ; documents du véhicule ; **import groupé** de documents ([§ 5](#importer-plusieurs-documents-dun-coup)) ; **détail des factures** ligne par ligne ([§ 4](#le-détail-de-la-facture)).

---

## Sommaire

1. [Installer SuiviAuto](#1-installer-suiviauto)
2. [Découvrir la fenêtre](#2-découvrir-la-fenêtre)
3. [Ajouter une voiture](#3-ajouter-une-voiture)
4. [Les interventions : entretiens, réparations, CT](#4-les-interventions--entretiens-réparations-ct)
5. [Factures et devis (documents)](#5-factures-et-devis-documents)
6. [Le carnet d'entretien](#6-le-carnet-dentretien)
7. [Le kilométrage](#7-le-kilométrage)
8. [Les règles d'entretien](#8-les-règles-dentretien)
9. [Le contrôle technique](#9-le-contrôle-technique)
10. [Les échéances (assurance, pneus, courroie…)](#10-les-échéances-assurance-pneus-courroie)
11. [Les garages et leurs contacts](#11-les-garages-et-leurs-contacts)
12. [Le tableau de bord](#12-le-tableau-de-bord)
13. [Les rappels (notifications)](#13-les-rappels-notifications)
14. [Sauvegarder, restaurer, exporter](#14-sauvegarder-restaurer-exporter)
15. [Raccourcis clavier](#15-raccourcis-clavier)
16. [Questions fréquentes et dépannage](#16-questions-fréquentes-et-dépannage)
17. [Signaler un problème, proposer une idée](#17-signaler-un-problème-proposer-une-idée)
18. [Les pleins et la consommation](#18-les-pleins-et-la-consommation)
19. [My Renault (voiture connectée)](#19-my-renault-voiture-connectée)

---

## 1. Installer SuiviAuto

**Configuration requise :** un Mac sous **macOS 27** ou plus récent (Mac à puce Apple).

1. Téléchargez **SuiviAuto-x.y.dmg** sur la [page des versions](https://github.com/glecomte62/SuiviAuto/releases/latest).
2. Ouvrez le fichier `.dmg`, puis faites glisser l'icône **SuiviAuto** sur le dossier **Applications** à côté.
3. Éjectez le disque « SuiviAuto » (clic droit > Éjecter).

### Première ouverture

SuiviAuto est une app gratuite partagée entre amis : elle n'est pas enregistrée auprès d'Apple. Au premier lancement, macOS affiche un message du type *« Apple n'a pas pu vérifier… »* et refuse de l'ouvrir. C'est normal, il suffit de l'autoriser **une seule fois** :

1. Cliquez sur **OK** (ou **Terminé**) dans le message.
2. Ouvrez **Réglages Système > Confidentialité et sécurité**.
3. Dans la section **Sécurité**, une ligne indique que « SuiviAuto » a été bloquée : cliquez sur **Ouvrir quand même**.
4. Confirmez avec votre mot de passe ou Touch ID.

Ensuite, macOS vous demande si SuiviAuto peut afficher des **notifications** : acceptez, elles servent aux rappels.

### Mettre à jour

Téléchargez la nouvelle version et remplacez l'ancienne dans Applications. Vos données sont conservées : elles ne sont pas stockées dans l'app elle-même.

---

## 2. Découvrir la fenêtre

La fenêtre est divisée en **trois colonnes** :

| Colonne | Contenu |
|---|---|
| **À gauche** (barre latérale) | **Tableau de bord** en haut, puis **Mes voitures**, puis **Garages**. Chaque voiture a sa photo (en entier, dans un carré arrondi) ou sa pastille de couleur. Une icône orange ⏰ ou rouge ⚠️ signale une échéance proche ou dépassée. Le bouton **+** ajoute une voiture ; le **+** de la section **Garages** ajoute un garage (voir [§ 11](#11-les-garages-et-leurs-contacts)). |
| **Au milieu** | Le contenu de la voiture choisie, réparti en onglets : **Interventions · Carnet · Km · Carburant · Règles · Échéances · Infos**. Pour le tableau de bord : la liste des prochaines échéances. Pour un garage : sa fiche. |
| **À droite** (détail) | La fiche de l'intervention sélectionnée. Si aucune intervention n'est sélectionnée : le résumé de la voiture, avec sa **fiche d'identité** (voir [§ 12](#12-le-tableau-de-bord)). Pour le tableau de bord : les graphiques. Pour un garage : son historique. |

### Le clic droit

Un **clic droit** donne les actions les plus courantes, sans passer par les fiches :
- **Sur une voiture** (barre latérale) : Modifier, Nouvelle intervention, Nouveau relevé km, aller directement à un onglet (Interventions, Carnet, Kilométrage, Échéances), **Vérifier les rappels**, Copier la plaque ou le VIN, Supprimer.
- **Sur un garage** : Modifier, Copier le téléphone, l'e-mail ou l'adresse, Supprimer.
- **Sur une intervention** (listes Interventions et Carnet, historique d'un garage) : Modifier, Transformer en facture (pour un devis), Copier le titre, le kilométrage ou le n° de facture, Supprimer.

Les suppressions demandent toujours confirmation.

**Vérifier les rappels** ouvre dans votre navigateur la page officielle des campagnes de rappel du constructeur : Renault, Dacia, Kia (France ou Belgique), Toyota, Volkswagen. Le VIN est **copié** : collez-le (**⌘V**) dans le champ de la page. Pour les autres marques, c'est le site public **RappelConso** qui s'ouvre : cherchez-y la marque et le modèle. SuiviAuto n'envoie rien lui-même : c'est vous qui validez sur la page.

### Les couleurs des badges

Partout dans l'app, chaque échéance porte un badge :

| Badge | Signification |
|---|---|
| 🟢 **À jour** | Plus de 60 jours **et** plus de 1 000 km avant l'échéance. |
| 🟠 **Bientôt** | 60 jours ou moins, **ou** 1 000 km ou moins avant l'échéance. |
| 🔴 **Dépassé** | La date est passée **ou** le kilométrage estimé a dépassé le seuil. |

---

## 3. Ajouter une voiture

Cliquez sur **+** dans la barre latérale ou utilisez **⇧⌘N** (menu Fichier > Nouvelle voiture).

| Champ | Utilité |
|---|---|
| **Photo** | **Choisir une photo…** ou glissez une image sur le cadre. La photo est affichée **en entier**, sans rognage, et réduite automatiquement. **Retirer la photo** l'enlève. |
| **Couleur** | Couleur d'accent de la voiture dans toute l'app (pastille, graphiques). |
| **Nom** *(obligatoire)* | Comme vous l'appelez : « Clio de Marie », « Le Kangoo »… |
| **Pays d'immatriculation** | **France** ou **Belgique**. Pour la Belgique, choisissez aussi la **Région** (Bruxelles, Wallonie, Flandre) : elle fixe le rythme du contrôle technique (voir [§ 9](#9-le-contrôle-technique)). |
| **Marque, Modèle, Immatriculation, N° VIN** | Facultatifs. L'immatriculation et le VIN sont mis en majuscules. Le logo de la marque s'affiche quand elle est reconnue (VW, Mercedes… sont acceptés tels quels). Une plaque au format inhabituel pour le pays est enregistrée telle quelle, avec un simple avertissement. |
| **1re immatriculation** *(obligatoire)* | Indispensable : elle sert à calculer le premier contrôle technique. Vous la trouvez sur la carte grise (case B). |
| **Carburant** | Pour mémoire. |
| **Achetée d'occasion** | À cocher si vous n'êtes pas le premier propriétaire. Indiquez la **Date d'achat** et le **Km à l'achat** (obligatoire dans ce cas). Les règles d'entretien jamais faites partiront alors de cet achat (voir [§ 8](#8-les-règles-dentretien)). |

Cliquez sur **Enregistrer**. La voiture apparaît dans la barre latérale.

### Lire la carte grise

Dans la section **Carte grise**, **Lire la carte grise…** lit un PDF ou une photo de la carte grise (certificat d'immatriculation, français ou belge) et affiche les **Valeurs détectées** : immatriculation (A), 1re immatriculation (B), marque (D.1), modèle (D.3), VIN (E) et carburant (P.3).

- **Appliquer** ne remplit que les champs **vides**, sauf si vous cochez **Remplacer aussi les champs déjà remplis**.
- **Garder la carte grise dans la fiche** la range dans les **Documents du véhicule** (voir ci-dessous).
- Un avertissement orange s'affiche si le document concerne une autre plaque ou un autre VIN que la voiture.

### Compléter via le VIN

Le bouton **Compléter via le VIN** interroge un service public gratuit (NHTSA, américain) en n'envoyant **que** le numéro VIN. C'est le seul cas où SuiviAuto utilise Internet, et seulement quand vous cliquez. Pour les voitures européennes, les résultats sont souvent partiels.

### Documents du véhicule

L'onglet **Infos** contient une carte **Documents du véhicule** : carte grise, certificat de conformité… Glissez-y un fichier ou cliquez sur **Ajouter…**. Ces documents sont inclus dans les sauvegardes et supprimés avec la voiture.

> **Bon à savoir :** chaque nouvelle voiture reçoit trois **règles d'entretien** par défaut : vidange tous les 15 000 km ou 12 mois, courroie de distribution tous les 120 000 km ou 6 ans, liquide de frein tous les 2 ans. Vous pouvez les modifier ou les supprimer dans l'onglet **Règles**.

### Modifier ou supprimer une voiture

Onglet **Infos** de la voiture (la photo y est affichée en grand, tout comme dans le résumé de la voiture) :
- **Modifier** rouvre le formulaire.
- **Supprimer la voiture** efface, après confirmation, la voiture **et tout son historique** : interventions, factures, relevés, règles et échéances. Pensez à [faire une sauvegarde](#14-sauvegarder-restaurer-exporter) avant.

---

## 4. Les interventions : entretiens, réparations, CT

Une intervention, c'est tout passage au garage ou opération sur la voiture : vidange, réparation, pneus, contrôle technique, carrosserie…

### Ajouter une intervention

Sélectionnez la voiture, puis **⌘N** (ou le bouton **+** de l'onglet **Interventions**).

| Champ | Utilité |
|---|---|
| **Type** | Entretien, Réparation, Contrôle technique, Pneus, Carrosserie ou Autre. |
| **Statut** | **Devis** ou **Facture** (voir ci-dessous). |
| **Titre** | Ex. « Vidange + filtres ». Si vide, le type est affiché. |
| **Date** | Date de l'intervention. |
| **Kilométrage** *(obligatoire)* | Le km au compteur ce jour-là. Le dernier km connu est rappelé en grisé. |
| **Garage** | Menu de vos garages, ou **Nouveau garage…** pour en créer un sans quitter le formulaire (voir [§ 11](#11-les-garages-et-leurs-contacts)). |
| **Montant (€)** | Ex. `189,90`. Virgule ou point acceptés. |
| **Opérations** | Cochez ce qui a été fait : Vidange, Courroie de distribution / accessoires, Liquide de frein, Plaquettes / Disques, Filtres, Pneumatiques, Contrôle technique. **Autre opération** accepte une saisie libre (ex. « Essuie-glaces »). Elles alimentent le [carnet](#6-le-carnet-dentretien) et ses filtres. |
| **Résultat du CT** | Apparaît seulement pour un contrôle technique : Favorable, Défavorable (contre-visite) ou Défaillance critique. |
| **Date limite de validité indiquée** | Contrôle technique seulement, facultatif : la date imprimée sur le PV ou le certificat de visite. Si elle est remplie, elle **prime** sur le calcul (voir [§ 9](#9-le-contrôle-technique)). |
| **Règle d'entretien** | Relie l'intervention à une règle (vidange, courroie…) pour que la prochaine échéance se recalcule. Quand vous cochez une opération qui correspond à une règle (vidange, courroie, liquide de frein) et qu'aucune règle n'est choisie, la règle est **proposée automatiquement** : vous pouvez la changer. **Pensez-y pour chaque entretien périodique !** |
| **Solde l'échéance** | Menu des échéances de la voiture (voir [§ 10](#10-les-échéances-assurance-pneus-courroie)) : à l'enregistrement, l'échéance choisie est validée et ses documents rejoignent l'intervention. Désactivé pour un **devis** (l'app vous invite à passer le statut à « Facture »). Déjà rempli quand vous venez de « Fait ✓… ». |
| **Pièces jointes (devis, factures)** | Voir ci-dessous. |
| **Notes** | Texte libre. |

> Si le kilométrage saisi est **inférieur** au dernier connu à cette date, l'app vous prévient. Vous pouvez **Corriger** ou **Enregistrer quand même** (utile en cas de changement de compteur).

### Joindre des documents dès la saisie

Le formulaire contient une section **Pièces jointes (devis, factures)** : glissez-y des PDF ou des photos, ou cliquez sur **Ajouter…**. Chaque fichier propose **Ouvrir** (aperçu dans l'application par défaut), **Analyser** (voir ci-dessous) et une corbeille pour le retirer. Si vous cliquez sur **Annuler**, les fichiers ajoutés sont supprimés : rien ne reste.

### La lecture automatique

Quand vous ajoutez le **premier** document, SuiviAuto le lit pour vous éviter de tout retaper. Un encadré **Valeurs détectées** affiche ce qui a été reconnu : la **date**, le **montant TTC**, le **kilométrage**, les **opérations**, le **garage** (en-tête de la facture), les **numéros** de facture et d'OR, et les **lignes** de la facture.

Pour un **PV de contrôle technique** (français ou belge), la lecture trouve aussi le **résultat**, la **date limite de validité** et le **centre** : si le centre correspond à un de vos garages, il est choisi ; sinon l'app propose **Créer le garage**.

- **Appliquer** remplit les champs concernés du formulaire (seulement ceux qui ont été détectés) ;
- **Ignorer** ferme l'encadré sans rien changer. Rien n'est jamais rempli sans votre accord.
- **Analyser** (à côté d'un document) relance la lecture sur un autre fichier.
- Si un fichier est illisible, l'app affiche « Ce document ne peut pas être lu. » : saisissez alors les valeurs à la main.

La lecture se fait **sur votre Mac, sans Internet** : le texte d'un PDF est lu directement, une photo ou un PDF scanné passe par la reconnaissance de texte d'Apple. **Vérifiez toujours les valeurs** avant d'enregistrer : c'est une aide, elle peut se tromper (une date de livraison au lieu de la date de facture, un montant HT, un km mal lu…).

### Le détail de la facture

La section **Détail de la facture** du formulaire liste les lignes : **Libellé**, **Référence**, **Catégorie** (pièce, main-d'œuvre, taxe), quantité, montant et **Remise**. Elle est remplie par la lecture automatique ; **Ajouter une ligne** permet de compléter à la main. Les champs **Montant HT**, **N° facture** et **N° OR** complètent le montant TTC.

Les opérations et le titre sont **déduits** des lignes (vidange, batterie, climatisation, embrayage…), et le type d'intervention aussi : vérifiez-les avant d'enregistrer.

Dans la fiche de l'intervention, la carte **Détail de la facture** reprend les lignes avec le **Total HT** et le **Total TTC**. Le résumé de la voiture affiche une carte **Pièces et main-d'œuvre (HT)** : la répartition de vos dépenses sur l'année (les factures sans détail n'y sont pas comptées).

### Devis ou facture ?

- Un **devis** est conservé avec ses documents, mais il **ne compte pas** : ni dans les dépenses, ni dans le kilométrage, ni pour le contrôle technique, ni pour les règles d'entretien.
- Quand les travaux sont faits, ouvrez le devis et cliquez sur **Transformer en facture** dans la barre d'outils. Tout est conservé, y compris les documents ; seul le statut change.

### Retrouver une intervention

- La liste est triée de la plus récente à la plus ancienne.
- Le champ de **recherche** (en haut) cherche dans le titre, le type, le garage et les notes.
- Le menu **Type** filtre la liste (« Tous les types » pour tout revoir).
- Un trombone 📎 indique qu'une intervention a des documents joints.
- Pour ne voir que les factures, avec total et export, utilisez l'onglet **Carnet** (voir [§ 6](#6-le-carnet-dentretien)).

### Modifier ou supprimer

Sélectionnez l'intervention : sa fiche s'affiche à droite. Dans la barre d'outils :
- **Modifier** rouvre le formulaire.
- **Supprimer** efface l'intervention **et ses documents**, après confirmation.

Plus rapide : clic droit sur l'intervention dans la liste (voir [§ 2](#2-découvrir-la-fenêtre)).

---

## 5. Factures et devis (documents)

Chaque intervention peut contenir autant de documents que vous voulez : factures, devis, procès-verbal de CT, photos…

**Formats acceptés :** PDF, JPEG, PNG, HEIC (photos d'iPhone).

Vous pouvez aussi joindre les documents **dès la création** de l'intervention, avec lecture automatique (voir [§ 4](#4-les-interventions--entretiens-réparations-ct)). Ce qui suit concerne une intervention déjà enregistrée.

### Ajouter un document

Dans la fiche de l'intervention, carte **Factures et devis** :
- **Glissez** un ou plusieurs fichiers depuis le Finder, le Bureau ou Mail directement sur la fiche (un cadre pointillé apparaît), **ou**
- cliquez sur **Ajouter…** et choisissez les fichiers.

Le fichier est **copié** dans SuiviAuto : vous pouvez supprimer ou déplacer l'original sans rien perdre.

> **Astuce :** pour une facture papier, photographiez-la avec votre iPhone, puis envoyez la photo sur le Mac (AirDrop) et glissez-la dans la fiche.

### Importer plusieurs documents d'un coup

Menu **Fichier > Importer des documents…** (**⇧⌘I**), ou le bouton **Importer des documents** de la barre d'outils : choisissez des fichiers ou un dossier entier (jusqu'à 200 fichiers). SuiviAuto lit chaque document et le **classe** tout seul :

| Type reconnu | Ce qui est créé |
|---|---|
| **Facture / devis** | Une intervention, avec date, montant, km, garage et détail. |
| **PV de contrôle technique** | Une intervention de type Contrôle technique, avec résultat et date de validité. |
| **Attestation d'assurance** | Une échéance annuelle avec l'assureur (voir [§ 10](#10-les-échéances-assurance-pneus-courroie)). |
| **Carte grise** | Un document du véhicule. |
| **Autre document** | À vous de choisir le type. |

Un tableau récapitule chaque fichier : **Voiture**, **Type**, **Date**, **Montant**, **Garage** et les **Alertes** (« Assureur non lu », « Résultat à choisir »…). Corrigez ce qui doit l'être, décochez les lignes à ignorer (**Tout cocher** / **Tout décocher**), puis **Importer**. Tout est créé d'un seul coup : en cas d'erreur, rien n'est importé. Un fichier **Déjà importé** est signalé et décoché.

### Consulter un document

- **Clic** sur la vignette pour la sélectionner, puis **barre d'espace** : aperçu rapide (Coup d'œil).
- **Double-clic** : ouvre le document dans l'application par défaut (Aperçu, en général).
- **Clic droit** : Coup d'œil, Ouvrir, **Afficher dans le Finder**, Supprimer.

Une vignette **« Fichier introuvable »** signifie que le fichier a disparu du dossier de SuiviAuto (voir [§ 16](#16-questions-fréquentes-et-dépannage)).

---

## 6. Le carnet d'entretien

L'onglet **Carnet** (le deuxième de la voiture) est le carnet d'entretien « à l'ancienne » : il ne montre que les **factures** de la voiture, de la plus récente à la plus ancienne. Les **devis** n'y figurent pas.

Chaque ligne met en avant la **date** et le **kilométrage**, puis les opérations effectuées (ou le titre), le garage, le montant et un trombone 📎 s'il y a des documents joints. Cliquez sur une ligne : sa fiche s'affiche à droite, comme dans l'onglet **Interventions**.

### Chercher et filtrer

- Le champ de **recherche** cherche dans le titre, les opérations, le garage et les notes.
- Le menu **Opération** garde les factures qui comportent cette opération (**Toutes** pour tout revoir).
- Le menu **Année** garde une seule année.
- Le menu **Garage** garde un seul garage. Il ne propose que les garages qui ont une fiche : une facture dont le garage est resté en simple texte (voir [§ 11](#11-les-garages-et-leurs-contacts)) n'y apparaît pas, mais la recherche la retrouve.

Sous les filtres, l'app affiche le **nombre d'interventions** et le **Total** des montants de la sélection. La recherche et les filtres sont remis à zéro quand vous changez de voiture.

### Exporter le carnet

Le menu **Exporter** (barre d'outils) exporte **ce qui est affiché** (filtres compris) :

- **Exporter en PDF…** : un carnet imprimable avec le nom de la voiture, son immatriculation et son kilométrage estimé, un tableau (date, km, opérations, garage, montant), le total et la pagination automatique. Le PDF s'ouvre à la fin de l'export.
- **Exporter en CSV…** : un tableau pour **Excel** ou **Numbers**.

Pour garder une trace à jour, pensez à renseigner les **Opérations** de chaque intervention (voir [§ 4](#4-les-interventions--entretiens-réparations-ct)) : elles servent aux filtres et au PDF.

---

## 7. Le kilométrage

SuiviAuto **estime** le kilométrage actuel de chaque voiture, ce qui permet de prévoir les entretiens exprimés en km.

### D'où viennent les kilométrages ?

1. Les **relevés manuels** que vous saisissez (**⌘K**).
2. Le km de chaque **facture**.
3. Le **km à l'achat** pour une voiture d'occasion.

### Saisir un relevé

**⌘K** (ou **Nouveau relevé** dans l'onglet **Km**) : la date et le km au compteur. Faites-le de temps en temps, par exemple à chaque plein ou une fois par mois : l'estimation n'en sera que plus juste.

### L'onglet Km

- **Kilométrage estimé aujourd'hui** : le dernier km connu, prolongé selon votre rythme habituel.
- **Moyenne** : vos km par an.
- Une **courbe** d'évolution (dès 2 kilométrages). Les points sont colorés selon leur origine : relevé, facture ou achat. **Survolez** la courbe pour voir le kilométrage, la date et l'origine du point le plus proche ; **cliquez** pour l'ouvrir.
- L'**Historique des kilométrages** : tous les km connus (relevés, factures, achat), du plus récent au plus ancien, avec les km parcourus depuis le point précédent. Une baisse s'affiche en orange : c'est sans doute une erreur de saisie.

**Chaque ligne est cliquable** :
- un **relevé** s'ouvre pour être corrigé (date ou km) ;
- une **facture** s'ouvre dans l'onglet Interventions ;
- l'**achat** ouvre la fiche de la voiture.

Clic droit sur une ligne : Copier le kilométrage, ou **Supprimer le relevé** (avec confirmation).

> **Comment est calculée la moyenne ?** Sur les 12 derniers mois s'il y a au moins deux relevés sur cette période, sinon sur tout l'historique.

---

## 8. Les règles d'entretien

Une règle dit **tous les combien** il faut refaire une opération : « Vidange tous les 15 000 km ou 12 mois ». **La première limite atteinte** (km ou date) déclenche l'alerte.

### L'onglet Règles

Pour chaque règle : son intervalle, la **prochaine** échéance (date et/ou km) et son badge de couleur.

- **+** (barre d'outils) : nouvelle règle. Donnez un nom et au moins un intervalle (**Tous les … km** et/ou **Tous les … mois**).
- **Double-clic** sur une règle, ou clic droit > **Modifier**.
- Clic droit > **Supprimer** : une confirmation indique combien d'interventions y étaient rattachées ; elles sont conservées mais ne sont plus liées à cette règle.

### D'où part le calcul ?

1. De la **dernière facture** rattachée à cette règle (champ **Règle d'entretien** de l'intervention).
2. Sinon, de l'**achat** pour une voiture d'occasion (date et km d'achat).
3. Sinon, de la **1re immatriculation** à 0 km.

> **Important :** si vous ajoutez une voiture qui roule déjà, ses règles risquent d'être **🔴 Dépassé** au début. C'est normal : saisissez la dernière vidange (ou la dernière courroie…) comme une intervention **facture** en choisissant la bonne **Règle d'entretien**, et l'échéance se recalcule.

### Pour une règle en kilomètres

La date affichée est une **estimation** : SuiviAuto calcule quand vous atteindrez le km prévu à votre rythme habituel. Plus vos relevés sont réguliers, plus elle est juste.

---

## 9. Le contrôle technique

SuiviAuto calcule automatiquement la date du prochain contrôle technique selon le pays de la voiture. **En France :**

| Situation | Prochain CT |
|---|---|
| Aucun CT enregistré | **4 ans** après la 1re immatriculation |
| Dernier CT **favorable** | **2 ans** après ce CT |
| Dernier CT **défavorable** | **Contre-visite** dans les **2 mois** |
| Contre-visite favorable (dans les 2 mois) | **2 ans** après le **CT initial** (pas après la contre-visite) |
| Contre-visite défavorable (dans les 2 mois) | L'échéance reste **2 mois après le CT initial** |
| **Défaillance critique** | Contre-visite dans les 2 mois, **et circulation interdite** dès le lendemain : l'échéance est marquée 🔴 |

**Pour l'enregistrer :** ajoutez une intervention de type **Contrôle technique**, au statut **Facture**, et choisissez le **Résultat du CT**. Joignez le procès-verbal en PDF : il sera toujours sous la main.

> Le CT est toujours calculé depuis la **1re immatriculation**, même pour une voiture d'occasion : c'est la règle légale.

**En Belgique**, le rythme dépend de la **Région** choisie dans la fiche de la voiture :

| | Premier CT | Après un CT favorable | Contre-visite |
|---|---|---|---|
| **France** | 4 ans | 2 ans | 2 mois |
| **Bruxelles** | 4 ans | 1 an | 15 jours |
| **Wallonie** | 4 ans | 1 an | 15 jours |
| **Flandre** | 4 ans | 2 ans (CT passé depuis le 01/09/2026), 1 an avant | 2 mois depuis le 01/09/2026, 15 jours avant |

> **La date imprimée sur votre certificat prime toujours.** Lisez le PV (ou saisissez la **Date limite de validité indiquée**) : par exemple, la prolongation wallonne pour les voitures récentes et peu kilométrées n'est connue que par cette date.

---

## 10. Les échéances (assurance, pneus, courroie…)

Pour tout ce qui a une date ou un kilométrage à surveiller mais n'est pas une règle d'entretien : assurance, fin de garantie, pose des pneus hiver, courroie à 90 000 km, vignette…

Onglet **Échéances** > **Nouvelle échéance** :

| Champ | Utilité |
|---|---|
| **Libellé** | Ex. « Assurance ». |
| **Assureur** | Facultatif. Des suggestions s'affichent pendant la saisie (assureurs français et belges) et le logo apparaît quand l'assureur est reconnu. |
| **Type d'échéance** | **À une date** ou **À un kilométrage**. |
| **Date** + **Se répète chaque année** | Mode date. À cocher pour l'assurance, les pneus hiver… |
| **Kilométrage cible** *(obligatoire)* | Mode kilométrage, ex. `90 000`. L'app rappelle le kilométrage estimé aujourd'hui. |
| **Puis tous les … km** *(facultatif)* | Mode kilométrage : après « Fait », l'échéance est reprogrammée tous les N km. |
| **Notes** | Ex. n° de contrat. |
| **Pièces jointes** | Un devis, par exemple : glissez-le ou **Ajouter…** (comme pour une intervention). |

**Lire l'attestation d'assurance…** lit un PDF ou une photo de l'attestation (française ou belge) : assureur, période de validité, n° de contrat. **Appliquer** remplit le libellé, la date de fin, **Se répète chaque année** et l'assureur ; un avertissement s'affiche si la plaque ou le VIN ne sont pas ceux de la voiture.

Dans la liste, une échéance au kilométrage affiche la cible, la **date estimée** (≈) et **reste N km** ou **dépassé de N km**. Comme pour les règles, la date estimée dépend de vos relevés (voir [§ 7](#7-le-kilométrage)) ; sans estimation possible, seul le kilométrage est affiché.

### Marquer une échéance comme faite

Cliquez sur **Fait ✓…** : le formulaire d'**intervention** s'ouvre, déjà rempli (titre, date du jour, opérations déduites du libellé, échéance à solder). Complétez-le (km, garage, montant…) puis **Enregistrer** :

- les **documents** de l'échéance (le devis) sont **transférés** à l'intervention ;
- puis l'échéance avance : **+1 an** pour une échéance annuelle, **+ l'intervalle** (« Puis tous les … km ») pour une échéance au kilométrage ; sinon elle est **supprimée**.

Si vous annulez le formulaire, rien ne change.

**Modifier** et **Supprimer** : clic droit sur l'échéance. Supprimer demande confirmation et, s'il y a des documents joints, précise qu'ils seront supprimés avec l'échéance.

---

## 11. Les garages et leurs contacts

SuiviAuto garde une **fiche par garage** : coordonnées, horaires, votre avis, les personnes à contacter et tout ce que vous y avez fait faire, **toutes voitures confondues**.

### Créer un garage

- Cliquez sur le **+** de la section **Garages** (barre latérale), ou
- utilisez **⌥⌘N** (menu Fichier > **Nouveau garage**), ou
- depuis le formulaire d'une intervention, choisissez **Nouveau garage…** (voir plus bas).

| Champ | Utilité |
|---|---|
| **Nom** *(obligatoire)* | Ex. « Garage du Nord ». Un avertissement s'affiche si un garage porte déjà ce nom. |
| **Adresse, Téléphone, E-mail, Site web** | Les coordonnées. Chacune devient un bouton d'action dans la fiche. |
| **Horaires** | Ex. « Lun-ven 8h-12h / 14h-18h ». |
| **Spécialités / marques** | Ex. « Renault, pneus, carrosserie ». |
| **Note** | De 1 à 5 étoiles. **Cliquez à nouveau sur l'étoile sélectionnée** pour remettre la note à 0. |
| **Avis** | Votre ressenti : accueil, prix, délais… |

Dans la barre latérale, les étoiles sont **en lecture seule** : elles s'affichent sous le nom du garage avec le nombre de contacts. Pour changer la note, ouvrez la fiche et cliquez sur les étoiles.

### La fiche d'un garage

Cliquez sur un garage dans la barre latérale. La barre d'outils propose **Modifier** et **Supprimer**. La carte **Coordonnées** donne un bouton par information :

| Bouton | Effet |
|---|---|
| **Itinéraire** | Ouvre l'adresse dans **Plans**. |
| **Appeler** | Lance l'appel via votre **iPhone** ou **FaceTime** (Continuité). |
| **Écrire** | Ouvre un nouveau message dans votre application de mail. |
| **Site web** | Ouvre le site dans votre navigateur. |

**Clic droit** sur une ligne > **Copier** pour copier l'adresse, le numéro, l'e-mail ou le site.

### Les contacts du garage

La carte **Contacts** liste les personnes que vous connaissez sur place : réception, chef d'atelier, votre mécanicien…

- **Nouveau contact** ajoute une personne. Champs : **Nom** *(obligatoire)*, **Fonction** (tapez-la, ou choisissez-en une dans le menu de suggestions à côté du champ), **Téléphone direct**, **Portable**, **E-mail**, **Notes**.
- Les boutons 📞 (téléphone direct), 📱 (portable) et ✉️ de chaque contact appellent ou écrivent directement.
- **Modifier** : **double-clic** sur le contact, menu **…** à droite de sa ligne > **Modifier**, ou clic droit > **Modifier**.
- **Supprimer** : menu **…** > **Supprimer**, ou clic droit > **Supprimer** (après confirmation).
- **Copier** : clic droit > **Copier le téléphone**, **Copier le portable** ou **Copier l'e-mail**.

### L'historique du garage

La colonne de droite montre le nombre d'**Interventions**, le **Total des factures** et l'**Historique** : chaque intervention faite dans ce garage, avec sa voiture, sa date, son kilométrage et son montant, **toutes voitures confondues**. Les **devis** y figurent (pastille violette) mais **ne comptent pas** dans le total.

### Choisir le garage d'une intervention

Dans le formulaire d'une intervention, le menu **Garage** propose :

1. **Aucun** ;
2. si l'intervention porte un ancien nom de garage non converti : `<nom> (texte)` ;
3. la liste de vos garages.

Le bouton **Nouveau garage…** à côté du menu crée un garage sans quitter le formulaire ; il est alors choisi automatiquement. La recherche des interventions tient compte du nom du garage, et l'export CSV l'indique aussi.

### Mise à jour depuis la 1.0

Dans la 1.0, le garage était un simple texte. Au **premier lancement de la 1.1**, SuiviAuto :

- fait d'abord une **copie de sécurité** de vos données dans `~/Library/Application Support/SuiviAuto-avant-1.1-<date>` ;
- **convertit automatiquement** les noms de garage déjà saisis en fiches, et **regroupe** les variantes de casse, d'espaces et d'accents (« Garage Martin » et « garage  martín » deviennent une seule fiche, qui garde la première graphie rencontrée) ;
- relie chaque intervention à sa fiche, sans rien perdre.

Il ne reste plus qu'à compléter les fiches (adresse, téléphone, contacts…) quand vous en avez besoin.

### Supprimer un garage

**Supprimer** dans la barre d'outils de la fiche, puis **Supprimer le garage** après confirmation (le message indique le nombre d'interventions et de contacts concernés) :

- les **interventions sont conservées** et gardent le **nom** du garage, en simple texte ;
- les **contacts** du garage sont **supprimés**.

---

## 12. Le tableau de bord

Cliquez sur **Tableau de bord** en haut de la barre latérale.

- **Au milieu :** toutes les prochaines échéances de toutes vos voitures (CT, règles, échéances libres), triées par date, en deux groupes : **À surveiller** (🟠 et 🔴) et **Plus tard** (🟢).
- **À droite :**
  - trois tuiles : **Dépenses** de l'année, nombre de **Voitures**, nombre d'échéances **À surveiller** ;
  - **Kilométrage** : le km estimé de chaque voiture et une courbe par voiture, dans sa couleur ;
  - **Dépenses par année** : un histogramme empilé par voiture. Seules les **factures avec un montant** comptent (pas les devis).

**Tout est cliquable** : une échéance ouvre la voiture sur le bon onglet (contrôle technique → Interventions, règle → Règles, échéance → Échéances) ; une voiture de la carte **Kilométrage** ouvre son onglet Km. Clic droit sur une échéance : aller au kilométrage ou au carburant de la voiture.

**Cartes d'assurance** : en tête de la liste, une ligne par voiture dont l'échéance d'assurance a un document joint (attestation, carte verte). Le bouton **Carte d'assurance** l'ouvre directement, pratique en cas de contrôle ou d'accident. Pour qu'elle apparaisse, joignez l'attestation à l'échéance d'assurance (voir [§ 10](#10-les-échéances-assurance-pneus-courroie)). Le même bouton figure dans la fiche d'identité de la voiture.

Le **résumé d'une voiture** (colonne de droite quand aucune intervention n'est sélectionnée) commence par sa **fiche d'identité** :

- le **logo de la marque** en grand, le nom et le modèle, et la **plaque** dessinée (française ou belge) ;
- le **n° de châssis** (bouton **Copier**), la 1re immatriculation et l'**âge**, le carburant, le km estimé ;
- l'**assurance** avec le **logo de l'assureur**, sa date de fin et une pastille (vert, orange, rouge) ; « Aucune assurance enregistrée » si aucune échéance n'a d'assureur (voir [§ 10](#10-les-échéances-assurance-pneus-courroie)) ;
- le **contrôle technique** et l'**entretien le plus proche**, avec leur pastille (« ✓ 4 mois », « dans 15 j », « 800 km », « dépassé ») ;
- le **garage habituel** (celui qui a le plus de factures ; clic sur son nom pour ouvrir sa fiche, bouton **Appeler**) et la **carte grise** si elle est rangée dans les documents du véhicule (bouton **Ouvrir**).

Une marque ou un assureur sans logo connu s'affiche avec ses initiales. Dessous : km estimé, dépenses de l'année et toutes les échéances de la voiture.

---

## 13. Les rappels (notifications)

SuiviAuto vous prévient **30 jours** puis **7 jours** avant chaque échéance datée, à **9 h** du matin : contrôle technique, règles d'entretien, échéances libres. Pour les règles en kilomètres, c'est la date **estimée** qui sert.

Les rappels sont recalculés à chaque modification, et à chaque ouverture de l'app.

**Je ne reçois pas de rappels ?**
1. Ouvrez **Réglages Système > Notifications > SuiviAuto** et vérifiez que **Autoriser les notifications** est activé.
2. Vérifiez que le mode **Concentration** (Ne pas déranger) ne les masque pas.
3. Ouvrez SuiviAuto au moins une fois après avoir saisi vos données : c'est à ce moment que les rappels sont programmés.

---

## 14. Sauvegarder, restaurer, exporter

Vos données (base et documents) sont dans `~/Library/Application Support/SuiviAuto/`. **Time Machine** les sauvegarde automatiquement. Vous pouvez aussi faire des sauvegardes manuelles, par exemple avant de changer de Mac.

### Exporter une sauvegarde

Menu **Fichier > Exporter une sauvegarde…** : un fichier `.zip` contenant **toutes** vos voitures, interventions, photos et documents. Rangez-le en lieu sûr (clé USB, iCloud Drive…).

### Importer une sauvegarde

Menu **Fichier > Importer une sauvegarde…**, choisissez le `.zip`, puis confirmez **Remplacer et redémarrer**.

- Les données actuelles sont **remplacées** par celles de la sauvegarde. L'app redémarre toute seule.
- Par sécurité, vos données d'avant sont **conservées** dans un dossier `SuiviAuto-avant-restauration-<date>` (dans `~/Library/Application Support/`). Vous pourrez le supprimer quand tout vous semble correct.
- Une sauvegarde abîmée ou qui ne vient pas de SuiviAuto est refusée, sans toucher à vos données.

### Copie de sécurité lors d'une mise à jour

Quand une nouvelle version doit convertir vos données (par exemple en passant de la 1.1 à la 2.0), SuiviAuto en fait d'abord une copie dans `~/Library/Application Support/SuiviAuto-avant-<version>-<date>` (par exemple `SuiviAuto-avant-2.0-<date>`), **avant** de les convertir. Vous pourrez la supprimer quand tout vous semble correct.

Au lancement, l'app supprime aussi les fichiers orphelins de son dossier de documents (fichiers qui ne sont rattachés à rien et vieux de plus d'une heure) : vous n'avez rien à faire.

### Exporter l'historique en CSV

Menu **Fichier > Exporter l'historique en CSV…** : tout l'historique de toutes les voitures (pour le carnet d'une seule voiture, voir [§ 6](#6-le-carnet-dentretien)) sous forme de tableau (voiture, date, km, type, titre, garage, montant, statut) qui s'ouvre directement dans **Excel** ou **Numbers**.

### Changer de Mac

1. Sur l'ancien Mac : **Exporter une sauvegarde…**
2. Installez SuiviAuto sur le nouveau Mac.
3. Sur le nouveau Mac : **Importer une sauvegarde…**

---

## 15. Raccourcis clavier

| Raccourci | Action |
|---|---|
| **⇧⌘N** | Nouvelle voiture |
| **⌘N** | Nouvelle intervention (voiture sélectionnée) |
| **⌘K** | Nouveau relevé kilométrique (voiture sélectionnée) |
| **⌘L** | Nouveau plein ou recharge (voiture sélectionnée) |
| **⌥⌘N** | Nouveau garage |
| **⇧⌘I** | Importer des documents |
| **Espace** | Coup d'œil sur le document sélectionné |
| **Double-clic** | Ouvrir un document · modifier une règle, une échéance ou un contact |
| **Entrée** | Enregistrer un formulaire |
| **Échap** | Annuler un formulaire |
| **⌘?** | Ouvrir cette aide |
| **⌘Q** | Quitter |

---

## 16. Questions fréquentes et dépannage

**Toutes les échéances de ma voiture sont rouges juste après l'avoir ajoutée.**
C'est normal pour une voiture qui roule déjà : l'app ne connaît pas encore son historique. Saisissez le **dernier contrôle technique** et les **derniers entretiens** (en factures, avec la bonne **Règle d'entretien**). Si vous l'avez achetée d'occasion, cochez **Achetée d'occasion** dans l'onglet **Infos > Modifier**.

**« Sélectionnez d'abord une voiture dans la barre latérale. »**
⌘N et ⌘K ajoutent une intervention ou un relevé à la voiture sélectionnée : cliquez d'abord sur une voiture.

**Le bouton Enregistrer est grisé.**
Un champ obligatoire est vide ou mal rempli : le kilométrage (chiffres uniquement), le nom de la voiture, le km à l'achat pour une voiture d'occasion, ou au moins un intervalle pour une règle.

**« Montant invalide ».**
Écrivez le montant avec au plus deux décimales, par exemple `189,90` ou `1 250`.

**Un document n'est pas importé.**
Seuls les PDF, JPEG, PNG et HEIC sont acceptés. Un document Word (`.docx`) peut être enregistré en PDF depuis Word ou Pages (Fichier > Exporter en PDF).

**Une vignette affiche « Fichier introuvable ».**
Le fichier a été supprimé du dossier `~/Library/Application Support/SuiviAuto/Documents/`. Restaurez-le depuis Time Machine ou une sauvegarde, ou supprimez la vignette (clic droit > Supprimer) et rajoutez le document.

**L'estimation du kilométrage me semble fausse.**
Elle dépend de vos relevés. Ajoutez un relevé récent (**⌘K**) avec le km exact au compteur ; supprimez dans l'onglet **Km** un relevé saisi par erreur.

**L'app ne s'ouvre pas : « Apple n'a pas pu vérifier… ».**
Voir [Première ouverture](#première-ouverture).

**L'app affiche « Impossible d'ouvrir la base de données ».**
Le message indique où se trouve la base et, s'il en existe une, la copie de vos données précédentes. Signalez le problème (voir ci-dessous) en joignant ce message : ne supprimez rien.

**Mes anciens noms de garage ont-ils été conservés ? Il y a un garage en double.**
Au premier lancement de la 1.1, les noms déjà saisis ont été convertis en fiches, et les variantes de casse, d'espaces et d'accents (« Garage Martin », « garage  martin », « Garage Martín ») regroupées en une seule fiche. Si deux garages vous semblent identiques malgré tout, ouvrez l'intervention concernée, choisissez le bon garage dans le menu **Garage** et supprimez la fiche en trop. Un nom qui n'a pas pu être converti apparaît dans le menu sous la forme `<nom> (texte)` : choisissez simplement un garage de la liste pour le remplacer.

**L'icône dans le Dock (ou dans Applications) est l'ancienne.**
macOS garde parfois l'ancienne icône en mémoire. Ouvrez le **Terminal** et tapez `killall Dock` (le Dock redémarre tout seul), ou redémarrez le Mac.

**La lecture automatique d'un document se trompe ou ne trouve rien.**
C'est une aide, pas une garantie : une photo floue, une facture manuscrite ou une mise en page inhabituelle peuvent la tromper. Corrigez simplement les champs du formulaire (ou cliquez sur **Ignorer** et saisissez tout vous-même). Vérifiez toujours la date, le montant et le kilométrage avant d'enregistrer.

**Pourquoi le VIN ne donne-t-il presque rien ?**
Le service interrogé est une base américaine : pour les voitures européennes, elle ne connaît souvent que la marque et l'année. Remplissez le reste à la main, ou lisez la carte grise.

**Le logo de ma marque ou de mon assureur n'apparaît pas.**
SuiviAuto connaît une liste de marques et d'assureurs courants. Écrivez le nom tel qu'on le dit (VW, Mercedes, AG… sont reconnus) ; si le logo manque toujours, proposez-le sur la [page de suivi](#17-signaler-un-problème-proposer-une-idée).

**Désinstaller SuiviAuto.**
Mettez l'app à la corbeille depuis Applications. Pour effacer aussi vos données (définitivement !), supprimez le dossier `~/Library/Application Support/SuiviAuto/`. Pour y accéder : dans le Finder, menu **Aller > Aller au dossier…** (⇧⌘G) et collez ce chemin.

---

## 17. Signaler un problème, proposer une idée

Rendez-vous sur la [page de suivi](https://github.com/glecomte62/SuiviAuto/issues/new/choose) (menu **Aide > Signaler un problème ou proposer une idée…** dans l'app) et choisissez **Signaler un problème** ou **Proposer une idée**.

⚠️ Cette page est **publique** : n'y mettez pas d'informations personnelles (immatriculation, VIN, adresse…), et masquez-les sur vos captures d'écran.

---

*SuiviAuto — créé par Guillaume LECOMTE.*

---

## 18. Les pleins et la consommation

L'onglet **Carburant** d'une voiture suit les **pleins** (litres) et les **recharges** électriques (kWh).

### Saisir un plein

**⌘L**, ou **Nouveau plein** dans l'onglet, ou clic droit sur la voiture : la date, le **kilométrage**, la **quantité** (L ou kWh), le **prix au litre** (ou au kWh) ; le **total** se calcule tout seul (vous pouvez le corriger, par exemple pour une remise). Cochez **Plein complet** si vous avez rempli le réservoir (ou rechargé jusqu'à votre cible habituelle, par ex. 80 %). La station et des notes sont facultatives.

Pour une voiture **hybride**, choisissez **Carburant** ou **Recharge** ; une voiture **électrique** n'a que des recharges.

### Ce que calcule SuiviAuto

- **Consommation moyenne** en L/100 km (ou kWh/100 km), par la méthode **plein à plein** : entre deux pleins complets, tout ce que vous avez mis (pleins partiels compris) divisé par la distance parcourue. Il faut donc **deux pleins complets** pour un premier chiffre.
- **Coût au km** (en centimes), **prix moyen** au litre, **dépenses de l'année**.
- Un histogramme de la consommation de chaque tronçon : un pic signale souvent un oubli de plein ou une erreur de km.

Le kilométrage de chaque plein compte aussi comme un relevé : il améliore l'estimation du km et des échéances, et apparaît dans l'historique de l'onglet Km.

Dans l'historique, **clic** sur un plein pour le modifier, **clic droit** pour copier le km ou le montant, ou supprimer.

### Saisir les pleins sur iPhone (Raccourci)

Il n'y a pas d'app SuiviAuto pour iPhone, mais un **Raccourci** Apple fait l'affaire : il ajoute une ligne dans un fichier d'**iCloud Drive**, et SuiviAuto l'importe tout seul sur le Mac, au lancement et chaque fois que vous revenez dans l'app (ou avec le bouton **Importer les pleins de l'iPhone** de l'onglet Carburant). Il faut le même compte iCloud sur l'iPhone et le Mac, avec iCloud Drive activé.

SuiviAuto crée le dossier **iCloud Drive › Raccourcis › SuiviAuto** avec un fichier **voitures.txt** (la liste de vos voitures, tenue à jour). Ouvrez une première fois SuiviAuto sur le Mac pour qu'il existe.

**Créer le Raccourci une fois pour toutes** (app **Raccourcis** de l'iPhone › **+**), nommé par exemple « Plein SuiviAuto », avec ces actions dans l'ordre :

1. **Obtenir le fichier dans le dossier** : dossier **Raccourcis**, chemin `SuiviAuto/voitures.txt`.
2. **Séparer le texte** : par **Nouvelles lignes**.
3. **Choisir dans la liste** : invite « Voiture ».
4. **Demander une saisie** : type **Nombre**, invite « Kilométrage ».
5. **Demander une saisie** : type **Nombre** (décimales autorisées), invite « Litres ou kWh ».
6. **Demander une saisie** : type **Nombre** (décimales autorisées), invite « Prix au litre ».
7. **Choisir dans le menu** : invite « Plein complet ? », options **oui** et **non** ; dans chaque branche, une action **Texte** contenant `oui` (ou `non`).
8. **Date actuelle**, puis **Formater la date** : format **ISO 8601**.
9. **Texte** : les variables séparées par des points-virgules, dans cet ordre :
   `Élément choisi;Date formatée;Saisie km;Saisie litres;Saisie prix;Résultat du menu`
   (touchez la barre au-dessus du clavier pour insérer chaque variable).
10. **Ajouter au fichier texte** : dossier **Raccourcis**, chemin `SuiviAuto/pleins.txt`, option **Créer si absent** et **Nouvelle ligne** activées.
11. (facultatif) **Afficher la notification** « Plein enregistré ».

Ajoutez-le à l'écran d'accueil (**Partager › Sur l'écran d'accueil**). Pour vos proches : partagez le Raccourci depuis l'app Raccourcis (lien iCloud).

**Format d'une ligne** (si vous préférez écrire le fichier vous-même) : `voiture;date;km;quantité;prix;plein;énergie;station`, par exemple
`Clio;2026-12-10T12:30:00+01:00;41000;35,27;1,789;oui`.
La voiture peut être son nom, sa plaque ou son VIN (vide s'il n'y a qu'une voiture). La date peut aussi s'écrire `10/12/2026` ou `10/12/2026 12:30`. Le prix, le plein (oui par défaut), l'énergie (`carburant` ou `recharge`) et la station sont facultatifs.

Les lignes importées sont déplacées dans **pleins-importés.txt** ; une même ligne n'est jamais importée deux fois. Une ligne illisible (date incomprise, voiture inconnue…) **reste** dans **pleins.txt** et SuiviAuto vous indique pourquoi : corrigez-la dans l'app **Fichiers** de l'iPhone ou dans le Finder.

---

## 19. My Renault (voiture connectée)

Pour une **Renault**, une **Dacia** ou une **Alpine** dont vous avez un compte **My Renault** ou **My Dacia**, le résumé de la voiture affiche une carte **My Renault**.

> ⚠️ Renault ne propose **pas d'API publique**. SuiviAuto utilise la même API **non officielle** que la bibliothèque libre *renault-api* (Home Assistant). Elle peut cesser de fonctionner du jour au lendemain si Renault la modifie ; son usage n'est pas couvert par les conditions de Renault. Rien d'autre dans l'app n'en dépend.

### Relier la voiture

**Connecter My Renault…** : saisissez l'e-mail et le mot de passe du compte, **Se connecter**, choisissez le véhicule (celui dont le VIN correspond est présélectionné), puis **Relier ce véhicule**. Si la fiche n'avait pas de VIN ou de plaque, ceux du compte sont repris.

Le **mot de passe** est rangé dans le **trousseau** de votre Mac (comme Safari), jamais dans la base ni dans les sauvegardes SuiviAuto, et n'est envoyé qu'aux serveurs de Renault.

### Ce qui remonte de la voiture

Selon le modèle et ses services connectés :

- le **compteur kilométrique** : s'il dépasse le dernier km connu, SuiviAuto ajoute automatiquement un **relevé « My Renault »** (visible dans l'onglet Km) ;
- le **carburant** restant et l'**autonomie** ;
- pour une électrique ou une hybride rechargeable : le **niveau de batterie**, l'**autonomie**, **branchée** / **en charge** ;
- la dernière **position** connue (bouton **Voir sur le plan**).

Cliquez sur **Actualiser** pour mettre à jour (rien n'est interrogé en arrière-plan). Le menu **…** permet de changer de compte ou de véhicule, ou de **Déconnecter** (les relevés déjà remontés sont conservés ; le mot de passe est effacé du trousseau si plus aucune voiture n'utilise ce compte).

Les autres marques (Kia Connect, MyPeugeot…) ont aussi des API non officielles : à demander via [§ 17](#17-signaler-un-problème-proposer-une-idée) si elles vous intéressent.

