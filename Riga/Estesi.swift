import Foundation
import AppKit
import CurriculumNucleo

func conApplicazione(_ corpo: @escaping @MainActor () async throws -> Void) -> Never {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)
    Task { @MainActor in
        do { try await corpo(); exit(0) }
        catch { FileHandle.standardError.write(Data("errore: \(error)\n".utf8)); exit(1) }
    }
    app.run()
    exit(0)
}

func caricaPacchetto(_ url: URL, tema: String?) throws -> (Pacchetto, Curriculum) {
    let p = Pacchetto(url: url)
    var c = try p.carica()
    if let tema { c.stile.tema = tema }
    for coppia in (opzione("--gettoni") ?? "").split(separator: ",") {
        let kv = coppia.split(separator: "=", maxSplits: 1).map(String.init)
        guard kv.count == 2 else { continue }
        c.stile.gettoni[kv[0]] = Double(kv[1]).map { .numero($0) } ?? .testo(kv[1])
    }
    if let l = opzione("--lingua") { c.documento.lingua = l }
    if let pa = opzione("--paese") { c.documento.paese = pa }
    return (p, c)
}

func comandiEstesi(_ comando: String) {
    switch comando {
    case "render":
        let origine = percorso(0)
        guard let uscita = opzione("-o") else { fine("manca -o <file.pdf>") }
        conApplicazione {
            let (p, c0) = try caricaPacchetto(origine, tema: opzione("--tema"))
            var c = c0
            if let f = opzione("--formato"), let fp = FormatoPagina.tutti.first(where: { $0.id.lowercased() == f.lowercased() }) { c.stile.formato = fp }
            if presente("--stringi") {
                let e = try await Stringi.fino(c, pagine: 1, foto: p.fotoDati())
                c = e.curriculum
                print("stringi: \(e.passi) passi, \(e.pagine) pagine")
            }
            let (pdf, m) = try await MotorePagina.renderizza(c, foto: p.fotoDati())
            try pdf.write(to: URL(fileURLWithPath: uscita))
            print("pdf: \(uscita) — \(m.pagine) pagine, \(m.spinte) spazi di salto pagina, \(m.blocchi) blocchi"
                  + (m.voluto > 0 ? ", volute \(m.voluto), fattore \(String(format: "%.3f", m.fattore))\(m.rispettato ? "" : " (non ci sta)")" : ""))
        }
    case "esame":
        let origine = percorso(0)
        conApplicazione {
            let (p, c) = try caricaPacchetto(origine, tema: opzione("--tema"))
            let inizio = Date()
            let e = try await Esame.esegui(c, foto: p.fotoDati())
            print(String(format: "punteggio %d (%@) in %.1f s — %d pagine, paese %@", e.punteggio, e.giudizio, Date().timeIntervalSince(inizio), e.pagine, e.paese))
            for cat in Categoria.allCases { print("  \(cat.rawValue): \(e.perCategoria[cat] ?? 0)") }
            for r in e.rilievi {
                let g = ["·", "!", "✕"][r.gravita.rawValue]
                print("  \(g) [\(r.categoria.rawValue)] \(r.messaggio)\(r.correzione.map { "  → \($0.etichetta)" } ?? "")")
                if let d = r.dettaglio { print("      \(d)") }
            }
            if presente("--testo") { print("—— testo ATS ——\n\(e.testoATS)") }
        }
    case "ia":
        conApplicazione {
            if let m = IAApple.motivoIndisponibile { print("non disponibile: \(m)"); return }
            let ia = IAApple()
            let inizio = Date()
            let r = try await StrutturaIA.voce(.esperienze, sezione: "Esperienze", testo: "Tirocinante sviluppatore presso Officine Digitali a Torino, 03/2024 - 06/2024. Test del software e correzione di errori.", ia: ia)
            print(String(format: "%.1f s", Date().timeIntervalSince(inizio)), r)
        }
    case "sonda":
        let origine = percorso(0)
        conApplicazione {
            let (p, c) = try caricaPacchetto(origine, tema: opzione("--tema"))
            let m = MotorePagina()
            let html = try Impaginatore.html(c, opzioni: OpzioniImpaginazione(lingua: c.documento.lingua, fotoDisponibile: p.fotoDati() != nil))
            try await m.carica(html: html, formato: c.stile.formato, foto: p.fotoDati())
            if let z = opzione("--mag").flatMap(Double.init) { m.webView.allowsMagnification = true; m.webView.magnification = z }
            if let z = opzione("--zoom").flatMap(Double.init) { m.webView.pageZoom = z }
            let misura = try await m.impagina()
            print("pagine: \(misura.pagine)")
            if let js = opzione("--js") { print(try await m.eseguiAsync(js) ?? "nil") }
        }
    case "html":
        let (p, c) = try! caricaPacchetto(percorso(0), tema: opzione("--tema"))
        guard let uscita = opzione("-o") else { fine("manca -o <file.html>") }
        let html = try! Impaginatore.html(c, opzioni: OpzioniImpaginazione(fotoDisponibile: p.haFoto))
        try! html.write(toFile: uscita, atomically: true, encoding: .utf8)
    case "tempi":
        let origine = percorso(0)
        conApplicazione {
            var t = Date()
            let a = try LettorePDF.leggi(origine, ocr: false)
            print(String(format: "testo: %.2f s, %d righe", Date().timeIntervalSince(t), a.righe.count)); t = Date()
            let b = try LettorePDF.leggi(origine, ocr: true)
            print(String(format: "testo+ocr: %.2f s, %d righe", Date().timeIntervalSince(t), b.righe.count)); t = Date()
            let b2 = try LettorePDF.leggi(origine, ocr: true)
            print(String(format: "testo+ocr di nuovo: %.2f s, %d righe", Date().timeIntervalSince(t), b2.righe.count)); t = Date()
            _ = Analisi.impianto(b)
            print(String(format: "analisi: %.2f s", Date().timeIntervalSince(t))); t = Date()
            _ = FotoPDFPubblica.estrai(origine)
            print(String(format: "foto: %.2f s", Date().timeIntervalSince(t))); t = Date()
            _ = try await Importatore.importa(origine, ia: nil)
            print(String(format: "importa senza IA: %.2f s", Date().timeIntervalSince(t)))
        }
    case "importa":
        let origine = percorso(0)
        guard let uscita = opzione("-o") else { fine("manca -o <cartella.curriculum>") }
        conApplicazione {
            let ia: ClienteIA? = presente("--senza-ia") ? nil : ClienteIA()
            let inizio = Date()
            var esito = try await Importatore.importa(origine, ia: ia) { passo, f in
                FileHandle.standardError.write(Data(String(format: "  %3.0f%% %@\n", f * 100, passo).utf8))
            }
            if let t = opzione("--tema") { esito.curriculum.stile.tema = t }
            if presente("--impianto") {
                let i = esito.impianto
                print("— impianto: \(i.colonne) colonne; nome \(i.nome)")
                for r in i.intestazione { print("  testa\(r.sottotitolo ? "*" : " ") \(r.testo)") }
                for b in i.blocchi {
                    print("  [\(b.tipo.rawValue)] «\(b.titolo)» colonna \(b.colonna)")
                    for r in b.righe { print("      \(r.sottotitolo ? "▸" : " ") \(r.testo)\(r.daOCR ? "  (ocr)" : "")") }
                }
                if let c = i.consenso { print("  consenso: \(c.prefix(80))…") }
            }
            let url = URL(fileURLWithPath: uscita)
            if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
            let p = try Importatore.salva(esito, originale: origine, in: url)
            print("— creato \(p.url.path)")
            print(String(format: "— %.1f s in tutto; IA: %@, %d richieste, %.1f s", Date().timeIntervalSince(inizio),
                         esito.usataIA ? "sì" : "no", esito.richiesteIA, esito.secondiIA))
            print("— foto: \(esito.foto.map { "\($0.count) byte" } ?? "nessuna")")
            for a in esito.avvisi { print("  avviso: \(a)") }
            for x in esito.incerti { print("  da verificare: \(x)") }
        }
    default:
        FileHandle.standardError.write(Data("comando sconosciuto: \(comando)\n".utf8))
        exit(2)
    }
}
