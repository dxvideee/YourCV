import Foundation

public struct RigaBlocco: Equatable, Sendable {
    public var testo: String
    public var sottotitolo: Bool
    public var daOCR: Bool
}

public struct BloccoLetto: Equatable, Sendable {
    public var titolo: String
    public var tipo: TipoSezione
    public var righe: [RigaBlocco]
    public var colonna: Int
}

public struct Impianto: Equatable, Sendable {
    public var nome: [String]
    public var intestazione: [RigaBlocco]
    public var blocchi: [BloccoLetto]
    public var consenso: String?
    public var colonne: Int
}

public enum Analisi {
    public static func impianto(_ file: FileLetto) -> Impianto {
        var righe = file.righe.filter { !$0.testo.isEmpty }
        let altezzaPagina = file.pagine.map(\.height).max() ?? 842

        func alto(_ r: RigaLetta) -> CGFloat { r.rect.maxY - CGFloat(r.pagina) * (altezzaPagina + 50) }
        func basso(_ r: RigaLetta) -> CGFloat { r.rect.minY - CGFloat(r.pagina) * (altezzaPagina + 50) }

        let corpoTesto = corpoPrevalente(righe)

        var consenso: [RigaLetta] = []
        let semi = righe.indices.filter { èConsenso(righe[$0].testo) }
        if !semi.isEmpty {
            var presi = Set(semi)
            var cambiato = true
            while cambiato {
                cambiato = false
                for i in righe.indices where !presi.contains(i) {
                    let r = righe[i]
                    for j in presi {
                        let s = righe[j]
                        let vicine = abs(alto(r) - basso(s)) < s.rect.height * 0.9 || abs(basso(r) - alto(s)) < s.rect.height * 0.9
                        if s.pagina == r.pagina, vicine, abs(r.corpo - s.corpo) < max(2, s.corpo * 0.3),
                           r.rect.minX < s.rect.maxX, r.rect.maxX > s.rect.minX {
                            presi.insert(i); cambiato = true; break
                        }
                    }
                }
            }
            consenso = presi.map { righe[$0] }.sorted { alto($0) > alto($1) }
            righe = righe.indices.filter { !presi.contains($0) }.map { righe[$0] }
        }

        let soglia = corpoTesto * 1.6
        let corpoMassimo = righe.filter { !$0.daOCR }.map(\.corpo).max() ?? 0
        var nome: [RigaLetta] = []
        if corpoMassimo >= corpoTesto * 2.2 {
            nome = righe.filter { $0.pagina == 0 && abs($0.corpo - corpoMassimo) < 1 && !$0.daOCR }
        }
        let nomeSet = Set(nome.map(\.rect.debugDescription))
        func èTitolo(_ r: RigaLetta) -> Bool {
            if nomeSet.contains(r.rect.debugDescription) { return false }
            let breve = r.testo.split(separator: " ").count <= 6
            if r.corpo >= soglia && !r.daOCR && breve { return true }
            return breve && Sinonimi.tipo(r.testo, esatto: true) != nil && (r.corpo >= corpoTesto || èMaiuscolo(r.testo))
        }
        var titoli = righe.filter(èTitolo).sorted { alto($0) > alto($1) }
        var uniti: [RigaLetta] = []
        for t in titoli {
            if let u = uniti.last, u.pagina == t.pagina, abs(u.corpo - t.corpo) < 1, abs(u.rect.minX - t.rect.minX) < 8,
               basso(u) - alto(t) < t.corpo * 0.6, Sinonimi.tipo(u.testo, esatto: true) == nil {
                uniti[uniti.count - 1].testo += " " + t.testo
                uniti[uniti.count - 1].rect = u.rect.union(t.rect)
            } else { uniti.append(t) }
        }
        titoli = uniti
        let insiemeTitoli = Set(righe.filter(èTitolo).map(\.rect.debugDescription))
        var corpo = righe.filter { !insiemeTitoli.contains($0.rect.debugDescription) && !nomeSet.contains($0.rect.debugDescription) }

        var inizi: [CGFloat] = []
        for x in titoli.map(\.rect.minX).sorted() {
            if let u = inizi.last, x - u < 30 { continue }
            inizi.append(x)
        }
        if inizi.isEmpty { inizi = [0] }
        func colonna(_ r: RigaLetta) -> Int {
            var c = 0
            for (i, x) in inizi.enumerated() where r.rect.minX + 12 >= x { c = i }
            return c
        }

        var blocchi: [(titolo: RigaLetta, righe: [RigaLetta])] = titoli.map { ($0, []) }
        var intestazione: [RigaLetta] = []
        let altoPrimoTitolo = titoli.map(alto).max() ?? -.infinity
        for r in corpo.sorted(by: { alto($0) > alto($1) }) {
            let c = colonna(r)
            let candidati = blocchi.indices.filter { colonna(blocchi[$0].titolo) == c && alto(blocchi[$0].titolo) >= alto(r) - 2 }
            if let i = candidati.min(by: { alto(blocchi[$0].titolo) < alto(blocchi[$1].titolo) }) {
                blocchi[i].righe.append(r)
            } else if r.pagina == 0, alto(r) > altoPrimoTitolo - 4 || titoli.isEmpty {
                intestazione.append(r)
            } else if let i = blocchi.indices.last(where: { alto(blocchi[$0].titolo) >= alto(r) }) {
                blocchi[i].righe.append(r)
            } else {
                intestazione.append(r)
            }
        }
        corpo.removeAll()

        let ordinati = blocchi.sorted { a, b in
            if a.titolo.pagina != b.titolo.pagina { return a.titolo.pagina < b.titolo.pagina }
            let ca = colonna(a.titolo), cb = colonna(b.titolo)
            if ca != cb { return ca < cb }
            return alto(a.titolo) > alto(b.titolo)
        }

        let letti = ordinati.map { b -> BloccoLetto in
            let tipo = Sinonimi.tipo(b.titolo.testo, esatto: false) ?? .personalizzata
            return BloccoLetto(titolo: b.titolo.testo, tipo: tipo,
                               righe: righeConSottotitoli(b.righe, corpoTesto: corpoTesto, alto: alto, basso: basso),
                               colonna: colonna(b.titolo))
        }
        let testa = righeConSottotitoli(intestazione.sorted { alto($0) > alto($1) }, corpoTesto: corpoTesto, alto: alto, basso: basso)
        return Impianto(
            nome: nome.sorted { alto($0) > alto($1) }.map(\.testo),
            intestazione: testa,
            blocchi: letti,
            consenso: consenso.isEmpty ? nil : Consenso.normalizzato(unisci(consenso.map(\.testo))),
            colonne: inizi.count
        )
    }

