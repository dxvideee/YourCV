import SwiftUI
import CurriculumNucleo

private var nomiMesi: [String] {
    let f = DateFormatter()
    f.locale = Locale(identifier: Lingue.interfaccia)
    return (f.standaloneMonthSymbols ?? []).map { $0.prefix(1).uppercased() + $0.dropFirst() }
}

struct ModuloVoce: View {
    @EnvironmentObject var stato: StatoApp
    let tipo: TipoSezione
    let voce: Voce

    var body: some View {
        Section {
            ForEach(Schema.campi(tipo), id: \.id) { campo in
                if visibile(campo) {
                    CampoVista(campo: campo, voce: voce)
                        .transition(.opacity)
                }
            }
        }
        .animation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .easeOut(duration: 0.18), value: voce.campi.keys.sorted())
    }

    private func visibile(_ c: Campo) -> Bool {
        if tipo == .intestazione && (c.id == "foto" || c.id == "fotoForma") { return false }
        guard let (altro, valore) = c.visibileSe else { return true }
        return voce.flag(altro) == valore
    }
}

struct CampoVista: View {
    @EnvironmentObject var stato: StatoApp
    let campo: Campo
    let voce: Voce

    var body: some View {
        campoVero
            .overlay(alignment: .leading) {
                if stato.incerti(di: voce.id).contains(campo.id) {
                    Circle().fill(Color.orange).frame(width: 6, height: 6)
                        .offset(x: -11)
                        .help(T("Da verificare: letto dal file in modo non certo"))
                        .accessibilityLabel(T("Da verificare"))
                }
            }
    }

    private func testo(_ chiave: String? = nil) -> Binding<String> {
        let k = chiave ?? campo.id
        return Binding(get: { voce.testo(k) ?? "" }, set: { stato.imposta(voce: voce.id, campo: k, valore: .testo($0)) })
    }

    @ViewBuilder private var campoVero: some View {
        switch campo.genere {
        case .testo, .email, .telefono, .url:
            TextField(T(campo.etichetta), text: testo(), axis: .vertical)
                .lineLimit(1...4)
                .accessibilityIdentifier("campo-\(campo.id)")
        case .numero:
            TextField(T(campo.etichetta), text: Binding(
                get: { voce.campi[campo.id]?.numero.map { String(Int($0)) } ?? "" },
                set: { stato.imposta(voce: voce.id, campo: campo.id, valore: Int($0.filter(\.isNumber)).map { .numero(Double($0)) }) }))
                .accessibilityIdentifier("campo-\(campo.id)")
        case .testoLungo, .testoRicco:
            TestoRicco(campo: campo, voce: voce)
        case .data(let precisione):
            LabeledContent(T(campo.etichetta)) {
                SelettoreData(precisione: precisione, valore: Binding(
                    get: { voce.data(campo.id) },
                    set: { stato.imposta(voce: voce.id, campo: campo.id, valore: $0.map { .data($0) }) }))
            }
        case .scelta(let opzioni):
            Picker(T(campo.etichetta), selection: Binding(
                get: { voce.testo(campo.id) ?? "" },
                set: { stato.imposta(voce: voce.id, campo: campo.id, valore: $0.isEmpty ? nil : .testo($0)) })) {
                Text("—").tag("")
                ForEach(opzioni, id: \.valore) { Text(T($0.etichetta)).tag($0.valore) }
            }
            .accessibilityIdentifier("campo-\(campo.id)")
        case .booleano:
            Toggle(T(campo.etichetta), isOn: Binding(
                get: { voce.flag(campo.id) },
                set: { stato.imposta(voce: voce.id, campo: campo.id, valore: .booleano($0)) }))
                .toggleStyle(.switch)
                .accessibilityIdentifier("campo-\(campo.id)")
        case .elencoTesti:
            ElencoTesti(campo: campo, voce: voce)
        case .elenco(let sotto):
            ElencoOggetti(campo: campo, sotto: sotto, voce: voce)
        }
    }
}

struct TestoRicco: View {
    @EnvironmentObject var stato: StatoApp
    let campo: Campo
    let voce: Voce
    @State private var selezione: TextSelection?

    private var valore: Binding<String> {
        Binding(get: { voce.testo(campo.id) ?? "" }, set: { stato.imposta(voce: voce.id, campo: campo.id, valore: .testo($0)) })
    }

