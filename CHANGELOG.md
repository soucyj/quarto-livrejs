# Changelog

All notable changes to this template are listed here. Versions follow
[Semantic Versioning](https://semver.org).

## 1.0.0 — 2026-12-24

First public release, extracted from the book *Mathématiques et
technologie* (Université Laval).

- One Markdown source, two outputs: a Quarto web site and a PDF typeset by
  LuaLaTeX with the `livrejs` class.
- English and French profiles (`--profile en`, `--profile fr`) sharing the
  same engine; labels, numbers and quotation marks follow `lang`.
- Numbered environments in coloured boxes, proofs, exercises with
  solutions gathered at the end of the PDF, TikZ figures converted to SVG
  for the web, booktabs tables, code listings, portraits, quotations,
  margin notes, alphabetic bibliography and Observable JS figures.
- GitHub Actions workflow publishing both books on GitHub Pages.
