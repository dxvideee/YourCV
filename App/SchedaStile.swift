import SwiftUI
import CurriculumNucleo

struct SchedaStile: View {
    @EnvironmentObject var stato: StatoApp
    @State private var cssAperto = false

    var body: some View {
        if let g = stato.gettoni, let c = stato.curriculum {
            Form {
                Section(T("Modello")) {
                    GalleriaModelli(selezione: Binding(get: { c.stile.tema }, set: { stato.impostaTema($0) }),
                                    lingua: c.documento.lingua, formato: c.stile.formato,
                                    foto: stato.pacchetto?.haFoto ?? false, colonne: 3)
                        .padding(.vertical, 4)
                        .accessibilityIdentifier("stile-tema")
                }
                Section(T("Documento")) {
                    Picker(T("Lingua del CV"), selection: Binding(get: { c.documento.lingua }, set: { stato.impostaLinguaCV($0) })) {
                        ForEach(Lingue.supportate, id: \.self) { Text(Lingue.nomi[$0] ?? $0).tag($0) }
                    }
                    .help(T("La lingua di titoli, date ed etichette nel PDF"))
                    .accessibilityIdentifier("stile-lingua")
                    Picker(T("Paese"), selection: Binding(get: { c.documento.paese ?? "IT" }, set: { stato.impostaPaese($0) })) {
                        ForEach(StandardPaese.tutti, id: \.id) { Text(T($0.nome)).tag($0.id) }
                    }
                    .help(T("Le consuetudini del paese a cui mandi il CV: l'esame ne tiene conto"))
                    .accessibilityIdentifier("stile-paese")
                    Picker(T("Formato"), selection: Binding(get: { c.stile.formato.id }, set: { id in
                        if let f = FormatoPagina.tutti.first(where: { $0.id == id }) { stato.impostaFormato(f) }
                    })) {
                        ForEach(FormatoPagina.tutti, id: \.id) { Text($0.id).tag($0.id) }
                    }
                    .accessibilityIdentifier("stile-formato")
                    scelta("pagine", g, segmentato: true)
                        .help(T("Il CV si adatta da solo alle pagine scelte: testo, spazi, nome e foto"))
                    if stato.misura.voluto > 0 {
                        if !stato.misura.rispettato {
                            Label(stato.misura.voluto == 1 ? T("Non entra in una pagina nemmeno stringendo: nascondi qualche voce")
                                                         : T("Non entra in %d pagine nemmeno stringendo: nascondi qualche voce", stato.misura.voluto),
                                  systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange).font(.callout)
                                .accessibilityIdentifier("pagine-avviso")
                        } else if abs(stato.misura.fattore - 1) >= 0.005 {
                            Text(T("Adattato al %d%%", Int((stato.misura.fattore * 100).rounded())))
                                .foregroundStyle(.secondary).font(.callout)
                                .accessibilityIdentifier("pagine-fattore")
                        }
                    }
                }
                Section(T("Impaginazione")) {
                    scelta("disposizione", g)
                    if g.disposizione == "barra-laterale" { scelta("latoBarra", g, segmentato: true) }
                }
                if g.disposizione == "barra-laterale" || g.disposizione == "due-colonne" {
                    Section(T("Colonne")) { Colonne() }
                }
                Section(T("Testo")) {
                    scelta("coppiaCaratteri", g)
                    numero("corpo", g)
                    scelta("densita", g, segmentato: true)
                    numero("margini", g)
                }
                Section(T("Colori")) {
                    colore("accento", g); colore("colore", g); colore("sfondo", g)
                }
                Section(T("Titoli e voci")) {
                    scelta("titoloCaso", g)
                    scelta("titoloDecorazione", g)
                    scelta("posizioneDate", g, segmentato: true)
                    scelta("formatoDate", g)
                    scelta("formaPunti", g)
                    scelta("icone", g, segmentato: true)
                }
                Section(T("Foto")) {
                    scelta("foto", g)
                    if g.testo("foto") != "no" { numero("fotoDimensione", g) }
                }
                Section {
                    Button(T("Ripristina il modello")) { stato.ripristinaGettoni() }
                        .disabled(c.stile.gettoni.keys.allSatisfy { $0 == "pagine" } && c.stile.colonne.isEmpty)
                        .accessibilityIdentifier("ripristina-tema")
                }
                Section {
                    DisclosureGroup(T("Avanzate"), isExpanded: $cssAperto) {
                        TextEditor(text: Binding(get: { c.stile.cssAvanzato ?? "" }, set: { stato.impostaCssAvanzato($0) }))
                            .font(.system(.caption, design: .monospaced))
                            .frame(minHeight: 90)
                            .scrollContentBackground(.hidden)
                            .padding(4)
                            .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 5))
                            .accessibilityIdentifier("css-avanzato")
                        Text(T("CSS applicato sopra al modello.")).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .formStyle(.grouped)
            .animation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .easeOut(duration: 0.18), value: g.disposizione)
        }
    }

