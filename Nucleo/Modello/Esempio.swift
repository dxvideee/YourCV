import Foundation

public enum Esempio {
    static func uid(_ gruppo: Int, _ n: Int) -> UUID {
        UUID(uuidString: String(format: "00000000-0000-4000-8000-%04d%08d", gruppo, n))!
    }

    static func voce(_ g: Int, _ n: Int, _ campi: [String: Valore]) -> Voce {
        Voce(id: uid(g, n), campi: campi)
    }

    public static func curriculum(tema: String = "classico") -> Curriculum {
        var sezioni: [Sezione] = []
        func sez(_ g: Int, _ tipo: TipoSezione, titolo: String? = nil, ordine: Bool = true, _ voci: [Voce]) {
            sezioni.append(Sezione(id: uid(g, 0), tipo: tipo, titolo: titolo.map { .testo($0) }, ordineCronologico: ordine, voci: voci))
        }

        sez(1, .intestazione, [voce(1, 1, [
            "nome": "Elena", "cognome": "Brambilla", "titolo": "Sviluppatrice software junior",
            "sottotitolo": "Laureanda in Informatica", "foto": true,
        ])])
        sez(2, .contatti, [voce(2, 1, [
            "email": "elena.brambilla@example.com", "telefono": "+39 011 5550142",
            "via": "Via dei Tigli 12", "cap": "10100", "citta": "Torino", "provincia": "TO", "paese": "Italia",
            "soloCitta": true,
            "linkedin": "https://www.linkedin.com/in/elena-brambilla-esempio",
            "github": "https://github.com/elena-esempio",
            "dataNascita": .data(DataCV(anno: 2002, mese: 5, giorno: 14)),
        ])])
        sez(3, .profilo, [voce(3, 1, [
            "testo": "Studentessa di Informatica con **esperienza pratica** in sviluppo web e test del software. Lavoro con metodo e curiosità, in autonomia o in *gruppo*, e mi piace trasformare un problema vago in una soluzione chiara.",
        ])])
        sez(4, .esperienze, [
            voce(4, 1, [
                "ruolo": "Tirocinante sviluppatrice", "datore": "Officine Digitali Srl", "citta": "Torino",
                "tipo": "tirocinio", "inizio": .data(DataCV(anno: 2026, mese: 3)), "inCorso": true,
                "punti": ["Componenti web in TypeScript per il portale clienti",
                          "Test automatici: controlli manuali ridotti del 30%"],
                "competenze": ["TypeScript", "React", "Git"],
            ]),
            voce(4, 2, [
                "ruolo": "Addetta al supporto tecnico", "datore": "Copisteria Rapida", "citta": "Torino",
                "tipo": "partTime", "inizio": .data(DataCV(anno: 2023, mese: 6)), "fine": .data(DataCV(anno: 2025, mese: 12)),
                "descrizione": "Assistenza su stampanti, reti e documenti digitali.",
            ]),
        ])
        sez(5, .formazione, [
            voce(5, 1, [
                "titolo": "Laurea triennale in Informatica", "istituto": "Università di Esempio", "citta": "Torino",
                "inizio": .data(DataCV(anno: 2022, mese: 10)), "inCorso": true, "voto": "Media 28/30",
            ]),
            voce(5, 2, [
                "titolo": "Diploma di liceo scientifico", "istituto": "Liceo Scientifico Esempio", "citta": "Torino",
                "inizio": .data(DataCV(anno: 2017, mese: 9)), "fine": .data(DataCV(anno: 2022, mese: 7)), "voto": "92/100",
            ]),
        ])
        sez(6, .competenze, [
            voce(6, 1, ["gruppo": "Sviluppo", "elementi": [
                ["nome": "TypeScript"], ["nome": "Python", "livello": "buono"], ["nome": "Java"], ["nome": "SQL"],
            ]]),
            voce(6, 2, ["gruppo": "Strumenti", "elementi": [
                ["nome": "Git"], ["nome": "Linux"], ["nome": "Docker", "livello": "base"],
            ]]),
        ])
        sez(7, .lingue, ordine: false, [
            voce(7, 1, ["lingua": "Italiano", "livello": "madrelingua"]),
            voce(7, 2, ["lingua": "Inglese", "livello": "B2", "certificazione": "Cambridge FCE", "ente": "Cambridge", "anno": .data(DataCV(anno: 2021))]),
        ])
        sez(8, .certificazioni, [voce(8, 1, [
            "nome": "Certified Scrum Fundamentals", "ente": "Scrum Esempio", "data": .data(DataCV(anno: 2025, mese: 4)),
        ])])
        sez(9, .progetti, [voce(9, 1, [
            "nome": "Gestionale per biblioteca", "ruolo": "Autrice", "inizio": .data(DataCV(anno: 2025, mese: 1)),
            "fine": .data(DataCV(anno: 2025, mese: 6)),
            "descrizione": "Applicazione web per il prestito dei libri.",
        ])])
        sez(10, .corsi, [voce(10, 1, [
            "nome": "Reti di calcolatori", "ente": "Accademia Esempio", "data": .data(DataCV(anno: 2024, mese: 7)), "ore": 40,
        ])])
        sez(11, .volontariato, [voce(11, 1, [
            "ruolo": "Volontaria", "ente": "Banco Alimentare Esempio", "citta": "Torino",
            "inizio": .data(DataCV(anno: 2021, mese: 9)), "fine": .data(DataCV(anno: 2023, mese: 5)),
            "descrizione": "Raccolta e distribuzione di generi alimentari.",
        ])])
        sez(12, .premi, [voce(12, 1, [
            "nome": "Borsa di studio per merito", "ente": "Università di Esempio", "data": .data(DataCV(anno: 2024, mese: 11)),
        ])])
        sez(13, .pubblicazioni, [voce(13, 1, [
            "titolo": "Test automatici nei piccoli progetti web", "sede": "Rivista Esempio di Informatica",
            "data": .data(DataCV(anno: 2025, mese: 9)),
        ])])
        sez(14, .interessi, ordine: false, [
            voce(14, 1, ["nome": "Arrampicata"]), voce(14, 2, ["nome": "Fotografia"]), voce(14, 3, ["nome": "Scacchi"]),
        ])
        sez(15, .referenze, [voce(15, 1, ["testo": "Disponibili su richiesta."])])
        sez(16, .personalizzata, titolo: "Altre informazioni", [voce(16, 1, [
            "titolo": "Disponibilità", "testo": "Immediata, anche per brevi trasferte.",
        ])])
        sez(17, .consenso, [voce(17, 1, [
            "testo": "Autorizzo il trattamento dei dati personali contenuti nel presente curriculum vitae in base al D.Lgs. 196/2003, integrato con le modifiche introdotte dal D.Lgs. 101/2018, e all'art. 13 del GDPR (Regolamento UE 2016/679).",
        ])])

        let doc = Documento(id: uid(0, 1), sezioni: sezioni)
        return Curriculum(documento: doc, stile: Stile(tema: tema))
    }

