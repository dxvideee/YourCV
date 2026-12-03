import XCTest
@testable import CurriculumNucleo

final class ModelloTests: XCTestCase {

    func riferimento(_ nome: String) -> URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Riferimento").appendingPathComponent(nome)
    }

    func cartellaTemporanea() throws -> URL {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("cv-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }

    var base: Curriculum { Esempio.curriculum() }

    func provaInversa(_ op: Operazione, cambia: Bool = true, in c: Curriculum? = nil,
                      file: StaticString = #filePath, line: UInt = #line) throws {
        var curr = c ?? base
        let prima = curr
        let inversa = try curr.applica(op)
        if cambia { XCTAssertNotEqual(curr, prima, "L'operazione \(op) non ha cambiato niente", file: file, line: line) }
        let rifacimento = try curr.applica(inversa)
        XCTAssertEqual(curr, prima, "L'inversa di \(op) non riporta al punto di partenza", file: file, line: line)
        var di_nuovo = prima
        try di_nuovo.applica(op)
        var rifatto = curr
        try rifatto.applica(rifacimento)
        XCTAssertEqual(rifatto, di_nuovo, "Ripetere dopo annullare non dà lo stesso risultato di \(op)", file: file, line: line)
    }

    func testOgniOperazioneHaLaSuaInversa() throws {
        let c = base
        let sezEsp = c.documento.sezione(tipo: .esperienze)!
        let sezForm = c.documento.sezione(tipo: .formazione)!
        let voceEsp = sezEsp.voci[0]
        let nuovaVoce = Voce(campi: ["ruolo": "Prova", "datore": "Azienda"])
        let nuovaSezione = Sezione(tipo: .personalizzata, titolo: "Extra", voci: [Voce(campi: ["titolo": "A"])])

        try provaInversa(.inserisciSezione(nuovaSezione, indice: 3))
        try provaInversa(.rimuoviSezione(sezEsp.id))
        try provaInversa(.spostaSezione(sezEsp.id, indice: 0))
        try provaInversa(.impostaTitoloSezione(sezEsp.id, "Lavoro"))
        try provaInversa(.impostaTitoloSezione(sezEsp.id, .tradotto(["it": "Lavoro", "en": "Jobs"])))
        try provaInversa(.impostaVisibilitaSezione(sezEsp.id, false))
        try provaInversa(.impostaOrdineCronologico(sezEsp.id, false))
        try provaInversa(.inserisciVoce(sezione: sezEsp.id, nuovaVoce, indice: 1))
        try provaInversa(.rimuoviVoce(voceEsp.id))
        try provaInversa(.spostaVoce(voceEsp.id, sezione: sezEsp.id, indice: 1))
        try provaInversa(.spostaVoce(voceEsp.id, sezione: sezForm.id, indice: 0))
        try provaInversa(.impostaCampo(voce: voceEsp.id, campo: "ruolo", valore: "Nuovo ruolo"))
        try provaInversa(.impostaCampo(voce: voceEsp.id, campo: "ruolo", valore: nil))
        try provaInversa(.impostaCampo(voce: voceEsp.id, campo: "nuovo", valore: "x"))
        try provaInversa(.impostaCampo(voce: voceEsp.id, campo: "inizio", valore: .data(DataCV(anno: 2020, mese: 1))))
        try provaInversa(.impostaCampo(voce: voceEsp.id, campo: "punti", valore: ["a", "b"]))
        try provaInversa(.impostaVisibilitaVoce(voceEsp.id, false))
        try provaInversa(.impostaTema("pennello"))
        try provaInversa(.impostaGettone("accento", "#ff0000"))
        try provaInversa(.impostaGettone("accento", nil), cambia: false)
        try provaInversa(.impostaColonna(sezione: sezEsp.id, colonna: "laterale"))
        try provaInversa(.impostaCssAvanzato("body { color: red }"))
        try provaInversa(.impostaFormato(.letter))
        try provaInversa(.ripristinaDocumento(Documento(sezioni: [])))
        try provaInversa(.ripristinaStile(Stile(tema: "pennello", gettoni: ["x": 1])))
        try provaInversa(.gruppo("Prova", [
            .impostaCampo(voce: voceEsp.id, campo: "ruolo", valore: "A"),
            .impostaCampo(voce: voceEsp.id, campo: "ruolo", valore: "B"),
            .spostaSezione(sezEsp.id, indice: 0),
            .impostaTema("pennello"),
        ]))
    }

    func testRimozioneDiSezioneConColonnaRipristinaAncheLaColonna() throws {
        var c = base
        let sez = c.documento.sezione(tipo: .lingue)!
        try c.applica(.impostaColonna(sezione: sez.id, colonna: "laterale"))
        try provaInversa(.rimuoviSezione(sez.id), in: c)
    }

    func testOperazioniNonValideLasciannoTuttoCom_era() throws {
        var c = base
        let prima = c
        XCTAssertThrowsError(try c.applica(.rimuoviSezione(UUID())))
        XCTAssertThrowsError(try c.applica(.rimuoviVoce(UUID())))
        XCTAssertThrowsError(try c.applica(.spostaSezione(c.documento.sezioni[0].id, indice: 99)))
        XCTAssertThrowsError(try c.applica(.inserisciSezione(Sezione(tipo: .profilo), indice: -1)))
        XCTAssertThrowsError(try c.applica(.impostaCampo(voce: UUID(), campo: "a", valore: "b")))
        let prof = c.documento.sezione(tipo: .profilo)!
        XCTAssertThrowsError(try c.applica(.inserisciVoce(sezione: prof.id, Voce(), indice: 1)))
        let esp = c.documento.sezione(tipo: .esperienze)!
        XCTAssertThrowsError(try c.applica(.spostaVoce(esp.voci[0].id, sezione: esp.id, indice: 50)))
        XCTAssertEqual(c, prima)
        XCTAssertThrowsError(try c.applica(.gruppo("x", [
            .impostaTema("pennello"),
            .rimuoviVoce(UUID()),
        ])))
        XCTAssertEqual(c, prima)
    }

    func testICampiVuotiNonSiSalvano() throws {
        var c = base
        let v = c.documento.sezione(tipo: .esperienze)!.voci[0]
        try c.applica(.impostaCampo(voce: v.id, campo: "ruolo", valore: "   "))
        XCTAssertNil(c.documento.voce(v.id)!.1.campi["ruolo"])
        try c.applica(.impostaCampo(voce: v.id, campo: "punti", valore: []))
        XCTAssertNil(c.documento.voce(v.id)!.1.campi["punti"])
        XCTAssertNil(Voce(campi: ["a": "", "b": "x"]).campi["a"])
    }

    func testAnnullaERipeti() throws {
        let r = Redattore(base)
        let originale = r.curriculum
        let v = originale.documento.sezione(tipo: .esperienze)!.voci[0].id
        try r.applica(.impostaVisibilitaVoce(v, false))
        try r.applica(.impostaTema("pennello"))
        try r.applica(.rimuoviVoce(v))
        let finale = r.curriculum
        XCTAssertNotEqual(finale, originale)
        r.annulla(); r.annulla(); r.annulla()
        XCTAssertEqual(r.curriculum, originale)
        XCTAssertFalse(r.puòAnnullare)
        XCTAssertNil(r.annulla())
        r.ripeti(); r.ripeti(); r.ripeti()
        XCTAssertEqual(r.curriculum, finale)
        XCTAssertNil(r.ripeti())
        r.annulla()
        try r.applica(.impostaTema("classico"))
        XCTAssertFalse(r.puòRipetere)
    }

    func testScrittureConsecutiveNelloStessoCampoSiUniscono() throws {
        var t = Date(timeIntervalSince1970: 1000)
        let r = Redattore(base, orologio: { t })
        let v = r.curriculum.documento.sezione(tipo: .esperienze)!.voci[0].id
        let prima = r.curriculum.documento.voce(v)!.1.testo("ruolo")
        for lettere in ["T", "Te", "Tes", "Test"] {
            try r.applica(.impostaCampo(voce: v, campo: "ruolo", valore: .testo(lettere)))
            t += 0.3
        }
        XCTAssertEqual(r.daAnnullare.count, 1)
        XCTAssertEqual(r.curriculum.documento.voce(v)!.1.testo("ruolo"), "Test")
        r.annulla()
        XCTAssertEqual(r.curriculum.documento.voce(v)!.1.testo("ruolo"), prima)
        r.ripeti()
        XCTAssertEqual(r.curriculum.documento.voce(v)!.1.testo("ruolo"), "Test")
        t += 10
        try r.applica(.impostaCampo(voce: v, campo: "ruolo", valore: "Altro"))
        XCTAssertEqual(r.daAnnullare.count, 2)
    }

    func testValoreRoundTrip() throws {
        let valori: [Valore] = [
            "testo", 3, 2.5, true, .data(DataCV(anno: 2020)), .data(DataCV(anno: 2020, mese: 3, giorno: 9)),
            ["a", "b"], ["nome": "x", "livello": "y"], .tradotto(["it": "ciao", "en": "hello"]),
            [["etichetta": "A", "url": "http://x"], ["etichetta": "B", "url": "http://y"]],
        ]
        for v in valori {
            let dati = try JSONEncoder().encode([v])
            let torna = try JSONDecoder().decode([Valore].self, from: dati)
            XCTAssertEqual(torna, [v], "round trip di \(v)")
        }
    }

    func testDocumentoEsempioCompletoHaTuttiITipi() {
        let tipi = Set(base.documento.sezioni.map(\.tipo))
        XCTAssertEqual(tipi, Set(TipoSezione.allCases), "L'esempio deve avere tutte le sezioni del §4.1")
        XCTAssertEqual(base.documento.problemiDiStruttura(), [])
        for s in base.documento.sezioni {
            let ammessi = Set(Schema.campi(s.tipo).map(\.id))
            for v in s.voci { for k in v.campi.keys { XCTAssertTrue(ammessi.contains(k), "\(s.tipo): campo \(k) fuori schema") } }
        }
    }

    func testSalvataggioERilettura() throws {
        let dir = try cartellaTemporanea()
        defer { try? FileManager.default.removeItem(at: dir) }
        let c = Esempio.curriculum(tema: "pennello")
        let p = try Pacchetto.crea(in: dir.appendingPathComponent("Elena.curriculum"), curriculum: c)
        let letto = try p.carica()
        XCTAssertEqual(letto, c)
        let prima = try Data(contentsOf: p.documentoURL)
        try p.salva(letto)
        XCTAssertEqual(try Data(contentsOf: p.documentoURL), prima)
        let rimasti = try FileManager.default.contentsOfDirectory(atPath: p.url.path).filter { $0.hasSuffix(".tmp") }
        XCTAssertEqual(rimasti, [])
    }

    func testDocumentoDiRiferimentoSalvatoNelRepositorySiLegge() throws {
        let p = Pacchetto(url: riferimento("esempio.curriculum"))
        XCTAssertEqual(try p.carica(), Esempio.curriculum())
    }

    func testMigrazioneDaSchemaVecchio() throws {
        let dati = try Data(contentsOf: riferimento("schema0-vecchio.json"))
        let d = try Migrazioni.leggi(dati)
        XCTAssertEqual(d.schema, Documento.schemaCorrente)
        XCTAssertEqual(d.lingua, "it")
        XCTAssertEqual(d.varianti, [])
        XCTAssertEqual(d.sezioni[0].voci[0].testo("testo"), "Profilo di prova scritto con lo schema 0.")
        let futuro = Data(#"{"schema": 99, "id": "00000000-0000-4000-8000-000000000001", "sezioni": []}"#.utf8)
        XCTAssertThrowsError(try Migrazioni.leggi(futuro)) { XCTAssertEqual($0 as? ErroreSchema, .troppoRecente(99)) }
    }

    func testScritturaAtomicaNonLasciaFileAMeta() throws {
        let dir = try cartellaTemporanea()
        defer { try? FileManager.default.removeItem(at: dir) }
        let f = dir.appendingPathComponent("a.json")
        try Scrittura.atomica(Data("uno".utf8), in: f)
        try Scrittura.atomica(Data("due".utf8), in: f)
        XCTAssertEqual(try String(contentsOf: f), "due")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: dir.path), ["a.json"])
    }

    func testOrdineCronologicoInverso() throws {
        let c = Esempio.curriculum()
        let esp = c.documento.sezione(tipo: .esperienze)!
        var s = esp
        s.voci.reverse()
        XCTAssertEqual(s.vociOrdinate().map(\.id), esp.voci.map(\.id))
        s.ordineCronologico = false
        XCTAssertEqual(s.vociOrdinate().map(\.id), s.voci.map(\.id))
    }

    func testArchivioPersoneECurriculum() throws {
        let dir = try cartellaTemporanea()
        defer { try? FileManager.default.removeItem(at: dir) }
        let a = Archivio(radice: dir)
        let p = try a.creaPersona("Elena Brambilla")
        let uno = try a.creaCurriculum("Principale", di: p, contenuto: base)
        let due = try a.creaCurriculum("Principale", di: p, contenuto: base)
        XCTAssertNotEqual(uno.url, due.url)
        XCTAssertEqual(a.persone().map(\.nome), ["Elena Brambilla"])
        XCTAssertEqual(a.curriculum(di: p).count, 2)
    }
}
