import SwiftUI
import UniformTypeIdentifiers
import CurriculumNucleo

struct Libreria: View {
    @EnvironmentObject var stato: StatoApp
    @ObservedObject private var miniature = Miniature.condivise
    @State private var sopraImporta = false
    @State private var daRinominare: Pacchetto?
    @State private var daCestinare: Pacchetto?

    private let colonne = [GridItem(.adaptive(minimum: 150, maximum: 190), spacing: 26, alignment: .top)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                HStack(spacing: 16) {
                    Riquadro(simbolo: "doc.badge.plus", titolo: T("Nuovo CV"), sotto: T("Scegli paese, lingua e modello")) {
                        stato.nuovoCVAperto = true
                    }
                    .accessibilityIdentifier("nuovo-cv")
                    Riquadro(simbolo: "arrow.down.doc", titolo: T("Importa un CV"), sotto: T("Trascina qui un PDF, Word o un'immagine"),
                             tratteggiato: true, evidenziato: sopraImporta) {
                        stato.scegliEImporta()
                    }
                    .onDrop(of: [.fileURL], isTargeted: $sopraImporta) { RicevitoreFile.prendi($0, stato: stato) }
                    .accessibilityIdentifier("importa-cv")
                }
                .frame(maxWidth: 760)

                if !stato.pacchetti.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(T("I tuoi CV")).font(.title3.weight(.semibold))
                        LazyVGrid(columns: colonne, alignment: .leading, spacing: 28) {
                            ForEach(stato.pacchetti, id: \.url) { p in
                                Scheda(pacchetto: p, immagine: miniature.cv(p), persona: stato.persone[p.url],
                                       rinomina: { daRinominare = p }, cestina: { daCestinare = p })
                                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 40).padding(.top, 28).padding(.bottom, 60)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .overlay(alignment: .bottomTrailing) { BottoneStella().padding(14) }
        .onAppear { stato.ricaricaArchivio() }
        .sheet(item: $daRinominare) { p in
            FoglioNome(titolo: T("Rinomina"), nome: p.nome, conferma: T("Rinomina")) { stato.rinomina(p, $0) }
        }
        .confirmationDialog(T("Spostare «%@» nel Cestino?", daCestinare?.nome ?? ""), isPresented: Binding(get: { daCestinare != nil }, set: { if !$0 { daCestinare = nil } }),
                            titleVisibility: .visible) {
            Button(T("Sposta nel Cestino"), role: .destructive) { if let p = daCestinare { stato.cestina(p) }; daCestinare = nil }
            Button(T("Annulla|rinuncia"), role: .cancel) { daCestinare = nil }
        } message: { Text(T("Si può recuperare dal Cestino del Finder.")) }
    }
}

extension Pacchetto: @retroactive Identifiable { public var id: URL { url } }

private struct Riquadro: View {
    let simbolo: String
    let titolo: String
    let sotto: String
    var tratteggiato = false
    var evidenziato = false
    let azione: () -> Void
    @State private var sopra = false

