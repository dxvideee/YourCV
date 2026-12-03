import Foundation

public actor ClienteIA {
    public static let indirizzoPredefinito = URL(string: "http://127.0.0.1:11434/v1")!

    public let indirizzo: URL
    public private(set) var modello: String?
    public private(set) var ultimaDurata: Double = 0
    public private(set) var richieste = 0
    public private(set) var secondiTotali: Double = 0

    public init(indirizzo: URL = ClienteIA.indirizzoPredefinito, modello: String? = nil) {
        self.indirizzo = indirizzo
        self.modello = modello
    }

    public enum Errore: Error, LocalizedError {
        case nonRaggiungibile, risposta(String), formato(String)
        public var errorDescription: String? {
            switch self {
            case .nonRaggiungibile: return T("L'IA locale non risponde.")
            case .risposta(let s): return T("L'IA locale ha risposto con un errore: %@", s)
            case .formato(let s): return T("Risposta dell'IA non valida: %@", s)
            }
        }
    }

    public func disponibile(attesa: TimeInterval = 2) async -> Bool {
        var req = URLRequest(url: indirizzo.appendingPathComponent("models"))
        req.timeoutInterval = attesa
        guard let (dati, risp) = try? await URLSession.shared.data(for: req),
              (risp as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: dati) as? [String: Any],
              let elenco = json["data"] as? [[String: Any]] else { return false }
        if modello == nil { modello = elenco.first?["id"] as? String }
        return true
    }

    public func json(sistema: String, utente: String, schema: [String: Any], temperatura: Double = 0.1,
                     massimo: Int = 1200) async throws -> [String: Any] {
        if modello == nil { _ = await disponibile() }
        let corpo: [String: Any] = [
            "model": modello ?? "locale",
            "temperature": temperatura,
            "max_tokens": massimo,
            "chat_template_kwargs": ["enable_thinking": false],
            "messages": [["role": "system", "content": sistema], ["role": "user", "content": utente]],
            "response_format": ["type": "json_schema", "json_schema": ["name": "risposta", "schema": schema]],
        ]
        var req = URLRequest(url: indirizzo.appendingPathComponent("chat/completions"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: corpo)
        req.timeoutInterval = 180

        let inizio = Date()
        var ultimoErrore: Error = Errore.nonRaggiungibile
        for tentativo in 0..<4 {
            if tentativo > 0 { try await Task.sleep(nanoseconds: UInt64(3_000_000_000 * tentativo)) }
            try Task.checkCancellation()
            do {
                let (dati, risp) = try await URLSession.shared.data(for: req)
                let codice = (risp as? HTTPURLResponse)?.statusCode ?? 0
                guard codice == 200 else {
                    ultimoErrore = Errore.risposta(String(decoding: dati.prefix(200), as: UTF8.self))
                    continue
                }
                guard let json = try JSONSerialization.jsonObject(with: dati) as? [String: Any],
                      let scelte = json["choices"] as? [[String: Any]],
                      let messaggio = scelte.first?["message"] as? [String: Any],
                      let testo = messaggio["content"] as? String
                else { throw Errore.formato("senza contenuto") }
                guard let oggetto = try JSONSerialization.jsonObject(with: Data(testo.utf8)) as? [String: Any]
                else { throw Errore.formato(String(testo.prefix(200))) }
                ultimaDurata = Date().timeIntervalSince(inizio)
                richieste += 1
                secondiTotali += ultimaDurata
                return oggetto
            } catch let e as URLError where e.code == .cannotConnectToHost || e.code == .timedOut || e.code == .networkConnectionLost {
                ultimoErrore = Errore.nonRaggiungibile
            }
        }
        throw ultimoErrore
    }
}
