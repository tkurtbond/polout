# Differences from Basser Lout 3.41

Where polout's behaviour or output differs from the reference's,
deliberately, with the reason and the test that shows it. Any
difference not listed here is a bug (PLAN.md, decision 2).

## The library

- **The program-text packages run `poprg2lout`** (PLAN.md, decision
  12). In `include`, the thirteen packages that format program text
  (`bluef`, `cprintf`, `eiffelf`, `haskellf`, `javaf`,
  `javascriptf`, `npf`, `perlf`, `podf`, `pythonf`, `rslf`, `rubyf`,
  `tclf`) run their filter as `"poprg2lout -r -l<Language>"` where
  upstream's run `"prg2lout -r -l<Language>"`. These 26 command
  words, the packages' `straightquotes` option and dsf's heading
  bookmarks (below) are the only differences
  between polout's library sources (`data/`) and upstream's, but for
  the packages polout adds (below). Test: the cases `prg-languages`
  and `prg-options`.

- **Ada and Oberon-2 packages** (PLAN.md, decision 41). `include`
  has four files upstream's lacks: the setup files `ada` and
  `oberon` and their packages `adaf` and `oberonf`, made from
  Eiffel's, giving `@Ada` and `@Oberon`; `include/README` lists them.
  See "poprg2lout" below and [programs.md](programs.md). Tests:
  `prg-ada-oberon`, `prg-oberon-module`.

- **Straight quotes in program packages** (PLAN.md, decision 42).
  The fourteen program packages but `podf` (`adaf`, `bluef`,
  `cprintf`, `eiffelf`, `haskellf`, `javaf`, `javascriptf`, `npf`,
  `oberonf`, `perlf`, `pythonf`, `rslf`, `rubyf`, `tclf`) have an
  option `straightquotes`, `No` by default, whose `Yes` gives
  poprg2lout `-q`; with `No` they write what they did. See
  "poprg2lout" below and [programs.md](programs.md). Test:
  `prg-straight`.

- **dsf gives every heading a PDF bookmark** (PLAN.md, decision 39).
  `@LargeScaleStructure` in `dsf` has `@HeadingBookmark`, and each
  heading begins with it: the second difference between polout's
  library sources and upstream's. A database file (`.ld`) that holds
  a heading's text holds it too. See "PDF" and "PostScript and EPS"
  below, and [bookmarks.md](bookmarks.md). Tests: the cases with
  headings (`book-floats`, `refs-index` and others, marked `differs`).

## The command line and the environment

- **`--help` and `--version`** (PLAN.md, decision 44), from lout's
  GitHub fork: the usage message and the version string, on standard
  output. lout 3.41 gives error 1.24 for both, and its usage message
  doesn't list them. Tests: `option-help`, `option-version`, `usage`.
- **`SOURCE_DATE_EPOCH`** (PLAN.md, decision 44), from lout's GitHub
  fork: when it is set to a number of seconds since 1970 above 0, it
  is the time that `@Moment&&now` gives and that PostScript's
  `%%CreationDate` and the PDF's `/CreationDate` say, so that two
  runs write the same bytes; else the clock is. lout 3.41 always
  reads the clock. The time is local, as in the fork, so the same
  value gives other dates in other time zones: for UTC, which
  reproducible builds want, set `TZ=UTC0` as well, as in
  `SOURCE_DATE_EPOCH=1747772928 TZ=UTC0 polout doc > doc.ps`. Tests: `epoch-ps`, `epoch-pdf`.
- **A locale whose collation can't be set** (PLAN.md, upstream bug 88),
  such as one that isn't installed, or any UTF-8 locale on NetBSD, is
  warned of (`unable to initialize collation`), and the document is
  set, its index sorted by byte. lout gives the warning and then stops
  with `exiting now (error in definitions)`. With `-l`, or
  `LC_ALL=C`, there is no such warning. Test: `locale-missing`.

## Messages

- **Messages name polout.** A file banner says `polout file "..."`
  where lout's says `lout file "..."`, and so do the program's other
  messages (PLAN.md, decision 6). `tools/normalize` makes them the
  same for comparing.
- **Long lines keep their positions** (PLAN.md, upstream bug 4).
  lout keeps a line number in 20 bits and a column in 12, so a
  message about line 1,048,576 or later, or column 4,096 or later,
  gives a wrong position (line 1,048,576 shows no position at all).
  polout gives the true one. Test: `LoutDiagTest`, and a file of
  over 1,048,576 lines checked by hand (PLAN.md, upstream bug 4); a
  source line can't reach column 4,096, since one of 2,048 bytes is
  too long.
- **Long text doesn't overrun** (PLAN.md, upstream bug 3). Where lout
  writes a message, a quoted word or an index line's fields into a
  512-byte buffer, a longer one overruns it, with no telling what
  follows. polout writes all of it. Tests: `LoutStringsTest`, and
  the case `message-long-word`, where lout crashes.
