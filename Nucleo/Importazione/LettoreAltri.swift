import Foundation
import AppKit
import ImageIO

public enum LettoreAltri {
    public static let estensioniTesto: Set<String> = ["docx", "doc", "rtf", "rtfd", "odt", "pages", "html", "htm", "txt", "md", "wordml"]
    public static let estensioniImmagine: Set<String> = ["png", "jpg", "jpeg", "heic", "tiff", "tif", "webp", "bmp", "gif"]

    public static func leggi(_ url: URL) throws -> FileLetto {
        let e = url.pathExtension.lowercased()
        if estensioniImmagine.contains(e) { return try immagine(url) }
        if estensioniTesto.contains(e) { return try documento(url) }
        throw ErroreImportazione.formatoNonSupportato(e)
    }

    static func documento(_ url: URL) throws -> FileLetto {
        var testo: NSAttributedString?
        if url.pathExtension.lowercased() == "txt" || url.pathExtension.lowercased() == "md" {
            if let s = try? String(contentsOf: url, encoding: .utf8) { testo = NSAttributedString(string: s) }
        } else {
            testo = try? NSAttributedString(url: url, options: [:], documentAttributes: nil)
        }
        if testo == nil || testo!.length == 0 { testo = conTextutil(url) }
        guard let testo, testo.length > 0 else { throw ErroreImportazione.nessunTesto }
        return FileLetto(righe: righe(di: testo), pagine: [CGSize(width: 595, height: 842)], foto: fotoDi(testo), avvisi: [])
    }

    static func righe(di testo: NSAttributedString) -> [RigaLetta] {
        var righe: [RigaLetta] = []
        var y: CGFloat = 100_000
        let s = testo.string as NSString
        s.enumerateSubstrings(in: NSRange(location: 0, length: s.length), options: .byParagraphs) { sotto, r, _, _ in
            let t = LettorePDF.pulito(sotto ?? "")
            var corpo: Double = 11
            if r.length > 0 {
                var conteggi: [Double: Int] = [:]
                testo.enumerateAttribute(.font, in: r) { v, rr, _ in
                    if let f = v as? NSFont { conteggi[Double(f.pointSize), default: 0] += rr.length }
                }
                corpo = conteggi.max { $0.value < $1.value }?.key ?? 11
            }
            y -= CGFloat(corpo * 1.4)
            guard !t.isEmpty else { return }
            righe.append(RigaLetta(testo: t, rect: CGRect(x: 40, y: y, width: 500, height: corpo * 1.2), corpo: corpo))
        }
        return righe
    }

    static func fotoDi(_ testo: NSAttributedString) -> Data? {
        var migliore: (Int, Data)?
        testo.enumerateAttribute(.attachment, in: NSRange(location: 0, length: testo.length)) { v, _, _ in
            guard let a = v as? NSTextAttachment else { return }
            let dati = a.fileWrapper?.regularFileContents ?? a.contents
            guard let dati, let rep = NSBitmapImageRep(data: dati) else { return }
            let w = rep.pixelsWide, h = rep.pixelsHigh
            let rapporto = Double(w) / Double(max(h, 1))
            guard w >= 150, h >= 150, rapporto > 0.5, rapporto < 2, w * h > (migliore?.0 ?? 0) else { return }
            if let jpg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.9]) { migliore = (w * h, jpg) }
        }
        return migliore?.1
    }

    static func conTextutil(_ url: URL) -> NSAttributedString? {
        let uscita = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".rtf")
        defer { try? FileManager.default.removeItem(at: uscita) }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/textutil")
        p.arguments = ["-convert", "rtf", url.path, "-output", uscita.path]
        p.standardError = FileHandle.nullDevice
        p.standardOutput = FileHandle.nullDevice
        do { try p.run(); p.waitUntilExit() } catch { return nil }
        return try? NSAttributedString(url: uscita, options: [:], documentAttributes: nil)
    }

    static func immagine(_ url: URL) throws -> FileLetto {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { throw ErroreImportazione.fileIllegibile }
        let larghezza: CGFloat = 595
        let altezza = larghezza * CGFloat(img.height) / CGFloat(img.width)
        let righe = LettorePDF.riconosci(img, dimensione: CGSize(width: larghezza, height: altezza), pagina: 0)
        if righe.isEmpty { throw ErroreImportazione.nessunTesto }
        return FileLetto(righe: righe, pagine: [CGSize(width: larghezza, height: altezza)], foto: nil,
                         avvisi: ["Testo riconosciuto da un'immagine: da verificare"])
    }
}
