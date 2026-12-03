import SwiftUI
import CurriculumNucleo

struct Ispettore: View {
    @EnvironmentObject var stato: StatoApp

    var body: some View {
        VStack(spacing: 0) {
            Picker(T("Scheda"), selection: $stato.scheda) {
                ForEach(SchedaIspettore.allCases) { Text(T($0.rawValue)).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .accessibilityIdentifier("scheda-ispettore")
            Divider()
            switch stato.scheda {
            case .contenuto: SchedaContenuto()
            case .stile: SchedaStile()
            }
        }
        .controlSize(.small)
    }
}

struct SchedaContenuto: View {
    @EnvironmentObject var stato: StatoApp

    var body: some View {
        if let s = stato.selezioneSezione {
            Form {
                if let v = stato.selezioneVoce, s.tipo.èUnica {
                    ModuloSezione(sezione: s)
                    if s.tipo == .intestazione { EditorFoto(voce: v) }
                    ModuloVoce(tipo: s.tipo, voce: v).id(v.id)
                } else if case .voce(let id)? = stato.selezione, let (sez, v) = stato.documento?.voce(id) {
                    ModuloVoce(tipo: sez.tipo, voce: v).id(v.id)
                    Section {
                        Toggle(T("Visibile"), isOn: Binding(get: { v.visibile }, set: { stato.impostaVisibile(v.id, sezione: false, $0) }))
                            .toggleStyle(.switch)
                    }
                } else {
                    ModuloSezione(sezione: s)
                }
            }
            .formStyle(.grouped)
            .id(stato.selezione)
        } else {
            VStack {
                Image(systemName: "cursorarrow.click").font(.largeTitle).foregroundStyle(.tertiary)
                Text(T("Nessuna selezione")).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

struct ModuloSezione: View {
    @EnvironmentObject var stato: StatoApp
    let sezione: Sezione

    var body: some View {
        Section {
            if sezione.tipo != .intestazione {
                TextField(T("Titolo"), text: Binding(
                    get: { sezione.titolo?.testo(lingua: stato.documento?.lingua ?? "it") ?? "" },
                    set: { stato.impostaTitolo(sezione: sezione.id, $0) }),
                    prompt: Text(TitoliStandard.titolo(sezione.tipo, lingua: stato.documento?.lingua)))
                    .accessibilityIdentifier("titolo-sezione")
            }
            Toggle(T("Visibile"), isOn: Binding(get: { sezione.visibile }, set: { stato.impostaVisibile(sezione.id, sezione: true, $0) }))
                .toggleStyle(.switch)
                .accessibilityIdentifier("visibile")
            if sezione.tipo.haDate {
                Toggle(T("Ordine cronologico"), isOn: Binding(get: { sezione.ordineCronologico }, set: { stato.impostaOrdineCronologico(sezione: sezione.id, $0) }))
                    .toggleStyle(.switch)
                    .accessibilityIdentifier("ordine-cronologico")
            }
            if !sezione.tipo.èUnica {
                Button { stato.aggiungiVoce() } label: { Label(T("Aggiungi: %@", T(Schema.nomeVoce(sezione.tipo)).lowercased()), systemImage: "plus") }
                    .buttonStyle(.borderless)
            }
        }
    }
}
