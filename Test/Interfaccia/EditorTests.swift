import XCTest

final class EditorTests: ProvaInterfaccia {

    func testSelezioneDallaStrutturaEModificaDalCampo() throws {
        avvia()
        foto("01-iniziale-chiaro")
        let r = riga("Tirocinante sviluppatrice")
        XCTAssertTrue(r.waitForExistence(timeout: 5))
        r.click()
        let ruolo = app.textFields["campo-ruolo"]
        XCTAssertTrue(ruolo.waitForExistence(timeout: 5), "l'ispettore deve mostrare il campo Ruolo")
        XCTAssertEqual(ruolo.value as? String, "Tirocinante sviluppatrice")
        foto("02-voce-selezionata-chiaro")
        ruolo.click()
        ruolo.typeKey("a", modifierFlags: .command)
        ruolo.typeText("Sviluppatrice backend")
        XCTAssertTrue(testoPagina("Sviluppatrice backend").waitForExistence(timeout: 5), "l'anteprima deve mostrare il nuovo ruolo")
        XCTAssertTrue(riga("Sviluppatrice backend").waitForExistence(timeout: 5), "la struttura deve mostrare il nuovo nome")
        foto("03-modificato-chiaro")
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(testoPagina("Tirocinante sviluppatrice").waitForExistence(timeout: 5), "annulla deve riportare il ruolo")
        XCTAssertFalse(testoPagina("Sviluppatrice backend").exists)
        app.typeKey("z", modifierFlags: [.command, .shift])
        XCTAssertTrue(testoPagina("Sviluppatrice backend").waitForExistence(timeout: 5))
    }

    func testClicSullaPaginaSelezionaLaVoce() throws {
        avvia()
        let t = testoPagina("Diploma di liceo scientifico")
        XCTAssertTrue(t.waitForExistence(timeout: 8))
        t.click()
        let titolo = app.textFields["campo-titolo"]
        XCTAssertTrue(titolo.waitForExistence(timeout: 5), "il clic sulla pagina deve selezionare la voce")
        XCTAssertEqual(titolo.value as? String, "Diploma di liceo scientifico")
        foto("04-clic-pagina-chiaro")
    }

    func testNuovaVoceRimozioneEAnnullaDallaBolla() throws {
        avvia()
        riga("Tirocinante sviluppatrice").click()
        app.typeKey("n", modifierFlags: .command)
        XCTAssertTrue(riga("Esperienza senza nome").waitForExistence(timeout: 5))
        let ruolo = app.textFields["campo-ruolo"]
        XCTAssertTrue(ruolo.waitForExistence(timeout: 5))
        ruolo.click(); ruolo.typeText("Ricercatrice")
        XCTAssertTrue(testoPagina("Ricercatrice").waitForExistence(timeout: 5))
        foto("05-nuova-voce-chiaro")
        riga("Ricercatrice").click()
        app.typeKey(.delete, modifierFlags: .command)
        XCTAssertTrue(app.buttons["Annulla"].waitForExistence(timeout: 5), "deve comparire la bolla con Annulla")
        XCTAssertTrue(NSPredicate(format: "exists == false").evaluate(with: testoPagina("Ricercatrice")) || !testoPagina("Ricercatrice").waitForExistence(timeout: 1))
        foto("06-bolla-annulla-chiaro")
        app.buttons.matching(NSPredicate(format: "label == 'Annulla'")).element(boundBy: 0).click()
        XCTAssertTrue(testoPagina("Ricercatrice").waitForExistence(timeout: 5), "Annulla dalla bolla deve riportare la voce")
    }

    func testSpostaConLaTastiera() throws {
        avvia()
        riga("Addetta al supporto tecnico").click()
        let prima = riga("Tirocinante sviluppatrice").frame.minY
        app.typeKey(.upArrow, modifierFlags: [.command, .option])
        sezione("esperienze").click()
        let ordine = id("ordine-cronologico")
        XCTAssertTrue(ordine.waitForExistence(timeout: 5))
        ordine.click()
        riga("Addetta al supporto tecnico").click()
        app.typeKey(.upArrow, modifierFlags: [.command, .option])
        let dopo = riga("Addetta al supporto tecnico").frame.minY
        let tiro = riga("Tirocinante sviluppatrice").frame.minY
        XCTAssertLessThan(dopo, tiro, "⌥⌘↑ deve portare la voce sopra l'altra (prima: \(prima))")
    }

    func testNascondiConLOcchioEPaginaSenzaLaVoce() throws {
        avvia()
        XCTAssertTrue(testoPagina("Borsa di studio per merito").waitForExistence(timeout: 8))
        let s = sezione("premi")
        XCTAssertTrue(s.waitForExistence(timeout: 5))
        s.click()
        let visibile = id("visibile")
        XCTAssertTrue(visibile.waitForExistence(timeout: 5))
        visibile.click()
        XCTAssertTrue(NSPredicate(format: "exists == false").evaluate(with: testoPagina("Borsa di studio per merito")) || !testoPagina("Borsa di studio per merito").waitForExistence(timeout: 2))
    }

    func testScuro() throws {
        avvia(aspetto: "scuro")
        riga("Tirocinante sviluppatrice").click()
        _ = app.textFields["campo-ruolo"].waitForExistence(timeout: 5)
        foto("07-selezionata-scuro")
    }
}
