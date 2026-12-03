import Foundation

public final class Redattore {
    public struct Passo: Equatable {
        public var fatta: Operazione
        public var inversa: Operazione
        public var istante: Date
        public var chiave: String?
    }

    public private(set) var curriculum: Curriculum
    public private(set) var daAnnullare: [Passo] = []
    public private(set) var daRipetere: [Passo] = []
    public var alCambio: ((Operazione) -> Void)?
    public private(set) var revisione: Int = 0

    private let orologio: () -> Date
    public var finestraDiUnione: TimeInterval = 1.5

    public init(_ curriculum: Curriculum, orologio: @escaping () -> Date = Date.init) {
        self.curriculum = curriculum
        self.orologio = orologio
    }

    public var documento: Documento { curriculum.documento }
    public var stile: Stile { curriculum.stile }
    public var puòAnnullare: Bool { !daAnnullare.isEmpty }
    public var puòRipetere: Bool { !daRipetere.isEmpty }
    public var nomeProssimoAnnulla: String? { daAnnullare.last.map { Redattore.nome($0.fatta) } }

    private func chiaveDiUnione(_ op: Operazione) -> String? {
        switch op {
        case .impostaCampo(let v, let c, _): return "campo/\(v)/\(c)"
        case .impostaGettone(let k, _): return "gettone/\(k)"
        case .impostaCssAvanzato: return "css"
        case .impostaTitoloSezione(let s, _): return "titolo/\(s)"
        case .gruppo(let nome, _): return "gruppo/\(nome)"
        default: return nil
        }
    }

    @discardableResult
    public func applica(_ op: Operazione, unisci: Bool = true) throws -> Operazione {
        let ora = orologio()
        let inversa = try curriculum.applica(op)
        revisione += 1
        daRipetere.removeAll()
        let chiave = unisci ? chiaveDiUnione(op) : nil
        if let chiave, let ultimo = daAnnullare.last, ultimo.chiave == chiave,
           ora.timeIntervalSince(ultimo.istante) <= finestraDiUnione {
            daAnnullare[daAnnullare.count - 1] = Passo(fatta: op, inversa: ultimo.inversa, istante: ora, chiave: chiave)
        } else {
            daAnnullare.append(Passo(fatta: op, inversa: inversa, istante: ora, chiave: chiave))
        }
        alCambio?(op)
        return inversa
    }

    @discardableResult
    public func annulla() -> Operazione? {
        guard let passo = daAnnullare.popLast() else { return nil }
        do {
            let rifare = try curriculum.applica(passo.inversa)
            revisione += 1
            daRipetere.append(Passo(fatta: rifare, inversa: passo.fatta, istante: orologio(), chiave: nil))
            alCambio?(passo.inversa)
            return passo.inversa
        } catch {
            daAnnullare.append(passo)
            return nil
        }
    }

    @discardableResult
    public func ripeti() -> Operazione? {
        guard let passo = daRipetere.popLast() else { return nil }
        do {
            let annullare = try curriculum.applica(passo.inversa)
            revisione += 1
            daAnnullare.append(Passo(fatta: passo.inversa, inversa: annullare, istante: orologio(), chiave: nil))
            alCambio?(passo.inversa)
            return passo.inversa
        } catch {
            daRipetere.append(passo)
            return nil
        }
    }

    public func sostituisci(_ nuovo: Curriculum) {
        curriculum = nuovo
        daAnnullare = []; daRipetere = []
        revisione += 1
        alCambio?(.ripristinaDocumento(nuovo.documento))
    }

    public static func nome(_ op: Operazione) -> String {
        switch op {
        case .inserisciSezione: return "Aggiunta sezione"
        case .rimuoviSezione: return "Rimozione sezione"
        case .spostaSezione: return "Spostamento sezione"
        case .impostaTitoloSezione: return "Titolo sezione"
        case .impostaVisibilitaSezione, .impostaVisibilitaVoce: return "Visibilità"
        case .impostaOrdineCronologico: return "Ordine"
        case .inserisciVoce: return "Aggiunta voce"
        case .rimuoviVoce: return "Rimozione voce"
        case .spostaVoce: return "Spostamento voce"
        case .impostaCampo: return "Modifica"
        case .impostaTema: return "Tema"
        case .impostaGettone: return "Stile"
        case .impostaColonna: return "Colonna"
        case .impostaCssAvanzato: return "CSS avanzato"
        case .impostaFormato: return "Formato"
        case .ripristinaDocumento, .ripristinaStile: return "Ripristino"
        case .gruppo(let n, _): return n
        }
    }
}
