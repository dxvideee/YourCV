import SwiftUI
import CurriculumNucleo

enum Selezione: Hashable {
    case sezione(UUID)
    case voce(UUID)
}

enum RigaBarra: Hashable {
    case cv(URL)
    case selezione(Selezione)
}

enum SchedaIspettore: String, CaseIterable, Identifiable {
    case contenuto = "Contenuto", stile = "Stile"
    var id: String { rawValue }
}

struct Bolla: Identifiable, Equatable {
    let id = UUID()
    var testo: String
    var azione: String?
    var percorso: URL?
}

@MainActor
final class StatoApp: ObservableObject {
    let archivio: Archivio
    let banco: Bool

    @Published private(set) var pacchetti: [Pacchetto] = []
    @Published private(set) var persone: [URL: String] = [:]
    @Published private(set) var pacchetto: Pacchetto?
    @Published private(set) var redattore: Redattore?
    @Published private(set) var revisione = 0
    @Published var selezione: Selezione?
    @Published var scheda: SchedaIspettore = .contenuto
    @Published var ispettoreVisibile = true
    @Published var bolla: Bolla?
    @Published private(set) var pagine = 1
    @Published private(set) var misura = MisuraPagine(pagine: 1, altezza: 0, spinte: 0, blocchi: 0)
    @Published var espansi: Set<UUID> = []
    @Published var errore: String?
    @Published var importazione: ImportazioneInCorso?
    @Published var resoconto: ResocontoImportazione?
    @Published var esame: EsitoEsame?
    @Published var esameScaduto = true
    @Published var esameInCorso = false
    @Published var mostraEsame = false
    @Published var nuovoCVAperto = false
    @Published var fotoVersione = 0
    var fotoDaRipristinare: Data?
    var lavoroImportazione: Task<Void, Never>?
    var fileInAttesa: URL?
    var finestraPronta = false

    let anteprima = AnteprimaModello()
    private var salvataggio: Task<Void, Never>?
    private var chiudiBolla: Task<Void, Never>?

    init(archivio: Archivio, banco: Bool = false) {
        self.archivio = archivio
        self.banco = banco
        anteprima.alSelezionare = { [weak self] id in self?.selezionaDaPagina(id) }
        anteprima.allaMisura = { [weak self] m in
            guard let self else { return }
            if self.pagine != m.pagine { self.pagine = m.pagine }
            if self.misura != m { self.misura = m }
        }
        ricaricaArchivio()
    }

    var curriculum: Curriculum? { redattore?.curriculum }
    var documento: Documento? { redattore?.documento }
    var puòAnnullare: Bool { redattore?.puòAnnullare ?? false }
    var puòRipetere: Bool { redattore?.puòRipetere ?? false }

    var selezioneSezione: Sezione? {
        guard let d = documento, let s = selezione else { return nil }
        switch s {
        case .sezione(let id): return d.sezione(id)
        case .voce(let id): return d.voce(id)?.0
        }
    }

    var selezioneVoce: Voce? {
        guard let d = documento, let s = selezione else { return nil }
        switch s {
        case .voce(let id): return d.voce(id)?.1
        case .sezione(let id):
            guard let sez = d.sezione(id), sez.tipo.èUnica else { return nil }
            return sez.voci.first
        }
    }

    func ricaricaArchivio() {
        pacchetti = archivio.tutti()
        var n: [URL: String] = [:]
        for p in pacchetti {
            guard let c = try? p.carica() else { continue }
            let v = c.documento.sezione(tipo: .intestazione)?.voci.first
            let nome = [v?.testo("nome"), v?.testo("cognome")].compactMap { $0 }.joined(separator: " ")
            if !nome.isEmpty { n[p.url] = nome }
        }
        persone = n
    }

    func apri(_ p: Pacchetto) {
        salvaSubito()
        do {
            let c = try p.carica()
            let r = Redattore(c)
            r.alCambio = { [weak self] op in self?.cambiato(op) }
            withAnimationRidotta {
                redattore = r
                pacchetto = p
            }
            resoconto = p.resoconto()
            selezione = nil
            bolla = nil
            esame = nil
            espansi = Set(c.documento.sezioni.filter { !$0.tipo.èUnica }.map(\.id))
            aggiornaAnteprima(subito: true)
        } catch {
            errore = error.localizedDescription
        }
    }

    func chiudiCV() {
        salvaSubito()
        withAnimationRidotta {
            redattore = nil
            pacchetto = nil
        }
        selezione = nil
        resoconto = nil
        esame = nil
        ricaricaArchivio()
    }

