import Foundation

public struct DataCV: Codable, Equatable, Hashable, Comparable, Sendable {
    public var anno: Int
    public var mese: Int?
    public var giorno: Int?

    public init(anno: Int, mese: Int? = nil, giorno: Int? = nil) {
        self.anno = anno
        self.mese = mese
        self.giorno = giorno
    }

    public static func < (a: DataCV, b: DataCV) -> Bool {
        (a.anno, a.mese ?? 0, a.giorno ?? 0) < (b.anno, b.mese ?? 0, b.giorno ?? 0)
    }
}

public enum Valore: Equatable, Sendable {
    case testo(String)
    case numero(Double)
    case booleano(Bool)
    case data(DataCV)
    case elenco([Valore])
    case oggetto([String: Valore])
    case tradotto([String: String])

    public static let lingueNote: Set<String> = ["it", "en", "fr", "de", "es", "pt"]
}

extension Valore: Codable {
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let b = try? c.decode(Bool.self) { self = .booleano(b); return }
        if let n = try? c.decode(Double.self) { self = .numero(n); return }
        if let s = try? c.decode(String.self) { self = .testo(s); return }
        if let a = try? c.decode([Valore].self) { self = .elenco(a); return }
        let o = try c.decode([String: Valore].self)
        let chiavi = Set(o.keys)
        if !chiavi.isEmpty, chiavi.isSubset(of: ["anno", "mese", "giorno"]), case .numero(let anno)? = o["anno"] {
            var mese: Int?
            var giorno: Int?
            if case .numero(let m)? = o["mese"] { mese = Int(m) }
            if case .numero(let g)? = o["giorno"] { giorno = Int(g) }
            self = .data(DataCV(anno: Int(anno), mese: mese, giorno: giorno))
            return
        }
        if !chiavi.isEmpty, chiavi.isSubset(of: Valore.lingueNote) {
            var t: [String: String] = [:]
            var tutti = true
            for (k, v) in o { if case .testo(let s) = v { t[k] = s } else { tutti = false } }
            if tutti { self = .tradotto(t); return }
        }
        self = .oggetto(o)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .testo(let s): try c.encode(s)
        case .numero(let n):
            if n == n.rounded(), abs(n) < 1e15 { try c.encode(Int(n)) } else { try c.encode(n) }
        case .booleano(let b): try c.encode(b)
        case .data(let d): try c.encode(d)
        case .elenco(let a): try c.encode(a)
        case .oggetto(let o): try c.encode(o)
        case .tradotto(let t): try c.encode(t)
        }
    }
}

extension Valore: ExpressibleByStringLiteral, ExpressibleByBooleanLiteral, ExpressibleByIntegerLiteral,
    ExpressibleByFloatLiteral, ExpressibleByArrayLiteral, ExpressibleByDictionaryLiteral {
    public init(stringLiteral value: String) { self = .testo(value) }
    public init(booleanLiteral value: Bool) { self = .booleano(value) }
    public init(integerLiteral value: Int) { self = .numero(Double(value)) }
    public init(floatLiteral value: Double) { self = .numero(value) }
    public init(arrayLiteral elements: Valore...) { self = .elenco(elements) }
    public init(dictionaryLiteral elements: (String, Valore)...) {
        self = .oggetto(Dictionary(uniqueKeysWithValues: elements))
    }
}

public extension Valore {
    func testo(lingua: String = "it") -> String? {
        switch self {
        case .testo(let s): return s
        case .tradotto(let t): return t[lingua] ?? t["it"] ?? t.values.sorted().first
        case .numero(let n): return n == n.rounded() ? String(Int(n)) : String(n)
        default: return nil
        }
    }

    var testo: String? { testo(lingua: "it") }
    var booleano: Bool? { if case .booleano(let b) = self { return b } else { return nil } }
    var numero: Double? { if case .numero(let n) = self { return n } else { return nil } }
    var data: DataCV? { if case .data(let d) = self { return d } else { return nil } }
    var elenco: [Valore]? { if case .elenco(let a) = self { return a } else { return nil } }
    var oggetto: [String: Valore]? { if case .oggetto(let o) = self { return o } else { return nil } }

    var èVuoto: Bool {
        switch self {
        case .testo(let s): return s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .elenco(let a): return a.isEmpty
        case .oggetto(let o): return o.isEmpty
        case .tradotto(let t): return t.values.allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        default: return false
        }
    }
}
