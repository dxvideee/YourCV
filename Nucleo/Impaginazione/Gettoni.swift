import Foundation

public struct DefinizioneGettone: Sendable {
    public enum Tipo: Sendable {
        case scelta([Opzione])
        case numero(minimo: Double, massimo: Double, passo: Double, unità: String)
        case colore
    }
    public let id: String
    public let etichetta: String
    public let tipo: Tipo
}

public struct CoppiaCaratteri: Sendable {
    public let id: String
    public let nome: String
    public let titoli: String
    public let testo: String
    public let pesoTitoli: Int
}

public enum Gettoni {
    public static let coppie: [CoppiaCaratteri] = [
        CoppiaCaratteri(id: "serif-inter", nome: "Serif e Inter", titoli: "Inter", testo: "Source Serif 4", pesoTitoli: 600),
        CoppiaCaratteri(id: "serif", nome: "Source Serif", titoli: "Source Serif 4", testo: "Source Serif 4", pesoTitoli: 600),
        CoppiaCaratteri(id: "inter", nome: "Inter", titoli: "Inter", testo: "Inter", pesoTitoli: 600),
        CoppiaCaratteri(id: "poppins", nome: "Poppins", titoli: "Poppins", testo: "Poppins", pesoTitoli: 600),
        CoppiaCaratteri(id: "poppins-bebas", nome: "Bebas Neue e Poppins", titoli: "Bebas Neue", testo: "Poppins", pesoTitoli: 400),
        CoppiaCaratteri(id: "manrope", nome: "Manrope", titoli: "Manrope", testo: "Manrope", pesoTitoli: 700),
        CoppiaCaratteri(id: "garamond", nome: "EB Garamond", titoli: "EB Garamond", testo: "EB Garamond", pesoTitoli: 600),
        CoppiaCaratteri(id: "playfair-dmsans", nome: "Playfair e DM Sans", titoli: "Playfair Display", testo: "DM Sans", pesoTitoli: 700),
        CoppiaCaratteri(id: "dmsans", nome: "DM Sans", titoli: "DM Sans", testo: "DM Sans", pesoTitoli: 700),
    ]

    public static let disposizioni = [
        Opzione("una-colonna", "Una colonna"), Opzione("barra-laterale", "Barra laterale"),
        Opzione("due-colonne", "Due colonne"), Opzione("compatta", "Compatta"),
    ]

    public static let definizioni: [DefinizioneGettone] = [
        .init(id: "disposizione", etichetta: "Disposizione", tipo: .scelta(disposizioni)),
        .init(id: "coppiaCaratteri", etichetta: "Caratteri", tipo: .scelta(coppie.map { Opzione($0.id, $0.nome) })),
        .init(id: "corpo", etichetta: "Corpo del testo", tipo: .numero(minimo: 9, massimo: 11, passo: 0.5, unità: "pt")),
        .init(id: "accento", etichetta: "Accento", tipo: .colore),
        .init(id: "colore", etichetta: "Testo", tipo: .colore),
        .init(id: "sfondo", etichetta: "Sfondo", tipo: .colore),
        .init(id: "densita", etichetta: "Densità", tipo: .scelta([Opzione("compatta", "Compatta"), Opzione("normale", "Normale"), Opzione("ariosa", "Ariosa")])),
        .init(id: "margini", etichetta: "Margini", tipo: .numero(minimo: 24, massimo: 64, passo: 2, unità: "pt")),
        .init(id: "titoloCaso", etichetta: "Titoli di sezione", tipo: .scelta([Opzione("maiuscolo", "Maiuscolo"), Opzione("maiuscoletto", "Maiuscoletto"), Opzione("normale", "Normale")])),
        .init(id: "titoloDecorazione", etichetta: "Decorazione dei titoli", tipo: .scelta([Opzione("filetto", "Filetto"), Opzione("barra", "Barra"), Opzione("pennello", "Pennello"), Opzione("senza", "Nessuna")])),
        .init(id: "posizioneDate", etichetta: "Date", tipo: .scelta([Opzione("destra", "A destra"), Opzione("sotto", "Sotto"), Opzione("sinistra", "A sinistra")])),
        .init(id: "formaPunti", etichetta: "Punti elenco", tipo: .scelta([Opzione("disco", "Pallino"), Opzione("trattino", "Trattino"), Opzione("quadrato", "Quadrato")])),
        .init(id: "foto", etichetta: "Foto", tipo: .scelta([Opzione("no", "Nessuna"), Opzione("cerchio", "Cerchio"), Opzione("ovale", "Ovale"), Opzione("quadrato", "Quadrato")])),
        .init(id: "formatoDate", etichetta: "Formato delle date", tipo: .scelta([Opzione("mm/aaaa", "03/2025"), Opzione("Mese aaaa", "Marzo 2025"), Opzione("aaaa", "2025")])),
        .init(id: "latoBarra", etichetta: "Lato della barra", tipo: .scelta([Opzione("sinistra", "Sinistra"), Opzione("destra", "Destra")])),
        .init(id: "fotoDimensione", etichetta: "Dimensione della foto", tipo: .numero(minimo: 70, massimo: 130, passo: 5, unità: "%")),
        .init(id: "icone", etichetta: "Icone dei contatti", tipo: .scelta([Opzione("si", "Sì"), Opzione("no", "No")])),
        .init(id: "pagine", etichetta: "Pagine", tipo: .scelta([Opzione("libere", "Libere"), Opzione("1", "1"), Opzione("2", "2"), Opzione("3", "3")])),
    ]

    public static let predefiniti: [String: Valore] = ["fotoDimensione": 100, "icone": "si", "latoBarra": "sinistra", "pagine": "libere"]

    public static func definizione(_ id: String) -> DefinizioneGettone? { definizioni.first { $0.id == id } }

    public static func lateraliPredefinite(_ disposizione: String) -> [TipoSezione] {
        switch disposizione {
        case "barra-laterale": return [.contatti, .lingue, .competenze, .certificazioni, .corsi, .interessi]
        case "due-colonne": return [.formazione, .competenze, .lingue, .certificazioni, .corsi, .premi, .interessi]
        default: return []
        }
    }

    public static func stringi(_ g: GettoniRisolti) -> [String: Valore]? {
        var cambi: [String: Valore] = [:]
        switch g.testo("densita") {
        case "ariosa": cambi["densita"] = "normale"
        case "normale": cambi["densita"] = "compatta"
        default: break
        }
        let corpo = g.numero("corpo")
        if corpo - 0.5 >= 9 - 0.001 { cambi["corpo"] = .numero(corpo - 0.5) }
        let margini = g.numero("margini")
        if cambi.isEmpty, margini - 2 >= 28 { cambi["margini"] = .numero(margini - 2) }
        return cambi.isEmpty ? nil : cambi
    }
}

public struct GettoniRisolti: Equatable, Sendable {
    public var valori: [String: Valore]

    public func testo(_ id: String) -> String { valori[id]?.testo ?? "" }
    public func numero(_ id: String) -> Double { valori[id]?.numero ?? 0 }
    public var disposizione: String { testo("disposizione") }
    public var coppia: CoppiaCaratteri { Gettoni.coppie.first { $0.id == testo("coppiaCaratteri") } ?? Gettoni.coppie[0] }
}
