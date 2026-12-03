import Foundation

public struct StandardPaese: Identifiable, Equatable, Sendable {
    public enum Consiglio: String, Sendable { case consigliata, ammessa, sconsigliata }

    public let id: String
    public let nome: String
    public let lingua: String
    public let formato: FormatoPagina
    public let foto: Consiglio
    public let dataNascita: Consiglio
    public let nazionalita: Consiglio
    public let consenso: Bool
    public let pagineJunior: Int
    public let pagineMassime: Int
    public let profiloAtteso: Bool
    public let formatoDate: String
    public let nomeDocumento: String

    public static let tutti: [StandardPaese] = [
        StandardPaese(id: "IT", nome: "Italia", lingua: "it", formato: .a4, foto: .ammessa, dataNascita: .ammessa, nazionalita: .ammessa,
                      consenso: true, pagineJunior: 1, pagineMassime: 2, profiloAtteso: false, formatoDate: "mm/aaaa", nomeDocumento: "CV"),
        StandardPaese(id: "EU", nome: "Europa (Europass)", lingua: "en", formato: .a4, foto: .ammessa, dataNascita: .ammessa, nazionalita: .ammessa,
                      consenso: false, pagineJunior: 2, pagineMassime: 3, profiloAtteso: false, formatoDate: "mm/aaaa", nomeDocumento: "CV"),
        StandardPaese(id: "US", nome: "Stati Uniti", lingua: "en", formato: .letter, foto: .sconsigliata, dataNascita: .sconsigliata,
                      nazionalita: .sconsigliata, consenso: false, pagineJunior: 1, pagineMassime: 2, profiloAtteso: true,
                      formatoDate: "Mese aaaa", nomeDocumento: "Resume"),
        StandardPaese(id: "CA", nome: "Canada", lingua: "en", formato: .letter, foto: .sconsigliata, dataNascita: .sconsigliata,
                      nazionalita: .sconsigliata, consenso: false, pagineJunior: 1, pagineMassime: 2, profiloAtteso: true,
                      formatoDate: "Mese aaaa", nomeDocumento: "Resume"),
        StandardPaese(id: "GB", nome: "Regno Unito", lingua: "en", formato: .a4, foto: .sconsigliata, dataNascita: .sconsigliata,
                      nazionalita: .sconsigliata, consenso: false, pagineJunior: 1, pagineMassime: 2, profiloAtteso: true,
                      formatoDate: "Mese aaaa", nomeDocumento: "CV"),
        StandardPaese(id: "IE", nome: "Irlanda", lingua: "en", formato: .a4, foto: .sconsigliata, dataNascita: .sconsigliata,
                      nazionalita: .ammessa, consenso: false, pagineJunior: 1, pagineMassime: 2, profiloAtteso: true,
                      formatoDate: "Mese aaaa", nomeDocumento: "CV"),
        StandardPaese(id: "DE", nome: "Germania", lingua: "de", formato: .a4, foto: .consigliata, dataNascita: .ammessa, nazionalita: .ammessa,
                      consenso: false, pagineJunior: 1, pagineMassime: 2, profiloAtteso: false, formatoDate: "mm/aaaa", nomeDocumento: "Lebenslauf"),
        StandardPaese(id: "FR", nome: "Francia", lingua: "fr", formato: .a4, foto: .ammessa, dataNascita: .sconsigliata, nazionalita: .ammessa,
                      consenso: false, pagineJunior: 1, pagineMassime: 2, profiloAtteso: true, formatoDate: "mm/aaaa", nomeDocumento: "CV"),
        StandardPaese(id: "ES", nome: "Spagna", lingua: "es", formato: .a4, foto: .ammessa, dataNascita: .ammessa, nazionalita: .ammessa,
                      consenso: false, pagineJunior: 1, pagineMassime: 2, profiloAtteso: false, formatoDate: "mm/aaaa", nomeDocumento: "CV"),
    ]

    public static func di(_ id: String?) -> StandardPaese {
        tutti.first { $0.id == id } ?? tutti[0]
    }

    public static var delSistema: StandardPaese {
        if let r = Locale.current.region?.identifier, let p = tutti.first(where: { $0.id == r }) { return p }
        switch Lingue.sistema {
        case "en": return di("US")
        case "de": return di("DE")
        case "fr": return di("FR")
        case "es": return di("ES")
        default: return di("IT")
        }
    }
}
