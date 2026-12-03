import Foundation

public enum TipoSezione: String, Codable, CaseIterable, Sendable {
    case intestazione, contatti, profilo, esperienze, formazione, competenze, lingue, certificazioni
    case progetti, corsi, volontariato, premi, pubblicazioni, interessi, referenze, personalizzata, consenso

    public var èUnica: Bool {
        switch self {
        case .intestazione, .contatti, .profilo, .consenso: return true
        default: return false
        }
    }

    public var haDate: Bool {
        switch self {
        case .esperienze, .formazione, .certificazioni, .progetti, .corsi, .volontariato, .premi, .pubblicazioni: return true
        default: return false
        }
    }

    public var simbolo: String {
        switch self {
        case .intestazione: return "person.crop.rectangle"
        case .contatti: return "at"
        case .profilo: return "text.alignleft"
        case .esperienze: return "briefcase"
        case .formazione: return "graduationcap"
        case .competenze: return "wrench.and.screwdriver"
        case .lingue: return "globe"
        case .certificazioni: return "checkmark.seal"
        case .progetti: return "hammer"
        case .corsi: return "book"
        case .volontariato: return "hands.and.sparkles"
        case .premi: return "rosette"
        case .pubblicazioni: return "doc.text"
        case .interessi: return "heart"
        case .referenze: return "person.2"
        case .personalizzata: return "square.and.pencil"
        case .consenso: return "lock.shield"
        }
    }
}

public struct Opzione: Equatable, Sendable {
    public let valore: String
    public let etichetta: String
    public init(_ valore: String, _ etichetta: String) { self.valore = valore; self.etichetta = etichetta }
}

public enum Precisione: Sendable { case anno, mese, giorno }

public indirect enum Genere: Sendable {
    case testo, testoLungo, testoRicco, email, telefono, url, numero
    case data(Precisione)
    case scelta([Opzione])
    case booleano
    case elencoTesti
    case elenco([Campo])
}

public struct Campo: Sendable {
    public let id: String
    public let etichetta: String
    public let genere: Genere
    public let visibileSe: (campo: String, valore: Bool)?

    public init(_ id: String, _ etichetta: String, _ genere: Genere = .testo, visibileSe: (campo: String, valore: Bool)? = nil) {
        self.id = id; self.etichetta = etichetta; self.genere = genere; self.visibileSe = visibileSe
    }
}

public enum Schema {
    public static let tipiLavoro = [
        Opzione("tempoPieno", "Tempo pieno"), Opzione("partTime", "Part-time"), Opzione("tirocinio", "Tirocinio"),
        Opzione("volontariato", "Volontariato"), Opzione("freelance", "Freelance"),
    ]
    public static let livelliQCER = [
        Opzione("madrelingua", "Madrelingua"), Opzione("C2", "C2"), Opzione("C1", "C1"), Opzione("B2", "B2"),
        Opzione("B1", "B1"), Opzione("A2", "A2"), Opzione("A1", "A1"),
    ]
    public static let formeFoto = [
        Opzione("tema", "Come il tema"), Opzione("cerchio", "Cerchio"), Opzione("ovale", "Ovale"), Opzione("quadrato", "Quadrato"),
    ]

    private static func periodo(_ prefisso: String = "") -> [Campo] {
        [
            Campo("inizio", "Inizio", .data(.mese)),
            Campo("inCorso", "In corso", .booleano),
            Campo("fine", "Fine", .data(.mese), visibileSe: ("inCorso", false)),
        ]
    }

