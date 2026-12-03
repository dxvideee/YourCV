import Foundation

public enum Stringi {
    public static func passo(_ c: Curriculum) -> Operazione? {
        guard let tema = try? Temi.carica(c.stile.tema) else { return nil }
        let g = Temi.risolvi(tema, c.stile)
        guard let cambi = Gettoni.stringi(g) else { return nil }
        return .gruppo("Stringi", cambi.keys.sorted().map { .impostaGettone($0, cambi[$0]) })
    }

    public struct Esito: Sendable {
        public var curriculum: Curriculum
        public var passi: Int
        public var pagine: Int
    }

    @MainActor
    public static func fino(_ c: Curriculum, pagine voluto: Int = 1, foto: Data? = nil) async throws -> Esito {
        var cur = c
        var passi = 0
        var pagine = try await MotorePagina.renderizza(cur, foto: foto).misura.pagine
        while pagine > voluto, let op = passo(cur) {
            try cur.applica(op)
            passi += 1
            pagine = try await MotorePagina.renderizza(cur, foto: foto).misura.pagine
        }
        return Esito(curriculum: cur, passi: passi, pagine: pagine)
    }
}
