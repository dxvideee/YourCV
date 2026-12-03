import Foundation
import PDFKit

public enum Gravita: Int, Comparable, Sendable {
    case suggerimento = 0, avviso = 1, errore = 2
    public static func < (a: Gravita, b: Gravita) -> Bool { a.rawValue < b.rawValue }
    var penalita: Int { [4, 10, 25][rawValue] }
}

public enum Categoria: String, CaseIterable, Sendable {
    case ats, completezza, contenuto, grafica, paese
    var peso: Double {
        switch self { case .ats: return 0.30; case .completezza: return 0.20; case .contenuto: return 0.25; case .grafica: return 0.15; case .paese: return 0.10 }
    }
    public var nome: String {
        switch self {
        case .ats: return T("Lettura ATS")
        case .completezza: return T("Completezza")
        case .contenuto: return T("Contenuto")
        case .grafica: return T("Impaginazione")
        case .paese: return T("Standard del paese")
        }
    }
    public var simbolo: String {
        switch self {
        case .ats: return "doc.text.magnifyingglass"
        case .completezza: return "checklist"
        case .contenuto: return "text.quote"
        case .grafica: return "rectangle.3.group"
        case .paese: return "globe"
        }
    }
}

public enum Correzione: Equatable, Sendable {
    case formato(FormatoPagina)
    case titoloStandard(sezione: UUID)
    case togliCampo(voce: UUID, campo: String)
    case togliFoto(voce: UUID)
    case stringi
    case aggiungiConsenso
    case gettone(String, Valore)

    public var etichetta: String {
        switch self {
        case .formato(let f): return T("Usa %@", f.id)
        case .titoloStandard: return T("Usa il titolo standard")
        case .togliCampo: return T("Rimuovi")
        case .togliFoto: return T("Nascondi la foto")
        case .stringi: return T("Adatta le pagine")
        case .aggiungiConsenso: return T("Aggiungi")
        case .gettone: return T("Correggi")
        }
    }
}

public struct Rilievo: Identifiable, Equatable, Sendable {
    public let id: String
    public let categoria: Categoria
    public let gravita: Gravita
    public let messaggio: String
    public let dettaglio: String?
    public let voce: UUID?
    public let sezione: UUID?
    public let correzione: Correzione?
}

public struct EsitoEsame: Equatable, Sendable {
    public let punteggio: Int
    public let perCategoria: [Categoria: Int]
    public let rilievi: [Rilievo]
    public let testoATS: String
    public let pagine: Int
    public let paese: String

    public var giudizio: String {
        switch punteggio {
        case 90...: return T("Ottimo")
        case 75..<90: return T("Buono")
        case 55..<75: return T("Da migliorare")
        default: return T("Da rivedere")
        }
    }
}

public enum Esame {

    @MainActor
    public static func esegui(_ c: Curriculum, foto: Data?) async throws -> EsitoEsame {
        let m = MotorePagina()
        let html = try Impaginatore.html(c, opzioni: OpzioniImpaginazione(lingua: c.documento.lingua, fotoDisponibile: foto != nil))
        try await m.carica(html: html, formato: c.stile.formato, foto: foto)
        _ = try await m.impagina()
        let misure = try await m.misure()
        let pdf = try await m.pdf(titolo: Impaginatore.titoloDocumento(c.documento), autore: nil)
        let testo = PDFDocument(data: pdf)?.string ?? ""
        return valuta(c, testoPDF: testo, misure: misure, haFoto: foto != nil)
    }