    private func scelta(_ id: String, _ g: GettoniRisolti, segmentato: Bool = false) -> some View {
        let def = Gettoni.definizione(id)!
        guard case .scelta(let opzioni) = def.tipo else { return AnyView(EmptyView()) }
        let sel = Binding(get: { g.testo(id) }, set: { stato.imposta(gettone: id, .testo($0)) })
        if segmentato {
            return AnyView(Picker(T(def.etichetta), selection: sel) { ForEach(opzioni, id: \.valore) { Text(T($0.etichetta)).tag($0.valore) } }
                .pickerStyle(.segmented).accessibilityIdentifier("stile-\(id)"))
        }
        return AnyView(Picker(T(def.etichetta), selection: sel) { ForEach(opzioni, id: \.valore) { Text(T($0.etichetta)).tag($0.valore) } }
            .accessibilityIdentifier("stile-\(id)"))
    }

    private func numero(_ id: String, _ g: GettoniRisolti) -> some View {
        let def = Gettoni.definizione(id)!
        guard case .numero(let mn, let mx, let passo, let unità) = def.tipo else { return AnyView(EmptyView()) }
        let v = Binding(get: { g.numero(id) }, set: { stato.imposta(gettone: id, .numero($0)) })
        return AnyView(LabeledContent(T(def.etichetta)) {
            HStack(spacing: 6) {
                Text(String(format: passo < 1 ? "%.1f" : "%.0f", g.numero(id)) + " \(unità)").monospacedDigit().foregroundStyle(.secondary)
                Stepper("", value: v, in: mn...mx, step: passo).labelsHidden()
            }
        }.accessibilityIdentifier("stile-\(id)"))
    }

    private func colore(_ id: String, _ g: GettoniRisolti) -> some View {
        let def = Gettoni.definizione(id)!
        return ColorPicker(T(def.etichetta), selection: Binding(
            get: { Color(hex: g.testo(id)) },
            set: { stato.imposta(gettone: id, .testo($0.hex)) }), supportsOpacity: false)
            .accessibilityIdentifier("stile-\(id)")
    }
}

struct Colonne: View {
    @EnvironmentObject var stato: StatoApp

    var body: some View {
        if let c = stato.curriculum, let t = stato.temaAttuale, let g = stato.gettoni {
            ForEach(c.documento.sezioni.filter { ![.intestazione, .consenso].contains($0.tipo) && $0.visibile }) { s in
                let attuale = Impaginatore.colonnaDi(s, tema: t, stile: c.stile, disposizione: g.disposizione)
                Picker(s.titolo(lingua: c.documento.lingua), selection: Binding(get: { attuale }, set: { stato.impostaColonna(sezione: s.id, $0) })) {
                    Text(T("Principale")).tag("principale")
                    Text(T("Laterale")).tag("laterale")
                }
                .accessibilityIdentifier("colonna-\(s.tipo.rawValue)")
            }
        }
    }
}

extension Color {
    init(hex: String) {
        var h = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        if h.count == 3 { h = h.map { "\($0)\($0)" }.joined() }
        let n = UInt64(h, radix: 16) ?? 0
        self.init(.sRGB, red: Double((n >> 16) & 255) / 255, green: Double((n >> 8) & 255) / 255, blue: Double(n & 255) / 255)
    }

    var hex: String {
        let c = NSColor(self).usingColorSpace(.sRGB) ?? .black
        return String(format: "#%02x%02x%02x", Int(round(c.redComponent * 255)), Int(round(c.greenComponent * 255)), Int(round(c.blueComponent * 255)))
    }
}
