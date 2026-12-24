% ═══════════════════════════════════════════════════════════════════════
%  livrejs.cls — a mathematics book class (LuaLaTeX), French or English
%
%  Wide left margin: section numbers and the labels of theorems and
%  exercises sit in the margin. Coloured boxes, a drawn cover, exercises
%  whose solutions are gathered at the end of the book.
%
%  Compile with lualatex (fontspec/unicode-math) and biber.
%
%  Options:
%    en | english   English labels, decimal point (default)
%    fr | french    French labels and typography, decimal comma
%    any other option is passed to the "book" class
%
%  Every label below has a twin in _filters/numbering.lua (web version).
% ═══════════════════════════════════════════════════════════════════════
\NeedsTeXFormat{LaTeX2e}
\ProvidesClass{livrejs}[2026/12/24 v1.0 Mathematics book (fr/en)]

\newif\iflj@french
\DeclareOption{fr}{\lj@frenchtrue}
\DeclareOption{french}{\lj@frenchtrue}
\DeclareOption{en}{\lj@frenchfalse}
\DeclareOption{english}{\lj@frenchfalse}
\DeclareOption*{\PassOptionsToClass{\CurrentOption}{book}}
\ProcessOptions\relax

\LoadClass[11pt,a4paper,oneside,openany]{book}

% ── Maths ────────────────────────────────────────────────────────────
% Loaded before fontspec/unicode-math (otherwise \underbrace and
% \overbrace come out as black bars).
\RequirePackage{amsmath}
\RequirePackage{mathtools}
\RequirePackage{amsthm}

% ── Language and numbers ─────────────────────────────────────────────
\RequirePackage{fontspec}
\RequirePackage{siunitx}
\iflj@french
  \RequirePackage[french]{babel}
  \sisetup{locale = FR}
\else
  \RequirePackage[english]{babel}
  \sisetup{locale = UK}
\fi
% language-aware quotation marks (biblatex titles, \enquote)
\RequirePackage[autostyle=true]{csquotes}

% ── Labels (twins of the STRINGS table in _filters/numbering.lua) ────
\iflj@french
  \newcommand{\lj@theorem}{Théorème}
  \newcommand{\lj@proposition}{Proposition}
  \newcommand{\lj@lemma}{Lemme}
  \newcommand{\lj@corollary}{Corollaire}
  \newcommand{\lj@definition}{Définition}
  \newcommand{\lj@example}{Exemple}
  \newcommand{\lj@remark}{Remarque}
  \newcommand{\lj@historical}{Note historique}
  \newcommand{\lj@classroom}{Pour la classe}
  \newcommand{\lj@tool}{Outil}
  \newcommand{\lj@algorithm}{Algorithme}
  \newcommand{\lj@exercise}{Exercice}
  \newcommand{\lj@exercises}{Exercices}
  \newcommand{\lj@chapter}{Chapitre}
  \newcommand{\lj@listing}{Programme}
  \newcommand{\lj@credits}{À propos de ce livre}
  \newcommand{\lj@openquote}{«}
  \newcommand{\lj@closequote}{»}
\else
  \newcommand{\lj@theorem}{Theorem}
  \newcommand{\lj@proposition}{Proposition}
  \newcommand{\lj@lemma}{Lemma}
  \newcommand{\lj@corollary}{Corollary}
  \newcommand{\lj@definition}{Definition}
  \newcommand{\lj@example}{Example}
  \newcommand{\lj@remark}{Remark}
  \newcommand{\lj@historical}{Historical note}
  \newcommand{\lj@classroom}{In the classroom}
  \newcommand{\lj@tool}{Tool}
  \newcommand{\lj@algorithm}{Algorithm}
  \newcommand{\lj@exercise}{Exercise}
  \newcommand{\lj@exercises}{Exercises}
  \newcommand{\lj@chapter}{Chapter}
  \newcommand{\lj@listing}{Listing}
  \newcommand{\lj@credits}{About this book}
  \newcommand{\lj@openquote}{“}
  \newcommand{\lj@closequote}{”}
