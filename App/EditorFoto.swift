import SwiftUI
import Vision
import UniformTypeIdentifiers
import CurriculumNucleo

extension StatoApp {
    func impostaFoto(da url: URL) {
        let accesso = url.startAccessingSecurityScopedResource()
        defer { if accesso { url.stopAccessingSecurityScopedResource() } }
        guard let dati = try? Data(contentsOf: url) else { errore = T("Impossibile leggere l'immagine."); return }
        impostaFoto(dati)
    }

    func impostaFoto(_ dati: Data) {
        guard let p = pacchetto, let v = documento?.sezione(tipo: .intestazione)?.voci.first else { return }
        guard let jpeg = FotoCV.preparata(dati) else { errore = T("Questo file non è un'immagine che si possa usare."); return }
        do { try p.salvaFoto(jpeg) } catch { errore = error.localizedDescription; return }
        let analisi = FotoCV.analizza(jpeg)
        var ops: [Operazione] = [.impostaCampo(voce: v.id, campo: "foto", valore: true)]
        let inq = analisi.inquadratura ?? (50, 50, 1)
        ops += [.impostaCampo(voce: v.id, campo: "fotoX", valore: .numero(inq.x)),
                .impostaCampo(voce: v.id, campo: "fotoY", valore: .numero(inq.y)),
                .impostaCampo(voce: v.id, campo: "fotoZoom", valore: .numero(inq.zoom))]
        if (gettoni?.testo("foto") ?? "no") == "no" { ops.append(.impostaGettone("foto", "cerchio")) }
        applicaOperazione(.gruppo(T("Foto"), ops), nome: T("Foto"))
        fotoVersione += 1
        aggiornaAnteprimaSubito()
    }

    func rimuoviFoto() {
        guard let p = pacchetto, p.haFoto else { return }
        let copia = p.fotoDati()
        do { try p.rimuoviFoto() } catch { errore = error.localizedDescription; return }
        if let v = documento?.sezione(tipo: .intestazione)?.voci.first { imposta(voce: v.id, campo: "foto", valore: false) }
        fotoVersione += 1
        aggiornaAnteprimaSubito()
        mostraBolla(T("Foto rimossa"), azione: T("Annulla"))
        fotoDaRipristinare = copia
    }

    func ripristinaFotoRimossa() -> Bool {
        guard let d = fotoDaRipristinare, let p = pacchetto else { return false }
        fotoDaRipristinare = nil
        try? p.salvaFoto(d)
        fotoVersione += 1
        annulla()
        aggiornaAnteprimaSubito()
        return true
    }

    func scegliFoto() {
        let pannello = NSOpenPanel()
        pannello.allowedContentTypes = [.image]
        pannello.allowsMultipleSelection = false
        pannello.message = T("Scegli una foto per il CV")
        guard pannello.runModal() == .OK, let u = pannello.url else { return }
        impostaFoto(da: u)
    }
}