- **`-e` with `-r` keeps every run's messages** (PLAN.md, upstream
  bug 8). lout opens the `-e` file again on each run, over itself,
  and loses the last run's messages; polout opens it once, so it
  holds what lout writes to standard error without `-e`. Test: the
  case `runs-error-file`.
- **`-r` cuts `.lt` from a file's name once** (PLAN.md, upstream bug
  9). lout cuts it again on every run, so with `-r2` its second run
  reads `a.lt.lt` as `a` and stops; polout cuts it once, as on the
  first run, on every run. Test: the case `runs-suffix-twice`.
- **`-m` with no number says 0** (PLAN.md, upstream bug 10), where
  lout says whatever its stack held. Test: none, since lout's number
  differs from run to run.
- **A line deleted as too wide is placed at its paragraph** (PLAN.md,
  upstream bug 57). For a line of an unfilled paragraph (`lines
  @Break` and the like), or one that begins where a galley's stub
  was, lout's error 23.7, "object deleted (too wide for ...
  paragraph)", gives whatever position its memory last held: a line
  of another paragraph or file, or 1,1. polout gives the paragraph's
  position, or the galley's. Test: `plain-lines-deleted`, where lout
  gives three lines of one paragraph three positions.
- **A scaled `@IncludeGraphic` is named so** (PLAN.md, upstream bug
  81). lout's warning 13.7, "... scaled horizontally by factor ...
  (too wide)", names `@SysIncludeGraphic` for `@IncludeGraphic` as
  well; polout names the keyword used. Test: the case
  `incgraphic-too-wide`.

## Reading Lout

- **A long line at a block's end is reported** (PLAN.md, upstream bug
  11). Where a line of 2,048 bytes or more crosses the end of one of
  the 8,192-byte blocks lout reads, lout writes before its buffer and
  carries on; polout gives the fatal error 2.15, "line is too long".
  Test: the case `line-too-long-block`.
- **`@Include` without `{` reads what follows once** (PLAN.md,
  upstream bug 12). After warning 2.9, lout reads the token after
  `@Include` a second time, counting its newlines twice, so later
  messages give later lines than the true ones; polout's are true.
  Test: the case `include-no-brace-lines`.
- **An `@Include` name that is not a word is skipped** (PLAN.md,
  upstream bug 13). After error 2.10, lout reads the object again as
  text; polout reads on after it. Test: the case `include-not-word`.
- **A precedence too large to hold is too high** (PLAN.md, upstream
  bug 14). lout's wraps, and it may say "precedence is too low (10
  substituted)"; polout says "precedence is too high (100
  substituted)". Test: the case `def-precedence-overflow`.
- **Verbatim lines have no limit** (PLAN.md, upstream bug 16).
  `@Verbatim` and `@RawVerbatim` in lout drop what is past a line's
  512th byte and the line breaks after it; polout keeps them. Test:
  the case `verbatim-long-line`, where lout prints nothing of the
  block.
- **`else` among the words of a `@Yield`'s choice is taken as such
  in a `@BackEnd @Case`** (PLAN.md, upstream bug 17). lout, reading
  `@BackEnd @Case` ahead of time, does not take `{ PDF else }` as
  matching every back end, as it does in any other `@Case`; polout
  does. Test: the case `yield-else-among`.

## Objects

- **`@Next` does not overflow** (PLAN.md, upstream bug 25). lout
  reads the number as an `int`, so `@Next 99999999999` gives
  `1215752192` and `@Next 2147483647` gives `-2147483648`; polout
  increments the digits, giving `100000000000` and `2147483648`.
  Test: `LoutManifestTest`.
- **`@Next` keeps `@Strut`** (PLAN.md, upstream bug 24). lout's new
  word loses the strut of the word it replaces; polout's keeps it.
  Test: the case `next-strut`.
- **`@Next` passes over a galley** (PLAN.md, upstream bug 79), where
  lout fails an assertion: `@Next { 3 x @FootNote { f } }`. Test: the
  case `next-galley`.
- **A bad `@IncludeGraphic` doesn't count toward the expansion limit**
  (PLAN.md, upstream bug 22). In lout each one deleted (warning 8.37)
  brings fatal error 8.40, "maximum depth of symbol expansion",
  nearer, so about 2,000 of them stop it; polout counts none. Test: the
  case `incgraphic-bad-depth`.
- **`@Plus` and `@Minus` do not overflow** (PLAN.md, upstream bug
  26). lout's result past an `int`'s range is undefined; polout's is
  exact (`2147483647 @Plus 1` is `2147483648`), and an operand
  outside an `int`'s range gives `???`, as one that is not a number
  does in both. Test: `LoutManifestTest`.