\fi

% ── Fonts ────────────────────────────────────────────────────────────
% Each font falls back on one shipped with every TeX Live, so the book
% compiles even without Fira or New Computer Modern.
\setmainfont{TeX Gyre Termes}
\IfFontExistsTF{Fira Sans}
  {\setsansfont{Fira Sans}[Scale=MatchLowercase]}
  {\setsansfont{TeX Gyre Heros}[Scale=MatchLowercase]}
\IfFontExistsTF{Fira Mono}
  {\setmonofont{Fira Mono}[Scale=MatchLowercase]}
  {\setmonofont{TeX Gyre Cursor}[Scale=MatchLowercase]}
\RequirePackage{unicode-math}
\IfFontExistsTF{NewCMMath-Book.otf}
  {\setmathfont{NewCMMath-Book}}
  {\setmathfont{Latin Modern Math}}

% ── Colours and margin ───────────────────────────────────────────────
\RequirePackage{xcolor}
\RequirePackage{livrejs-colors}   % palette shared with the TikZ figures

% Width of the margin column holding the labels
\newlength{\deflabeloffset}
\setlength{\deflabeloffset}{3cm}

% ── Headings ─────────────────────────────────────────────────────────
\RequirePackage{titlesec}
\titleformat{\chapter}[block]
  {\LARGE\sffamily\bfseries\color{sectioncolor}}
  {\hspace*{-\deflabeloffset}\thechapter}{1em}{}
  [\vspace{3pt}\leavevmode\hspace*{-\deflabeloffset}%
   \textcolor{sectioncolor}{\rule{\dimexpr\textwidth+\deflabeloffset\relax}{0.8pt}}]
\titlespacing*{\chapter}{0pt}{2\baselineskip}{1.5\baselineskip}
\titleformat{name=\chapter,numberless}[block]
  {\LARGE\sffamily\bfseries\color{sectioncolor}}{}{0pt}{}
  [\vspace{3pt}\leavevmode\hspace*{-\deflabeloffset}%
   \textcolor{sectioncolor}{\rule{\dimexpr\textwidth+\deflabeloffset\relax}{0.8pt}}]
\titleformat{\section}[block]
  {\large\sffamily\bfseries\color{sectioncolor}}
  {\hspace*{-\deflabeloffset}\thesection}{1em}{}
  [\vspace{2pt}\leavevmode\hspace*{-\deflabeloffset}%
   \textcolor{sectioncolor}{\rule{\dimexpr\textwidth+\deflabeloffset\relax}{0.4pt}}]
\titlespacing*{\section}{0pt}{1.5\baselineskip}{0.75\baselineskip}
\titleformat{\subsection}[block]
  {\normalsize\sffamily\bfseries\color{sectioncolor}}
  {\hspace*{-\deflabeloffset}\thesubsection}{1em}{}
\titlespacing*{\subsection}{0pt}{\baselineskip}{0.5\baselineskip}
\titleformat{\subsubsection}
  {\normalsize\sffamily\color{sectioncolor}}{\thesubsubsection}{1em}{}

% ── Page layout ──────────────────────────────────────────────────────
\RequirePackage[left=5cm, right=2.5cm, top=2.5cm, bottom=2.5cm]{geometry}
\RequirePackage{microtype}
\RequirePackage{parskip}
\RequirePackage{needspace}

