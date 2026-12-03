import XCTest
@testable import CurriculumNucleo

final class EsameTests: XCTestCase {

    override func setUp() { Lingue.interfaccia = "it" }

    func testoPulito(_ c: Curriculum) -> String {
        var righe: [String] = []
        let l = c.documento.lingua
        for s in c.documento.sezioni where s.visibile {
            if s.tipo != .intestazione { righe.append(s.titolo(lingua: l)) }
            for v in s.voci where v.visibile {
                righe += v.campi.values.compactMap { $0.testo(lingua: l) }
                righe += v.elencoTesti("punti", lingua: l)
                righe += (v.campi["elementi"]?.elenco ?? []).compactMap { $0.oggetto?["nome"]?.testo(lingua: l) }
            }
        }
        if let v = c.documento.sezione(tipo: .intestazione)?.voci.first {
            righe.insert("\(v.testo("nome") ?? "") \(v.testo("cognome") ?? "")", at: 0)
        }
        return righe.joined(separator: "\n")
    }

    let misureBuone: [String: Any] = ["pagine": 1, "riempimento": 0.9, "altezzaPagina": 842.0, "intestazione": 120.0,
                                      "foto": [90.0, 110.0], "caratteriRiga": 90, "fuori": [String]()]

    func esame(_ c: Curriculum, testo: String? = nil, misure: [String: Any]? = nil, foto: Bool = true) -> EsitoEsame {
        Esame.valuta(c, testoPDF: testo ?? testoPulito(c), misure: misure ?? misureBuone, haFoto: foto)
    }

    func chiavi(_ e: EsitoEsame) -> Set<String> { Set(e.rilievi.map { $0.id.components(separatedBy: ".")[1] }) }

    func testEsempioPulitoNonHaErrori() {
        var c = Esempio.curriculum()
        c.documento.paese = "IT"
        let e = esame(c)
        XCTAssertFalse(e.rilievi.contains { $0.gravita == .errore }, "\(e.rilievi.map(\.messaggio))")
        XCTAssertGreaterThanOrEqual(e.punteggio, 85)
    }

    func testCompletezza() {
        var c = Esempio.curriculum()
        c.documento.sezioni.removeAll { $0.tipo == .contatti || $0.tipo == .profilo || $0.tipo == .competenze }
        let k = chiavi(esame(c))
        XCTAssertTrue(k.isSuperset(of: ["email", "telefono", "profilo", "competenze"]), "\(k)")
    }

    func testContenuto() {
        var c = Esempio.curriculum()
        let i = c.documento.sezioni.firstIndex { $0.tipo == .esperienze }!
        c.documento.sezioni[i].voci[0].campi["punti"] = .elenco([.testo("Mi sono occupato di varie attività"), .testo("Clienti"),
                                                                 .testo("Assistenza ai clienti del negozio."), .testo("Gestione  ordini")])
        c.documento.sezioni[i].voci[1].campi["descrizione"] = nil
        c.documento.sezioni[i].voci[1].campi["fine"] = .data(DataCV(anno: 2020, mese: 1))
        let k = chiavi(esame(c))
        XCTAssertTrue(k.contains("verbo-debole"), "\(k)")
        XCTAssertTrue(k.contains { $0.hasPrefix("punto-corto") }, "\(k)")
        XCTAssertTrue(k.contains("numeri"), "\(k)")
        XCTAssertTrue(k.contains("punteggiatura"), "\(k)")
        XCTAssertTrue(k.contains("spazi"), "\(k)")
        XCTAssertTrue(k.contains("date-invertite"), "\(k)")
    }

    func testEmailPocoProfessionale() {
        var c = Esempio.curriculum()
        let i = c.documento.sezioni.firstIndex { $0.tipo == .contatti }!
        c.documento.sezioni[i].voci[0].campi["email"] = "xXbello1987Xx@example.com"
        XCTAssertTrue(chiavi(esame(c)).contains("email"))
    }

