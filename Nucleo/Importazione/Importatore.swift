import Foundation

public struct EsitoImportazione: Sendable {
    public var curriculum: Curriculum
    public var foto: Data?
    public var incerti: [String]
    public var avvisi: [String]
    public var impianto: Impianto
    public var usataIA: Bool
    public var richiesteIA: Int
    public var secondiIA: Double
}

public struct ResocontoImportazione: Codable, Equatable, Sendable {
    public var file: String
    public var data: Date
    public var incerti: [String]
    public var avvisi: [String]
    public var usataIA: Bool
    public var confermato: Bool
}

public enum Importatore {
    public static let estensioni: Set<String> = Set(["pdf"]).union(LettoreAltri.estensioniTesto).union(LettoreAltri.estensioniImmagine)

    public typealias Avanzamento = @Sendable (_ passo: String, _ frazione: Double) -> Void

    public static func importa(_ url: URL, ia: (any MotoreIA)?, avanzamento: Avanzamento? = nil) async throws -> EsitoImportazione {
        avanzamento?(T("Lettura"), 0.02)
        let file: FileLetto = url.pathExtension.lowercased() == "pdf" ? try LettorePDF.leggi(url) : try LettoreAltri.leggi(url)
        let impianto = Analisi.impianto(file)
        var usaIA = false
        if let ia { usaIA = await ia.disponibile() }

        var sezioni: [Sezione] = []
        var incerti: [String] = []
        var avvisi = file.avvisi
        var colonne: [String: String] = [:]

        var righeContatti: [String] = []
        var testa: [String] = []
        for r in impianto.intestazione {
            if sembraContatto(r.testo) { righeContatti.append(r.testo) } else { testa.append(r.testo) }
        }
        var nome = impianto.nome
        if nome.isEmpty, let i = testa.firstIndex(where: { $0.split(separator: " ").count <= 4 && !$0.contains(where: \.isNumber) }) {
            nome = [testa.remove(at: i)]
        }
        var campiTesta: [String: Valore] = [:]
        let idTesta = UUID()
        if nome.count >= 2 {
            campiTesta["nome"] = .testo(Regole.nomeProprio(nome[0]))
            campiTesta["cognome"] = .testo(Regole.nomeProprio(nome.dropFirst().joined(separator: " ")))
        } else if let n = nome.first {
            let parole = n.split(separator: " ").map(String.init)
            campiTesta["nome"] = .testo(Regole.nomeProprio(parole.dropLast().joined(separator: " ")))
            campiTesta["cognome"] = .testo(Regole.nomeProprio(parole.last ?? ""))
            if parole.count > 2 { incerti.append("\(idTesta)/nome") }
        }
        if let t = testa.first { campiTesta["titolo"] = .testo(Regole.maiuscoleNormali(t)) }
        if testa.count > 1 { campiTesta["sottotitolo"] = .testo(Regole.maiuscoleNormali(testa.dropFirst().joined(separator: " "))) }
        if file.foto != nil { campiTesta["foto"] = .booleano(true) }
        sezioni.append(Sezione(tipo: .intestazione, voci: [Voce(id: idTesta, campi: campiTesta)]))

        let totale = max(impianto.blocchi.count, 1)
        for (n, blocco) in impianto.blocchi.enumerated() {
            avanzamento?(blocco.titolo, 0.1 + 0.85 * Double(n) / Double(totale))
            let titolo: Valore? = Sinonimi.èStandard(blocco.titolo, blocco.tipo)
                ? nil : .testo(Regole.maiuscoleNormali(blocco.titolo))
            var voci: [Voce] = []
            switch blocco.tipo {
            case .profilo:
                voci = [Voce(campi: ["testo": .testo(Analisi.unisci(blocco.righe.map(\.testo)))])]
            case .contatti:
                var incertiC: [String] = []
                let campi = Regole.contatti(righeContatti + blocco.righe.map(\.testo), incerti: &incertiC, avvisi: &avvisi)
                righeContatti.removeAll()
                let v = Voce(campi: campi)
                incerti += incertiC.map { "\(v.id)/\($0)" }
                voci = [v]
            case .lingue:
                voci = Regole.lingue(blocco.righe).map { Voce(campi: $0) }
            case .competenze:
                voci = Regole.competenze(blocco.righe).map { Voce(campi: $0) }
            case .interessi:
                voci = blocco.righe.flatMap { Regole.separaElementi(Regole.senzaSegno($0.testo).testo) }.map { Voce(campi: ["nome": .testo($0.prefix(1).uppercased() + $0.dropFirst())]) }
            case .referenze:
                voci = [Voce(campi: ["testo": .testo(Analisi.unisci(blocco.righe.map(\.testo)))])]
            default:
                for gruppo in Regole.voci(blocco.righe) {
                    var campi = Regole.voceGenerica(blocco.tipo, titolo: gruppo.titolo, righe: gruppo.righe)
                    let id = UUID()
                    if usaIA, let ia, StrutturaIA.serve(blocco.tipo, regole: campi, righe: gruppo.righe) {
                        let fonte = ([gruppo.titolo].compactMap { $0 } + gruppo.righe).joined(separator: "\n")
                        do {
                            let dallIA = try await StrutturaIA.voce(blocco.tipo, sezione: blocco.titolo, testo: fonte, ia: ia)
                            let (fusi, dubbi) = StrutturaIA.fondi(regole: campi, ia: dallIA, fonte: fonte, tipo: blocco.tipo)
                            campi = fusi
                            incerti += dubbi.map { "\(id)/\($0)" }
                        } catch {
                            avvisi.append(T("IA non disponibile per «%@»: lette con le sole regole", gruppo.titolo ?? blocco.titolo))
                        }
                    }
                    voci.append(Voce(id: id, campi: campi))
                }
            }
            let s = Sezione(tipo: blocco.tipo, titolo: titolo, ordineCronologico: false, voci: voci.filter { !$0.campi.isEmpty })
            colonne[s.id.uuidString] = blocco.colonna == 0 ? "principale" : "laterale"
            if !s.voci.isEmpty || blocco.tipo == .profilo { sezioni.append(s) }
        }

        if !righeContatti.isEmpty {
            var incertiC: [String] = []
            let v = Voce(campi: Regole.contatti(righeContatti, incerti: &incertiC, avvisi: &avvisi))
            incerti += incertiC.map { "\(v.id)/\($0)" }
            sezioni.insert(Sezione(tipo: .contatti, voci: [v]), at: 1)
        }
        if let c = impianto.consenso {
            sezioni.append(Sezione(tipo: .consenso, voci: [Voce(campi: ["testo": .testo(c)])]))
        }
        for b in impianto.blocchi where b.tipo == .personalizzata {
            avvisi.append(T("Sezione «%@» non riconosciuta: importata come sezione personalizzata", b.titolo))
        }
        avanzamento?(T("Fatto"), 1)

        let richieste = usaIA ? (await ia?.richieste ?? 0) : 0
        let secondi = usaIA ? (await ia?.secondiTotali ?? 0) : 0
        var stile = Stile()
        stile.colonne = impianto.colonne >= 2 ? colonne : [:]
        if impianto.colonne >= 2 { stile.tema = file.foto != nil ? "pennello" : "moderno" }
        return EsitoImportazione(
            curriculum: Curriculum(documento: Documento(sezioni: sezioni), stile: stile),
            foto: file.foto, incerti: incerti, avvisi: avvisi, impianto: impianto,
            usataIA: usaIA, richiesteIA: richieste, secondiIA: secondi
        )
    }

