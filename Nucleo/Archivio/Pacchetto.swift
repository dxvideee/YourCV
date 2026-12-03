import Foundation

public enum ErrorePacchetto: Error, LocalizedError {
    case documentoCorrotto(dettaglio: String)
    public var errorDescription: String? {
        switch self {
        case .documentoCorrotto(let d): return T("Il documento non si legge (%@).", "\(d)")
        }
    }
}

public struct Pacchetto: Equatable, Sendable {
    public static let estensione = "curriculum"
    public let url: URL

    public init(url: URL) { self.url = url }

    public var documentoURL: URL { url.appendingPathComponent("documento.json") }
    public var stileURL: URL { url.appendingPathComponent("stile.json") }
    public var fotoURL: URL { url.appendingPathComponent("foto.jpg") }
    public var versioniURL: URL { url.appendingPathComponent("versioni", isDirectory: true) }
    public var originaliURL: URL { url.appendingPathComponent("originali", isDirectory: true) }
    public var nome: String { url.deletingPathExtension().lastPathComponent }
    public var haFoto: Bool { FileManager.default.fileExists(atPath: fotoURL.path) }
    public var modificato: Date {
        let fm = FileManager.default
        let date = [documentoURL, stileURL, fotoURL].compactMap { (try? fm.attributesOfItem(atPath: $0.path))?[.modificationDate] as? Date }
        return date.max() ?? .distantPast
    }
    public func rimuoviFoto() throws {
        guard haFoto else { return }
        try FileManager.default.trashItem(at: fotoURL, resultingItemURL: nil)
    }

    public static func crea(in url: URL, curriculum: Curriculum) throws -> Pacchetto {
        let p = Pacchetto(url: url)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try p.salva(curriculum)
        return p
    }

    public func salva(_ c: Curriculum) throws {
        try Scrittura.atomica(Migrazioni.codifica.encode(c.documento), in: documentoURL)
        try Scrittura.atomica(Migrazioni.codifica.encode(c.stile), in: stileURL)
    }

    public func carica() throws -> Curriculum {
        let doc: Documento
        do {
            doc = try Migrazioni.leggi(Data(contentsOf: documentoURL))
        } catch let e as ErroreSchema {
            if case .troppoRecente = e { throw e }
            throw ErrorePacchetto.documentoCorrotto(dettaglio: "\(e)")
        } catch {
            throw ErrorePacchetto.documentoCorrotto(dettaglio: "\(error)")
        }
        var stile = Stile()
        if let d = try? Data(contentsOf: stileURL), let s = try? Migrazioni.leggiStile(d) { stile = s }
        return Curriculum(documento: doc, stile: stile)
    }

    public func salvaFoto(_ dati: Data) throws { try Scrittura.atomica(dati, in: fotoURL) }
    public func fotoDati() -> Data? { try? Data(contentsOf: fotoURL) }
}
