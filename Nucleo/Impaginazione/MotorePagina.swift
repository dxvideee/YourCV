import Foundation
import AppKit
import WebKit
import PDFKit

public struct MisuraPagine: Equatable, Sendable {
    public var pagine: Int
    public var altezza: Double
    public var spinte: Int
    public var blocchi: Int
    public var fattore: Double = 1
    public var voluto: Int = 0
    public var rispettato: Bool = true

    public init(pagine: Int, altezza: Double, spinte: Int, blocchi: Int, fattore: Double = 1, voluto: Int = 0, rispettato: Bool = true) {
        self.pagine = pagine; self.altezza = altezza; self.spinte = spinte; self.blocchi = blocchi
        self.fattore = fattore; self.voluto = voluto; self.rispettato = rispettato
    }
}

public struct BloccoSpezzato: Equatable, Sendable {
    public var id: String
    public var pagina: Int
}

public enum ErroreMotore: Error, LocalizedError {
    case caricamento(String)
    case script(String)
    case pdf(String)
    public var errorDescription: String? {
        switch self {
        case .caricamento(let m): return T("Caricamento della pagina non riuscito: %@", m)
        case .script(let m): return T("Errore di impaginazione: %@", m)
        case .pdf(let m): return T("Esportazione PDF non riuscita: %@", m)
        }
    }
}

public final class GestoreRisorse: NSObject, WKURLSchemeHandler {
    public static let schema = "cvrisorse"
    public var foto: () -> Data? = { nil }

    public func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else { task.didFailWithError(URLError(.badURL)); return }
        let percorso = url.path
        var dati: Data?
        var mime = "application/octet-stream"
        if percorso == "/foto" {
            dati = foto(); mime = "image/jpeg"
        } else if percorso.hasPrefix("/caratteri/") {
            let nome = (percorso as NSString).lastPathComponent
            dati = try? Data(contentsOf: Temi.cartella.appendingPathComponent("caratteri").appendingPathComponent(nome))
            mime = "font/ttf"
        }
        guard let dati else { task.didFailWithError(URLError(.fileDoesNotExist)); return }
        let risposta = URLResponse(url: url, mimeType: mime, expectedContentLength: dati.count, textEncodingName: nil)
        task.didReceive(risposta)
        task.didReceive(dati)
        task.didFinish()
    }

    public func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

@MainActor
public final class MotorePagina: NSObject, WKNavigationDelegate {
    public let webView: WKWebView
    private let finestra: NSWindow
    private let risorse = GestoreRisorse()
    private var attesa: CheckedContinuation<Void, Error>?
    public private(set) var formato: FormatoPagina = .a4

    public override init() {
        let conf = WKWebViewConfiguration()
        conf.setURLSchemeHandler(risorse, forURLScheme: GestoreRisorse.schema)
        let wv = WKWebView(frame: NSRect(x: 0, y: 0, width: 595.276, height: 842), configuration: conf)
        wv.setValue(false, forKey: "drawsBackground")
        webView = wv
        finestra = NSWindow(contentRect: NSRect(x: -20000, y: -20000, width: 595.276, height: 842), styleMask: [.borderless],
                            backing: .buffered, defer: false)
        finestra.contentView = wv
        finestra.isReleasedWhenClosed = false
        super.init()
        wv.navigationDelegate = self
    }

