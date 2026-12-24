#!/usr/bin/env python3
"""Runs after every render (project.post-render in _quarto.yml).

1. Web cover: the first page of the PDF (the cover drawn by livrejs.cls) is
converted to cover.png in the output directory; the home page shows it and
links it to the PDF. Nothing happens if the PDF was not built (HTML-only
render) or if pdftocairo (Poppler) is missing.
2. Language chooser: site/index.html is copied to _book/index.html, above
   _book/en/ and _book/fr/ (it sends visitors to their language).
"""
import os
import shutil
import subprocess
import sys
from pathlib import Path

out = Path(os.environ.get("QUARTO_PROJECT_OUTPUT_DIR", "_book"))
root = Path(__file__).resolve().parent.parent
chooser = root / "site" / "index.html"
if out.parent.name == "_book" and chooser.exists():
    shutil.copy(chooser, out.parent / "index.html")
pdfs = sorted(out.glob("*.pdf"), key=lambda p: p.stat().st_mtime)
if not pdfs:
    sys.exit(0)
if not shutil.which("pdftocairo"):
    print("[post-render] pdftocairo not found: no web cover", file=sys.stderr)
    sys.exit(0)
subprocess.run(["pdftocairo", "-png", "-singlefile", "-f", "1", "-l", "1",
                "-scale-to", "720", str(pdfs[-1]), str(out / "cover")], check=True)
print(f"[post-render] web cover: {out / 'cover.png'}", file=sys.stderr)
