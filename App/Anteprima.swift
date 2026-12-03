import SwiftUI
import WebKit
import CurriculumNucleo

final class PaginaWeb: WKWebView {
    var allaDimensione: (() -> Void)?
    override func layout() { super.layout(); allaDimensione?() }
    override func willOpenMenu(_ menu: NSMenu, with event: NSEvent) { menu.removeAllItems() }
}

@MainActor
final class AnteprimaModello: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
    let webView: PaginaWeb
    private let risorse = GestoreRisorse()
    var alSelezionare: ((String) -> Void)?
    var allaMisura: ((MisuraPagine) -> Void)?

    private(set) var ultimaFirma: String?
    private var ultimeParti: [String: String] = [:]
    private var caricata = false
    private var inCaricamento = false
    private var daMostrare: Impaginatore.Composizione?
    private var selezioneCorrente: String?
    private var scorrimento: Double = 0
    private var rinvio: Task<Void, Never>?

    var zoomFisso: Double? { didSet { applicaZoom() } }
    private(set) var zoomCorrente: Double = 1
    var allaVariazioneZoom: ((Double) -> Void)?

    override init() {
        let conf = WKWebViewConfiguration()
        conf.setURLSchemeHandler(risorse, forURLScheme: GestoreRisorse.schema)
        let contenuti = WKUserContentController()
        conf.userContentController = contenuti
        webView = PaginaWeb(frame: .zero, configuration: conf)
        super.init()
        contenuti.add(self, name: "seleziona")
        let js = """
        document.addEventListener('click', function (e) {
          var el = e.target.closest('[data-id]');
          window.webkit.messageHandlers.seleziona.postMessage(el ? el.dataset.id : '');
        }, true);
        """
        contenuti.addUserScript(WKUserScript(source: js, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        webView.navigationDelegate = self
        webView.allaDimensione = { [weak self] in self?.applicaZoom() }
        webView.setValue(false, forKey: "drawsBackground")
    }

    nonisolated func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        guard let id = m.body as? String else { return }
        MainActor.assumeIsolated { if !id.isEmpty { alSelezionare?(id) } }
    }

    func aggiorna(_ c: Curriculum, foto: Data?, selezione: String?, subito: Bool = false) {
        selezioneCorrente = selezione
        risorse.foto = { foto }
        let opzioni = OpzioniImpaginazione(lingua: c.documento.lingua, fotoDisponibile: foto != nil, anteprima: true)
        guard var comp = try? Impaginatore.composizione(c, opzioni: opzioni) else { return }
        if let foto {
            let v = "cvrisorse://r/foto?v=\(foto.count)-\(foto.hashValue)\""
            comp.html = comp.html.replacingOccurrences(of: "cvrisorse://r/foto\"", with: v)
            comp.parti = comp.parti.mapValues { $0.replacingOccurrences(of: "cvrisorse://r/foto\"", with: v) }
        }
        daMostrare = comp
        inCoda = true
        zoomFormato = c.stile.formato.larghezza
        rinvio?.cancel()
        if subito { Task { @MainActor in await applica() }; return }
        rinvio = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 150_000_000)
            guard !Task.isCancelled else { return }
            await applica()
        }
    }

    private var zoomFormato: Double = 595.276

    private func applica() async {
        guard let comp = daMostrare else { return }
        daMostrare = nil
        if caricata, !inCaricamento, comp.firma == ultimaFirma {
            for (id, html) in comp.parti where ultimeParti[id] != html {
                _ = try? await webView.callAsyncJavaScript("return CV.sostituisci(id, html);", arguments: ["id": id, "html": html], in: nil, contentWorld: .page)
            }
            ultimeParti = comp.parti
            await impagina()
            if daMostrare == nil { inCoda = false }
        } else {
            ultimaFirma = comp.firma
            ultimeParti = comp.parti
            scorrimento = (try? await webView.callAsyncJavaScript("return window.scrollY;", arguments: [:], in: nil, contentWorld: .page) as? Double) ?? scorrimento
            caricata = false
            inCaricamento = true
            webView.loadHTMLString(comp.html, baseURL: URL(string: "\(GestoreRisorse.schema)://r/"))
        }
    }

    nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        MainActor.assumeIsolated {
            Task { @MainActor in
                _ = try? await self.webView.callAsyncJavaScript("await document.fonts.ready; return true;", arguments: [:], in: nil, contentWorld: .page)
                await self.impagina()
                self.caricata = true
                self.inCaricamento = false
                self.ultimaVista = ""
                self.applicaZoom()
                _ = try? await self.webView.callAsyncJavaScript("window.scrollTo(0, y); return true;", arguments: ["y": self.scorrimento], in: nil, contentWorld: .page)
                if self.daMostrare != nil { await self.applica() } else { self.inCoda = false }
            }
        }
    }

    private func impagina() async {
        if let r = try? await webView.callAsyncJavaScript("await document.fonts.ready; return CV.impagina();", arguments: [:], in: nil, contentWorld: .page) as? [String: Any],
           let p = r["pagine"] as? Int {
            allaMisura?(MisuraPagine(pagine: p, altezza: (r["altezza"] as? Double) ?? 0, spinte: (r["spinte"] as? Int) ?? 0,
                                     blocchi: (r["blocchi"] as? Int) ?? 0, fattore: (r["fattore"] as? Double) ?? 1,
                                     voluto: (r["voluto"] as? Int) ?? 0, rispettato: (r["rispettato"] as? Bool) ?? true))
        }
        evidenzia(selezioneCorrente)
        applicaZoom()
    }

    private(set) var inCoda = false

    func pronta() async {
        try? await Task.sleep(nanoseconds: 20_000_000)
        while inCoda || inCaricamento { try? await Task.sleep(nanoseconds: 30_000_000) }
        try? await Task.sleep(nanoseconds: 80_000_000)
    }

    func evidenzia(_ id: String?) {
        selezioneCorrente = id
        guard caricata || inCaricamento == false else { return }
        webView.callAsyncJavaScript("CV.evidenzia(id); return true;", arguments: ["id": id ?? ""], in: nil, in: .page) { _ in }
    }

    func scorriA(_ id: String) {
        webView.callAsyncJavaScript("CV.scorriA(id); return true;", arguments: ["id": id], in: nil, in: .page) { _ in }
    }

    func sfuma(_ id: String, ms: Int) async {
        _ = try? await webView.callAsyncJavaScript("return CV.sfuma(id, ms);", arguments: ["id": id, "ms": ms], in: nil, contentWorld: .page)
        try? await Task.sleep(nanoseconds: UInt64(ms + 30) * 1_000_000)
    }

    func applicaZoom() {
        let larghezza = webView.bounds.width
        guard larghezza > 10 else { return }
        let z = zoomFisso ?? max(0.5, min(2.0, (larghezza - 2) / (zoomFormato + 48)))
        if abs(webView.magnification - z) > 0.001 {
            webView.magnification = z
            zoomCorrente = z
            allaVariazioneZoom?(z)
        }
        let vista = "\(Int((larghezza / z).rounded(.down)))x\(Int((webView.bounds.height / z).rounded(.down)))"
        guard caricata, vista != ultimaVista else { return }
        ultimaVista = vista
        webView.callAsyncJavaScript("""
            var s = document.documentElement.style;
            s.setProperty('--vista-w', w + 'px'); s.setProperty('--vista-h', h + 'px'); return true;
            """, arguments: ["w": (larghezza / z).rounded(.down), "h": (webView.bounds.height / z).rounded(.down)], in: nil, in: .page) { _ in }
    }

    private var ultimaVista = ""

    func ingrandisci(_ f: Double) { zoomFisso = max(0.4, min(3, (zoomFisso ?? zoomCorrente) * f)) }
    func adatta() { zoomFisso = nil }
    func cento() { zoomFisso = 1.0 }
}

struct VistaAnteprima: NSViewRepresentable {
    let modello: AnteprimaModello
    func makeNSView(context: Context) -> NSView {
        let contenitore = NSView()
        modello.webView.translatesAutoresizingMaskIntoConstraints = false
        contenitore.addSubview(modello.webView)
        NSLayoutConstraint.activate([
            modello.webView.leadingAnchor.constraint(equalTo: contenitore.leadingAnchor),
            modello.webView.trailingAnchor.constraint(equalTo: contenitore.trailingAnchor),
            modello.webView.topAnchor.constraint(equalTo: contenitore.topAnchor),
            modello.webView.bottomAnchor.constraint(equalTo: contenitore.bottomAnchor),
        ])
        return contenitore
    }
    func updateNSView(_ v: NSView, context: Context) {}
}
