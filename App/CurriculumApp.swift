import SwiftUI
import CurriculumNucleo

@main
struct YourCVApp: App {
    @StateObject private var stato: StatoApp
    @AppStorage("lingua") private var lingua = ""

    init() {
        Lingue.interfaccia = UserDefaults.standard.string(forKey: "lingua").flatMap { $0.isEmpty ? nil : $0 } ?? Lingue.sistema
        let s = Banco.attivo ? Banco.creaStato() : StatoApp(archivio: .predefinito)
        _stato = StateObject(wrappedValue: s)
    }

    var body: some Scene {
        WindowGroup {
            Contenuto()
                .environmentObject(stato)
                .frame(minWidth: 960, minHeight: 600)
                .id(lingua)
                .task { await avvio() }
                .onChange(of: lingua) { _, l in
                    Lingue.interfaccia = l.isEmpty ? Lingue.sistema : l
                    if l.isEmpty { UserDefaults.standard.removeObject(forKey: "AppleLanguages") }
                    else { UserDefaults.standard.set([l], forKey: "AppleLanguages") }
                }
        }
        .defaultSize(width: 1400, height: 880)
        .commands { Comandi(stato: stato, lingua: lingua) }

        Settings {
            Impostazioni()
                .environmentObject(stato)
                .id(lingua)
        }
    }

    @MainActor private func avvio() async {
        defer {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 700_000_000)
                stato.finestraPronta = true
                if let u = stato.fileInAttesa { stato.fileInAttesa = nil; stato.importa(u) }
            }
        }
        if Banco.attivo { await Banco.esegui(stato) }
    }
}

struct Comandi: Commands {
    @ObservedObject var stato: StatoApp
    let lingua: String

    private var staScrivendo: Bool { NSApp.keyWindow?.firstResponder is NSTextView }
    private var aperto: Bool { stato.curriculum != nil }

    var body: some Commands {
        CommandGroup(replacing: .undoRedo) {
            Button(T("Annulla")) { stato.annulla() }.keyboardShortcut("z").disabled(!stato.puòAnnullare)
            Button(T("Ripeti")) { stato.ripeti() }.keyboardShortcut("z", modifiers: [.command, .shift]).disabled(!stato.puòRipetere)
        }
        CommandGroup(replacing: .newItem) {
            Button(T("Nuovo CV…")) { stato.nuovoCVAperto = true }.keyboardShortcut("n", modifiers: [.command, .shift])
            Button(T("Importa…")) { stato.scegliEImporta() }.keyboardShortcut("i", modifiers: [.command, .shift])
            Divider()
            Button(T("Nuova voce")) { stato.aggiungiVoce() }.keyboardShortcut("n").disabled(!aperto)
            Menu(T("Nuova sezione")) {
                ForEach(TipoSezione.allCases.filter { $0 != .intestazione }, id: \.self) { t in
                    Button(TitoliStandard.titolo(t)) { stato.aggiungiSezione(t) }
                }
            }
            .disabled(!aperto)
            Divider()
            Button(T("Tutti i CV")) { stato.chiudiCV() }.keyboardShortcut("l", modifiers: [.command, .shift]).disabled(!aperto)
        }
        CommandGroup(after: .saveItem) {
            Menu(T("Esporta")) {
                ForEach(FormatoEsportazione.allCases) { f in
                    Button(f.nome) { stato.esporta(f) }
                }
            }
            .disabled(!aperto)
            Button(T("Esporta PDF…")) { stato.esporta(.pdf) }.keyboardShortcut("e").disabled(!aperto)
            Button(T("Esamina il CV")) { stato.apriEsame() }.keyboardShortcut("r", modifiers: [.command, .shift]).disabled(!aperto)
        }
        CommandMenu(T("Struttura")) {
            Button(T("Duplica")) { stato.duplicaSelezione() }.keyboardShortcut("d")
            Button(T("Nascondi o mostra")) { stato.nascondiMostraSelezione() }.keyboardShortcut("h", modifiers: [.command, .shift])
            Button(T("Rimuovi")) {
                if staScrivendo { NSApp.sendAction(#selector(NSTextView.deleteToBeginningOfLine(_:)), to: nil, from: nil) }
                else { stato.rimuoviSelezione() }
            }.keyboardShortcut(.delete, modifiers: .command)
            Divider()
            Button(T("Sposta su")) { stato.spostaSelezione(-1) }.keyboardShortcut(.upArrow, modifiers: [.command, .option])
            Button(T("Sposta giù")) { stato.spostaSelezione(1) }.keyboardShortcut(.downArrow, modifiers: [.command, .option])
        }
        CommandGroup(after: .toolbar) {
            Button(T("Ingrandisci")) { stato.anteprima.ingrandisci(1.15) }.keyboardShortcut("+")
            Button(T("Riduci")) { stato.anteprima.ingrandisci(1 / 1.15) }.keyboardShortcut("-")
            Button(T("Adatta alla larghezza")) { stato.anteprima.adatta() }.keyboardShortcut("0")
            Button(T("Mostra o nascondi l'ispettore")) { stato.ispettoreVisibile.toggle() }.keyboardShortcut("i", modifiers: [.command, .option])
        }
        CommandGroup(replacing: .help) {
            Button(T("YourCV su GitHub")) { NSWorkspace.shared.open(BottoneStella.indirizzo) }
        }
    }
}
