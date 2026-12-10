import Foundation

/// Page officielle où vérifier les campagnes de rappel d'une voiture avec son VIN.
/// Les constructeurs n'ont pas d'API publique : on ouvre leur page et le VIN est copié pour être collé.
/// Adresses vérifiées le 2026-12-10 ; sans page connue, on renvoie vers RappelConso (recherche par marque).
struct RecallCheck: Equatable {
    let url: URL
    /// Nom affiché dans le menu (« Renault », « RappelConso »).
    let site: String
    /// Vrai si la page accepte le VIN (on le copie alors avant de l'ouvrir).
    let acceptsVIN: Bool

    static let rappelConso = RecallCheck(url: URL(string: "https://rappel.conso.gouv.fr/")!,
                                         site: "RappelConso", acceptsVIN: false)

    private static let pages: [String: [Country: String]] = [
        "renault": [.fr: "https://www.renault.fr/rappel-renault.html"],
        "dacia": [.fr: "https://www.dacia.fr/rappel-dacia.html"],
        "kia": [.fr: "https://www.kia.com/fr/services/maintenance/rappels/",
                .be: "https://www.kia.com/be/fr/services/service-et-entretien/rappels/"],
        "toyota": [.fr: "https://www.toyota.fr/votre-toyota/entretien/campagnes-de-rappel"],
        "volkswagen": [.fr: "https://www.volkswagen.fr/fr/entretenir-ma-volkswagen/action-de-rappel.html"],
    ]

    private static let aliases: [String: String] = ["vw": "volkswagen"]

    /// Page du constructeur pour ce pays, sinon sa page française, sinon RappelConso.
    static func page(brand: String, country: Country) -> RecallCheck {
        let name = BrandCatalog.shared.entry(for: brand)?.name ?? brand
        let key = LogoCatalog.key(name)
        let canonical = aliases[key] ?? key
        guard let urls = pages[canonical], let string = urls[country] ?? urls[.fr], let url = URL(string: string)
        else { return rappelConso }
        // La page Volkswagen liste les campagnes, sans champ VIN commun.
        return RecallCheck(url: url, site: name, acceptsVIN: canonical != "volkswagen")
    }
}