    var body: some View {
        Button(action: azione) {
            HStack(spacing: 14) {
                Image(systemName: simbolo)
                    .font(.system(size: 26, weight: .regular))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 40)
                VStack(alignment: .leading, spacing: 3) {
                    Text(titolo).font(.headline)
                    Text(sotto).font(.callout).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: 84)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(evidenziato ? Color.accentColor.opacity(0.12) : Color.primary.opacity(sopra ? 0.07 : 0.045))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(style: StrokeStyle(lineWidth: tratteggiato ? 1.3 : 0.5, dash: tratteggiato ? [6, 4] : []))
                    .foregroundStyle(evidenziato ? Color.accentColor : Color.primary.opacity(tratteggiato ? 0.28 : 0.1))
            }
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { sopra = $0 }
        .animation(.easeOut(duration: 0.15), value: sopra)
        .animation(.easeOut(duration: 0.15), value: evidenziato)
    }
}

private struct Scheda: View {
    @EnvironmentObject var stato: StatoApp
    let pacchetto: Pacchetto
    let immagine: NSImage?
    let persona: String?
    let rinomina: () -> Void
    let cestina: () -> Void
    @State private var sopra = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Foglietto(immagine: immagine)
                .overlay(alignment: .topTrailing) {
                    Menu { voci } label: {
                        Image(systemName: "ellipsis").font(.system(size: 12, weight: .semibold))
                            .frame(width: 26, height: 26)
                            .background(.regularMaterial, in: Circle())
                    }
                    .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
                    .padding(6)
                    .opacity(sopra ? 1 : 0)
                    .help(T("Altre azioni"))
                    .accessibilityLabel(T("Altre azioni"))
                }
                .scaleEffect(sopra ? 1.02 : 1)
                .onTapGesture { stato.apri(pacchetto) }
            VStack(alignment: .leading, spacing: 1) {
                Text(pacchetto.nome).font(.callout.weight(.medium)).lineLimit(1)
                Text([persona, Self.relativa(pacchetto.modificato)].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .contentShape(Rectangle())
        .onHover { sopra = $0 }
        .animation(.easeOut(duration: 0.15), value: sopra)
        .contextMenu { voci }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { stato.apri(pacchetto) }
        .accessibilityAction(named: T("Rinomina…"), rinomina)
        .accessibilityAction(named: T("Duplica")) { stato.duplica(pacchetto) }
        .accessibilityAction(named: T("Sposta nel Cestino"), cestina)
        .accessibilityIdentifier("cv-\(pacchetto.nome)")
    }

    static func relativa(_ d: Date) -> String {
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: Lingue.interfaccia)
        f.dateTimeStyle = .named
        return f.localizedString(for: d, relativeTo: Date())
    }

    @ViewBuilder private var voci: some View {
        Button(T("Apri")) { stato.apri(pacchetto) }
        Divider()
        Button(T("Rinomina…"), action: rinomina)
        Button(T("Duplica")) { stato.duplica(pacchetto) }
        Button(T("Mostra nel Finder")) { stato.mostraNelFinder(pacchetto) }
        Divider()
        Button(T("Sposta nel Cestino"), role: .destructive, action: cestina)
    }
}

struct FoglioNome: View {
    let titolo: String
    @State var nome: String
    let conferma: String
    let azione: (String) -> Void
    @Environment(\.dismiss) private var chiudi

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(titolo).font(.headline)
            TextField(T("Nome"), text: $nome).textFieldStyle(.roundedBorder).frame(width: 300)
                .onSubmit { azione(nome); chiudi() }
            HStack {
                Spacer()
                Button(T("Annulla|rinuncia"), role: .cancel) { chiudi() }.keyboardShortcut(.cancelAction)
                Button(conferma) { azione(nome); chiudi() }.keyboardShortcut(.defaultAction)
                    .disabled(nome.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
    }
}

struct BottoneStella: View {
    @Environment(\.openURL) private var apri
    @State private var sopra = false
    static let indirizzo = URL(string: "https://github.com/dxvideee/YourCV")!

    var body: some View {
        Button { apri(Self.indirizzo) } label: {
            Label(T("Stella su GitHub"), systemImage: sopra ? "star.fill" : "star")
                .font(.caption)
                .padding(.horizontal, 9).padding(.vertical, 5)
                .background(.regularMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.separator))
                .foregroundStyle(sopra ? Color.yellow : Color.secondary)
        }
        .buttonStyle(.plain)
        .onHover { sopra = $0 }
        .animation(.easeOut(duration: 0.15), value: sopra)
        .help(T("Se YourCV ti è utile, lascia una stella al progetto"))
        .accessibilityIdentifier("stella")
    }
}

struct FoglioNuovoCV: View {
    @EnvironmentObject var stato: StatoApp
    @Environment(\.dismiss) private var chiudi
    @State private var nome = ""
    @State private var paese = StandardPaese.predefinito.id
    @State private var lingua = StandardPaese.predefinito.lingua
    @State private var tema = "classico"

