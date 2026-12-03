import Foundation

public struct OpzioniImpaginazione: Sendable {
    public var lingua: String
    public var fotoDisponibile: Bool
    public var anteprima: Bool
    public init(lingua: String = "it", fotoDisponibile: Bool = false, anteprima: Bool = false) {
        self.lingua = lingua; self.fotoDisponibile = fotoDisponibile; self.anteprima = anteprima
    }
}

public enum Impaginatore {

    public struct Composizione: Sendable {
        public var html: String
        public var firma: String
        public var parti: [String: String]
    }

    public static func html(_ c: Curriculum, opzioni: OpzioniImpaginazione = OpzioniImpaginazione()) throws -> String {
        try composizione(c, opzioni: opzioni).html
    }

    public static func composizione(_ c: Curriculum, opzioni: OpzioniImpaginazione = OpzioniImpaginazione()) throws -> Composizione {
        let tema = try Temi.carica(c.stile.tema)
        let g = Temi.risolvi(tema, c.stile)
        let css = Temi.cssBase + "\n" + Temi.css(tema.id) + "\n" + (c.stile.cssAvanzato ?? "")
        let vars = variabili(g, formato: c.stile.formato)
        let corpo = corpo(c, tema: tema, gettoni: g, opzioni: opzioni)
        let html = """
        <!DOCTYPE html>
        <html lang="\(c.documento.lingua)"\(opzioni.anteprima ? "" : " class=\"stampa\"")>
        <head><meta charset="utf-8"><title>\(Formattatore.escape(titoloDocumento(c.documento)))</title>
        <style>\(vars)</style>
        <style>\(css)</style>
        </head>
        <body\(opzioni.anteprima ? " class=\"anteprima\"" : "")>
        \(corpo.html)
        <script>\(Temi.scriptImpagina)</script>
        </body></html>
        """
        let firma = [vars, css, corpo.struttura, opzioni.lingua, String(opzioni.fotoDisponibile), g.testo("pagine")].joined(separator: "\u{1}")
        return Composizione(html: html, firma: firma, parti: corpo.parti)
    }

    public static func titoloDocumento(_ d: Documento) -> String {
        let v = d.sezione(tipo: .intestazione)?.voci.first
        let nome = [v?.testo("nome"), v?.testo("cognome")].compactMap { $0 }.joined(separator: " ")
        return nome.isEmpty ? "Curriculum" : "CV \(nome)"
    }

    static func variabili(_ g: GettoniRisolti, formato: FormatoPagina) -> String {
        let corpo = g.numero("corpo")
        let (interlinea, gapVoce, gapSezione): (Double, Double, Double) = {
            switch g.testo("densita") {
            case "compatta": return (1.26, corpo * 0.4, corpo * 0.9)
            case "ariosa": return (1.55, corpo * 0.95, corpo * 1.9)
            default: return (1.43, corpo * 0.65, corpo * 1.45)
            }
        }()
        let mx = g.numero("margini")
        let accento = g.testo("accento")
        let coppia = g.coppia
        func f(_ x: Double) -> String { String(format: "%.3f", x) }
        let pennello = "url(\"data:image/svg+xml;utf8,\(pennelloSVG(accento))\")"
        return """
        :root {
          --w: \(f(formato.larghezza))px; --h: \(f(formato.altezza))px; --interlinea: \(f(interlinea));
          --barra-w: \(f(formato.larghezza * 0.33))px;
          --accento: \(accento); --colore: \(g.testo("colore")); --sfondo: \(g.testo("sfondo"));
          --colore-tenue: color-mix(in srgb, var(--colore) 62%, var(--sfondo));
          --sfondo-barra: color-mix(in srgb, var(--accento) 9%, var(--sfondo));
          --font-titoli: '\(coppia.titoli)', sans-serif; --font-testo: '\(coppia.testo)', sans-serif;
          --peso-titoli: \(coppia.pesoTitoli);
          --foto-k: \(f(min(1.3, max(0.7, (g.valori["fotoDimensione"]?.numero ?? 100) / 100))));
          --pennello: \(pennello);
        }
        .foglio {
          --k: 1; --ks: 1;
          --corpo: max(8px, calc(\(f(corpo))px * var(--k)));
          --gap-voce: calc(\(f(gapVoce))px * var(--ks)); --gap-sezione: calc(\(f(gapSezione))px * var(--ks));
          --gap-col: calc(\(f(max(14, mx * 0.55)))px * var(--ks));
          --mx: max(18px, calc(\(f(mx))px * var(--ks))); --my: max(16px, calc(\(f(mx * 0.9))px * var(--ks)));
        }
        .foglio .intestazione { --corpo: max(8px, calc(\(f(corpo))px * var(--ks))); }
        """
    }

