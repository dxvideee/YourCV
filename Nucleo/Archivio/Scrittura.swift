import Foundation

public enum Scrittura {
    public static func atomica(_ dati: Data, in url: URL) throws {
        let fm = FileManager.default
        let cartella = url.deletingLastPathComponent()
        try fm.createDirectory(at: cartella, withIntermediateDirectories: true)
        let temporaneo = cartella.appendingPathComponent(".\(url.lastPathComponent).\(UUID().uuidString).tmp")
        try dati.write(to: temporaneo, options: [])
        if let h = try? FileHandle(forWritingTo: temporaneo) { try? h.synchronize(); try? h.close() }
        if fm.fileExists(atPath: url.path) {
            _ = try fm.replaceItemAt(url, withItemAt: temporaneo)
        } else {
            try fm.moveItem(at: temporaneo, to: url)
        }
    }
}