    public static func valuta(_ c: Curriculum, testoPDF: String, misure: [String: Any], haFoto: Bool) -> EsitoEsame {
        var r = Regole(c: c, testo: testoPDF, misure: misure, haFoto: haFoto)
        r.completezza(); r.contenuto(); r.date(); r.ats(); r.grafica(); r.paese()
        var perCategoria: [Categoria: Int] = [:]
        for cat in Categoria.allCases {
            let pen = r.rilievi.filter { $0.categoria == cat }.map(\.gravita.penalita).reduce(0, +)
            perCategoria[cat] = max(0, 100 - pen)
        }
        let errori = r.rilievi.filter { $0.gravita == .errore }.count
        let avvisi = r.rilievi.filter { $0.gravita == .avviso }.count
        var totale = Categoria.allCases.map { Double(perCategoria[$0] ?? 100) * $0.peso }.reduce(0, +) - Double(errori * 6 + avvisi * 2)
        if errori > 0 { totale = min(totale, 74) }
        if !r.rilievi.isEmpty { totale = min(totale, 99) }
        totale = max(0, totale)
        let ordinati = r.rilievi.sorted { a, b in a.gravita != b.gravita ? a.gravita > b.gravita : a.categoria.rawValue < b.categoria.rawValue }
        return EsitoEsame(punteggio: Int(totale.rounded()), perCategoria: perCategoria, rilievi: ordinati, testoATS: testoPDF,
                          pagine: (misure["pagine"] as? Int) ?? 1, paese: c.documento.paese ?? "IT")
    }

    struct Regole {
        let c: Curriculum
        let testo: String
        let misure: [String: Any]
        let haFoto: Bool
        var rilievi: [Rilievo] = []

        var d: Documento { c.documento }
        var l: String { d.lingua }
        var standard: StandardPaese { StandardPaese.di(d.paese) }
        func visibili(_ t: TipoSezione) -> [Voce] { d.sezioni.filter { $0.tipo == t && $0.visibile }.flatMap { $0.voci.filter(\.visibile) } }
        func sezione(_ t: TipoSezione) -> Sezione? { d.sezioni.first { $0.tipo == t && $0.visibile } }
        var intestazione: Voce? { visibili(.intestazione).first }
        var contatti: Voce? { visibili(.contatti).first }

        mutating func aggiungi(_ cat: Categoria, _ g: Gravita, _ chiave: String, _ messaggio: String, dettaglio: String? = nil,
                               voce: UUID? = nil, sezione: UUID? = nil, correzione: Correzione? = nil) {
            let id = "\(cat.rawValue).\(chiave).\(voce?.uuidString ?? sezione?.uuidString ?? "")"
            guard !rilievi.contains(where: { $0.id == id }) else { return }
            rilievi.append(Rilievo(id: id, categoria: cat, gravita: g, messaggio: messaggio, dettaglio: dettaglio,
                                   voce: voce, sezione: sezione, correzione: correzione))
        }

        static func parole(_ s: String) -> Int { s.split { $0.isWhitespace || $0.isNewline }.count }

        mutating func completezza() {
            let i = intestazione
            if (i?.testo("nome") ?? "").isEmpty || (i?.testo("cognome") ?? "").isEmpty {
                aggiungi(.completezza, .errore, "nome", T("Manca nome o cognome"), voce: i?.id, sezione: sezione(.intestazione)?.id)
            }
            if (i?.testo("titolo") ?? "").isEmpty {
                aggiungi(.completezza, .suggerimento, "titolo", T("Aggiungi un titolo professionale"),
                         dettaglio: T("Una riga sotto il nome («Sviluppatore web», «Contabile») dice subito chi sei."), voce: i?.id, sezione: sezione(.intestazione)?.id)
            }
            let k = contatti
            if (k?.testo("email") ?? "").isEmpty {
                aggiungi(.completezza, .errore, "email", T("Manca l'email"), voce: k?.id, sezione: sezione(.contatti)?.id)
            }
            if (k?.testo("telefono") ?? "").isEmpty {
                aggiungi(.completezza, .avviso, "telefono", T("Manca il numero di telefono"), voce: k?.id, sezione: sezione(.contatti)?.id)
            }
            if (k?.testo("citta") ?? "").isEmpty {
                aggiungi(.completezza, .suggerimento, "citta", T("Indica almeno la città"),
                         dettaglio: T("Molti selezionatori filtrano per zona."), voce: k?.id, sezione: sezione(.contatti)?.id)
            }
            if visibili(.esperienze).isEmpty && visibili(.formazione).isEmpty {
                aggiungi(.completezza, .errore, "percorso", T("Mancano esperienze e formazione"))
            }
            let profilo = visibili(.profilo).first?.testo("testo", lingua: l) ?? ""
            if profilo.isEmpty {
                aggiungi(.completezza, standard.profiloAtteso ? .avviso : .suggerimento, "profilo", T("Manca il profilo"),
                         dettaglio: T("Tre o quattro righe in apertura: chi sei, cosa sai fare, cosa cerchi."), sezione: sezione(.profilo)?.id)
            }
            let competenze = visibili(.competenze).flatMap { $0.campi["elementi"]?.elenco ?? [] }
            if competenze.isEmpty {
                aggiungi(.completezza, .avviso, "competenze", T("Mancano le competenze"),
                         dettaglio: T("Gli ATS cercano parole chiave: le competenze sono il primo posto dove le trovano."), sezione: sezione(.competenze)?.id)
            }
            if visibili(.lingue).isEmpty {
                aggiungi(.completezza, .suggerimento, "lingue", T("Indica le lingue che conosci"), sezione: sezione(.lingue)?.id)
            }
        }

