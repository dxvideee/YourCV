import Foundation

public enum Lingue {
    public static let supportate = ["it", "en", "es", "fr", "de"]
    public static let nomi: [String: String] = ["it": "Italiano", "en": "English", "es": "Español", "fr": "Français", "de": "Deutsch"]

    public static func nomeInFrase(_ codice: String) -> String {
        Locale(identifier: interfaccia).localizedString(forLanguageCode: codice) ?? codice
    }

    public static var sistema: String {
        let globali = UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)
        let delMac = globali?["AppleLanguages"] as? [String] ?? Locale.preferredLanguages
        for l in delMac {
            let codice = String(l.prefix(2)).lowercased()
            if supportate.contains(codice) { return codice }
        }
        return "en"
    }

    private static let blocco = NSLock()
    nonisolated(unsafe) private static var _interfaccia: String = sistema
    public static var interfaccia: String {
        get { blocco.lock(); defer { blocco.unlock() }; return _interfaccia }
        set { blocco.lock(); _interfaccia = supportate.contains(newValue) ? newValue : sistema; blocco.unlock() }
    }

    public static let tabella: [String: [String: String]] = {
        guard let url = Bundle.module.url(forResource: "traduzioni", withExtension: "json", subdirectory: "Traduzioni"),
              let dati = try? Data(contentsOf: url),
              let t = try? JSONDecoder().decode([String: [String: String]].self, from: dati) else { return [:] }
        return t
    }()

    public static func traduci(_ testo: String, _ lingua: String) -> String {
        if lingua != "it", let t = tabella[testo]?[lingua] { return t }
        if let i = testo.firstIndex(of: "|") { return String(testo[..<i]) }
        return testo
    }

    public static func mancanti(_ chiavi: [String], lingua: String) -> [String] {
        chiavi.filter { tabella[$0]?[lingua] == nil }
    }
}

public func T(_ testo: String) -> String { Lingue.traduci(testo, Lingue.interfaccia) }

public func T(_ testo: String, _ argomenti: CVarArg...) -> String {
    String(format: Lingue.traduci(testo, Lingue.interfaccia), locale: Locale(identifier: Lingue.interfaccia), arguments: argomenti)
}

public func TL(_ testo: String, _ lingua: String) -> String { Lingue.traduci(testo, lingua) }
