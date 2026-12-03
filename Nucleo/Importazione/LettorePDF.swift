import Foundation
import PDFKit
import Vision
import AppKit

public struct RigaLetta: Equatable, Sendable {
    public var testo: String
    public var rect: CGRect
    public var corpo: Double
    public var pagina: Int
    public var daOCR: Bool

    public init(testo: String, rect: CGRect, corpo: Double, pagina: Int = 0, daOCR: Bool = false) {
        self.testo = testo; self.rect = rect; self.corpo = corpo; self.pagina = pagina; self.daOCR = daOCR
    }
}

public struct FileLetto: Sendable {
    public var righe: [RigaLetta]
    public var pagine: [CGSize]
    public var foto: Data?
    public var avvisi: [String]
}

public enum LettorePDF {
    public static func leggi(_ url: URL, ocr: Bool = true) throws -> FileLetto {
        guard let doc = PDFDocument(url: url) else { throw ErroreImportazione.fileIllegibile }
        var righe: [RigaLetta] = []
        var pagine: [CGSize] = []
        var avvisi: [String] = []
        for n in 0..<doc.pageCount {
            guard let page = doc.page(at: n) else { continue }
            let box = page.bounds(for: .mediaBox)
            pagine.append(box.size)
            var diPagina = righeDiTesto(page, numero: n, box: box)
            if ocr {
                let viste = righeOCR(page, numero: n, box: box)
                diPagina = dividiConOCR(diPagina, viste: viste)
                let aggiunte = viste.filter { o in !coperta(o, da: diPagina) }
                if !aggiunte.isEmpty && !diPagina.isEmpty {
                    avvisi.append(T("%d righe lette dall'immagine della pagina %d: da verificare", aggiunte.count, n + 1))
                }
                diPagina += aggiunte
            }
            righe += diPagina
        }
        if righe.isEmpty { throw ErroreImportazione.nessunTesto }
        return FileLetto(righe: righe, pagine: pagine, foto: FotoPDF.piùGrande(url), avvisi: avvisi)
    }

    static func righeDiTesto(_ page: PDFPage, numero: Int, box: CGRect) -> [RigaLetta] {
        guard let tutto = page.selection(for: box) else { return [] }
        var righe: [RigaLetta] = []
        for linea in tutto.selectionsByLine() {
            let testo = pulito(linea.string ?? "")
            guard !testo.isEmpty else { continue }
            let b = linea.bounds(for: page)
            let corpo = corpoDi(linea)
            righe.append(RigaLetta(testo: testo, rect: b, corpo: corpo, pagina: numero))
        }
        return righe
    }

    static func corpoDi(_ s: PDFSelection) -> Double {
        guard let a = s.attributedString, a.length > 0 else { return 0 }
        var conteggi: [Double: Int] = [:]
        a.enumerateAttribute(.font, in: NSRange(location: 0, length: a.length)) { v, r, _ in
            if let f = v as? NSFont { conteggi[Double(f.pointSize), default: 0] += r.length }
        }
        return conteggi.max { $0.value < $1.value }?.key ?? 0
    }

    static func pulito(_ s: String) -> String {
        s.replacingOccurrences(of: "\u{FFFC}", with: "")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
    }

