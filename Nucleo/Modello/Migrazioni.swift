import Foundation

public enum ErroreSchema: Error, Equatable, LocalizedError {
    case troppoRecente(Int)
    case illeggibile(String)
    public var errorDescription: String? {
        switch self {
        case .troppoRecente(let n): return T("Il documento è stato creato con una versione più recente (schema %d).", n)
        case .illeggibile(let m): return T("Il documento non si legge: %@", m)
        }
    }
}

public enum Migrazioni {
    public static let codifica: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    public static let decodifica: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    public static func leggi(_ dati: Data) throws -> Documento {
        guard var oggetto = try? JSONSerialization.jsonObject(with: dati) as? [String: Any] else {
            throw ErroreSchema.illeggibile("non è un oggetto JSON")
        }
        let versione = (oggetto["schema"] as? Int) ?? 0
        if versione > Documento.schemaCorrente { throw ErroreSchema.troppoRecente(versione) }
        var n = versione
        while n < Documento.schemaCorrente {
            oggetto = try migra(da: n, oggetto)
            n += 1
        }
        let migrati = try JSONSerialization.data(withJSONObject: oggetto)
        do { return try decodifica.decode(Documento.self, from: migrati) }
        catch { throw ErroreSchema.illeggibile("\(error)") }
    }

    static func migra(da n: Int, _ o: [String: Any]) throws -> [String: Any] {
        var o = o
        switch n {
        case 0:
            o["schema"] = 1
            if o["varianti"] == nil { o["varianti"] = [] }
            if o["lingua"] == nil { o["lingua"] = "it" }
            return o
        default:
            throw ErroreSchema.illeggibile("nessuna migrazione da \(n)")
        }
    }

    public static func leggiStile(_ dati: Data) throws -> Stile {
        do {
            var s = try decodifica.decode(Stile.self, from: dati)
            if Temi.elenco().contains(where: { $0.id == s.tema }) == false { s.tema = "classico" }
            return s
        }
        catch { throw ErroreSchema.illeggibile("stile: \(error)") }
    }
}