        mutating func contenuto() {
            let profilo = visibili(.profilo).first
            if let p = profilo, let t = p.testo("testo", lingua: l), !t.isEmpty {
                let n = Regole.parole(t)
                if n < 25 { aggiungi(.contenuto, .suggerimento, "profilo-corto", T("Profilo molto breve (%d parole)", n),
                                     dettaglio: T("Fra 40 e 80 parole è la misura giusta."), voce: p.id, sezione: sezione(.profilo)?.id) }
                if n > 100 { aggiungi(.contenuto, .avviso, "profilo-lungo", T("Profilo troppo lungo (%d parole)", n),
                                      dettaglio: T("Oltre le 90 parole non lo legge nessuno: tieni solo l'essenziale."), voce: p.id, sezione: sezione(.profilo)?.id) }
            }
            var puntiTutti: [String] = []
            for s in d.sezioni where s.visibile && [.esperienze, .volontariato, .progetti].contains(s.tipo) {
                for v in s.voci where v.visibile {
                    let descr = v.testo("descrizione", lingua: l) ?? ""
                    let punti = v.elencoTesti("punti", lingua: l)
                    puntiTutti += punti
                    if s.tipo == .esperienze, descr.isEmpty, punti.isEmpty {
                        aggiungi(.contenuto, .avviso, "vuota", T("«%@» non dice cosa hai fatto", v.etichetta(s.tipo, lingua: l)),
                                 dettaglio: T("Aggiungi due o tre punti con attività e risultati."), voce: v.id, sezione: s.id)
                    }
                    for p in punti {
                        let n = Regole.parole(p)
                        if n < 4 { aggiungi(.contenuto, .suggerimento, "punto-corto-\(p.hashValue)", T("Punto troppo breve: «%@»", p),
                                            dettaglio: T("Un punto efficace dice cosa hai fatto e con quale risultato."), voce: v.id, sezione: s.id) }
                        if n > 35 { aggiungi(.contenuto, .avviso, "punto-lungo-\(p.hashValue)", T("Punto troppo lungo (%d parole)", n),
                                             dettaglio: T("Dividilo in due o accorcialo: sotto le 25 parole si legge al volo."), voce: v.id, sezione: s.id) }
                    }
                    let tuttoIlTesto = ([descr] + punti).joined(separator: " ").lowercased()
                    if let debole = Regole.verbiDeboli.first(where: { tuttoIlTesto.contains($0) }) {
                        aggiungi(.contenuto, .suggerimento, "verbo-debole", T("Formula debole: «%@»", debole),
                                 dettaglio: T("Meglio un verbo d'azione: «ho sviluppato», «ho ridotto», «ho coordinato»."), voce: v.id, sezione: s.id)
                    }
                }
            }
            if puntiTutti.count >= 3, !puntiTutti.contains(where: { $0.rangeOfCharacter(from: .decimalDigits) != nil }) {
                aggiungi(.contenuto, .suggerimento, "numeri", T("Nessun risultato misurabile"),
                         dettaglio: T("Un numero colpisce più di un aggettivo: «tempi ridotti del 30%%», «20 clienti seguiti»."), sezione: sezione(.esperienze)?.id)
            }
            let finali = puntiTutti.map { $0.trimmingCharacters(in: .whitespaces).hasSuffix(".") }
            if finali.count >= 3, finali.contains(true), finali.contains(false) {
                aggiungi(.contenuto, .suggerimento, "punteggiatura", T("Punti elenco con punteggiatura finale mista"),
                         dettaglio: T("Scegli: tutti con il punto finale o tutti senza."))
            }
            for s in d.sezioni where s.visibile {
                for v in s.voci where v.visibile {
                    let testi = v.campi.values.compactMap { $0.testo(lingua: l) } + v.elencoTesti("punti", lingua: l)
                    if testi.contains(where: { $0.contains("  ") || $0.contains(" ,") || $0.contains(" .") }) {
                        aggiungi(.contenuto, .suggerimento, "spazi", T("Spazi doppi o prima della punteggiatura"), voce: v.id, sezione: s.id)
                    }
                }
            }
            var viste: [String: Int] = [:]
            for v in visibili(.competenze) {
                for e in v.campi["elementi"]?.elenco ?? [] { if let n = e.oggetto?["nome"]?.testo(lingua: l)?.lowercased() { viste[n, default: 0] += 1 } }
            }
            for (n, k) in viste where k > 1 {
                aggiungi(.contenuto, .suggerimento, "doppia-\(n)", T("«%@» compare in più gruppi di competenze", n), sezione: sezione(.competenze)?.id)
            }
            if let m = contatti?.testo("email")?.lowercased(), let locale = m.split(separator: "@").first {
                let cifre = locale.filter(\.isNumber).count
                if cifre >= 4 || ["xx", "baby", "love", "bello", "bella", "princi", "king", "queen", "666", "sexy"].contains(where: { locale.contains($0) }) {
                    aggiungi(.contenuto, .avviso, "email", T("L'email sembra poco professionale"),
                             dettaglio: T("Meglio nome.cognome@…: è la prima cosa che legge chi seleziona."), voce: contatti?.id, sezione: sezione(.contatti)?.id)
                }
                if m.range(of: #"^[^@\s]+@[^@\s]+\.[a-z]{2,}$"#, options: .regularExpression) == nil {
                    aggiungi(.contenuto, .errore, "email-valida", T("L'email non è valida"), voce: contatti?.id, sezione: sezione(.contatti)?.id)
                }
            }
        }

