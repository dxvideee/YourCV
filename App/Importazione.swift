import SwiftUI
import UniformTypeIdentifiers
import CurriculumNucleo

struct ImportazioneInCorso: Equatable {
    var file: String
    var passo: String
    var frazione: Double
}

extension StatoApp {
    func scegliEImporta() {
        let p = NSOpenPanel()
        p.allowedContentTypes = Importatore.estensioni.compactMap { UTType(filenameExtension: $0) }
        p.allowsMultipleSelection = false
        p.message = T("Scegli un curriculum da importare")
        p.prompt = T("Importa")
        guard p.runModal() == .OK, let url = p.url else { return }
        importa(url)
    }

    func importa(_ url: URL) {
        guard importazione == nil else { return }
        guard Importatore.estensioni.contains(url.pathExtension.lowercased()) else {
            errore = T("Il formato «%@» non si può importare.", url.pathExtension)
            return
        }
        withAnimationRidotta { importazione = ImportazioneInCorso(file: url.lastPathComponent, passo: T("Lettura"), frazione: 0.02) }
        lavoroImportazione = Task { @MainActor in
            let accesso = url.startAccessingSecurityScopedResource()
            defer { if accesso { url.stopAccessingSecurityScopedResource() } }
            do {
                let esito = try await Importatore.importa(url, ia: banco ? nil : SceltaIA.motoreScelto()) { passo, f in
                    Task { @MainActor [weak self] in
                        guard let self, self.importazione != nil else { return }
                        withAnimation(.easeOut(duration: 0.25)) { self.importazione?.passo = passo; self.importazione?.frazione = f }
                    }
                }
                try Task.checkCancellation()
                var contenuto = esito.curriculum
                if contenuto.documento.paese == nil { contenuto.documento.paese = StandardPaese.predefinito.id }
                let nome = Importatore.nomePersona(contenuto).map { "\(StandardPaese.di(contenuto.documento.paese).nomeDocumento) \($0)" }
                    ?? url.deletingPathExtension().lastPathComponent
                let pac = try archivio.crea(nome, contenuto: contenuto)
                try Importatore.allega(esito, originale: url, a: pac)
                ricaricaArchivio()
                withAnimationRidotta { importazione = nil }
                apri(pac)
            } catch is CancellationError {
                withAnimationRidotta { importazione = nil }
            } catch {
                withAnimationRidotta { importazione = nil }
                errore = error.localizedDescription
            }
        }
    }

    func annullaImportazione() {
        lavoroImportazione?.cancel()
        withAnimationRidotta { importazione = nil }
    }

    func incerti(di voce: UUID) -> Set<String> {
        guard let r = resoconto, !r.confermato else { return [] }
        let prefisso = voce.uuidString + "/"
        return Set(r.incerti.filter { $0.hasPrefix(prefisso) }.map { String($0.dropFirst(prefisso.count)) })
    }

    var vociDaVerificare: [UUID] {
        guard let r = resoconto, !r.confermato, let d = documento else { return [] }
        let ids = Set(r.incerti.compactMap { UUID(uuidString: String($0.prefix(36))) })
        return d.sezioni.flatMap(\.voci).map(\.id).filter { ids.contains($0) }
    }

    func prossimaDaVerificare() {
        let v = vociDaVerificare
        guard !v.isEmpty, let d = documento else { return }
        var dopo = 0
        if case .voce(let attuale)? = selezione, let i = v.firstIndex(of: attuale) { dopo = (i + 1) % v.count }
        else if case .sezione(let s)? = selezione, let sez = d.sezione(s), let prima = sez.voci.first, let i = v.firstIndex(of: prima.id) { dopo = (i + 1) % v.count }
        let id = v[dopo]
        if let (s, _) = d.voce(id) {
            espansi.insert(s.id)
            seleziona(s.tipo.èUnica ? .sezione(s.id) : .voce(id))
        }
        scheda = .contenuto
        ispettoreVisibile = true
    }

    func confermaImportazione() {
        guard var r = resoconto, let p = pacchetto else { return }
        r.confermato = true
        try? p.salvaResoconto(r)
        withAnimationRidotta { resoconto = r }
    }
}

struct FoglioImportazione: View {
    @EnvironmentObject var stato: StatoApp
    let lavoro: ImportazioneInCorso

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "doc.text.viewfinder").font(.title2).foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(lavoro.file).font(.headline).lineLimit(1).truncationMode(.middle)
                    Text(lavoro.passo.isEmpty ? " " : Regole.maiuscoleNormali(lavoro.passo))
                        .font(.callout).foregroundStyle(.secondary).lineLimit(1)
                        .contentTransition(.opacity)
                }
            }
            ProgressView(value: lavoro.frazione).progressViewStyle(.linear)
            HStack {
                Spacer()
                Button(T("Annulla|rinuncia"), role: .cancel) { stato.annullaImportazione() }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(width: 380)
    }
}

struct StrisciaVerifica: View {
    @EnvironmentObject var stato: StatoApp
    let resoconto: ResocontoImportazione

    var body: some View {
        let n = resoconto.incerti.count
        HStack(spacing: 10) {
            Image(systemName: "doc.badge.arrow.up").foregroundStyle(.secondary)
            Text(n == 0 ? T("Importato da «%@»", resoconto.file) : T("Importato da «%@»", resoconto.file) + " · " + (n == 1 ? T("1 campo da verificare") : T("%d campi da verificare", n)))
                .lineLimit(1).truncationMode(.middle)
            if !resoconto.avvisi.isEmpty {
                Image(systemName: "info.circle").foregroundStyle(.secondary)
                    .help(resoconto.avvisi.joined(separator: "\n"))
            }
            Spacer(minLength: 8)
            if n > 0 { Button(T("Verifica")) { stato.prossimaDaVerificare() } }
            Button(T("Conferma")) { stato.confermaImportazione() }.keyboardShortcut(.defaultAction)
        }
        .controlSize(.small)
        .font(.callout)
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(.bar)
        .overlay(alignment: .bottom) { Divider() }
    }
}

enum RicevitoreFile {
    @MainActor static func prendi(_ fornitori: [NSItemProvider], stato: StatoApp) -> Bool {
        guard let f = fornitori.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) else { return false }
        _ = f.loadObject(ofClass: URL.self) { url, _ in
            guard let url else { return }
            Task { @MainActor in stato.importa(url) }
        }
        return true
    }
}
