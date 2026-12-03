<p align="center">
  <img src="docs/icon.png" width="128" alt="YourCV icon">
</p>

<h1 align="center">YourCV</h1>

<p align="center">
  A native macOS app to write, design and check your CV, with a built-in ATS review.<br>
  Free and open source. Everything stays on your Mac.
</p>

<p align="center">
  <a href="README.it.md">Italiano</a> ·
  <a href="#features">Features</a> ·
  <a href="#build">Build</a> ·
  <a href="LICENSE">MIT License</a>
</p>

---

## Features

- **Start fast.** Import the CV you already have (PDF, Word, RTF, Pages, OpenDocument, HTML, plain text, or a photo/scan via OCR) or start a new one.
- **ATS review.** One click scores your CV from 0 to 100 across five areas: ATS readability, completeness, content, layout and country rules. Every finding explains *why* it matters and, where possible, fixes itself in one click. You can also see the plain text an Applicant Tracking System would extract.
- **Country standards.** Italy, Europe (Europass), United States, Canada, United Kingdom, Ireland, Germany, France and Spain. The review checks paper size, photo, date of birth, page count, language and the privacy consent line against the country you pick, and fixes them in one click.
- **Eight templates.** From the ATS-safe *Classico* and *Minimal* to two-column designs like *Pennello* and *Ardesia*. Fonts, colors, spacing, columns, icons and photo shape are all adjustable, with live preview.
- **Photo editor.** Add, replace, remove, zoom and drag to frame. The face is centered automatically (Vision) and you are warned about low resolution or missing faces.
- **Real PDF text.** Exported PDFs contain selectable, correctly ordered text, so ATS software reads them the way a recruiter would. You can also export a one-column ATS version, plain text or JSON Resume.
- **Five languages.** The interface follows your Mac (English, Italian, Spanish, French, German) and can be changed in Settings. Each CV has its own language, so labels and dates are translated in the PDF.
- **Optional AI, on device.** Import can use Apple Intelligence, or any OpenAI-compatible local server (Ollama, LM Studio, llama.cpp). It is off the critical path: the rule-based importer works without it.
- **Undo.** Every edit to content and style can be undone, a drag counts as one step, and a removed photo can be brought back.
- **Your files, your folder.** CVs live as plain packages in `~/Documents/YourCV`. No account, no cloud, no tracking.

## Templates

| Pennello | Classico | Ardesia | Moderno |
|:-:|:-:|:-:|:-:|
| <img src="docs/themes/pennello.png" width="200"> | <img src="docs/themes/classico.png" width="200"> | <img src="docs/themes/ardesia.png" width="200"> | <img src="docs/themes/moderno.png" width="200"> |

*All sample data is invented.*

## Requirements

- macOS 26 or later
- Apple Intelligence is optional (Apple silicon, enabled in System Settings)

## Build

```bash
brew install xcodegen
git clone https://github.com/dxvideee/YourCV.git
cd YourCV
xcodegen generate
open YourCV.xcodeproj
```

Then run the **YourCV** scheme. The project is unsigned by default (`CODE_SIGN_IDENTITY = "-"`), so it builds without an Apple Developer account.

### Command line

The `cvkit` tool uses the same engine as the app:

```bash
swift run cvkit esempio /tmp/sample.curriculum
swift run cvkit render /tmp/sample.curriculum -o /tmp/sample.pdf --tema classico
swift run cvkit esame /tmp/sample.curriculum --paese US --testo
swift run cvkit importa my-cv.pdf -o /tmp/imported.curriculum
```

### Tests

```bash
swift test
```

## Project layout

| Folder | Contents |
|---|---|
| `App/` | SwiftUI app: library, editor, inspector, review panel, settings |
| `Nucleo/` | Core Swift package: data model, import, layout, ATS review, translations |
| `Temi/` | Templates as HTML/CSS, plus the bundled open fonts |
| `Riga/` | `cvkit` command-line tool |
| `Strumenti/` | Translation tables and the script that builds `traduzioni.json` |
| `Test/` | Unit tests and reference data (fictional) |

Identifiers are in Italian, the language the project started in.

## Translations

Interface texts live in `Strumenti/traduzioni/*.txt`, one line per text:

```
italiano ¦ english ¦ español ¦ français ¦ deutsch
```

After editing, run `python3 Strumenti/traduzioni.py`: it regenerates the JSON and lists any text in the code that is still missing a translation. Corrections are welcome.

## Privacy

YourCV makes no network requests, except to the AI server you configure yourself. There is no analytics and no telemetry.

## Contributing

Issues and pull requests are welcome. If you like the app, a ⭐ on GitHub helps others find it.

## License

[MIT](LICENSE). The bundled fonts (Bebas Neue, DM Sans, EB Garamond, Inter, Manrope, Playfair Display, Poppins, Source Serif 4) are licensed under the SIL Open Font License; their license files are in `Temi/caratteri/`.