        static let verbiDeboli = [
            "mi sono occupato", "mi sono occupata", "mi occupavo", "ero responsabile", "ho partecipato a", "varie attività", "attività varie",
            "responsible for", "duties included", "worked on", "helped with", "various tasks",
            "encargado de", "responsable de", "tareas varias", "chargé de", "chargée de", "tâches diverses",
            "zuständig für", "verantwortlich für", "diverse aufgaben",
        ]

        mutating func date() {
            let oggi = Calendar.current.dateComponents([.year, .month], from: Date())
            let adesso = DataCV(anno: oggi.year ?? 2026, mese: oggi.month)
            var periodi: [(DataCV, DataCV)] = []
            for s in d.sezioni where s.visibile && s.tipo.haDate {
                for v in s.voci where v.visibile {
                    let inizio = v.data("inizio"), fine = v.data("fine")
                    if let i = inizio, let f = fine, !v.flag("inCorso"), f < i {
                        aggiungi(.contenuto, .errore, "date-invertite", T("La fine viene prima dell'inizio"), voce: v.id, sezione: s.id)
                    }
                    if let i = inizio, adesso < i {
                        aggiungi(.contenuto, .avviso, "date-future", T("Data d'inizio nel futuro"), voce: v.id, sezione: s.id)
                    }
                    if [.esperienze, .formazione].contains(s.tipo), inizio == nil, fine == nil, v.data("data") == nil {
                        aggiungi(.contenuto, .avviso, "senza-date", T("«%@» non ha date", v.etichetta(s.tipo, lingua: l)), voce: v.id, sezione: s.id)
                    }
                    if s.tipo == .esperienze, let i = inizio { periodi.append((i, v.flag("inCorso") ? adesso : (fine ?? i))) }
                }
            }
            let ordinati = periodi.sorted { $0.0 < $1.0 }
            var finora: DataCV?
            for (i, f) in ordinati {
                if let fin = finora, Regole.mesi(fin, i) > 6 {
                    aggiungi(.contenuto, .suggerimento, "buco-\(fin.anno)-\(fin.mese ?? 0)",
                             T("Un periodo di %d mesi senza esperienze", Regole.mesi(fin, i)),
                             dettaglio: T("Se in quel periodo hai studiato o fatto altro, scrivilo."), sezione: sezione(.esperienze)?.id)
                }
                if finora == nil || finora! < f { finora = f }
            }
        }

