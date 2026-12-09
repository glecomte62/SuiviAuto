import Foundation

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
