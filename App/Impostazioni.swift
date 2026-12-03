import SwiftUI
import CurriculumNucleo

struct Impostazioni: View {
    var body: some View {
        TabView {
            Tab(T("Generali"), systemImage: "gearshape") { Generali() }
            Tab(T("Intelligenza artificiale"), systemImage: "sparkles") { ImpostazioniIA() }
            Tab(T("Informazioni"), systemImage: "info.circle") { Informazioni() }
        }
        .scenePadding()
        .frame(width: 520)
    }
}

private struct Generali: View {
    @AppStorage("lingua") private var lingua = ""
    @AppStorage("paesePredefinito") private var paese = ""

    var body: some View {
        Form {
            Picker(T("Lingua dell'app"), selection: $lingua) {
                Text(T("Come il Mac (%@)", Lingue.nomi[Lingue.sistema] ?? Lingue.sistema)).tag("")
                Divider()
                ForEach(Lingue.supportate, id: \.self) { l in Text(Lingue.nomi[l] ?? l).tag(l) }
            }
            .help(T("I menu File, Modifica e Finestra cambiano lingua al prossimo avvio."))
            Picker(T("Paese dei CV nuovi"), selection: $paese) {
                Text(T("Come il Mac (%@)", T(StandardPaese.delSistema.nome))).tag("")
                Divider()
                ForEach(StandardPaese.tutti, id: \.id) { p in Text(T(p.nome)).tag(p.id) }
            }
            LabeledContent(T("Cartella dei CV")) {
                HStack {
                    Text(Archivio.predefinito.radice.path.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                        .foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    Button(T("Mostra")) { NSWorkspace.shared.open(Archivio.predefinito.radice) }
                        .controlSize(.small)
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct ImpostazioniIA: View {
    @AppStorage("ia.attiva") private var attiva = true
    @AppStorage("ia.motore") private var motore = "apple"
    @AppStorage("ia.server") private var server = "http://127.0.0.1:11434/v1"
    @State private var statoServer: Bool?
    @State private var prova: Task<Void, Never>?

    var body: some View {
        Form {
            Section {
                Toggle(T("Usa l'intelligenza artificiale"), isOn: $attiva)
            } footer: {
                Text(T("Serve solo a importare un CV esistente: riconosce sezioni e date quando le regole non bastano. Tutto resta sul Mac."))
                    .foregroundStyle(.secondary)
            }
            if attiva {
                Section {
                    Picker(T("Motore"), selection: $motore) {
                        Text("Apple Intelligence").tag("apple")
                        Text(T("Server compatibile OpenAI")).tag("server")
                    }
                    .pickerStyle(.radioGroup)
                    if motore == "apple" {
                        if let m = IAApple.motivoIndisponibile {
                            Label(m, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                        } else {
                            Label(T("Disponibile su questo Mac"), systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                        }
                    } else {
                        TextField(T("Indirizzo"), text: $server, prompt: Text("http://127.0.0.1:11434/v1"))
                            .onSubmit(verifica)
                        HStack {
                            switch statoServer {
                            case .some(true): Label(T("Il server risponde"), systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                            case .some(false): Label(T("Il server non risponde"), systemImage: "xmark.circle.fill").foregroundStyle(.red)
                            case .none: Text(T("Ollama, LM Studio, llama.cpp…")).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(T("Verifica"), action: verifica)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .onChange(of: server) { statoServer = nil }
    }

    private func verifica() {
        prova?.cancel()
        guard let u = URL(string: server) else { statoServer = false; return }
        prova = Task {
            let ok = await ClienteIA(indirizzo: u).disponibile(attesa: 3)
            if !Task.isCancelled { statoServer = ok }
        }
    }
}

private struct Informazioni: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable().frame(width: 96, height: 96)
            Text("YourCV").font(.title.weight(.semibold))
            Text(T("Versione %@", Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"))
                .foregroundStyle(.secondary)
            Text(T("Libero e open source, con licenza MIT."))
                .font(.callout).foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Button { NSWorkspace.shared.open(BottoneStella.indirizzo) } label: {
                    Label(T("Lascia una stella su GitHub"), systemImage: "star")
                }
                Button { NSWorkspace.shared.open(BottoneStella.indirizzo.appending(path: "issues")) } label: {
                    Label(T("Segnala un problema"), systemImage: "ladybug")
                }
            }
            .padding(.top, 8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }
}
