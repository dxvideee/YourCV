import Foundation

public enum Regole {

    static let sigle: Set<String> = [
        "HTML", "CSS", "SQL", "PHP", "IT", "ICT", "AI", "IA", "PC", "CAD", "UE", "USA", "UK", "MTCNA", "CCNA", "ECDL", "ICDL",
        "PLC", "API", "UX", "UI", "SEO", "ERP", "CRM", "HR", "CEO", "QA", "IOT", "ITIS", "ITI", "IPSIA", "ITT", "PCTO", "B1", "B2",
        "A1", "A2", "C1", "C2", "FCE", "CAE", "PET", "IELTS", "TOEFL", "DELE", "DELF", "JS", "TS", "AWS", "GCP", "SAP", "BIM",
        "2D", "3D", "MS", "IBM", "S.R.L.", "SRL", "SPA", "S.P.A.", "SNC", "SAS",
    ]

    public static func maiuscoleNormali(_ s: String) -> String {
        guard Analisi.èMaiuscolo(s) else { return s }
        let parole = s.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        if parole.count == 1, s.count <= 6 { return s }
        var esito: [String] = []
        for (i, p) in parole.enumerated() {
            let nuda = p.trimmingCharacters(in: CharacterSet.punctuationCharacters.subtracting(CharacterSet(charactersIn: "#+.")))
            if sigle.contains(nuda.uppercased()) || nuda.contains("#") || nuda.contains("+") { esito.append(p); continue }
            var m = p.lowercased()
            if i == 0, let f = m.first { m = f.uppercased() + m.dropFirst() }
            esito.append(m)
        }
        return esito.joined(separator: " ")
    }

