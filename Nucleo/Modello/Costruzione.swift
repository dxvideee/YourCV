import Foundation

public extension Voce {
    func etichetta(_ tipo: TipoSezione, lingua: String = "it") -> String {
        let parti = Schema.campiNome(tipo).compactMap { testo($0, lingua: lingua) }.filter { !$0.isEmpty }
        switch tipo {
        case .intestazione: return parti.isEmpty ? "Intestazione" : parti.joined(separator: " ")
        case .contatti: return "Contatti"
        case .profilo: return "Profilo"
        case .consenso: return "Consenso"
        case .referenze, .personalizzata, .interessi: return parti.first.map { String($0.prefix(40)) } ?? Schema.nomeVoce(tipo)
        default:
            guard let primo = parti.first else { return "\(Schema.nomeVoce(tipo)) senza nome" }
            return String(primo.prefix(60))
        }
    }

    func duplicata() -> Voce { Voce(id: UUID(), visibile: visibile, campi: campi) }
}

public extension Sezione {
    func duplicata() -> Sezione {
        Sezione(id: UUID(), tipo: tipo, titolo: titolo, visibile: visibile, ordineCronologico: ordineCronologico, voci: voci.map { $0.duplicata() })
    }

    func nuovaVoce() -> Voce { Voce() }
}
