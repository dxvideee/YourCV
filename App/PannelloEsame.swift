import SwiftUI
import CurriculumNucleo

extension StatoApp {
    func apriEsame() {
        guard curriculum != nil else { return }
        mostraEsame = true
        if esameScaduto || esame == nil { eseguiEsame() }
    }

    func eseguiEsame() {
        guard let c = curriculum, let p = pacchetto, !esameInCorso else { return }
        salvaSubito()
        esameInCorso = true
        let foto = p.fotoDati()
        Task { @MainActor in
            defer { esameInCorso = false }
            do {
                let e = try await Esame.esegui(c, foto: foto)
                withAnimation(.smooth(duration: 0.3)) { esame = e }
                esameScaduto = curriculum != c
            } catch {
                errore = T("Esame non riuscito: %@", error.localizedDescription)
            }
        }
    }

    func impostaPaese(_ id: String) {
        guard var d = documento, d.paese != id else { return }
        d.paese = id
        applicaDocumento(d, nome: T("Paese"))
    }

    func impostaLinguaCV(_ l: String) {
        guard var d = documento, d.lingua != l else { return }
        d.lingua = l
        applicaDocumento(d, nome: T("Lingua del CV"))
    }

    func correggi(_ r: Rilievo) {
        guard let corr = r.correzione, let c = curriculum, let d = documento else { return }
        switch corr {
        case .formato(let f):
            impostaFormato(f)
        case .titoloStandard(let sid):
            impostaTitoloStandard(sezione: sid)
        case .togliCampo(let v, let campo):
            imposta(voce: v, campo: campo, valore: nil)
        case .togliFoto(let v):
            imposta(voce: v, campo: "foto", valore: false)
        case .gettone(let k, let v):
            imposta(gettone: k, v)
        case .aggiungiConsenso:
            var s = Sezione(tipo: .consenso)
            s.voci = [Voce(campi: ["testo": .testo(ModelliIniziali.testoConsenso)])]
            applicaOperazione(.inserisciSezione(s, indice: d.sezioni.count), nome: T("Consenso"))
        case .stringi:
            let massimo = StandardPaese.di(d.paese).pagineMassime
            let voluto = r.id.hasPrefix("grafica.ultima-vuota") ? max(1, pagine - 1) : (r.id.hasPrefix("grafica.pagine-junior") ? 1 : massimo)
            imposta(gettone: "pagine", .testo(String(voluto)))
        }
        eseguiEsame()
    }

    func vaiA(_ r: Rilievo) {
        mostraEsame = false
        if let v = r.voce, let d = documento, let (s, _) = d.voce(v) {
            espansi.insert(s.id)
            seleziona(s.tipo.èUnica ? .sezione(s.id) : .voce(v))
        } else if let s = r.sezione {
            seleziona(.sezione(s))
        }
        scheda = .contenuto
        ispettoreVisibile = true
    }
}

struct BottoneEsame: View {
    @EnvironmentObject var stato: StatoApp

    var body: some View {
        Button { stato.apriEsame() } label: {
            if let e = stato.esame {
                Label {
                    Text(T("Esame"))
                } icon: {
                    Text("\(e.punteggio)")
                        .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(stato.esameScaduto ? Color.secondary : ColoreEsito.di(e.punteggio))
                        .contentTransition(.numericText(value: Double(e.punteggio)))
                }
            } else {
                Label(T("Esame"), systemImage: "checkmark.seal")
            }
        }
        .help(stato.esame.map { T("Punteggio %d su 100: %@", $0.punteggio, $0.giudizio) } ?? T("Esamina il CV come un selezionatore e un ATS"))
        .accessibilityIdentifier("esame")
    }
}

enum ColoreEsito {
    static func di(_ p: Int) -> Color {
        switch p {
        case 90...: return .green
        case 75..<90: return .mint
        case 55..<75: return .orange
        default: return .red
        }
    }
    static func di(_ g: Gravita) -> Color {
        switch g { case .errore: return .red; case .avviso: return .orange; case .suggerimento: return .blue }
    }
    static func simbolo(_ g: Gravita) -> String {
        switch g { case .errore: return "xmark.octagon.fill"; case .avviso: return "exclamationmark.triangle.fill"; case .suggerimento: return "lightbulb.fill" }
    }
}

struct PannelloEsame: View {
    @EnvironmentObject var stato: StatoApp
    var altezzaFinestra: CGFloat = 760
    @Environment(\.dismiss) private var chiudi
    @State private var filtro: Categoria?
    @State private var testoAperto = false

    private var rilievi: [Rilievo] {
        (stato.esame?.rilievi ?? []).filter { filtro == nil || $0.categoria == filtro }
    }

    var body: some View {
        VStack(spacing: 0) {
            testata
            Divider()
            if let e = stato.esame {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        categorie(e)
                        if rilievi.isEmpty {
                            ContentUnavailableView(T("Niente da segnalare"), systemImage: "checkmark.seal.fill",
                                                   description: Text(filtro == nil ? T("Il CV rispetta tutte le regole controllate.") : T("Nessun rilievo in questa categoria.")))
                                .frame(maxWidth: .infinity).padding(.vertical, 4)
                        } else {
                            VStack(spacing: 8) {
                                ForEach(rilievi) { r in RigaRilievo(rilievo: r) }
                            }
                        }
                        testoATS(e)
                    }
                    .padding(20)
                }
            } else {
                VStack(spacing: 12) {
                    ProgressView().controlSize(.large)
                    Text(T("Esame in corso…")).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: 620, height: max(380, min(680, altezzaFinestra - 70)))
    }