    func nuovoCV(nome: String = "", paese: StandardPaese = .predefinito, lingua: String? = nil, tema: String = "classico") {
        do {
            let c = ModelliIniziali.iniziaDaZero(tema: tema, paese: paese, lingua: lingua ?? paese.lingua)
            let pac = try archivio.crea(nome.trimmingCharacters(in: .whitespaces).isEmpty ? T("Il mio CV") : nome, contenuto: c)
            ricaricaArchivio()
            apri(pac)
        } catch { errore = error.localizedDescription }
    }

    func rinomina(_ p: Pacchetto, _ nome: String) {
        let pulito = nome.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !pulito.isEmpty, pulito != p.nome else { return }
        let aperto = p.url == pacchetto?.url
        if aperto { salvaSubito() }
        do {
            let nuovo = try archivio.rinomina(p, in: pulito)
            if aperto { pacchetto = nuovo }
            ricaricaArchivio()
        } catch { errore = error.localizedDescription }
    }

    func duplica(_ p: Pacchetto) {
        if p.url == pacchetto?.url { salvaSubito() }
        do { _ = try archivio.duplica(p); ricaricaArchivio() } catch { errore = error.localizedDescription }
    }

    func cestina(_ p: Pacchetto) {
        if p.url == pacchetto?.url { chiudiCV() }
        do {
            try archivio.cestina(p)
            withAnimationRidotta { ricaricaArchivio() }
            mostraBolla(T("«%@» spostato nel Cestino", p.nome))
        } catch { errore = error.localizedDescription }
    }

    func mostraNelFinder(_ p: Pacchetto) { NSWorkspace.shared.activateFileViewerSelecting([p.url]) }

    private func cambiato(_ op: Operazione) {
        objectWillChange.send()
        esameScaduto = true
        programmaSalvataggio()
        aggiornaAnteprima()
        _ = op
    }

    @discardableResult
    private func applica(_ op: Operazione, unisci: Bool = true) -> Bool {
        guard let r = redattore else { return false }
        do { try r.applica(op, unisci: unisci); return true }
        catch { errore = T("Operazione non riuscita: %@", "\(error)"); return false }
    }

    func imposta(voce: UUID, campo: String, valore: Valore?) {
        applica(.impostaCampo(voce: voce, campo: campo, valore: valore))
    }

    func applicaOperazione(_ op: Operazione, nome: String) {
        applica(.gruppo(nome, [op]), unisci: false)
    }

    func applicaDocumento(_ d: Documento, nome: String) {
        applicaOperazione(.ripristinaDocumento(d), nome: nome)
    }

    func impostaTitoloStandard(sezione: UUID) {
        applica(.impostaTitoloSezione(sezione, nil), unisci: false)
    }

    func impostaTitolo(sezione: UUID, _ testo: String) {
        applica(.impostaTitoloSezione(sezione, testo.isEmpty ? nil : .testo(testo)))
    }

    func impostaVisibile(_ id: UUID, sezione: Bool, _ v: Bool) {
        applica(sezione ? .impostaVisibilitaSezione(id, v) : .impostaVisibilitaVoce(id, v))
    }

    func impostaOrdineCronologico(sezione: UUID, _ v: Bool) { applica(.impostaOrdineCronologico(sezione, v)) }

    func imposta(gettone: String, _ v: Valore?) { applica(.impostaGettone(gettone, v)) }
    func impostaTema(_ id: String) { applica(.impostaTema(id)) }
    func impostaColonna(sezione: UUID, _ colonna: String?) { applica(.impostaColonna(sezione: sezione, colonna: colonna)) }
    func impostaFormato(_ f: FormatoPagina) { applica(.impostaFormato(f)) }
    func impostaCssAvanzato(_ css: String?) { applica(.impostaCssAvanzato(css)) }

    var temaAttuale: Tema? { curriculum.flatMap { try? Temi.carica($0.stile.tema) } }
    var gettoni: GettoniRisolti? {
        guard let c = curriculum, let t = temaAttuale else { return nil }
        return Temi.risolvi(t, c.stile)
    }

    func ripristinaGettoni() {
        guard let c = curriculum else { return }
        let chiavi = c.stile.gettoni.keys.filter { $0 != "pagine" }.sorted()
        guard !chiavi.isEmpty || !c.stile.colonne.isEmpty else { return }
        var ops: [Operazione] = chiavi.map { .impostaGettone($0, nil) }
        ops += c.stile.colonne.keys.sorted().compactMap { UUID(uuidString: $0) }.map { .impostaColonna(sezione: $0, colonna: nil) }
        applica(.gruppo(T("Ripristina il modello"), ops), unisci: false)
    }

