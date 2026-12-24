#!/usr/bin/env python3
"""Runs before every render (project.pre-render in _quarto.yml).

1. Label index: number of every theorem, figure, table, section,
   exercise... of the whole book (chapters 1, 2... and appendices A, B...),
   written to _index-<profile>.json. The filter uses it for
   cross-references between chapters in the web version.
2. Web bibliography: _bibliography-web.json (CSL-JSON) copies
   references.bib with the biblatex "alphabetic" labels ([Kle72]), read
   from the .bbl of the latest PDF build (or computed the same way).
3. TikZ figures: every figures/tikz/<name>.tikz is compiled as a
   standalone document (same fonts, colours and macros as the book, in the
   book's language), then converted to SVG in figures/web/<lang>/. Only
   modified figures are recompiled.

The active profile (en, fr...) comes from QUARTO_PROFILE, set by Quarto;
its book contents are read from _quarto-<profile>.yml.

Can also be run by hand:  QUARTO_PROFILE=fr python3 _scripts/pre-render.py
"""
import concurrent.futures as cf
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
os.chdir(ROOT)

TIKZ = ROOT / "figures" / "tikz"
LATEX = ROOT / "latex"
# Above this size, a figure (thousands of points) is served as PNG.
SVG_MAX = 1_500_000
TEXT_WIDTH_PT = 13.5 / 2.54 * 72.27  # \textwidth of livrejs.cls (13.5 cm)

FIGURE_TEMPLATE = r"""\documentclass[11pt,tikz,border=1pt]{standalone}
\usepackage{amsmath}
\usepackage{mathtools}
\usepackage{fontspec}
\usepackage[%(babel)s]{babel}
\usepackage{siunitx}
\sisetup{locale = %(locale)s}
\setmainfont{TeX Gyre Termes}
\IfFontExistsTF{Fira Sans}{\setsansfont{Fira Sans}[Scale=MatchLowercase]}{}
\usepackage{unicode-math}
\IfFontExistsTF{NewCMMath-Book.otf}{\setmathfont{NewCMMath-Book}}{}
\usepackage{livrejs-colors}
\usepackage{pgfplots}
\pgfplotsset{compat=1.18}
%(numbers)s
\input{macros}
\begin{document}
\input{%(figure)s}
\end{document}
"""


def log(*a):
    print("[pre-render]", *a, file=sys.stderr)


# ── Profile and book contents ────────────────────────────────────────────
def default_profile():
    text = (ROOT / "_quarto.yml").read_text(encoding="utf-8")
    m = re.search(r"^profile:\s*\n(?:\s+.*\n)*?\s+default:\s*\[?\s*([\w-]+)", text, re.M)
    return m.group(1) if m else "default"


PROFILE = (os.environ.get("QUARTO_PROFILE") or default_profile()).split(",")[0].strip()
PROFILE_FILE = ROOT / f"_quarto-{PROFILE}.yml"


def config_text():
    return PROFILE_FILE.read_text(encoding="utf-8") if PROFILE_FILE.exists() \
        else (ROOT / "_quarto.yml").read_text(encoding="utf-8")


def yaml_list(key):
    """The .qmd files listed under `key:` (chapters, appendices)."""
    files, inside, indent = [], False, 0
    for line in config_text().splitlines():
        m = re.match(r"^(\s*)%s:\s*$" % key, line)
        if m:
            inside, indent = True, len(m.group(1))
            continue
        if not inside:
            continue
        if not line.strip() or line.strip().startswith("#"):
            continue
        item = re.match(r"^\s*-\s*(?:part:\s*|href:\s*)?\"?([\w./-]+\.qmd)\"?\s*$", line)
        if item:
            files.append(item.group(1))
        elif re.match(r"^\s*-\s*part:|^\s+chapters:", line):
            continue
        elif len(line) - len(line.lstrip()) <= indent:
            break
    return files


def language():
    m = re.search(r"^lang:\s*\"?([\w-]+)", config_text(), re.M)
    lang = (m.group(1) if m else "en").lower()
    return "fr" if lang.startswith("fr") else "en"


LANG = language()


def chapters():
    return yaml_list("chapters") + yaml_list("appendices")


