import Foundation

public enum StrutturaIA {

    static func istruzioni(_ tipo: TipoSezione) -> String {
        switch tipo {
        case .esperienze, .volontariato:
            return """
            ruolo = la mansione; datore (o ente) = l'azienda o l'organizzazione; citta = la località. \
            Esempio: «Officine Digitali a Torino» → datore «Officine Digitali», citta «Torino». \
            tipo = tirocinio se il ruolo è da tirocinante o stagista, altrimenti vuoto se non è scritto.
            """
        case .formazione:
            return """
            titolo = il titolo di studio; istituto = il nome della scuola o università; citta = la località. \
            Se il nome della scuola finisce con «di <città>», la città va in citta e non nell'istituto \
            (le università tengono la città nel nome: «Università degli Studi di Milano»). \
            voto = il voto se c'è (es. 95/100).
            """
        case .certificazioni:
            return "nome = il nome della certificazione; ente = chi la rilascia; codice = codice o indirizzo di verifica."
        case .progetti:
            return "nome = il nome del progetto; ruolo = il ruolo svolto; tecnologie = tecnologie elencate."
        case .corsi:
            return "nome = il titolo del corso; ente = chi lo ha erogato; ore = la durata in ore."
        default:
            return ""
        }
    }

    static func schema(_ tipo: TipoSezione) -> (schema: [String: Any], campi: [Campo]) {
        var proprietà: [String: Any] = [:]
        var campi: [Campo] = []
        for c in Schema.campi(tipo) {
            let s: [String: Any]
            switch c.genere {
            case .testo, .testoLungo, .testoRicco, .email, .telefono, .url: s = ["type": "string"]
            case .numero: s = ["type": ["number", "null"]]
            case .booleano: s = ["type": "boolean"]
            case .elencoTesti: s = ["type": "array", "items": ["type": "string"]]
            case .scelta(let o): s = ["type": "string", "enum": [""] + o.map(\.valore)]
            case .data:
                s = ["type": "object", "properties": ["anno": ["type": ["integer", "null"]], "mese": ["type": ["integer", "null"]]],
                     "required": ["anno", "mese"]]
            case .elenco: continue
            }
            proprietà[c.id] = s
            campi.append(c)
        }
        return (["type": "object", "properties": proprietà, "required": campi.map(\.id)], campi)
    }

    public static func voce(_ tipo: TipoSezione, sezione: String, testo: String, ia: any MotoreIA) async throws -> [String: Any] {
        let (schema, campi) = schema(tipo)
        let elenco = campi.map { "\($0.id) (\($0.etichetta))" }.joined(separator: ", ")
        let sistema = """
        Estrai i dati di UNA voce di un curriculum. Campi: \(elenco).
        Regole: copia le parole esattamente come sono nel testo, senza aggiungere, riassumere, tradurre o inventare. \
        Se un'informazione non c'è, lascia il campo vuoto (stringa vuota, null, elenco vuoto, false). \
        Date: solo anno e mese scritti nel testo; «in corso», «oggi», «attuale», «presente» → inCorso true e fine vuota. \
        descrizione = le frasi descrittive; punti = le righe che nel testo sono un elenco.
        \(istruzioni(tipo))
        """
        return try await ia.json(sistema: sistema, utente: "Sezione «\(sezione)»:\n\(testo)", schema: schema)
    }

    public static func serve(_ tipo: TipoSezione, regole: [String: Valore], righe: [String]) -> Bool {
        let campi = Schema.campi(tipo).map(\.id)
        let titolo = ["ruolo", "titolo", "nome"].first { campi.contains($0) }
        let ente = ["datore", "istituto", "ente"].first { campi.contains($0) }
        if let titolo, regole[titolo] == nil { return true }
        if let ente, regole[ente] == nil { return true }
        if campi.contains("inizio"), regole["inizio"] == nil { return true }
        if campi.contains("data"), regole["data"] == nil, !righe.isEmpty { return true }
        let separatori = [" – ", " — ", " - ", " | ", " presso ", " @ ", " at "]
        for chiave in [titolo, ente].compactMap({ $0 }) {
            if let t = regole[chiave]?.testo, separatori.contains(where: { t.contains($0) }) || t.contains(",") { return true }
        }
        return false
    }