    static func sembraContatto(_ s: String) -> Bool {
        let t = s.lowercased()
        if t.contains("@") || t.contains("linkedin") || t.contains("github") || t.hasPrefix("www.") || t.hasPrefix("http") { return true }
        if s.filter(\.isNumber).count >= 8 { return true }
        if t.range(of: #"^(via|viale|piazza|corso|strada|località)\s"#, options: .regularExpression) != nil { return true }
        return false
    }

    public static func salva(_ esito: EsitoImportazione, originale: URL, in cartella: URL) throws -> Pacchetto {
        let p = try Pacchetto.crea(in: cartella, curriculum: esito.curriculum)
        try allega(esito, originale: originale, a: p)
        return p
    }

    public static func allega(_ esito: EsitoImportazione, originale: URL, a p: Pacchetto) throws {
        if let f = esito.foto { try p.salvaFoto(f) }
        try FileManager.default.createDirectory(at: p.originaliURL, withIntermediateDirectories: true)
        let copia = p.originaliURL.appendingPathComponent(originale.lastPathComponent)
        if !FileManager.default.fileExists(atPath: copia.path) { try FileManager.default.copyItem(at: originale, to: copia) }
        try p.salvaResoconto(ResocontoImportazione(file: originale.lastPathComponent, data: Date(), incerti: esito.incerti,
                                                   avvisi: esito.avvisi, usataIA: esito.usataIA, confermato: false))
    }

    public static func nomePersona(_ c: Curriculum) -> String? {
        guard let v = c.documento.sezione(tipo: .intestazione)?.voci.first else { return nil }
        let n = [v.testo("nome"), v.testo("cognome")].compactMap { $0 }.joined(separator: " ").trimmingCharacters(in: .whitespaces)
        return n.isEmpty ? nil : n
    }
}

public extension Pacchetto {
    var resocontoURL: URL { url.appendingPathComponent("importazione.json") }

    func resoconto() -> ResocontoImportazione? {
        guard let d = try? Data(contentsOf: resocontoURL) else { return nil }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return try? dec.decode(ResocontoImportazione.self, from: d)
    }

    func salvaResoconto(_ r: ResocontoImportazione) throws {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        try Scrittura.atomica(enc.encode(r), in: resocontoURL)
    }
}
