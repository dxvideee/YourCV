import SwiftUI
import WebKit
import CurriculumNucleo

@MainActor
enum Banco {
    static let argomenti = CommandLine.arguments
    static var attivo: Bool { argomenti.contains("--banco") }

    nonisolated static func traccia(_ s: String) {
        let f = FileManager.default.temporaryDirectory.appendingPathComponent("curriculum-traccia.log")
        let riga = "\(Date()) \(s)\n"
        if let h = try? FileHandle(forWritingTo: f) { h.seekToEndOfFile(); h.write(Data(riga.utf8)); try? h.close() } else { try? riga.write(to: f, atomically: true, encoding: .utf8) }
    }

    static func valore(_ nome: String) -> String? {
        argomenti.first { $0.hasPrefix(nome + "=") }.map { String($0.dropFirst(nome.count + 1)) }
    }

    static func creaStato() -> StatoApp {
        let radice = FileManager.default.temporaryDirectory.appendingPathComponent("curriculum-banco-\(UUID().uuidString)", isDirectory: true)
        let a = Archivio(radice: radice)
        do {
            let principale = try a.crea("CV Elena Brambilla", contenuto: Esempio.curriculum(tema: "classico"))
            try principale.salvaFoto(FotoSegnaposto.jpeg())
            let estero = try a.crea("Tirocinio IT", contenuto: Esempio.curriculum(tema: "pennello"))
            try estero.salvaFoto(FotoSegnaposto.jpeg())
            var us = Esempio.curriculum(tema: "classico")
            us.documento.paese = "US"
            let r = try a.crea("Resume Elena (US)", contenuto: us)
            try r.salvaFoto(FotoSegnaposto.jpeg())
            _ = try a.crea("CV Marco Rinaldi", contenuto: ModelliIniziali.iniziaDaZero(nome: "Marco", cognome: "Rinaldi"))
        } catch { print("banco: \(error)") }
        let s = StatoApp(archivio: a, banco: true)
        if !Banco.argomenti.contains("--libreria"), let p = s.pacchetti.first(where: { $0.nome == (Banco.valore("--apri") ?? "CV Elena Brambilla") }) { s.apri(p) }
        return s
    }

    struct Copione: Decodable {
        var larghezza: Double?
        var altezza: Double?
        var aspetto: String?
        var passi: [Passo]
    }

    struct Passo: Decodable {
        var foto: String?
        var seleziona: String?
        var clicca: String?
        var scheda: String?
        var azione: String?
        var scrivi: Scrittura?
        var attendi: Int?
        var gettone: Scrittura?
        var tema: String?
        var importa: String?
    }

    struct Scrittura: Decodable {
        var voce: String?
        var campo: String
        var valore: String?
        var numero: Double?
        var booleano: Bool?
    }

    static func esegui(_ stato: StatoApp) async {
        try? await Task.sleep(nanoseconds: 400_000_000)
        guard let finestra = NSApp.windows.first(where: { $0.contentView != nil && !($0 is NSPanel) && $0.className != "TUINSWindow" }) else { print("banco: nessuna finestra"); return }
        let copione: Copione? = valore("--copione").flatMap { FileManager.default.contents(atPath: $0) }.flatMap { try? JSONDecoder().decode(Copione.self, from: $0) }
        let aspetto = valore("--aspetto") ?? copione?.aspetto ?? "sistema"
        NSApp.appearance = aspetto == "scuro" ? NSAppearance(named: .darkAqua) : (aspetto == "chiaro" ? NSAppearance(named: .aqua) : nil)
        let schermo = finestra.screen?.visibleFrame.size ?? NSSize(width: 1280, height: 780)
        finestra.setContentSize(NSSize(width: min(copione?.larghezza ?? 1280, schermo.width), height: min(copione?.altezza ?? 740, schermo.height - 60)))
        finestra.center()
        NSApp.activate(ignoringOtherApps: true)
        finestra.makeKeyAndOrderFront(nil)
        await stato.anteprima.pronta()
        guard let copione else { return }
        try? await Task.sleep(nanoseconds: 600_000_000)
        for passo in copione.passi {
            await eseguiPasso(passo, stato, finestra, aspetto: aspetto)
        }
        if argomenti.contains("--esci") { stato.salvaSubito(); NSApp.terminate(nil) }
    }

    static func risolvi(_ riferimento: String, _ d: Documento) -> Selezione? {
        let parti = riferimento.split(separator: ".").map(String.init)
        guard let tipo = TipoSezione(rawValue: parti[0]), let s = d.sezione(tipo: tipo) else { return nil }
        if parti.count == 2, let i = Int(parti[1]), s.voci.indices.contains(i) { return .voce(s.voci[i].id) }
        return .sezione(s.id)
    }

