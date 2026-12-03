import SwiftUI
import UniformTypeIdentifiers
import CurriculumNucleo

struct Contenuto: View {
    @EnvironmentObject var stato: StatoApp

    var body: some View {
        ZStack {
            if stato.curriculum != nil {
                Editor().transition(.opacity)
            } else {
                Libreria()
                    .navigationTitle("YourCV")
                    .toolbar {
                        ToolbarItemGroup(placement: .primaryAction) {
                            Button { stato.scegliEImporta() } label: { Label(T("Importa"), systemImage: "square.and.arrow.down") }
                                .help(T("Importa un CV"))
                            Button { stato.nuovoCVAperto = true } label: { Label(T("Nuovo CV"), systemImage: "plus") }
                                .help(T("Nuovo CV"))
                        }
                    }
                    .transition(.opacity)
            }
        }
        .overlay(alignment: .bottom) {
            if let b = stato.bolla {
                VistaBolla(bolla: b) { stato.annullaDaBolla() }
                    .padding(.bottom, 18)
                    .transition(.opacity.combined(with: .offset(y: 8)))
            }
        }
        .onOpenURL { url in
            guard url.isFileURL else { return }
            if stato.finestraPronta { stato.importa(url) } else { stato.fileInAttesa = url }
        }
        .sheet(isPresented: $stato.nuovoCVAperto) { FoglioNuovoCV().environmentObject(stato) }
        .sheet(item: Binding(get: { stato.importazione.map { FoglioId(lavoro: $0) } }, set: { if $0 == nil { stato.annullaImportazione() } })) { f in
            FoglioImportazione(lavoro: f.lavoro).environmentObject(stato)
        }
        .alert(T("Errore"), isPresented: Binding(get: { stato.errore != nil }, set: { if !$0 { stato.errore = nil } })) {
            Button(T("OK"), role: .cancel) {}
        } message: { Text(stato.errore ?? "") }
    }
}

struct Editor: View {
    @EnvironmentObject var stato: StatoApp
    @State private var visibilitaColonne = NavigationSplitViewVisibility.all
    @State private var rinominaAperto = false
    @State private var altezza: CGFloat = 760

    var body: some View {
        NavigationSplitView(columnVisibility: $visibilitaColonne) {
            BarraLaterale()
                .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 340)
        } detail: {
            VistaAnteprima(modello: stato.anteprima)
                .safeAreaInset(edge: .top, spacing: 0) {
                    if let r = stato.resoconto, !r.confermato {
                        StrisciaVerifica(resoconto: r).transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .onDrop(of: [.fileURL], isTargeted: nil) { RicevitoreFile.prendi($0, stato: stato) }
                .inspector(isPresented: $stato.ispettoreVisibile) {
                    Ispettore()
                        .inspectorColumnWidth(min: 280, ideal: 310, max: 420)
                }
        }
        .navigationTitle(stato.pacchetto?.nome ?? "YourCV")
        .navigationSubtitle(sottotitolo)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button { stato.chiudiCV() } label: { Label(T("Tutti i CV"), systemImage: "square.grid.2x2") }
                    .help(T("Tutti i CV"))
                    .accessibilityIdentifier("tutti-i-cv")
            }
            ToolbarItemGroup(placement: .primaryAction) {
                Button { stato.annulla() } label: { Label(T("Annulla"), systemImage: "arrow.uturn.backward") }
                    .disabled(!stato.puòAnnullare).help(T("Annulla"))
                    .accessibilityIdentifier("annulla")
                Button { stato.ripeti() } label: { Label(T("Ripeti"), systemImage: "arrow.uturn.forward") }
                    .disabled(!stato.puòRipetere).help(T("Ripeti"))
                    .accessibilityIdentifier("ripeti")
                Menu {
                    Button(T("Adatta alla larghezza")) { stato.anteprima.adatta() }
                    Button(T("Dimensione reale")) { stato.anteprima.cento() }
                    Divider()
                    Button(T("Ingrandisci")) { stato.anteprima.ingrandisci(1.15) }
                    Button(T("Riduci")) { stato.anteprima.ingrandisci(1 / 1.15) }
                } label: { Label(T("Zoom"), systemImage: "plus.magnifyingglass") }
                    .help(T("Zoom"))
            }
            ToolbarItemGroup(placement: .primaryAction) {
                BottoneEsame()
                MenuEsporta()
                Button { stato.ispettoreVisibile.toggle() } label: { Label(T("Ispettore"), systemImage: "sidebar.right") }
                    .help(T("Mostra o nascondi l'ispettore"))
                    .accessibilityIdentifier("ispettore")
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { altezza = $0 }
        .sheet(isPresented: $stato.mostraEsame) { PannelloEsame(altezzaFinestra: altezza).environmentObject(stato) }
    }

    private var sottotitolo: String {
        guard stato.pacchetto != nil else { return "" }
        let pagine = stato.pagine == 1 ? T("1 pagina") : T("%d pagine", stato.pagine)
        if let n = stato.persone[stato.pacchetto!.url] { return "\(n) · \(pagine)" }
        return pagine
    }
}

struct FoglioId: Identifiable {
    var lavoro: ImportazioneInCorso
    var id: String { lavoro.file }
}