enum FotoCV {
    static func preparata(_ dati: Data, lato: CGFloat = 1200) -> Data? {
        guard let src = CGImageSourceCreateWithData(dati as CFData, nil) else { return nil }
        let opzioni: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: lato]
        guard let img = CGImageSourceCreateThumbnailAtIndex(src, 0, opzioni as CFDictionary) else { return nil }
        let rep = NSBitmapImageRep(cgImage: img)
        return rep.representation(using: .jpeg, properties: [.compressionFactor: 0.88])
    }

    struct Analisi {
        var larghezza = 0, altezza = 0
        var volti = 0
        var inquadratura: (x: Double, y: Double, zoom: Double)?
        var avvisi: [String] {
            var a: [String] = []
            if min(larghezza, altezza) > 0 && min(larghezza, altezza) < 300 { a.append(T("Risoluzione bassa: in stampa si vedrà sgranata.")) }
            if volti == 0 { a.append(T("Nessun volto riconosciuto: controlla l'inquadratura.")) }
            if volti > 1 { a.append(T("Ci sono più persone: in un CV la foto è solo tua.")) }
            return a
        }
    }

    static func analizza(_ dati: Data, forma rapporto: Double = 1) -> Analisi {
        var a = Analisi()
        guard let src = CGImageSourceCreateWithData(dati as CFData, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return a }
        a.larghezza = img.width; a.altezza = img.height
        let richiesta = VNDetectFaceRectanglesRequest()
        try? VNImageRequestHandler(cgImage: img).perform([richiesta])
        let volti = (richiesta.results ?? []).sorted { $0.boundingBox.width * $0.boundingBox.height > $1.boundingBox.width * $1.boundingBox.height }
        a.volti = volti.count
        guard let v = volti.first else { return a }
        let b = v.boundingBox
        let cx = Double(b.midX), cy = 1 - Double(b.midY) - Double(b.height) * 0.08
        a.inquadratura = inquadra(centro: (cx, cy), altezzaViso: Double(b.height) * 1.25,
                                  immagine: (Double(img.width), Double(img.height)), riquadro: rapporto)
        return a
    }

    static func inquadra(centro: (Double, Double), altezzaViso: Double, immagine: (Double, Double), riquadro: Double) -> (x: Double, y: Double, zoom: Double) {
        let W = 100.0, H = 100.0 / riquadro
        let s = max(W / immagine.0, H / immagine.1)
        let dw = immagine.0 * s, dh = immagine.1 * s
        let zoom = min(3, max(1, (0.5 * H) / (altezzaViso * dh)))
        func posizione(_ f: Double, _ u: Double, _ lato: Double, _ disegnato: Double) -> Double {
            let o = (lato - disegnato) * f
            let x = o + u * disegnato
            let origine = lato * f
            return origine + zoom * (x - origine)
        }
        func migliore(_ u: Double, _ lato: Double, _ disegnato: Double, meta: Double) -> Double {
            var meglio = 50.0, errore = Double.infinity
            for passo in 0...200 {
                let f = Double(passo) / 200
                let e = abs(posizione(f, u, lato, disegnato) - meta * lato)
                if e < errore { errore = e; meglio = f * 100 }
            }
            return meglio
        }
        return (migliore(centro.0, W, dw, meta: 0.5), migliore(centro.1, H, dh, meta: 0.45), (zoom * 100).rounded() / 100)
    }
}

struct EditorFoto: View {
    @EnvironmentObject var stato: StatoApp
    let voce: Voce
    @State private var immagine: NSImage?
    @State private var analisi = FotoCV.Analisi()
    @State private var inizioTrascinamento: (Double, Double)?
    @State private var sopra = false

    private var forma: String {
        let scelta = voce.testo("fotoForma") ?? "tema"
        let tema = stato.gettoni?.testo("foto") ?? "cerchio"
        return scelta == "tema" ? (tema == "no" ? "cerchio" : tema) : scelta
    }
    private var rapporto: Double { forma == "ovale" ? 8.4 / 11 : 1 }
    private var zoom: Double { voce.campi["fotoZoom"]?.numero ?? 1 }
    private var fx: Double { voce.campi["fotoX"]?.numero ?? 50 }
    private var fy: Double { voce.campi["fotoY"]?.numero ?? 50 }

    var body: some View {
        Section(T("Foto")) {
            HStack(alignment: .center, spacing: 14) {
                cornice
                VStack(alignment: .leading, spacing: 6) {
                    Button(immagine == nil ? T("Scegli…") : T("Sostituisci…")) { stato.scegliFoto() }
                        .accessibilityIdentifier("scegli-foto")
                    if immagine != nil {
                        Button(T("Rimuovi"), role: .destructive) { stato.rimuoviFoto() }
                            .accessibilityIdentifier("rimuovi-foto")
                        Button(T("Centra sul viso")) { centra() }
                            .disabled(analisi.inquadratura == nil)
                            .help(T("Inquadra il viso al centro della cornice"))
                    }
                }
                .buttonStyle(.bordered)
                Spacer(minLength: 0)
            }
            if immagine != nil {
                Toggle(T("Mostra la foto"), isOn: Binding(get: { voce.flag("foto") }, set: { stato.imposta(voce: voce.id, campo: "foto", valore: .booleano($0)) }))
                    .toggleStyle(.switch)
                Picker(T("Forma"), selection: Binding(get: { voce.testo("fotoForma") ?? "tema" }, set: { stato.imposta(voce: voce.id, campo: "fotoForma", valore: $0 == "tema" ? nil : .testo($0)) })) {
                    Text(T("Come il modello")).tag("tema")
                    Divider()
                    Text(T("Cerchio")).tag("cerchio")
                    Text(T("Ovale")).tag("ovale")
                    Text(T("Quadrato")).tag("quadrato")
                }
                LabeledContent(T("Ingrandimento")) {
                    Slider(value: Binding(get: { zoom }, set: { stato.imposta(voce: voce.id, campo: "fotoZoom", valore: .numero(($0 * 100).rounded() / 100)) }), in: 1...3)
                        .accessibilityIdentifier("foto-zoom")
                }
                LabeledContent(T("Dimensione")) {
                    let k = stato.gettoni?.numero("fotoDimensione") ?? 100
                    HStack {
                        Slider(value: Binding(get: { k }, set: { stato.imposta(gettone: "fotoDimensione", .numero(($0 / 5).rounded() * 5)) }), in: 70...130)
                            .accessibilityIdentifier("foto-dimensione")
                        Text("\(Int(k))%").monospacedDigit().foregroundStyle(.secondary).frame(width: 38, alignment: .trailing)
                    }
                }
                ForEach(analisi.avvisi, id: \.self) { a in
                    Label(a, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange).font(.caption)
                }
            }
        }
        .task(id: stato.fotoVersione) { carica() }
    }

