import SwiftUI
import PDFKit
import UniformTypeIdentifiers
import CurriculumNucleo

enum FormatoEsportazione: String, CaseIterable, Identifiable {
    case pdf, pdfATS, testo, jsonResume
    var id: String { rawValue }

    var nome: String {
        switch self {
        case .pdf: return T("PDF")
        case .pdfATS: return T("PDF per ATS (una colonna, senza foto)")
        case .testo: return T("Testo semplice")
        case .jsonResume: return T("JSON Resume")
        }
    }
    var simbolo: String {
        switch self {
        case .pdf: return "doc.richtext"
        case .pdfATS: return "doc.text.magnifyingglass"
        case .testo: return "doc.plaintext"
        case .jsonResume: return "curlybraces"
        }
    }
    var estensione: String {
        switch self {
        case .pdf, .pdfATS: return "pdf"
        case .testo: return "txt"
        case .jsonResume: return "json"
        }
    }
}

struct MenuEsporta: View {
    @EnvironmentObject var stato: StatoApp
    var body: some View {
        Menu {
            ForEach(FormatoEsportazione.allCases) { f in
                Button { stato.esporta(f) } label: { Label(f.nome, systemImage: f.simbolo) }
            }
        } label: {
            Label(T("Esporta"), systemImage: "square.and.arrow.up")
        } primaryAction: {
            stato.esporta(.pdf)
        }
        .help(T("Esporta in PDF (tieni premuto per gli altri formati)"))
        .accessibilityIdentifier("esporta")
    }
}

extension StatoApp {
    var nomeEsportazione: String {
        guard let d = documento else { return "CV" }
        let v = d.sezione(tipo: .intestazione)?.voci.first
        let nome = [v?.testo("nome"), v?.testo("cognome")].compactMap { $0 }.joined(separator: " ")
        let prefisso = StandardPaese.di(d.paese).nomeDocumento
        return nome.isEmpty ? (pacchetto?.nome ?? prefisso) : "\(prefisso) \(nome)"
    }

    static func versioneATS(_ c: Curriculum) -> Curriculum {
        var a = c
        a.stile = Stile(tema: "minimal", formato: c.stile.formato)
        a.stile.gettoni["foto"] = "no"
        a.stile.gettoni["formatoDate"] = c.stile.gettoni["formatoDate"] ?? (try? Temi.carica(c.stile.tema))?.gettoni["formatoDate"] ?? "mm/aaaa"
        return a
    }

    func esporta(_ f: FormatoEsportazione) {
        guard let c = curriculum, let p = pacchetto else { return }
        salvaSubito()
        let pannello = NSSavePanel()
        pannello.nameFieldStringValue = nomeEsportazione + (f == .pdfATS ? " (ATS)" : "") + "." + f.estensione
        pannello.allowedContentTypes = [UTType(filenameExtension: f.estensione) ?? .data]
        pannello.canCreateDirectories = true
        guard pannello.runModal() == .OK, let url = pannello.url else { return }
        let foto = p.fotoDati()
        Task { @MainActor in
            do {
                let dati: Data
                switch f {
                case .pdf:
                    dati = try await MotorePagina.renderizza(c, foto: foto).pdf
                case .pdfATS:
                    dati = try await MotorePagina.renderizza(StatoApp.versioneATS(c), foto: nil).pdf
                case .testo:
                    let pdf = try await MotorePagina.renderizza(StatoApp.versioneATS(c), foto: nil).pdf
                    dati = Data((PDFDocument(data: pdf)?.string ?? "").utf8)
                case .jsonResume:
                    dati = try JSONSerialization.data(withJSONObject: JSONResume.da(c.documento), options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
                }
                try dati.write(to: url, options: .atomic)
                mostraBolla(T("Esportato: %@", url.lastPathComponent), azione: T("Mostra"), percorso: url)
            } catch {
                errore = T("Esportazione non riuscita: %@", error.localizedDescription)
            }
        }
    }
}

enum JSONResume {
    static func da(_ d: Documento) -> [String: Any] {
        let l = d.lingua
        func data(_ v: Voce, _ c: String) -> String? {
            guard let x = v.data(c) else { return nil }
            if let m = x.mese { return String(format: "%04d-%02d", x.anno, m) }
            return String(x.anno)
        }
        func vis(_ t: TipoSezione) -> [Voce] { d.sezioni.filter { $0.tipo == t && $0.visibile }.flatMap { $0.voci.filter(\.visibile) } }
        var basics: [String: Any] = [:]
        if let v = vis(.intestazione).first {
            basics["name"] = [v.testo("nome", lingua: l), v.testo("cognome", lingua: l)].compactMap { $0 }.joined(separator: " ")
            basics["label"] = v.testo("titolo", lingua: l)
        }
        if let v = vis(.contatti).first {
            basics["email"] = v.testo("email"); basics["phone"] = v.testo("telefono"); basics["url"] = v.testo("sito")
            basics["location"] = ["address": v.testo("via", lingua: l), "postalCode": v.testo("cap"), "city": v.testo("citta", lingua: l),
                                  "region": v.testo("provincia"), "countryCode": v.testo("paese", lingua: l)].compactMapValues { $0 }
            var profili: [[String: String]] = []
            if let u = v.testo("linkedin") { profili.append(["network": "LinkedIn", "url": u]) }
            if let u = v.testo("github") { profili.append(["network": "GitHub", "url": u]) }
            basics["profiles"] = profili
        }
        if let v = vis(.profilo).first { basics["summary"] = v.testo("testo", lingua: l) }
        var r: [String: Any] = ["basics": basics.compactMapValues { $0 }]
        r["work"] = vis(.esperienze).map { v in
            ["position": v.testo("ruolo", lingua: l), "name": v.testo("datore", lingua: l), "location": v.testo("citta", lingua: l),
             "startDate": data(v, "inizio"), "endDate": v.flag("inCorso") ? nil : data(v, "fine"),
             "summary": v.testo("descrizione", lingua: l)].compactMapValues { $0 }
                .merging(["highlights": v.elencoTesti("punti", lingua: l)]) { a, _ in a }
        }
        r["education"] = vis(.formazione).map { v in
            ["studyType": v.testo("titolo", lingua: l), "institution": v.testo("istituto", lingua: l), "area": v.testo("indirizzo", lingua: l),
             "startDate": data(v, "inizio"), "endDate": v.flag("inCorso") ? nil : data(v, "fine"), "score": v.testo("voto")].compactMapValues { $0 }
        }
        r["skills"] = vis(.competenze).map { v -> [String: Any] in
            let el = (v.campi["elementi"]?.elenco ?? []).compactMap { $0.oggetto?["nome"]?.testo(lingua: l) }
            return ["name": v.testo("gruppo", lingua: l) ?? "", "keywords": el]
        }
        r["languages"] = vis(.lingue).map { ["language": $0.testo("lingua", lingua: l), "fluency": $0.testo("livello")].compactMapValues { $0 } }
        r["certificates"] = vis(.certificazioni).map { ["name": $0.testo("nome", lingua: l), "issuer": $0.testo("ente", lingua: l), "date": data($0, "data")].compactMapValues { $0 } }
        r["projects"] = vis(.progetti).map { v in
            ["name": v.testo("nome", lingua: l), "description": v.testo("descrizione", lingua: l), "url": v.testo("link"),
             "startDate": data(v, "inizio"), "endDate": data(v, "fine")].compactMapValues { $0 }
        }
        r["interests"] = vis(.interessi).compactMap { v in v.testo("nome", lingua: l).map { ["name": $0] } }
        return r
    }
}
