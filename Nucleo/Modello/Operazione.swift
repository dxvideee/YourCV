import Foundation

public enum ErroreOperazione: Error, Equatable {
    case sezioneAssente(UUID)
    case voceAssente(UUID)
    case indiceFuoriLimite
    case sezioneUnica(TipoSezione)
}

public indirect enum Operazione: Codable, Equatable, Sendable {
    case inserisciSezione(Sezione, indice: Int)
    case rimuoviSezione(UUID)
    case spostaSezione(UUID, indice: Int)
    case impostaTitoloSezione(UUID, Valore?)
    case impostaVisibilitaSezione(UUID, Bool)
    case impostaOrdineCronologico(UUID, Bool)
    case inserisciVoce(sezione: UUID, Voce, indice: Int)
    case rimuoviVoce(UUID)
    case spostaVoce(UUID, sezione: UUID, indice: Int)
    case impostaCampo(voce: UUID, campo: String, valore: Valore?)
    case impostaVisibilitaVoce(UUID, Bool)
    case impostaTema(String)
    case impostaGettone(String, Valore?)
    case impostaColonna(sezione: UUID, colonna: String?)
    case impostaCssAvanzato(String?)
    case impostaFormato(FormatoPagina)
    case ripristinaDocumento(Documento)
    case ripristinaStile(Stile)
    case gruppo(String, [Operazione])

    public var èDiStile: Bool {
        switch self {
        case .impostaTema, .impostaGettone, .impostaColonna, .impostaCssAvanzato, .impostaFormato, .ripristinaStile: return true
        case .gruppo(_, let ops): return ops.allSatisfy(\.èDiStile)
        default: return false
        }
    }
}

