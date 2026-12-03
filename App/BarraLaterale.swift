import SwiftUI
import CurriculumNucleo

struct BarraLaterale: View {
    @EnvironmentObject var stato: StatoApp

    var body: some View {
        VStack(spacing: 0) {
            Archivio_()
            Divider()
            Struttura()
        }
    }
}

private struct Archivio_: View {
    @EnvironmentObject var stato: StatoApp
    @State private var modifica = false
    @State private var nome = ""
    @FocusState private var fuoco: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "doc.richtext").foregroundStyle(.secondary)
            if modifica {
                TextField(T("Nome"), text: $nome)
                    .textFieldStyle(.plain).font(.headline)
                    .focused($fuoco)
                    .onSubmit { conferma() }
                    .onExitCommand { modifica = false }
                    .onChange(of: fuoco) { _, f in if !f { conferma() } }
            } else {
                Text(stato.pacchetto?.nome ?? "").font(.headline).lineLimit(1)
                    .onTapGesture(count: 2) { inizia() }
                Spacer(minLength: 4)
                Button { inizia() } label: { Image(systemName: "pencil") }
                    .buttonStyle(.borderless).foregroundStyle(.secondary)
                    .help(T("Rinomina")).accessibilityLabel(T("Rinomina"))
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .accessibilityIdentifier("nome-cv")
    }

    private func inizia() { nome = stato.pacchetto?.nome ?? ""; modifica = true; fuoco = true }
    private func conferma() {
        guard modifica else { return }
        modifica = false
        if let p = stato.pacchetto { stato.rinomina(p, nome) }
    }
}

private struct Struttura: View {
    @EnvironmentObject var stato: StatoApp

    var body: some View {
        List(selection: Binding<Selezione?>(get: { stato.selezione }, set: { stato.seleziona($0) })) {
            if let d = stato.documento {
                Section(T("Struttura")) {
                    ForEach(d.sezioni) { s in
                        RigaSezione(sezione: s)
                    }
                    .onMove { stato.riordinaSezioni(da: $0, a: $1) }
                }
            }
        }
        .listStyle(.sidebar)
        .accessibilityIdentifier("struttura")
        .safeAreaInset(edge: .bottom) {
            HStack {
                Menu {
                    Button(T("Nuova voce")) { stato.aggiungiVoce() }.disabled(stato.selezioneSezione.map { $0.tipo.èUnica } ?? true)
                    Divider()
                    ForEach(TipoSezione.allCases.filter { $0 != .intestazione }, id: \.self) { t in
                        if !(stato.documento?.sezioni.contains { $0.tipo == t && t.èUnica } ?? false) {
                            Button { stato.aggiungiSezione(t) } label: { Label(TitoliStandard.titolo(t), systemImage: t.simbolo) }
                        }
                    }
                } label: { Image(systemName: "plus") }
                .menuStyle(.borderlessButton).fixedSize()
                .help(T("Aggiungi"))
                .accessibilityLabel(T("Aggiungi"))
                .accessibilityIdentifier("aggiungi")
                Spacer()
            }
            .padding(.horizontal, 12).padding(.vertical, 6)
        }
    }
}

private struct RigaSezione: View {
    @EnvironmentObject var stato: StatoApp
    let sezione: Sezione
    @State private var sopra = false

    private var espanso: Binding<Bool> {
        Binding(get: { stato.espansi.contains(sezione.id) },
                set: { if $0 { stato.espansi.insert(sezione.id) } else { stato.espansi.remove(sezione.id) } })
    }

    var body: some View {
        if sezione.tipo.èUnica {
            riga.tag(Selezione.sezione(sezione.id))
        } else {
            DisclosureGroup(isExpanded: espanso) {
                ForEach(sezione.voci) { v in
                    RigaVoce(sezione: sezione, voce: v).tag(Selezione.voce(v.id))
                }
                .onMove { stato.riordinaVoci(sezione: sezione.id, da: $0, a: $1) }
            } label: {
                riga.tag(Selezione.sezione(sezione.id))
            }
        }
    }

    private var riga: some View {
        HStack(spacing: 6) {
            Label(sezione.titolo(lingua: stato.documento?.lingua ?? "it"), systemImage: sezione.tipo.simbolo)
                .lineLimit(1)
                .opacity(sezione.visibile ? 1 : 0.45)
                .accessibilityIdentifier("sezione-\(sezione.tipo.rawValue)")
            Spacer(minLength: 4)
            BottoneOcchio(visibile: sezione.visibile, sopra: sopra) { stato.impostaVisibile(sezione.id, sezione: true, !sezione.visibile) }
        }
        .contentShape(Rectangle())
        .onHover { sopra = $0 }
        .contextMenu { MenuVoce(selezione: .sezione(sezione.id)) }
    }
}

private struct RigaVoce: View {
    @EnvironmentObject var stato: StatoApp
    let sezione: Sezione
    let voce: Voce
    @State private var sopra = false

    var body: some View {
        HStack(spacing: 6) {
            Text(voce.etichetta(sezione.tipo, lingua: stato.documento?.lingua ?? "it"))
                .lineLimit(1)
                .opacity(voce.visibile && sezione.visibile ? 1 : 0.45)
                .accessibilityIdentifier("voce-\(voce.id.uuidString)")
            Spacer(minLength: 4)
            BottoneOcchio(visibile: voce.visibile, sopra: sopra) { stato.impostaVisibile(voce.id, sezione: false, !voce.visibile) }
        }
        .contentShape(Rectangle())
        .onHover { sopra = $0 }
        .contextMenu { MenuVoce(selezione: .voce(voce.id)) }
    }
}

private struct BottoneOcchio: View {
    let visibile: Bool
    var sopra = false
    let azione: () -> Void
    var body: some View {
        Button(action: azione) {
            Image(systemName: visibile ? "eye" : "eye.slash")
                .foregroundStyle(visibile ? .tertiary : .secondary)
        }
        .buttonStyle(.borderless)
        .opacity(visibile && !sopra ? 0 : 1)
        .animation(.easeOut(duration: 0.12), value: sopra)
        .help(visibile ? T("Nascondi") : T("Mostra"))
        .accessibilityLabel(visibile ? T("Nascondi") : T("Mostra"))
    }
}

private struct MenuVoce: View {
    @EnvironmentObject var stato: StatoApp
    let selezione: Selezione
    var body: some View {
        Button(T("Sposta su")) { stato.seleziona(selezione); stato.spostaSelezione(-1) }
        Button(T("Sposta giù")) { stato.seleziona(selezione); stato.spostaSelezione(1) }
        Divider()
        Button(T("Duplica")) { stato.seleziona(selezione); stato.duplicaSelezione() }
        Button(T("Nascondi o mostra")) { stato.seleziona(selezione); stato.nascondiMostraSelezione() }
        Divider()
        Button(T("Rimuovi"), role: .destructive) { stato.seleziona(selezione); stato.rimuoviSelezione() }
    }
}