- **Warnings 8.11 and 8.12 print `???` for a tag that is not a word**
  (PLAN.md, upstream bug 27), where lout prints whatever the memory
  holds. Test: `LoutManifestTest`.

## Fonts and character mappings

- **An LCM file's codes go to 255** (PLAN.md, upstream bug 29).
  lout takes a code of 256, which its error 38.9 gives as the
  largest, and writes it past the end of its tables; polout gives
  error 38.9 for it, saying the largest is 255. Test: `lcm-code-256`,
  a font of the case's own whose mapping ends with code 256, where
  lout gives a fatal error about a character on another line.
- **A map with no `;` in an LCM file ends its line** (PLAN.md,
  upstream bug 30), where lout reads it again for ever; and a line
  with a code but no name has no name, where lout takes the line
  before's. Test: `LoutFontsTest`.
- **Kerning tables have no fixed size** (PLAN.md, upstream bug 31).
  lout writes past its tables when `StartKernPairs` gives fewer pairs
  than follow (or 0), and gives the wrong kern once a font has more
  than 255 different kern sizes; polout's are right. Test:
  `LoutFontsTest`.
- **Ligature lists do not overflow** (PLAN.md, upstream bug 32),
  where lout writes past its table on a line of many empty `L ;`
  clauses. Test: `LoutFontsTest`.
- **Characters a font lacks measure 0** (PLAN.md, upstream bug 33),
  where lout's sizes for them are whatever its memory held. Test:
  `LoutFontsTest`.
- **`@Mapping { - }` gives a font no characters** (PLAN.md, upstream
  bug 34), where lout crashes; such a font is not recoded. Test:
  `LoutFontsTest`.
- **A bad font size with no current font is error 37.48** (PLAN.md,
  upstream bug 35), where lout gives warning 37.47 and takes the size
  of a font that does not exist, and crashes. Test: the case
  `font-size-no-font`.
- **OpenType and TrueType fonts** (PLAN.md, Phase 14.3, decision
  24), polout's own: a `@FontDef` whose `@Metrics` ends in `.otf` or
  `.ttf` names the font file itself, found on the font path as an
  AFM file is, where lout reads only AFM files. Its metrics, kern
  pairs and `liga` ligatures are what an AFM file of the font would
  give, by the rules in PLAN.md 14.3.4, but that a glyph the font
  gives to several characters is each one's (decision 46), where an
  AFM file has it for one only. `@ExtraMetrics` cannot be given with
  one (new error 37.74). New error 37.71 for a font file that cannot
  be read, and warning 37.72 for a glyph whose outline cannot be
  read, which then has no ink. Tests: `otf-latin1` and
  `otf-latin1-plain`, whose output `tools/otfref` finds the same as
  lout's with AFM files made from the fonts, `otf-name-differs`,
  `otf-bad-glyph`, `otf-bad-file`, `otf-extra-metrics`,
  `otf-shared-glyph` and `otf-pdf-shared-glyph`.
  In PDF such a font is embedded, as a subset of the glyphs shown
  (named `ABCDEF+Name`), with a `ToUnicode` map so its text can be
  searched and copied; a glyph that cannot be read is embedded empty.
  New warning 50.12 if the subset cannot be made, when the font is
  named but not embedded. Tests: `otf-pdf`, `otf-pdf-graphic`,
  `otf-pdf-bad-glyph`, `otf-pdf-name-differs`.
  In PostScript such a font is embedded too, in the setup, under its
  `@Name`: a TrueType font as a Type 42 font, a CFF one as a FontType
  2 font, which makes the document LanguageLevel 3. Its subset keeps
  every glyph the font's mapping gives, as `@Graphic` may show any.
  The trailer lists it as a supplied resource, not a needed one; the
  pages are as before. A CID-keyed CFF font is embedded as a CIDFont
  under a FontType 3 font of the `@Name` (decision 51). New warning
  49.24 when a font cannot be embedded (a subset that cannot be made)
  and 49.25 when no temporary file can be made to hold the output
  back; the font is then needed, as an AFM font is. Tests:
  `otf-latin1`, `otf-name-differs`, `otf-bad-glyph`, `otf-graphic`,
  `otf-cid`, `otf-pdf-cid`. A font's PostScript name, which warning
  37.31 compares with `@Name`, is the first the OpenType
  specification allows (decision 51; `otf-postscript-name`).
- **UTF-8 input under `-8`** (PLAN.md, Phase 14.4, decisions 29 to
  34), polout's own: the document's files are read as UTF-8, and
  each character is turned into its font's code when its word is
  set; the library is read as before. PostScript and PDF are what
  lout writes for the document in its fonts' 8-bit encoding; plain
  text, messages and database files are in UTF-8, and PDF document
  information holding a character above 255 is in UTF-16.
  New error 2.50 (a bad UTF-8 sequence), warning 2.51 (a quoted word
  with both `\ddd` over 127 and UTF-8) and warning 37.80 (a
  character with no code in its font, set as a space). Without `-8`
  nothing changes. [utf8.md](utf8.md) says how. Tests: `utf8-text`,
  `utf8-plain`, `utf8-cross`, `utf8-errors`, `utf8-pdf`.