    static func pennelloSVG(_ colore: String) -> String {
        let c = colore.replacingOccurrences(of: "#", with: "%23")
        return "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 100 6' preserveAspectRatio='none'><path d='M0 3.2 C20 1.6 55 0.8 100 2.2 L100 2.9 C60 3.4 25 4.6 4 5.4 C0 5.2 -0.4 3.8 0 3.2 Z' fill='\(c)'/></svg>"
    }

    public static func colonnaDi(_ s: Sezione, tema: Tema, stile: Stile, disposizione: String) -> String {
        guard disposizione == "barra-laterale" || disposizione == "due-colonne" else { return "principale" }
        if let c = stile.colonne[s.id.uuidString] { return c }
        let laterali = tema.colonne[disposizione] ?? Gettoni.lateraliPredefinite(disposizione)
        return laterali.contains(s.tipo) ? "laterale" : "principale"
    }

    static func corpo(_ c: Curriculum, tema: Tema, gettoni g: GettoniRisolti, opzioni: OpzioniImpaginazione) -> (html: String, struttura: String, parti: [String: String]) {
        let disp = g.disposizione
        let lingua = opzioni.lingua
        let formatoFoto = g.testo("foto")
        var classi = ["foglio", "tema-\(tema.id)", "disp-\(disp)", "barra-\(g.testo("latoBarra"))",
                      "caso-\(g.testo("titoloCaso"))", "deco-\(g.testo("titoloDecorazione"))",
                      "date-\(g.testo("posizioneDate"))", "punti-\(g.testo("formaPunti"))",
                      "fd-" + g.testo("formatoDate").lowercased().replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: " ", with: "-")]
        if disp == "compatta" { classi.append("compatta") }
        let vis = c.documento.sezioni.filter { $0.visibile }

        if g.testo("icone") == "no" { classi.append("senza-icone") }
        let contesto = Contesto(formatoData: g.testo("formatoDate"), lingua: lingua, fotoDisponibile: opzioni.fotoDisponibile,
                                formaFotoTema: formatoFoto, colonnaSingola: !(disp == "barra-laterale" || disp == "due-colonne"))
        let dateSinistra = g.testo("posizioneDate") == "sinistra"