\RequirePackage{fancyhdr}
\pagestyle{fancy}
\fancyhf{}
\renewcommand{\chaptermark}[1]{\markboth{\chaptertitlename\ \thechapter.\ #1}{}}
\fancyhead[L]{\small\color{gray!70}\leftmark}
\fancyhead[R]{\small\color{gray!70}\thepage}
\renewcommand{\headrulewidth}{0.3pt}
\renewcommand{\headrule}{%
  {\color{gray!30}\hrule width\headwidth height\headrulewidth}\vskip-\headrulewidth}
\fancypagestyle{plain}{%
  \fancyhf{}\renewcommand{\headrulewidth}{0pt}%
  \fancyfoot[C]{\small\color{gray!70}\thepage}}

% ── Small commands ───────────────────────────────────────────────────
\RequirePackage{xstring}
% A defined term: bold, in the heading colour  ([term]{.defi} in Markdown)
\newcommand{\defi}[1]{\textbf{\color{sectioncolor}#1}}

% ── Tables, graphics ─────────────────────────────────────────────────
\RequirePackage{booktabs}
\RequirePackage[skins,breakable]{tcolorbox}
\RequirePackage{tikz}
\RequirePackage{eso-pic}            % full-bleed cover background
\RequirePackage{pgfplots}
\pgfplotsset{compat=1.18}
% axis ticks: decimal comma in French
\iflj@french\pgfkeys{/pgf/number format/.cd, use comma, 1000 sep={\,}}\fi
\RequirePackage{graphicx}

% ── Activity icons (left of the label, in the margin) ────────────────
\RequirePackage{fontawesome5}
\newcommand{\iconPython}{{\color{infocolor}\faLaptopCode}}
\newcommand{\iconClassroom}{{\color{classroomcolor}\faSchool}}

% ── Source code ──────────────────────────────────────────────────────
\RequirePackage{listings}
\renewcommand{\lstlistingname}{\lj@listing}
\definecolor{codebg}{RGB}{248,248,248}
\definecolor{codecomment}{RGB}{100,100,100}
\lstdefinestyle{styleBase}{
  basicstyle=\small\ttfamily,
  commentstyle=\color{codecomment}\itshape,
  keywordstyle=\color{sectioncolor},
  backgroundcolor=\color{codebg},
  frame=single, framerule=0.4pt, rulecolor=\color{gray!50},
  xleftmargin=6pt, xrightmargin=6pt,
  aboveskip=0.75\baselineskip, belowskip=0.75\baselineskip,
  showstringspaces=false, breaklines=true, columns=flexible,
  keepspaces=true, extendedchars=true,
  literate=
    {é}{{\'e}}1 {è}{{\`e}}1 {ê}{{\^e}}1 {ë}{{\"e}}1
    {à}{{\`a}}1 {â}{{\^a}}1 {ô}{{\^o}}1
    {î}{{\^i}}1 {û}{{\^u}}1 {ù}{{\`u}}1
    {É}{{\'E}}1 {È}{{\`E}}1 {Ç}{{\c{C}}}1 {ç}{{\c{c}}}1,
}
\lstdefinestyle{styleR}{style=styleBase, language=R}
% Python code is a computer activity: green frame and keywords
\lstdefinestyle{stylePy}{style=styleBase, language=Python,
  keywordstyle=\color{infocolor}, rulecolor=\color{infocolor!70}}

% ── Boxes ────────────────────────────────────────────────────────────
\tcbset{thmbox/.style={enhanced, unbreakable, colback=thmboxbg,
  colframe=thmboxbg, boxrule=0pt, arc=0pt, left=10pt, right=10pt,
  top=8pt, bottom=8pt, before skip=0pt, after skip=0.5\baselineskip,
  sharp corners}}
\tcbset{histbox/.style={enhanced, breakable, colback=histboxbg,
  colframe=sectioncolor, boxrule=0pt, leftrule=3pt, arc=0pt, left=10pt,
  right=10pt, top=8pt, bottom=8pt, before skip=0pt,
  after skip=0.5\baselineskip, sharp corners}}
\tcbset{classbox/.style={histbox, colback=classroomboxbg, colframe=classroomcolor}}
\tcbset{infobox/.style={histbox, colback=infoboxbg, colframe=infocolor}}

% ── Theorem-like environments ────────────────────────────────────────
% Theorem, proposition, lemma and corollary share one counter.
\newcounter{thm}[chapter]
\renewcommand{\thethm}{\thechapter.\arabic{thm}}
\newcommand{\lj@counter}[1]{%
  \newcounter{#1}[chapter]%
  \expandafter\renewcommand\csname the#1\endcsname{\thechapter.\arabic{#1}}}
\lj@counter{definition}
\lj@counter{example}
\lj@counter{remark}
\lj@counter{historical}
\lj@counter{classroom}
\lj@counter{tool}
\lj@counter{algorithm}

% Label in the margin, title at the edge of the text.
%   #1 icon (or empty), #2 colour, #3 label, #4 number, #5 title
\newcommand{\lj@heading}[5]{%
  \Needspace{5\baselineskip}%
  \par\addvspace{0.5\baselineskip}\noindent
  \hspace*{-\deflabeloffset}%
  \ifx\relax#1\relax\else\llap{#1\enspace}\fi
  \makebox[\deflabeloffset][l]{\sffamily\bfseries\color{#2}#3~#4}%
  {\sffamily\bfseries\color{#2}#5}\nopagebreak
  \par\addvspace{0.25\baselineskip}\nobreak}

% \lj@env{name}{counter}{label}{box}{icon}{colour}
\newcommand{\lj@env}[6]{%
  \newenvironment{#1}[1]{%
    \refstepcounter{#2}%
    \lj@heading{#5}{#6}{#3}{\csname the#2\endcsname}{##1}%
    \begin{tcolorbox}[#4]}{\end{tcolorbox}}}
\lj@env{theorem}{thm}{\lj@theorem}{thmbox}{}{sectioncolor}
\lj@env{proposition}{thm}{\lj@proposition}{thmbox}{}{sectioncolor}
\lj@env{lemma}{thm}{\lj@lemma}{thmbox}{}{sectioncolor}
\lj@env{corollary}{thm}{\lj@corollary}{thmbox}{}{sectioncolor}
\lj@env{definition}{definition}{\lj@definition}{thmbox}{}{sectioncolor}
\lj@env{example}{example}{\lj@example}{thmbox}{}{sectioncolor}
\lj@env{remark}{remark}{\lj@remark}{thmbox}{}{sectioncolor}
\lj@env{algorithm}{algorithm}{\lj@algorithm}{thmbox}{}{sectioncolor}
\lj@env{historical}{historical}{\lj@historical}{histbox}{}{sectioncolor}
% "In the classroom": notes for teaching the notion (ochre)
\lj@env{classroom}{classroom}{\lj@classroom}{classbox}{\iconClassroom}{classroomcolor}
% "Tool": software suggestions — Desmos, GeoGebra, Python (green)
\lj@env{tool}{tool}{\lj@tool}{infobox}{\iconPython}{infocolor}

% ── Excerpt (quotation from a source, large quotation marks) ─────────
\tcbset{excerptbox/.style={enhanced, breakable, colback=excerptbg,
  colframe=excerptbg, boxrule=0pt, arc=0pt, left=26pt, right=20pt,
  top=12pt, bottom=12pt, before skip=1.3\baselineskip,
  after skip=0.5\baselineskip, sharp corners,
  borderline west={2.5pt}{0pt}{sectioncolor},
  overlay unbroken and first={
    \node[anchor=north west, inner sep=0pt, xshift=3pt, yshift=12pt,
          font=\fontsize{52}{52}\selectfont\itshape, color=sectioncolor!30]
      at (frame.north west) {\lj@openquote};},
  overlay unbroken and last={
    \node[anchor=south east, inner sep=0pt, xshift=-2pt, yshift=-4pt,
          font=\fontsize{52}{52}\selectfont\itshape, color=sectioncolor!30]
      at (frame.south east) {\lj@closequote};},
}}
\newenvironment{excerpt}{\begin{tcolorbox}[excerptbox]}{\end{tcolorbox}}

% ── Exercises and solutions ──────────────────────────────────────────
% Each solution is written to sol-ch<N>.tex (answers package) and read
% back in the "Solutions" chapter at the end of the book. The exercise
% label links to its solution, and the solution label back to the
% exercise.
\RequirePackage{answers}
\newcounter{exercise}[chapter]
\renewcommand{\theexercise}{\thechapter.\arabic{exercise}}
\Newassociation{solution}{Sol}{solutions}
\renewcommand{\theSol}{\theexercise}

\renewenvironment{Sol}[1]{%
  \par\noindent
  \ifcsname lj@exotype@#1\endcsname
    \IfStrEq{\csname lj@exotype@#1\endcsname}{python}%
      {\def\lj@solcolor{infocolor}\llap{\iconPython\enspace}}%
      {\def\lj@solcolor{classroomcolor}\llap{\iconClassroom\enspace}}%
  \else\def\lj@solcolor{sectioncolor}\fi
  \hypertarget{sol.#1}{}%
  {\sffamily\bfseries\color{\lj@solcolor}%
   \ifcsname lj@exoanchor@#1\endcsname
     \hypersetup{linkcolor=\lj@solcolor}%
     \hyperlink{\csname lj@exoanchor@#1\endcsname}{\lj@exercise~#1.}%
   \else \lj@exercise~#1.\fi}\enspace
}{\par\addvspace{0.5\baselineskip}}

% \begin{exercise}[python] or [classroom]: icon and colour of the label
\NewDocumentEnvironment{exercise}{o}{%
  \Needspace{3\baselineskip}%
  \refstepcounter{exercise}%
  \expandafter\xdef\csname lj@exoanchor@\theexercise\endcsname{\@currentHref}%
  \par\addvspace{0.5\baselineskip}\noindent
  \hspace*{-\deflabeloffset}%
  \def\lj@exocolor{sectioncolor}%
  \IfValueT{#1}{%
    \expandafter\xdef\csname lj@exotype@\theexercise\endcsname{#1}%
    \IfStrEq{#1}{python}{\def\lj@exocolor{infocolor}\llap{\iconPython\enspace}}{}%
    \IfStrEq{#1}{classroom}{\def\lj@exocolor{classroomcolor}\llap{\iconClassroom\enspace}}{}}%
  \makebox[\deflabeloffset][l]{%
    \sffamily\bfseries\color{\lj@exocolor}%
    \hypersetup{linkcolor=\lj@exocolor}%
    \hyperlink{sol.\theexercise}{\lj@exercise~\theexercise.}}%
  \ignorespaces
}{\par}

% Sub-questions a), b), c)...
\newenvironment{subquestions}{%
  \begin{enumerate}%
    \renewcommand{\theenumi}{\alph{enumi}}%
    \renewcommand{\labelenumi}{\theenumi)}%
}{\end{enumerate}}

% Exercises section of a chapter: opens the chapter's solution file
\newcommand{\openExercises}{%
  \section*{\lj@exercises}%
  \Opensolutionfile{solutions}[sol-ch\thechapter]}
\newcommand{\closeExercises}{\Closesolutionfile{solutions}}

% Reads back the solutions of one chapter (nothing on the first run)
%   \chapterSolutions{1}{Chapter title}
%   \chapterSolutions[Appendix]{A}{Appendix title}
\newcommand{\chapterSolutions}[3][\lj@chapter]{%
  \IfFileExists{sol-ch#2.tex}{%
    \section*{#1 #2 \textendash\ #3}%
    \input{sol-ch#2}}{}}

% ── Bibliography ─────────────────────────────────────────────────────
\RequirePackage[style=alphabetic, backend=biber]{biblatex}

% ═══════════════════════════════════════════════════════════════════════
%  Cover and credits page
% ═══════════════════════════════════════════════════════════════════════
% Metadata: \title, \author, \date plus the following (filled from
% _quarto.yml by latex/template.tex).
\newcommand{\lj@institution}{}
\newcommand{\lj@department}{}
\newcommand{\lj@subtitle}{}
\newcommand{\institution}[1]{\renewcommand{\lj@institution}{#1}}
\newcommand{\department}[1]{\renewcommand{\lj@department}{#1}}
\newcommand{\subtitle}[1]{\renewcommand{\lj@subtitle}{#1}}

% Decorative pattern (a band of dots); redefine with \coverpattern{...}
\newcommand{\lj@pattern}{%
  \foreach \i in {0,...,55}{%
    \pgfmathsetmacro{\ptx}{\i*0.34}
    \pgfmathsetmacro{\pty}{1.35+1.05*sin(\i*11)}
    \pgfmathsetmacro{\ptr}{0.035+0.075*(1+cos(\i*11))/2}
    \pgfmathsetmacro{\ptop}{0.10+0.30*(1+sin(\i*11+40))/2}
    \fill[coveraccent!85!white, opacity=\ptop] (\ptx,\pty) circle (\ptr);
  }}
\newcommand{\coverpattern}[1]{\renewcommand{\lj@pattern}{#1}}

% \makecover: full-bleed dark background, gold title band, subtitle,
% author, institution and date.
\newcommand{\makecover}{%
\begin{titlepage}
\thispagestyle{empty}
\AddToShipoutPictureBG*{%
  \AtPageLowerLeft{%
  \begin{tikzpicture}
    \fill[covernavy] (0,0) rectangle (\paperwidth,\paperheight);
    % pattern between the title and the author (lengths combined with
    % \paperwidth/\paperheight need explicit units)
    \begin{scope}[shift={(1.1cm,\paperheight-11.2cm-5.6cm)}]
      \clip (0,0) rectangle (\paperwidth-2.2cm,5.6cm);
      \lj@pattern
    \end{scope}
    \fill[coveraccent] (0,\paperheight-8.0cm) rectangle (\paperwidth,\paperheight-4.6cm);
    \node[anchor=north, text=covernavy, align=center,
          text width=\paperwidth-4.4cm, inner sep=0pt]
      at (0.5\paperwidth,\paperheight-4.85cm)
      {\sffamily\bfseries\fontsize{30}{35}\selectfont \@title};
    \node[anchor=north, text=white!80!covernavy, align=center,
          text width=\paperwidth-4.4cm, inner sep=0pt]
      at (0.5\paperwidth,\paperheight-8.5cm)
      {\normalfont\sffamily\Large \lj@subtitle};
    \node[anchor=south, font=\sffamily\bfseries\Large]
      at (0.5\paperwidth,10.15) {\color{white}\@author};
    \node[anchor=south, text=white!65!covernavy, font=\sffamily\footnotesize,
          align=center, text width=\paperwidth-3cm]
      at (0.5\paperwidth,5.9)
      {\MakeUppercase{\addfontfeature{LetterSpace=4.0}%
        \lj@institution\ifx\lj@department\@empty\else\ \textbullet\ \lj@department\fi}};
    \node[anchor=south, text=white!40!covernavy, font=\sffamily\scriptsize]
      at (0.5\paperwidth,4.9) {\MakeUppercase{\@date}};
  \end{tikzpicture}}}
\null
\end{titlepage}
\ClearShipoutPictureBG}

% \creditspage[Title]{text}: back of the cover (licence, credits...)
\newcommand{\creditspage}[2][\lj@credits]{%
\newpage
\thispagestyle{empty}
\vspace*{\fill}
\begingroup
\renewcommand{\labelitemi}{\textcolor{sectioncolor}{\small\textbullet}}
\small
\noindent{\sffamily\bfseries\color{sectioncolor}\large #1}\\[2pt]
{\color{sectioncolor}\rule{\linewidth}{0.6pt}}
\medskip

\noindent #2
\endgroup
\vspace*{\fill}
\newpage}

% ── Hyperlinks (always last) ─────────────────────────────────────────
\RequirePackage{hyperref}
\hypersetup{colorlinks=true, linkcolor=sectioncolor,
  citecolor=sectioncolor, urlcolor=sectioncolor}

\endinput