    static func righeOCR(_ page: PDFPage, numero: Int, box: CGRect) -> [RigaLetta] {
        let scala: CGFloat = 4
        let w = Int(box.width * scala), h = Int(box.height * scala)
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return [] }
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.scaleBy(x: scala, y: scala)
        ctx.translateBy(x: -box.minX, y: -box.minY)
        page.draw(with: .mediaBox, to: ctx)
        guard let immagine = ctx.makeImage() else { return [] }
        return riconosci(immagine, dimensione: box.size, origine: box.origin, pagina: numero)
    }

    static func riconosci(_ immagine: CGImage, dimensione: CGSize, origine: CGPoint = .zero, pagina: Int) -> [RigaLetta] {
        let richiesta = VNRecognizeTextRequest()
        richiesta.recognitionLevel = .accurate
        richiesta.recognitionLanguages = ["it-IT", "en-US"]
        richiesta.usesLanguageCorrection = true
        try? VNImageRequestHandler(cgImage: immagine).perform([richiesta])
        var righe: [RigaLetta] = []
        for o in richiesta.results ?? [] {
            guard let c = o.topCandidates(1).first, c.confidence >= 0.5 else { continue }
            let testo = pulito(c.string)
            guard testo.count >= 3 else { continue }
            let n = o.boundingBox
            let r = CGRect(x: origine.x + n.minX * dimensione.width, y: origine.y + n.minY * dimensione.height,
                           width: n.width * dimensione.width, height: n.height * dimensione.height)
            righe.append(RigaLetta(testo: testo, rect: r, corpo: Double(r.height) / 0.72, pagina: pagina, daOCR: true))
        }
        return righe
    }

    static func normale(_ s: String) -> String {
        s.lowercased().folding(options: .diacriticInsensitive, locale: nil)
            .unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }.map(String.init).joined()
    }

    static func coperta(_ o: RigaLetta, da righe: [RigaLetta]) -> Bool {
        let n = normale(o.testo)
        guard !n.isEmpty else { return true }
        for r in righe where r.pagina == o.pagina {
            let i = r.rect.insetBy(dx: -2, dy: -2).intersection(o.rect)
            guard !i.isNull else { continue }
            let frazione = i.width * i.height / max(o.rect.width * o.rect.height, 1)
            if frazione > 0.6 { return true }
            if frazione > 0.1, somiglianza(normale(r.testo), n) > 0.6 { return true }
        }
        return false
    }

    public static func somiglianza(_ a: String, _ b: String) -> Double {
        let x = Array(a), y = Array(b)
        if x.isEmpty || y.isEmpty { return x.isEmpty && y.isEmpty ? 1 : 0 }
        var prima = Array(0...y.count)
        for i in 1...x.count {
            var ora = [i] + Array(repeating: 0, count: y.count)
            for j in 1...y.count {
                ora[j] = min(prima[j] + 1, ora[j - 1] + 1, prima[j - 1] + (x[i - 1] == y[j - 1] ? 0 : 1))
            }
            prima = ora
        }
        return 1 - Double(prima[y.count]) / Double(max(x.count, y.count))
    }

    static func dividiConOCR(_ righe: [RigaLetta], viste: [RigaLetta]) -> [RigaLetta] {
        var esito: [RigaLetta] = []
        for r in righe {
            let attesa = max(r.corpo * 1.45, 1)
            guard r.rect.height > attesa * 1.6 else { esito.append(r); continue }
            let dentro = viste.filter { v in
                let i = v.rect.intersection(r.rect)
                return !i.isNull && i.width * i.height > 0.6 * v.rect.width * v.rect.height
            }.sorted { $0.rect.maxY > $1.rect.maxY }
            guard dentro.count > 1, dentro.map({ normale($0.testo) }).joined() == normale(r.testo) else { esito.append(r); continue }
            var resto = Substring(r.testo)
            for (k, v) in dentro.enumerated() {
                if k == dentro.count - 1 {
                    esito.append(RigaLetta(testo: String(resto).trimmingCharacters(in: .whitespaces), rect: v.rect, corpo: r.corpo, pagina: r.pagina))
                    break
                }
                var daPrendere = normale(v.testo).count
                var i = resto.startIndex
                while i < resto.endIndex, daPrendere > 0 {
                    if !normale(String(resto[i])).isEmpty { daPrendere -= 1 }
                    i = resto.index(after: i)
                }
                esito.append(RigaLetta(testo: String(resto[..<i]).trimmingCharacters(in: .whitespaces), rect: v.rect, corpo: r.corpo, pagina: r.pagina))
                resto = resto[i...]
            }
        }
        return esito
    }
}

public enum ErroreImportazione: Error, LocalizedError {
    case fileIllegibile, nessunTesto, formatoNonSupportato(String)
    public var errorDescription: String? {
        switch self {
        case .fileIllegibile: return T("Il file non si apre.")
        case .nessunTesto: return T("Nel file non c'è testo leggibile.")
        case .formatoNonSupportato(let e): return T("Il formato «%@» non è supportato.", e)
        }
    }
}

enum FotoPDF {
    static func piùGrande(_ url: URL) -> Data? {
        guard let doc = CGPDFDocument(url as CFURL), let page = doc.page(at: 1),
              let dict = page.dictionary else { return nil }
        var migliore: (area: Int, dati: Data)?
        var visti = 0
        func esplora(_ risorse: CGPDFDictionaryRef, profondità: Int) {
            guard profondità < 4 else { return }
            var xobj: CGPDFDictionaryRef?
            guard CGPDFDictionaryGetDictionary(risorse, "XObject", &xobj), let xobj else { return }
            CGPDFDictionaryApplyBlock(xobj, { _, valore, _ in
                visti += 1
                var stream: CGPDFStreamRef?
                guard CGPDFObjectGetValue(valore, .stream, &stream), let stream, let d = CGPDFStreamGetDictionary(stream) else { return true }
                var sottotipo: UnsafePointer<CChar>?
                guard CGPDFDictionaryGetName(d, "Subtype", &sottotipo), let sottotipo else { return true }
                let nome = String(cString: sottotipo)
                if nome == "Image" {
                    var w: CGPDFInteger = 0, h: CGPDFInteger = 0
                    CGPDFDictionaryGetInteger(d, "Width", &w)
                    CGPDFDictionaryGetInteger(d, "Height", &h)
                    let rapporto = Double(w) / Double(max(h, 1))
                    guard w >= 150, h >= 150, rapporto > 0.5, rapporto < 2 else { return true }
                    var formato = CGPDFDataFormat.raw
                    if let dati = CGPDFStreamCopyData(stream, &formato) as Data?, formato == .jpegEncoded || formato == .JPEG2000 {
                        if Int(w * h) > (migliore?.area ?? 0) { migliore = (Int(w * h), dati) }
                    }
                } else if nome == "Form" {
                    var sotto: CGPDFDictionaryRef?
                    if CGPDFDictionaryGetDictionary(d, "Resources", &sotto), let sotto { esplora(sotto, profondità: profondità + 1) }
                }
                return true
            }, nil)
        }
        var risorse: CGPDFDictionaryRef?
        if CGPDFDictionaryGetDictionary(dict, "Resources", &risorse), let risorse { esplora(risorse, profondità: 0) }
        guard let dati = migliore?.dati, let img = NSBitmapImageRep(data: dati) else { return nil }
        return img.representation(using: .jpeg, properties: [.compressionFactor: 0.9])
    }
}

public enum FotoPDFPubblica { public static func estrai(_ u: URL) -> Data? { FotoPDF.piùGrande(u) } }