    static func eseguiPasso(_ p: Passo, _ stato: StatoApp, _ finestra: NSWindow, aspetto: String) async {
        if let r = p.seleziona, let d = stato.documento, let sel = risolvi(r, d) { stato.seleziona(sel) }
        if let r = p.clicca, let d = stato.documento, let sel = risolvi(r, d) {
            let id = stato.idPagina(sel)
            _ = try? await stato.anteprima.webView.callAsyncJavaScript("document.querySelector('[data-id=\"' + id + '\"]').click(); return true;", arguments: ["id": id], in: nil, contentWorld: .page)
        }
        if let t = p.scheda { stato.scheda = t == "stile" ? .stile : .contenuto }
        if let t = p.tema { stato.impostaTema(t) }
        if let s = p.scrivi, let d = stato.documento {
            var id: UUID?
            if let r = s.voce, case .voce(let v)? = risolvi(r, d) { id = v } else if let r = s.voce, case .sezione(let sid)? = risolvi(r, d) { id = d.sezione(sid)?.voci.first?.id }
            else if case .voce(let v)? = stato.selezione { id = v } else { id = stato.selezioneVoce?.id }
            if let id { stato.imposta(voce: id, campo: s.campo, valore: s.valore.map { .testo($0) } ?? s.numero.map { .numero($0) } ?? s.booleano.map { .booleano($0) }) }
        }
        if let g = p.gettone {
            stato.imposta(gettone: g.campo, g.valore.map { .testo($0) } ?? g.numero.map { .numero($0) } ?? g.booleano.map { .booleano($0) })
        }
        if let f = p.importa {
            stato.importa(URL(fileURLWithPath: f))
            for _ in 0..<1200 where stato.importazione != nil { try? await Task.sleep(nanoseconds: 100_000_000) }
            try? await Task.sleep(nanoseconds: 500_000_000)
        }
        if let a = p.azione { await azione(a, stato) }
        if let ms = p.attendi { try? await Task.sleep(nanoseconds: UInt64(ms) * 1_000_000) }
        await stato.anteprima.pronta()
        if let nome = p.foto, let dir = valore("--foto") {
            try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
            let url = URL(fileURLWithPath: dir).appendingPathComponent("\(nome)-\(aspetto).png")
            await fotografa(finestra, stato.anteprima.webView, a: url)
        }
    }

    static func azione(_ nome: String, _ stato: StatoApp) async {
        switch nome {
        case "aggiungiVoce": stato.aggiungiVoce()
        case "rimuovi": stato.rimuoviSelezione(); try? await Task.sleep(nanoseconds: 500_000_000)
        case "duplica": stato.duplicaSelezione()
        case "su": stato.spostaSelezione(-1)
        case "giu": stato.spostaSelezione(1)
        case "annulla": stato.annulla()
        case "ripeti": stato.ripeti()
        case "nascondi": stato.nascondiMostraSelezione()
        case "annullaDaBolla": stato.annullaDaBolla()
        case "nuovoCV": stato.nuovoCV()
        case "salva": stato.salvaSubito()
        case "verifica": stato.prossimaDaVerificare()
        case "conferma": stato.confermaImportazione()
        default: print("banco: azione sconosciuta \(nome)")
        }
    }

    static func fotografa(_ finestra: NSWindow, _ web: WKWebView, a url: URL) async {
        guard let cornice = finestra.contentView?.superview else { return }
        finestra.displayIfNeeded()
        guard let rep = cornice.bitmapImageRepForCachingDisplay(in: cornice.bounds) else { return }
        cornice.cacheDisplay(in: cornice.bounds, to: rep)
        let scala = Double(rep.pixelsWide) / Double(cornice.bounds.width)
        let conf = WKSnapshotConfiguration()
        let snap = try? await web.takeSnapshot(configuration: conf)
        let uscita = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: rep.pixelsWide, pixelsHigh: rep.pixelsHigh, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: uscita)
        rep.draw(in: NSRect(x: 0, y: 0, width: rep.pixelsWide, height: rep.pixelsHigh))
        if let snap {
            var r = web.convert(web.bounds, to: cornice)
            if cornice.isFlipped { r.origin.y = cornice.bounds.height - r.maxY }
            snap.draw(in: NSRect(x: r.minX * scala, y: r.minY * scala, width: r.width * scala, height: r.height * scala))
        }
        NSGraphicsContext.restoreGraphicsState()
        if let png = uscita.representation(using: .png, properties: [:]) { try? png.write(to: url) }
    }
}