def numbered(file):
    """Quarto numbers every chapter except index.qmd and {.unnumbered}."""
    if Path(file).name == "index.qmd":
        return False
    text = (ROOT / file).read_text(encoding="utf-8")
    m = re.search(r"^# .*$", text, re.M)
    return bool(m) and not re.search(r"\{[^}]*(\.unnumbered|-)[ }]", m.group(0))


def chapter_numbers():
    """1, 2, 3... for chapters, A, B, C... for appendices, None otherwise."""
    res, n = {}, 0
    for f in yaml_list("chapters"):
        if numbered(f):
            n += 1
            res[f] = str(n)
        else:
            res[f] = None
    n = 0
    for f in yaml_list("appendices"):
        if numbered(f):
            res[f] = chr(65 + n)
            n += 1
        else:
            res[f] = None
    return res


# ── 1. Label index ───────────────────────────────────────────────────────
def build_index():
    labels, files = {}, {}
    numbers = chapter_numbers()
    appendices = set(yaml_list("appendices"))
    with tempfile.TemporaryDirectory() as tmp:
        for f in chapters():
            num = numbers[f]
            out = Path(tmp) / (Path(f).stem + ".json")
            cmd = ["quarto", "pandoc", f, "-f", "markdown",
                   "-L", "_filters/indexer.lua", "-M", "output=%s" % out,
                   "-t", "json", "-o", os.devnull]
            if num:
                cmd += ["-M", "chapter=%s" % num]
            subprocess.run(cmd, check=True)
            html = str(Path(f).with_suffix(".html"))
            files[f] = {"chapter": num, "html": html, "appendix": f in appendices}
            for k, v in json.loads(out.read_text(encoding="utf-8")).items():
                v["file"] = html
                labels[k] = v
    log("profile %s (%s): %d labels" % (PROFILE, LANG, len(labels)))
    return {"files": files, "labels": labels}


# ── 2. Web bibliography ──────────────────────────────────────────────────
def bbl_labels():
    """labelalpha of the most recent PDF build."""
    res = {}
    for bbl in sorted(ROOT.glob("*.bbl"), key=lambda p: p.stat().st_mtime):
        t = bbl.read_text(encoding="utf-8", errors="replace")
        for e in re.split(r"\\entry\{", t)[1:]:
            key = e.split("}", 1)[0]
            m = re.search(r"\\field\{labelalpha\}\{([^}]*)\}", e)
            if m:
                res[key] = m.group(1)
    return res


def computed_label(item):
    """Same rule as biblatex alphabetic: Kle72, BD85, ABC+99."""
    names = [a.get("family", a.get("literal", "?")) for a in
             item.get("author", item.get("editor", []))] or ["?"]
    names = [re.sub(r"^(von|van|de|der|du|la|le)\s+", "", n) for n in names]
    if len(names) == 1:
        e = names[0][:3]
    elif len(names) <= 3:
        e = "".join(n[0] for n in names)
    else:
        e = "".join(n[0] for n in names[:3]) + "+"
    year = str(item.get("issued", {}).get("date-parts", [[""]])[0][0])
    return e + year[-2:]


def bibliography():
    bib = ROOT / "references.bib"
    if not bib.exists():
        return
    r = subprocess.run(["quarto", "pandoc", str(bib), "-f", "biblatex",
                        "-t", "csljson"], capture_output=True, text=True, check=True)
    items = json.loads(r.stdout)
    bbl = bbl_labels()
    for it in items:
        it["citation-label"] = bbl.get(it["id"]) or computed_label(it)
    # Disambiguation letters (biblatex extraalpha: ORa, ORb...) among the
    # references actually cited, sorted like biblatex.
    cited = set()
    for f in chapters():
        cited |= set(re.findall(r"(?<![\w.])@([A-Za-z][\w:-]*)",
                                (ROOT / f).read_text(encoding="utf-8")))
    groups = {}
    for it in items:
        if it["id"] in cited:
            groups.setdefault(it["citation-label"], []).append(it)
    for grp in groups.values():
        if len(grp) > 1:
            grp.sort(key=lambda it: (str(it.get("author", "")),
                                     str(it.get("issued", "")), it.get("title", "")))
            for k, it in enumerate(grp):
                it["citation-label"] += chr(97 + k)
    (ROOT / "_bibliography-web.json").write_text(
        json.dumps(items, ensure_ascii=False, indent=1), encoding="utf-8")


# ── 3. TikZ figures ──────────────────────────────────────────────────────
WEB = ROOT / "figures" / "web" / LANG