    public func carica(html: String, formato: FormatoPagina, foto: Data?) async throws {
        self.formato = formato
        risorse.foto = { foto }
        webView.frame = NSRect(x: 0, y: 0, width: formato.larghezza, height: formato.altezza)
        try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
            attesa = c
            webView.loadHTMLString(html, baseURL: URL(string: "\(GestoreRisorse.schema)://r/"))
        }
        _ = try await eseguiAsync("await document.fonts.ready; return true;")
    }

    public func navigationDelegate_didFinish() { attesa?.resume(); attesa = nil }
    public nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        MainActor.assumeIsolated { navigationDelegate_didFinish() }
    }
    public nonisolated func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        MainActor.assumeIsolated { attesa?.resume(throwing: ErroreMotore.caricamento(error.localizedDescription)); attesa = nil }
    }
    public nonisolated func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        MainActor.assumeIsolated { attesa?.resume(throwing: ErroreMotore.caricamento(error.localizedDescription)); attesa = nil }
    }

    @discardableResult
    public func eseguiAsync(_ codice: String) async throws -> Any? {
        do {
            return try await webView.callAsyncJavaScript(codice, arguments: [:], in: nil, contentWorld: .page)
        } catch {
            throw ErroreMotore.script("\(error)")
        }
    }

    public func impagina() async throws -> MisuraPagine {
        guard let r = try await eseguiAsync("await document.fonts.ready; return CV.impagina();") as? [String: Any] else {
            throw ErroreMotore.script("risposta vuota")
        }
        let m = MisuraPagine(pagine: (r["pagine"] as? Int) ?? 1, altezza: (r["altezza"] as? Double) ?? formato.altezza,
                             spinte: (r["spinte"] as? Int) ?? 0, blocchi: (r["blocchi"] as? Int) ?? 0,
                             fattore: (r["fattore"] as? Double) ?? 1, voluto: (r["voluto"] as? Int) ?? 0,
                             rispettato: (r["rispettato"] as? Bool) ?? true)
        webView.frame = NSRect(x: 0, y: 0, width: formato.larghezza, height: m.altezza)
        finestra.setContentSize(NSSize(width: formato.larghezza, height: m.altezza))
        return m
    }

    public func blocchiSpezzati() async throws -> [BloccoSpezzato] {
        guard let r = try await eseguiAsync("return CV.verifica();") as? [[String: Any]] else { return [] }
        return r.map { BloccoSpezzato(id: ($0["id"] as? String) ?? "", pagina: ($0["pagina"] as? Int) ?? 0) }
    }

    public func misure() async throws -> [String: Any] {
        (try await eseguiAsync("return CV.misure();") as? [String: Any]) ?? [:]
    }

    public func testoVisibile() async throws -> String {
        (try await eseguiAsync("return CV.testoPagina();") as? String) ?? ""
    }

    public func pdf(titolo: String, autore: String?) async throws -> Data {
        let misura = try await impagina()
        _ = try await eseguiAsync("document.documentElement.classList.add('stampa'); return true;")
        var documento = PDFDocument()
        for k in 0..<misura.pagine {
            let conf = WKPDFConfiguration()
            conf.rect = CGRect(x: 0, y: CGFloat(k) * formato.altezza, width: formato.larghezza, height: formato.altezza)
            let dati: Data = try await withCheckedThrowingContinuation { c in
                webView.createPDF(configuration: conf) { r in
                    switch r {
                    case .success(let d): c.resume(returning: d)
                    case .failure(let e): c.resume(throwing: ErroreMotore.pdf(e.localizedDescription))
                    }
                }
            }
            guard let parziale = PDFDocument(data: dati), let pagina = parziale.page(at: 0) else {
                throw ErroreMotore.pdf("pagina \(k + 1) vuota")
            }
            documento.insert(pagina, at: k)
        }
        var attributi: [AnyHashable: Any] = [PDFDocumentAttribute.titleAttribute: titolo,
                                             PDFDocumentAttribute.creatorAttribute: "YourCV"]
        if let autore { attributi[PDFDocumentAttribute.authorAttribute] = autore }
        documento.documentAttributes = attributi
        guard let dati = documento.dataRepresentation() else { throw ErroreMotore.pdf("scrittura") }
        return dati
    }
}

public extension MotorePagina {
    static func renderizza(_ c: Curriculum, foto: Data? = nil, lingua: String? = nil) async throws -> (pdf: Data, misura: MisuraPagine) {
        let m = MotorePagina()
        let html = try Impaginatore.html(c, opzioni: OpzioniImpaginazione(lingua: lingua ?? c.documento.lingua, fotoDisponibile: foto != nil))
        try await m.carica(html: html, formato: c.stile.formato, foto: foto)
        let misura = try await m.impagina()
        let v = c.documento.sezione(tipo: .intestazione)?.voci.first
        let nome = [v?.testo("nome"), v?.testo("cognome")].compactMap { $0 }.joined(separator: " ")
        let pdf = try await m.pdf(titolo: Impaginatore.titoloDocumento(c.documento), autore: nome.isEmpty ? nil : nome)
        return (pdf, misura)
    }
}