    public static func campi(_ tipo: TipoSezione) -> [Campo] {
        switch tipo {
        case .intestazione:
            return [
                Campo("nome", "Nome|persona"), Campo("cognome", "Cognome"), Campo("titolo", "Titolo professionale"),
                Campo("sottotitolo", "Sottotitolo"),
                Campo("foto", "Foto", .booleano),
                Campo("fotoForma", "Forma", .scelta(formeFoto), visibileSe: ("foto", true)),
            ]
        case .contatti:
            return [
                Campo("email", "Email", .email), Campo("telefono", "Telefono", .telefono),
                Campo("via", "Via"), Campo("cap", "CAP"), Campo("citta", "Città"), Campo("provincia", "Provincia"),
                Campo("paese", "Paese"), Campo("soloCitta", "Mostra solo la città", .booleano),
                Campo("sito", "Sito", .url), Campo("linkedin", "LinkedIn", .url), Campo("github", "GitHub", .url),
                Campo("altriLink", "Altri link", .elenco([Campo("etichetta", "Etichetta"), Campo("url", "Indirizzo", .url)])),
                Campo("dataNascita", "Data di nascita", .data(.giorno)), Campo("nazionalita", "Nazionalità"),
                Campo("patente", "Patente"), Campo("trasferte", "Disponibile a trasferte", .booleano),
            ]
        case .profilo, .consenso:
            return [Campo("testo", "Testo", .testoRicco)]
        case .esperienze:
            return [
                Campo("ruolo", "Ruolo"), Campo("datore", "Datore di lavoro"), Campo("citta", "Città"),
                Campo("tipo", "Tipo", .scelta(tipiLavoro)),
            ] + periodo() + [
                Campo("descrizione", "Descrizione", .testoRicco),
                Campo("punti", "Punti", .elencoTesti),
                Campo("competenze", "Competenze", .elencoTesti),
            ]
        case .formazione:
            return [
                Campo("titolo", "Titolo di studio"), Campo("istituto", "Istituto"), Campo("citta", "Città"),
            ] + periodo() + [
                Campo("voto", "Voto"), Campo("indirizzo", "Indirizzo di studio"), Campo("tesi", "Tesi o progetto"),
                Campo("punti", "Punti", .elencoTesti),
            ]
        case .competenze:
            return [
                Campo("gruppo", "Gruppo"),
                Campo("elementi", "Competenze", .elenco([Campo("nome", "Nome"), Campo("livello", "Livello")])),
            ]
        case .lingue:
            return [
                Campo("lingua", "Lingua"), Campo("livello", "Livello", .scelta(livelliQCER)),
                Campo("certificazione", "Certificazione"), Campo("ente", "Ente"), Campo("anno", "Anno", .data(.anno)),
            ]
        case .certificazioni:
            return [
                Campo("nome", "Nome"), Campo("ente", "Ente"), Campo("data", "Data", .data(.mese)),
                Campo("scadenza", "Scadenza", .data(.mese)), Campo("codice", "Codice o indirizzo di verifica"),
            ]
        case .progetti:
            return [Campo("nome", "Nome"), Campo("ruolo", "Ruolo")] + periodo() + [
                Campo("descrizione", "Descrizione", .testoRicco),
                Campo("tecnologie", "Tecnologie", .elencoTesti), Campo("link", "Link", .url),
            ]
        case .corsi:
            return [
                Campo("nome", "Nome"), Campo("ente", "Ente"), Campo("data", "Data", .data(.mese)),
                Campo("ore", "Durata in ore", .numero),
            ]
        case .volontariato:
            return [Campo("ruolo", "Ruolo"), Campo("ente", "Ente"), Campo("citta", "Città")] + periodo() + [
                Campo("descrizione", "Descrizione", .testoRicco), Campo("punti", "Punti", .elencoTesti),
            ]
        case .premi:
            return [
                Campo("nome", "Nome"), Campo("ente", "Ente"), Campo("data", "Data", .data(.mese)),
                Campo("descrizione", "Descrizione", .testoRicco),
            ]
        case .pubblicazioni:
            return [
                Campo("titolo", "Titolo"), Campo("sede", "Sede"), Campo("data", "Data", .data(.mese)),
                Campo("link", "Link", .url), Campo("descrizione", "Descrizione", .testoRicco),
            ]
        case .interessi:
            return [Campo("nome", "Interesse")]
        case .referenze:
            return [
                Campo("testo", "Testo", .testoRicco), Campo("nome", "Nome"), Campo("ruolo", "Ruolo e azienda"),
                Campo("email", "Email", .email), Campo("telefono", "Telefono", .telefono),
            ]
        case .personalizzata:
            return [
                Campo("titolo", "Titolo"), Campo("sottotitolo", "Sottotitolo"), Campo("data", "Data", .data(.mese)),
                Campo("testo", "Testo", .testoRicco), Campo("punti", "Punti", .elencoTesti),
            ]
        }
    }

