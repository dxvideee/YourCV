import XCTest
import PDFKit
@testable import CurriculumNucleo

@MainActor
final class ImpaginazioneTests: XCTestCase {

    func renderizza(_ c: Curriculum, foto: Bool = true) async throws -> (pdf: PDFDocument, misura: MisuraPagine, dati: Data) {
        let (dati, misura) = try await MotorePagina.renderizza(c, foto: foto ? FotoSegnaposto.jpeg() : nil)
        let pdf = try XCTUnwrap(PDFDocument(data: dati))
        return (pdf, misura, dati)
    }

    func posizioni(_ testo: String, _ cercate: [String]) -> [Int?] {
        let righe = testo.split(separator: "\n", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
        return cercate.map { c in righe.firstIndex { $0 == c || (c.hasSuffix("trattamento") ? false : false) } }
    }

    func testHTMLHaTuttiITitoliDelleSezioni() throws {
        let c = Esempio.curriculum()
        let html = try Impaginatore.html(c)
        for s in c.documento.sezioni where s.tipo != .intestazione && s.tipo != .consenso {
            XCTAssertTrue(html.contains(">\(s.titolo())<"), "manca il titolo «\(s.titolo())»")
        }
        for s in c.documento.sezioni { for v in s.voci { XCTAssertTrue(html.contains("data-id=\"\(v.id)\""), "manca data-id di \(v.id)") } }
        XCTAssertFalse(html.contains("=\"\""), "attributo vuoto nell'HTML")
    }

    func testHTMLEscapeETestoInSicurezza() throws {
        var c = Esempio.curriculum()
        let v = c.documento.sezione(tipo: .profilo)!.voci[0].id
        try c.applica(.impostaCampo(voce: v, campo: "testo", valore: "<script>alert(1)</script> & **forte** [sito](https://example.com)"))
        let html = try Impaginatore.html(c)
        XCTAssertFalse(html.contains("<script>alert(1)"), "il testo dell'utente non deve diventare HTML")
        XCTAssertTrue(html.contains("&lt;script&gt;alert(1)&lt;/script&gt; &amp; <b>forte</b> <a href=\"https://example.com\">sito</a>"))
    }

    func testVoceNascostaESezioneNascostaNonEscono() throws {
        var c = Esempio.curriculum()
        let esp = c.documento.sezione(tipo: .esperienze)!
        try c.applica(.impostaVisibilitaVoce(esp.voci[1].id, false))
        try c.applica(.impostaVisibilitaSezione(c.documento.sezione(tipo: .premi)!.id, false))
        let html = try Impaginatore.html(c)
        XCTAssertFalse(html.contains("Addetta al supporto tecnico"))
        XCTAssertFalse(html.contains("Borsa di studio per merito"))
        XCTAssertTrue(html.contains("Tirocinante sviluppatrice"))
    }

    func testFormatoDate() {
        let d = DataCV(anno: 2025, mese: 3)
        XCTAssertEqual(Formattatore.data(d, formato: "mm/aaaa", lingua: "it"), "03/2025")
        XCTAssertEqual(Formattatore.data(d, formato: "Mese aaaa", lingua: "it"), "Marzo 2025")
        XCTAssertEqual(Formattatore.data(d, formato: "Mese aaaa", lingua: "en"), "March 2025")
        XCTAssertEqual(Formattatore.data(d, formato: "aaaa", lingua: "it"), "2025")
        XCTAssertEqual(Formattatore.periodo(inizio: d, fine: nil, inCorso: true, formato: "mm/aaaa", lingua: "it"), "03/2025 – in corso")
        XCTAssertEqual(Formattatore.periodo(inizio: d, fine: DataCV(anno: 2026, mese: 1), inCorso: false, formato: "aaaa", lingua: "it"), "2025 – 2026")
    }

    func testUnaColonnaSiLeggeNellOrdineGiusto() async throws {
        let (pdf, misura, _) = try await renderizza(Esempio.curriculum(tema: "classico"))
        XCTAssertEqual(pdf.pageCount, misura.pagine)
        let box = try XCTUnwrap(pdf.page(at: 0)).bounds(for: .mediaBox)
        XCTAssertEqual(box.width, 595.276, accuracy: 1)
        XCTAssertEqual(box.height, 841.89, accuracy: 1)
        let t = try XCTUnwrap(pdf.string).uppercased()
        let attesi = ["CONTATTI", "PROFILO", "ESPERIENZE LAVORATIVE", "FORMAZIONE", "COMPETENZE", "LINGUE", "CERTIFICAZIONI",
                      "PROGETTI", "CORSI", "VOLONTARIATO", "PREMI"]
        let righe = t.components(separatedBy: .newlines)
        let pos = attesi.map { righe.firstIndex(of: $0) }
        XCTAssertFalse(pos.contains(where: { $0 == nil }), "titoli mancanti nel testo estratto: \(zip(attesi, pos).filter { $0.1 == nil }.map(\.0))")
        XCTAssertEqual(pos.compactMap { $0 }, pos.compactMap { $0 }.sorted(), "ordine di lettura sbagliato")
    }

    func testPennelloContattiEdEtichetteLeggibili() async throws {
        let (pdf, _, _) = try await renderizza(Esempio.curriculum(tema: "pennello"))
        let t = try XCTUnwrap(pdf.string)
        XCTAssertTrue(t.contains("Email: elena.brambilla@example.com"))
        XCTAssertTrue(t.contains("Telefono: +39 011 5550142"))
        XCTAssertTrue(t.contains("software"))
        XCTAssertTrue(t.contains("ESPERIENZE LAVORATIVE"))
        XCTAssertFalse(t.contains("ESPERIENZELAVORATIVE"))
        let punto = try XCTUnwrap(t.range(of: "Componenti web in TypeScript"))
        let ruolo = try XCTUnwrap(t.range(of: "TIROCINANTE SVILUPPATRICE"))
        let prossimo = try XCTUnwrap(t.range(of: "ADDETTA AL SUPPORTO TECNICO"))
        XCTAssertTrue(ruolo.lowerBound < punto.lowerBound && punto.lowerBound < prossimo.lowerBound)
    }

    func testClassicoOrdineDiLetturaECaratteri() async throws {
        let (pdf, _, dati) = try await renderizza(Esempio.curriculum(tema: "classico"))
        XCTAssertGreaterThanOrEqual(pdf.pageCount, 1)
        let t = try XCTUnwrap(pdf.string)
        let attesi = ["Elena Brambilla", "Contatti", "Profilo", "Esperienze lavorative", "Formazione", "Competenze", "Lingue",
                      "Certificazioni", "Progetti", "Corsi", "Volontariato", "Premi", "Pubblicazioni", "Interessi", "Referenze",
                      "Altre informazioni"]
        let pos = posizioni(t, attesi)
        XCTAssertFalse(pos.contains(where: { $0 == nil }), "mancano: \(zip(attesi, pos).filter { $0.1 == nil }.map(\.0))")
        XCTAssertEqual(pos.compactMap { $0 }, pos.compactMap { $0 }.sorted())
        XCTAssertTrue(t.contains("Officine Digitali"), "legatura «ffi» non estratta")
        XCTAssertTrue(t.contains("Scientifico"))
        XCTAssertEqual(pdf.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String, "CV Elena Brambilla")
        XCTAssertTrue(dati.count > 10_000)
    }

    func testOrdineDelFlussoDelContenutoConPdftotextRaw() async throws {
        let strumento = "/opt/homebrew/bin/pdftotext"
        try XCTSkipUnless(FileManager.default.isExecutableFile(atPath: strumento), "pdftotext non installato")
        for tema in ["pennello", "classico"] {
            let (_, _, dati) = try await renderizza(Esempio.curriculum(tema: tema))
            let f = FileManager.default.temporaryDirectory.appendingPathComponent("raw-\(UUID().uuidString).pdf")
            try dati.write(to: f); defer { try? FileManager.default.removeItem(at: f) }
            let p = Process(); p.executableURL = URL(fileURLWithPath: strumento); p.arguments = ["-raw", f.path, "-"]
            let tubo = Pipe(); p.standardOutput = tubo; try p.run()
            let t = String(decoding: tubo.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self); p.waitUntilExit()
            func r(_ s: String) -> Int { (t.range(of: s).map { t.distance(from: t.startIndex, to: $0.lowerBound) }) ?? -1 }
            XCTAssertTrue(r("Componenti web in TypeScript") > r("irocinante sviluppatrice") || r("Componenti web in TypeScript") > r("IROCINANTE SVILUPPATRICE"), tema)
            let punto = r("Componenti web in TypeScript"), prossimo = max(r("ddetta al supporto tecnico"), r("DDETTA AL SUPPORTO TECNICO"))
            XCTAssertTrue(punto > 0 && punto < prossimo, "\(tema): i punti elenco non seguono la loro voce nel flusso")
            XCTAssertTrue(r("Python (buono)") > 0 && r("Python (buono)") < r("Autorizzo"), "\(tema): competenze fuori ordine")
            XCTAssertTrue(t.contains("Email: elena.brambilla@example.com"), "\(tema): etichetta del contatto non estratta")
            XCTAssertTrue(r("Autorizzo") > r("Python (buono)"), "\(tema): il consenso deve venire per ultimo")
        }
    }

    func testIlPDFHaLinkCliccabili() async throws {
        let (pdf, _, _) = try await renderizza(Esempio.curriculum(tema: "pennello"))
        let link = (0..<pdf.pageCount).flatMap { pdf.page(at: $0)!.annotations }.filter { $0.type == "Link" }
        XCTAssertGreaterThanOrEqual(link.count, 3, "email, telefono e profili devono essere link")
    }

    func testUnaVoceNonSiSpezzaMaiFraDuePagine() async throws {
        for tema in ["classico", "pennello"] {
            let c = Esempio.lungo(tema: tema)
            let m = MotorePagina()
            let html = try Impaginatore.html(c, opzioni: OpzioniImpaginazione(fotoDisponibile: true))
            try await m.carica(html: html, formato: c.stile.formato, foto: FotoSegnaposto.jpeg())
            let misura = try await m.impagina()
            XCTAssertGreaterThanOrEqual(misura.pagine, 3, "\(tema): il CV lungo deve occupare più pagine")
            let spezzati = try await m.blocchiSpezzati()
            XCTAssertEqual(spezzati, [], "\(tema): voci che attraversano il confine di pagina")

            let dati = try await m.pdf(titolo: "t", autore: nil)
            let pdf = try XCTUnwrap(PDFDocument(data: dati))
            XCTAssertEqual(pdf.pageCount, misura.pagine)
            let pagine = (0..<pdf.pageCount).map { (pdf.page(at: $0)?.string ?? "").lowercased() }
            func pagina(_ s: String) -> Int? { pagine.firstIndex { $0.contains(s.lowercased()) } }
            for k in 1...10 {
                let a = pagina("Collaboratrice \(k)"), b = pagina("fase \(k)")
                XCTAssertNotNil(a); XCTAssertEqual(a, b, "\(tema): la voce \(k) è spezzata fra le pagine \(String(describing: a)) e \(String(describing: b))")
            }
            for (i, p) in pagine.enumerated() {
                let righe = p.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                if let ultima = righe.last(where: { !$0.hasPrefix("autorizzo") && !$0.hasPrefix("d.lgs") }) {
                    let titoli = ["esperienze lavorative", "formazione", "competenze", "lingue", "contatti", "profilo"]
                    XCTAssertFalse(titoli.contains(ultima), "\(tema): titolo «\(ultima)» orfano in fondo alla pagina \(i + 1)")
                }
            }
        }
    }

    func testPagineLibereNonToccanoNiente() async throws {
        let r = try await renderizza(Esempio.curriculum(tema: "classico"))
        XCTAssertEqual(r.misura.voluto, 0)
        XCTAssertEqual(r.misura.fattore, 1, accuracy: 0.0001)
    }

    func testLePagineVoluteSiRispettanoInOgniModello() async throws {
        for tema in Temi.elenco().map(\.id) {
            for n in [1, 2, 3] {
                var c = Esempio.curriculum(tema: tema)
                c.stile.gettoni["pagine"] = .testo(String(n))
                let r = try await renderizza(c)
                XCTAssertEqual(r.misura.voluto, n)
                if r.misura.rispettato {
                    XCTAssertLessThanOrEqual(r.misura.pagine, n, "\(tema), \(n) pagine")
                    XCTAssertEqual(r.pdf.pageCount, r.misura.pagine, "\(tema): il PDF deve avere le pagine misurate")
                } else {
                    XCTAssertEqual(r.misura.fattore, 1, accuracy: 0.001, "\(tema): se non ci sta nemmeno stringendo, resta com'era")
                }
                XCTAssertLessThanOrEqual(r.misura.fattore, 1.2 + 0.0001)
            }
        }
    }

    func testIlConsensoRientraConUnRitoccoPiccolo() async throws {
        var c = Esempio.curriculum(tema: "classico")
        let via: Set<TipoSezione> = [.personalizzata, .referenze, .interessi, .pubblicazioni, .premi, .volontariato, .corsi, .progetti]
        c.documento.sezioni.removeAll { via.contains($0.tipo) }
        let prima = try await renderizza(c)
        XCTAssertEqual(prima.misura.pagine, 2, "il caso di partenza: il consenso va da solo in pagina 2")
        c.stile.gettoni["pagine"] = "1"
        let dopo = try await renderizza(c)
        XCTAssertEqual(dopo.misura.pagine, 1)
        XCTAssertTrue(dopo.misura.rispettato)
        XCTAssertGreaterThan(dopo.misura.fattore, 0.9, "per tre righe basta stringere poco")
        let testo = dopo.pdf.string ?? ""
        XCTAssertTrue(testo.contains("Autorizzo il trattamento"), "il consenso deve esserci ancora")
    }

    func testNomeEFotoSiAdattano() async throws {
        var c = Esempio.curriculum(tema: "ardesia")
        let m = MotorePagina()
        let misuraNome = "const n = document.querySelector('.intestazione .nome'), f = document.querySelector('.foto'); return [parseFloat(getComputedStyle(n).fontSize), f ? f.getBoundingClientRect().width : 0];"
        try await m.carica(html: try Impaginatore.html(c, opzioni: OpzioniImpaginazione(fotoDisponibile: true)), formato: c.stile.formato, foto: FotoSegnaposto.jpeg())
        _ = try await m.impagina()
        let r1 = try await m.eseguiAsync(misuraNome)
        let base = try XCTUnwrap(r1 as? [Double])
        c.stile.gettoni["pagine"] = "1"
        let m2 = MotorePagina()
        try await m2.carica(html: try Impaginatore.html(c, opzioni: OpzioniImpaginazione(fotoDisponibile: true)), formato: c.stile.formato, foto: FotoSegnaposto.jpeg())
        let mis = try await m2.impagina()
        XCTAssertLessThan(mis.fattore, 1)
        let r2 = try await m2.eseguiAsync(misuraNome)
        let adattato = try XCTUnwrap(r2 as? [Double])
        XCTAssertLessThan(adattato[0], base[0] - 0.5, "il nome deve rimpicciolire")
        XCTAssertLessThan(adattato[1], base[1] - 0.5, "la foto deve rimpicciolire")
    }

    func testLeMisureDeiFormatiDiPagina() async throws {
        var c = Esempio.curriculum(tema: "classico")
        c.stile.formato = .letter
        let (pdf, _, _) = try await renderizza(c)
        let box = try XCTUnwrap(pdf.page(at: 0)).bounds(for: .mediaBox)
        XCTAssertEqual(box.width, 612, accuracy: 1)
        XCTAssertEqual(box.height, 792, accuracy: 1)
    }
}
