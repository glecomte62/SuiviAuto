import XCTest
@testable import SuiviAuto

final class InterventionClassifierTests: XCTestCase {
    func testKind() {
        let cases: [([MaintenanceOperation], InterventionKind)] = [
            ([], .entretien),
            ([.vidange], .entretien),
            ([.vidange, .filtres, .courroie, .liquideFrein], .entretien),
            ([.pneus], .pneus),
            ([.pneus, .geometrie], .pneus),
            ([.controleTechnique], .controleTechnique),
            ([.batterie], .reparation),
            ([.diagnostic, .adblue], .reparation),
            ([.vidange, .freins], .reparation),
            ([.vidange, .pneus], .reparation),
            ([.geometrie], .reparation),
            ([.autre], .reparation),
        ]
        for (ops, expected) in cases {
            XCTAssertEqual(InterventionClassifier.kind(for: ops), expected, "\(ops)")
        }
    }

    func testTitleFromSingleOperation() {
        let expected: [MaintenanceOperation: String] = [
            .batterie: "Remplacement batterie", .diagnostic: "Diagnostic électronique",
            .climatisation: "Entretien climatisation", .embrayage: "Remplacement embrayage",
            .echappement: "Échappement", .amortisseurs: "Remplacement amortisseurs",
            .geometrie: "Géométrie / parallélisme", .essuieGlaces: "Essuie-glaces",
            .eclairage: "Éclairage", .adblue: "Système AdBlue",
            .vidange: "Vidange", .pneus: "Pneumatiques", .controleTechnique: "Contrôle technique",
        ]
        for (op, title) in expected {
            XCTAssertEqual(InterventionClassifier.title(operations: [op], sectionTitle: nil), title, op.rawValue)
        }
    }

    func testTitleEmptyForNoneOrSeveralOperations() {
        XCTAssertEqual(InterventionClassifier.title(operations: [], sectionTitle: nil), "")
        XCTAssertEqual(InterventionClassifier.title(operations: [.vidange, .filtres], sectionTitle: nil), "")
        XCTAssertEqual(InterventionClassifier.title(operations: [.batterie], sectionTitle: "   "), "Remplacement batterie")
    }

    func testSectionTitleWinsAndIsCleaned() {
        XCTAssertEqual(InterventionClassifier.title(operations: [.diagnostic, .adblue],
                                                    sectionTitle: "  blocage adblue -   reprog pour deblocage "),
                       "Blocage adblue - reprog pour deblocage")
        XCTAssertEqual(InterventionClassifier.title(operations: [.batterie], sectionTitle: "Batterie 90Ah 900A VRLA"),
                       "Batterie 90Ah 900A VRLA")
    }
}
