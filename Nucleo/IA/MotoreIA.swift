import Foundation
import FoundationModels

public protocol MotoreIA: Actor {
    func disponibile(attesa: TimeInterval) async -> Bool
    func json(sistema: String, utente: String, schema: [String: Any], temperatura: Double, massimo: Int) async throws -> [String: Any]
    var richieste: Int { get }
    var secondiTotali: Double { get }
}

public extension MotoreIA {
    func disponibile() async -> Bool { await disponibile(attesa: 2) }
    func json(sistema: String, utente: String, schema: [String: Any]) async throws -> [String: Any] {
        try await json(sistema: sistema, utente: utente, schema: schema, temperatura: 0.1, massimo: 1200)
    }
}

extension ClienteIA: MotoreIA {}

public enum SceltaIA {
    public static var attiva: Bool {
        get { UserDefaults.standard.object(forKey: "ia.attiva") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "ia.attiva") }
    }
    public static var motore: String {
        get { UserDefaults.standard.string(forKey: "ia.motore") ?? "apple" }
        set { UserDefaults.standard.set(newValue, forKey: "ia.motore") }
    }
    public static var indirizzoServer: String {
        get { UserDefaults.standard.string(forKey: "ia.server") ?? "http://127.0.0.1:11434/v1" }
        set { UserDefaults.standard.set(newValue, forKey: "ia.server") }
    }

    public static func motoreScelto() -> (any MotoreIA)? {
        guard attiva else { return nil }
        if motore == "server", let u = URL(string: indirizzoServer) { return ClienteIA(indirizzo: u) }
        return IAApple()
    }
}

public actor IAApple: MotoreIA {
    public private(set) var richieste = 0
    public private(set) var secondiTotali: Double = 0

    public init() {}

    public static var motivoIndisponibile: String? {
        switch SystemLanguageModel.default.availability {
        case .available: return nil
        case .unavailable(let r):
            switch r {
            case .deviceNotEligible: return T("Questo Mac non supporta Apple Intelligence.")
            case .appleIntelligenceNotEnabled: return T("Apple Intelligence è disattivata nelle Impostazioni di Sistema.")
            case .modelNotReady: return T("Il modello di Apple Intelligence si sta ancora scaricando.")
            @unknown default: return T("Apple Intelligence non è disponibile.")
            }
        }
    }

    public func disponibile(attesa: TimeInterval) async -> Bool { IAApple.motivoIndisponibile == nil }

    public func json(sistema: String, utente: String, schema: [String: Any], temperatura: Double, massimo: Int) async throws -> [String: Any] {
        let inizio = Date()
        let radice = IAApple.converti(schema, nome: "Risposta")
        let generazione = try GenerationSchema(root: radice, dependencies: [])
        let sessione = LanguageModelSession(instructions: sistema)
        let risposta = try await sessione.respond(to: utente, schema: generazione,
                                                  options: GenerationOptions(temperature: temperatura, maximumResponseTokens: massimo))
        guard let dati = risposta.content.jsonString.data(using: .utf8),
              let oggetto = try JSONSerialization.jsonObject(with: dati) as? [String: Any] else {
            throw ClienteIA.Errore.formato(String(risposta.content.jsonString.prefix(200)))
        }
        richieste += 1
        secondiTotali += Date().timeIntervalSince(inizio)
        return IAApple.pulisci(oggetto) as? [String: Any] ?? oggetto
    }

    static func pulisci(_ v: Any) -> Any {
        if let s = v as? String { return s == "-" ? "" : s }
        if let a = v as? [Any] { return a.map(pulisci) }
        if let o = v as? [String: Any] { return o.mapValues(pulisci) }
        return v
    }

    static func converti(_ s: [String: Any], nome: String) -> DynamicGenerationSchema {
        var tipi: [String] = []
        if let t = s["type"] as? String { tipi = [t] } else if let t = s["type"] as? [String] { tipi = t }
        let tipo = tipi.first { $0 != "null" } ?? "string"
        switch tipo {
        case "object":
            let proprietà = (s["properties"] as? [String: Any]) ?? [:]
            let richieste = Set((s["required"] as? [String]) ?? [])
            let elenco = proprietà.keys.sorted().compactMap { chiave -> DynamicGenerationSchema.Property? in
                guard let sotto = proprietà[chiave] as? [String: Any] else { return nil }
                let facoltativa = !richieste.contains(chiave) || ((sotto["type"] as? [String])?.contains("null") ?? false)
                return DynamicGenerationSchema.Property(name: chiave, description: nil,
                                                        schema: converti(sotto, nome: nome + "_" + chiave), isOptional: facoltativa)
            }
            return DynamicGenerationSchema(name: nome, description: nil, properties: elenco)
        case "array":
            let voci = (s["items"] as? [String: Any]) ?? ["type": "string"]
            return DynamicGenerationSchema(arrayOf: converti(voci, nome: nome + "_voce"))
        case "boolean": return DynamicGenerationSchema(type: Bool.self)
        case "integer": return DynamicGenerationSchema(type: Int.self)
        case "number": return DynamicGenerationSchema(type: Double.self)
        default:
            if let scelte = s["enum"] as? [String], !scelte.isEmpty {
                return DynamicGenerationSchema(name: nome, description: nil, anyOf: scelte.map { $0.isEmpty ? "-" : $0 })
            }
            return DynamicGenerationSchema(type: String.self)
        }
    }
}
