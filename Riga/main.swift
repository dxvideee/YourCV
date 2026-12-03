import Foundation
import CurriculumNucleo

func fine(_ messaggio: String, codice: Int32 = 1) -> Never {
    FileHandle.standardError.write(Data((messaggio + "\n").utf8))
    exit(codice)
}

let uso = """
cvkit — YourCV da riga di comando
  cvkit esempio <cartella.curriculum> [--lungo] [--tema ID]   crea il CV d'esempio (persona inventata)
  cvkit render <pacchetto.curriculum> -o <file.pdf> [--tema ID] [--stringi] [--gettoni pagine=1]
  cvkit html <pacchetto.curriculum> -o <file.html> [--tema ID]
  cvkit esame <pacchetto.curriculum> [--tema ID] [--paese XX] [--lingua xx] [--testo]
  cvkit sonda <pacchetto.curriculum> --js 'return …' [--zoom Z] [--mag Z]   misure dentro la pagina impaginata
  cvkit importa <file> -o <cartella.curriculum> [--senza-ia] [--tema ID] [--impianto]
"""

var argomenti = Array(CommandLine.arguments.dropFirst())
guard let comando = argomenti.first else { print(uso); exit(0) }
argomenti.removeFirst()

let opzioniConValore: Set<String> = ["-o", "--tema", "--pagine", "--foto", "--formato", "--gettoni", "--lingua", "--paese", "--js", "--zoom", "--mag"]
var posizionali: [String] = []
var valori: [String: String] = [:]
var bandiere: Set<String> = []
do {
    var i = 0
    while i < argomenti.count {
        let a = argomenti[i]
        if opzioniConValore.contains(a), i + 1 < argomenti.count { valori[a] = argomenti[i + 1]; i += 2; continue }
        if a.hasPrefix("-") { bandiere.insert(a) } else { posizionali.append(a) }
        i += 1
    }
}
func opzione(_ nome: String) -> String? { valori[nome] }
func presente(_ nome: String) -> Bool { bandiere.contains(nome) }
func percorso(_ n: Int) -> URL {
    guard n < posizionali.count else { fine(uso) }
    return URL(fileURLWithPath: posizionali[n])
}

switch comando {
case "esempio":
    let url = percorso(0)
    var c = presente("--lungo") ? Esempio.lungo() : Esempio.curriculum()
    if let t = opzione("--tema") { c.stile.tema = t }
    let p = try Pacchetto.crea(in: url, curriculum: c)
    try p.salvaFoto(FotoSegnaposto.jpeg())
    print("creato \(p.url.path)")
default:
    comandiEstesi(comando)
}
