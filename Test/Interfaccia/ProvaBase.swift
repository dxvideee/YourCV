import XCTest

class ProvaInterfaccia: XCTestCase {
    var app: XCUIApplication!

    func avvia(aspetto: String = "chiaro") {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--banco", "--aspetto=\(aspetto)"]
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 20))
        sleep(4)
    }

    func foto(_ nome: String) {
        let a = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        a.name = nome; a.lifetime = .keepAlways; add(a)
    }

    var pagina: XCUIElement { app.webViews.firstMatch }
    func testoPagina(_ t: String) -> XCUIElement { pagina.staticTexts[t].firstMatch }
    func riga(_ t: String) -> XCUIElement { app.outlines.staticTexts[t].firstMatch }
    func id(_ i: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: i).firstMatch }
    func sezione(_ tipo: String) -> XCUIElement { id("sezione-\(tipo)") }
}
