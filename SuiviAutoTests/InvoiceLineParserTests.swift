import XCTest
@testable import SuiviAuto

final class InvoiceLineParserTests: XCTestCase {
    func line(_ reference: String = "", _ label: String, quantity: Double? = nil, unit: Int? = nil, discount: Double? = nil,
              amount: Int?, _ category: InvoiceLineCategory) -> ParsedInvoiceLine {
        ParsedInvoiceLine(reference: reference, label: label, quantity: quantity, unitPriceCents: unit,
                          discountPercent: discount, amountCents: amount, category: category)
    }

    func testAtelierReprog() {
        let t = InvoiceLineParser.parse(InvoiceFixtures.atelierReprog)
        XCTAssertEqual(t.sectionTitle, "blocage adblue - reprog pour deblocage")
        XCTAssertEqual(t.lines, [
            line("", "CTRL FCTIONNEL CALCULATEURS", quantity: 0.30, unit: 10_413, amount: 3_124, .mainOeuvre),
            line("0145", "ESSAI VEHICULE", quantity: 0.30, unit: 9_545, amount: 2_864, .mainOeuvre),
            line("1999", "REPROG CALCULATEUR", quantity: 0.20, unit: 8_678, amount: 1_736, .mainOeuvre),
            line("", "Remise", amount: -38, .autre),
        ])
        // « 0311 » et « 3 » ne deviennent ni des lignes ni des montants.
        XCTAssertFalse(t.lines.contains { [311, 300, 3].contains($0.amountCents ?? 0) })
        XCTAssertEqual(t.lines.compactMap(\.amountCents).reduce(0, +), 7_686)
    }

    func testAtelierBatterie() {
        let t = InvoiceLineParser.parse(InvoiceFixtures.atelierBatterie)
        XCTAssertEqual(t.sectionTitle, "Batterie 90Ah 900A VRLA")
        XCTAssertEqual(t.lines, [
            line("A1XQ", "DEPOSE - REPOSE BATTERIE 12V", quantity: 0.70, unit: 8_678, amount: 6_075, .mainOeuvre),
            line("77 11 574 043", "VRLA L5 90AH 900A", quantity: 1, unit: 44_801, discount: 25, amount: 33_601, .piece),
            line("", "BEBAT", quantity: 1, unit: 18, amount: 18, .taxe),
        ])
    }

    func testFrancaise() {
        let t = InvoiceLineParser.parse(InvoiceFixtures.francaise)
        XCTAssertNil(t.sectionTitle)
        XCTAssertEqual(t.lines, [
            line("", "Huile moteur 5W30", quantity: 4.5, unit: 1_380, amount: 6_210, .piece),
            line("", "Filtre à huile", quantity: 1, unit: 1_490, amount: 1_490, .piece),
            line("", "Main d'oeuvre vidange", quantity: 0.5, unit: 8_000, amount: 4_000, .mainOeuvre),
        ])
    }

    func testNoRecognizableTable() {
        XCTAssertEqual(InvoiceLineParser.parse("Merci de votre visite\nTotal TTC 120,00 €").lines, [])
        XCTAssertEqual(InvoiceLineParser.parse("").lines, [])
        XCTAssertNil(InvoiceLineParser.parse("Désignation   Montant").sectionTitle)
        // Tableau sans fin : les lignes s'arrêtent à la fin du texte, sans plantage.
        XCTAssertEqual(InvoiceLineParser.parse("Désignation   Montant\nPlaquettes AV   89,00").lines,
                       [line("", "Plaquettes AV", amount: 8_900, .piece)])
    }

    func testGroupedReferenceAndSplitAmount() {
        let t = InvoiceLineParser.parse("""
        Référence   Description   Prix   Montant
        82 00 123 456   FILTRE A AIR   20,00
        18,00
        -0,02
        3
        TOTAL HT   18,00
        """)
        XCTAssertEqual(t.lines, [line("82 00 123 456", "FILTRE A AIR", unit: 2_000, amount: 1_800, .piece),
                                 line("", "Remise", amount: -2, .autre)])
    }

    func testDiscountWithPercentSign() {
        let t = InvoiceLineParser.parse("Désignation   Qté   P.U.   Remise   Montant\nPneu 205/55 R16   2   100,00   10 %   180,00")
        XCTAssertEqual(t.lines, [line("", "Pneu 205/55 R16", quantity: 2, unit: 10_000, discount: 10, amount: 18_000, .piece)])
    }

    func testThousandsSeparatorInLastColumn() {
        let t = InvoiceLineParser.parse("Désignation   Qté   Montant\nKit embrayage   1   1 250,00 €\nTotal HT   1 250,00")
        XCTAssertEqual(t.lines, [line("", "Kit embrayage", quantity: 1, amount: 125_000, .piece)])
    }

    func testCategories() {
        let cases: [(String, InvoiceLineCategory)] = [
            ("BEBAT", .taxe), ("Recupel", .taxe), ("Éco-participation", .taxe), ("Taxe environnementale", .taxe),
            ("Main d'œuvre", .mainOeuvre), ("MO mécanique", .mainOeuvre), ("Dépose repose", .mainOeuvre),
            ("Forfait vidange", .mainOeuvre), ("Équilibrage 4 roues", .mainOeuvre), ("CTRL FCTIONNEL", .mainOeuvre),
            ("Plaquettes de frein", .piece), ("Disque", .piece), ("Moteur d'essuie-glace", .piece),
        ]
        for (label, expected) in cases { XCTAssertEqual(InvoiceLineParser.category(for: label), expected, label) }
    }

    func testSumWarning() {
        let reprog = InvoiceLineParser.parse(InvoiceFixtures.atelierReprog).lines
        XCTAssertNil(InvoiceLineParser.warning(lines: reprog, amountHTCents: 7_686))   // remise -0,38 comprise
        XCTAssertEqual(InvoiceLineParser.warning(lines: reprog, amountHTCents: 7_724),
                       "Les lignes (\(Money.format(cents: 7_686))) ne correspondent pas au total HT (\(Money.format(cents: 7_724)))")
        let batterie = InvoiceLineParser.parse(InvoiceFixtures.atelierBatterie).lines
        XCTAssertNil(InvoiceLineParser.warning(lines: batterie, amountHTCents: 39_694))
        XCTAssertNil(InvoiceLineParser.warning(lines: batterie, amountHTCents: 39_699))   // écart ≤ 0,05 €
        XCTAssertNil(InvoiceLineParser.warning(lines: [], amountHTCents: 100))
        XCTAssertNil(InvoiceLineParser.warning(lines: batterie, amountHTCents: nil))
    }
}