- **Any glyph the font has, under `-8`** (PLAN.md, Phase 14.5,
  decisions 35 to 38), polout's own: a character with no code in its
  font's `@Mapping`, but a glyph in the font, is set from the glyph,
  its word going onto a page of the face, a font polout makes whose
  codes from 128 are given as words need them; AFM and OpenType
  fonts, in PostScript, PDF and plain text, with kerning, ligatures,
  small capitals and hyphenation in the patterns' encoding. A word
  with more such characters than a page holds is split across pages;
  new warning 37.81 where one cannot be. [utf8.md](utf8.md) says
  how. Tests: `utf8-page-afm`, `utf8-page-afm-pdf`, `utf8-page-otf`,
  `utf8-page-otf-pdf`, `utf8-page-overflow`, `utf8-page-overflow-pdf`,
  `utf8-page-plain`.
- **`@Char` of any glyph the font has, under `-8`** (PLAN.md, Phase
  14.7, decision 42), polout's own: lout drops `@Char name` with
  warning 8.32 where the font's `@Mapping` has no code for `name`;
  under `-8` polout sets the font's glyph of that name from a page
  of the face, so `@Char quotesingle` is a straight quote. Without
  `-8` nothing changes. [utf8.md](utf8.md) says how. Tests:
  `char-glyph`, `char-glyph-pdf`, `char-glyph-plain`, and
  `char-glyph-latin1` (without `-8`, as lout).

## Languages and hyphenation

- **Packed hyphenation files keep every pattern** (PLAN.md, upstream
  bug 36). lout loses from each `.lp` file it makes the last pattern
  or exception of its `.lh` file. polout's `.lp` files keep it, and
  differ from lout's in a byte at the start of the strings and in
  every string offset, so the two programs' `.lp` files are not
  interchangeable. Tests: the cases `hyph-pack` and `init-library`,
  `LoutHyphTest`.
- **The 64th language is fatal error 43.8** (PLAN.md, upstream bug
  37), where lout writes past its tables. Test: the case
  `langdef-too-many`.
- **A hyphenation file with no patterns hyphenates nothing**
  (PLAN.md, upstream bug 38), where lout reads past its trie. Test:
  `LoutHyphTest`.
- **No break inside a ligature after punctuation** (PLAN.md,
  upstream bug 39). lout, in a word after `k` punctuation characters,
  allows a break inside a ligature and stops the break `k` places
  on: `(benef-icent)`, where polout gives `(benefi-cent)`. Test:
  `LoutHyphTest`.
- **A packed hyphenation file that is cut short or broken is error
  36.17**, where lout reads on and hyphenates from what it read.
  Test: `hyph-packed-short`.

## Sizes, breaking and filling

- **An adjusted size under `@Scale` is scaled as found** (PLAN.md,
  upstream bug 40). When a size inside `@Scale` changes after it was
  found, lout scales the change by the factor rounded down to a whole
  number, so by 0 for a factor below 1; polout scales it by the
  factor, as when the size was first found. lout, filling a
  receptacle under `1.5 @Scale`, sets what follows over its last
  line. Test: the case `scale-galley-size`.
