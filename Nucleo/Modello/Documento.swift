import Foundation

public struct Voce: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var visibile: Bool
    public var campi: [String: Valore]

    public init(id: UUID = UUID(), visibile: Bool = true, campi: [String: Valore] = [:]) {
        self.id = id
        self.visibile = visibile
        self.campi = campi.filter { !$0.value.èVuoto }
    }

    public subscript(campo: String) -> Valore? { campi[campo] }
    public func testo(_ campo: String, lingua: String = "it") -> String? { campi[campo]?.testo(lingua: lingua) }
    public func flag(_ campo: String) -> Bool { campi[campo]?.booleano ?? false }
    public func data(_ campo: String) -> DataCV? { campi[campo]?.data }
    public func elencoTesti(_ campo: String, lingua: String = "it") -> [String] {
        (campi[campo]?.elenco ?? []).compactMap { $0.testo(lingua: lingua) }
    }
}

public struct Sezione: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var tipo: TipoSezione
    public var titolo: Valore?
    public var visibile: Bool
    public var ordineCronologico: Bool
    public var voci: [Voce]

    public init(id: UUID = UUID(), tipo: TipoSezione, titolo: Valore? = nil, visibile: Bool = true,
                ordineCronologico: Bool = true, voci: [Voce] = []) {
        self.id = id
        self.tipo = tipo
        self.titolo = titolo
        self.visibile = visibile
        self.ordineCronologico = ordineCronologico
        self.voci = voci
    }

    public func titolo(lingua: String = "it") -> String {
        if let t = titolo?.testo(lingua: lingua), !t.isEmpty { return t }
        return TitoliStandard.titolo(tipo, lingua: lingua)
    }

    public func vociOrdinate() -> [Voce] {
        guard ordineCronologico, tipo.haDate else { return voci }
        func chiave(_ v: Voce) -> (Int, DataCV) {
            if v.flag("inCorso") { return (1, v.data("inizio") ?? DataCV(anno: 9999)) }
            let d = v.data("fine") ?? v.data("data") ?? v.data("inizio") ?? DataCV(anno: 0)
            return (0, d)
        }
        return voci.enumerated().sorted { a, b in
            let ka = chiave(a.element), kb = chiave(b.element)
            if ka.0 != kb.0 { return ka.0 > kb.0 }
            if ka.1 != kb.1 { return ka.1 > kb.1 }
            return a.offset < b.offset
        }.map(\.element)
    }
}

public struct Variante: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var nome: String
    public var lingua: String?
    public var tema: String?
    public var sezioniNascoste: [UUID]
    public var vociNascoste: [UUID]
    public var ordineSezioni: [UUID]?
    public var sostituzioni: [String: Valore]

    public init(id: UUID = UUID(), nome: String, lingua: String? = nil, tema: String? = nil) {
        self.id = id; self.nome = nome; self.lingua = lingua; self.tema = tema
        self.sezioniNascoste = []; self.vociNascoste = []; self.ordineSezioni = nil; self.sostituzioni = [:]
    }
}

public struct Documento: Codable, Equatable, Sendable {
    public static let schemaCorrente = 1

    public var schema: Int
    public var id: UUID
    public var lingua: String
    public var paese: String?
    public var sezioni: [Sezione]
    public var varianti: [Variante]

    public init(schema: Int = Documento.schemaCorrente, id: UUID = UUID(), lingua: String = "it",
                paese: String? = nil, sezioni: [Sezione] = [], varianti: [Variante] = []) {
        self.schema = schema; self.id = id; self.lingua = lingua; self.paese = paese; self.sezioni = sezioni; self.varianti = varianti
    }

    public func sezione(_ id: UUID) -> Sezione? { sezioni.first { $0.id == id } }
    public func indiceSezione(_ id: UUID) -> Int? { sezioni.firstIndex { $0.id == id } }
    public func sezione(tipo: TipoSezione) -> Sezione? { sezioni.first { $0.tipo == tipo } }

    public func posizioneVoce(_ id: UUID) -> (sezione: Int, voce: Int)? {
        for (i, s) in sezioni.enumerated() {
            if let j = s.voci.firstIndex(where: { $0.id == id }) { return (i, j) }
        }
        return nil
    }

    public func voce(_ id: UUID) -> (Sezione, Voce)? {
        guard let p = posizioneVoce(id) else { return nil }
        return (sezioni[p.sezione], sezioni[p.sezione].voci[p.voce])
    }

    public func problemiDiStruttura() -> [String] {
        var p: [String] = []
        var visti = Set<UUID>()
        for s in sezioni {
            if !visti.insert(s.id).inserted { p.append("Identificatore ripetuto: sezione \(s.id)") }
            for v in s.voci where !visti.insert(v.id).inserted { p.append("Identificatore ripetuto: voce \(v.id)") }
        }
        if sezioni.filter({ $0.tipo == .intestazione }).count > 1 { p.append("Più di una intestazione") }
        for s in sezioni where s.tipo.èUnica && s.voci.count > 1 { p.append("La sezione «\(s.titolo())» ha più voci") }
        return p
    }
}