    private func avvolgi(_ m: String) {
        guard case .selection(let r)? = selezione?.indices, !r.isEmpty else { return }
        var t = valore.wrappedValue
        t.replaceSubrange(r, with: m + t[r] + m)
        valore.wrappedValue = t
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(T(campo.etichetta))
                Spacer()
                if case .testoRicco = campo.genere {
                    Button { avvolgi("**") } label: { Image(systemName: "bold") }
                        .help(T("Grassetto")).accessibilityLabel(T("Grassetto"))
                    Button { avvolgi("*") } label: { Image(systemName: "italic") }
                        .help(T("Corsivo")).accessibilityLabel(T("Corsivo"))
                }
            }
            .buttonStyle(.borderless)
            TextEditor(text: valore, selection: $selezione)
                .font(.body)
                .frame(minHeight: 64)
                .scrollContentBackground(.hidden)
                .padding(4)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.separator))
                .accessibilityIdentifier("campo-\(campo.id)")
        }
    }
}

struct SelettoreData: View {
    let precisione: Precisione
    @Binding var valore: DataCV?

    var body: some View {
        HStack(spacing: 4) {
            if precisione == .giorno {
                Picker(T("Giorno"), selection: Binding(get: { valore?.giorno ?? 0 }, set: { cambia(giorno: $0) })) {
                    Text("—").tag(0)
                    ForEach(1...31, id: \.self) { Text("\($0)").tag($0) }
                }
                .labelsHidden().frame(width: 52)
            }
            if precisione != .anno {
                Picker(T("Mese"), selection: Binding(get: { valore?.mese ?? 0 }, set: { cambia(mese: $0) })) {
                    Text("—").tag(0)
                    ForEach(1...12, id: \.self) { Text(nomiMesi[$0 - 1]).tag($0) }
                }
                .labelsHidden().frame(width: 100)
            }
            Picker(T("Anno"), selection: Binding(get: { valore?.anno ?? 0 }, set: { cambia(anno: $0) })) {
                Text("—").tag(0)
                ForEach((1950...2040).reversed(), id: \.self) { Text(String($0)).tag($0) }
            }
            .labelsHidden().frame(width: 70)
        }
    }

    private func cambia(giorno: Int? = nil, mese: Int? = nil, anno: Int? = nil) {
        var d = valore ?? DataCV(anno: Calendar.current.component(.year, from: Date()))
        if let anno { if anno == 0 { valore = nil; return }; d.anno = anno }
        if let mese { d.mese = mese == 0 ? nil : mese; if mese == 0 { d.giorno = nil } }
        if let giorno { d.giorno = giorno == 0 ? nil : giorno; if giorno != 0, d.mese == nil { d.mese = 1 } }
        valore = d
    }
}

struct Riordino<R: Identifiable & Equatable>: View where R.ID == UUID {
    @Binding var righe: [R]
    let id: UUID

    private var indice: Int? { righe.firstIndex { $0.id == id } }

    var body: some View {
        VStack(spacing: 0) {
            Button { sposta(-1) } label: { Image(systemName: "chevron.up").font(.system(size: 8, weight: .bold)).frame(width: 14, height: 10) }
                .disabled((indice ?? 0) == 0)
                .help(T("Sposta su")).accessibilityLabel(T("Sposta su"))
            Button { sposta(1) } label: { Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold)).frame(width: 14, height: 10) }
                .disabled((indice ?? 0) >= righe.count - 1)
                .help(T("Sposta giù")).accessibilityLabel(T("Sposta giù"))
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
    }

    private func sposta(_ d: Int) {
        guard let i = indice, righe.indices.contains(i + d) else { return }
        withAnimation(.smooth(duration: 0.2)) { righe.swapAt(i, i + d) }
    }
}

private struct RigaTesto: Identifiable, Equatable {
    var id = UUID()
    var testo: String
}

struct ElencoTesti: View {
    @EnvironmentObject var stato: StatoApp
    let campo: Campo
    let voce: Voce
    @State private var righe: [RigaTesto] = []

