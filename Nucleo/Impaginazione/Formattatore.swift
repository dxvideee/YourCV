import Foundation

public struct Etichette: Sendable {
    public let lingua: String
    public init(lingua: String) { self.lingua = lingua }
    func t(_ s: String) -> String { TL(s, lingua) }

    static let mesi: [String: [String]] = [
        "it": ["Gennaio", "Febbraio", "Marzo", "Aprile", "Maggio", "Giugno", "Luglio", "Agosto", "Settembre", "Ottobre", "Novembre", "Dicembre"],
        "en": ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"],
        "es": ["Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio", "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"],
        "fr": ["Janvier", "Février", "Mars", "Avril", "Mai", "Juin", "Juillet", "Août", "Septembre", "Octobre", "Novembre", "Décembre"],
        "de": ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"],
    ]
    public var nomiMesi: [String] { Etichette.mesi[lingua] ?? Etichette.mesi["en"]! }

    public var inCorso: String { t("in corso") }
    public var email: String { t("Email") }
    public var telefono: String { t("Telefono") }
    public var indirizzo: String { t("Indirizzo") }
    public var sito: String { t("Sito") }
    public var nascita: String { t("Data di nascita") }
    public var nazionalita: String { t("Nazionalità") }
    public var patente: String { t("Patente") }
    public var trasferte: String { t("Disponibile a trasferte") }
    public var voto: String { t("Voto") }
    public var tesi: String { t("Tesi") }
    public var indirizzoStudio: String { t("Indirizzo di studio") }
    public var competenze: String { t("Competenze") }
    public var tecnologie: String { t("Tecnologie") }
    public var scadenza: String { t("scade") }
    public var ore: String { t("ore") }
    public var madrelingua: String { t("Madrelingua") }
    public var codice: String { t("Codice") }

    public func tipoLavoro(_ id: String) -> String? {
        switch id {
        case "tirocinio": return t("Tirocinio")
        case "partTime": return t("Part-time")
        case "volontariato": return t("Volontariato")
        case "freelance": return "Freelance"
        default: return nil
        }
    }

    public func livello(_ id: String) -> String { id == "madrelingua" ? madrelingua : id }
}

public enum Formattatore {
    public static func data(_ d: DataCV, formato: String, lingua: String) -> String {
        let mesi = Etichette(lingua: lingua).nomiMesi
        switch formato {
        case "aaaa":
            return String(d.anno)
        case "Mese aaaa":
            if let g = d.giorno, let m = d.mese, (1...12).contains(m) {
                let mese = ["en", "de"].contains(lingua) ? mesi[m - 1] : mesi[m - 1].lowercased()
                return lingua == "en" ? "\(mese) \(g), \(d.anno)" : (lingua == "de" ? "\(g). \(mese) \(d.anno)" : "\(g) \(mese) \(d.anno)")
            }
            if let m = d.mese, (1...12).contains(m) { return "\(mesi[m - 1]) \(d.anno)" }
            return String(d.anno)
        default:
            if let g = d.giorno, let m = d.mese { return String(format: "%02d/%02d/%d", g, m, d.anno) }
            if let m = d.mese { return String(format: "%02d/%d", m, d.anno) }
            return String(d.anno)
        }
    }

    public static func periodo(inizio: DataCV?, fine: DataCV?, inCorso: Bool, formato: String, lingua: String) -> String? {
        let e = Etichette(lingua: lingua)
        let i = inizio.map { data($0, formato: formato, lingua: lingua) }
        let f = inCorso ? e.inCorso : fine.map { data($0, formato: formato, lingua: lingua) }
        switch (i, f) {
        case let (i?, f?): return i == f ? i : "\(i) – \(f)"
        case let (i?, nil): return i
        case let (nil, f?): return f
        default: return nil
        }
    }

    public static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }

    public static func inLinea(_ s: String) -> String {
        var t = escape(s)
        func sostituisci(_ modello: String, _ con: String) {
            guard let re = try? NSRegularExpression(pattern: modello) else { return }
            t = re.stringByReplacingMatches(in: t, range: NSRange(t.startIndex..., in: t), withTemplate: con)
        }
        sostituisci(#"\[([^\]]+)\]\((https?://[^\s)]+)\)"#, #"<a href="$2">$1</a>"#)
        sostituisci(#"\*\*([^*]+)\*\*"#, "<b>$1</b>")
        sostituisci(#"(?<![*\w])\*([^*\n]+)\*(?![*\w])"#, "<i>$1</i>")
        return t
    }

    public static func paragrafi(_ s: String) -> String {
        s.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            .map { "<p>\(inLinea($0).replacingOccurrences(of: "\n", with: "<br>"))</p>" }.joined()
    }

    public static func sintesiURL(_ url: String) -> String {
        var s = url
        for p in ["https://www.", "http://www.", "https://", "http://"] where s.hasPrefix(p) { s.removeFirst(p.count); break }
        if s.hasSuffix("/") { s.removeLast() }
        return s
    }
}