        static func mesi(_ a: DataCV, _ b: DataCV) -> Int { (b.anno - a.anno) * 12 + ((b.mese ?? 1) - (a.mese ?? 1)) }

        mutating func ats() {
            let piatto = Regole.normalizza(testo)
            if testo.trimmingCharacters(in: .whitespacesAndNewlines).count < 40 {
                aggiungi(.ats, .errore, "vuoto", T("Dal PDF non si estrae testo"), dettaglio: T("Un ATS non leggerebbe niente."))
                return
            }
            if let m = contatti?.testo("email"), !piatto.contains(Regole.normalizza(m)) {
                aggiungi(.ats, .errore, "email", T("L'email non si legge nel PDF"), voce: contatti?.id, sezione: sezione(.contatti)?.id)
            }
            if let t = contatti?.testo("telefono") {
                let cifre = t.filter(\.isNumber)
                if !testo.filter(\.isNumber).contains(cifre) {
                    aggiungi(.ats, .errore, "telefono", T("Il telefono non si legge nel PDF"), voce: contatti?.id, sezione: sezione(.contatti)?.id)
                }
            }
            if let i = intestazione, let n = i.testo("nome", lingua: l), let c = i.testo("cognome", lingua: l) {
                func piano(_ x: String) -> String {
                    x.lowercased().folding(options: [.diacriticInsensitive], locale: nil)
                        .components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
                }
                let t = " " + piano(testo) + " "
                if !t.contains(piano(n + " " + c)) && t.contains(piano(n + c)) {
                    aggiungi(.ats, .avviso, "nome-attaccato", T("Nome e cognome si leggono attaccati"),
                             dettaglio: T("Nel testo estratto risulta «%@».", n + c), voce: i.id, sezione: sezione(.intestazione)?.id)
                }
            }
            let righe = testo.components(separatedBy: .newlines).map { Regole.normalizza($0) }
            var posTitolo: [UUID: Int] = [:]
            let sezioniTesto = d.sezioni.filter { s in s.visibile && ![.intestazione, .consenso].contains(s.tipo) && s.voci.contains(where: \.visibile) }
            for s in sezioniTesto {
                let titolo = Regole.normalizza(s.titolo(lingua: l))
                if (misure["titoliNascosti"] as? [String])?.contains(s.id.uuidString) == true { continue }
                if let k = righe.firstIndex(of: titolo) { posTitolo[s.id] = k }
                else { aggiungi(.ats, .avviso, "titolo-assente", T("Il titolo «%@» non si legge nel PDF", s.titolo(lingua: l)), sezione: s.id) }
            }
            var mescolate: [String] = []
            for s in sezioniTesto {
                guard let mio = posTitolo[s.id], let sonda = Regole.sonda(s, lingua: l) else { continue }
                guard let k = righe.indices.first(where: { $0 > mio && righe[$0].contains(sonda) }) else { continue }
                let precedente = posTitolo.filter { $0.value <= k }.max { $0.value < $1.value }
                if precedente?.key != s.id { mescolate.append(s.titolo(lingua: l)) }
            }
            if !mescolate.isEmpty {
                aggiungi(.ats, .avviso, "ordine", T("Il contenuto di «%@» si legge sotto un'altra sezione", mescolate[0]),
                         dettaglio: T("Con due colonne alcuni ATS mescolano i blocchi. Per i portali usa «PDF per ATS»."))
            }
            for s in d.sezioni where s.visibile && ![.intestazione, .consenso, .personalizzata].contains(s.tipo) {
                let t = s.titolo(lingua: l).lowercased()
                if !TitoliStandard.sinonimiStandard(s.tipo).contains(t) {
                    aggiungi(.ats, .suggerimento, "titolo-\(s.id)", T("Titolo non standard: «%@»", s.titolo(lingua: l)),
                             dettaglio: T("Gli ATS riconoscono meglio «%@».", TitoliStandard.titolo(s.tipo, lingua: l)),
                             sezione: s.id, correzione: .titoloStandard(sezione: s.id))
                }
            }
            if testo.unicodeScalars.contains(where: { $0.value == 0xFFFD || (0xE000...0xF8FF).contains($0.value) }) {
                aggiungi(.ats, .avviso, "caratteri", T("Alcuni caratteri non si estraggono dal PDF"))
            }
            let spezzate = testo.components(separatedBy: "\n").filter { $0.range(of: #"\p{L}-$"#, options: .regularExpression) != nil }
            if spezzate.count >= 2 {
                aggiungi(.ats, .avviso, "sillabe", T("Parole spezzate con il trattino a fine riga"),
                         dettaglio: T("Un ATS legge «ma-» e «turata» come due parole diverse."))
            }
            let disp = (try? Temi.carica(c.stile.tema)).map { Temi.risolvi($0, c.stile).disposizione } ?? "una-colonna"
            if disp == "due-colonne" || disp == "barra-laterale" {
                aggiungi(.ats, .suggerimento, "colonne", T("Impaginazione a colonne"),
                         dettaglio: T("Va bene da stampare e da mandare per email; per i portali di candidatura esporta anche il «PDF per ATS»."))
            }
        }

        static func sonda(_ s: Sezione, lingua l: String) -> String? {
            guard let v = s.voci.first(where: \.visibile) else { return nil }
            let candidati = ["ruolo", "titolo", "nome", "lingua", "gruppo", "testo", "descrizione"].compactMap { v.testo($0, lingua: l) }
                + (v.campi["elementi"]?.elenco ?? []).compactMap { $0.oggetto?["nome"]?.testo(lingua: l) }
            guard let t = candidati.first(where: { normalizza($0).count >= 4 }) else { return nil }
            return String(normalizza(t).prefix(18))
        }

        static func normalizza(_ s: String) -> String {
            s.lowercased().folding(options: [.diacriticInsensitive], locale: nil).filter { !$0.isWhitespace }
        }

        mutating func grafica() {
            let pagine = (misure["pagine"] as? Int) ?? 1
            let anni = Regole.anniEsperienza(visibili(.esperienze))
            if pagine > standard.pagineMassime {
                aggiungi(.grafica, .errore, "pagine", T("%d pagine: troppe", pagine),
                         dettaglio: T("%@: al massimo %d pagine.", T(standard.nome), standard.pagineMassime), correzione: .stringi)
            } else if pagine > standard.pagineJunior && anni < 3 {
                aggiungi(.grafica, .avviso, "pagine-junior", T("%d pagine con meno di tre anni di esperienza", pagine),
                         dettaglio: T("Con poca esperienza una pagina basta: nascondi le voci meno utili o adatta il CV a una pagina."), correzione: .stringi)
            }
            let riempimento = (misure["riempimento"] as? Double) ?? 1
            if pagine > 1 && riempimento < 0.2 {
                aggiungi(.grafica, .avviso, "ultima-vuota", T("L'ultima pagina è quasi vuota"),
                         dettaglio: T("Poche righe su una pagina nuova sembrano un errore: adatta il CV a una pagina in meno."), correzione: .stringi)
            }
            if pagine == 1 && riempimento < 0.55 {
                aggiungi(.grafica, .suggerimento, "spazio", T("Metà pagina è vuota"),
                         dettaglio: T("Aumenta il corpo del testo o la densità, oppure aggiungi contenuto."))
            }
            let H = (misure["altezzaPagina"] as? Double) ?? c.stile.formato.altezza
            if let h = misure["intestazione"] as? Double, h > H * 0.3 {
                aggiungi(.grafica, .avviso, "intestazione", T("L'intestazione occupa quasi un terzo della pagina"),
                         dettaglio: T("Riduci la foto o il titolo: il contenuto deve arrivare prima."),
                         sezione: sezione(.intestazione)?.id, correzione: .gettone("fotoDimensione", 85))
            }
            if let f = misure["foto"] as? [Double], f.count == 2 {
                let lato = max(f[0], f[1])
                if lato > c.stile.formato.larghezza * 0.3 {
                    aggiungi(.grafica, .avviso, "foto-grande", T("La foto è troppo grande per la pagina"), sezione: sezione(.intestazione)?.id,
                             correzione: .gettone("fotoDimensione", 85))
                }
            }
            let p = (misure["principale"] as? Double) ?? 0, lat = (misure["laterale"] as? Double) ?? 0
            if p > 0, lat > 0, pagine == 1, abs(p - lat) > H * 0.35 {
                aggiungi(.grafica, .suggerimento, "colonne-sbilanciate", T("Le due colonne hanno altezze molto diverse"),
                         dettaglio: T("Sposta una sezione dall'altra parte (Stile → Colonne)."))
            }
            if let fuori = misure["fuori"] as? [String], !fuori.isEmpty {
                for id in fuori.prefix(3) {
                    let u = UUID(uuidString: id)
                    let sez = u.flatMap { d.voce($0)?.0.id } ?? u
                    aggiungi(.grafica, .avviso, "fuori-\(id)", T("Un testo esce dal margine"),
                             dettaglio: T("Di solito è un indirizzo web lungo: accorcialo."), voce: u.flatMap { d.voce($0) == nil ? nil : $0 }, sezione: sezione_(sez))
                }
            }
            if let n = misure["caratteriRiga"] as? Int, n > 115 {
                aggiungi(.grafica, .suggerimento, "righe-lunghe", T("Righe molto lunghe (circa %d caratteri)", n),
                         dettaglio: T("Oltre i 100 caratteri l'occhio si perde: aumenta i margini o il corpo."))
            }
            if let tema = try? Temi.carica(c.stile.tema) {
                let g = Temi.risolvi(tema, c.stile)
                let sfondo = g.testo("sfondo")
                if let k = Regole.contrasto(g.testo("colore"), sfondo), k < 4.5 {
                    aggiungi(.grafica, .errore, "contrasto-testo", T("Il testo si legge male sullo sfondo"),
                             dettaglio: T("Contrasto %.1f:1, ne serve almeno 4,5:1.", k), correzione: .gettone("colore", "#1c1c1e"))
                }
                if let k = Regole.contrasto(g.testo("accento"), sfondo), k < 3 {
                    aggiungi(.grafica, .avviso, "contrasto-accento", T("Il colore d'accento è troppo chiaro"),
                             dettaglio: T("Contrasto %.1f:1, ne serve almeno 3:1 per titoli e icone.", k))
                }
            }
        }

        func sezione_(_ id: UUID?) -> UUID? { id }

        static func anniEsperienza(_ voci: [Voce]) -> Int {
            let oggi = Calendar.current.dateComponents([.year, .month], from: Date())
            let adesso = DataCV(anno: oggi.year ?? 2026, mese: oggi.month)
            let mesiTot = voci.compactMap { v -> Int? in
                guard let i = v.data("inizio") else { return nil }
                return max(0, mesi(i, v.flag("inCorso") ? adesso : (v.data("fine") ?? i)))
            }.reduce(0, +)
            return mesiTot / 12
        }

        static func luminanza(_ hex: String) -> Double? {
            var h = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
            if h.count == 3 { h = h.map { "\($0)\($0)" }.joined() }
            guard h.count == 6, let n = UInt64(h, radix: 16) else { return nil }
            func canale(_ v: UInt64) -> Double {
                let c = Double(v) / 255
                return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * canale((n >> 16) & 255) + 0.7152 * canale((n >> 8) & 255) + 0.0722 * canale(n & 255)
        }

        static func contrasto(_ a: String, _ b: String) -> Double? {
            guard let la = luminanza(a), let lb = luminanza(b) else { return nil }
            return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
        }

        mutating func paese() {
            let p = standard
            let nomePaese = T(p.nome)
            let i = intestazione
            let fotoVisibile = haFoto && (i?.flag("foto") ?? false) && ((try? Temi.carica(c.stile.tema)).map { Temi.risolvi($0, c.stile).testo("foto") } ?? "no") != "no"
            if fotoVisibile && p.foto == .sconsigliata {
                aggiungi(.paese, .avviso, "foto", T("%@: la foto è sconsigliata", nomePaese),
                         dettaglio: T("Può portare a scartare il CV per evitare discriminazioni."), voce: i?.id, sezione: sezione(.intestazione)?.id,
                         correzione: i.map { .togliFoto(voce: $0.id) })
            }
            if !fotoVisibile && p.foto == .consigliata {
                aggiungi(.paese, .suggerimento, "foto-attesa", T("%@: una foto è attesa", nomePaese), sezione: sezione(.intestazione)?.id)
            }
            if let k = contatti, k.data("dataNascita") != nil, p.dataNascita == .sconsigliata {
                aggiungi(.paese, .avviso, "nascita", T("%@: la data di nascita è sconsigliata", nomePaese), voce: k.id, sezione: sezione(.contatti)?.id,
                         correzione: .togliCampo(voce: k.id, campo: "dataNascita"))
            }
            if let k = contatti, k.testo("nazionalita") != nil, p.nazionalita == .sconsigliata {
                aggiungi(.paese, .suggerimento, "nazionalita", T("%@: la nazionalità di solito non si scrive", nomePaese), voce: k.id, sezione: sezione(.contatti)?.id,
                         correzione: .togliCampo(voce: k.id, campo: "nazionalita"))
            }
            if p.consenso && visibili(.consenso).isEmpty {
                aggiungi(.paese, .avviso, "consenso", T("Manca il consenso al trattamento dei dati"),
                         dettaglio: T("In Italia quasi tutti i selezionatori lo chiedono in fondo al CV."), correzione: .aggiungiConsenso)
            }
            if d.lingua != p.lingua && !(p.id == "CA" && ["en", "fr"].contains(d.lingua)) {
                aggiungi(.paese, .avviso, "lingua", T("%@: i CV si scrivono in %@, questo è in %@", nomePaese, Lingue.nomeInFrase(p.lingua), Lingue.nomeInFrase(d.lingua)),
                         dettaglio: T("Un selezionatore straniero, e il suo ATS, cercano parole chiave nella loro lingua."))
            }
            if c.stile.formato.id != p.formato.id {
                aggiungi(.paese, .suggerimento, "formato", T("%@: il formato della pagina è %@", nomePaese, p.formato.id), correzione: .formato(p.formato))
            }
        }
    }
}