public extension Curriculum {
    @discardableResult
    mutating func applica(_ op: Operazione) throws -> Operazione {
        switch op {
        case .inserisciSezione(let s, let i):
            guard i >= 0, i <= documento.sezioni.count else { throw ErroreOperazione.indiceFuoriLimite }
            documento.sezioni.insert(s, at: i)
            return .rimuoviSezione(s.id)

        case .rimuoviSezione(let id):
            guard let i = documento.indiceSezione(id) else { throw ErroreOperazione.sezioneAssente(id) }
            let s = documento.sezioni.remove(at: i)
            let colonnaPrima = stile.colonne.removeValue(forKey: id.uuidString)
            if let c = colonnaPrima {
                return .gruppo("Rimuovi sezione", [.inserisciSezione(s, indice: i), .impostaColonna(sezione: id, colonna: c)])
            }
            return .inserisciSezione(s, indice: i)

        case .spostaSezione(let id, let indice):
            guard let i = documento.indiceSezione(id) else { throw ErroreOperazione.sezioneAssente(id) }
            guard indice >= 0, indice < documento.sezioni.count else { throw ErroreOperazione.indiceFuoriLimite }
            let s = documento.sezioni.remove(at: i)
            documento.sezioni.insert(s, at: indice)
            return .spostaSezione(id, indice: i)

        case .impostaTitoloSezione(let id, let t):
            guard let i = documento.indiceSezione(id) else { throw ErroreOperazione.sezioneAssente(id) }
            let prima = documento.sezioni[i].titolo
            documento.sezioni[i].titolo = (t?.èVuoto ?? true) ? nil : t
            return .impostaTitoloSezione(id, prima)

        case .impostaVisibilitaSezione(let id, let v):
            guard let i = documento.indiceSezione(id) else { throw ErroreOperazione.sezioneAssente(id) }
            let prima = documento.sezioni[i].visibile
            documento.sezioni[i].visibile = v
            return .impostaVisibilitaSezione(id, prima)

        case .impostaOrdineCronologico(let id, let v):
            guard let i = documento.indiceSezione(id) else { throw ErroreOperazione.sezioneAssente(id) }
            let prima = documento.sezioni[i].ordineCronologico
            documento.sezioni[i].ordineCronologico = v
            return .impostaOrdineCronologico(id, prima)

        case .inserisciVoce(let sid, let v, let indice):
            guard let i = documento.indiceSezione(sid) else { throw ErroreOperazione.sezioneAssente(sid) }
            let tipo = documento.sezioni[i].tipo
            if tipo.èUnica, !documento.sezioni[i].voci.isEmpty { throw ErroreOperazione.sezioneUnica(tipo) }
            guard indice >= 0, indice <= documento.sezioni[i].voci.count else { throw ErroreOperazione.indiceFuoriLimite }
            documento.sezioni[i].voci.insert(v, at: indice)
            return .rimuoviVoce(v.id)

        case .rimuoviVoce(let id):
            guard let p = documento.posizioneVoce(id) else { throw ErroreOperazione.voceAssente(id) }
            let v = documento.sezioni[p.sezione].voci.remove(at: p.voce)
            return .inserisciVoce(sezione: documento.sezioni[p.sezione].id, v, indice: p.voce)

        case .spostaVoce(let id, let sid, let indice):
            guard let p = documento.posizioneVoce(id) else { throw ErroreOperazione.voceAssente(id) }
            guard let j = documento.indiceSezione(sid) else { throw ErroreOperazione.sezioneAssente(sid) }
            let origine = documento.sezioni[p.sezione].id
            let v = documento.sezioni[p.sezione].voci.remove(at: p.voce)
            guard indice >= 0, indice <= documento.sezioni[j].voci.count else {
                documento.sezioni[p.sezione].voci.insert(v, at: p.voce)
                throw ErroreOperazione.indiceFuoriLimite
            }
            documento.sezioni[j].voci.insert(v, at: indice)
            return .spostaVoce(id, sezione: origine, indice: p.voce)

        case .impostaCampo(let vid, let campo, let valore):
            guard let p = documento.posizioneVoce(vid) else { throw ErroreOperazione.voceAssente(vid) }
            let prima = documento.sezioni[p.sezione].voci[p.voce].campi[campo]
            if let valore, !valore.èVuoto {
                documento.sezioni[p.sezione].voci[p.voce].campi[campo] = valore
            } else {
                documento.sezioni[p.sezione].voci[p.voce].campi.removeValue(forKey: campo)
            }
            return .impostaCampo(voce: vid, campo: campo, valore: prima)

        case .impostaVisibilitaVoce(let id, let v):
            guard let p = documento.posizioneVoce(id) else { throw ErroreOperazione.voceAssente(id) }
            let prima = documento.sezioni[p.sezione].voci[p.voce].visibile
            documento.sezioni[p.sezione].voci[p.voce].visibile = v
            return .impostaVisibilitaVoce(id, prima)

        case .impostaTema(let t):
            let prima = stile.tema
            stile.tema = t
            return .impostaTema(prima)

        case .impostaGettone(let k, let v):
            let prima = stile.gettoni[k]
            if let v { stile.gettoni[k] = v } else { stile.gettoni.removeValue(forKey: k) }
            return .impostaGettone(k, prima)

        case .impostaColonna(let sid, let c):
            let prima = stile.colonne[sid.uuidString]
            if let c { stile.colonne[sid.uuidString] = c } else { stile.colonne.removeValue(forKey: sid.uuidString) }
            return .impostaColonna(sezione: sid, colonna: prima)

        case .impostaCssAvanzato(let css):
            let prima = stile.cssAvanzato
            stile.cssAvanzato = (css?.isEmpty ?? true) ? nil : css
            return .impostaCssAvanzato(prima)

        case .impostaFormato(let f):
            let prima = stile.formato
            stile.formato = f
            return .impostaFormato(prima)

        case .ripristinaDocumento(let d):
            let prima = documento
            documento = d
            return .ripristinaDocumento(prima)

        case .ripristinaStile(let s):
            let prima = stile
            stile = s
            return .ripristinaStile(prima)

        case .gruppo(let nome, let ops):
            let copia = self
            var inverse: [Operazione] = []
            do {
                for o in ops { inverse.append(try applica(o)) }
            } catch {
                self = copia
                throw error
            }
            return .gruppo(nome, inverse.reversed())
        }
    }
}