- **No byte is read from outside a word** (PLAN.md, upstream bugs 42
  to 45, and Phase 6's smaller fixes). Where lout reads the byte
  before an empty word's text, a style that a word does not have, an
  object it has disposed of, or a field it never set, when breaking,
  filling and sizing, polout reads none: an empty word has no last
  character, a margin-kerned word takes its hyphenation from the word
  it is cut from, and unset style fields are 0 and false. lout's
  results here depend on what memory held, so there is no fixed
  output to differ from. Test: none shows a difference; the cases
  that break and fill paragraphs (`doc-paragraphs`, `doc-tbl-rotate`)
  give lout's output.
- **An object too high for any page overflows its page** (PLAN.md,
  decision 43). When an object that must go onto the page, such as
  a `@Display` or an unbreakable table, is more than twice as high
  as the space for it, lout warns "will try elsewhere" (19.12 or
  19.14). No page is higher, so lout sets nothing more, and the rest
  of the document is lost, with exit status 0. polout sets the
  object anyway, running past the bottom of its page (in PostScript
  and PDF, off the bottom of the paper), and goes on,
  with the new warning 19.16 or 19.17, "object too high for ...
  space; page will overflow", in every back end. A smaller object is
  still scaled to fit, as lout scales it. Lout's GitHub fork does the
  same in plain text only (`docs/developer/lout-github-fork.md`).
  The User's Guide in plain text is one such document: lout's stops
  after 264 lines, in its table of contents, since the `@Graph`
  options' summary is too high for a page, and polout's
  runs to its end. Tests: `tall-object-plain`, `tall-object-ps`.

## Databases

- **Index files name polout** (PLAN.md, decision 6). A database
  index (`.li`) begins `00 polout Version 0.5.0 (ported from Basser
  Lout 3.41) database index file` where lout's begins `00 Basser Lout
  Version 3.40 (June 2013) database index file`. Each program takes an index
  whose first line names another version as out of date and makes it
  again from its data file, so polout and lout each rebuild the
  other's indexes. `tools/normalize` makes the line the same for
  comparing. Test: `db-index-other-version`, whose index lout wrote,
  and which polout makes again.
- **Large databases** (PLAN.md, upstream bug 47). lout numbers a
  database's symbols in 8 bits and counts its index's lines in 16, so
  a database of more than 255 symbols, or an index of more than 65,535
  lines, goes wrong; polout's have no such limits.
- **Damaged indexes** (PLAN.md, upstream bugs 46 and 49). polout keeps
  an index's last line when it has no newline, which lout drops; warns
  `undefined symbol in database file` for a header line it cannot
  read, where lout reads past it; and skips an entry naming a symbol
  its header does not give. Test: `db-index-no-newline`, where lout
  loses the entry on the last line; `db-index-unknown-symbol`, where
  lout's output happens to be the same.
- **Database indexes are in byte order** (PLAN.md, upstream bug 1).
  lout sorts every index (`.li`) by the collation of the locale it
  runs in, and searches it, under `-M`, by the collation of the
  locale the later run is in, though nothing records the first; so
  a library installed in one locale loses entries under `-M` in
  another (`@Word&&abstract` printed as `??`). polout sorts and
  searches every index but the cross reference database's (`lout.li`)
  by byte, in any locale, so in a collating locale such as
  `en_US.UTF-8` its `.li` files are in another order than lout's.
  `lout.li` is sorted by the locale's collation, as lout's is, since
  its order is that of the index's and the reference list's entries.
  Tests: `db-index-bytes`, whose index lout writes in another order;
  `db-library-locale`, `-M` under `en_US.UTF-8` with the build tree's
  library, installed under `LC_ALL=C`, where polout used to print
  `??` and now gives lout's output.

## Cross references

- **An unresolved cross reference's tag names its own file**
  (PLAN.md, upstream bug 55). lout gives the stand-in for an
  unresolved cross reference whatever file position its memory last
  held, and the tag it generates for it names that file; polout gives
  it the cross reference's position. Nothing shows under `-s`. Test:
  `db-retrieve`, which polout used to stop on.
- **A parameter first in a paragraph is written as its value**
  (PLAN.md, upstream bug 20). Writing a closure to a database (`.ld`),
  lout replaces each parameter of its own that it invokes, and whose
  value is a word, with that word, but, in a parameter that is a
  paragraph, misses the first: so `@Index { @Name, the @Role }` inside
  a definition with `@Name { Kingston }` is written as
  `{@@V @Name}, the author`, where polout writes `Kingston, the
  author`. The entry is shorter, and the offsets in `lout.li` and the
  `.ld` file after it smaller; what is printed is the same. Test:
  `ld-first-parameter`.

## PostScript and EPS

- **A compressed graphic's name is one argument to gunzip** (PLAN.md,
  upstream bug 6). lout runs `gunzip -c` through the shell with the
  name unquoted, so a name with a space or a shell character fails
  or runs what it says; polout runs gunzip itself. Test:
  `eps-gz-space`, where lout prints no graphic.
- **No empty line after an EPS file's needed resources** (PLAN.md,
  upstream bug 50). lout keeps the line ending of the last
  `%%DocumentNeededResources:` or `%%+` line of an included EPS file
  in the resource's name, so the trailer has an empty line after it.
  Test: `eps-needs-resources`.
- **`@PrependGraphic` lines are not cut** (PLAN.md, upstream bug 51).
  lout breaks a line of a prepended file after 2,047 bytes; polout
  copies it whole. Test: `prepend-long-line`.
- **Graphics nested too deeply are error 49.7** (PLAN.md, upstream bug
  53). lout writes past the end of its graphics state stack, and
  crashes, at 46 nested `@Graphic`s; polout reports the error. Test:
  `graphic-too-deep`.

- **Headings' bookmarks as pdfmarks** (PLAN.md, decision 39). Where
  each heading, or `@Bookmark`, is printed, polout writes a `/DEST`
  pdfmark, and after the last page an `/OUT` pdfmark for each and a
  `/DOCVIEW`, which gs and Distiller turn into PDF bookmarks and
  printers ignore. lout writes none. Tests: `bookmark-book-ps`, and
  the cases with headings.

## Plain text

- **What ends in the page's last column is printed** (PLAN.md,
  upstream bug 56). lout's plain-text back end deletes a word or a
  `@PlainGraphic` fill that ends in the last column of the page, with
  warning 51.1 or 51.4, as if it were off the page; 51.1 gives
  whatever position lout's memory held. polout prints it. Test:
  `plain-last-column`.

## PDF

- **Bookmarks** (PLAN.md, decision 39). polout's PDF has an outline:
  a bookmark for every heading (chapter, section, subsection,
  appendix, part and the rest), nested, closed, each going to the top
  of its heading, and it opens with them shown
  (`/PageMode /UseOutlines`). A new symbol, `level @Bookmark title`,
  makes others. lout's PDF has none. [bookmarks.md](bookmarks.md)
  says how. Tests: `bookmark-book-pdf`, `bookmark-direct`,
  `bookmark-utf8`, `pdf-doc`, `pdf-compressed`.
- **`-z` turns PDF compression off** (PLAN.md, Phase 11). polout is
  built with compression, as the reference's compressing build is,
  and `-z` gives what lout built without it gives: page streams
  written as they are. lout has no such option; `-u` lists it as
  polout's. The cases of PDF use it, so their expected results can be
  read and are made with the reference built without compression
  (`tools/runcase` leaves `-z` out for the reference); `pdf-compressed`
  is compared with the compressing build. Characters after it
  (`-zq`) are usage message 1.36. Test: `usage`, `option-z-extra`,
  and the `pdf-` cases.
- **PDF can be written to a pipe** (PLAN.md, upstream bug 2). lout
  takes the offsets of its objects, the `startxref` number and each
  page stream's length from `ftell`, which fails on a pipe, so
  `lout -PDF ... | ...` writes a damaged file. polout counts the bytes
  it writes. Test: `pdf-pipe`.
- **`-r` with `-PDF` lays out every run for PDF** (PLAN.md, upstream
  bug 58). lout lays out each run but the last as PostScript, so
  `@BackEnd` is `PostScript` in them, and the cross references they
  leave for the last run are PostScript's. polout's `-r` gives what
  as many separate runs give. Test: `pdf-runs-backend`.
- **A link's destination option is read** (PLAN.md, upstream bugs 59
  and 60). In `__link_source=<<name __FitH>>` lout never finds the
  option, takes the whole as the link's name and leaves the link out
  as unresolved; with no option it writes a destination of six
  elements, `/XYZ null null null /Fit`, which is not one. polout
  writes the destination the option asks for, and `/XYZ null null
  null` without one. Test: `pdf-link-dest`.
- **`__pick` reads all its values** (PLAN.md, upstream bugs 61 and
  62). lout skips a character after each comma, so `__pick(2,30,40)`
  is 0, and stops with error 48.32 unless the value picked is the
  last. Test: `pdf-pick`.
- **A failed assertion in PDF's graphics names its function**
  (PLAN.md, upstream bug 63): `__div(1, 0)` gives "assert failed in
  PDFPage_EvalExpr", where lout's message stops at "in". Test:
  `pdf-div-zero`.
- **Long links and expressions** (PLAN.md, upstream bug 64). lout
  stops with error 48.34 or 48.35 at an expression or link in a
  `@Graphic` of more than 512 bytes; polout takes it. Test:
  `pdf-long`.
- **Degrees in PDF graphics** (PLAN.md, upstream bug 66). The
  library's `d` (degrees) is `__mul(__loutd, x)` in PDF, and lout
  doesn't know `__loutd`, so an angle in a graphic stops it with error
  48.33. polout's `__loutd` is 1, as PostScript's `dg` is. (In
  polout the library's `d` is PostScript's `dg` in PDF too, by the
  rule that the PostScript branch is taken, below, so only a graphic
  that writes `__loutd` itself reaches it.) Test: `pdf-degrees`.
- **A page's last text is closed** (PLAN.md, upstream bug 80). lout
  closes text (`)]TJ`, `ET`) only when it next writes to the page, so
  a page whose last mark is text, with no `Q` after it, as an object
  printed without a document's page setup, ends in the middle of a
  string, and viewers show it blank. polout closes it at the page's
  end. Test: `pdf-baselinemark` (differs).
- **Scales are kept in PDF** (PLAN.md, upstream bug 82). lout's PDF
  leaves out a scale within 1% of 1, and writes scale and rotation
  factors with two decimals, so a scaled object is drawn up to 1%
  larger or smaller than the room Lout gave it. polout writes every
  scale, and both kinds of factor with four decimals, as PostScript
  does. Test: `pdf-scale`.
- **A `@LinkDest` first in `|` or `/` is kept** (PLAN.md, upstream
  bug 83). lout writes no destination for a `@LinkDest @Null` that
  begins a `|` or `/` concatenation, as in
  `{ aa @LinkDest @Null |0i Beta }`; polout writes it, in PostScript
  and PDF. Test: `linkdest-first-in-cat`.
- **An `@HSpan` or `@VSpan` out of place is an empty object**
  (PLAN.md, upstream bug 84), as warning 12.15 says, where lout stops
  with "assert failed in FAPO HSPAN/VSPAN!". It happens, for one,
  when a document uses `@Tbl` without `@SysInclude { tbl }`. Test:
  `span-out-of-place`.
- **A font may have any number of ligatures** (PLAN.md, upstream bug
  86), where lout's table holds about 500 entries and more is fatal
  error 37.2. polout does not give 37.2. Tests: `LoutFontsTest`,
  `otf-shared-glyph`, `otf-pdf-shared-glyph`.
- **An accented character is set from its unaccented form only if
  the font has that form** (PLAN.md, upstream bug 87). Where a font
  lacks `é` lout sets it with `e`'s metrics, even in a font that has
  no `e` either, such as a Hebrew font; `é` then has no width and no
  warning, and is drawn as a missing glyph, a box from an embedded
  font. polout replaces it by a space with warning 37.60, as for any
  character the font lacks. Test: `afm-unaccented-missing`.
- **PDF does what lout's PDF leaves out** (PLAN.md, decision 19 and
  Phase 14.1), always, with no option to turn it off:
  - `@HMirror` and `@VMirror` mirror in PDF, where lout prints the
    object unmirrored. Test: `pdf-mirror`.
  - `@LinkSource`, `@LinkDest` and `@URLLink` make links (bsf's
    `@CrossLink`, `@ExternalLink` and `@PageMark` with them), where
    lout makes none; so every PDF of the doc packages has `/Dests`.
    New warnings 50.5, 50.6 and 50.7, PostScript's 49.14 and its
    neighbours in their words. Test: `pdf-links`.
  - Every font resource has `/FirstChar`, `/LastChar`, `/Widths` and
    a `/FontDescriptor` from its AFM, the standard 14 too; fonts are
    still not embedded. Test: `pdf-fonts`, and every PDF case that
    prints text.
  - `@IncludeGraphic` of a JPEG or PNG file draws the image in PDF,
    its size its pixels at its density; lout gives 50.4. A PNG's
    `tRNS` is ignored (drawn opaque), and 16 bits a sample become 8.
    New warning 50.8 for an image that can't be read. In PostScript
    such files get lout's diagnostics, as before. Tests:
    `pdf-images`, `pdf-images-bad`, `ps-images`.
  - Textures draw in PDF, as tiling patterns, where lout draws every
    texture solid. New warning 50.9 for a texture whose PostScript
    the PDF back end can't evaluate (an error in its PostScript, or a
    colour where a pattern should be, as `"1 setgray"`), which is
    then drawn solid. A `@Box` (bsf) with `paint` and
    `texture` stays solid in PDF, as data/ asks. `-t` draws them
    solid. Tests: `pdf-textures`, `pdf-textures-bad`,
    `pdf-textures-off`.
- **PDF draws `@Graphic` and EPS files** (PLAN.md, decisions 22 and
  23 and Phase 14.2), where lout's PDF leaves out every graphic not
  written in its own PDF graphic language, and refuses EPS:
  - **PostScript branches.** Under `-PDF`, a `@BackEnd @Case` takes its
    `PostScript` branch when it has one. A `PDF` branch is taken only
    when there is no `PostScript` one. So the packages (bsf, `@Diag`,
    `@Graph`, `@Fig`, `@Pie`, `@Tab`, equations) lay out and draw in
    PDF as in PostScript, and the library's own PDF branches, which
    leave drawings out and break pages otherwise, are not used. data/
    is unchanged.
  - **PostScript is run.** The PDF back end runs PostScript, as a
    printer would: z49's prologue, each `@PrependGraphic` and
    `@SysPrependGraphic` file, and the text of each `@Graphic`. The
    painting is written as PDF operators. One PostScript state lasts
    each page, as in PostScript, and what a page defines is undone at
    its end, as `pgsave restore` undoes it. A `@Graphic` whose text
    holds `__` is lout's PDF graphic language, and is written into the
    page as lout writes it.
  - **New warnings.** 50.10, "@Graphic not drawn in full, as PDF
    cannot (...)", is for a graphic that fails, draws what PDF can't
    draw, or runs too long; it is given once for each `@Graphic`.
    50.11, "@PrependGraphic file ... not run in full, as PDF cannot
    (...)", is the same for a prepended file. In lout's PDF a prepended
    file is never read.
  - **EPS.** `@IncludeGraphic` of an EPS file is run by the same
    interpreter, and what it can't run (an image, say) is made a
    PDF form by `gs -sDEVICE=pdfwrite -dEPSCrop`, when gs is on PATH
    and `-S` is not given. gs clips to the file's
    `%%HiResBoundingBox` when it has one, so a stroke past that box
    is cut where PostScript draws it whole. Otherwise warning 50.4,
    as in lout, now ends with the reasons, such as "(undefined in
    image; no gs to run)".
  - **Textures in a string.** coltex's string texture in a font with
    metrics, which 14.1 drew solid, is drawn.
  - **`@Outline`** outlines its words in PDF, as in PostScript
    (stroked in the colour, filled white); lout's PDF ignores it and
    shows them plainly. Test: `pdf-outline`.
  - **`glyphshow`** shows a glyph by name, by the code its font's
    mapping gives it, else, in an OpenType or TrueType font, by its
    glyph id. A glyph the font does not have is left out with 50.10,
    where PostScript shows `.notdef`. Tests: `pdf-glyphshow`,
    `otf-pdf-glyphshow` (polout bug 7, 2026-12-17).

  Tests: the `pdf-graphic-` cases (bsf, diag, graph, fig, pie, tab,
  eq, user, loop), `pdf-eps-interp`, `pdf-eps-gs` and `pdf-eps-bad`
  (the last two only where gs is the version that made them),
  `pdf-outline`, `pdf-page-restore`, `pdf-images`, `pdf-textures-bad`, and the manuals' PDF, rendered
  beside their PostScript (`tools/rendercompare`).

## Filters

- **A filter's standard output follows what polout has written**
  (PLAN.md, upstream bug 67). A `@Filter` command that writes to its
  standard output, rather than into `@FilterOut`, writes into lout's
  output. lout runs it with `system()` without flushing, so its text
  lands ahead of whatever stdio still holds, at a place set by the
  size of the buffer rather than by the document. polout flushes its
  standard output before each command, so the text follows everything
  written before the filter ran. Test: `filter-stdout`, where lout
  puts the filter's line ahead of the first page and polout after it.

## poprg2lout

- **Long lines** (PLAN.md, upstream bug 68). prg2lout reads its input
  in lines of at most 1023 bytes and takes the first longer line as
  the end of the input, closing any token open there. poprg2lout
  reads lines of any length. Test: `prg2lout-long-line`.
- **Long tokens** (PLAN.md, upstream bug 69). A string that runs on
  over lines past 1023 bytes stops prg2lout with "internal error
  (token too long)"; poprg2lout takes it. Test: `prg2lout-long-token`.
- **"cannot open error file" ends its line** (PLAN.md, upstream bug
  70); prg2lout's doesn't. Test: `prg2lout-error-file-unopened`.
- **RSL's `isin`** (PLAN.md, upstream bug 74). prg2lout writes
  `@A sym{element @PO` for it, leaving a brace open; poprg2lout
  closes it. Test: `prg2lout-rsl-isin`.
- **Exit status 1 after every error** (PLAN.md, upstream bug 75).
  prg2lout exits with 0 after "missing -l option" and "expected new
  delimiter here"; poprg2lout exits with 1, as after its other errors.
  Tests: `prg2lout-no-language`, `prg2lout-bad-delimiter`.
- **RSL's `||`** (PLAN.md, upstream bug 76). prg2lout never matches
  it, its string and command being swapped; poprg2lout prints it as
  eq's `dbar`, which needs the eq package as RSL's `always` and `|-`
  do. Test: `prg2lout-rsl-isin`.
- **Ada and Oberon-2** (PLAN.md, decision 41). poprg2lout takes
  `-lAda` and `-lOberon` (or `-lOberon-2`), which prg2lout lacks, and
  its usage message lists them. Ada's reserved words are keywords in
  any case, a tick after a name begins an attribute, `""` stands for
  `"` in strings, and numbers may be based; Oberon-2's comments nest.
  [programs.md](programs.md) says what each knows. Tests:
  `prg2lout-ada`, `prg2lout-oberon`, `prg2lout-usage`,
  `prg2lout-no-args`.
- **Haskell's block comments nest** (PLAN.md, decision 41), as the
  Haskell 2010 Report has them: prg2lout ends `{- a {- b -} c -}` at
  the first `-}`, printing `c -}` as code; poprg2lout takes it all as
  one comment. Test: `prg2lout-haskell`.
- **`-q`, straight quotes** (PLAN.md, decision 42). poprg2lout's
  `-q`, which prg2lout lacks, writes `'` and `` ` `` in strings,
  characters and comments as `@Char quotesingle` and `@Char grave`,
  which polout sets as straight quotes under `-8`; its usage message
  lists it. Tests: `prg2lout-straight`, `prg2lout-usage`,
  `prg2lout-no-args`.
