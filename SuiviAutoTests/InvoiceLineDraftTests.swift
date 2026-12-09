import SwiftData
import XCTest
@testable import SuiviAuto

/// Détail de la facture dans le formulaire d'intervention (2.1).
final class InvoiceLineDraftTests: XCTestCase {
    let start = InterventionDraft.Fields(date: T.date("2026-01-01"), mileageText: "", amountText: "", operations: [],
                                         ruleKey: "")

    func batterie() -> InvoiceExtraction {
        InvoiceTextParser.parse(InvoiceFixtures.atelierBatterie, calendar: T.calendar, now: T.date("2026-12-09"))
    }

    // MARK: - Lecture d'une facture

    func testApplyFillsDetail() {
        let f = InterventionDraft.apply(batterie(), to: start, availableRuleKeys: [])
        XCTAssertEqual(f.title, "Batterie 90Ah 900A VRLA")
        XCTAssertEqual(f.kind, .reparation)
        XCTAssertEqual(f.invoiceNumber, "26100002")
        XCTAssertEqual(f.repairOrderNumber, "700002")
        XCTAssertEqual(f.amountHTText, "396,94")
        XCTAssertEqual(f.vatText, "83,36")
        XCTAssertEqual(f.invoiceLines.map(\.label), ["DEPOSE - REPOSE BATTERIE 12V", "VRLA L5 90AH 900A", "BEBAT"])
        XCTAssertEqual(f.invoiceLines.map(\.amountCents), [6_075, 33_601, 18])
        let vrla = f.invoiceLines[1]
        XCTAssertEqual(vrla.reference, "77 11 574 043")
        XCTAssertEqual(vrla.quantityText, "1")
        XCTAssertEqual(vrla.unitPriceText, "448,01")
        XCTAssertEqual(vrla.discountText, "25")
        XCTAssertEqual(vrla.amountText, "336,01")
        XCTAssertEqual(vrla.category, .piece)
        XCTAssertEqual(f.invoiceLines[0].quantityText, "0,7")
    }

    func testApplyKeepsTitleAndChosenKind() {
        var filled = start
        filled.title = "Ma batterie"
        filled.kind = .entretien
        filled.kindChosen = true
        let f = InterventionDraft.apply(batterie(), to: filled, availableRuleKeys: [])
        XCTAssertEqual(f.title, "Ma batterie")
        XCTAssertEqual(f.kind, .entretien)
    }

    func testApplyWithoutDetailKeepsFields() {
        var filled = start
        filled.invoiceNumber = "A1"
        filled.invoiceLines = [InvoiceLineDraft(label: "Pièce", amountText: "10,00")]
        let f = InterventionDraft.apply(InvoiceExtraction(amountCents: 1_000), to: filled, availableRuleKeys: [])
        XCTAssertEqual(f.invoiceNumber, "A1")
        XCTAssertEqual(f.invoiceLines.map(\.label), ["Pièce"])
        XCTAssertEqual(f.kind, .entretien)
    }

    // MARK: - Lignes

    func testNegativeAmountAndParsing() {
        let d = InvoiceLineDraft(ParsedInvoiceLine(label: "Remise", amountCents: -38, category: .autre))
        XCTAssertEqual(d.amountText, "-0,38")
        XCTAssertEqual(d.amountCents, -38)
        XCTAssertEqual(InvoiceLineDraft(label: "x", amountText: "−1,50").amountCents, -150)
        XCTAssertEqual(InvoiceLineDraft(label: "x", quantityText: "0,5").quantity, 0.5)
        XCTAssertNil(InvoiceLineDraft(label: "x", quantityText: "abc").quantity)
    }

    func testProblems() {
        XCTAssertNil(InterventionDraft.invoiceLinesProblem([InvoiceLineDraft(label: "Filtre", amountText: "14,90"),
                                                            InvoiceLineDraft()]))
        XCTAssertEqual(InterventionDraft.invoiceLinesProblem([InvoiceLineDraft(label: "Filtre", amountText: "14,9x")]),
                       "Ligne 1 de la facture : montant invalide. Exemple : 14,90")
        XCTAssertEqual(InterventionDraft.invoiceLinesProblem([InvoiceLineDraft(label: "a"),
                                                              InvoiceLineDraft(label: "b", quantityText: "deux")]),
                       "Ligne 2 de la facture : quantité invalide. Exemple : 1,5")
        XCTAssertEqual(InterventionDraft.invoiceLinesProblem([InvoiceLineDraft(label: "a", unitPriceText: "-")]),
                       "Ligne 1 de la facture : prix unitaire invalide. Exemple : 14,90")
        XCTAssertEqual(InterventionDraft.invoiceLinesProblem([InvoiceLineDraft(label: "a", discountText: "150")]),
                       "Ligne 1 de la facture : remise invalide (0 à 100 %)")
    }

