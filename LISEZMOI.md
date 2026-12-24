# quarto-livrejs

*[English version: README.md](README.md)*

Un gabarit [Quarto](https://quarto.org) bilingue pour les livres de
mathématiques. Une seule source Markdown produit **un site Web** et **un
PDF composé par LuaLaTeX**, en **français et en anglais**, avec la même
numérotation, les mêmes renvois et la même apparence dans les deux.

Il est tiré du manuel libre *Mathématiques et technologie* (Université
Laval). Le dépôt contient le moteur et un court livre d'exemple qui
utilise toutes ses possibilités.

![La version Web](docs/web.png)

![La version PDF : couverture et trois pages](docs/pdf.png)

## Sommaire

- [Possibilités](#possibilités)
- [Démarrage rapide](#démarrage-rapide)
- [Dépendances](#dépendances)
- [Fonctionnement](#fonctionnement)
- [Rédiger un livre](#rédiger-un-livre)
- [Langues et profils](#langues-et-profils)
- [Personnaliser](#personnaliser)
- [Publier sur GitHub Pages](#publier-sur-github-pages)
- [Organisation du dépôt](#organisation-du-dépôt)
- [Dépannage](#dépannage)
- [Licence et crédits](#licence-et-crédits)

## Possibilités

|                         | Web                                   | PDF                                   |
|-------------------------|---------------------------------------|---------------------------------------|
| Théorèmes, définitions, exemples, remarques, lemmes, corollaires, algorithmes | encadrés de couleur numérotés par chapitre | encadrés `tcolorbox`, mêmes numéros |
| Notes historiques, encadrés « Pour la classe » et « Outil » | couleurs et icônes propres | idem |
| Démonstrations          | titre en italique, ∎                  | démonstration à la `amsthm`, □        |
| Exercices               | numérotés ; solution dépliable        | numérotés ; solutions regroupées à la fin du livre, avec liens dans les deux sens |
| Équations               | MathJax 4 (STIX Two), numérotées `(1.1)` | `equation` de LaTeX, mêmes numéros |
| Renvois                 | `\ref`, `\eqref`, d'un chapitre à l'autre | LaTeX natif                       |
| Figures                 | TikZ compilé une fois, servi en SVG   | le même code TikZ, inséré tel quel    |
| Tableaux                | style booktabs, légende numérotée     | `booktabs`                            |
| Programmes              | coloration, bouton de copie, légende numérotée | `listings`, même légende     |
| Notes                   | notes en marge                        | notes de bas de page                  |
| Bibliographie           | étiquettes alphabétiques `[Kle72]`, identiques au PDF | `biblatex` alphabetic    |
| Nombres                 | `\num`, `\SI`, `\ang` (syntaxe siunitx), virgule décimale en français | siunitx |
| Portraits, citations    | portrait à côté du texte ; encadré de citation | idem                         |
| Figures interactives    | Observable JS                         | remplacées par une figure statique    |
| Couverture              | première page du PDF, avec lien vers le PDF | dessinée par la classe (TikZ)   |
| Langues                 | français et anglais, avec bouton de langue | `babel`, `csquotes`, locale de `siunitx` |

## Démarrage rapide

1. Cliquez sur **Use this template** dans GitHub (ou faites une
   bifurcation ou un clone du dépôt).
2. Installez les [dépendances](#dépendances).
3. Compilez et prévisualisez :

   ```bash
   quarto preview --profile fr    # livre français, aperçu en direct
   quarto preview                 # livre anglais (profil par défaut)
   quarto render --profile fr     # site et PDF français → _book/fr/
   quarto render --profile en     # site et PDF anglais  → _book/en/
   ```

   Après les deux rendus, ouvrez `_book/index.html` : il dirige les
   visiteurs vers le livre dans la langue de leur navigateur.
4. Remplacez les chapitres d'exemple par les vôtres (voir
   [Rédiger un livre](#rédiger-un-livre)), puis indiquez le titre,
   l'auteur et l'établissement dans `_quarto-fr.yml` et `_quarto-en.yml`.

Pour une seule langue, supprimez l'autre profil (voir
[Langues et profils](#langues-et-profils)).

## Dépendances

| Outil | Version | Sert à |
|-------|---------|--------|
| [Quarto](https://quarto.org/docs/get-started/) | 1.4 ou plus récente (testé avec 1.10) | tout le rendu |
| Une distribution TeX : [TeX Live](https://tug.org/texlive/), MacTeX ou TinyTeX (`quarto install tinytex`) | 2023 ou plus récente | LuaLaTeX, `biber` et les paquets ci-dessous |
| Python | 3.8 ou plus récent, bibliothèque standard seulement | `_scripts/pre-render.py` et `post-render.py` |
| [Poppler](https://poppler.freedesktop.org) (`pdftocairo`) | toute version | TikZ → SVG pour le Web, couverture PDF → PNG |

Installez Poppler avec `brew install poppler` (macOS), `sudo apt install
poppler-utils` (Debian, Ubuntu) ou `choco install poppler` (Windows).

**Paquets LaTeX.** Une installation complète de TeX Live contient tout.
Avec TinyTeX, Quarto installe la plupart des paquets manquants pendant la
compilation du PDF, mais pas ceux du script des figures ni `biber`.
Installez-les une fois :

```bash
tlmgr install biber biblatex csquotes standalone pgf pgfplots xkeyval \
  xstring mathtools amsmath tools fontspec unicode-math luaotfload lualibs \
  lua-uni-algos luatex85 babel-french babel-english hyphen-french siunitx \
  translations tcolorbox environ trimspaces answers titlesec fancyhdr \
  needspace eso-pic ccicons xurl fontawesome5 booktabs listings parskip \
  microtype geometry hyperref xcolor etoolbox l3packages tex-gyre fira \
  newcomputermodern
```

**Polices.** Le PDF utilise TeX Gyre Termes (texte), New Computer Modern
Math (formules), Fira Sans (titres) et Fira Mono (code), toutes fournies
avec TeX Live. La version Web charge Fira Sans, Fira Mono et STIX Two Text
depuis Google Fonts (`styles/fonts.css`) et STIX Two Math depuis MathJax.

## Fonctionnement

Chaque `quarto render` ou `quarto preview` passe par quatre étapes.

```
_scripts/pre-render.py   ─┐  1. index des étiquettes, bibliographie Web, TikZ → SVG
                          │
_filters/livrejs.lua     ─┤  2. Markdown → LaTeX (PDF) ou HTML (Web),
  (numbering.lua,         │     avant le traitement de Quarto (pre-ast)
   indexer.lua)           │
Quarto + Pandoc          ─┤  3. site Web (thème : styles/livrejs.scss)
  + LuaLaTeX + biber      │     PDF (classe : latex/livrejs.cls)
                          │
_scripts/post-render.py  ─┘  4. couverture Web tirée de la page 1 du PDF,
                                choix de la langue à la racine de _book/
```

1. **Avant le rendu** (`_scripts/pre-render.py`). Lit les chapitres du
   profil actif et produit :
   - `_index-<profil>.json` : le numéro de chaque chapitre, section,
     théorème, figure, tableau, programme, équation et exercice. La
     version Web en a besoin pour les renvois entre chapitres, puisque
     chaque chapitre est une page HTML distincte ;
   - `_bibliography-web.json` : la bibliographie en CSL-JSON, avec les
     mêmes étiquettes alphabétiques que biblatex ;
   - `figures/web/<langue>/*.svg` : chaque `figures/tikz/*.tikz` compilé
     avec les polices, couleurs, macros et la langue du livre, puis
     converti en SVG. Seules les figures modifiées sont recompilées.
2. **Filtre** (`_filters/livrejs.lua`). S'exécute avant Quarto (`at:
   pre-ast`) et transforme les classes décrites plus bas en environnements
   LaTeX pour le PDF ou en HTML pour le Web. Sur le Web, il numérote tout
   exactement comme LaTeX, à l'aide de l'index.
3. **Quarto** produit le site avec le thème `livrejs.scss` et le PDF avec
   `latex/template.tex` et `latex/livrejs.cls`.
4. **Après le rendu** (`_scripts/post-render.py`). Convertit la première
   page du PDF en `cover.png`, affichée sur la page d'accueil, et copie
   `site/index.html` dans `_book/index.html`.

Tous les fichiers produits sont ignorés par Git (`.gitignore`).

## Rédiger un livre

Les chapitres sont des fichiers Quarto Markdown ordinaires. Le filtre
reconnaît les classes ci-dessous. Chaque environnement a un nom anglais et
un alias français : l'un ou l'autre fonctionne dans les deux langues.

### Environnements

```markdown
::: {.theoreme #thm:banach title="Théorème du point fixe de Banach"}
Une contraction de $\R$ a exactement un point fixe.
:::

::: {.demonstration}
...
:::
```

| Classe (anglais) | Alias français | Titre (en / fr) | Couleur |
|------------------|----------------|-----------------|---------|
| `.theorem` | `.theoreme` | Theorem / Théorème | bleu |
| `.proposition` | | Proposition | bleu |
| `.lemma` | `.lemme` | Lemma / Lemme | bleu |
| `.corollary` | `.corollaire` | Corollary / Corollaire | bleu |
| `.definition` | | Definition / Définition | bleu |
| `.example` | `.exemple` | Example / Exemple | bleu |
| `.remark` | `.remarque` | Remark / Remarque | bleu |
| `.algorithm` | `.algorithme` | Algorithm / Algorithme | bleu |
| `.historical` | `.historique` | Historical note / Note historique | beige |
| `.classroom` | `.secondaire` | In the classroom / Pour la classe | ocre |
| `.tool` | `.outil` | Tool / Outil | vert |
| `.proof` | `.demonstration` | Proof / Démonstration | aucune |
| `.excerpt` | `.extrait` | encadré de citation | gris |

Attributs : `#id` (pour y renvoyer), `title="..."` (ou `titre`) et
`needspace="12"` pour garder le titre et l'encadré sur la même page du
PDF.

Dans une définition, écrivez un terme défini sous la forme
`[terme]{.defi}` (ou `.term`) : il est mis en gras et en couleur.

### Exercices et solutions

```markdown
## Exercices {.unnumbered .exercices}

:::: {.exercice #exo:composition}
Énoncé.

a) Première partie.
b) Deuxième partie.

::: solution
Solution.
:::
::::
```

- La classe de titre `.exercices` (ou `.exercises`) ouvre la section
  d'exercices du chapitre.
- `.exercice .python` et `.exercice .classe` (ou `.classroom`) ajoutent
  une icône et une couleur.
- Dans le PDF, le paquet `answers` écrit chaque solution dans
  `sol-ch<N>.tex`. La page qui contient `::: {.book-solutions}`
  (`solutions.qmd`) les imprime, chapitre par chapitre. Sur le Web,
  chaque solution se déplie sous son exercice.

### Figures, tableaux, programmes

````markdown
::: {#fig:rotation}
![](../figures/tikz/rotation.tikz)

Légende, après l'image.
:::

::: {#tab:isometries}
Légende, avant le tableau.

| A | B |
|---|---|
| 1 | 2 |
:::

```{.python #lst:iteration caption="Itération de point fixe."}
print("bonjour")
```
````

- Un fichier `.tikz` ne contient qu'un `tikzpicture`. Il est inséré par
  `\input` dans le PDF et compilé en SVG pour le Web. Les couleurs de
  `latex/livrejs-colors.sty` et les macros de `latex/macros.tex` sont
  disponibles.
- Les images matricielles (`.png`, `.jpg`) fonctionnent normalement ;
  `width="60%"` est respecté dans les deux formats.
- Options des tableaux : `colonnes="lcc"` (ou `columns`) et
  `espacement="1.2"` (ou `spacing`).
- Les préfixes `fig:`, `tab:`, `lst:` et `eq:` sont obligatoires pour
  les figures, tableaux, programmes et équations numérotés.

### Renvois et équations

Utilisez partout la syntaxe LaTeX, y compris pour le Web :

```markdown
le théorème \ref{thm:banach}, l'équation \eqref{eq:affine}, le chapitre \ref{chap:transformations}

\begin{equation}\label{eq:affine}
  f(x) = ax + b
\end{equation}
```

Donnez un identifiant à chaque titre de chapitre
(`# Titre {#chap:nom}`) pour pouvoir y renvoyer. La syntaxe `@fig-...`
de Quarto n'est pas utilisée.

### Autres blocs

| Balisage | Résultat |
|----------|----------|
| `[@Klein1872]` | citation, étiquette alphabétique |
| note `[^1]` | note en marge (Web), en bas de page (PDF) |
| `::: {.portrait src="../figures/portraits/euclide.jpg" legende="..." credit="..."}` | portrait à côté du texte ; `position="droite"`, `largeur="0.3"` |
| `\num{1234.5}`, `\SI{15}{\percent}`, `\ang{60}` | nombres dans la langue du livre |
| `::: {.content-visible when-format="html"}` | Web seulement (par exemple une figure interactive) |
| `::: {.content-visible when-profile="fr"}` | livre français seulement |
| ```` ```{ojs} ```` | cellule Observable JS (Web seulement) |

### Pages particulières

| Page | Balisage |
|------|----------|
| Accueil (`index.qmd`) | `# Titre {.unnumbered .preface}` puis un bloc `::: {.credits}` : dans le PDF, il devient la couverture, la page de crédits (avec ce titre) et la table des matières |
| Annexes | énumérées sous `appendices:` ; numérotées A, B, etc. |
| Solutions | `::: {.book-solutions}` |
| Bibliographie | `::: {#refs}` |

### Macros

Les macros mathématiques sont définies deux fois, avec le même sens :
`latex/macros.tex` pour le PDF et les figures, et
`latex/macros-mathjax.tex` pour le Web. Ajoutez toute nouvelle macro aux
deux fichiers.

## Langues et profils

Chaque langue est un [profil Quarto](https://quarto.org/docs/projects/profiles.html) :

| Fichier | Rôle |
|---------|------|
| `_quarto.yml` | réglages communs : formats, filtres, scripts |
| `_quarto-fr.yml` | `lang: fr`, titre français, chapitres dans `chapitres/`, sortie dans `_book/fr/` |
| `_quarto-en.yml` | `lang: en`, titre anglais, chapitres dans `chapters/`, sortie dans `_book/en/` |

La langue (`lang`) détermine tous les mots produits (titres
d'environnements, « Chapitre », « Solution »), le séparateur décimal, les
guillemets, la coupure des mots et les espaces avant `:` `;` `!` `?` en
français. Les titres sont dans deux tables jumelles : `STRINGS` dans
`_filters/numbering.lua` (Web) et les macros `\lj@...` au début de
`latex/livrejs.cls` (PDF).

`index.qmd` est commun aux deux langues, car Quarto en exige un à la
racine ; il contient un bloc par langue (`when-profile`).

**Une seule langue.** Supprimez l'autre fichier de profil et son dossier
de chapitres ; dans `_quarto.yml`, retirez `group: [en, fr]` et mettez
votre langue dans `default:` ; gardez seulement le bloc correspondant
d'`index.qmd` et supprimez le bouton de langue (`sidebar: tools:`). Vous
pouvez aussi supprimer `site/` (le choix de la langue).

**Une autre langue.** Ajoutez un fichier de profil, une entrée `STRINGS`
dans `numbering.lua` et une branche dans `livrejs.cls`, avec la langue
`babel` correspondante.

## Personnaliser

| Quoi | Où |
|------|----|
| Titre, sous-titre, auteur, date, établissement, département | `_quarto-<langue>.yml` |
| Couleurs du PDF | `latex/livrejs-colors.sty` |
| Couleurs et polices du Web, dégradé de la barre latérale (`$sidebar-gradient`) | début de `styles/livrejs.scss` |
| Mise en page du PDF, titres, encadrés, couverture | `latex/livrejs.cls` |
| Titres (« Théorème »...) | `_filters/numbering.lua` et `latex/livrejs.cls` |
| Environnements qui partagent un compteur | `M.counter` dans `_filters/numbering.lua` |
| Style de la bibliographie (Web) | `styles/alphabetic.csl` |
| Pied de page, bouton de langue | `book: page-footer` et `sidebar: tools` |

Gardez les couleurs de `livrejs-colors.sty` et de `livrejs.scss`
accordées : le fichier SCSS indique les noms LaTeX correspondants.

## Publier sur GitHub Pages

Le flux de travail `.github/workflows/publish.yml` s'exécute à chaque
envoi (`push`) sur `main`. Il installe Python, Quarto, TinyTeX avec les
paquets ci-dessus et Poppler, compile les deux livres et publie `_book/`
sur GitHub Pages :

```
https://<utilisateur>.github.io/<dépôt>/       choix de la langue
https://<utilisateur>.github.io/<dépôt>/fr/    livre français (+ livre.pdf)
https://<utilisateur>.github.io/<dépôt>/en/    livre anglais  (+ book.pdf)
```

Pour l'activer : **Settings → Pages → Build and deployment → Source :
GitHub Actions**. Une compilation prend environ cinq minutes. On peut
aussi la lancer à la main depuis l'onglet **Actions** (**Run workflow**).

Sur un dépôt privé, les minutes d'Actions sont limitées selon votre
forfait.

## Organisation du dépôt

```
├── _quarto.yml               configuration commune
├── _quarto-en.yml            profil anglais
├── _quarto-fr.yml            profil français
├── index.qmd                 page d'accueil (deux langues)
├── chapters/                 chapitres anglais
├── chapitres/                chapitres français
├── references.bib            bibliographie (biblatex)
├── figures/
│   ├── tikz/                 figures TikZ (communes aux deux langues)
│   └── portraits/            images
├── _filters/
│   ├── livrejs.lua           le filtre (Markdown → LaTeX / HTML)
│   ├── numbering.lua         environnements, compteurs, titres en/fr
│   └── indexer.lua           auxiliaire de pre-render.py
├── _scripts/
│   ├── pre-render.py         index des étiquettes, bibliographie Web, TikZ → SVG
│   └── post-render.py        couverture Web, choix de la langue
├── latex/
│   ├── livrejs.cls           classe LaTeX (LuaLaTeX)
│   ├── livrejs-colors.sty    couleurs communes à la classe et aux figures
│   ├── template.tex          gabarit Pandoc du PDF
│   ├── macros.tex            macros (PDF et figures)
│   └── macros-mathjax.tex    les mêmes macros pour MathJax
├── styles/
│   ├── livrejs.scss          thème Web
│   ├── fonts.css             polices Web
│   ├── alphabetic.csl        style de la bibliographie Web
│   ├── mathjax-config.html   réglages de MathJax 4
│   └── toc-fix.html          script de la table des matières
├── site/index.html           choix de la langue (copié dans _book/)
├── docs/                     captures d'écran des README
└── .github/workflows/publish.yml
```

## Dépannage

| Symptôme | Cause et solution |
|----------|-------------------|
| `[pre-render] lualatex not found` ou `pdftocairo not found` | Installez TeX Live ou Poppler et vérifiez qu'ils sont dans le `PATH`. |
| Une figure manque sur le Web, `figure not compiled` | Le code TikZ ne compile pas seul. Lancez `QUARTO_PROFILE=fr python3 _scripts/pre-render.py` pour voir l'erreur LaTeX. |
| `Citation ... undefined` ou « maximum number of runs reached » | `biber` ne s'est pas exécuté. Vérifiez que `biber --version` fonctionne. |
| `biber: extracting arm64 binary with lipo failed` (macOS, TeX Live 2026) | Le `biber` universel n'arrive pas à se décompresser. Extrayez-le une fois : `lipo "$(readlink -f "$(which biber)")" -thin arm64 -output ~/bin/biber`, puis placez `~/bin` en tête du `PATH`. |
| Des renvois affichent `??` sur le Web | L'identifiant n'est pas dans `_index-<profil>.json` : vérifiez son préfixe (`thm:`, `fig:`...) et relancez le rendu. |
| Avertissement `Invalid 'lang' value` | Un dossier de contenu porte le nom d'un code de langue (`en/`, `fr/`). Renommez-le. |
| La couverture Web manque | Elle est tirée du PDF : compilez aussi le PDF (`quarto render`, sans `--to html`). |

## Licence et crédits

Le gabarit est distribué sous [licence MIT](LICENSE). Le livre d'exemple
peut être réutilisé librement. Le portrait d'Euclide (Juste de Gand, vers
1474) est dans le domaine public (Wikimedia Commons).

Si vous utilisez le gabarit, une mention ou un lien est apprécié ; voir
[CITATION.cff](CITATION.cff). Les signalements (*issues*) et les
demandes de fusion (*pull requests*) sont les bienvenus.

Auteur : Jérôme Soucy, Université Laval.
