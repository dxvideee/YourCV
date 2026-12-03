import Foundation

public struct Tema: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var nome: String
    public var descrizione: String
    public var disposizione: String
    public var gettoni: [String: Valore]
    public var colonne: [String: [TipoSezione]]
}

public enum ErroreTema: Error, LocalizedError {
    case assente(String)
    public var errorDescription: String? {
        switch self { case .assente(let t): return T("Modello «%@» non trovato.", t) }
    }
}

public enum Temi {
    public static var cartella: URL {
        Bundle.module.resourceURL!.appendingPathComponent("Temi", isDirectory: true)
    }

    public static let incluse = ["classico", "minimal", "moderno", "elegante", "fascia", "ardesia", "tecnico", "pennello"]

    public static func elenco() -> [Tema] {
        let fm = FileManager.default
        let nomi = (try? fm.contentsOfDirectory(atPath: cartella.path)) ?? []
        var temi: [Tema] = []
        for n in nomi where fm.fileExists(atPath: cartella.appendingPathComponent(n).appendingPathComponent("tema.json").path) {
            if let t = try? carica(n) { temi.append(t) }
        }
        return temi.sorted { (incluse.firstIndex(of: $0.id) ?? 99) < (incluse.firstIndex(of: $1.id) ?? 99) }
    }

    public static func carica(_ id: String) throws -> Tema {
        let url = cartella.appendingPathComponent(id).appendingPathComponent("tema.json")
        guard let dati = try? Data(contentsOf: url) else { throw ErroreTema.assente(id) }
        return try JSONDecoder().decode(Tema.self, from: dati)
    }

    public static func css(_ id: String) -> String {
        (try? String(contentsOf: cartella.appendingPathComponent(id).appendingPathComponent("tema.css"), encoding: .utf8)) ?? ""
    }

    public static var cssBase: String {
        (try? String(contentsOf: cartella.appendingPathComponent("base/base.css"), encoding: .utf8)) ?? ""
    }

    public static var scriptImpagina: String {
        (try? String(contentsOf: cartella.appendingPathComponent("base/impagina.js"), encoding: .utf8)) ?? ""
    }

    public static func risolvi(_ tema: Tema, _ stile: Stile) -> GettoniRisolti {
        var v = Gettoni.predefiniti.merging(tema.gettoni) { _, t in t }
        v["disposizione"] = .testo(tema.disposizione)
        for (k, valore) in stile.gettoni { v[k] = valore }
        return GettoniRisolti(valori: v)
    }
}