    func aggiungiVoce() {
        guard let s = selezioneSezione, !s.tipo.èUnica else { return }
        let v = s.nuovaVoce()
        if applica(.inserisciVoce(sezione: s.id, v, indice: s.voci.count), unisci: false) {
            espansi.insert(s.id)
            selezione = .voce(v.id)
            anteprima.scorriA(v.id.uuidString)
        }
    }

    func aggiungiSezione(_ tipo: TipoSezione) {
        guard let d = documento else { return }
        let titolo: Valore? = tipo == .personalizzata ? .testo(TL("Nuova sezione", d.lingua)) : nil
        var s = Sezione(tipo: tipo, titolo: titolo)
        if tipo.èUnica { s.voci = [Voce()] }
        var indice = d.sezioni.count
        if let ultima = d.sezioni.last, ultima.tipo == .consenso { indice -= 1 }
        if tipo == .consenso { indice = d.sezioni.count }
        if applica(.inserisciSezione(s, indice: indice), unisci: false) {
            espansi.insert(s.id)
            selezione = .sezione(s.id)
            if !tipo.èUnica { aggiungiVoceInSelezione() }
        }
    }

    private func aggiungiVoceInSelezione() { aggiungiVoce() }

    func duplicaSelezione() {
        guard let d = documento, let sel = selezione else { return }
        switch sel {
        case .voce(let id):
            guard let p = d.posizioneVoce(id) else { return }
            let nuova = d.sezioni[p.sezione].voci[p.voce].duplicata()
            if applica(.inserisciVoce(sezione: d.sezioni[p.sezione].id, nuova, indice: p.voce + 1), unisci: false) { selezione = .voce(nuova.id) }
        case .sezione(let id):
            guard let i = d.indiceSezione(id), !d.sezioni[i].tipo.èUnica else { return }
            let nuova = d.sezioni[i].duplicata()
            if applica(.inserisciSezione(nuova, indice: i + 1), unisci: false) { selezione = .sezione(nuova.id); espansi.insert(nuova.id) }
        }
    }

    func nascondiMostraSelezione() {
        guard let sel = selezione, let d = documento else { return }
        switch sel {
        case .voce(let id): if let (_, v) = d.voce(id) { impostaVisibile(id, sezione: false, !v.visibile) }
        case .sezione(let id): if let s = d.sezione(id) { impostaVisibile(id, sezione: true, !s.visibile) }
        }
    }

    func rimuoviSelezione() {
        guard let d = documento, let sel = selezione else { return }
        var id: UUID
        var nome: String
        var op: Operazione
        var dopo: Selezione?
        switch sel {
        case .voce(let v):
            guard let p = d.posizioneVoce(v) else { return }
            let s = d.sezioni[p.sezione]
            id = v; nome = T("Voce rimossa"); op = .rimuoviVoce(v)
            if s.voci.count > 1 { dopo = .voce(s.voci[p.voce + 1 < s.voci.count ? p.voce + 1 : p.voce - 1].id) } else { dopo = .sezione(s.id) }
        case .sezione(let sid):
            guard let i = d.indiceSezione(sid), d.sezioni[i].tipo != .intestazione else { return }
            id = sid; nome = T("Sezione rimossa"); op = .rimuoviSezione(sid)
            dopo = d.sezioni.indices.contains(i + 1) ? .sezione(d.sezioni[i + 1].id) : (i > 0 ? .sezione(d.sezioni[i - 1].id) : nil)
        }
        let trasparente = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        Task { @MainActor in
            if !trasparente { await anteprima.sfuma(id.uuidString, ms: 200) }
            if applica(op, unisci: false) {
                selezione = dopo
                mostraBolla(nome, azione: T("Annulla"))
            }
        }
    }