        var intestazione = ""
        var principale = "", laterale = "", consenso = ""
        var parti: [String: String] = [:]
        var struttura: [String] = []
        for s in vis {
            switch s.tipo {
            case .intestazione:
                if let v = s.voci.first(where: { $0.visibile }) {
                    intestazione = htmlIntestazione(s, v, contesto)
                    parti[v.id.uuidString] = intestazione
                    struttura.append("i:\(v.id)")
                }
            case .consenso:
                if let v = s.voci.first(where: { $0.visibile }), let t = v.testo("testo", lingua: lingua) {
                    consenso = "<footer class=\"consenso\" data-id=\"\(v.id)\" data-sezione=\"\(s.id)\" data-blocco=\"voce\"><div class=\"v-testo\">\(Formattatore.paragrafi(t))</div></footer>"
                    parti[v.id.uuidString] = consenso
                    struttura.append("c:\(v.id)")
                }
            default:
                let col = colonnaDi(s, tema: tema, stile: c.stile, disposizione: disp)
                var x = contesto
                x.dateSinistra = dateSinistra && col == "principale" && disp != "due-colonne"
                let h = htmlSezione(s, x)
                guard !h.isEmpty else { continue }
                if col == "laterale" { laterale += h } else { principale += h }
                parti[s.id.uuidString] = h
                struttura.append("s:\(s.id):\(col)")
            }
        }
        let haLaterale = !laterale.isEmpty
        let colLaterale = haLaterale ? "<aside class=\"colonna colonna-laterale\">\(laterale)</aside>" : ""
        var dispEffettiva = classi
        if !haLaterale, let i = dispEffettiva.firstIndex(of: "disp-\(disp)"), disp != "una-colonna", disp != "compatta" {
            dispEffettiva[i] = "disp-una-colonna"
        }
        let html = """
        <div class="\(dispEffettiva.joined(separator: " "))" data-w="\(c.stile.formato.larghezza)" data-h="\(c.stile.formato.altezza)" data-my="\(String(format: "%.3f", g.numero("margini") * 0.9))" data-pagine="\(Int(g.testo("pagine")) ?? 0)">
        <div class="griglia">
        \(intestazione)
        <main class="colonna colonna-principale">\(principale)</main>
        \(colLaterale)
        </div>
        \(consenso)
        </div>
        """
        return (html, struttura.joined(separator: ";") + "|" + dispEffettiva.joined(separator: " ") + "|\(c.stile.formato.id)", parti)
    }

    struct Contesto {
        var formatoData: String
        var lingua: String
        var fotoDisponibile: Bool
        var formaFotoTema: String
        var colonnaSingola: Bool
        var dateSinistra = false
        var etichette: Etichette { Etichette(lingua: lingua) }
    }

    static func htmlIntestazione(_ s: Sezione, _ v: Voce, _ x: Contesto) -> String {
        let l = x.lingua
        var foto = ""
        if v.flag("foto"), x.fotoDisponibile, x.formaFotoTema != "no" {
            let scelta = v.testo("fotoForma") ?? "tema"
            let forma = scelta == "tema" ? x.formaFotoTema : scelta
            let z = min(3, max(1, v.campi["fotoZoom"]?.numero ?? 1))
            let fx = min(100, max(0, v.campi["fotoX"]?.numero ?? 50)), fy = min(100, max(0, v.campi["fotoY"]?.numero ?? 50))
            let stile = String(format: "object-position:%.1f%% %.1f%%;transform-origin:%.1f%% %.1f%%;transform:scale(%.3f)", fx, fy, fx, fy, z)
            foto = "<div class=\"foto foto-\(forma)\"><img src=\"cvrisorse://r/foto\" alt=\"\" style=\"\(stile)\"></div>"
        }
        let nome = v.testo("nome", lingua: l).map { "<span class=\"n\">\(Formattatore.escape($0))</span>" } ?? ""
        let cognome = v.testo("cognome", lingua: l).map { " <span class=\"c\">\(Formattatore.escape($0))</span>" } ?? ""
        let titolo = v.testo("titolo", lingua: l).map { "<p class=\"titolo-prof\">\(Formattatore.escape($0))</p>" } ?? ""
        let sotto = v.testo("sottotitolo", lingua: l).map { "<p class=\"sottotitolo\">\(Formattatore.escape($0))</p>" } ?? ""
        return """
        <header class="intestazione" data-id="\(v.id)" data-sezione="\(s.id)" data-blocco="voce">\(foto)<div class="testata-testo"><h1 class="nome">\(nome)\(cognome)</h1>\(titolo)\(sotto)</div></header>
        """
    }

    public static func htmlSezione(_ s: Sezione, formatoData: String = "mm/aaaa", lingua: String = "it",
                                   colonnaSingola: Bool = true) -> String {
        htmlSezione(s, Contesto(formatoData: formatoData, lingua: lingua, fotoDisponibile: false, formaFotoTema: "no", colonnaSingola: colonnaSingola))
    }

    static func htmlSezione(_ s: Sezione, _ x: Contesto) -> String {
        let voci = s.vociOrdinate().filter { $0.visibile }
        guard !voci.isEmpty else { return "" }
        var parti = voci.map { htmlVoce(s.tipo, $0, x) }.filter { !$0.isEmpty }
        if s.tipo == .interessi {
            parti = parti.enumerated().map { i, h in
                i < parti.count - 1 ? h.replacingOccurrences(of: "</article>", with: "<span class=\"sep\">, </span></article>") : h
            }
        }
        let corpoVoci = parti.joined(separator: "\n")
        guard !corpoVoci.isEmpty else { return "" }
        var classi = "sezione sezione-\(s.tipo.rawValue)"
        if x.colonnaSingola, s.tipo == .contatti { classi += " contatti-riga" }
        if x.colonnaSingola, s.tipo == .competenze { classi += " inline" }
        return """
        <section class="\(classi)" data-id="\(s.id)" data-tipo="\(s.tipo.rawValue)">
        <h2 class="titolo-sezione" data-blocco="titolo">\(Formattatore.escape(s.titolo(lingua: x.lingua)))</h2>
        <div class="voci">
        \(corpoVoci)
        </div>
        </section>
        """
    }

    static func e(_ s: String?) -> String { Formattatore.escape(s ?? "") }

    static func unisci(_ parti: [String?], _ sep: String = " · ") -> String? {
        let p = parti.compactMap { $0 }.filter { !$0.isEmpty }
        return p.isEmpty ? nil : p.joined(separator: sep)
    }

    static func testa(_ titolo: String?, _ sotto: String?, _ data: String?) -> String {
        guard titolo != nil || sotto != nil || data != nil else { return "" }
        var h = "<div class=\"v-testa\">"
        if let titolo { h += "<h3 class=\"v-titolo\">\(titolo)</h3>" }
        if let sotto { h += "<p class=\"v-sotto\">\(sotto)</p>" }
        if let data { h += "<p class=\"v-data\">\(data)</p>" }
        return h + "</div>"
    }

    static func testaLingua(_ lingua: String?, _ livello: String?, _ certificazione: String?) -> String {
        guard lingua != nil || livello != nil || certificazione != nil else { return "" }
        var h = "<div class=\"v-testa\">"
        if let lingua { h += "<h3 class=\"v-titolo\">\(lingua)</h3>" }
        if let livello { h += "<p class=\"v-data\">\(livello)</p>" }
        if let certificazione { h += "<p class=\"v-sotto\">\(certificazione)</p>" }
        return h + "</div>"
    }

    static func punti(_ elementi: [String]) -> String {
        guard !elementi.isEmpty else { return "" }
        return "<ul class=\"punti\">" + elementi.map { "<li>\(Formattatore.inLinea($0))</li>" }.joined() + "</ul>"
    }

    static func puntiConSeparatore(_ elementi: [String]) -> String {
        guard !elementi.isEmpty else { return "" }
        let n = elementi.count
        return "<ul class=\"punti\">" + elementi.enumerated().map { i, t in
            "<li>\(Formattatore.inLinea(t))\(i < n - 1 ? "<span class=\"sep\">, </span>" : "")</li>"
        }.joined() + "</ul>"
    }

    static func descrizione(_ t: String?) -> String {
        guard let t, !t.isEmpty else { return "" }
        return "<div class=\"v-testo\">\(Formattatore.paragrafi(t))</div>"
    }

    static func tag(_ etichetta: String, _ valori: [String]) -> String {
        guard !valori.isEmpty else { return "" }
        return "<p class=\"v-tag\"><b>\(e(etichetta)):</b> \(valori.map(e).joined(separator: ", "))</p>"
    }

    static func link(_ url: String) -> String {
        "<a href=\"\(e(url))\">\(e(Formattatore.sintesiURL(url)))</a>"
    }

    static func htmlVoce(_ tipo: TipoSezione, _ v: Voce, _ x: Contesto) -> String {
        let l = x.lingua
        let et = x.etichette
        func t(_ c: String) -> String? { v.testo(c, lingua: l).map { Formattatore.escape($0) } }
        func periodo() -> String? {
            Formattatore.periodo(inizio: v.data("inizio"), fine: v.data("fine"), inCorso: v.flag("inCorso"), formato: x.formatoData, lingua: l)
        }
        func data(_ c: String) -> String? { v.data(c).map { Formattatore.data($0, formato: x.formatoData, lingua: l) } }

        var corpo = ""
        switch tipo {
        case .contatti:
            return htmlContatti(v, x)
        case .profilo:
            corpo = descrizione(v.testo("testo", lingua: l))
        case .esperienze, .volontariato:
            let tipoLavoro = v.testo("tipo").flatMap { et.tipoLavoro($0) }
            let sotto = unisci([t(tipo == .esperienze ? "datore" : "ente"), t("citta"), tipoLavoro.map(e)])
            corpo = testa(t("ruolo"), sotto, periodo()) + descrizione(v.testo("descrizione", lingua: l))
                + punti(v.elencoTesti("punti", lingua: l)) + tag(et.competenze, v.elencoTesti("competenze", lingua: l))
        case .formazione:
            let sotto = unisci([t("istituto"), t("citta")])
            var extra: [String] = []
            if let voto = t("voto") { extra.append("<b>\(et.voto):</b> \(voto)") }
            if let ind = t("indirizzo") { extra.append("<b>\(et.indirizzoStudio):</b> \(ind)") }
            if let tesi = t("tesi") { extra.append("<b>\(et.tesi):</b> \(tesi)") }
            corpo = testa(t("titolo"), sotto, periodo())
                + (extra.isEmpty ? "" : "<p class=\"v-extra\">\(extra.joined(separator: " · "))</p>")
                + punti(v.elencoTesti("punti", lingua: l))
        case .competenze:
            let el = (v.campi["elementi"]?.elenco ?? []).compactMap { o -> String? in
                guard let o = o.oggetto, let n = o["nome"]?.testo(lingua: l) else { return nil }
                if let liv = o["livello"]?.testo(lingua: l), !liv.isEmpty { return "\(n) (\(liv))" }
                return n
            }
            corpo = testa(t("gruppo"), nil, nil) + puntiConSeparatore(el)
        case .lingue:
            let liv = v.testo("livello").map { e(et.livello($0)) }
            let cert = unisci([t("certificazione"), unisci([t("ente"), v.data("anno").map { String($0.anno) }], ", ")])
            corpo = testaLingua(t("lingua"), liv, cert)
        case .certificazioni:
            let scad = v.data("scadenza").map { "\(et.scadenza) \(Formattatore.data($0, formato: x.formatoData, lingua: l))" }
            let sotto = unisci([t("ente"), t("codice").map { "\(et.codice) \($0)" }, scad])
            corpo = testa(t("nome"), sotto, data("data"))
        case .progetti:
            corpo = testa(t("nome"), t("ruolo"), periodo()) + descrizione(v.testo("descrizione", lingua: l))
                + tag(et.tecnologie, v.elencoTesti("tecnologie", lingua: l))
                + (v.testo("link").map { "<p class=\"v-tag\">\(link($0))</p>" } ?? "")
        case .corsi:
            let ore = v.campi["ore"]?.numero.map { "\(Int($0)) \(et.ore)" }
            corpo = testa(t("nome"), unisci([t("ente"), ore]), data("data"))
        case .premi:
            corpo = testa(t("nome"), t("ente"), data("data")) + descrizione(v.testo("descrizione", lingua: l))
        case .pubblicazioni:
            corpo = testa(t("titolo"), t("sede"), data("data")) + descrizione(v.testo("descrizione", lingua: l))
                + (v.testo("link").map { "<p class=\"v-tag\">\(link($0))</p>" } ?? "")
        case .interessi:
            corpo = testa(t("nome"), nil, nil)
        case .referenze:
            if let testo = v.testo("testo", lingua: l) { corpo = descrizione(testo) }
            let contatti = unisci([t("email"), t("telefono")])
            if t("nome") != nil || contatti != nil {
                corpo += testa(t("nome"), unisci([t("ruolo"), contatti]), nil)
            }
        case .personalizzata:
            corpo = testa(t("titolo"), t("sottotitolo"), data("data")) + descrizione(v.testo("testo", lingua: l))
                + punti(v.elencoTesti("punti", lingua: l))
        case .intestazione, .consenso:
            return ""
        }
        guard !corpo.isEmpty else { return "" }
        if x.dateSinistra, tipo.haDate, let r = corpo.range(of: #"<p class="v-data">[^<]*</p>"#, options: .regularExpression) {
            let data = String(corpo[r]).replacingOccurrences(of: "<p class=\"v-data\">", with: "<p class=\"v-data\"><span class=\"nw\">")
                .replacingOccurrences(of: " – ", with: " –</span> <span class=\"nw\">").replacingOccurrences(of: "</p>", with: "</span></p>")
            corpo.removeSubrange(r)
            return "<article class=\"voce voce-\(tipo.rawValue) data-sx\" data-id=\"\(v.id)\" data-blocco=\"voce\">\(data)<div class=\"v-corpo\">\(corpo)</div></article>"
        }
        return "<article class=\"voce voce-\(tipo.rawValue)\" data-id=\"\(v.id)\" data-blocco=\"voce\">\(corpo)</article>"
    }

    static let icone: [String: String] = [
        "email": "<svg viewBox='0 0 24 24'><path d='M3 5h18a1 1 0 0 1 1 1v.5l-10 6.2L2 6.5V6a1 1 0 0 1 1-1zm19 3.9V18a1 1 0 0 1-1 1H3a1 1 0 0 1-1-1V8.9l10 6.2 10-6.2z'/></svg>",
        "telefono": "<svg viewBox='0 0 24 24'><path d='M6.6 10.8a15.1 15.1 0 0 0 6.6 6.6l2.2-2.2c.3-.3.7-.4 1-.2 1.1.4 2.3.6 3.6.6.6 0 1 .4 1 1V20c0 .6-.4 1-1 1A17 17 0 0 1 3 4c0-.6.4-1 1-1h3.5c.6 0 1 .4 1 1 0 1.3.2 2.5.6 3.6.1.3 0 .7-.2 1l-2.3 2.2z'/></svg>",
        "indirizzo": "<svg viewBox='0 0 24 24'><path d='M12 2a7 7 0 0 0-7 7c0 5.2 7 13 7 13s7-7.8 7-13a7 7 0 0 0-7-7zm0 9.5A2.5 2.5 0 1 1 12 6.5a2.5 2.5 0 0 1 0 5z'/></svg>",
        "nascita": "<svg viewBox='0 0 24 24'><path d='M20 7h-2.2A3 3 0 0 0 12 4.8 3 3 0 0 0 6.2 7H4a1 1 0 0 0-1 1v3h18V8a1 1 0 0 0-1-1zM9 7a1 1 0 1 1 2 0H9zm4 0a1 1 0 1 1 2 0h-2zM3 13v6a1 1 0 0 0 1 1h7v-7H3zm10 0v7h7a1 1 0 0 0 1-1v-6h-8z'/></svg>",
        "sito": "<svg viewBox='0 0 24 24'><path d='M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zm6.9 6h-2.9a15.7 15.7 0 0 0-1.4-3.6A8 8 0 0 1 18.9 8zM12 4c.8 1.2 1.5 2.5 1.9 4h-3.8c.4-1.5 1.1-2.8 1.9-4zM4.3 14a8.2 8.2 0 0 1 0-4h3.4a16.5 16.5 0 0 0 0 4H4.3zm.8 2h2.9c.3 1.3.8 2.5 1.4 3.6A8 8 0 0 1 5.1 16zM8 8H5.1a8 8 0 0 1 4.3-3.6C8.8 5.5 8.3 6.7 8 8zm4 12c-.8-1.2-1.5-2.5-1.9-4h3.8c-.4 1.5-1.1 2.8-1.9 4zm2.3-6H9.7a14.7 14.7 0 0 1 0-4h4.6a14.7 14.7 0 0 1 0 4zm.3 5.6c.6-1.1 1.1-2.3 1.4-3.6h2.9a8 8 0 0 1-4.3 3.6zm1.7-5.6a16.5 16.5 0 0 0 0-4h3.4a8.2 8.2 0 0 1 0 4h-3.4z'/></svg>",
        "link": "<svg viewBox='0 0 24 24'><path d='M10.6 13.4a1 1 0 0 1 0-1.4l3.5-3.5a1 1 0 1 1 1.4 1.4L12 13.4a1 1 0 0 1-1.4 0zM8.2 18.4a3.5 3.5 0 0 1-5-5l2.9-2.8a1 1 0 0 1 1.4 1.4l-2.8 2.9a1.5 1.5 0 0 0 2.1 2.1l2.9-2.8a1 1 0 0 1 1.4 1.4l-2.9 2.8zm8.5-5.6a1 1 0 0 1-1.4-1.4l2.8-2.9a1.5 1.5 0 0 0-2.1-2.1l-2.9 2.8a1 1 0 0 1-1.4-1.4l2.9-2.8a3.5 3.5 0 0 1 5 5l-2.9 2.8z'/></svg>",
        "linkedin": "<svg viewBox='0 0 24 24'><path d='M20.45 20.45h-3.56v-5.57c0-1.33-.02-3.04-1.85-3.04-1.85 0-2.14 1.45-2.14 2.94v5.67H9.35V9h3.41v1.56h.05c.48-.9 1.64-1.85 3.37-1.85 3.6 0 4.27 2.37 4.27 5.46v6.28zM5.34 7.43a2.06 2.06 0 1 1 0-4.13 2.06 2.06 0 0 1 0 4.13zM7.12 20.45H3.56V9h3.56v11.45zM22.22 0H1.77C.79 0 0 .77 0 1.73v20.54C0 23.23.79 24 1.77 24h20.45c.98 0 1.78-.77 1.78-1.73V1.73C24 .77 23.2 0 22.22 0z'/></svg>",
        "github": "<svg viewBox='0 0 16 16'><path d='M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38 0-.19-.01-.82-.01-1.49-2.01.37-2.53-.49-2.69-.94-.09-.23-.48-.94-.82-1.13-.28-.15-.68-.52-.01-.53.63-.01 1.08.58 1.23.82.72 1.21 1.87.87 2.33.66.07-.52.28-.87.51-1.07-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82.64-.18 1.32-.27 2-.27.68 0 1.36.09 2 .27 1.53-1.04 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.54.73.54 1.48 0 1.07-.01 1.93-.01 2.2 0 .21.15.46.55.38A8.01 8.01 0 0 0 16 8c0-4.42-3.58-8-8-8z'/></svg>",
        "patente": "<svg viewBox='0 0 24 24'><path d='M5 11l1.5-4.4A2.3 2.3 0 0 1 8.6 5h6.8a2.3 2.3 0 0 1 2.1 1.6L19 11h.4A1.6 1.6 0 0 1 21 12.6V17h-1.6v1.6a.9.9 0 0 1-.9.9h-1.2a.9.9 0 0 1-.9-.9V17H7.6v1.6a.9.9 0 0 1-.9.9H5.5a.9.9 0 0 1-.9-.9V17H3v-4.4A1.6 1.6 0 0 1 4.6 11H5zm2.1 0h9.8l-1.1-3.5a.8.8 0 0 0-.8-.5H9a.8.8 0 0 0-.8.5L7.1 11zM6.6 15.3a1.3 1.3 0 1 0 0-2.6 1.3 1.3 0 0 0 0 2.6zm10.8 0a1.3 1.3 0 1 0 0-2.6 1.3 1.3 0 0 0 0 2.6z'/></svg>",
        "nazionalita": "<svg viewBox='0 0 24 24'><path d='M5 3a1 1 0 0 1 1 1v.4c1.9-.9 3.7-.8 5.6.1 1.7.8 3.4.9 5.6-.2a1 1 0 0 1 1.4.9v8.3a1 1 0 0 1-.6.9c-2.6 1.3-4.8 1.2-6.9.2-1.6-.8-3.3-.8-5.1.2V21a1 1 0 1 1-2 0V4a1 1 0 0 1 1-1z'/></svg>",
        "trasferte": "<svg viewBox='0 0 24 24'><path d='M9 3h6a2 2 0 0 1 2 2v2h3a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V9a2 2 0 0 1 2-2h3V5a2 2 0 0 1 2-2zm0 4h6V5H9v2z'/></svg>",
    ]

    static func iconaLink(_ url: String) -> String {
        let u = url.lowercased()
        if u.contains("linkedin.") { return "linkedin" }
        if u.contains("github.") { return "github" }
        return "link"
    }

    static func voceContatto(_ icona: String, _ etichetta: String, _ valore: String) -> String {
        "<li><span class=\"icona\" aria-hidden=\"true\">\(icone[icona] ?? "")</span><span class=\"valore\"><span class=\"nascosto-vis\">\(e(etichetta)): </span>\(valore)</span></li>"
    }

    static func htmlContatti(_ v: Voce, _ x: Contesto) -> String {
        let et = x.etichette, l = x.lingua
        var voci: [String] = []
        if let m = v.testo("email") { voci.append(voceContatto("email", et.email, "<a href=\"mailto:\(e(m))\">\(e(m))</a>")) }
        if let tel = v.testo("telefono") {
            let href = tel.filter { $0.isNumber || $0 == "+" }
            voci.append(voceContatto("telefono", et.telefono, "<a href=\"tel:\(href)\">\(e(tel))</a>"))
        }
        var indirizzo: String?
        if v.flag("soloCitta") {
            indirizzo = unisci([v.testo("citta", lingua: l)], ", ")
        } else {
            let capCitta = unisci([v.testo("cap"), v.testo("citta", lingua: l)], " ")
            let prov = v.testo("provincia").map { "(\($0))" }
            indirizzo = unisci([v.testo("via", lingua: l), unisci([capCitta, prov], " "), v.testo("paese", lingua: l)], ", ")
        }
        if let i = indirizzo { voci.append(voceContatto("indirizzo", et.indirizzo, e(i))) }
        if let s = v.testo("sito") { voci.append(voceContatto("sito", et.sito, link(s))) }
        if let s = v.testo("linkedin") { voci.append(voceContatto("linkedin", "LinkedIn", link(s))) }
        if let s = v.testo("github") { voci.append(voceContatto("github", "GitHub", link(s))) }
        for o in v.campi["altriLink"]?.elenco ?? [] {
            if let o = o.oggetto, let url = o["url"]?.testo { voci.append(voceContatto(iconaLink(url), o["etichetta"]?.testo ?? et.sito, link(url))) }
        }
        if let d = v.data("dataNascita") {
            voci.append(voceContatto("nascita", et.nascita, e(Formattatore.data(d, formato: x.formatoData == "aaaa" ? "mm/aaaa" : x.formatoData, lingua: l))))
        }
        if let n = v.testo("nazionalita", lingua: l) { voci.append(voceContatto("nazionalita", et.nazionalita, e(n))) }
        if let p = v.testo("patente") {
            let soloCategorie = p.range(of: #"^[A-Za-z0-9]{1,3}([ ,/+]+[A-Za-z0-9]{1,3})*$"#, options: .regularExpression) != nil
            voci.append(voceContatto("patente", et.patente, e(soloCategorie ? "\(et.patente) \(p.uppercased())" : p)))
        }
        if v.flag("trasferte") { voci.append(voceContatto("trasferte", et.trasferte, e(et.trasferte))) }
        guard !voci.isEmpty else { return "" }
        voci = voci.enumerated().map { i, v in
            i == 0 ? v : v.replacingOccurrences(of: "<span class=\"nascosto-vis\">", with: "<span class=\"nascosto-vis\">| ")
        }
        return "<article class=\"voce voce-contatti\" data-id=\"\(v.id)\" data-blocco=\"voce\"><ul class=\"contatti\">\(voci.joined())</ul></article>"
    }
}