    func testATSEmailIllegibileENomeAttaccato() {
        let c = Esempio.curriculum()
        let testo = testoPulito(c).replacingOccurrences(of: "elena.brambilla@example.com", with: "elena.brambilla@example.comTelefono")
            .replacingOccurrences(of: "Elena Brambilla", with: "ElenaBrambilla")
            .components(separatedBy: "\n").filter { $0 != "Elena" && $0 != "Brambilla" }.joined(separator: "\n")
        let k = chiavi(esame(c, testo: testo))
        XCTAssertTrue(k.contains("nome-attaccato"), "\(k)")
        let vuoto = esame(c, testo: "")
        XCTAssertTrue(chiavi(vuoto).contains("vuoto"))
        XCTAssertLessThanOrEqual(vuoto.punteggio, 74)
    }

    func testColonneMescolate() {
        let c = Esempio.curriculum()
        var righe = testoPulito(c).components(separatedBy: "\n")
        let p = righe.firstIndex(of: "Profilo")!
        let testoProfilo = righe.remove(at: p + 1)
        let f = righe.firstIndex(of: "Formazione")!
        righe.insert(testoProfilo, at: f + 1)
        XCTAssertTrue(chiavi(esame(c, testo: righe.joined(separator: "\n"))).contains("ordine"))
        XCTAssertFalse(chiavi(esame(c)).contains("ordine"))
    }

    func testImpaginazione() {
        var c = Esempio.curriculum()
        c.documento.paese = "US"
        var m = misureBuone
        m["pagine"] = 3; m["riempimento"] = 0.1; m["intestazione"] = 300.0; m["caratteriRiga"] = 130
        let k = chiavi(esame(c, misure: m))
        XCTAssertTrue(k.isSuperset(of: ["pagine", "ultima-vuota", "intestazione", "righe-lunghe"]), "\(k)")
    }

    func testStandardPaese() {
        var c = Esempio.curriculum()
        c.documento.paese = "US"
        let e = esame(c)
        let k = chiavi(e)
        XCTAssertTrue(k.isSuperset(of: ["foto", "nascita", "formato"]), "\(k)")
        XCTAssertEqual(e.rilievi.first { $0.id.hasPrefix("paese.formato") }?.correzione, .formato(StandardPaese.di("US").formato))
        XCTAssertFalse(chiavi(esame(c, foto: false)).contains("foto"))
        c.documento.paese = "IT"
        let haConsenso = c.documento.sezioni.contains { $0.tipo == .consenso && $0.visibile && !$0.voci.isEmpty }
        XCTAssertEqual(chiavi(esame(c)).contains("consenso"), !haConsenso)
    }

    func testTitoloCreativo() {
        var c = Esempio.curriculum()
        let i = c.documento.sezioni.firstIndex { $0.tipo == .esperienze }!
        c.documento.sezioni[i].titolo = .testo("Il mio viaggio")
        let e = esame(c)
        let r = e.rilievi.first { $0.id.hasPrefix("ats.titolo-") }
        XCTAssertNotNil(r)
        XCTAssertEqual(r?.correzione, .titoloStandard(sezione: c.documento.sezioni[i].id))
    }

    func testContrasto() {
        XCTAssertEqual(Esame.Regole.contrasto("#000000", "#ffffff")!, 21, accuracy: 0.01)
        XCTAssertLessThan(Esame.Regole.contrasto("#cccccc", "#ffffff")!, 2)
    }
}

final class TraduzioniTests: XCTestCase {
    func testLaTabellaSiCaricaEInterpretaIContesti() {
        XCTAssertGreaterThan(Lingue.tabella.count, 400)
        XCTAssertEqual(TL("Esperienze lavorative", "en"), "Work Experience")
        XCTAssertEqual(TL("Esperienze lavorative", "de"), "Berufserfahrung")
        XCTAssertEqual(TL("Annulla|rinuncia", "en"), "Cancel")
        XCTAssertEqual(TL("Annulla|rinuncia", "it"), "Annulla")
        XCTAssertEqual(TL("Nome|persona", "it"), "Nome")
        XCTAssertEqual(TL("Testo che non c'è", "fr"), "Testo che non c'è")
    }
}