def dependencies(src):
    deps = [src, LATEX / "macros.tex", LATEX / "livrejs-colors.sty"]
    code = src.read_text(encoding="utf-8")
    for m in re.finditer(r"\\input\{([^}]*)\}", code):
        deps += [Path(p) for p in glob.glob(str(ROOT / m.group(1)))]
    return deps


def width_pt(svg):
    with open(svg, encoding="utf-8") as f:
        head = f.read(2000)
    m = re.search(r'width="([\d.]+)(pt)?"', head)
    return float(m.group(1)) * (72.27 / 72) if m else None


def compile_figure(src):
    name = src.stem
    svg, png = WEB / (name + ".svg"), WEB / (name + ".png")
    target = svg if svg.exists() else png
    if target.exists():
        t = target.stat().st_mtime
        if all(d.stat().st_mtime <= t for d in dependencies(src)):
            return name, "up to date"
    with tempfile.TemporaryDirectory() as tmp:
        tex = Path(tmp) / (name + ".tex")
        tex.write_text(FIGURE_TEMPLATE % {
            "babel": "french" if LANG == "fr" else "english",
            "locale": "FR" if LANG == "fr" else "UK",
            "numbers": (r"\pgfkeys{/pgf/number format/.cd, use comma, 1000 sep={\,}}"
                        if LANG == "fr" else ""),
            "figure": "figures/tikz/" + name + ".tikz"}, encoding="utf-8")
        env = dict(os.environ, TEXINPUTS=str(LATEX) + "//:")
        r = subprocess.run(["lualatex", "-interaction=nonstopmode", "-halt-on-error",
                            "-output-directory", tmp, str(tex)],
                           cwd=ROOT, env=env, capture_output=True, text=True)
        pdf = Path(tmp) / (name + ".pdf")
        if r.returncode or not pdf.exists():
            errors = [l for l in r.stdout.splitlines() if l.startswith("!")]
            return name, "FAILED: " + " / ".join(errors[:3])
        for p in (svg, png):
            p.unlink(missing_ok=True)
        subprocess.run(["pdftocairo", "-svg", str(pdf), str(svg)], check=True)
        if svg.stat().st_size > SVG_MAX:
            svg.unlink()
            subprocess.run(["pdftocairo", "-png", "-r", "250", "-singlefile",
                            "-transp", str(pdf), str(WEB / name)], check=True)
            return name, "PNG"
    return name, "SVG"


def figures():
    sources = sorted(TIKZ.glob("*.tikz"))
    if not sources:
        return {}
    for tool in ("lualatex", "pdftocairo"):
        if not shutil.which(tool):
            sys.exit(f"[pre-render] {tool} not found: TikZ figures need a TeX "
                     "distribution (lualatex) and Poppler (pdftocairo). See README.")
    WEB.mkdir(parents=True, exist_ok=True)
    failures = []
    with cf.ThreadPoolExecutor(max_workers=os.cpu_count() or 4) as ex:
        for name, state in ex.map(compile_figure, sources):
            if state != "up to date":
                log("figure %-28s %s" % (name, state))
            if state.startswith("FAILED"):
                failures.append(name)
    # On CI, a figure that does not compile stops the build: otherwise the
    # site would go online with broken images.
    if failures and os.environ.get("CI"):
        sys.exit("[pre-render] %d figure(s) failed: %s" % (len(failures), ", ".join(failures)))
    info = {}
    for src in sources:
        svg, png = WEB / (src.stem + ".svg"), WEB / (src.stem + ".png")
        if svg.exists():
            info[src.stem] = {"web": str(svg.relative_to(ROOT)),
                              "width": width_pt(svg) / TEXT_WIDTH_PT}
        elif png.exists():
            # PNG at 250 dpi: width in points = pixels * 72.27 / 250
            r = subprocess.run(["file", str(png)], capture_output=True, text=True).stdout
            m = re.search(r"(\d+) x \d+", r)
            w = int(m.group(1)) * 72.27 / 250 if m else TEXT_WIDTH_PT
            info[src.stem] = {"web": str(png.relative_to(ROOT)), "width": w / TEXT_WIDTH_PT}
    return info


def main():
    index = build_index()
    bibliography()
    index["figures"] = figures()
    (ROOT / f"_index-{PROFILE}.json").write_text(
        json.dumps(index, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
