import Foundation

public struct FormatoPagina: Codable, Equatable, Hashable, Sendable {
    public var id: String
    public var larghezza: Double
    public var altezza: Double
    public static let a4 = FormatoPagina(id: "A4", larghezza: 595.276, altezza: 841.89)
    public static let letter = FormatoPagina(id: "Letter", larghezza: 612, altezza: 792)
    public static let tutti = [a4, letter]
}

public struct Stile: Codable, Equatable, Sendable {
    public var tema: String
    public var gettoni: [String: Valore]
    public var colonne: [String: String]
    public var cssAvanzato: String?
    public var formato: FormatoPagina

    public init(tema: String = "classico", gettoni: [String: Valore] = [:], colonne: [String: String] = [:],
                cssAvanzato: String? = nil, formato: FormatoPagina = .a4) {
        self.tema = tema; self.gettoni = gettoni; self.colonne = colonne; self.cssAvanzato = cssAvanzato; self.formato = formato
    }
}

public struct Curriculum: Codable, Equatable, Sendable {
    public var documento: Documento
    public var stile: Stile
    public init(documento: Documento, stile: Stile = Stile()) { self.documento = documento; self.stile = stile }
}