    private var cornice: some View {
        let W: CGFloat = 92, H = W / rapporto
        return ZStack {
            if let i = immagine {
                let s = max(W / i.size.width, H / i.size.height)
                let dw = i.size.width * s, dh = i.size.height * s
                Image(nsImage: i)
                    .resizable()
                    .frame(width: dw, height: dh)
                    .offset(x: (W - dw) * (fx / 100) + dw / 2 - W / 2, y: (H - dh) * (fy / 100) + dh / 2 - H / 2)
                    .scaleEffect(zoom, anchor: UnitPoint(x: fx / 100, y: fy / 100))
                    .frame(width: W, height: H)
                    .gesture(trascina(dw: dw, dh: dh, W: W, H: H))
            } else {
                Image(systemName: "person.crop.circle.badge.plus")
                    .font(.system(size: 30)).foregroundStyle(.secondary)
                    .frame(width: W, height: H)
                    .background(Color.primary.opacity(0.06))
            }
        }
        .frame(width: W, height: H)
        .clipShape(formaVista)
        .overlay(formaVista.stroke(sopra ? Color.accentColor : Color.primary.opacity(0.15), lineWidth: sopra ? 2 : 1))
        .onTapGesture { if immagine == nil { stato.scegliFoto() } }
        .onDrop(of: [.fileURL, .image], isTargeted: $sopra) { provider in
            guard let p = provider.first else { return false }
            if p.canLoadObject(ofClass: URL.self) {
                _ = p.loadObject(ofClass: URL.self) { u, _ in if let u { Task { @MainActor in stato.impostaFoto(da: u) } } }
            } else {
                p.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { d, _ in if let d { Task { @MainActor in stato.impostaFoto(d) } } }
            }
            return true
        }
        .help(immagine == nil ? T("Scegli o trascina qui una foto") : T("Trascina per inquadrare"))
        .accessibilityElement()
        .accessibilityLabel(T("Foto"))
        .animation(.smooth(duration: 0.2), value: forma)
    }

    private var formaVista: AnyShape {
        switch forma {
        case "quadrato": return AnyShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        case "ovale": return AnyShape(Ellipse())
        default: return AnyShape(Circle())
        }
    }

    private func trascina(dw: CGFloat, dh: CGFloat, W: CGFloat, H: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { g in
                if inizioTrascinamento == nil { inizioTrascinamento = (fx, fy) }
                guard let (x0, y0) = inizioTrascinamento else { return }
                let eccessoX = max(1, dw * zoom - W), eccessoY = max(1, dh * zoom - H)
                let nx = min(100, max(0, x0 - Double(g.translation.width / eccessoX) * 100))
                let ny = min(100, max(0, y0 - Double(g.translation.height / eccessoY) * 100))
                stato.impostaInquadratura(voce: voce.id, x: nx, y: ny)
            }
            .onEnded { _ in inizioTrascinamento = nil }
    }

    private func carica() {
        guard let d = stato.pacchetto?.fotoDati() else { immagine = nil; analisi = .init(); return }
        immagine = NSImage(data: d)
        analisi = FotoCV.analizza(d, forma: rapporto)
    }

    private func centra() {
        guard let d = stato.pacchetto?.fotoDati(), let i = FotoCV.analizza(d, forma: rapporto).inquadratura else { return }
        stato.applicaOperazione(.gruppo(T("Inquadratura"), [
            .impostaCampo(voce: voce.id, campo: "fotoX", valore: .numero(i.x)),
            .impostaCampo(voce: voce.id, campo: "fotoY", valore: .numero(i.y)),
            .impostaCampo(voce: voce.id, campo: "fotoZoom", valore: .numero(i.zoom)),
        ]), nome: T("Inquadratura"))
    }
}
