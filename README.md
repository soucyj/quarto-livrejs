# quarto-livrejs

*[Version française : LISEZMOI.md](LISEZMOI.md)*

A bilingual [Quarto](https://quarto.org) template for mathematics books.
One Markdown source produces **a web site** and **a PDF typeset by
LuaLaTeX**, in **English and French**, with the same numbering, the same
cross-references and the same look in both.

It was extracted from the open textbook *Mathématiques et technologie*
(Université Laval). The repository contains the engine and a short
example book that uses every feature.

![The web version](docs/web.png)

![The PDF version: cover and three pages](docs/pdf.png)

## Contents

- [Features](#features)
- [Quick start](#quick-start)
- [Requirements](#requirements)
- [How it works](#how-it-works)
- [Writing a book](#writing-a-book)
- [Languages and profiles](#languages-and-profiles)
- [Customising](#customising)
- [Publishing on GitHub Pages](#publishing-on-github-pages)
- [Repository layout](#repository-layout)
- [Troubleshooting](#troubleshooting)
- [Licence and credits](#licence-and-credits)

## Features

|                         | Web                                   | PDF                                   |
|-------------------------|---------------------------------------|---------------------------------------|
| Theorems, definitions, examples, remarks, lemmas, corollaries, algorithms | coloured boxes, numbered by chapter | `tcolorbox` boxes, same numbers |
| Historical notes, classroom notes, tool notes | own colours and icons | same |
| Proofs                  | italic label, ∎                       | `amsthm`-style proof, □               |
| Exercises               | numbered; solution in a collapsible block | numbered; solutions gathered at the end of the book, with links both ways |
| Equations               | MathJax 4 (STIX Two), numbered `(1.1)` | LaTeX `equation`, same numbers       |
| Cross-references        | `\ref`, `\eqref`, across chapters     | native LaTeX                          |
| Figures                 | TikZ compiled once, served as SVG     | the same TikZ code, included as is    |
| Tables                  | booktabs look, numbered caption       | `booktabs`                            |
| Code                    | highlighted, copy button, numbered caption | `listings`, same caption         |
| Footnotes               | margin notes                          | footnotes                             |
| Bibliography            | alphabetic labels `[Kle72]`, identical to the PDF | `biblatex` alphabetic        |
| Numbers                 | `\num`, `\SI`, `\ang` (siunitx syntax), decimal comma in French | siunitx |
| Portraits, quotations   | portrait beside text; quotation box   | same                                  |
| Interactive figures     | Observable JS                         | replaced by a static figure           |
| Cover                   | first page of the PDF, linked to it   | drawn by the class (TikZ)             |
| Languages               | English and French, with a language switch | `babel`, `csquotes`, `siunitx` locale |

## Quick start

1. Click **Use this template** on GitHub (or fork or clone the
   repository).
2. Install the [requirements](#requirements).
3. Build and preview:

   ```bash
   quarto preview                 # English book, live preview
   quarto preview --profile fr    # French book
   quarto render --profile en     # English web site and PDF → _book/en/
   quarto render --profile fr     # French web site and PDF  → _book/fr/
   ```

   After both renders, open `_book/index.html`: it sends visitors to
   the book in their browser's language.
4. Replace the example chapters with your own (see
   [Writing a book](#writing-a-book)), then set the title, author and
   institution in `_quarto-en.yml` and `_quarto-fr.yml`.

If you only need one language, delete the other profile (see
[Languages and profiles](#languages-and-profiles)).

## Requirements

| Tool | Version | Used for |
|------|---------|----------|
| [Quarto](https://quarto.org/docs/get-started/) | 1.4 or later (tested with 1.10) | the whole build |
| A TeX distribution: [TeX Live](https://tug.org/texlive/), MacTeX or TinyTeX (`quarto install tinytex`) | 2023 or later | LuaLaTeX, `biber` and the packages listed below |
| Python | 3.8 or later, standard library only | `_scripts/pre-render.py` and `post-render.py` |
| [Poppler](https://poppler.freedesktop.org) (`pdftocairo`) | any | TikZ → SVG for the web, PDF cover → PNG |

Install Poppler with `brew install poppler` (macOS), `sudo apt install
poppler-utils` (Debian, Ubuntu) or `choco install poppler` (Windows).

**LaTeX packages.** A full TeX Live has everything. With TinyTeX,
Quarto installs most missing packages during the PDF build, but not those
needed by the figure script nor `biber`. Install them once:

```bash
tlmgr install biber biblatex csquotes standalone pgf pgfplots xkeyval \
  xstring mathtools amsmath tools fontspec unicode-math luaotfload lualibs \
  lua-uni-algos luatex85 babel-french babel-english hyphen-french siunitx \
  translations tcolorbox environ trimspaces answers titlesec fancyhdr \
  needspace eso-pic ccicons xurl fontawesome5 booktabs listings parskip \
  microtype geometry hyperref xcolor etoolbox l3packages tex-gyre fira \
  newcomputermodern
```

**Fonts.** The PDF uses TeX Gyre Termes (text), New Computer Modern Math
(formulas), Fira Sans (headings) and Fira Mono (code), all shipped with
TeX Live. The web version loads Fira Sans, Fira Mono and STIX Two Text
from Google Fonts (`styles/fonts.css`) and STIX Two Math from MathJax.

## How it works

A render goes through four steps. Quarto runs them in this order for
every `quarto render` or `quarto preview`.

```
_scripts/pre-render.py   ─┐  1. index of labels, web bibliography, TikZ → SVG
                          │
_filters/livrejs.lua     ─┤  2. Markdown → LaTeX (PDF) or HTML (web),
  (numbering.lua,         │     before Quarto's own processing (pre-ast)
   indexer.lua)           │
Quarto + Pandoc          ─┤  3. web site (theme: styles/livrejs.scss)
  + LuaLaTeX + biber      │     PDF (class: latex/livrejs.cls)
                          │
_scripts/post-render.py  ─┘  4. web cover from page 1 of the PDF,
                                language chooser at the root of _book/
```

1. **Pre-render** (`_scripts/pre-render.py`). Reads the book's chapters
   from the active profile and writes:
   - `_index-<profile>.json`: the number of every chapter, section,
     theorem, figure, table, listing, equation and exercise. The web
     version needs it for cross-references between chapters, since each
     chapter is a separate HTML page.
   - `_bibliography-web.json`: the bibliography in CSL-JSON, with the
     same alphabetic labels as biblatex.
   - `figures/web/<lang>/*.svg`: every `figures/tikz/*.tikz` compiled with
     the book's fonts, colours, macros and language, then converted to
     SVG. Only modified figures are recompiled.
2. **Filter** (`_filters/livrejs.lua`). Runs before Quarto (`at:
   pre-ast`) and turns the classes described below into LaTeX
   environments for the PDF or into HTML for the web. In the web version
   it numbers everything exactly as LaTeX does, using the index.
3. **Quarto** builds the site with the `livrejs.scss` theme and the PDF
   with `latex/template.tex` and `latex/livrejs.cls`.
4. **Post-render** (`_scripts/post-render.py`). Converts the first page
   of the PDF to `cover.png`, shown on the home page, and copies
   `site/index.html` to `_book/index.html`.

All generated files are ignored by Git (`.gitignore`).

## Writing a book

Chapters are ordinary Quarto Markdown files. The filter recognises the
classes below. Each environment has an English name and a French alias:
use either one in either language.

### Environments

```markdown
::: {.theorem #thm:banach title="Banach fixed-point theorem"}
A contraction of $\R$ has exactly one fixed point.
:::

::: {.proof}
...
:::
```

| Class (English) | French alias | Label (en / fr) | Colour |
|-----------------|--------------|-----------------|--------|
| `.theorem` | `.theoreme` | Theorem / Théorème | blue |
| `.proposition` | | Proposition | blue |
| `.lemma` | `.lemme` | Lemma / Lemme | blue |
| `.corollary` | `.corollaire` | Corollary / Corollaire | blue |
| `.definition` | | Definition / Définition | blue |
| `.example` | `.exemple` | Example / Exemple | blue |
| `.remark` | `.remarque` | Remark / Remarque | blue |
| `.algorithm` | `.algorithme` | Algorithm / Algorithme | blue |
| `.historical` | `.historique` | Historical note / Note historique | beige |
| `.classroom` | `.secondaire` | In the classroom / Pour la classe | ochre |
| `.tool` | `.outil` | Tool / Outil | green |
| `.proof` | `.demonstration` | Proof / Démonstration | none |
| `.excerpt` | `.extrait` | quotation box | grey |

Attributes: `#id` (to refer to it), `title="..."` (or `titre`), and
`needspace="12"` to keep the heading and the box on the same page in the
PDF.

Inside a definition, write a defined term as `[term]{.defi}` (or
`.term`): it is set in bold colour.

### Exercises and solutions

```markdown
## Exercises {.unnumbered .exercises}

:::: {.exercise #exo:composition}
Statement.

a) First part.
b) Second part.

::: solution
Solution.
:::
::::
```

- The heading class `.exercises` (or `.exercices`) opens the exercise
  section of the chapter.
- `.exercise .python` and `.exercise .classroom` (or `.classe`) add an
  icon and a colour.
- In the PDF, the `answers` package writes each solution to
  `sol-ch<N>.tex`. The page that holds `::: {.book-solutions}`
  (`solutions.qmd`) prints them, chapter by chapter. On the web, each
  solution is a collapsible block under its exercise.

### Figures, tables, code

````markdown
::: {#fig:rotation}
![](../figures/tikz/rotation.tikz)

Caption, after the image.
:::

::: {#tab:isometries}
Caption, before the table.

| A | B |
|---|---|
| 1 | 2 |
:::

```{.python #lst:iteration caption="Fixed-point iteration."}
print("hello")
```
````

- A `.tikz` file holds a `tikzpicture` only. It is `\input` in the PDF
  and compiled to SVG for the web. Colours from `latex/livrejs-colors.sty`
  and macros from `latex/macros.tex` are available.
- Raster images (`.png`, `.jpg`) work as usual; `width="60%"` is
  honoured in both formats.
- Table options: `columns="lcc"` (or `colonnes`) and `spacing="1.2"`
  (or `espacement`).
- Prefixes `fig:`, `tab:`, `lst:`, `eq:` are required for numbered
  figures, tables, listings and equations.

### Cross-references and equations

Use LaTeX syntax everywhere, also on the web:

```markdown
theorem \ref{thm:banach}, equation \eqref{eq:affine}, chapter \ref{chap:transformations}

\begin{equation}\label{eq:affine}
  f(x) = ax + b
\end{equation}
```

Give each chapter heading an id (`# Title {#chap:name}`) to refer to it.
Quarto's own `@fig-...` syntax is not used.

### Other blocks

| Markup | Result |
|--------|--------|
| `[@Klein1872]` | citation, alphabetic label |
| `[^1]` footnote | margin note (web), footnote (PDF) |
| `::: {.portrait src="../figures/portraits/euclide.jpg" caption="..." credit="..."}` | portrait beside the text; `position="right"`, `width="0.3"` |
| `\num{1234.5}`, `\SI{15}{\percent}`, `\ang{60}` | numbers in the book's language |
| `::: {.content-visible when-format="html"}` | web only (an interactive figure, for instance) |
| `::: {.content-visible when-profile="fr"}` | French book only |
| ```` ```{ojs} ```` | Observable JS cell (web only) |

### Special pages

| Page | Markup |
|------|--------|
| Home page (`index.qmd`) | `# Title {.unnumbered .preface}` then a `::: {.credits}` block: in the PDF, it becomes the cover, the credits page (with that title) and the table of contents |
| Appendices | listed under `appendices:`; lettered A, B... |
| Solutions | `::: {.book-solutions}` |
| References | `::: {#refs}` |

### Macros

Mathematical macros are defined twice, with the same meaning:
`latex/macros.tex` for the PDF and the figures, and
`latex/macros-mathjax.tex` for the web. Add new macros to both.

## Languages and profiles

Each language is a [Quarto profile](https://quarto.org/docs/projects/profiles.html):

| File | Role |
|------|------|
| `_quarto.yml` | shared settings: formats, filters, scripts |
| `_quarto-en.yml` | `lang: en`, English title, chapters in `chapters/`, output in `_book/en/` |
| `_quarto-fr.yml` | `lang: fr`, French title, chapters in `chapitres/`, output in `_book/fr/` |

`lang` decides every generated word (labels, "Chapter", "Solution"),
the decimal separator, quotation marks, hyphenation and spacing before
`:` `;` `!` `?` in French. The labels live in two twin tables: `STRINGS`
in `_filters/numbering.lua` (web) and the `\lj@...` macros at the top of
`latex/livrejs.cls` (PDF).

`index.qmd` is shared, because Quarto requires one at the root; it holds
one block per language (`when-profile`).

**One language only.** Delete the other profile file and its chapter
folder, remove `group: [en, fr]` and set `default:` to the language you
keep in `_quarto.yml`, keep only the matching block of `index.qmd`, and
delete the translate button in `sidebar: tools:`. You can also delete
`site/` (the language chooser).

**Another language.** Add a profile file, a `STRINGS` entry in
`numbering.lua` and a branch in `livrejs.cls`, with the matching `babel`
language.

## Customising

| What | Where |
|------|-------|
| Title, subtitle, author, date, institution, department | `_quarto-<lang>.yml` |
| PDF colours | `latex/livrejs-colors.sty` |
| Web colours, fonts, sidebar gradient (`$sidebar-gradient`) | top of `styles/livrejs.scss` |
| PDF page layout, headings, boxes, cover | `latex/livrejs.cls` |
| Labels ("Theorem"...) | `_filters/numbering.lua` and `latex/livrejs.cls` |
| Which environments share a counter | `M.counter` in `_filters/numbering.lua` |
| Bibliography style (web) | `styles/alphabetic.csl` |
| Footer, language button | `book: page-footer` and `sidebar: tools` |

Keep the colours of `livrejs-colors.sty` and `livrejs.scss` in step:
the SCSS file lists the matching LaTeX names.

## Publishing on GitHub Pages

The workflow `.github/workflows/publish.yml` runs on every push to
`main`. It installs Python, Quarto, TinyTeX with the packages above and
Poppler, builds both books, and publishes `_book/` on GitHub Pages:

```
https://<user>.github.io/<repository>/       language chooser
https://<user>.github.io/<repository>/en/    English book (+ book.pdf)
https://<user>.github.io/<repository>/fr/    French book  (+ livre.pdf)
```

To enable it: **Settings → Pages → Build and deployment → Source:
GitHub Actions**. A build takes about five minutes. It can also be
started by hand from the **Actions** tab (**Run workflow**).

On a private repository, Actions minutes are limited by your plan.

## Repository layout

```
├── _quarto.yml               shared configuration
├── _quarto-en.yml            English profile
├── _quarto-fr.yml            French profile
├── index.qmd                 home page (both languages)
├── chapters/                 English chapters
├── chapitres/                French chapters
├── references.bib            bibliography (biblatex)
├── figures/
│   ├── tikz/                 TikZ figures (shared by both languages)
│   └── portraits/            images
├── _filters/
│   ├── livrejs.lua           the filter (Markdown → LaTeX / HTML)
│   ├── numbering.lua         environments, counters, labels in en and fr
│   └── indexer.lua           helper for pre-render.py
├── _scripts/
│   ├── pre-render.py         label index, web bibliography, TikZ → SVG
│   └── post-render.py        web cover, language chooser
├── latex/
│   ├── livrejs.cls           LaTeX class (LuaLaTeX)
│   ├── livrejs-colors.sty    colours shared by the class and the figures
│   ├── template.tex          Pandoc template for the PDF
│   ├── macros.tex            macros (PDF and figures)
│   └── macros-mathjax.tex    the same macros for MathJax
├── styles/
│   ├── livrejs.scss          web theme
│   ├── fonts.css             web fonts
│   ├── alphabetic.csl        web bibliography style
│   ├── mathjax-config.html   MathJax 4 settings
│   └── toc-fix.html          table of contents script
├── site/index.html           language chooser (copied to _book/)
├── docs/                     screenshots for this README
└── .github/workflows/publish.yml
```

## Troubleshooting

| Symptom | Cause and fix |
|---------|---------------|
| `[pre-render] lualatex not found` or `pdftocairo not found` | Install TeX Live or Poppler and make sure they are on your `PATH`. |
| A figure is missing on the web, `figure not compiled` | The TikZ code does not compile on its own. Run `QUARTO_PROFILE=en python3 _scripts/pre-render.py` to see the LaTeX error. |
| `Citation ... undefined`, or "maximum number of runs reached" | `biber` did not run. Check that `biber --version` works. |
| `biber: extracting arm64 binary with lipo failed` (macOS, TeX Live 2026) | The universal `biber` cannot unpack itself. Extract it once: `lipo "$(readlink -f "$(which biber)")" -thin arm64 -output ~/bin/biber` and put `~/bin` first on your `PATH`. |
| Cross-references show `??` on the web | The id is not in `_index-<profile>.json`: check its prefix (`thm:`, `fig:`...) and re-render. |
| `Invalid 'lang' value` warning | A content folder is named like a language code (`en/`, `fr/`). Rename it. |
| The web cover is missing | It is made from the PDF: render the PDF too (`quarto render`, not `--to html`). |

## Licence and credits

The template is released under the [MIT licence](LICENSE). The example
book may be reused freely. The portrait of Euclid (Justus van Gent,
around 1474) is in the public domain (Wikimedia Commons).

If you use the template, a mention or a link is appreciated; see
[CITATION.cff](CITATION.cff). Issues and pull requests are welcome.

Author: Jérôme Soucy, Université Laval.
