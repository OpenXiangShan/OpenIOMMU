# OpenIOMMU Micro-Architecture Specification

AsciiDoc source of the micro-architecture specification of OpenIOMMU (branch `master`,
commit `9bdcd83`). The document describes the design at the micro-architecture level: blocks,
buffers, message formats, state machines, flows and policies. It does not describe the RTL code.

## Rendered document

The rendered document is kept in `build/`:

* `build/OpenIOMMU-uArch-Specification.pdf`
* `build/OpenIOMMU-uArch-Specification.html` (single self-contained file, figures embedded)

The workflow `.github/workflows/uarch-pages.yml` publishes both files to the `gh-pages` branch whenever
`build/` changes. To serve them as a GitHub Page, a repository admin sets once: Settings > Pages >
Build and deployment > Source "Deploy from a branch", branch `gh-pages`, folder `/ (root)`.
The HTML is then at `https://<owner>.github.io/OpenIOMMU/` and the PDF next to it.

## Layout

| Path | Contents |
|---|---|
| `OpenIOMMU-uArch-Specification.adoc` | Master document (attributes and chapter includes) |
| `chapters/` | One file per chapter; `front-figures.adoc` and `front-tables.adoc` are generated |
| `figures/src/` | Figure scripts: `svgdiag.py` (drawing kit), `chNN.py` (figures of chapter NN), `make_figures.py` |
| `figures/chNN/` | Generated figures: `*.svg` (used by the document) and `*.drawio` (editable source) |
| `theme/` | PDF theme (`uarch-theme.yml`) and cover background (`cover.svg`) |
| `fonts/` | Carlito and DejaVu fonts, with their licences |
| `tools/` | `uarch-pdf.rb` (Asciidoctor extension), `build.py` (multi-pass PDF build) and `build_html.py` (HTML build) |
| `build/` | Rendered PDF and HTML |

## Figures

Every figure is drawn once, in Python, and written in two forms from the same drawing calls:

* `figures/chNN/<name>.svg` – included in the document;
* `figures/chNN/<name>.drawio` – editable source; open it in draw.io (diagrams.net).

Run `make figures` after changing a `chNN.py` script. If a figure is edited in draw.io instead,
export it to SVG under the same name, and note that `make figures` would overwrite it.

## Building

Requirements: Ruby with Bundler, Python 3 with PyMuPDF (`requirements.txt`), and the gems in the
`Gemfile` (Asciidoctor 2 and Asciidoctor PDF 2.3).

```sh
bundle install
pip install -r requirements.txt
make pdf     # build/OpenIOMMU-uArch-Specification.pdf
make html    # build/OpenIOMMU-uArch-Specification.html
```

Commit the rebuilt `build/*.pdf` and `build/*.html` together with the source change.

`tools/build.py` renders the PDF up to four times. Each pass reads the page of every figure and
table from the PDF, writes the Figures and Tables lists, and sets the body page numbering so that
the front matter has roman page numbers and chapter 1 starts on page 1.

## Licences

The fonts keep their own licences: Carlito (SIL Open Font License, `fonts/LICENSE-Carlito-OFL.txt`)
and DejaVu (`fonts/LICENSE-DejaVu.txt`).