    func mostraBolla(_ testo: String, azione: String? = nil, percorso: URL? = nil) {
        let b = Bolla(testo: testo, azione: azione, percorso: percorso)
        fotoDaRipristinare = nil
        withAnimationRidotta { bolla = b }
        chiudiBolla?.cancel()
        chiudiBolla = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard !Task.isCancelled, bolla?.id == b.id else { return }
            fotoDaRipristinare = nil
            withAnimationRidotta { bolla = nil }
        }
    }

    func annullaDaBolla() {
        if ripristinaFotoRimossa() {
        } else if let u = bolla?.percorso { NSWorkspace.shared.activateFileViewerSelecting([u]) } else { annulla() }
        withAnimationRidotta { bolla = nil }
    }

    func withAnimationRidotta(_ corpo: () -> Void) {
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { corpo() }
        else { withAnimation(.easeOut(duration: 0.2), corpo) }
    }

    func spostaSelezione(_ delta: Int) {
        guard let d = documento, let sel = selezione else { return }
        switch sel {
        case .voce(let id):
            guard let p = d.posizioneVoce(id) else { return }
            let n = d.sezioni[p.sezione].voci.count
            let nuovo = p.voce + delta
            guard nuovo >= 0, nuovo < n else { return }
            applica(.spostaVoce(id, sezione: d.sezioni[p.sezione].id, indice: nuovo), unisci: false)
        case .sezione(let id):
            guard let i = d.indiceSezione(id), d.sezioni[i].tipo != .intestazione, d.sezioni[i].tipo != .consenso else { return }
            var nuovo = i + delta
            nuovo = max(0, min(d.sezioni.count - 1, nuovo))
            if d.sezioni[nuovo].tipo == .intestazione || d.sezioni[nuovo].tipo == .consenso { return }
            guard nuovo != i else { return }
            applica(.spostaSezione(id, indice: nuovo), unisci: false)
        }
    }

    func riordinaSezioni(da: IndexSet, a: Int) {
        guard let d = documento, let da = da.first else { return }
        var nuovo = a > da ? a - 1 : a
        nuovo = max(0, min(d.sezioni.count - 1, nuovo))
        let tipo = d.sezioni[da].tipo
        guard tipo != .intestazione, tipo != .consenso, nuovo != da else { return }
        if d.sezioni[nuovo].tipo == .intestazione || d.sezioni[nuovo].tipo == .consenso { return }
        applica(.spostaSezione(d.sezioni[da].id, indice: nuovo), unisci: false)
    }

    func riordinaVoci(sezione: UUID, da: IndexSet, a: Int) {
        guard let d = documento, let s = d.sezione(sezione), let da = da.first else { return }
        var nuovo = a > da ? a - 1 : a
        nuovo = max(0, min(s.voci.count - 1, nuovo))
        guard nuovo != da else { return }
        applica(.spostaVoce(s.voci[da].id, sezione: sezione, indice: nuovo), unisci: false)
    }

    func annulla() { redattore?.annulla(); correggiSelezione() }
    func ripeti() { redattore?.ripeti(); correggiSelezione() }

    private func correggiSelezione() {
        guard let d = documento, let s = selezione else { return }
        switch s {
        case .sezione(let id): if d.sezione(id) == nil { selezione = nil }
        case .voce(let id): if d.voce(id) == nil { selezione = nil }
        }
    }

    func seleziona(_ s: Selezione?) {
        selezione = s
        if let s { anteprima.evidenzia(idPagina(s)); anteprima.scorriA(idPagina(s)) } else { anteprima.evidenzia(nil) }
    }

    func selezionaDaPagina(_ idTesto: String) {
        guard let id = UUID(uuidString: idTesto), let d = documento else { return }
        if let (s, _) = d.voce(id) { selezione = s.tipo.èUnica ? .sezione(s.id) : .voce(id) }
        else if d.sezione(id) != nil { selezione = .sezione(id) }
        anteprima.evidenzia(idTesto)
    }

    func idPagina(_ s: Selezione) -> String {
        switch s {
        case .voce(let id): return id.uuidString
        case .sezione(let id):
            if let sez = documento?.sezione(id), sez.tipo.èUnica, let v = sez.voci.first { return v.id.uuidString }
            return id.uuidString
        }
    }

    func aggiornaAnteprimaSubito() {
        aggiornaAnteprima(subito: true)
    }

    func impostaInquadratura(voce: UUID, x: Double, y: Double) {
        applica(.gruppo(T("Inquadratura"), [.impostaCampo(voce: voce, campo: "fotoX", valore: .numero((x * 10).rounded() / 10)),
                                            .impostaCampo(voce: voce, campo: "fotoY", valore: .numero((y * 10).rounded() / 10))]))
    }

    func aggiornaAnteprima(subito: Bool = false) {
        guard let c = curriculum, let p = pacchetto else { return }
        anteprima.aggiorna(c, foto: p.fotoDati(), selezione: selezione.map(idPagina), subito: subito)
    }

    private func programmaSalvataggio() {
        salvataggio?.cancel()
        salvataggio = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled else { return }
            self?.salvaSubito()
        }
    }

    func salvaSubito() {
        salvataggio?.cancel()
        guard let p = pacchetto, let c = curriculum else { return }
        do { try p.salva(c); revisione += 1 } catch { errore = T("Salvataggio non riuscito: %@", error.localizedDescription) }
    }
}