    public static func nomeVoce(_ tipo: TipoSezione) -> String {
        switch tipo {
        case .esperienze: return "Esperienza"
        case .formazione: return "Formazione"
        case .competenze: return "Gruppo"
        case .lingue: return "Lingua"
        case .certificazioni: return "Certificazione"
        case .progetti: return "Progetto"
        case .corsi: return "Corso"
        case .volontariato: return "Volontariato"
        case .premi: return "Premio"
        case .pubblicazioni: return "Pubblicazione"
        case .interessi: return "Interesse"
        case .referenze: return "Referenza"
        case .personalizzata: return "Voce"
        default: return "Voce"
        }
    }

    static func campiNome(_ tipo: TipoSezione) -> [String] {
        switch tipo {
        case .intestazione: return ["nome", "cognome"]
        case .esperienze, .volontariato: return ["ruolo", "datore", "ente"]
        case .formazione: return ["titolo", "istituto"]
        case .competenze: return ["gruppo"]
        case .lingue: return ["lingua"]
        case .certificazioni, .progetti, .corsi, .premi: return ["nome"]
        case .pubblicazioni: return ["titolo"]
        case .interessi: return ["nome"]
        case .referenze: return ["nome", "testo"]
        case .personalizzata: return ["titolo"]
        case .profilo, .consenso: return ["testo"]
        case .contatti: return ["email"]
        }
    }
}

public enum TitoliStandard {
    static let italiani: [TipoSezione: String] = [
        .intestazione: "Intestazione", .contatti: "Contatti", .profilo: "Profilo",
        .esperienze: "Esperienze lavorative", .formazione: "Formazione", .competenze: "Competenze",
        .lingue: "Lingue", .certificazioni: "Certificazioni", .progetti: "Progetti", .corsi: "Corsi",
        .volontariato: "Volontariato", .premi: "Premi", .pubblicazioni: "Pubblicazioni", .interessi: "Interessi",
        .referenze: "Referenze", .personalizzata: "Sezione", .consenso: "Consenso",
    ]

    public static func titolo(_ tipo: TipoSezione, lingua: String? = nil) -> String {
        TL(italiani[tipo] ?? "", lingua ?? Lingue.interfaccia)
    }

    public static func sinonimiStandard(_ tipo: TipoSezione) -> [String] {
        var extra: [String] = []
        switch tipo {
        case .profilo: extra = ["su di me", "profilo professionale", "sommario", "summary", "professional summary", "about me", "about",
                               "perfil", "perfil profesional", "sobre mí", "profil", "à propos", "résumé", "profil professionnel", "kurzprofil", "über mich"]
        case .esperienze: extra = ["esperienza lavorativa", "esperienze", "esperienza professionale", "experience", "work experience",
                                  "professional experience", "employment history", "experiencia", "experiencia laboral", "experiencia profesional",
                                  "expérience", "expérience professionnelle", "expériences professionnelles", "berufserfahrung", "berufliche erfahrung"]
        case .formazione: extra = ["istruzione", "istruzione e formazione", "studi", "education", "formación", "educación", "formation",
                                  "études", "ausbildung", "bildung", "bildungsweg"]
        case .competenze: extra = ["competenze tecniche", "abilità", "skills", "technical skills", "habilidades", "competencias", "aptitudes",
                                  "compétences", "kenntnisse", "fähigkeiten", "kompetenzen"]
        case .lingue: extra = ["conoscenze linguistiche", "languages", "idiomas", "langues", "sprachen", "sprachkenntnisse"]
        case .contatti: extra = ["contatti", "dati personali", "informazioni personali", "contact", "contact information", "personal details",
                                "contacto", "datos personales", "coordonnées", "kontakt", "persönliche daten"]
        default: break
        }
        return Array(Set(Lingue.supportate.map { titolo(tipo, lingua: $0).lowercased() } + extra))
    }
}
