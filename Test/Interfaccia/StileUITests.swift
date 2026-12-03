import XCTest

final class StileUITests: ProvaInterfaccia {

    func apriStile() {
        schedaStile().click()
        XCTAssertTrue(id("stile-formatoDate").waitForExistence(timeout: 5), "l'ispettore Stile deve mostrare i gettoni")
    }

    func schedaStile() -> XCUIElement {
        let q = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Stile' OR title == 'Stile'")).matching(NSPredicate(format: "elementType == %d OR elementType == %d", XCUIElement.ElementType.radioButton.rawValue, XCUIElement.ElementType.button.rawValue))
        let e = q.firstMatch
        XCTAssertTrue(e.waitForExistence(timeout: 5), "scheda Stile")
        return e
    }

    func scegli(_ identificatore: String, _ voce: String) {
        let p = id(identificatore)
        XCTAssertTrue(p.waitForExistence(timeout: 5), identificatore)
        p.click()
        let m = app.menuItems[voce]
        XCTAssertTrue(m.waitForExistence(timeout: 5), "voce di menu «\(voce)»")
        m.click()
    }

    func testGettoneCambiaLaPaginaESiAnnulla() throws {
        avvia()
        apriStile()
        foto("10-stile-chiaro")
        XCTAssertTrue(testoPagina("03/2026 – in corso").waitForExistence(timeout: 8))
        let ripristina = id("ripristina-tema")
        XCTAssertFalse(ripristina.isEnabled, "senza scelte non c'è niente da ripristinare")
        scegli("stile-formatoDate", "Marzo 2025")
        XCTAssertTrue(testoPagina("Marzo 2026 – in corso").waitForExistence(timeout: 8), "la pagina deve usare il nuovo formato")
        XCTAssertTrue(ripristina.isEnabled)
        foto("11-formato-date-chiaro")
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(testoPagina("03/2026 – in corso").waitForExistence(timeout: 8))
        XCTAssertFalse(ripristina.isEnabled)
        app.typeKey("z", modifierFlags: [.command, .shift])
        XCTAssertTrue(testoPagina("Marzo 2026 – in corso").waitForExistence(timeout: 8))
        ripristina.click()
        XCTAssertTrue(testoPagina("03/2026 – in corso").waitForExistence(timeout: 8))
        XCTAssertFalse(ripristina.isEnabled)
    }

    func testPagineVoluteAdattanoIlCV() throws {
        avvia()
        apriStile()
        let pagine = id("stile-pagine")
        XCTAssertTrue(pagine.waitForExistence(timeout: 8))
        pagine.radioButtons["1"].click()
        XCTAssertTrue(id("pagine-fattore").waitForExistence(timeout: 8) || id("pagine-avviso").exists,
                      "scelta una pagina, il CV si adatta o avvisa che non ci sta")
        XCTAssertFalse(id("ripristina-tema").isEnabled, "le pagine non sono una scelta di stile da ripristinare")
        foto("12-pagine-chiaro")
        app.typeKey("z", modifierFlags: .command)
        XCTAssertFalse(id("pagine-fattore").waitForExistence(timeout: 3), "un annulla torna alle pagine libere")
    }

    func testTemaModernoEColonne() throws {
        avvia()
        apriStile()
        scegli("stile-tema", "Moderno")
        XCTAssertTrue(id("colonna-lingue").waitForExistence(timeout: 8), "con la barra laterale compaiono le colonne")
        foto("13-moderno-chiaro")
        scegli("stile-tema", "Tecnico")
        let sparita = NSPredicate(format: "exists == false")
        expectation(for: sparita, evaluatedWith: id("colonna-lingue"))
        waitForExpectations(timeout: 8)
        foto("14-tecnico-chiaro")
    }

    func testStileScuro() throws {
        avvia(aspetto: "scuro")
        schedaStile().click()
        XCTAssertTrue(id("stile-formatoDate").waitForExistence(timeout: 5))
        foto("15-stile-scuro")
    }
}