    static func righeConSottotitoli(_ righe: [RigaLetta], corpoTesto: Double,
                                    alto: (RigaLetta) -> CGFloat, basso: (RigaLetta) -> CGFloat) -> [RigaBlocco] {
        var esito: [RigaBlocco] = []
        var precedente: RigaLetta?
        for r in righe.sorted(by: { alto($0) > alto($1) }) {
            let parole = r.testo.split(separator: " ").count
            let sotto = (!r.daOCR && r.corpo >= corpoTesto * 1.04 && r.corpo < corpoTesto * 1.6)
                || (èMaiuscolo(r.testo) && parole <= 8 && r.testo.count >= 3)
                || (r.testo.hasSuffix(":") && parole <= 5)
            if sotto, let p = precedente, let u = esito.last, u.sottotitolo,
               abs(p.corpo - r.corpo) < 0.6, basso(p) - alto(r) < CGFloat(r.corpo) * 0.3, !p.testo.hasSuffix(":") {
                esito[esito.count - 1].testo += " " + r.testo
            } else {
                esito.append(RigaBlocco(testo: r.testo, sottotitolo: sotto, daOCR: r.daOCR))
            }
            precedente = r
        }
        return esito
    }

    static func corpoPrevalente(_ righe: [RigaLetta]) -> Double {
        let vere = righe.filter { !$0.daOCR }
        var conteggi: [Double: Int] = [:]
        for r in (vere.isEmpty ? righe : vere) { conteggi[(r.corpo * 2).rounded() / 2, default: 0] += r.testo.count }
        return conteggi.max { $0.value < $1.value }?.key ?? 11
    }

    static func èConsenso(_ s: String) -> Bool {
        let t = s.lowercased()
        return t.contains("autorizzo il trattamento") || t.contains("196/2003") || t.contains("2016/679")
            || t.contains("d.lgs") || t.contains("dlgs") || (t.contains("gdpr") && t.contains("dati"))
    }

    static func èMaiuscolo(_ s: String) -> Bool {
        let lettere = s.unicodeScalars.filter { CharacterSet.letters.contains($0) }
        guard lettere.count >= 2 else { return false }
        return String(String.UnicodeScalarView(lettere)) == String(String.UnicodeScalarView(lettere)).uppercased()
    }