    private var testata: some View {
        HStack(alignment: .center, spacing: 18) {
            AnelloPunteggio(punteggio: stato.esame?.punteggio, inCorso: stato.esameInCorso)
            VStack(alignment: .leading, spacing: 4) {
                Text(stato.esame?.giudizio ?? T("Esame del CV"))
                    .font(.title2.weight(.semibold))
                Text(T("Controlla come un ATS legge il PDF, cosa manca, l'impaginazione e le consuetudini del paese."))
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Picker(T("Paese"), selection: Binding(get: { stato.documento?.paese ?? "IT" }, set: { stato.impostaPaese($0); stato.eseguiEsame() })) {
                        ForEach(StandardPaese.tutti, id: \.id) { p in Text(T(p.nome)).tag(p.id) }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .help(T("Le regole del paese a cui mandi il CV"))
                    if stato.esameScaduto && stato.esame != nil && !stato.esameInCorso {
                        Button { stato.eseguiEsame() } label: { Label(T("Esamina di nuovo"), systemImage: "arrow.clockwise") }
                            .help(T("Il CV è cambiato dall'ultimo esame"))
                    }
                }
                .padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .overlay(alignment: .topTrailing) {
            Button { chiudi() } label: {
                Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.secondary)
                    .frame(width: 24, height: 24).background(Color.primary.opacity(0.06), in: Circle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .help(T("Chiudi"))
            .accessibilityLabel(T("Chiudi"))
            .padding(14)
        }
    }

    private func categorie(_ e: EsitoEsame) -> some View {
        HStack(spacing: 8) {
            ForEach(Categoria.allCases, id: \.self) { c in
                let v = e.perCategoria[c] ?? 100
                let n = e.rilievi.filter { $0.categoria == c }.count
                Button {
                    withAnimation(.smooth(duration: 0.2)) { filtro = filtro == c ? nil : c }
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 5) {
                            Image(systemName: c.simbolo).font(.caption)
                            Spacer(minLength: 0)
                            if n > 0 { Text("\(n)").font(.caption2.weight(.semibold)).foregroundStyle(.secondary) }
                        }
                        Text(c.nome).font(.caption).lineLimit(2, reservesSpace: true).multilineTextAlignment(.leading)
                        ProgressView(value: Double(v), total: 100).tint(ColoreEsito.di(v))
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10).fill(filtro == c ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.04)))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(filtro == c ? Color.accentColor.opacity(0.6) : .clear))
                    .contentShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .help(T("%@: %d su 100", c.nome, v))
                .accessibilityIdentifier("categoria-\(c.rawValue)")
            }
        }
    }

    private func testoATS(_ e: EsitoEsame) -> some View {
        DisclosureGroup(isExpanded: $testoAperto) {
            VStack(alignment: .trailing, spacing: 6) {
                ScrollView {
                    Text(e.testoATS)
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                }
                .frame(height: 220)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.04)))
                Button(T("Copia")) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(e.testoATS, forType: .string)
                }
                .controlSize(.small)
            }
            .padding(.top, 6)
        } label: {
            Label(T("Come lo legge un ATS"), systemImage: "doc.text.magnifyingglass")
                .font(.callout.weight(.medium))
        }
    }
}

struct AnelloPunteggio: View {
    let punteggio: Int?
    let inCorso: Bool

    var body: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.08), lineWidth: 8)
            Circle()
                .trim(from: 0, to: CGFloat(punteggio ?? 0) / 100)
                .stroke(ColoreEsito.di(punteggio ?? 0), style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if let p = punteggio {
                Text("\(p)")
                    .font(.system(size: 30, weight: .semibold, design: .rounded).monospacedDigit())
                    .contentTransition(.numericText(value: Double(p)))
                    .opacity(inCorso ? 0.4 : 1)
            } else {
                ProgressView().controlSize(.small)
            }
        }
        .frame(width: 84, height: 84)
        .animation(.smooth(duration: 0.5), value: punteggio)
        .accessibilityElement()
        .accessibilityLabel(punteggio.map { T("Punteggio %d su 100", $0) } ?? T("Esame in corso…"))
    }
}

struct RigaRilievo: View {
    @EnvironmentObject var stato: StatoApp
    let rilievo: Rilievo

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: ColoreEsito.simbolo(rilievo.gravita))
                .foregroundStyle(ColoreEsito.di(rilievo.gravita))
                .font(.body)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 3) {
                Text(rilievo.messaggio).font(.body.weight(.medium))
                if let d = rilievo.dettaglio {
                    Text(d).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Text(rilievo.categoria.nome).font(.caption).foregroundStyle(.tertiary)
            }
            Spacer(minLength: 8)
            HStack(spacing: 6) {
                if rilievo.voce != nil || rilievo.sezione != nil {
                    Button { stato.vaiA(rilievo) } label: { Image(systemName: "arrow.right.circle") }
                        .buttonStyle(.borderless)
                        .help(T("Mostra nel CV"))
                        .accessibilityLabel(T("Mostra nel CV"))
                }
                if let c = rilievo.correzione {
                    Button(c.etichetta) { stato.correggi(rilievo) }
                        .controlSize(.small)
                        .help(T("Correggi automaticamente (si può annullare)"))
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.035)))
        .transition(.opacity)
    }
}
