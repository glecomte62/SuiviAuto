import Foundation

struct LogoEntry: Equatable {
    /// Nom de l'image dans Assets.xcassets.
    let asset: String
    /// Nom affiché.
    let name: String
    let aliases: [String]
    /// Nom ou alias trop court ou ambigu (« AG », « ING », « April ») : reconnu quand c'est toute la valeur
    /// (`entry(for:)`) ou dans une valeur annoncée par un libellé, jamais cherché dans un texte libre.
    var exactOnly: Set<String> = []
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
    /// `includingExactOnly` : cherche aussi les alias ambigus (texte déjà annoncé par un libellé).
    func entry(foundIn text: String, includingExactOnly: Bool = false) -> LogoEntry? {
        let haystack = " " + MaintenanceOperation.fold(text) + " "
        var best: (offset: Int, length: Int, entry: LogoEntry)?
        for e in entries {
            for alias in [e.name] + e.aliases where includingExactOnly || !e.exactOnly.contains(alias) {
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
        .init(asset: "insurer-april", name: "April", aliases: [], exactOnly: ["April"]),
        .init(asset: "insurer-thelem", name: "Thélem", aliases: ["Thélem Assurances"]),
        .init(asset: "insurer-mutuelle-de-poitiers", name: "Mutuelle de Poitiers", aliases: []),
        .init(asset: "insurer-mapa", name: "MAPA", aliases: []),
        .init(asset: "insurer-macsf", name: "MACSF", aliases: []),
        .init(asset: "insurer-credit-mutuel", name: "Assurances du Crédit Mutuel", aliases: ["Crédit Mutuel", "ACM", "CIC"], exactOnly: ["ACM", "CIC"]),
        .init(asset: "insurer-bpce", name: "BPCE Assurances", aliases: ["Banque Populaire", "Caisse d'Épargne"]),
        .init(asset: "insurer-lcl", name: "LCL", aliases: []),
        .init(asset: "insurer-sogessur", name: "Sogessur", aliases: ["Société Générale Assurances"]),
        .init(asset: "insurer-euro-assurance", name: "Euro-Assurance", aliases: []),
        .init(asset: "insurer-swisslife", name: "Swiss Life", aliases: []),
        // Belgique
        .init(asset: "insurer-ag-insurance", name: "AG Insurance", aliases: ["AG", "BNP Paribas Fortis"], exactOnly: ["AG"]),
        .init(asset: "insurer-ethias", name: "Ethias", aliases: []),
        .init(asset: "insurer-kbc", name: "KBC Assurances", aliases: ["KBC", "KBC Verzekeringen"]),
        .init(asset: "insurer-belfius", name: "Belfius Assurances", aliases: ["Belfius"]),
        .init(asset: "insurer-dvv", name: "DVV", aliases: ["Les AP", "DVV Verzekeringen"]),
        .init(asset: "insurer-p-and-v", name: "P&V", aliases: ["P&V Assurances"], exactOnly: ["P&V"]),
        .init(asset: "insurer-vivium", name: "Vivium", aliases: []),
        .init(asset: "insurer-baloise", name: "Baloise", aliases: ["Baloise Insurance", "Helvetia"]),
        .init(asset: "insurer-federale", name: "Fédérale Assurance", aliases: ["Federale Verzekering", "Les Assurances Fédérales"]),
        .init(asset: "insurer-corona-direct", name: "Corona Direct", aliases: []),
        .init(asset: "insurer-yuzzu", name: "Yuzzu", aliases: []),
        .init(asset: "insurer-touring", name: "Touring Assurances", aliases: ["Touring"]),
        .init(asset: "insurer-argenta", name: "Argenta", aliases: []),
        .init(asset: "insurer-fidea", name: "Fidea", aliases: []),
        .init(asset: "insurer-ing", name: "ING", aliases: ["ING Assurances"], exactOnly: ["ING"]),
        .init(asset: "insurer-crelan", name: "Crelan", aliases: []),
    ])

    static func logoName(for insurer: String) -> String? { shared.entry(for: insurer)?.asset }
}