    public static func unisci(_ righe: [String]) -> String {
        var testo = ""
        for r in righe {
            let riga = r.trimmingCharacters(in: .whitespaces)
            guard !riga.isEmpty else { continue }
            if testo.isEmpty { testo = riga; continue }
            if let ultimo = testo.last, ultimo == "-" || ultimo == "\u{00AD}",
               testo.dropLast().last?.isLetter == true, riga.first?.isLowercase == true {
                testo.removeLast()
                testo += riga
            } else {
                testo += " " + riga
            }
        }
        return testo
    }
}

public enum Sinonimi {
    static let tabella: [(TipoSezione, [String])] = [
        (.profilo, ["su di me", "profilo", "profilo professionale", "chi sono", "presentazione", "sommario", "obiettivo", "obiettivi",
                    "about me", "profile", "summary", "about"]),
        (.contatti, ["contatti", "recapiti", "informazioni personali", "dati personali", "info personali", "contact", "contacts",
                     "personal information", "personal details"]),
        (.esperienze, ["esperienze lavorative", "esperienza lavorativa", "esperienze professionali", "esperienza professionale",
                       "esperienze", "esperienza", "lavoro", "work experience", "professional experience", "experience", "employment"]),
        (.formazione, ["formazione", "istruzione", "istruzione e formazione", "studi", "percorso di studi", "titoli di studio",
                       "education", "academic background"]),
        (.lingue, ["lingue", "lingue straniere", "competenze linguistiche", "conoscenze linguistiche", "languages", "language skills"]),
        (.certificazioni, ["certificazioni", "certificati", "attestati", "certifications", "certificates"]),
        (.competenze, ["competenze", "competenze tecniche", "competenze digitali", "competenze informatiche", "conoscenze informatiche",
                       "abilità", "capacità", "skills", "technical skills", "hard skills", "soft skills"]),
        (.progetti, ["progetti", "progetti personali", "projects", "personal projects"]),
        (.corsi, ["corsi", "corsi di formazione", "courses", "training"]),
        (.volontariato, ["volontariato", "volunteering", "volunteer experience"]),
        (.premi, ["premi", "riconoscimenti", "premi e riconoscimenti", "awards", "honors"]),
        (.pubblicazioni, ["pubblicazioni", "publications"]),
        (.interessi, ["interessi", "hobby", "hobbies", "passioni", "interests", "tempo libero"]),
        (.referenze, ["referenze", "references"]),
    ]

    static func normale(_ s: String) -> String {
        s.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "it"))
            .replacingOccurrences(of: "&", with: " e ")
            .components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }.joined(separator: " ")
    }

    public static func tipo(_ titolo: String, esatto: Bool) -> TipoSezione? {
        let t = normale(titolo)
        guard !t.isEmpty else { return nil }
        for (tipo, nomi) in tabella where nomi.contains(where: { normale($0) == t }) { return tipo }
        if esatto { return nil }
        let tutti = tabella.flatMap { tipo, nomi in nomi.map { (tipo, normale($0)) } }.sorted { $0.1.count > $1.1.count }
        if let m = tutti.first(where: { t.hasPrefix($0.1 + " ") }) { return m.0 }
        if let m = tutti.first(where: { (" " + t + " ").contains(" " + $0.1 + " ") }) { return m.0 }
        return nil
    }

    public static func èStandard(_ titolo: String, _ tipo: TipoSezione) -> Bool {
        let t = normale(titolo)
        return normale(TitoliStandard.titolo(tipo, lingua: "it")) == t || normale(TitoliStandard.titolo(tipo, lingua: "en")) == t
    }
}

public enum Consenso {
    public static let standard = [
        "Autorizzo il trattamento dei dati personali contenuti nel mio curriculum vitae in base al D.Lgs. 196/2003, integrato con le modifiche introdotte dal D.Lgs. 101/2018, e all'art. 13 del GDPR (Regolamento UE 2016/679).",
        "Autorizzo il trattamento dei dati personali contenuti nel mio curriculum vitae in base all'art. 13 del D.Lgs. 196/2003 e all'art. 13 del Regolamento UE 2016/679 relativo alla protezione delle persone fisiche con riguardo al trattamento dei dati personali.",
        "Autorizzo il trattamento dei miei dati personali ai sensi del Regolamento UE 2016/679 (GDPR) e del D.Lgs. 196/2003.",
    ]
    public static let predefinito = standard[0]

    public static func normalizzato(_ letto: String) -> String {
        let n = LettorePDF.normale(letto)
        let migliore = standard.map { ($0, LettorePDF.somiglianza(LettorePDF.normale($0), n)) }.max { $0.1 < $1.1 }
        if let m = migliore, m.1 >= 0.9 { return m.0 }
        return letto
    }
}