    func testSubtotalsAndWarning() {
        let lines = [InvoiceLineDraft(label: "MO", category: .mainOeuvre, amountText: "60,75"),
                     InvoiceLineDraft(label: "Batterie", amountText: "336,01"),
                     InvoiceLineDraft(label: "Bebat", category: .taxe, amountText: "0,18"),
                     InvoiceLineDraft(label: "Remise", category: .autre, amountText: "-0,38")]
        XCTAssertEqual(InterventionDraft.subtotals(lines).map(\.category), [.piece, .mainOeuvre, .taxe, .autre])
        XCTAssertEqual(InterventionDraft.subtotals(lines).map(\.cents), [33_601, 6_075, 18, -38])
        XCTAssertNil(InterventionDraft.linesWarning(lines, amountHTText: "396,56"))
        XCTAssertEqual(InterventionDraft.linesWarning(lines, amountHTText: "400,00"),
                       "Les lignes (\(Money.format(cents: 39_656))) ne correspondent pas au total HT (\(Money.format(cents: 40_000)))")
        XCTAssertNil(InterventionDraft.linesWarning(lines, amountHTText: ""))
    }

    // MARK: - Enregistrement

    func testSaveReplacesExistingLines() throws {
        let ctx = try T.makeContext()
        let i = Intervention(date: T.date("2026-01-01"), mileage: 1, kind: .reparation)
        ctx.insert(i)
        for n in 0..<2 {
            let l = InvoiceLine(position: n, label: "ancienne \(n)", amountCents: 100)
            ctx.insert(l)
            l.intervention = i
        }
        try ctx.save()

        InterventionDraft.replaceInvoiceLines(of: i, with: [
            InvoiceLineDraft(reference: "A1", label: "Batterie", quantityText: "1", unitPriceText: "448,01",
                             discountText: "25", amountText: "336,01"),
            InvoiceLineDraft(),   // ligne vide : ignorée
            InvoiceLineDraft(label: "Remise", category: .autre, amountText: "-0,38"),
        ], in: ctx)
        try ctx.save()

        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<InvoiceLine>()), 2)
        let lines = i.sortedInvoiceLines
        XCTAssertEqual(lines.map(\.position), [0, 1])
        XCTAssertEqual(lines.map(\.label), ["Batterie", "Remise"])
        XCTAssertEqual(lines[0].reference, "A1")
        XCTAssertEqual(lines[0].quantity, 1)
        XCTAssertEqual(lines[0].unitPriceCents, 44_801)
        XCTAssertEqual(lines[0].discountPercent, 25)
        XCTAssertEqual(lines[0].amountCents, 33_601)
        XCTAssertEqual(lines[1].category, .autre)
        XCTAssertEqual(lines[1].amountCents, -38)

        // Formulaire rouvert : les lignes enregistrées redeviennent des brouillons identiques…
        let reopened = lines.map(InvoiceLineDraft.init)
        XCTAssertEqual(reopened.map(\.amountText), ["336,01", "-0,38"])
        // … et un enregistrement sans changement garde les mêmes lignes.
        InterventionDraft.replaceInvoiceLines(of: i, with: reopened, in: ctx)
        XCTAssertFalse(ctx.hasChanges)
        XCTAssertTrue(i.sortedInvoiceLines.first === lines.first)

        InterventionDraft.replaceInvoiceLines(of: i, with: [], in: ctx)
        try ctx.save()
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<InvoiceLine>()), 0)
    }

    func testGarageFromHeader() throws {
        let g = GarageService.makeGarage(from: InvoiceHeader(name: " Garage  des Tests ", address: "Rue 1, 7000 Mons",
                                                             phone: "065/00.00.00"))
        XCTAssertEqual(g.name, "Garage des Tests")
        XCTAssertEqual(g.address, "Rue 1, 7000 Mons")
        XCTAssertEqual(g.phone, "065/00.00.00")
    }
}
