import AppKit
import XCTest
@testable import SuiviAuto

final class MaintenanceOperationTests: XCTestCase {
    func testNewOperationsAreInsertedBeforeAutreWithoutChangingOldCodes() {
        XCTAssertEqual(MaintenanceOperation.allCases.map(\.rawValue), [
            "vidange", "courroie", "liquideFrein", "freins", "filtres", "pneus", "controleTechnique",
            "batterie", "diagnostic", "climatisation", "embrayage", "echappement", "amortisseurs", "geometrie",
            "essuieGlaces", "eclairage", "adblue", "autre",
        ])
        // Les codes enregistrés par la 2.0 se relisent à l'identique.
        XCTAssertEqual(MaintenanceOperation.decode("vidange,filtres,pneus,autre"), [.vidange, .filtres, .pneus, .autre])
        XCTAssertEqual(MaintenanceOperation.encode([.autre, .batterie, .vidange]), "vidange,batterie,autre")
    }

    func testEveryOperationHasALabelAndAnExistingSymbol() {
        for op in MaintenanceOperation.allCases {
            XCTAssertFalse(op.label.isEmpty, op.rawValue)
            XCTAssertNotNil(NSImage(systemSymbolName: op.symbol, accessibilityDescription: nil), "\(op.rawValue) : \(op.symbol)")
        }
        XCTAssertEqual(Set(MaintenanceOperation.allCases.map(\.label)).count, MaintenanceOperation.allCases.count)
    }

    func testDetectNewOperations() {
        let cases: [(String, [MaintenanceOperation])] = [
            ("Remplacement batterie 70Ah", [.batterie]),
            ("Diagnostic électronique", [.diagnostic]),
            ("CTRL FCTIONNEL CALCULATEURS", [.diagnostic]),
            ("Reprogrammation calculateur moteur", [.diagnostic]),
            ("Recharge climatisation", [.climatisation]),
            ("Recharge gaz", [.climatisation]),
            ("Kit embrayage + volant moteur", [.embrayage]),
            ("Disque d'embrayage", [.embrayage]),
            ("Silencieux arrière", [.echappement]),
            ("Nettoyage FAP", [.echappement]),
            ("Catalyseur", [.echappement]),
            ("2 amortisseurs AV", [.amortisseurs]),
            ("Géométrie", [.geometrie]),
            ("Parallélisme", [.geometrie]),
            ("2 pneus + parallélisme", [.pneus, .geometrie]),
            ("Balais d'essuie-glace", [.essuieGlaces]),
            ("Ampoule H7", [.eclairage]),
            ("Réglage des phares", [.eclairage]),
            ("Feu arrière gauche", [.eclairage]),
            ("Blocage AdBlue", [.adblue]),
            ("Réservoir Ad Blue", [.adblue]),
        ]
        for (text, expected) in cases {
            XCTAssertEqual(MaintenanceOperation.detect(in: text), expected, text)
        }
    }

    func testNewOperationsAvoidFalsePositives() {
        let cases: [(String, [MaintenanceOperation])] = [
            ("Coupe-feu", []),
            ("Feuille de soins", []),
            ("Contrôle", []),
            ("Pneus été", [.pneus]),
        ]
        for (text, expected) in cases {
            XCTAssertEqual(MaintenanceOperation.detect(in: text), expected, text)
        }
    }

    func testDetectOnInventedInvoices() {
        XCTAssertEqual(MaintenanceOperation.detect(in: InvoiceFixtures.atelierReprog), [.diagnostic, .adblue])
        XCTAssertEqual(MaintenanceOperation.detect(in: InvoiceFixtures.atelierBatterie), [.batterie])
        XCTAssertEqual(MaintenanceOperation.detect(in: InvoiceFixtures.francaise), [.vidange, .filtres])
    }
}
