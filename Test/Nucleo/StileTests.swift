import XCTest
import PDFKit
@testable import CurriculumNucleo

@MainActor
final class StileTests: XCTestCase {

    func json(_ d: Documento) throws -> Data {
        let e = JSONEncoder(); e.outputFormatting = [.sortedKeys]
        return try e.encode(d)
    }

    func testIQuattroTemiInclusiSiCaricano() throws {
        XCTAssertEqual(Temi.elenco().map(\.id), ["classico", "minimal", "moderno", "elegante", "fascia", "ardesia", "tecnico", "pennello"])
        for t in Temi.elenco() {
            XCTAssertFalse(Temi.css(t.id).isEmpty, "\(t.id): tema.css vuoto")
            let g = Temi.risolvi(t, Stile(tema: t.id))
            for d in Gettoni.definizioni { XCTAssertNotNil(g.valori[d.id], "\(t.id): manca il gettone \(d.id)") }
        }
    }

    func testCambiareUnGettoneNonToccaIlContenuto() throws {
        for tema in ["classico", "minimal", "moderno", "elegante", "fascia", "ardesia", "tecnico", "pennello"] {
            let base = Esempio.curriculum(tema: tema)
            let contenuto = try json(base.documento)
            let htmlBase = try Impaginatore.html(base, opzioni: OpzioniImpaginazione(fotoDisponibile: true))
            let risolti = Temi.risolvi(try Temi.carica(tema), base.stile)
            for def in Gettoni.definizioni {
                var valori: [Valore]
                switch def.tipo {
                case .scelta(let o): valori = o.map { Valore.testo($0.valore) }
                case .numero(let mn, let mx, _, _): valori = [.numero(mn), .numero(mx)]
                case .colore: valori = ["#aa2233", "#115544"]
                }
                valori.removeAll { $0 == risolti.valori[def.id] }
                for v in valori {
                    var c = base
                    let inversa = try c.applica(.impostaGettone(def.id, v))
                    XCTAssertEqual(try json(c.documento), contenuto, "\(tema)/\(def.id)=\(v): il contenuto è cambiato")
                    XCTAssertEqual(c.stile.gettoni[def.id], v)
                    let html = try Impaginatore.html(c, opzioni: OpzioniImpaginazione(fotoDisponibile: true))
                    XCTAssertNotEqual(html, htmlBase, "\(tema)/\(def.id)=\(v): il gettone non ha effetto sulla pagina")
                    try c.applica(inversa)
                    XCTAssertEqual(c, base, "\(tema)/\(def.id)=\(v): l'inversa non riporta allo stato di partenza")
                }
            }
        }
    }

    func testCambiareTemaFormatoColonneECssNonToccaIlContenuto() throws {
        var c = Esempio.curriculum(tema: "moderno")
        let contenuto = try json(c.documento)
        let lingue = c.documento.sezione(tipo: .lingue)!.id
        try c.applica(.impostaColonna(sezione: lingue, colonna: "principale"))
        try c.applica(.impostaFormato(.letter))
        try c.applica(.impostaCssAvanzato(".voce { color: red }"))
        try c.applica(.impostaTema("tecnico"))
        XCTAssertEqual(try json(c.documento), contenuto)
        XCTAssertEqual(c.stile.formato, .letter)
        let html = try Impaginatore.html(c, opzioni: OpzioniImpaginazione(fotoDisponibile: true))
        XCTAssertTrue(html.contains(".voce { color: red }"))
    }

    func testLeColonneSiAssegnanoPerSezioneENonCambianoLOrdineDiLettura() async throws {
        var c = Esempio.curriculum(tema: "moderno")
        let profilo = c.documento.sezione(tipo: .profilo)!.id
        try c.applica(.impostaColonna(sezione: profilo, colonna: "laterale"))
        let html = try Impaginatore.html(c, opzioni: OpzioniImpaginazione(fotoDisponibile: true))
        let aside = try XCTUnwrap(html.range(of: "<aside"))
        let titolo = try XCTUnwrap(html.range(of: ">Profilo<"))
        XCTAssertGreaterThan(titolo.lowerBound, aside.lowerBound, "il profilo deve stare nella colonna laterale")
        let esp = try XCTUnwrap(html.range(of: ">Esperienze lavorative<"))
        XCTAssertLessThan(esp.lowerBound, aside.lowerBound)
    }

    func testUnaVoceNonSiSpezzaMaiNeiQuattroTemiNeiDueFormati() async throws {
        for tema in ["classico", "minimal", "moderno", "elegante", "fascia", "ardesia", "tecnico", "pennello"] {
            for formato in FormatoPagina.tutti {
                var c = Esempio.lungo(tema: tema)
                c.stile.formato = formato
                let m = MotorePagina()
                try await m.carica(html: try Impaginatore.html(c, opzioni: OpzioniImpaginazione(fotoDisponibile: true)),
                                   formato: formato, foto: FotoSegnaposto.jpeg())
                let misura = try await m.impagina()
                XCTAssertGreaterThanOrEqual(misura.pagine, 2, "\(tema)/\(formato.id): il CV lungo deve occupare più pagine")
                let spezzati = try await m.blocchiSpezzati()
                XCTAssertEqual(spezzati, [], "\(tema)/\(formato.id): voci che attraversano il confine di pagina")
            }
        }
    }

    func testStringiPortaIlClassicoAUnaPagina() async throws {
        var c = Esempio.curriculum(tema: "classico")
        for tipo in [TipoSezione.premi, .pubblicazioni, .referenze, .corsi, .personalizzata, .volontariato] {
            if let s = c.documento.sezione(tipo: tipo) { try c.applica(.impostaVisibilitaSezione(s.id, false)) }
        }
        let prima = try await MotorePagina.renderizza(c, foto: FotoSegnaposto.jpeg()).misura.pagine
        XCTAssertEqual(prima, 2, "il punto di partenza deve sforare")
        let contenuto = try json(c.documento)
        let e = try await Stringi.fino(c, pagine: 1, foto: FotoSegnaposto.jpeg())
        XCTAssertEqual(e.pagine, 1)
        XCTAssertGreaterThan(e.passi, 0)
        XCTAssertEqual(try json(e.curriculum.documento), contenuto, "Stringi ha toccato il contenuto")
        let g = Temi.risolvi(try Temi.carica("classico"), e.curriculum.stile)
        XCTAssertGreaterThanOrEqual(g.numero("corpo"), 9)
        let dati = try await MotorePagina.renderizza(e.curriculum, foto: FotoSegnaposto.jpeg()).pdf
        let pdf = try XCTUnwrap(PDFDocument(data: dati))
        XCTAssertEqual(pdf.pageCount, 1)
    }

    func testStringiSiFermaAlMinimoENonPromettePiuDelPossibile() async throws {
        let c = Esempio.lungo(tema: "classico")
        let e = try await Stringi.fino(c, pagine: 1, foto: nil)
        XCTAssertGreaterThan(e.pagine, 1, "il CV lungo non può stare in una pagina")
        let g = Temi.risolvi(try Temi.carica("classico"), e.curriculum.stile)
        XCTAssertGreaterThanOrEqual(g.numero("corpo"), 9)
        XCTAssertNil(Stringi.passo(e.curriculum), "dopo il fine corsa non devono restare passi")
    }
}
