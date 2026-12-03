import Foundation

public struct Persona: Equatable, Identifiable, Sendable {
    public var id: String { nome }
    public let nome: String
    public let url: URL
}

public struct Archivio: Sendable {
    public let radice: URL

    public init(radice: URL) { self.radice = radice }

    public static var predefinito: Archivio {
        let documenti = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let nuova = documenti.appendingPathComponent("YourCV", isDirectory: true)
        let vecchia = documenti.appendingPathComponent("Curriculum Archivio", isDirectory: true)
        let fm = FileManager.default
        if !fm.fileExists(atPath: nuova.path), fm.fileExists(atPath: vecchia.path) { try? fm.moveItem(at: vecchia, to: nuova) }
        return Archivio(radice: nuova)
    }

    public func tutti() -> [Pacchetto] {
        var elenco = elencaCartelle(radice).filter { $0.pathExtension == Pacchetto.estensione }.map(Pacchetto.init)
        for cartella in elencaCartelle(radice) where cartella.pathExtension != Pacchetto.estensione {
            elenco += elencaCartelle(cartella).filter { $0.pathExtension == Pacchetto.estensione }.map(Pacchetto.init)
        }
        return elenco.sorted { $0.modificato > $1.modificato }
    }

    public func crea(_ nome: String, contenuto: Curriculum) throws -> Pacchetto {
        try FileManager.default.createDirectory(at: radice, withIntermediateDirectories: true)
        return try Pacchetto.crea(in: urlLibero(nome, in: radice), curriculum: contenuto)
    }

    func urlLibero(_ nome: String, in cartella: URL, escluso: URL? = nil) -> URL {
        let pulito = Archivio.nomeFile(nome)
        var url = cartella.appendingPathComponent("\(pulito).\(Pacchetto.estensione)", isDirectory: true)
        var n = 2
        while FileManager.default.fileExists(atPath: url.path), url.standardizedFileURL != escluso?.standardizedFileURL {
            url = cartella.appendingPathComponent("\(pulito) \(n).\(Pacchetto.estensione)", isDirectory: true)
            n += 1
        }
        return url
    }

    public static func nomeFile(_ s: String) -> String {
        let t = s.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
        return t.isEmpty ? "CV" : String(t.prefix(80))
    }

    public func rinomina(_ p: Pacchetto, in nome: String) throws -> Pacchetto {
        let dest = urlLibero(nome, in: p.url.deletingLastPathComponent(), escluso: p.url)
        if dest.standardizedFileURL == p.url.standardizedFileURL { return p }
        try FileManager.default.moveItem(at: p.url, to: dest)
        return Pacchetto(url: dest)
    }

    public func duplica(_ p: Pacchetto) throws -> Pacchetto {
        let dest = urlLibero(T("%@ copia", p.nome), in: p.url.deletingLastPathComponent())
        try FileManager.default.copyItem(at: p.url, to: dest)
        return Pacchetto(url: dest)
    }

    public func cestina(_ p: Pacchetto) throws {
        let fm = FileManager.default
        try fm.trashItem(at: p.url, resultingItemURL: nil)
        let genitore = p.url.deletingLastPathComponent()
        if genitore.standardizedFileURL != radice.standardizedFileURL,
           elencaCartelle(genitore).isEmpty,
           ((try? fm.contentsOfDirectory(atPath: genitore.path)) ?? []).allSatisfy({ $0.hasPrefix(".") }) {
            try? fm.trashItem(at: genitore, resultingItemURL: nil)
        }
    }

    private func elencaCartelle(_ url: URL) -> [URL] {
        let fm = FileManager.default
        let elementi = (try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isDirectoryKey],
                                                    options: [.skipsHiddenFiles])) ?? []
        return elementi.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    public func persone() -> [Persona] {
        elencaCartelle(radice).filter { $0.pathExtension != Pacchetto.estensione }
            .map { Persona(nome: $0.lastPathComponent, url: $0) }
    }

    public func curriculum(di persona: Persona) -> [Pacchetto] {
        elencaCartelle(persona.url).filter { $0.pathExtension == Pacchetto.estensione }.map(Pacchetto.init)
    }

    @discardableResult
    public func creaPersona(_ nome: String) throws -> Persona {
        let url = radice.appendingPathComponent(nome, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return Persona(nome: nome, url: url)
    }

    public func creaCurriculum(_ nome: String, di persona: Persona, contenuto: Curriculum) throws -> Pacchetto {
        var url = persona.url.appendingPathComponent("\(nome).\(Pacchetto.estensione)", isDirectory: true)
        var n = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = persona.url.appendingPathComponent("\(nome) \(n).\(Pacchetto.estensione)", isDirectory: true)
            n += 1
        }
        return try Pacchetto.crea(in: url, curriculum: contenuto)
    }
}