    private var corrente: [String] { voce.elencoTesti(campo.id) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(T(campo.etichetta))
                Spacer()
                Button { righe.append(RigaTesto(testo: "")) } label: { Image(systemName: "plus") }
                    .buttonStyle(.borderless).help(T("Aggiungi")).accessibilityLabel(T("Aggiungi: %@", T(campo.etichetta)))
                    .accessibilityIdentifier("aggiungi-\(campo.id)")
            }
            ForEach($righe) { $r in
                HStack(spacing: 4) {
                    TextField("", text: $r.testo, axis: .vertical).labelsHidden().lineLimit(1...6)
                    Riordino(righe: $righe, id: r.id)
                    Button { righe.removeAll { $0.id == r.id }; scrivi() } label: { Image(systemName: "minus.circle") }
                        .buttonStyle(.borderless).help(T("Rimuovi")).accessibilityLabel(T("Rimuovi"))
                }
            }
        }
        .onAppear { righe = corrente.map { RigaTesto(testo: $0) } }
        .onChange(of: voce.id) { _, _ in righe = corrente.map { RigaTesto(testo: $0) } }
        .onChange(of: corrente) { _, nuovo in
            if righe.map(\.testo).filter({ !$0.isEmpty }) != nuovo { righe = nuovo.map { RigaTesto(testo: $0) } }
        }
        .onChange(of: righe) { _, _ in scrivi() }
    }

    private func scrivi() {
        let t = righe.map(\.testo).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard t != corrente else { return }
        stato.imposta(voce: voce.id, campo: campo.id, valore: .elenco(t.map { .testo($0) }))
    }
}

private struct RigaOggetto: Identifiable, Equatable {
    var id = UUID()
    var valori: [String: String]
}

struct ElencoOggetti: View {
    @EnvironmentObject var stato: StatoApp
    let campo: Campo
    let sotto: [Campo]
    let voce: Voce
    @State private var righe: [RigaOggetto] = []

    private var corrente: [[String: String]] {
        (voce.campi[campo.id]?.elenco ?? []).compactMap { v in
            guard let o = v.oggetto else { return nil }
            return o.compactMapValues { $0.testo }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(T(campo.etichetta))
                Spacer()
                Button { righe.append(RigaOggetto(valori: [:])) } label: { Image(systemName: "plus") }
                    .buttonStyle(.borderless).help(T("Aggiungi")).accessibilityLabel(T("Aggiungi: %@", T(campo.etichetta)))
                    .accessibilityIdentifier("aggiungi-\(campo.id)")
            }
            ForEach($righe) { $r in
                HStack(alignment: .top, spacing: 4) {
                    VStack(spacing: 3) {
                        ForEach(sotto, id: \.id) { s in
                            TextField(T(s.etichetta), text: Binding(get: { r.valori[s.id] ?? "" }, set: { r.valori[s.id] = $0 }))
                                .labelsHidden()
                                .textFieldStyle(.roundedBorder)
                                .accessibilityLabel(T(s.etichetta))
                                .overlay(alignment: .leading) {
                                    if (r.valori[s.id] ?? "").isEmpty {
                                        Text(T(s.etichetta)).foregroundStyle(.tertiary).padding(.leading, 6).allowsHitTesting(false)
                                    }
                                }
                        }
                    }
                    Riordino(righe: $righe, id: r.id)
                    Button { righe.removeAll { $0.id == r.id }; scrivi() } label: { Image(systemName: "minus.circle") }
                        .buttonStyle(.borderless).help(T("Rimuovi")).accessibilityLabel(T("Rimuovi"))
                }
            }
        }
        .onAppear { righe = corrente.map { RigaOggetto(valori: $0) } }
        .onChange(of: voce.id) { _, _ in righe = corrente.map { RigaOggetto(valori: $0) } }
        .onChange(of: corrente) { _, nuovo in
            if pulite() != nuovo { righe = nuovo.map { RigaOggetto(valori: $0) } }
        }
        .onChange(of: righe) { _, _ in scrivi() }
    }

    private func pulite() -> [[String: String]] {
        righe.map { $0.valori.filter { !$0.value.trimmingCharacters(in: .whitespaces).isEmpty } }.filter { !$0.isEmpty }
    }

    private func scrivi() {
        let p = pulite()
        guard p != corrente else { return }
        let v: Valore = .elenco(p.map { o in .oggetto(o.mapValues { .testo($0) }) })
        stato.imposta(voce: voce.id, campo: campo.id, valore: v)
    }
}