    public static func lungo(tema: String = "classico") -> Curriculum {
        var c = curriculum(tema: tema)
        let datori = ["Studio Aurora", "Rete Verde Coop", "Bottega Digitale", "Laboratorio Nord", "Agenzia Ponente", "Cantiere Web",
                      "Officina Dati", "Fondazione Esempio", "Atelier Software", "Consorzio Alpi"]
        if let i = c.documento.sezioni.firstIndex(where: { $0.tipo == .esperienze }) {
            for (k, d) in datori.enumerated() {
                let anno = 2025 - k
                c.documento.sezioni[i].voci.append(Voce(id: uid(40, k), campi: [
                    "ruolo": .testo("Collaboratrice \(k + 1)"), "datore": .testo(d), "citta": "Torino", "tipo": "tempoPieno",
                    "inizio": .data(DataCV(anno: anno - 1, mese: 2)), "fine": .data(DataCV(anno: anno - 1, mese: 11)),
                    "descrizione": "Attività di sviluppo e manutenzione di applicazioni interne, con revisione del codice e documentazione.",
                    "punti": [.testo("Riduzione dei tempi di rilascio da due settimane a tre giorni"),
                              .testo("Formazione di due nuovi colleghi sugli strumenti del gruppo"),
                              .testo("Automazione dei controlli di qualità, fase \(k + 1)")],
                ]))
            }
        }
        return c
    }
}

public enum ModelliIniziali {
    public static let testoConsenso = "Autorizzo il trattamento dei dati personali contenuti nel presente curriculum vitae in base al D.Lgs. 196/2003, integrato con le modifiche introdotte dal D.Lgs. 101/2018, e all'art. 13 del GDPR (Regolamento UE 2016/679)."

    public static func iniziaDaZero(tema: String = "classico", paese: StandardPaese = StandardPaese.di("IT"), lingua: String? = nil,
                                    nome: String = "", cognome: String = "") -> Curriculum {
        func s(_ tipo: TipoSezione, voci: [Voce] = []) -> Sezione { Sezione(tipo: tipo, voci: voci) }
        func uno(_ campi: [String: Valore] = [:]) -> [Voce] { [Voce(campi: campi)] }
        var intestazione: [String: Valore] = ["nome": .testo(nome), "cognome": .testo(cognome)]
        if paese.foto != .sconsigliata { intestazione["foto"] = true }
        var sezioni = [
            s(.intestazione, voci: uno(intestazione)),
            s(.contatti, voci: uno()),
            s(.profilo, voci: uno()),
            s(.esperienze), s(.formazione), s(.competenze), s(.lingue),
        ]
        if paese.consenso { sezioni.append(s(.consenso, voci: uno(["testo": .testo(testoConsenso)]))) }
        var stile = Stile(tema: tema, formato: paese.formato)
        stile.gettoni["formatoDate"] = .testo(paese.formatoDate)
        if paese.foto == .sconsigliata { stile.gettoni["foto"] = "no" }
        return Curriculum(documento: Documento(lingua: lingua ?? paese.lingua, paese: paese.id, sezioni: sezioni), stile: stile)
    }
}