    static func normale(_ s: String) -> String {
        s.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "it"))
            .unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }.map(String.init).joined()
    }

    static let campiTitolo: Set<String> = ["ruolo", "titolo", "nome"]

    public static func fondi(regole: [String: Valore], ia: [String: Any], fonte: String, tipo: TipoSezione)
        -> (campi: [String: Valore], incerti: [String]) {
        var esito = regole
        var incerti: [String] = []
        let righeFonte = fonte.components(separatedBy: "\n")
        let fonteNorm = normale(Analisi.unisci(righeFonte)) + "|" + normale(fonte)
        let cifreFonte = Set(fonte.filter(\.isNumber))
        let fonteMinuscola = fonte.lowercased()

        func testoValido(_ s: String) -> (String, incerto: Bool)? {
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty else { return nil }
            if ["null", "none", "nil", "n/a", "-", "—"].contains(t.lowercased()) { return nil }
            if fonteNorm.contains(normale(t)) { return (t, false) }
            return nil
        }

        let (_, campi) = schema(tipo)
        for c in campi {
            guard let v = ia[c.id], !(v is NSNull) else { continue }
            switch c.genere {
            case .testo, .testoLungo, .testoRicco, .email, .telefono, .url:
                guard let s = v as? String, let (t, dubbio) = testoValido(s) else { continue }
                esito[c.id] = .testo(campiTitolo.contains(c.id) ? Regole.maiuscoleNormali(t) : t)
                if dubbio { incerti.append(c.id) }
            case .numero:
                if let n = v as? Double, cifreFonte.isSuperset(of: Set(String(Int(n)))) { esito[c.id] = .numero(n) }
            case .booleano:
                guard let b = v as? Bool else { continue }
                if c.id == "inCorso" {
                    if b, Regole.inCorso.contains(where: { fonteMinuscola.contains($0) }) {
                        esito["inCorso"] = .booleano(true); esito["fine"] = nil
                    }
                } else if b { esito[c.id] = .booleano(true) }
            case .elencoTesti:
                guard let a = v as? [String] else { continue }
                let altri = Set(esito.compactMap { $0.key == c.id ? nil : $0.value.testo.map(normale) })
                let validi = a.compactMap { testoValido($0) }.filter { Regole.periodo($0.0) == nil && !altri.contains(normale($0.0)) }
                if !validi.isEmpty {
                    esito[c.id] = .elenco(validi.map { .testo($0.0) })
                    if validi.contains(where: \.incerto) { incerti.append(c.id) }
                }
            case .scelta(let opzioni):
                guard let s = v as? String, !s.isEmpty, let o = opzioni.first(where: { $0.valore == s }) else { continue }
                esito[c.id] = .testo(o.valore)
                if !fonteMinuscola.contains(o.etichetta.lowercased()) { incerti.append(c.id) }
            case .data:
                guard regole[c.id] == nil, let o = v as? [String: Any], let anno = o["anno"] as? Int,
                      cifreFonte.isSuperset(of: Set(String(anno))), fonte.contains(String(anno)) else { continue }
                var d = DataCV(anno: anno)
                if let m = o["mese"] as? Int, (1...12).contains(m) {
                    let nomi = Regole.mesi.filter { $0.value == m }.map(\.key)
                    let scritto = nomi.contains { fonteMinuscola.contains($0) }
                        || fonte.range(of: String(format: "(^|\\D)0?%d[/.\\-]\(anno)", m), options: .regularExpression) != nil
                    if scritto { d.mese = m }
                }
                esito[c.id] = .data(d)
            case .elenco:
                continue
            }
        }
        for k in campiTitolo { if let t = esito[k]?.testo, let f = t.first, f.isLowercase { esito[k] = .testo(f.uppercased() + t.dropFirst()) } }
        let ordine = campi.map(\.id)
        var visti = Set<String>()
        for k in ordine {
            guard let t = esito[k]?.testo else { continue }
            let n = normale(t)
            if visti.contains(n) { esito[k] = nil } else { visti.insert(n) }
        }
        if let d = esito["descrizione"]?.testo, let punti = esito["punti"]?.elenco {
            let nd = normale(d)
            let restanti = punti.filter { !nd.contains(normale($0.testo ?? "")) }
            esito["punti"] = restanti.isEmpty ? nil : .elenco(restanti)
        }
        let tutto = esito.values.map { v -> String in
            switch v {
            case .elenco(let a): return a.compactMap(\.testo).map(normale).joined(separator: "|")
            default: return v.testo.map(normale) ?? ""
            }
        }.joined(separator: "|")
        var mancanti: [String] = []
        for riga in righeFonte {
            let parole = riga.split(whereSeparator: { !$0.isLetter }).map { normale(String($0)) }.filter { $0.count >= 4 }
            guard !parole.isEmpty, Regole.periodo(riga) == nil else { continue }
            let trovate = parole.filter { tutto.contains($0) }.count
            if Double(trovate) / Double(parole.count) < 0.7 { mancanti.append(riga.trimmingCharacters(in: .whitespaces)) }
        }
        if !mancanti.isEmpty {
            let campo = ["descrizione", "testo"].first { ordine.contains($0) }
            if let campo {
                var prima = esito[campo]?.testo.map { [$0] } ?? []
                if let p = prima.first, normale(mancanti.joined()).contains(normale(p)) { prima = [] }
                esito[campo] = .testo((prima + mancanti).joined(separator: " "))
                incerti.append(campo)
            } else if ordine.contains("punti") {
                esito["punti"] = .elenco((esito["punti"]?.elenco ?? []) + mancanti.map { .testo($0) })
                incerti.append("punti")
            }
        }
        if esito["inCorso"]?.booleano == true { esito["fine"] = nil }
        if let città = esito["citta"]?.testo {
            for campo in ["datore", "istituto", "ente"] {
                if let e = esito[campo]?.testo, let (resto, c2) = Regole.staccaCittà(e), normale(c2) == normale(città) {
                    esito[campo] = .testo(resto)
                }
            }
        }
        return (esito.filter { !$0.value.èVuoto }, Array(Set(incerti)).sorted())
    }
}