    var body: some View {
        let p = StandardPaese.di(paese)
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                Form {
                    TextField(T("Nome"), text: $nome, prompt: Text(T("Il mio CV")))
                    Picker(T("Paese"), selection: $paese) {
                        ForEach(StandardPaese.tutti) { Text(T($0.nome)).tag($0.id) }
                    }
                    .onChange(of: paese) { _, n in lingua = StandardPaese.di(n).lingua }
                    Picker(T("Lingua del CV"), selection: $lingua) {
                        ForEach(Lingue.supportate, id: \.self) { Text(Lingue.nomi[$0] ?? $0).tag($0) }
                    }
                    Section {
                        RegolePaese(paese: p)
                    }
                }
                .formStyle(.grouped)
                .frame(width: 300)
                Divider()
                ScrollView {
                    GalleriaModelli(selezione: $tema, lingua: lingua, formato: p.formato, foto: p.foto != .sconsigliata, colonne: 3)
                        .padding(18)
                }
                .frame(minWidth: 520)
            }
            Divider()
            HStack {
                Spacer()
                Button(T("Annulla|rinuncia"), role: .cancel) { chiudi() }.keyboardShortcut(.cancelAction)
                Button(T("Crea")) {
                    chiudi()
                    stato.nuovoCV(nome: nome, paese: p, lingua: lingua, tema: tema)
                }
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("crea-cv")
            }
            .padding(14)
        }
        .frame(width: 880, height: 600)
    }
}

struct RegolePaese: View {
    let paese: StandardPaese
    var body: some View {
        riga(paese.foto == .sconsigliata ? "person.crop.square.badge.xmark" : "person.crop.square",
             paese.foto == .sconsigliata ? T("Senza foto") : (paese.foto == .consigliata ? T("Foto consigliata") : T("Foto ammessa")))
        riga("doc", "\(paese.formato.id) · " + (paese.pagineJunior == 1 ? T("1 pagina se hai poca esperienza") : T("fino a %d pagine", paese.pagineMassime)))
        if paese.consenso { riga("lock.shield", T("Consenso al trattamento dei dati")) }
        if paese.dataNascita == .sconsigliata { riga("calendar.badge.minus", T("Senza data di nascita")) }
    }
    private func riga(_ s: String, _ t: String) -> some View {
        Label { Text(t).foregroundStyle(.secondary) } icon: { Image(systemName: s).foregroundStyle(.secondary) }
            .font(.callout)
    }
}

struct GalleriaModelli: View {
    @Binding var selezione: String
    let lingua: String
    let formato: FormatoPagina
    var foto = true
    var colonne = 2
    @ObservedObject private var miniature = Miniature.condivise

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: colonne), spacing: 16) {
            ForEach(Temi.elenco()) { t in
                Button { selezione = t.id } label: {
                    VStack(spacing: 6) {
                        Foglietto(immagine: miniature.modello(t.id, lingua: lingua, formato: formato, foto: foto), formato: formato)
                            .padding(3)
                            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(Color.accentColor, lineWidth: selezione == t.id ? 2.5 : 0))
                        Text(T(t.nome)).font(.caption.weight(selezione == t.id ? .semibold : .regular))
                            .foregroundStyle(selezione == t.id ? Color.accentColor : .primary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(T(t.descrizione))
                .accessibilityLabel(T(t.nome))
                .accessibilityAddTraits(selezione == t.id ? .isSelected : [])
                .accessibilityIdentifier("modello-\(t.id)")
            }
        }
        .animation(.easeOut(duration: 0.15), value: selezione)
    }
}

extension StandardPaese {
    static var predefinito: StandardPaese {
        let scelto = UserDefaults.standard.string(forKey: "paesePredefinito") ?? ""
        return scelto.isEmpty ? .delSistema : .di(scelto)
    }
}
