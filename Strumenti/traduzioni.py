#!/usr/bin/env python3
import glob, json, os, re, sys

RADICE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LINGUE = ["en", "es", "fr", "de"]
FISSI = {"A1", "A2", "B1", "B2", "C1", "C2", "GitHub", "LinkedIn", "JSON Resume", "PDF", "OK", "Inter", "Manrope",
         "Poppins", "DM Sans", "EB Garamond", "Source Serif", "Bebas Neue e Poppins", "Ollama, LM Studio, llama.cpp…",
         "Email", "03/2025", "2025", "YourCV", "Apple Intelligence"}

def tabella():
    t, errori = {}, []
    for f in sorted(glob.glob(os.path.join(RADICE, "Strumenti/traduzioni/*.txt"))):
        for n, riga in enumerate(open(f, encoding="utf-8"), 1):
            riga = riga.rstrip("\n")
            if not riga.strip() or riga.startswith("#"):
                continue
            parti = [p.strip() for p in riga.split(" ¦ ")]
            if len(parti) != 5:
                errori.append(f"{os.path.basename(f)}:{n}: servono 5 colonne, ce ne sono {len(parti)}")
                continue
            chiave, *trad = parti
            segnaposto = sorted(re.findall(r"%(?:\.\d)?[@dfs%]", chiave))
            for l, x in zip(LINGUE, trad):
                if sorted(re.findall(r"%(?:\.\d)?[@dfs%]", x)) != segnaposto:
                    errori.append(f"{os.path.basename(f)}:{n}: segnaposto diversi in {l}: «{x}»")
            if chiave in t:
                errori.append(f"{os.path.basename(f)}:{n}: «{chiave}» ripetuta")
            t[chiave] = dict(zip(LINGUE, trad))
    return t, errori

def chiavi_usate():
    usate = set()
    pat = re.compile(r'\b(?:T|TL)\(\s*"((?:[^"\\]|\\.)*)"')
    for f in glob.glob(os.path.join(RADICE, "App/*.swift")) + glob.glob(os.path.join(RADICE, "Nucleo/**/*.swift"), recursive=True):
        testo = open(f, encoding="utf-8").read()
        usate |= {m.group(1) for m in pat.finditer(testo)}
        if f.endswith("Formattatore.swift"):
            usate |= {m.group(1) for m in re.finditer(r'\bt\("((?:[^"\\]|\\.)*)"\)', testo)}
    s = "".join(open(os.path.join(RADICE, p), encoding="utf-8").read()
                for p in ["Nucleo/Modello/Schema.swift", "Nucleo/Impaginazione/Gettoni.swift", "Nucleo/Modello/Paesi.swift"])
    for pat in [r'Campo\("[^"]*",\s*"((?:[^"\\]|\\.)*)"', r'Opzione\("[^"]*",\s*"((?:[^"\\]|\\.)*)"',
                r'etichetta:\s*"((?:[^"\\]|\\.)*)"', r'nome:\s*"((?:[^"\\]|\\.)*)"']:
        usate |= {m.group(1) for m in re.finditer(pat, s)}
    schema = open(os.path.join(RADICE, "Nucleo/Modello/Schema.swift"), encoding="utf-8").read()
    i = schema.find("func nomeVoce")
    usate |= {m.group(1) for m in re.finditer(r'return "([^"]+)"', schema[i:i + 1200])}
    i = schema.find("italiani")
    usate |= {m.group(1) for m in re.finditer(r':\s*"([^"]+)"', schema[i:i + 1500])}
    for f in glob.glob(os.path.join(RADICE, "Temi/*/tema.json")):
        j = json.load(open(f, encoding="utf-8"))
        usate |= {j["nome"], j.get("descrizione", "")}
    return {c.replace('\\"', '"') for c in usate if re.search(r"[A-Za-zÀ-ù]", c) and c not in FISSI}

if __name__ == "__main__":
    t, errori = tabella()
    mancanti = sorted(chiavi_usate() - set(t))
    if "--mancanti" in sys.argv:
        print("\n".join(mancanti))
        sys.exit(0)
    for e in errori:
        print("errore:", e)
    for m in mancanti:
        print("manca:", m)
    uscita = os.path.join(RADICE, "Nucleo/Risorse/Traduzioni/traduzioni.json")
    json.dump(dict(sorted(t.items())), open(uscita, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print(f"{len(t)} testi tradotti in {len(LINGUE)} lingue → {os.path.relpath(uscita, RADICE)}")
    sys.exit(1 if errori or mancanti else 0)