    public static func nomeProprio(_ s: String) -> String {
        guard Analisi.èMaiuscolo(s) || s == s.lowercased() else { return s }
        return s.lowercased().split(separator: " ").map { p in
            p.split(separator: "-", omittingEmptySubsequences: false).map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: "-")
        }.joined(separator: " ")
    }

    static let segniElenco: Set<Character> = ["•", "-", "–", "—", "▪", "●", "·", "◦", "*", "‣", "■", "□", "✓", "✔", "→", ">"]

    static func senzaSegno(_ s: String) -> (testo: String, eraPunto: Bool) {
        var t = s.trimmingCharacters(in: .whitespaces)
        guard let f = t.first, segniElenco.contains(f) else { return (t, false) }
        t.removeFirst()
        return (t.trimmingCharacters(in: .whitespaces), true)
    }

    static let mesi: [String: Int] = [
        "gennaio": 1, "febbraio": 2, "marzo": 3, "aprile": 4, "maggio": 5, "giugno": 6, "luglio": 7, "agosto": 8,
        "settembre": 9, "ottobre": 10, "novembre": 11, "dicembre": 12,
        "gen": 1, "feb": 2, "mar": 3, "apr": 4, "mag": 5, "giu": 6, "lug": 7, "ago": 8, "set": 9, "sett": 9, "ott": 10, "nov": 11, "dic": 12,
        "january": 1, "february": 2, "march": 3, "april": 4, "may": 5, "june": 6, "july": 7, "august": 8, "september": 9,
        "october": 10, "november": 11, "december": 12, "jan": 1, "jun": 6, "jul": 7, "aug": 8, "sep": 9, "oct": 10, "dec": 12,
    ]
    static let inCorso = ["in corso", "oggi", "attuale", "presente", "ad oggi", "a oggi", "tuttora", "present", "current", "now", "today"]

    public static func data(_ s: String) -> DataCV? {
        let t = s.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        if let m = t.firstMatch(of: /^(\d{1,2})[\/.\-](\d{1,2})[\/.\-](\d{4})$/) {
            return DataCV(anno: Int(m.3)!, mese: Int(m.2), giorno: Int(m.1))
        }
        if let m = t.firstMatch(of: /^(\d{1,2})[\/.\-](\d{4})$/), let mese = Int(m.1), (1...12).contains(mese) {
            return DataCV(anno: Int(m.2)!, mese: mese)
        }
        if let m = t.firstMatch(of: /^(\d{1,2})\s+([a-zà]+)\.?\s+(\d{4})$/), let mese = mesi[String(m.2)] {
            return DataCV(anno: Int(m.3)!, mese: mese, giorno: Int(m.1))
        }
        if let m = t.firstMatch(of: /^([a-zà]+)\.?\s+(\d{4})$/), let mese = mesi[String(m.1)] {
            return DataCV(anno: Int(m.2)!, mese: mese)
        }
        if let m = t.firstMatch(of: /^(\d{4})$/), let a = Int(m.1), (1950...2100).contains(a) { return DataCV(anno: a) }
        return nil
    }

    public static func periodo(_ s: String) -> (inizio: DataCV, fine: DataCV?, inCorso: Bool)? {
        var t = s.lowercased().trimmingCharacters(in: .whitespaces)
        t = t.replacingOccurrences(of: "^dal?l?\\s+", with: "", options: .regularExpression)
        let parti = t.components(separatedBy: CharacterSet(charactersIn: "-–—")).map { $0.trimmingCharacters(in: .whitespaces) }
        var a: String, b: String?
        if parti.count == 2 { a = parti[0]; b = parti[1] }
        else if let r = t.range(of: #"\s+(a|al|fino a|to)\s+"#, options: .regularExpression) {
            a = String(t[..<r.lowerBound]); b = String(t[r.upperBound...])
        } else { a = t; b = nil }
        guard let inizio = data(a) else { return nil }
        guard let b else { return (inizio, nil, false) }
        if inCorso.contains(where: { b.hasPrefix($0) }) { return (inizio, nil, true) }
        guard let fine = data(b) else { return nil }
        return (inizio, fine, false)
    }

    public static func periodoInRiga(_ s: String) -> (periodo: (inizio: DataCV, fine: DataCV?, inCorso: Bool), resto: String)? {
        let mesiRe = "gennaio|febbraio|marzo|aprile|maggio|giugno|luglio|agosto|settembre|ottobre|novembre|dicembre|gen|feb|mar|apr|mag|giu|lug|ago|sett?|ott|nov|dic|january|february|march|april|may|june|july|august|september|october|november|december|jan|jun|jul|aug|sep|oct|dec"
        let data = #"(?:\d{1,2}[/.]\d{4}|(?:"# + mesiRe + #")\.?\s+\d{4}|\d{4})"#
        let fine = data + "|in corso|oggi|attuale|presente|ad oggi|a oggi|present|current|today"
        let schema = "(?i)(?:dal?l?\\s+)?" + data + #"\s*[-–—]\s*(?:"# + fine + ")"
        guard let re = try? NSRegularExpression(pattern: schema),
              let m = re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)), let r = Range(m.range, in: s),
              let p = periodo(String(s[r])) else { return nil }
        var resto = s
        resto.removeSubrange(r)
        resto = resto.trimmingCharacters(in: CharacterSet(charactersIn: " ,;|–—-"))
            .replacingOccurrences(of: #"\s*,\s*,"#, with: ",", options: .regularExpression)
            .replacingOccurrences(of: "()", with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: " ,;|–—-"))
        return (p, resto)
    }

    static func titoloEnteCittà(_ s: String) -> (titolo: String, ente: String?, città: String?) {
        var titolo = s, ente: String?, città: String?
        for sep in [" – ", " — ", " - ", " | ", " presso ", " @ ", " at "] {
            if let r = s.range(of: sep) { titolo = String(s[..<r.lowerBound]); ente = String(s[r.upperBound...]); break }
        }
        if var e = ente {
            if let m = e.firstMatch(of: /^(.+?)\s*\(([^)]+)\)\s*$/) { e = String(m.1); città = String(m.2) }
            else if let virgola = e.range(of: ", ", options: .backwards) {
                let dopo = String(e[virgola.upperBound...])
                if dopo.first?.isUppercase == true, dopo.split(separator: " ").count <= 3, !dopo.contains(where: \.isNumber) {
                    città = dopo; e = String(e[..<virgola.lowerBound])
                }
            }
            ente = e.trimmingCharacters(in: .whitespaces)
        }
        return (titolo.trimmingCharacters(in: .whitespaces), ente, città)
    }

    public static func contatti(_ righe: [String], incerti: inout [String], avvisi: inout [String]) -> [String: Valore] {
        var c: [String: Valore] = [:]
        var resto: [String] = []
        let divise = righe.flatMap { riga -> [String] in
            riga.components(separatedBy: CharacterSet(charactersIn: "·|•▪●"))
                .flatMap { $0.components(separatedBy: " – ") }
                .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        }
        for riga in divise {
            var r = senzaSegno(riga).testo
            r = r.replacingOccurrences(of: #"^(e-?mail|mail|tel\.?|telefono|cell\.?|cellulare|phone|indirizzo|address|nato il|nata il|data di nascita|nazionalità|patente)\s*[:.]?\s*"#,
                                       with: "$1|", options: [.regularExpression, .caseInsensitive])
            let etichetta = r.contains("|") ? String(r.split(separator: "|", maxSplits: 1)[0]).lowercased() : ""
            if r.contains("|") { r = String(r.split(separator: "|", maxSplits: 1).last ?? "").trimmingCharacters(in: .whitespaces) }

            if let m = r.firstMatch(of: /[\w.+\-]+@[\w\-]+(\.[\w\-]+)+/) { c["email"] = .testo(String(m.0)); continue }
            let minuscolo = r.lowercased()
            if minuscolo.contains("linkedin.com") { c["linkedin"] = .testo(r); continue }
            if minuscolo.contains("github.com") { c["github"] = .testo(r); continue }
            let cifre = r.filter(\.isNumber).count
            if cifre >= 8, r.allSatisfy({ $0.isNumber || " +./()-".contains($0) }) { c["telefono"] = .testo(r); continue }
            if etichetta.hasPrefix("nat") || etichetta.hasPrefix("data") || (c["dataNascita"] == nil && data(r)?.giorno != nil) {
                if let d = data(r) { c["dataNascita"] = .data(d); continue }
            }
            if etichetta == "nazionalità" { c["nazionalita"] = .testo(nomeProprio(r)); continue }
            if etichetta == "patente" || minuscolo.hasPrefix("patente") {
                c["patente"] = .testo(r.replacingOccurrences(of: #"(?i)^patente\s*"#, with: "", options: .regularExpression)); continue
            }
            if minuscolo.hasPrefix("www.") || minuscolo.hasPrefix("http") { c["sito"] = .testo(r); continue }
            if let m = r.firstMatch(of: /^(?i:(via|viale|v\.le|piazza|p\.zza|p\.za|corso|c\.so|strada|località|loc\.|vicolo|largo|borgo|contrada)\s.+)$/) {
                var via = String(m.0)
                if let cap = via.firstMatch(of: /,?\s*(\d{5})\s*(.*)$/) {
                    c["cap"] = .testo(String(cap.1))
                    let dopo = String(cap.2).trimmingCharacters(in: .whitespaces)
                    if !dopo.isEmpty { cittàProvincia(dopo, in: &c) }
                    via = String(via[..<cap.range.lowerBound])
                }
                c["via"] = .testo(via.trimmingCharacters(in: CharacterSet(charactersIn: ", ")))
                continue
            }
            if let m = r.firstMatch(of: /^(\d{5})\s+(.+)$/) { c["cap"] = .testo(String(m.1)); cittàProvincia(String(m.2), in: &c); continue }
            if r.firstMatch(of: /\([A-Z]{2}\)\s*$/) != nil, c["citta"] == nil { cittàProvincia(r, in: &c); continue }
            resto.append(r)
        }
        if c["citta"] == nil, let u = resto.first, resto.count == 1, u.split(separator: " ").count <= 3, !u.contains(where: \.isNumber) {
            c["citta"] = .testo(nomeProprio(u)); resto.removeAll(); incerti.append("citta")
        }
        for r in resto { avvisi.append(T("Contatti: «%@» non riconosciuto", r)) }
        return c
    }

    static func cittàProvincia(_ s: String, in c: inout [String: Valore]) {
        if let m = s.firstMatch(of: /^(.+?)\s*\(([A-Za-z]{2})\)\s*$/) {
            c["citta"] = .testo(nomeProprio(String(m.1).trimmingCharacters(in: .whitespaces)))
            c["provincia"] = .testo(String(m.2).uppercased())
        } else {
            c["citta"] = .testo(nomeProprio(s))
        }
    }

    static let livelli: [String: String] = [
        "madrelingua": "madrelingua", "madre lingua": "madrelingua", "lingua madre": "madrelingua", "nativo": "madrelingua",
        "nativa": "madrelingua", "native": "madrelingua", "mother tongue": "madrelingua",
        "a1": "A1", "a2": "A2", "b1": "B1", "b2": "B2", "c1": "C1", "c2": "C2",
    ]

    static let nomiLingue: Set<String> = [
        "italiano", "inglese", "francese", "tedesco", "spagnolo", "portoghese", "russo", "cinese", "giapponese", "arabo",
        "olandese", "polacco", "rumeno", "romeno", "albanese", "ucraino", "greco", "turco", "sloveno", "croato", "serbo",
        "hindi", "coreano", "svedese", "norvegese", "danese", "finlandese", "ungherese", "ceco", "friulano", "latino",
        "italian", "english", "french", "german", "spanish", "portuguese", "russian", "chinese", "japanese", "arabic",
    ]

    public static func lingue(_ righe: [RigaBlocco]) -> [[String: Valore]] {
        var voci: [[String: Valore]] = []
        func apri(_ testo: String) -> Bool {
            let pezzi = testo.components(separatedBy: CharacterSet(charactersIn: "-–—:,(")).map {
                $0.trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: ")")))
            }.filter { !$0.isEmpty }
            guard let primo = pezzi.first, primo.split(separator: " ").count <= 2, !primo.contains(where: \.isNumber) else { return false }
            var v: [String: Valore] = ["lingua": .testo(nomeProprio(primo))]
            for p in pezzi.dropFirst() {
                let l = p.lowercased()
                if let liv = livelli[l] ?? livelli.first(where: { l.contains($0.key) })?.value { v["livello"] = .testo(liv) }
            }
            voci.append(v)
            return true
        }
        for r in righe {
            let t = senzaSegno(r.testo).testo
            let primaParola = t.lowercased().split(whereSeparator: { !$0.isLetter }).first.map(String.init) ?? ""
            if r.sottotitolo || voci.isEmpty || nomiLingue.contains(primaParola) {
                if apri(t) { continue }
            }
            guard !voci.isEmpty else { continue }
            if let d = data(t), d.mese == nil, voci[voci.count - 1]["anno"] == nil { voci[voci.count - 1]["anno"] = .data(d); continue }
            let prima = voci[voci.count - 1]["certificazione"]?.testo
            let unita = prima.map { Analisi.unisci([$0, t]) } ?? t
            voci[voci.count - 1]["certificazione"] = .testo(unita)
        }
        for i in voci.indices {
            guard let cert = voci[i]["certificazione"]?.testo else { continue }
            if let r = cert.range(of: " presso ", options: .caseInsensitive) {
                voci[i]["certificazione"] = .testo(String(cert[..<r.lowerBound]))
                voci[i]["ente"] = .testo(String(cert[r.upperBound...]))
            }
        }
        return voci
    }

    public static func competenze(_ righe: [RigaBlocco]) -> [[String: Valore]] {
        var gruppi: [(nome: String, elementi: [Valore])] = []
        for r in righe {
            let (t, _) = senzaSegno(r.testo)
            if r.sottotitolo || (t.hasSuffix(":") && t.split(separator: " ").count <= 5) {
                let nome = t.trimmingCharacters(in: CharacterSet(charactersIn: ": "))
                gruppi.append((maiuscoleNormali(nome), []))
                continue
            }
            if gruppi.isEmpty { gruppi.append(("", [])) }
            var riga = t
            if let due = riga.firstIndex(of: ":"), riga[..<due].split(separator: " ").count <= 4, gruppi[gruppi.count - 1].elementi.isEmpty || true,
               !riga[riga.index(after: due)...].trimmingCharacters(in: .whitespaces).isEmpty {
                let nome = String(riga[..<due]).trimmingCharacters(in: .whitespaces)
                gruppi.append((maiuscoleNormali(nome), []))
                riga = String(riga[riga.index(after: due)...])
            }
            for pezzo in separaElementi(riga) {
                var nome = pezzo, livello: String?
                if let m = pezzo.firstMatch(of: /^(.+?)\s*\((.+)\)\s*$/) { nome = String(m.1); livello = String(m.2) }
                var e: [String: Valore] = ["nome": .testo(nome)]
                if let livello { e["livello"] = .testo(livello) }
                gruppi[gruppi.count - 1].elementi.append(.oggetto(e))
            }
        }
        return gruppi.filter { !$0.elementi.isEmpty }.map { g in
            var v: [String: Valore] = ["elementi": .elenco(g.elementi)]
            if !g.nome.isEmpty { v["gruppo"] = .testo(g.nome) }
            return v
        }
    }

    static func separaElementi(_ s: String) -> [String] {
        var pezzi: [String] = [], cur = "", profondità = 0
        for ch in s {
            if ch == "(" { profondità += 1 } else if ch == ")" { profondità = max(0, profondità - 1) }
            if profondità == 0, ch == "," || ch == "|" || ch == ";" || ch == "•" || ch == "·" {
                pezzi.append(cur); cur = ""
            } else { cur.append(ch) }
        }
        pezzi.append(cur)
        return pezzi.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    public static func staccaCittà(_ s: String) -> (String, String)? {
        let maiuscola = #"[A-ZÀ-Ý][\p{L}'’]+"#
        let città = maiuscola + #"(?:\s(?:del|della|dei|di|sul|sulla|in|al|d'|de)?\s?"# + maiuscola + ")*"
        let schema = #"^(.+?)\s+(a|di|in)\s+("# + città + #")\s*$"#
        guard let re = try? NSRegularExpression(pattern: schema),
              let m = re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
              let r1 = Range(m.range(at: 1), in: s), let r2 = Range(m.range(at: 2), in: s), let r3 = Range(m.range(at: 3), in: s)
        else { return nil }
        let nome = String(s[r1]), prep = String(s[r2])
        if prep == "di", nome.range(of: #"^(Università|Universita|Politecnico|Accademia|Conservatorio|Camera|Comune|Provincia|Regione)"#,
                                   options: .regularExpression) != nil { return nil }
        return (nome, String(s[r3]))
    }

    public static func voci(_ righe: [RigaBlocco]) -> [(titolo: String?, righe: [String])] {
        if !righe.contains(where: \.sottotitolo) { return vociSenzaSottotitoli(righe.map(\.testo)) }
        var voci: [(titolo: String?, righe: [String])] = []
        for r in righe {
            if r.sottotitolo { voci.append((r.testo, [])) }
            else if voci.isEmpty { voci.append((nil, [r.testo])) }
            else { voci[voci.count - 1].righe.append(r.testo) }
        }
        return voci
    }

    static func vociSenzaSottotitoli(_ righe: [String]) -> [(titolo: String?, righe: [String])] {
        var voci: [(titolo: String?, righe: [String])] = []
        for (i, r) in righe.enumerated() {
            let (t, punto) = senzaSegno(r)
            let frase = t.hasSuffix(".") && t.split(separator: " ").count > 5
            let date = periodo(t) != nil
            let conDate = periodoInRiga(t) != nil || (i + 1 < righe.count && periodo(senzaSegno(righe[i + 1]).testo) != nil)
            if !punto, !frase, !date, conDate || voci.isEmpty {
                voci.append((t, []))
            } else if voci.isEmpty {
                voci.append((nil, [r]))
            } else {
                voci[voci.count - 1].righe.append(r)
            }
        }
        if voci.count == 1, voci[0].righe.count >= 1 {
            let tutte = ([voci[0].titolo].compactMap { $0 } + voci[0].righe)
            let conAnno = tutte.filter { senzaSegno($0).testo.range(of: #"\b(19|20)\d{2}\b"#, options: .regularExpression) != nil && !senzaSegno($0).eraPunto }
            if conAnno.count >= 2 {
                voci = []
                for r in tutte {
                    let èVoce = conAnno.contains(r)
                    if èVoce || voci.isEmpty { voci.append((nil, [r])) } else { voci[voci.count - 1].righe.append(r) }
                }
            }
        }
        return voci
    }

    public static func voceGenerica(_ tipo: TipoSezione, titolo: String?, righe: [String]) -> [String: Valore] {
        var v: [String: Valore] = [:]
        let campoTitolo: String = {
            switch tipo {
            case .esperienze, .volontariato: return "ruolo"
            case .formazione, .pubblicazioni, .personalizzata: return "titolo"
            default: return "nome"
            }
        }()
        let campoEnte: String = {
            switch tipo {
            case .esperienze: return "datore"
            case .formazione: return "istituto"
            case .progetti: return "ruolo"
            case .pubblicazioni: return "sede"
            case .personalizzata: return "sottotitolo"
            default: return "ente"
            }
        }()
        var righe = righe
        if var titolo {
            if let (p, resto) = periodoInRiga(titolo) {
                titolo = resto
                righe.insert(p.inCorso ? "\(p.inizio.anno) - in corso" : "\(p.inizio.anno)" + (p.fine.map { " - \($0.anno)" } ?? ""), at: 0)
                if Schema.campi(tipo).contains(where: { $0.id == "inizio" }) {
                    v["inizio"] = .data(p.inizio)
                    if p.inCorso { v["inCorso"] = .booleano(true) } else if let f = p.fine { v["fine"] = .data(f) }
                }
                righe.removeFirst()
            }
            if Schema.campi(tipo).contains(where: { $0.id == "voto" }), let m = titolo.firstMatch(of: /,\s*(\d{2,3}\s*\/\s*\d{2,3}(?:\s*e\s*lode)?)\s*$/) {
                v["voto"] = .testo(String(m.1)); titolo = String(titolo[..<m.range.lowerBound])
            }
            let (t, e, c) = titoloEnteCittà(titolo)
            var t2 = t, e2 = e
            if e == nil, tipo == .formazione, let virgola = t.range(of: ", ") {
                t2 = String(t[..<virgola.lowerBound]); e2 = String(t[virgola.upperBound...])
            }
            v[campoTitolo] = .testo(maiuscoleNormali(t2))
            if let e2 { v[campoEnte] = .testo(e2) }
            if let c, Schema.campi(tipo).contains(where: { $0.id == "citta" }) { v["citta"] = .testo(c) }
        }
        var testo: [String] = [], punti: [String] = [], enteRighe: [String] = []
        var enteFinito = false
        var haTitolo = titolo != nil
        for riga in righe {
            if let p = periodo(riga) {
                let campi = Schema.campi(tipo).map(\.id)
                if campi.contains("inizio") {
                    v["inizio"] = .data(p.inizio)
                    if p.inCorso { v["inCorso"] = .booleano(true) } else if let f = p.fine { v["fine"] = .data(f) }
                } else if campi.contains("data") { v["data"] = .data(p.fine ?? p.inizio) }
                enteFinito = true
                continue
            }
            let (t, punto) = senzaSegno(riga)
            if punto { punti.append(t); enteFinito = true; continue }
            if !haTitolo { v[campoTitolo] = .testo(maiuscoleNormali(t)); haTitolo = true; continue }
            if !enteFinito, enteRighe.count < 2, !(t.hasSuffix(".") && t.split(separator: " ").count > 6) { enteRighe.append(t); continue }
            enteFinito = true
            testo.append(t)
        }
        if !enteRighe.isEmpty, v[campoEnte] != nil { testo = enteRighe + testo; enteRighe = [] }
        if !enteRighe.isEmpty {
            var ente = Analisi.unisci(enteRighe)
            if Schema.campi(tipo).contains(where: { $0.id == "citta" }), let (resto, città) = staccaCittà(ente) {
                ente = resto; v["citta"] = .testo(città)
            }
            v[campoEnte] = .testo(ente)
        }
        let campi = Schema.campi(tipo).map(\.id)
        let campoData = campi.contains("inizio") ? "inizio" : (campi.contains("data") ? "data" : nil)
        if let campoData, v[campoData] == nil {
            let tutto = ([titolo].compactMap { $0 } + righe).joined(separator: " ").lowercased()
            let mesiRe = mesi.keys.filter { $0.count > 3 }.sorted { $0.count > $1.count }.joined(separator: "|")
            if let r = tutto.range(of: "(" + mesiRe + #")\s+(19|20)\d{2}"#, options: .regularExpression), let d = data(String(tutto[r])) {
                v[campoData] = .data(d)
            }
        }
        if !testo.isEmpty {
            let paragrafo = Analisi.unisci(testo)
            if campi.contains("descrizione") { v["descrizione"] = .testo(paragrafo) }
            else if campi.contains("testo") { v["testo"] = .testo(paragrafo) }
            else if campi.contains("punti") { punti.insert(paragrafo, at: 0) }
        }
        if !punti.isEmpty, campi.contains("punti") { v["punti"] = .elenco(punti.map { .testo($0) }) }
        else if !punti.isEmpty, campi.contains("descrizione") {
            let d = (v["descrizione"]?.testo.map { [$0] } ?? []) + punti
            v["descrizione"] = .testo(d.joined(separator: " "))
        }
        return v
    }
}
