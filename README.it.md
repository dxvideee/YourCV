<p align="center">
  <img src="docs/icon.png" width="128" alt="Icona di YourCV">
</p>

<h1 align="center">YourCV</h1>

<p align="center">
  Un'app nativa per Mac per scrivere, impaginare e verificare il curriculum, con un esame ATS integrato.<br>
  Libera e open source. Tutto resta sul Mac.
</p>

<p align="center">
  <a href="README.md">English</a> ·
  <a href="#funzioni">Funzioni</a> ·
  <a href="#compilare">Compilare</a> ·
  <a href="LICENSE">Licenza MIT</a>
</p>

---

## Funzioni

- **Si parte subito.** Importa il CV che hai già (PDF, Word, RTF, Pages, OpenDocument, HTML, testo, oppure una foto o una scansione con l'OCR) o creane uno nuovo.
- **Esame ATS.** Con un clic il CV riceve un punteggio da 0 a 100 su cinque aree: lettura ATS, completezza, contenuto, grafica e regole del Paese. Ogni rilievo spiega perché conta e, quando si può, si corregge con un clic. Puoi vedere anche il testo che un ATS estrae davvero.
- **Standard dei Paesi.** Italia, Europa (Europass), Stati Uniti, Canada, Regno Unito, Irlanda, Germania, Francia e Spagna. L'esame controlla formato, foto, data di nascita, numero di pagine, lingua e consenso al trattamento dei dati secondo il Paese scelto.
- **Otto modelli.** Dai sicuri *Classico* e *Minimal* ai due colonne come *Pennello* e *Ardesia*. Caratteri, colori, spaziature, colonne, icone e forma della foto si regolano con l'anteprima dal vivo.
- **Editor della foto.** Aggiungi, sostituisci, rimuovi, ingrandisci e trascina per inquadrare. Il viso si centra da solo (Vision) e l'app avvisa se la risoluzione è bassa o il viso non si vede.
- **Testo vero nel PDF.** I PDF esportati hanno testo selezionabile e nell'ordine giusto, così un ATS li legge come un selezionatore. Si esporta anche una versione ATS a una colonna, il testo semplice o JSON Resume.
- **Cinque lingue.** L'interfaccia segue il Mac (italiano, inglese, spagnolo, francese, tedesco) e si cambia nelle Impostazioni. Ogni CV ha la sua lingua: etichette e date del PDF si traducono.
- **IA facoltativa, sul Mac.** L'importazione può usare Apple Intelligence o un server locale compatibile OpenAI (Ollama, LM Studio, llama.cpp). Non è indispensabile: l'importazione a regole funziona anche senza.
- **Annulla.** Ogni modifica a contenuto e stile si annulla; un trascinamento è un passo solo e una foto rimossa si recupera.
- **I tuoi file, nella tua cartella.** I CV sono pacchetti in `~/Documents/YourCV`. Niente account, niente cloud, niente tracciamento.

## Modelli

| Pennello | Classico | Ardesia | Moderno |
|:-:|:-:|:-:|:-:|
| <img src="docs/themes/pennello.png" width="200"> | <img src="docs/themes/classico.png" width="200"> | <img src="docs/themes/ardesia.png" width="200"> | <img src="docs/themes/moderno.png" width="200"> |

*Tutti i dati d'esempio sono inventati.*

## Requisiti

- macOS 26 o successivo
- Apple Intelligence è facoltativa (Apple silicon, attivata nelle Impostazioni di Sistema)

## Compilare

```bash
brew install xcodegen
git clone https://github.com/dxvideee/YourCV.git
cd YourCV
xcodegen generate
open YourCV.xcodeproj
```

Poi esegui lo schema **YourCV**. Il progetto non è firmato (`CODE_SIGN_IDENTITY = "-"`), quindi si compila senza un account Apple Developer.

### Riga di comando

`cvkit` usa lo stesso motore dell'app:

```bash
swift run cvkit esempio /tmp/esempio.curriculum
swift run cvkit render /tmp/esempio.curriculum -o /tmp/esempio.pdf --tema classico
swift run cvkit esame /tmp/esempio.curriculum --paese US --testo
swift run cvkit importa il-mio-cv.pdf -o /tmp/importato.curriculum
```

### Test

```bash
swift test
```

## Traduzioni

I testi dell'interfaccia stanno in `Strumenti/traduzioni/*.txt`, una riga per testo:

```
italiano ¦ english ¦ español ¦ français ¦ deutsch
```

Dopo una modifica, `python3 Strumenti/traduzioni.py` rigenera il JSON ed elenca i testi del codice ancora senza traduzione.

## Privacy

YourCV non fa richieste di rete, tranne verso il server IA che configuri tu. Nessuna statistica, nessuna telemetria.

## Licenza

[MIT](LICENSE). I caratteri inclusi (Bebas Neue, DM Sans, EB Garamond, Inter, Manrope, Playfair Display, Poppins, Source Serif 4) hanno la licenza SIL Open Font License; i file di licenza sono in `Temi/caratteri/`.
