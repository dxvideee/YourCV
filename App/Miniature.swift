import SwiftUI
import WebKit
import CurriculumNucleo

@MainActor
final class Miniature: ObservableObject {
    static let condivise = Miniature()

    @Published private(set) var immagini: [String: NSImage] = [:]
    private var inCoda: [(chiave: String, lavoro: () async -> NSImage?)] = []
    private var richieste: Set<String> = []
    private var attivo = false
    private var motore: MotorePagina?

    func cv(_ p: Pacchetto) -> NSImage? {
        let chiave = "cv:\(p.url.path)|\(p.modificato.timeIntervalSince1970)"
        if let i = immagini[chiave] { return i }
        chiedi(chiave) { [weak self] in
            guard let self, let c = try? p.carica() else { return nil }
            return await self.rendi(c, foto: p.fotoDati())
        }
        return immagini.first { $0.key.hasPrefix("cv:\(p.url.path)|") }?.value
    }

    func modello(_ tema: String, lingua: String, formato: FormatoPagina, foto: Bool = true) -> NSImage? {
        let chiave = "tema:\(tema)|\(lingua)|\(formato.id)|\(foto)"
        if let i = immagini[chiave] { return i }
        chiedi(chiave) { [weak self] in
            guard let self else { return nil }
            var c = Esempio.curriculum(tema: tema)
            c.documento.lingua = lingua
            c.stile.formato = formato
            if !foto { c.stile.gettoni["foto"] = "no" }
            return await self.rendi(c, foto: FotoSegnaposto.jpeg())
        }
        return nil
    }

    private func chiedi(_ chiave: String, _ lavoro: @escaping () async -> NSImage?) {
        guard !richieste.contains(chiave) else { return }
        richieste.insert(chiave)
        inCoda.append((chiave, lavoro))
        avvia()
    }

    private func avvia() {
        guard !attivo, !inCoda.isEmpty else { return }
        attivo = true
        let (chiave, lavoro) = inCoda.removeFirst()
        Task { @MainActor in
            if let img = await lavoro() {
                let prefisso = chiave.components(separatedBy: "|").first ?? chiave
                for k in immagini.keys where k.hasPrefix(prefisso + "|") && k != chiave { immagini[k] = nil }
                immagini[chiave] = img
            }
            attivo = false
            avvia()
        }
    }

    private func rendi(_ c: Curriculum, foto: Data?) async -> NSImage? {
        let m = motore ?? MotorePagina()
        motore = m
        guard let html = try? Impaginatore.html(c, opzioni: OpzioniImpaginazione(lingua: c.documento.lingua, fotoDisponibile: foto != nil)) else { return nil }
        do {
            try await m.carica(html: html, formato: c.stile.formato, foto: foto)
            _ = try await m.impagina()
            let conf = WKSnapshotConfiguration()
            conf.rect = CGRect(x: 0, y: 0, width: c.stile.formato.larghezza, height: c.stile.formato.altezza)
            conf.snapshotWidth = 360
            return try await m.webView.takeSnapshot(configuration: conf)
        } catch { return nil }
    }
}

struct Foglietto: View {
    let immagine: NSImage?
    var formato: FormatoPagina = .a4

    var body: some View {
        ZStack {
            Rectangle().fill(Color.white)
            if let immagine {
                Image(nsImage: immagine).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
                    .transition(.opacity)
            } else {
                ProgressView().controlSize(.small)
            }
        }
        .aspectRatio(formato.larghezza / formato.altezza, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(.black.opacity(0.08)))
        .shadow(color: .black.opacity(0.14), radius: 3, y: 1)
        .animation(.easeOut(duration: 0.2), value: immagine != nil)
    }
}
