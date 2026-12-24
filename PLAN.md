# Plan

polout is a port of Basser Lout 3.41 to idiomatic Oberon-2, built with
poc, the Peaseblossom Oberon Compiler. It reads what lout reads. It
uses lout's packages, fonts, character maps, hyphenation patterns and
databases unchanged (but for one command name, decision 12), and
writes what lout writes. Its commands are `polout` and `poprg2lout`
(decision 4).

The research behind this plan, and the reasons for its choices, are in
[docs/developer/lout-port.md](docs/developer/lout-port.md), called
"the research" below. Its open questions and the user's answers are
recorded under "Decisions".

Each phase ends with its tests passing on Fedora, under valgrind where
the phase says so, and with a commit when the user asks for one. A
phase is marked `[done]` in its heading when it is done, with what was
verified written under it.

## Goal and scope

- **In scope** (the research, "Scope"):
  - `polout` (upstream's `lout`), with the PostScript, EPS, PDF and
    plain-text back ends, and compressed PDF (decision 8);
  - `poprg2lout` (upstream's `prg2lout`);
  - the library data, taken from upstream unchanged except for the
    command name in the program-text packages (decision 12):
    `include`, `data`, `font`, `maps` and `hyph`.
- **The reference** is lout 3.41 built on Fedora
  with the makefile's shipped
  settings (the research, "State upstream"). Output is compared with
  it byte for byte (decision 2).
- **After the port** (Phase 14), each step by the user's decision but
  kept in view from the start (decision 3): UTF-8 input, OpenType and
  TrueType fonts, and making what only PostScript can do work in PDF
  too. The research, "Beyond the port", weighs each. Message
  catalogues are later still.
- **Out:** the debugging code (`-d`), and the DOS and Mac variants.

## Decisions

These began as the research's open questions. Each records the
user's answer and its date, or is marked **open** with the
recommendation. Do not settle an open one silently: ask the user, then
record the answer here with its date.

1. **Licence** (decided 2026-11-23): GPL version 3 or later, as
   upstream, for all of polout, including new code. Each module
   translated from the C keeps upstream's header (copyright Jeffrey H.
   Kingston) in its first comment, with a line saying it was
   translated. `COPYING` is upstream's.
2. **Exactness** (decided 2026-11-23), as poroff's decision 2:
   - Output is byte-identical to the reference's, after the
     normalizing in "Testing". This covers standard output, standard
     error and exit status, and the database and index files a run
     leaves behind.
   - Each deliberate difference is listed in
     `docs/user/differences.md` with a test showing it. The fixed
     bugs of decision 9 are deliberate differences by that decision;
     any other difference needs the user's agreement first.
3. **Characters** (decided 2026-11-23): 8-bit, as upstream (Latin-1
   input, with fonts' encodings from the LCM maps), mapped onto
   Oberon's 8-bit `CHAR`. UTF-8 comes later (Phase 14), but the user
   asked that it be kept in view from the start, so the design must
   not close it off (the research, "Beyond the port"; "Design" below).
4. **Names and install** (decided 2026-11-23):
   - The commands are **`polout`** and **`poprg2lout`**, installed in
     `$(PREFIX)/bin`, with `PREFIX` defaulting to `~/.local` (until
     2026-12-04 `~/.local/polout`; changed then at the user's request,
     so that the programs are in `~/.local/bin`, already on `PATH`).
   - The library is installed in `$(PREFIX)/lib/polout`, laid out as
     upstream's `lout.lib` (`include`, `data`, `font`, `maps`, `hyph`),
     copied into the repository's `data/` and finished by polout's own
     initializing run (`polout -x`) at install.
   - The directory compiled in is chosen by the build: the build
     tree's for `make test`, `$(PREFIX)`'s for `make install`. The
     `-I`/`-D`/`-F`/`-C`/`-H` flags override it, as in the C.
   - The main modules are `src/polout.Mod` and `src/poprg2lout.Mod`.
     Other modules are prefixed `Lout` (`LoutList`, `LoutDiag`...)
     and `Prg` for poprg2lout.
   - What follows from the new names is decision 12.
5. **Size model** (decided 2026-11-23): `-OC` only, so `INTEGER` is
   32 bits as C's `int` (`FULL_LENGTH`), and `LONGINT` 64.
6. **Version strings** (decided 2026-11-23): polout and poprg2lout
   have **their own version numbers**, and say so wherever the C
   says its own: the PostScript `%%Creator:` line, the PDF
   `/Creator` and `/Producer`, `-V`, and poprg2lout's `-V`. The
   reference writes "Basser Lout Version 3.40 (June 2013)" and
   "prg2lout Version 2.5 (November 2006)" there. polout's string
   keeps upstream's form and credits it. `tools/normalize` replaces
   both programs' version strings in these fixed places with one
   token, so comparisons hold. The version numbers start at 0.1.0 and
   are kept in one module each.
   - The text (decided 2026-11-23, the user taking Claude's wording):
     "polout Version 0.1.0 (Basser Lout 3.41)" and "poprg2lout
     Version 0.1.0 (prg2lout 2.5)", the same string in each place.
     Since 2026-12-24 (the user's choice for polout, poprg2lout made to
     match) they say "(ported from Basser Lout 3.41)" and "(ported from
     prg2lout 2.5)", so that neither seems to be the C program.
   - polout's `-V` prints the time it was compiled, as lout's does
     ("This executable compiled:    15:26:58 Nov 23 2026", C's
     `__TIME__` and `__DATE__`, the day padded with a space).
     `tools/mkconfig` writes the time into `LoutConfig`.
   - A database index's first line (z33.c `DbConvert`) is "00 "
     plus the version string plus " database index file", and an
     index whose first line, from its fourth byte, does not begin with
     the version string is out of date and made again (`DbLoad`). So
     polout writes its own string there too (2026-12-03, Phase 7), and
     `tools/normalize` replaces both. The line sorts before every
     entry in either program. An index lout made is therefore out of
     date to polout, and one polout made to lout: each makes the
     other's again, as lout 3.41 does with 3.40's, which its unchanged
     `LOUT_VERSION` hides.
   - The rest of `-V` keeps lout's lines, with its credits to
     Kingston and its values (directories, the defaults, PDF
     compression, debugging), but for the closing notice, which
     names polout where lout's names Basser Lout.
7. **poprg2lout** (decided 2026-11-23): **all of it**, every
   language prg2lout knows and all of its options, compared with
   `prg2lout` stand-alone and through the packages. It is ported after
   polout's filters work (Phase 12, by decision 11's order).
   Stand-alone tests may come earlier.
8. **PDF compression** (decided 2026-11-23): **on**, as lout built
   with `PDF_COMPRESSION = 1`: page streams are deflated at
   `Z_DEFAULT_COMPRESSION` and marked `/FlateDecode`, through the
   zlib binding polibz (decision 13), linked with the system's zlib.
   - **Which zlib** (checked 2026-11-23): Fedora has only zlib-ng's
     compatible library (`zlib-ng-compat` 2.3.3, whose `zlib.h` says
     "1.3.1.zlib-ng"); Fedora 44 packages no zlib itself. The BSDs'
     base systems have zlib 1.3.2 (FreeBSD 15.1, OpenBSD 7.9) and
     1.3.1 (NetBSD 11.0). zlib 1.4 (released 2026-11-05) is packaged
     nowhere.
   - **Deflate's bytes depend on the library**: on the slides, zlib
     1.4 and zlib-ng 2.3.3 gave PDFs of 55,057 and 55,201 bytes with
     the same text (2026-11-23). So compressed PDF is compared byte
     for byte only on Fedora, where polout and the reference load the
     same `libz.so.1`.
   - **The compressing reference** (built 2026-11-23, by the user's
     decision): the upstream tree's makefile was changed to
     `PDF_COMPRESSION = 1` and `ZLIB = -lz` (the original is kept as
     `makefile.orig`), built with `PREFIX` set to the reference's, and
     its `lout` and `prg2lout` installed in
     a directory of their own. They use the
     3.41 reference's library. Two runs of it and a test build linked
     the same way gave the same PDF but for its date. (zlib 1.4 was
     first fetched, verified by its signature, and unpacked in the
     tree as `zlib/`; the reference no longer uses it.)
   - **Committed PDF cases**, which run on every host, need
     uncompressed output. polout gets an option to turn compression
     off (`-z`, named in Phase 11, 2026-12-03, and settled by the
     user 2026-12-04, characters after it being usage message 1.36,
     as `-8`'s are 1.35; the C turns compression off only in debug
     mode),
     and those cases use it, compared with the uncompressed reference.
     The option is a deliberate difference, listed in
     `docs/user/differences.md`.
9. **Bugs in the C** (decided 2026-11-23): memory bugs **and other
   bugs** are fixed rather than kept, without asking first. A memory
   bug is a read or write past a buffer, through a null or wild
   pointer, or of data left behind by earlier work. Another bug is
   behaviour that is plainly wrong by Lout's own documentation or by
   the C's evident intent (a wrong result, a crash, a message that
   says the wrong thing). Each fix whose output shows it is recorded
   in this file's list of upstream bugs and in
   `docs/user/differences.md`, with a test. Behaviour that is only
   odd, where it is not clear that upstream got it wrong, is still
   raised with the user one case at a time. The User's Guide's known
   crash (a literal word in `lout.li` taken for a symbol) is the first
   expected fix.
10. **Message catalogues** (decided 2026-11-23): English only, as the
    reference prints (its `locale` is empty). Every message keeps its
    C set and number, so catalogues could be added later.
11. **Order** (decided 2026-11-23): PostScript, then plain text, then
    PDF, then poprg2lout, as the phases below are ordered.
12. **What the new names change** (decided 2026-11-23, following
    decision 4):
    - **Messages name the program as `polout`.** The C writes `lout`
      literally in a few places: the file banner before messages
      (`lout file "x":`, z28), the `-c`/`-r` messages (z01), the usage
      text, and prg2lout's message prefix and usage. polout writes
      `polout` and `poprg2lout` there. `tools/normalize` rewrites
      those few fixed forms in the reference's output (never the
      document's own text), so comparisons still hold.
    - **The packages call `poprg2lout`.** Thirteen files in
      `include` (`bluef`, `cprintf`, `eiffelf`, `haskellf`, `javaf`,
      `javascriptf`, `npf`, `perlf`, `podf`, `pythonf`, `rslf`,
      `rubyf`, `tclf`) mention `prg2lout`, and the language packages
      among them run it by name through `@Filter`.
      polout's `data/include` changes those command words to
      `poprg2lout`, and nothing else. That makes `data/` differ from
      upstream's in exactly these words, recorded in
      `docs/user/differences.md`. Comparisons of program-text
      documents run the reference with its own packages and polout
      with its own.
    - **The library variable is `POLOUTLIB`**, not `LOUTLIB`, so a
      `LOUTLIB` set for Fedora's lout or the reference never sends
      polout to another library.
    - The version strings are decision 6.
13. **The zlib binding** (decided 2026-11-23): a separate library,
    **polibz**, binding the standard zlib
    API (`zlib.h`, linked `-lz`), on polibtls's and polibfyaml's
    model. It deflates and inflates, in zlib, raw and gzip formats,
    and computes Adler-32 and CRC-32.
    - Worth a library because polout needs zlib in more than one
      place once the later work comes: page streams now, then PNG
      images and embedded fonts (the research, "Beyond the port"),
      and other projects can use it.
    - The standard API, not zlib-ng's native one (`zlib-ng.h`, `zng_`
      names), because it is the one every host has: Fedora's zlib-ng
      through its compatible library, the BSDs' base zlib. OpenBSD
      7.9 has no zlib-ng package (checked 2026-11-23).
    - polout's PDF back end reaches it through one module
      (`LoutDeflate`).
    - State, 2026-11-23: written, and `make test` (105 checks, 9 halt
      tests, an example) and `make valgrind` pass on Fedora (poc 0.15.0,
      zlib-ng-compat 2.3.3); `gmake test` passes on the six BSD hosts
      against their base zlib; installed in `~/.local/lib/poc` on all
      seven. Its own PLAN.md has the design and findings.
14. **Formatting reals** (decided 2026-11-23): polout **imports
    poc's `RealDigits`** and formats with `RealDigits.Fixed`.
    - It matched glibc's `snprintf` on all 35 million values of
      Phase 1.3's spike.
    - It is internal to poc's runtime, and the reference guide says a
      program does not import it itself, so its interface may change
      with poc.
    - polout's own negative-zero handling goes around it (Phase 1.3).
    - One module of polout calls it, so a change in poc touches one
      place.
15. **`is_cat_op`** (decided 2026-11-23): it is a bug, and is
    fixed. externs.h's `(x)<=TJUXTA` should be `(x)==TJUXTA`. When
    z06 is ported, the fix is checked against the corpus: any
    difference in output is traced to its cause, to make sure nothing
    worked only because of the bug, and recorded under "Upstream
    bugs" and in `docs/user/differences.md`, with a test.
16. **Free lists** (decided 2026-11-23): **used if they speed
    polout up**. Phase 7 measures the corpus with the collector alone
    and with free lists by layout in `LoutList.New` and `Dispose`
    (Phase 1.3's spike halved the time); if they are faster, they
    are kept. The hazard they bring back (a node used after its
    `Dispose`) is then guarded by a debugging switch that turns them
    off, so a difference between the two shows such a use.
    (2026-12-03: the measurement needs the corpus, which first runs
    in Phase 8, so it is made there; see decision 17.)
    **Measured and kept** (2026-12-03, poc 0.16.0, Fedora): free lists
    make polout 2.4 to 3 times faster on the manuals (Phase 8, State).
    The switch is the environment variable `POLOUT_NO_FREE_LISTS`, not
    a `-d` flag, since the release C warns of any `-d`.
17. **Galleys move into Phase 7** (decided 2026-12-03). lout prints
    only through its galleys: `TransferComponent` and `TransferEnd`
    (z18) call `FlushGalley` (z20) and `Promote` (z22), which calls
    `FixAndPrintObject` (z23) and the back end's page operations, so
    even a one-page `-EPS` document needs z18 to z22. Phase 7
    therefore ports them with the printer and the PostScript back
    end, and ends with byte-identical single-page cases; Phase 8
    keeps vertical hyphenation (z44), optimal galleys (z46) and the
    multi-page cases. The other choices were a Phase 7 of the back
    end alone, tested by unit tests only, and one phase of both.
    Later (2026-12-03, while porting): z44 came into Phase 7 too,
    since `AttachGalley` and `FlushGalley` (z19, z20) call
    `VerticalHyphenate` on every horizontal (`HCAT`) component they
    flush, before its size is checked. It is in `LoutGalleys`, with
    z44's `ConvertGalleyList` and `BuildEnclose`.
18. **Databases and time move into Phase 7; its cases use `-s`**
    (decided 2026-12-03). Fonts come only from `@FontDef` entries of
    databases, so no page is printed without z33's `DbLoad` and
    `DbRetrieve`, and the PostScript header's `%%CreationDate` needs
    z35's `TimeString`. Phase 7 therefore ports z33, with z45's
    sorting, and z35. Without
    `-s`, every run ends in z10's `CrossClose`, which writes `lout.li`;
    Phase 7's cases run with `-s`, and cross references (z10) stay in
    Phase 9. The other choices were z10 in Phase 7 as well, and z33
    tested by unit tests alone.
    Later (2026-12-03, while porting): z10 came into Phase 7 after
    all. `-s` does not keep a document from it: `Manifest` calls
    `CrossAddTag` for every closure whose symbol has a `@Tag`, which
    the packages' sections, headings and pages have, and
    `CrossExpand` for every `&&`, so no package document is printed
    without z10. All of z10 is ported, `CrossSequence` and
    `CrossClose` with it; their multi-run cases, which write and read
    `lout.li`, stay in Phase 9.
19. **PDF extensions and the reference** (decided 2026-12-03, as recommended).
    Phase 14.1 makes PDF that lout 3.41 cannot. Recommendation: the
    extensions are always on, with no option to turn them off; each
    is a deliberate difference under decision 2, listed in
    `docs/user/differences.md` with its cases; those cases' expected
    files are made by polout, looked at by hand (rendered, `qpdf
    --check`), and marked `differs`. Existing PDF cases and the
    corpus change only where their documents use a new feature (the
    links of bsf's `@CrossLink` and the font descriptors would touch
    most of them, so `tools/compare` would compare PDF after removing
    the new objects, or by `pdftotext` and rendering). The other
    choice: an option (say `-Pdf-native`) off by default, keeping
    byte comparison of PDF with the reference as it is.
20. **Textures in PDF** (decided 2026-12-03, as recommended). Recommendation: as in
    Phase 14.1.5, a small evaluator of coltex's PostScript in the PDF
    back end, for words and `@SetTexture`, with boxes staying solid
    because bsf's PDF branch drops the texture. The other choices:
    leave textures for the `@Graphic` item, or drop them.
21. **Font descriptors for the standard 14** (decided 2026-12-03, as recommended).
    PDF 1.2 lets the 14 standard fonts go without `/Widths` and a
    descriptor; PDF 1.5 deprecates that and PDF 2.0 forbids it.
    Recommendation: every font gets them, so readers place text by
    polout's widths, not their substitutes'. The other choice: only
    fonts outside the 14, which keeps most PDF smaller and closer to
    the reference's.
22. **How the packages' PostScript reaches PDF** (decided 2026-12-04,
    as recommended). Lout's packages choose with `@BackEnd @Case {
    PostScript @Yield ... PDF @Yield ... }` (all 270 uses of
    `@BackEnd` in `include/` are so), and their PDF branches are often
    empty (55 of `diagf`'s 64; `@BoxLabels` yields `{}`, dropping the
    labels), so an interpreter in the PDF back end would never see
    their PostScript. Under `-PDF`, a `@Case` whose left parameter is
    `@BackEnd` itself takes its `PostScript` branch where it has one,
    and otherwise chooses as now; `@BackEnd` still yields `PDF`, and
    `data/` is unchanged. Every package's `@Graphic` text is then
    PostScript, and polout's PDF draws what its PostScript draws,
    which is checked by rendering beside the reference's PostScript.
    A document's own `PDF` branches under such a `@Case` are taken no
    more where a `PostScript` branch stands beside them. The other
    choices: `@BackEnd` yielding `PostScript` under `-PDF`; patching
    the installed packages' PDF branches; an option, off by default.
23. **EPS in PDF** (decided 2026-12-04, the second choice).
    `@IncludeGraphic` of an EPS file in PDF is run by polout's
    PostScript interpreter; what that cannot run is converted by
    ghostscript (`gs -sDEVICE=pdfwrite`), when `gs` is on the
    `PATH`, and its page included as a form XObject, through a small
    reader of PDF; without `gs`, or when it fails, the EPS file is
    left out with 50.4 as now. Recommended was the interpreter alone,
    warning for the rest; the third choice left EPS for later.
24. **How a document names an OpenType or TrueType font** (decided
    2026-12-04, as recommended). By `@Metrics`'s extension:
    `@FontDef` is unchanged, and `@Metrics { X.otf }` or `{ X.ttf }`
    reads the font file in place of an AFM file, found on the font
    path (`-F`) or by its path, as an AFM file is. `@Name` stays the
    name the output gives the font, and `@Mapping` the LCM file that
    names each code's glyph. No new syntax, and `data/` is unchanged.
    The other choices: a new `@FontDef` option naming the font file;
    fonts found by family and face through fontconfig.
25. **Which back ends embed them** (decided 2026-12-04, as
    recommended). PDF and PostScript: in PDF, `FontFile2` for
    TrueType outlines and `FontFile3` for CFF; in PostScript, Type 42
    for TrueType and CFF as a FontType 2 font (LanguageLevel 3).
    Plain text takes only their metrics. The other choices: PDF only;
    PDF, with PostScript naming the font for the printer to supply.
26. **How much of a font is embedded** (decided 2026-12-04, as
    recommended). A subset: only the glyphs used, with the components
    of composite glyphs, keeping their glyph ids in both outline
    kinds, so the font's own tables (`hmtx`, `cmap`, `GSUB`) stay
    true of the subset; each subset's name carries the subset tag,
    `ABCDEF+Name`. The other choices: the whole font; the whole font
    unless its licence (`OS/2`'s `fsType`) asks for a subset.
27. **Where the font code lives** (decided 2026-12-04, as
    recommended). In polout's `src/`, in modules that import nothing
    of Lout's, so that they can become a library shared with poroff
    when its Phase 5.3 (OpenType, not begun) is reached. The other
    choices: a new library first; in polout, Lout's modules and all.
28. **Fonts' embedding permissions** (decided 2026-12-04, the third
    choice). A font's `OS/2` table says in `fsType` whether it may be
    embedded (restricted, preview and print, editable), whether it
    may be subset, and whether only its bitmaps may be. polout reads
    it but does not act on it: every font is embedded as a subset, as
    pdfTeX does, and `docs/user/fonts.md` tells the user to check a
    font's licence. Recommended was to embed anyway with a warning
    where `fsType` forbids it; the other choice refused a restricted
    font, leaving it needed as an AFM font is.
29. **How a run is told its input is UTF-8** (decided 2026-12-04, as
    recommended). By a polout-only option, `-8`: every file the run
    reads as Lout (the command line's, `@Include`d, databases, filter
    output) is UTF-8. Without it nothing changes, and polout stays
    byte-identical to the reference. The library is not pure ASCII,
    as was first thought: decision 32 says how it is read. A sequence that is not UTF-8,
    under `-8`, is an error at its position, not a guess. The other
    choices: UTF-8 by default, with an option for 8-bit; detected per
    run, from whether the files are valid UTF-8.
30. **Which characters a UTF-8 document can show** (decided
    2026-12-04, as recommended). In two steps. First (Phase 14.4)
    each character that the font's `@Mapping` gives a code: a word's
    UTF-8 is turned into that font's 8-bit codes when the word is
    given its font, and everything after (kerning, ligatures, small
    capitals, hyphenation, the back ends) is as now; a character
    with no code is a space, with a warning, as an unknown character
    is now. Then, in a later sub-phase, any glyph the font has,
    beyond 256 a face. The other choices: the mapping only; any
    glyph at once.
31. **Plain text under `-8`** (decided 2026-12-04, as recommended).
    Written in UTF-8: each code turned back into its character
    through the font's mapping. The other choices: 8-bit as now; an
    option of its own.
32. **The library under `-8`** (decided 2026-12-04, as recommended;
    revised the same day). Lout's library holds Latin-1 where polout
    reads it as Lout: `include/langdefs` (the name "Portugu\352s"),
    `data/standard.ld` (Portuguese words, such as "Cr\351dito") and
    comments in `include/math` and `mathf` (found 2026-12-04, when
    polout `-8` warned of them); and it writes characters of the
    Symbol and Dingbats fonts as their codes (`eqf`'s 186
    `@Sym "\042"` and the like). So a file found in one of the
    library's own directories (`include`, `data`) is read as now,
    byte by byte, and the words made of it keep their bytes, which
    every font takes as its own codes, as without `-8`: they are
    never translated. The library is known by where a file was
    found, not by the search path, since `-I` and `-D` put the
    user's directories on the system paths too. `data/` stays as
    upstream's. First decided was to turn the library's words into
    UTF-8 and translate them as the document's, which would have made
    `eqf`'s characters spaces. The other choices: any byte that is
    not UTF-8 taken as Latin-1, silently, in every file; a UTF-8 copy
    of the library made at install.
33. **ASCII with no code in the font, under `-8`** (decided
    2026-12-04, as recommended). A character of the document below
    128 that the font's mapping has no code for is its own code, as
    without `-8`: ASCII is the same in UTF-8 and in 8-bit input, so
    `a` in `{Symbol Base} @Font` is still alpha and `4` in
    ZapfDingbats a check mark. Other characters with no code are a
    space, with warning 37.80 (decision 30). The other choice: a
    space for ASCII too. Found in the work (2026-12-04): ASCII is its
    own code even where the mapping names another code for it, since
    `LtLatin1.LCM` names `quoteleft` at 96 and at 145, and taking
    the lowest code by name would still give 96, but a mapping whose
    lowest code for a character is above 127 would move ASCII away
    from what it is without `-8`.
34. **A quoted `\ddd` under `-8`** (decided 2026-12-04, as
    recommended). A code of the word's font, as without `-8`: the
    word is marked raw and never translated, as a library word is
    (decision 32), so that `{Symbol Base} @Font "\336"`, the expert
    manual's arrow, is still the Symbol font's arrow. `\ddd` below
    128 is the ASCII character, the same either way. A quoted word
    that holds both such a code and typed UTF-8 is warned of
    (2.51), and its UTF-8 kept as bytes. The other choices: the
    Unicode character of that number (Latin-1 for 128 to 255),
    which turned the arrow into `Þ`; an error.
35. **How a face reaches glyphs beyond its 256 codes, under `-8`**
    (decided 2026-12-04, as recommended; decision 30's second step).
    By pages made as needed: a face's extra pages, each a face of its
    own with a mapping polout makes, holding the base mapping's codes
    below 128 and up to the rest of 256 other characters, given codes
    in order of first use. A word whose characters all have codes in
    its font's own mapping is set as now; any other goes whole to one
    page (the first with them all, or with room for them), so that
    kerning, ligatures and hyphenation work within it. A document
    without such characters writes what it does now. The other
    choices: fixed pages of the font's glyphs in glyph order, a word
    split across them as small capitals are; OpenType fonts in PDF
    only, by glyph id. A word with more such characters than one
    page holds is split into pieces, each on a page of its own (the
    user's choice, 2026-12-04, over a warning and spaces, which were
    built first).
36. **Which fonts have pages** (decided 2026-12-04, as recommended).
    AFM fonts, by their glyph names (the AGL, `uniXXXX`, `uXXXXX`),
    and OpenType and TrueType fonts, by `cmap`; in PostScript and
    PDF. The other choice: OpenType fonts only.
37. **Hyphenating a word on a page** (decided 2026-12-04, as
    recommended). Through the patterns' encoding: polout knows each
    hyphenation file's encoding (a table, Latin-1 where it does not
    say otherwise; Latin-2 for Czech, Polish, Slovak, Croatian,
    Slovenian and Upper Sorbian; KOI8-R for Russian), and a page
    word's characters are turned into it, by Unicode, to be
    hyphenated; a word with a character outside it is not
    hyphenated. Words in a face's own mapping are hyphenated as now.
    The other choices: words on pages never hyphenated; the patterns
    turned into Unicode as they are read, and every word hyphenated
    by Unicode.
38. **Case on a page** (decided 2026-12-04, as recommended). A page's
    upper case, lower case and unaccented maps come from Unicode
    (pounicode), and a character's case partner goes onto its page
    with it, when the font has it, so small capitals and `@Case`
    reach the pages' characters. The other choice: characters on
    pages have no case.
39. **PDF bookmarks** (decided 2026-12-04, the user's choices, as
    recommended). A new primitive, `level @Bookmark title`, polout's
    own, marks where it is printed as a bookmark (an outline item)
    whose text is `title` flattened to plain text, nested under the
    nearest earlier bookmark of a smaller level. dsf's `@Heading`
    gets one line that gives every chapter, section, subsection and
    appendix, numbered or not, a bookmark, whether or not there is a
    table of contents: the second change to `data/` after decision
    12's. The PDF back end writes `/Outlines`; the PostScript back
    end writes `/OUT` pdfmarks, which ghostscript and Distiller turn
    into bookmarks and printers ignore; plain text ignores it. So
    PDF and PostScript with headings differ from the reference's,
    and their cases are made by polout (`differs`). The other
    choices: `@Graphic` pdfmarks from dsf alone (no counts of
    children, titles not flattened); PDF only.
40. **Lout's manuals in polout** (decided 2026-12-05, the user's
    choices). Upstream's `doc/` (the design paper, the expert's and
    user's guides, the slides), whose `README` lets them be copied
    and modified freely if Kingston's authorship is acknowledged, is
    copied unchanged into `manuals/`, without its three prebuilt
    `outfile.ps`. `make manuals` sets them in PDF with polout, in
    copies, with the runs their READMEs ask for (the expert's guide
    5, as in the corpus); `make install-manuals` installs the PDFs in
    `$(PREFIX)/share/doc/polout`, apart from `make install`, which
    stays as fast as it was (the user's choice, as recommended). A
    release attaches the four PDFs beside the tarball, their sums in
    the signed `SHA256SUMS` (the user's choice, over sources and a
    target alone, and over PDFs alone without the sources). The
    corpus and `tools/rendercompare` read `manuals/`. The other
    choices: the manuals' PDFs built by `make install` every time.
41. **Oberon-2 and Ada 2022 in poprg2lout** (decided 2026-12-05, the
    user's choices; Phase 14.6). Two new languages, beyond
    prg2lout's 13. Their packages, `oberon` and `oberonf`, `ada` and
    `adaf`, go in `data/include`, beside the others, so that
    `@SysInclude { oberon }` works as `@SysInclude { eiffel }` does:
    the third change to `data/` after decisions 12 and 39 (the other
    choice: a directory of polout's own, installed beside the
    library). Comments nest in Oberon-2, and in Haskell too: a
    Haskell comment `{- a {- b -} c -}` ends at its second `-}`, where
    prg2lout ends it at the first, so poprg2lout's Haskell differs
    from prg2lout's (the other choice: no nesting, as prg2lout).
    Oberon-2's predeclared names (`INTEGER`, `NEW`, `ABS`, ...) are
    ordinary identifiers; only its reserved words are keywords. `-l`
    takes `Oberon`, `Oberon-2` and `oberon`, and `Ada` and `ada`.
42. **A straight quote, `@Char` of any glyph** (decided 2026-12-05,
    the user's choice, as recommended; Phase 14.7). With lout's
    mappings `'` and `` ` `` are `quoteright` and `quoteleft` in
    every font, Courier too, and `@Char quotesingle` is dropped
    (warning 8.32), since `LtLatin1.LCM` has no code for it: so
    program text can't show a straight quote, in lout or polout.
    Under `-8`, `@Char name` reaches any glyph the font has by that
    name, through the pages of decisions 35 and 36, where its
    mapping has none; and poprg2lout gets an option to write
    `@Char quotesingle` for `'` and `@Char grave` for `` ` ``, its
    output by default staying prg2lout's. Without `-8` nothing
    changes. The other choices: keep upstream's behaviour and note
    it in HUH.md; under `-8` map U+0027 and U+0060 to `quotesingle`
    and `grave`, which changes every apostrophe; a new mapping in
    `data/`, which its rule forbids.
    The option is `-q`. Since the program packages run poprg2lout
    through `@Filter` with options of their own, a document reaches
    `-q` through a new package option, `straightquotes { No }`, in
    each of the 14 program packages but `podf` (Pod is prose): the
    user's choice (2026-12-05), as recommended, over an environment
    variable, turning it on whenever `-8` is given, or leaving it to
    poprg2lout's command line. This is the fourth change allowed in
    `data/`.
43. **An object too high for any page** (decided 2026-12-05, the
    user's choice). In lout 3.41 a component of a forcing galley
    that is too high for its target, even scaled to half its size,
    is rejected with 19.12 or 19.14, "will try elsewhere"; no target
    is higher, so the galley stops there and the rest of the
    document is lost, with exit status 0. polout places it anyway,
    in every back end, and the page overflows, with the new warning
    19.16 or 19.17, "%s object too high for %s space; page will
    overflow". These are the numbers and text of William Bader's
    fork (c8caec6), which does it in plain text only, and skips
    scaling there. polout still scales where the C does. The other
    choices: keep lout 3.41's behaviour, or do as the fork does, in
    plain text only. See "Lout after 3.41".
44. **`SOURCE_DATE_EPOCH`, `--help` and `--version`** (decided
    2026-12-05, the user's request). Two more of William Bader's
    fork's changes are taken, as the fork has them:
    - `SOURCE_DATE_EPOCH` (f483e84, z35 `InitTime`): when it is set
      to a number of seconds since 1970 above 0, read as `strtoll`
      reads it (white space, a sign and digits; what follows them
      ignored), it is the time, else the clock is, with no message.
      As in the fork the time is local, where the reproducible-builds
      specification would have UTC: the user's choice (2026-12-05),
      so that the two print the same, and the user documentation
      says to set `TZ=UTC0` for UTC. It reaches
      `@Moment&&now`, PostScript's `%%CreationDate` and
      `Lout_Marker_` names, and the PDF's `/CreationDate`, which the
      fork's z48 still takes from the clock, so that its PDF is not
      reproducible. A value past 9999-12-30 (253,402,214,399), which
      podatetime's calendar can't hold, is the clock's too; the fork
      prints years past 9999. `LoutTime.Now`.
    - `--help` and `--version` (dd38944, z01): the usage message,
      which lists them, and the version string, on standard output,
      with exit status 0; `-u` and `-V` still write to standard
      error. As in the fork, they are looked for only as whole
      arguments, so `--help{x}` is the option `help`. The version is
      polout's own (decision 6), where the fork's is `LOUT_VERSION`.
      poprg2lout is unchanged: the fork's prg2lout has neither.

    Tests: `epoch-ps`, `epoch-pdf` (with the case file `epoch`, which
    sets `SOURCE_DATE_EPOCH` and `TZ=UTC0`, and has `tools/normalize`
    keep the dates it would replace), `option-help`,
    `option-version`, and the cases that print the usage message,
    remade by polout (`differs`). 245 cases; `make test` and `make
    valgrind` pass on Fedora, and `gmake test` on the six BSD hosts
    (2026-12-05).
45. **The font modules become a library shared with poroff**
    (decided 2026-12-07, the first choice, carrying out decision 27).
    `OpenType`, `OpenTypeCff` and `OpenTypeAgl`, and perhaps
    `OpenTypeSubset` and `OpenTypePS`, move to a sibling library
    project, pofonts, relicensed from GPL 3 to BSD 3-Clause, since poroff's
    translated modules are heirloom's CDDL, which GPL code can't be
    linked with. The library is the reading layer: tables, checked
    reads, CFF, and GSUB and GPOS walked as scripts, features, lookups,
    coverage and class definitions, with each failure given its own
    kind rather than only `bad`. polout's rules, which follow
    fontforge's AFM files (latn else DFLT, a pair's kerns summed over
    lookups, glyph boxes from the charstrings, the Adobe Glyph List),
    move into polout's own modules, since heirloom's differ (every
    DFLT and latn script, every pair added, no box for CFF glyphs, its
    own glyph names). The move is made when poroff reaches its Phase
    5.3, and polout's tests must still pass after it. poroff's PLAN.md,
    decision 12, has its side. The other choices: decide when poroff
    reaches 5.3; share nothing.
    Carried out from 2026-12-07: all five modules moved, keeping their
    names, with `OpenTypeSubsetTest` and `tools/mkglyphlist` (poroff's
    choices at its 5.3); polout takes them from the installed library,
    and passes `make test` (247 cases and every unit test) on Fedora with
    it, poc 0.17.0, 2026-12-07. Its rules came back on 2026-12-07 into
    a module of its own, `LoutOpenType` (GPL 3), built on what pofonts'
    `OpenType` exports: its font record extends the library's, and it
    keeps its messages, which `OpenTypeTest` (unchanged in its expected
    output) checks. polout passes `make test` (247 cases and every unit
    test) on Fedora with it, poc 0.17.0, 2026-12-07 (pofonts' PLAN.md,
    Phase 1.3).
46. **A glyph shared by several codes, and a font's ligatures without
    limit** (decided 2026-12-09, the user's choices, after setting a
    document in each of Fedora's 208 font faces with
    `tools/mkfontdefs`). (1) In a font file, a code gets the glyph its
    `@Mapping` name finds even when an earlier code has that glyph,
    where 14.3.4 had followed an AFM file, which has one `C` line for
    each glyph: Font Awesome 6 gives its capitals' glyphs to the
    lowercase letters too, and lowercase text was spaces with warning
    37.80. A code still gets no glyph if an earlier code has its name,
    as lout does. Kern pairs are given to every code with the glyph,
    and a ligature's components and result are each glyph's first
    code, which the ligature lists match for any code with the glyph
    (`OpenFontDesc.first`). In PDF a glyph has one `ToUnicode` text,
    the name of its first code, unless a later code's name is the
    glyph's own name (Jomolhari's `cmap` gives `fi` and `fl` its
    `Thorn` and `germandbls`, whose text is so Þ and ß, not ﬁ and ﬂ).
    A font is drawn by its `cmap`: StandardSymbolsPS maps Latin-1's
    code points to Symbol's glyphs (U+00A4 to `fraction`), so under
    `LtLatin1.LCM` its ¤ is a fraction slash; its `@Mapping` should be
    Symbol's. (2) The ligature table has no limit, in font files and
    AFM files alike (upstream bug 86), so error 37.2 and polout's
    37.73 are gone: Font Awesome 6 Free and Brands, whose
    ligatures name their icons, were fatal 37.73. The other choice
    for (1) was to keep the AFM file's rule. Tests: `otf-shared-glyph`
    and `otf-pdf-shared-glyph`, with `test/fonts/PoloutTestShared.ttf`
    (`tools/mksharedfont`: DejaVu's subset with `A` removed and
    U+0041 given to `a`, and 2,705 three-letter ligatures), made by
    polout and checked by hand (each ligature its digit, `A` drawn and
    extracted as `a`); `LoutFontsTest` (a 300th ligature).
47. **Bidirectional text** (**open**, raised 2026-12-09; Phase 14.8).
    (1) How a document marks direction: Unicode's controls (U+200E,
    U+200F, U+2066 to U+2069) in the text, a new symbol such as
    `@RTL { ... }` and `@LTR { ... }`, or both. Recommended: both,
    the symbol being what Lout's users would type. (2) A paragraph's
    base direction: from its first strong character (UAX #9, P2 and
    P3), from a style option, or from its language. Recommended: a
    style option whose default is P2 and P3's rule, and a language
    able to give it. (3) How far right-to-left documents go: the
    lines and their fill styles only, or the packages too (lists,
    displays, tables, page margins, headers). Recommended: lines and
    fill styles in 14.8, the packages later, one at a time. (4) Where
    the algorithm lives: a module of polout's, or pounicode (or a new
    library) shared with poroff. Recommended: pounicode, importing
    nothing of Lout's. (5) Whether it needs `-8`. Recommended: yes,
    since without it there are no Unicode characters to classify.
48. **Hebrew and Arabic beyond bidi** (**open**, raised 2026-12-09;
    Phase 14.9). (1) Which scripts: Hebrew and Arabic only, or every
    script that joins as Arabic does (Syriac, N'Ko, Adlam, Mandaic).
    Recommended: Hebrew and Arabic, written so that the others need
    only their joining data and a test. Urdu's Nastaliq, which needs
    cursive attachment and more, is not in it. (2) Whether
    `langdefs` gains Hebrew and Arabic languages: an edit to `data/`,
    which changes only by decision. (3) Whether
    Arabic's justification by kashida (U+0640) is in it, or space
    only, as Lout fills now. Recommended: space only, kashida later.
49. **Chinese, Japanese and Korean, set horizontally** (**open**,
    raised 2026-12-09; Phase 14.10). (1) Which line-breaking rules:
    UAX #14's alone, or Japanese kinsoku (JIS X 4051) on top where a
    language asks. Recommended: UAX #14, with the strict set of
    characters that may not begin or end a line as a style option.
    (2) How CJK fonts are written: 2-byte CID fonts (PDF `Type0`
    with `Identity-H`, PostScript CIDFonts), or 14.5's pages, which
    hold about 126 glyphs each. Recommended: CID fonts, for every
    font file under `-8`, pages staying for AFM fonts. (3) Whether
    variable fonts (CFF2, `fvar`) are read, beyond their default
    instance. Recommended: the default instance only, as for
    `tools/mkfontdefs`. (4) Korean: Hangul is written with spaces
    between words, and may break between words only or between any
    two syllables. Recommended: between words, as a style option.
50. **Vertical text** (**open**, raised 2026-12-09; Phase 14.11).
    (1) How a document asks for it: a style option on a paragraph or
    galley, or a symbol such as `@Vertical`. (2) What is set within
    it: Latin turned sideways only, or short runs of digits upright
    in one cell (tate-chu-yoko) too. Recommended: both, the second by
    a symbol. (3) How far into the packages it goes: a vertical
    paragraph or display in a horizontal document, or whole
    documents (columns right to left, pages bound on the right,
    notes, headers, page numbers). Recommended: paragraphs and
    displays first, whole documents later, one package at a time.
    (4) Whether ruby (furigana) is in it. Recommended: not; a phase
    of its own if wanted.
51. **What pofonts' Phase 2 brings to polout** (decided 2026-12-17,
    the user's choices #1a #2b). pofonts, for poroff's dpdf, added
    `OpenType.PostScriptName`, `OpenTypeCff.FontName` and
    `OpenTypeCff.Cid` (pofonts' PLAN.md, Phase 2). (1) polout's own
    `ReadPSName`, which took Windows's name ID 6, keeping only its
    ASCII, else Macintosh's, gives way to `PostScriptName`: the first
    record in the table's order of platform 1 encoding 0, or platform
    0 or 3, of 1 to 63 printable ASCII characters with none of
    `[](){}<>/%`. polout uses the name only for warning 37.31 and to
    hash a subset's tag; no case changed (252 of 252, 2026-12-17).
    The other choice was to keep polout's rule. Test:
    `otf-postscript-name`, with `test/fonts/PoloutTestNames.ttf`,
    whose platform 0 name has spaces and whose Windows name has
    parentheses, so 37.31 names the Macintosh one. (2) A CID-keyed CFF
    font, which was not embedded in PostScript (warning 49.24), is
    embedded now, apart from Phase 14.10's CID fonts: its subset as
    a CIDFont (`FontSetInit`'s `StartData`), under a FontType 3 font
    of the `@Name` whose `BuildGlyph` shows a glyph's CID by its name
    (`OpenTypePS.CidType3`, pofonts' Phase 3). Being keyed by name,
    the font takes Lout's re-encoding, `@Outline`'s `charpath` and
    `glyphshow` by name as the other fonts do; it needs LanguageLevel
    3. 49.24 is left for a subset that cannot be made. The other
    choices were to leave it to 14.10, or to keep the warning. Tests:
    `otf-cid` and `otf-pdf-cid`, with
    `test/fonts/PoloutTestSerifCid.otf` (`tools/mkcidfont`: the
    serif made CID-keyed, `Adobe-Identity-0`, CID 2g+3, its glyphs
    in two FDs by FDSelect format 3), made by polout and checked by
    hand: the PostScript renders in gs as the PDF does (at 300 dpi,
    371 pixels on glyph edges differ, of 8.7 million), text, the
    ligatures and `@Outline`; `ps2pdf` takes it; the PDF passes
    `qpdf --check`, and `pdftotext` gives its text. 255 cases, passing
    `make test` and `make valgrind` on Fedora (poc 0.21.0), and `gmake
    test` on the five x86 BSD hosts (249 cases, 6
    skipped) with this pofonts installed, 2026-12-17.
52. **Nothing tracked names a person's machine** (2026-12-22, the user's
    choice, as for poroff before its first release). The tracked files,
    this plan and AGENTS.md included, have no local paths or host
    names: each machine is called by its system. `REFERENCE` and
    `REFERENCEZ` have no defaults, and `make compare` and `make case`
    stop with a message without them; the makefile reads them from
    `local.mk`, and AGENTS.md's particulars are in `AGENTS.local.md`,
    both untracked. The `tools/mk*` scripts make their temporary
    directories in `TMPDIR`, or `/tmp`. Commits before this one still
    have the names.

## Design

What follows is the design the research recommends. Phase 1.3 tries
it on a skeleton before the port begins. Record here what changes, and
why.

- **The node graph is kept as it is, and given types.**
  - An abstract `Node` record holds the two doubly linked lists and
    the type code.
  - Record extensions hold the layouts: `Word`, `Closure`, `Head`,
    `Gap`, `Symbol`, `CrossRef`, `ExtGalley`, `Link` and the general
    `Object`.
  - The type codes stay as constants, because the algorithms `CASE`
    on them. Each punned field of the C's unions becomes a named
    field.
  - `LoutList` has Lout's list operations, and the algorithms use
    them as the C does (the research, "The object graph").
- **The garbage collector frees memory.** `Dispose` unlinks where the
  C relies on it. `DeleteNode` keeps the rule that a node goes with
  its last parent link.
- **Layers, not C files.** The 26-file cycle (the research, "The call
  graph") is broken by layering:
  1. text and diagnostics;
  2. the node graph;
  3. files and positions;
  4. the symbol table;
  5. fonts, maps, languages and hyphenation;
  6. style and gaps;
  7. sizes, breaking and filling;
  8. cross references and databases;
  9. the parser;
  10. manifest;
  11. galleys;
  12. the galley printer;
  13. the back ends;
  14. the supervisor.

  Calls that must go up go through procedure variables in
  `LoutHooks` (`Parse`, `Manifest`, `FlushGalley`, `AttachGalley`...),
  set by the main module at start-up.
- **The back end is an abstract record** with type-bound procedures,
  extended by the PostScript, PDF and plain-text back ends. This
  replaces the C's record of function pointers. The direct `PS_` calls
  from the core go through it too.
- **Style, gaps and constraints are value records** copied by `:=`.
- **Diagnostics** are built in pieces, keeping the C's set, number
  and message text, printf directives and all:
  `LoutDiag.Begin(set, num, fmt, kind, pos)`, then the arguments in
  order (`S`, `I`, `C`, `R`), then `End`, which substitutes them
  (`%s`, `%d`, `%u`, `%o`, `%c`, `%%` with a width, and `%.<n>f`, the
  only directives the C's 607 messages use) and writes or holds the
  message as z28's `Error` does. `Error(set, num, fmt, kind, pos)` is
  `Begin` and `End`. Each message's text can then be checked against
  the C's by eye or by script (2026-11-23).
  - A fatal error ends the run with status 1 through the runtime's
    exit (`Platform.Exit`, C's `exit`) and never halts.
  - What a message says of a file (`FullFileName`,
    `EchoFileSource`) and the usage text are procedure variables in
    `LoutDiag`, set by `LoutFiles` and the command line, since z28
    is below z03 in the layers.
- **Files go through C's stdio** (decided 2026-11-23, replacing the
  research's poc `Files` riders and pounix `UnixFiles`): `LoutLibc`
  (with its C part) wraps `fopen`, `getc`, `ungetc`, `fread`,
  `fwrite`, `fseek`, `ftell`, `remove`, `rename` and `stat`'s
  modification time, and `LoutIO` gives polout its `File`. Only
  stdio gives everything at once:
  - `getc` and `ungetc`, which z02, z33, z36 and z45 read with;
  - seeking and telling (z02, z33), and their failure on a pipe;
  - standard input as a file (`lout -`), which `Files` can't open;
  - every file flushed at exit, which a fatal error relies on: lout
    exits with its outputs part written, and what they hold then is
    part of what the cases compare;
  - the same buffering, so that a filter's output that is not
    redirected lands where lout's would (Phase 1.3, filters; since
    upstream bug 67, polout flushes before a filter instead).
  pounix's `UnixProcesses` still runs filters and `gunzip`.
- **Words** are `POINTER TO ARRAY OF CHAR`. The C's fixed limits are
  kept only where a message shows them.
- **Floating point** is computed with `REAL` wherever the C uses
  `float`, and formatted as Phase 1.3 decides.
- **One C part** (`LoutLibc.c`) for what neither poc's runtime nor
  the libraries provide: stdio (above), `stat`, `setlocale`,
  `strcoll` and z39's `strcollcmp`, kept in C for `sscanf`'s exact
  splitting of the fields. Later, perhaps, `sscanf("%f")`. Reals are
  formatted with `RealDigits` (decision 14), in
  `LoutStrings.Fixed`, the one module importing it. zlib comes
  through its own binding (decision 13).
- **Room for what comes after the port.** The port keeps upstream's
  behaviour, but these choices keep Phase 14 open (the research,
  "Beyond the port"):
  - **Characters are reached through two modules**: `LoutChars`,
    the character classes, and `LoutMaps`, the LCM maps (each code's
    name, case, unaccented form and accent; Phase 5). Nothing else
    indexes a 256-entry table by a `CHAR` of a word. Words stay byte
    strings, which is also how UTF-8 would be stored.
  - **Fonts are an abstract record** (`LoutFonts.Font`), with the AFM
    font as its only extension for now. Widths, kerning, ligatures
    and glyph names are asked of the font, by character, so a font
    read from an OpenType or TrueType file can be added as another
    extension.
  - **Back ends receive glyph runs** (a font and the codes it is to
    show), not the words' bytes, and a back end decides how a font
    reaches its output (named, or embedded).
  - **The PDF back end passes `@Graphic` text through one procedure**,
    as the C's `PDFPage_WriteGraphic` does, so an interpreter for
    PostScript graphics can later take its place.

## Halt codes

Programmer errors halt with codes from 100 (the runtime uses 10–20 and
the po* libraries 61–99). They are assigned as modules are written,
and listed here and in AGENTS.md. Bad input never halts.

| Code | Module | Meaning |
|---|---|---|
| 100 | LoutLibc | text given to C with no 0X |
| 101 | LoutDiag | a message's argument missing, of the wrong type or left over, or a directive it does not know |
| 102 | LoutDiag | `Begin` while a message is being built, or an argument or `End` without `Begin` |
| 103 | LoutDiag | `LeaveErrorBlock` without `EnterErrorBlock`, or discarding a block that was to be printed, or `Unsilence` without `Silence` |
| 104 | LoutDiag | `CheckErrorBlocks` with blocks or a silence left open |
| 105 | LoutList and most others | the object graph, or another structure (the scope stack, the font tree), is not as an operation needs: one of the C's `assert`s, or a kind an operation has no case for |
| 106 | LoutHooks | a hook reached in a program without the module that installs it (a unit test) |
| 107 | LoutFonts | an operation of the abstract `Font`, which each kind of font overrides |

## Testing

- **Case tests.** Each case is a directory
  `test/cases/<name>/`, holding:
  - its input files;
  - `args`, the command line after the program's name, split into
    words by the shell, with no quoting;
  - optionally `runs`, the number of runs (default 1);
  - optionally `program`, `prg2lout` to run that program rather than
    `lout` (poprg2lout rather than polout);
  - optionally `locale`, the `LC_ALL` of the runs (default `C`);
  - optionally `pipe`, empty, to send standard output through a pipe
    rather than straight to a file (upstream bug 2);
  - optionally `compressed`, empty, to make the expected files with
    the compressing reference (`make case`), as `-V`'s case is, since
    it says whether PDF compression is on (decision 8);
  - optionally `older`, the names of input files, one to a line, that
    are dated 2000-01-01 once copied, so they are older than the
    rest, which neither a checkout nor a copy keeps (an index older
    than its database);
  - optionally `epoch`, a value of `SOURCE_DATE_EPOCH` for the runs,
    which are then in `TZ=UTC0`, and whose dates `tools/normalize -d`
    keeps (decision 44);
  - the expected `out`, `err` and `status` of the last run (left out
    when empty or 0);
  - `files/`, the files the runs leave that are compared (`lout.li`,
    `*.ld`, `*.li`, an `-o` file): every file new or changed after the
    runs, normalized; an `-e` file (the first `-e`'s) is normalized as
    standard error is.
  - for a case of several runs, `run<i>/` for each run `i` before the
    last, holding the same as the case itself (`out`, `err`, `status`,
    `files/`) as they stood when that run ended, so that `lout.li`
    and the `.ld` and `.li` files are compared after every run
    (Phase 9).

  `tools/runcase` copies the case's inputs to `build/cases/<name>`,
  runs it there with standard input from `/dev/null`, and normalizes
  what it wrote; `tools/runcases` compares that with the expected
  files. The output as written is kept beside the normalized copy.
  Expected files are made by the reference with the same
  `tools/runcase` (`tools/mkcase`, or `make case NAME=<name>`), and
  are committed, so `make test` needs no reference and runs on every
  host. An empty `differs` file marks a case showing a deliberate
  difference (decision 2): its expected files are polout's, checked by
  hand, and `mkcase` refuses to remake them.
- **Locale and names.** Every test runs with `LC_ALL=C` unless the
  case says otherwise (collation cases use a UTF-8 locale), and
  `LOUTLIB`, `POLOUTLIB` and `SOURCE_DATE_EPOCH` are unset, but as a
  case's `epoch` sets the last. A case in another locale was
  made with glibc's `strcoll`, and is skipped, and counted as
  skipped, where `sort` doesn't order a few lines as glibc does in
  that locale (`tools/runcases`): OpenBSD and NetBSD sort bytewise in
  `en_US.UTF-8`, and FreeBSD counts spaces, which glibc passes over at
  first. The
  reference is run as
  `lout` and polout as `polout`, each by its bare name from `PATH`.
- **Normalizing** (`tools/normalize`), applied to everything compared:
  - the `%%CreationDate:` line and the PDF `/CreationDate`, but in a
    case with an `epoch` file (decision 44);
  - the library directory in paths;
  - `-V`'s compile time, and its closing notice's "Basser Lout"
    (decision 6); and the version string as the first line of
    standard output, as `--version` writes it (decision 44);
  - the program's name where the C writes it literally (decision 12),
    in the reference's messages and usage;
  - the version strings, in `-V`, `%%Creator:`, `/Creator` and
    `/Producer` (decision 6). A PDF's byte offsets in its `xref`
    table shift with the string's length. Phase 1.2 chose
    (2026-11-23) to mask them: each xref entry's offset and the
    number after `startxref` become `@OFFSET@`. The bytes they point
    to are still compared, and `make compare` checks polout's own
    offsets with `qpdf --check` on the PDF as written. (pdfinfo was
    tried first and quietly repairs a damaged xref; qpdf reported a
    single offset one byte out.) Case tests can't check offsets, which
    is why the corpus does.
  - where lout passes on a filter's messages, prg2lout's name after
    lout's position (`   66,23: prg2lout 2,1: ...`, in the User's
    Guide's run).

  PDF cases committed for every host run with compression off
  (decision 8); compressed PDF is compared on Fedora only, against the
  reference built with compression.

  Dates printed by `@Date` and `@Moment` are not normalized. Cases
  avoid them. In the corpus only the Expert's Guide prints one, the
  day's date (`@Moment`, in `pre_mome`: "23 November, 2026"), so only
  a run crossing midnight differs (measured 2026-11-23).
- **Unit tests** for modules with logic worth testing alone (lists,
  the symbol table, AFM reading, hyphenation, real formatting):
  `test/<Name>Test.Mod`, printing `ok   - ` and `FAIL - `, as in the
  sibling projects.
- **`make compare`** runs on Fedora only, where the reference is. It
  runs polout and the reference side by side over a corpus too large
  to commit as expected files:
  - the four manuals, from upstream's source tree's `doc/` (since
    decision 40 its copy, `manuals/`), which is pristine (the installed `lout.doc` holds the leftovers of runs:
    `lout.li`, `.ld` files, `outfile.ps`, PDFs);
  - each of them through PostScript, `-p` and `-PDF`; not `-EPS`,
    which is for one page;
  - the examples gathered from the User's Guide.

  `test/corpus.txt` has a line `<name> <dir> <runs> <args>` for each
  run. Each run happens in a fresh copy, under `build/compare`, where
  the outputs and diffs are kept. A run making PDF (`-PDF`, `-Z`) is
  compared with the compressing reference, `$(REFERENCEZ)`, since
  polout compresses as it does (decision 8).
- **Checking pages by eye.** `ps2pdf` and `pdftotext`, or `gs`, render
  both sides when a difference has to be understood.
- **`make valgrind`** runs the unit tests and the case tests under
  memcheck, with leaks checked and `--track-fds=yes`, and the
  sibling projects' suppressions for poc's collector
  (`test/poc-gc.supp`, from pounix's). The case tests run through
  `build/vg/bin`, whose `polout` and `poprg2lout` are links to
  `tools/vgrun`, so that a filter's `sh -c poprg2lout` is checked
  too; each process writes its own log in `build/vg/logs`
  (`--child-silent-after-fork`, since `system`'s and the filters'
  forked shells would write logs of their own). `tools/vgcheck`
  then passes a log only with no errors, no memory lost, nothing
  still reachable but the runtime's own (`tools/vg-reachable`, from
  pounix), and no descriptor open at exit but the three standard
  ones (`tools/vg-fds`, from pounix). So that last holds, polout
  and poprg2lout close their files before every exit
  (`LoutIO.CloseAll`), where the C leaves them to `exit`; the bytes
  written are the same.
- **The BSD hosts** run `gmake test` at the end of each phase from
  Phase 4 on (AGENTS.md, "Testing on the BSD hosts").

## Upstream bugs

Bugs found in the C, with whether polout keeps or fixes each
(decision 9), and the test that shows it. Behaviour that is only odd
is raised with the user before it goes here.

1. **`-M` searches a system database index in the wrong order when
   the locale differs from the installing run's** (found 2026-11-23,
   reference 3.41; fixed in Phase 9).
   - The initializing run sorts each `.li` with `strcoll` in its own
     locale (z33.c `SortFile`, z39.c `strcollcmp`, with `COLLATE = 1`).
     Lookups binary-search it with `strcoll` in the locale of the run
     doing the lookup. Nothing records the locale the index was
     sorted in.
   - By default this does no harm: every index is read into memory
     and sorted again at load (`InMemoryDbIndexes`, z01.c; z33.c
     `DbLoad`, `SortLines`). Under `-M` the index is searched on
     disk (`SearchFile`), and entries go missing.
   - The reference's library was initialized in `en_US.UTF-8`: run
     again under `en_US.UTF-8` it is reproduced exactly; under `C`
     or `C.UTF-8` only `data/standard.li` comes out differently.
     Replaying `SearchFile` with C ordering over the reference's
     `standard.li` misses 97 of its 657 keys: 40 of `@Word`'s
     (among them "abstract", "appendix" and "contents"), 1 and some
     others of each of `@Roman`, `@UCRoman`, `@Alpha`, `@UCAlpha`,
     `@FnBullets` and `@FnSymbols`, all 24 of `@ShortMeriDiems`, two
     of `@MeriDiems` and both of `@DateTimeFormat`. The other five
     indexes lose none. A report with an abstract, run with `-M` under
     `LC_ALL=C`, gives `unresolved cross reference @Word&&abstract`
     and `@Roman&&1`; under `en_US.UTF-8` it doesn't.
   - For the tests: cases run under `LC_ALL=C` (Testing) against the
     reference's `en_US.UTF-8` library, so a case using `-M` would
     show the bug on the reference's side. The makefile makes
     polout's libraries under `LC_ALL=C`.
   - Fixed (the user's choice, 2026-12-03: "strcmp for lookups"):
     every database index but the cross-reference database's
     (`lout.li`) is sorted and searched by `strcmp`, so its order
     doesn't depend on any locale (`LoutDb.CompareLines`). Only
     `lout.li` is read in order, by `DbRetrieveNext` (z10's and z20's
     sorted galleys and indexes), so only it needs `strcoll`; it is
     made and read by the same document's runs, in one locale.
     polout's `.li` files of other databases are in byte order, and
     differ from lout's where a locale's order differs from it.
     Tests: the cases `db-library-locale` (a report's abstract and
     appendix with `-M` under `en_US.UTF-8`, the reference's output,
     which polout without the fix missed with `??`), `db-index-bytes`
     (an index made under `en_US.UTF-8`, in byte order) and
     `collate-utf8` (`lout.li` still collated).
2. **PDF written to a pipe is damaged** (found 2026-11-23, reference
   3.41, both builds; to fix in Phase 11).
   - The PDF back end takes every xref offset, the `startxref`
     number and each page stream's `/Length` from `ftell` on its
     output (z48.c: `PDFObject_WriteObj`, `PDFPage_Begin`,
     `PDFPage_End`, `PDFFile_WriteXREF`). On a pipe
     `ftell` fails and gives -1, so `lout -PDF doc | ...` writes
     `startxref` 4294967295 and wrong offsets and lengths. Readers
     recover only by rebuilding the xref (`qpdf --check` warns
     "file is damaged"; pdfinfo says nothing). Written to a file, or
     with `-o`, the same PDF is sound.
   - polout counts the bytes it writes instead. The test is a case
     with `pipe` (Testing), checked by `qpdf --check`; the reference's
     output for it is damaged, so it is a `differs` case.
   - Fixed in Phase 11 (2026-12-03), `LoutPDFWriter`. Test:
     `pdf-pipe` (differs): after normalizing, which hides the
     offsets, the page stream's length object still shows it, 0 in
     lout's output and 652 in polout's.
3. **Fixed buffers overrun** (found 2026-11-23, reading the C;
   fixed in Phase 2). Each writes into `MAX_BUFF` (512) bytes with
   no check, so a long enough word, file name or message runs past
   it:
   - z28.c `Error`: the message, with `vsprintf`, and a held message,
     with `sprintf`;
   - z39.c `strcollcmp`: each of the three fields of an index line,
     with `sscanf`;
   - z39.c `StringQuotedWord`: a word as quoted Lout source, four
     bytes for each byte written as an octal escape;
   - z01.c `run`: a `--name{value}` option's name and value, with
     `sscanf`, and each word of the value.
   polout's text grows as needed (`LoutStrings.Buffer`; in the C
   part, fields as long as the line). Tests: `LoutStringsTest`
   ("QuotedWord past 512 bytes"), and the case `message-long-word`
   (differs: a 700-byte symbol name in a message, where the
   reference crashes); the index lines and option values have none.
4. **A position's line and column wrap** (found 2026-11-23, reading
   externs.h; fixed in Phase 2). `FILE_POS` keeps the line in 20 bits
   and the column in 12, so line 1,048,576 is reported as line 0 (and
   so not at all), and column 4,096 as 0. polout's are `LONGINT`s.
   Test: `LoutDiagTest` ("FileLine past the C's bit fields"). A
   source line can't reach column 4,096, since z02 makes a line of
   2,048 or more fatal (2.5, 2.15, 2.21). The line was checked by hand
   (2026-11-23, Phase 3): after 1,048,580 empty lines, an unmatched
   `}` is at line 5 for the reference and 1,048,581 for polout. There
   is no case, since it would need a file of a megabyte.
5. **A source file found with ".lt" is reopened without it** (found
   2026-11-23, reading z03.c; fixed in Phase 2, no output changes).
   `OpenFile` keeps the name a file was found by, without the ".lt"
   `SearchPath` added, and opens that name the next time. No file
   opened with the ".lt" check (z02's source and include files) is
   opened twice, since each `@Include` defines a new file, so lout
   never shows it. polout reopens by `FullFileName`. Test:
   `LoutFilesTest` ("is reopened with .lt").
6. **`@IncludeGraphic` of a compressed file runs an unquoted shell
   command** (found 2026-11-23, reading z03.c; fixed in Phase 7).
   `OpenIncGraphicFile` writes `gunzip -c %s > lout.eps` with the
   file's full name into a 512-byte buffer, with `sprintf`, and gives
   it to `system`: a name with a space or a shell character breaks
   it or runs what it says, and a long one overruns the buffer.
   polout runs `gunzip -c` itself (pounix, `UnixProcesses`), with
   the name as one argument and its output to `lout.eps`; warning
   3.17 under `-S` still shows the command as lout writes it. Test:
   `eps-gz-space`, `my pic.eps.gz`, which lout leaves out ("EPS file
   ignored (file is empty)") and polout includes; polout's output is
   the reference's for the same file uncompressed, but for the name
   and bug 50 (2026-12-03).
7. **"-" alone defines standard input twice** (found 2026-11-23,
   reading z01.c; fixed in Phase 2, no output changes). `run` doesn't
   count `-` as a source file, so after the command line it defines
   standard input again as if no file had been named; z02 reads the
   first, closes it, and reads the second, which is the same closed
   `stdin`. glibc gives end of file, so `lout -` and `lout < x` gave
   the same output (checked with the reference, 2026-11-23). polout
   counts `-`. Test: none shows it; `stdin-twice` covers the message
   for two.
8. **`-r` with `-e` loses the last run's messages** (found
   2026-11-23, reference 3.41; fixed in Phase 2). Each run's
   `ErrorInit` forgets the `-e` file and the command line opens it
   again with `"w"`, over itself, while the first opening is still
   open; with `-r3 -e errs` the file holds run 2's banner and message
   and nothing of run 3. polout opens the `-e` file once, on the
   first run (`LoutDiag.SetFile`, `LoutDiag.Init`), so it holds what
   lout writes to standard error without `-e`. Test: the case
   `runs-error-file` (`differs`), with `runs` showing the reference's
   standard error.
9. **`-r` cuts ".lt" again on each run** (found 2026-11-23, reading
   z01.c; fixed in Phase 2). `run` cuts the suffix off a source
   file's name in `argv` itself, and every run reads `argv` again, so
   with `-r3` a file named `a.lt.lt` is `a.lt` on the first run and
   `a` on the second. polout reads the arguments once and cuts a copy.
   Test: `runs-suffix-twice` (differs: `-r2` on `a.lt.lt`, where the
   reference's second run cannot open `a`).
10. **Numbers on the command line** (found 2026-11-23, reading z01.c;
    fixed in Phase 2). `-m` with no number prints an uninitialized
    `long` (the reference printed 140395203448272); polout prints 0.
    `-r` with a number past an `int`'s range is undefined in `sscanf`;
    polout gives 1.33, as the reference happened to for
    `-r99999999999`. A `-p` or `-P` length whose product with its unit
    is past an `int` is converted from `float` with undefined result;
    polout gives the usage message 1.19. Test: `memory-check` is
    `-m12`, which both print the same; the others print only what an
    `int` past its range happens to give, and have no case.

11. **The lexer's buffer is overrun by a long line at a block's end**
    (found 2026-11-23, reading z02.c and with valgrind; fixed in Phase
    3). `srcnext` copies the part of the last line cut off at the end
    of an 8,192-byte block to the `MAX_LINE` (2,048) bytes before its
    buffer, with no check, so a longer part is written before the
    buffer's memory, and the line is never reported as too long:
    valgrind shows the reference's invalid write, and it goes on to a
    later error. polout leaves a block's room before the buffer, which
    such a part can't exceed, and gives 2.15 for the line. Test: the
    case `line-too-long-block` (`differs`).
12. **A missing `{` after `@Include` re-reads the next token** (found
    2026-11-23, reading z02.c; fixed in Phase 3). After warning 2.9,
    the C disposes of the token it read and reads on from just after
    `@Include`, so the token is read twice: its newlines are counted
    twice, a macro there is expanded twice, and the buffer may have
    been read past. polout takes the token it read. Test: the case
    `include-no-brace-lines` (`differs`; lout puts the next message
    on line 7 for line 4); `include-no-brace` shows the warning alike.
13. **An `@Include` name that is not a word is read again as text**
    (found 2026-11-23, reading z02.c; fixed in Phase 3). After error
    2.10 the C reads on from just after `@Include`, so the object it
    rejected is read again as document text. polout reads on after
    it. Test: the case `include-not-word` (`differs`).
14. **A precedence overflows** (found 2026-11-23, reference 3.41;
    fixed in Phase 3). z05 reads a `precedence` clause's digits into
    an `int` with no check, so `precedence 999999999999999999` wraps
    and is "too low (10 substituted)". polout stops at the largest
    precedence, so any number above it is "too high (100
    substituted)". Test: the case `def-precedence-overflow`
    (`differs`).
15. **Smaller bugs fixed in Phase 3 that don't show in output**
    (found 2026-11-23, reading the C). Tests: none can show them.
    - z05: an import or extend list before a `macro` with no name is
      stored in the imports of `nilobj`; polout disposes of it.
    - z29 `FullSymName` gives only the innermost 20 names of a symbol
      nested deeper; polout gives all (`LoutSymbolsTest`). It is used
      in messages about databases (Phase 9).
    - z08 `ReplaceWithTidy` doesn't clear its static buffer when a
      word is begun, so after error 8.1 the word made is the last one
      it made before; polout's is empty.
    - z02: the `LBR` made for `@Include` with its scope suppressed has
      no position; polout gives it the word's.
    - z02 closes standard input at its end, and a later run of `-r`
      reads it again, closed; glibc gives end of file. polout leaves
      it open, at its end (the case `runs` showed it: without this
      polout crashed on run 2).
16. **`@Verbatim` and `@RawVerbatim` lose the lines after one of 512
    characters** (found 2026-11-23, reading z02.c; fixed in Phase 3).
    `LexScanVerbatim` keeps a line in `MAX_BUFF` bytes and drops what
    is past it with no word, and every newline after it. polout's
    lines have no limit. Test: `verbatim-long-line` (differs: the
    reference prints nothing of the block, and says nothing).
17. **`check_yield` compares the whole choice with `else`** (found
    2026-11-23, reading z06.c; fixed in Phase 3), where it means the
    word being looked at, so `else` among other words in a `@Yield`'s
    left parameter is never taken as such. `check_yield` is called
    only when `OptimizeCase` reads a `@BackEnd @Case`, so only that
    case differs; any other `@Case` matches `else` in `@Case` itself
    (z09.c), as polout does. Test: `yield-else-among` (differs).
18. **An angle in degrees can loop for ever** (found 2026-11-23,
    reading z17.c; fixed in Phase 4). `GetGap` brings a `d` gap into
    -180..180 by taking or adding 360, in `float`, until it is
    there. Above 2^26 the subtraction rounds, above about 2^32 it no
    longer changes the number, and a string of digits too long for a
    `float` is infinite: the reference never ends. polout reduces
    such an angle exactly first (by 360 times powers of two, each
    subtraction exact) and takes an infinite one as 0; below 2^26 it
    does what the C does. Test: `LoutGapsTest`.
19. **A length too large for an `int`** (found 2026-11-23, reading
    z17.c; fixed in Phase 4). The C converts `float` lengths to `int`
    with no check (`res = num * CM`), which is undefined past the
    `int`'s range; on x86 it gives the most negative `int`, so
    `99999999999c` is a large negative width. polout saturates
    (`LoutLibc.Int`), and a NaN is 0. Test: `LoutGapsTest`.
20. **`OptimizeParameterList` skips the first closure of a
    paragraph parameter** (found 2026-11-23, reading z41.c; fixed in
    Phase 4). Looking through an `ACAT` parameter's children it takes
    `Child(t, Down(tlink))`, the child of the next link, where it
    means `Child(t, tlink)`: so the first child is never looked at,
    and at the last link `t` is the `ACAT`'s own parent link, not a
    closure, which does nothing. polout looks at each child, so a
    closure first in a paragraph is evaluated in its environment
    before it is written, as the others are, and the database entry
    can be shorter than the reference's. Test: `ld-first-parameter`
    (Phase 9), an index entry `{ @Name, the @Role }` in a definition,
    which lout writes to `in.lout.ld` as `{@@V @Name}, the author` and
    polout as `Kingston, the author`, 6 bytes shorter, with the same
    PostScript (2026-12-03).
21. **The line after `@Verbatim @Begin` is not counted** (found
    2026-11-23, reading z41.c; fixed in Phase 4). `WriteObject`
    writes a newline after `@Begin` and does not add it to the line
    count, so for every `@Verbatim` written to a database, the line
    numbers recorded for the entries after it in that file are one
    too few, and messages about them name the wrong line. polout
    counts it. Test: `LoutObjectIOTest` (each entry read back begins
    on the line `AppendToFile` gave).
22. **`@IncludeGraphic` with a bad parameter leaves the expansion
    deeper** (found 2026-11-23, reading z08.c; fixed in Phase 4).
    After warning 8.37, `Manifest` returns without taking one from
    its count of nested expansions, so each such `@IncludeGraphic`
    brings the fatal error 8.40 ("maximum depth of symbol expansion")
    one nearer. polout returns through the same end as the other
    cases. Test: `incgraphic-bad-depth` (differs: 2048 bad
    `@IncludeGraphic`s, where the reference stops with 8.40 after
    1975).
23. **`@Next` loops for ever on an index** (found 2026-11-23, reading
    z32.c; fixed in Phase 4). Looking back through a concatenation
    for a number, `Next` skips an index (a cross reference's or a
    galley's left behind by `Manifest`) with `continue`, before
    moving to the previous child, so it looks at the same index for
    ever. polout moves on. Latent: `@Next`'s object is manifested
    with `ok` false, so no cross reference's index is put into it
    (`Insinuate`), and no input tried put one there (2026-12-03).
24. **`@Next` loses `@Strut`** (found 2026-11-23, reading z32.c;
    fixed in Phase 4). The new word copies each of the old word's
    style fields but `word_strut`, which `MakeWord` leaves off, so a
    strutted number is no longer strutted once incremented. polout
    copies it. Test: `next-strut` (differs).
25. **`@Next` overflows** (found 2026-11-23, reading z32.c, and
    shown with reference 3.41; fixed in Phase 4). The number is read
    with `sscanf`'s `%d` and written with one more: `@Next
    99999999999` gives `1215752192`, and `@Next 2147483647` gives
    `-2147483648`. The new word is written into a buffer of 512
    before its length is checked. polout increments the digits as a
    string, so any number of them is right (with `%d`'s leading
    zeros dropped, `0099` giving `100`), and checks the length
    (fatal 32.1) as the C does, without the overrun. Test:
    `LoutManifestTest`.
26. **`@Plus` and `@Minus` overflow** (found 2026-11-23, reading
    z08.c; fixed in Phase 4). Each operand is read with `%d` and the
    `int` result is undefined past the `int`'s range. polout reads
    each as `%d` would (`LoutLibc.ScanLong`), gives `???` if either
    is not a number or is outside an `int`'s range, which is what
    the C gives for one that is not a number, and otherwise computes
    the result exactly: `2147483647 @Plus 1` is `2147483648`. Test:
    `LoutManifestTest`.
27. **Warnings 8.11 and 8.12 print an object as a word** (found
    2026-11-23, reading z08.c; fixed in Phase 4). When an `@Case`
    tag is not a word, the C prints `string(tag)` anyway, which is
    whatever that object's memory holds. polout prints `???`. Test:
    `LoutManifestTest` (component 7).
28. **`@SetContext` keeps a pointer to its caller's style** (found
    2026-11-23, reading z08.c; fixed in Phase 4). The context it
    makes points at the `STYLE` that `Manifest` was given, often a
    local variable of the caller's, and the context outlives it in
    the styles saved in objects (`save_style`), which `@GetContext`
    may follow later. polout keeps a copy of that style, which is
    what the pointer held while it was good. Test:
    `LoutManifestTest` (components 15 and 16, which agree with the
    reference).
29. **A character code of 256 in an LCM file** (found 2026-11-24,
    reading z38.c; fixed in Phase 5). `MapLoad` checks a code with
    `dc > MAX_CHARS`, and error 38.9 says the largest is 256, but the
    mapping's tables have 256 entries, 0 to 255, so code 256 is
    written past their ends. polout gives error 38.9 for 256, saying
    the largest is 255. Test: `lcm-code-256` (Phase 9), where the
    reference, after writing code 256 past its tables, stops with
    `unknown character idieresis in mapping file ./Mine.LCM (line
    246)` (2026-12-03).
30. **A map with no `;` after it loops for ever** (found 2026-11-24,
    reading z38.c, and shown with reference 3.41). In an LCM file,
    `MapLoad` reads each map with `sscanf("%s %[^;];%n")`, which
    leaves the position unset when the `;` is missing, so it reads
    the same map again for ever: `200 310 Bogus UC A` hangs the
    reference. polout ends the line's maps there. In the same loop, a
    line with a code but no name was taken as having the previous
    line's name, and its maps were looked for from a position not
    set; polout takes it as having no name, and no maps. Test:
    `LoutFontsTest` (`Test.LCM`).
31. **The kerning tables are too small** (found 2026-11-24, reading
    z37.c, and shown with reference 3.41 under valgrind). `FontRead`
    allocates the kern tables from `StartKernPairs`' count: the
    table of first characters' lists is too small by one when each
    pair has its own first character, a count of 0 or less (or one
    smaller than the pairs that follow) gives tables that are
    written past, and each pair's index into the kern sizes is a
    byte, which wraps once a font has more than 255 different kern
    sizes, giving the wrong kern. polout's tables grow as needed and
    its indexes are `INTEGER`s; error 37.36 is kept, as the C gives
    it, when the sizes reach a positive count. Test: `LoutFontsTest`
    (`Test`, 300 kern sizes after `StartKernPairs 0`).
32. **The ligature table can overflow** (found 2026-11-24, reading
    z37.c). `ReadCharMetrics` checks the table's length (error 37.2)
    only after a ligature's characters, not after the character
    beginning each `L` clause or the 0 that ends each list, so a
    line of empty clauses (`L ;`) writes past the end of the table.
    polout's table grows as needed, and error 37.2 came where the C
    gives it, until bug 86 took the limit away. Test: `LoutFontsTest`
    (`Test`, 300 empty clauses).
33. **The metrics of characters not in a font are not set** (found
    2026-11-24, reading z37.c). `FontRead` sets the metrics only of
    the characters in the AFM file, and those of the others are
    whatever `malloc` gave, which reach the output when such a
    character's code is used (a character in the mapping but not in
    the font). polout's are 0. Test: `LoutFontsTest` (`Bogus`).
34. **`@Mapping { - }` crashes** (found 2026-11-24, reading z37.c and
    z38.c, and shown with reference 3.41). A `@FontDef` whose
    `@Mapping` is `-` is given mapping 0, which `MapCharEncoding`
    and the other mapping functions read from `MapTable[0]`, which is
    NULL. polout takes mapping 0 as a mapping with no characters
    (every character's unaccented form being itself), and a font
    with it as not recoded, since there is no encoding to recode it
    to. Test: `LoutFontsTest` (`Test Plain`).
35. **A size change with no font reads font 0** (found 2026-11-24,
    reading z37.c). When a font size is not a length (warning 37.47)
    and there is no current font, `FontChange` takes the size of
    font 0, which does not exist, from `finfo[0]`, which was never
    set. polout gives fatal error 37.48 ("no current font on which
    to base size change"), as the C does for a relative size with no
    font. Test: `font-size-no-font` (differs: size `12px`, where the
    reference crashes).
36. **Every packed hyphenation file loses a pattern** (found
    2026-11-24, reading z36.c, and shown with reference 3.41).
    `CompressTrie` moves the trie's strings to offset 0, and the
    string put in last, which is lowest, gets offset 0, which a
    trie slot reads as empty, so the last pattern or exception read
    from each `.lh` file is not in its `.lp` file, nor used.
    polout's packed strings begin with a byte that is not used, so
    no offset is 0; its `.lp` files differ from the C's in that byte,
    every string offset (one more) and the lengths, and hold one
    byte fewer of strings. Each of the 22 `.lp` files polout makes of
    `data/hyph` was compared with the reference's under that
    transform (2026-11-24): each is the same but for exactly one
    entry the reference lost. Tests: the cases `hyph-pack` and
    `init-library` (their expected `tiny.lp` is polout's), and `LoutHyphTest` (Tiny's
    pattern `f1e`, put in last).
37. **A 64th language** (found 2026-11-24, reading z43.c).
    `LanguageDefine` numbers languages from 1 with no limit, but
    words keep their language in 6 bits and its table of sentence
    endings has 64 entries (`MAX_LANGUAGE`), so the 64th `langdef`
    writes past the table and its words are in language 0. polout
    gives fatal error 43.8 ("too many languages (the most is 63)")
    at the 64th, a new message. The C's table of names was to double
    when full but never counted its entries, so it never did (and
    its rehash would have lost names); polout keeps its 100 chains.
    Test: the case `langdef-too-many`.
38. **A hyphenation file with no patterns** (found 2026-11-24,
    reading z36.c). With no patterns or exceptions, the packed trie
    has no nodes, and `Hyphenate` reads its first node past the end
    of what was read. polout hyphenates nothing in such a language.
    Test: `LoutHyphTest` ("no patterns").
39. **Ligatures stop the wrong break after punctuation** (found
    2026-11-24, reading z36.c, and shown with reference 3.41).
    `Hyphenate` clears the break after a ligature's first character
    at `rate[p+2]`, `p` counting from the start of the whole word,
    where the rating counts from its first letter, so after `k`
    punctuation characters it clears the break `k` places on. The
    reference breaks `(benef-icent)` and `((beef-less)` inside the
    `fi` and `fl` ligatures, where it breaks `bene`fi`-cent` alone.
    polout clears the right one. Test: `LoutHyphTest` ("ligatures
    after punctuation").
40. **`AdjustSize` scales a size by a whole factor** (found
    2026-12-03, reading z16.c). For `@Scale`, `AdjustSize` does
    `b *= bc(constraint(y)) / SF`, dividing the factor (in 256ths)
    first, so that a factor below 1 makes the adjusted size 0 and any
    other is rounded down to a whole number, where `MinSize` scales
    the same size as `b * bc / SF`. polout scales it as `MinSize`
    does. Test: `scale-galley-size` (differs: a galley flowing into a
    receptacle under `1.5 @Scale`, where the reference sets the next
    paragraph over the galley's last line).
41. **Not a bug: `SetNeighbours` moves `link`** (looked at
    2026-12-03, z16.c). The search for the gap before `link` moves
    `link` back over the indexes before it, and the search for the
    gap after starts there. It passes only over those indexes again,
    which are not definite, so it finds what it would have found from
    the first `link`. polout does as the C does.
42. **Margin kerning reads a word's style** (found 2026-12-03,
    reading z14.c). `KernWordRightMargin` and `KernWordLeftMargin`
    set the new word's `word_hyph` from `hyph_style(save_style(x))`,
    where `x` is a word, which has no `save_style`: the C reads
    whatever lies at that place in the word. polout takes `word_hyph`
    from the word it is cut from. Test: none yet; what the C reads
    differs from word to word.
43. **`@HShift` keeps a disposed child** (found 2026-12-03, reading
    z13.c). `BreakObject`'s `HSHIFT` case breaks its child `y` but
    goes on with the old `y`, which breaking may have replaced and
    disposed of. polout goes on with the object `BreakObject`
    returns. Test: none yet; the C's result depends on freed memory.
44. **Unset style fields when breaking a word** (found 2026-12-03,
    reading z13.c). The `ACAT` that `BreakObject` makes for a word
    too wide to fit, to hyphenate it, sets only some of its
    `save_style`'s fields, and the C leaves the rest (outdent,
    `nobreakfirst`, `nobreaklast`, margin kerning and others) as
    memory held them. The empty word that replaces what is deleted is
    the same. polout sets them to 0 and `FALSE`. Test: none yet; the
    C's result depends on memory.
45. **`@KernShrink` with an empty last word** (found 2026-12-03,
    reading z12.c). `MinSize` takes the last character of the right
    parameter's last word as `string(y)[StringLength(string(y))-1]`,
    which for an empty word is the byte before its text. polout takes
    no character, so nothing is kerned. Test: none yet; the C's
    result depends on memory.
46. **A database index's last line is lost if it has no newline**
    (found 2026-12-03, reading z45.c). `ReadLines` ends a line only
    at a newline, so a last line without one is dropped when an index
    is read into memory or sorted. Indexes lout writes always end with
    a newline, so only one made or edited by hand shows it. polout
    keeps the line. Test: `db-index-no-newline`, where lout drops
    the last entry (checked with an index naming lout's version,
    2026-12-03).
47. **Database fields too narrow** (found 2026-12-03, reading
    externs.h and z33.c). A symbol's number in a database is an
    `unsigned char` (`number(link)`), so in a database of more than
    255 symbols (the cross reference database of a large document) two
    symbols share a number and their entries are confused. The
    position of an index's first entry (`left_pos`) and the count of
    its lines in memory (`db_lineslen`) are `unsigned short`, so an
    index of more than 65535 lines loses the rest, and one whose
    header is longer than 65535 bytes is searched from the wrong place
    under `-M`. polout keeps each in a `LONGINT`. Test: none; the
    inputs are large.
48. **Database files left open** (found 2026-12-03, reading z33.c).
    `DbLoad` never closes an index it reads into memory, nor one it
    finds out of date before removing it; a document with many
    databases can run out of file descriptors. polout closes both.
    Nothing shows in output.
49. **Damaged index files** (found 2026-12-03, reading z33.c). The C
    trusts an index's lines. A header line without its number leaves
    the number unset; one with a trailing or doubled space reads the
    previous name again; a full name whose first part is unknown makes
    `PushScope(nilobj)`. An entry whose symbol number the header did
    not give reaches `NumToSym`'s assert, and with asserts off an
    unset symbol. `SearchFile` loops for ever if the index's last line
    has no newline (under `-M`). An entry missing its file name takes
    the search key as the file's name. polout warns 33.13 for a bad
    header line, as for an unknown symbol, skips an entry with an
    unknown symbol in `DbRetrieveNext`, and stops `SearchFile` at the
    end of the file; the last it keeps. Test:
    `db-index-unknown-symbol`. With indexes damaged in each of these
    ways, the reference's output was the same as polout's on
    2026-12-03, its undefined behaviour happening to come out right,
    and under `-M` it did not loop on an index whose last line has no
    newline, searching for a key before it or past it.
50. **An EPS file's needed resources keep their line ending** (found
    2026-12-03, reading z49.c). `PS_PrintEPSFile` copies the rest of
    a `%%DocumentNeededResources:` or `%%+` line, line ending and
    all, into the list of resources it writes in the trailer, so the
    trailer has an empty line after the last of them. polout leaves
    the line ending out. Test: `eps-needs-resources`.
51. **`@PrependGraphic` lines cut at 2047 bytes** (found 2026-12-03,
    reading z49.c). The prepend files are copied with `fgets` into a
    `MAX_BUFF` buffer, so a longer line is broken in two, which can
    split a PostScript token or string. polout copies each line
    whole. Test: `prepend-long-line`, a 3016-byte line that the
    reference breaks after 2047.
52. **A cut EPS line left without its end** (found 2026-12-03,
    reading z49.c). `ReadOneBinaryLine` stops at `MAX_LINE` bytes
    without a terminating null, so the tests of the line's beginning
    and `StringContains(..., "(atend)")` read on into what an earlier
    line left, and past the buffer. polout ends the line. Test: none;
    what lout reads there depends on memory.
53. **The graphics state stack overflows** (found 2026-12-03, reading
    z49.c). `PS_SaveTranslateDefineSave`'s short way pushes two
    states when it has checked for room for one, writing past
    `gs_stack`. polout takes it only when there is room for both, and
    otherwise the long way, which gives error 49.7. Test:
    `graphic-too-deep`, 46 nested `@Graphic`s, where the reference
    crashes (status 139) and polout reports 49.7; at 45 the two agree
    (2026-12-03).
54. **`AttachGalley` disposes of the wrong galleys** (found
    2026-12-03, reading z19.c). Removing a non-blocking `RECEIVING`
    index below the galley, the loop takes `Child(tmp, Down(y))`, the
    component's first child, where it means each galley `z` holds;
    since it never empties `z`, it either loops or kills what is not
    a galley. polout takes `Down(z)`. Test: none yet; the inputs
    that reach it are to be found with Phase 8's galleys.
55. **An unresolved cross reference's stand-in has no position**
    (found 2026-12-03, polout halting on a case). `CrossExpand` makes
    a `CLOSURE` for an unresolved cross reference with `New`, which
    leaves its file position as recycled memory had it, and when the
    closure's symbol has a `@Tag`, `CrossAddTag` generates a tag from
    that position's file. polout halted here (`FileName` of file 0);
    it now gives the closure the cross reference's position. Test:
    `db-retrieve`; under `-s` the tag does not show in output.
56. **Plain text deletes what ends in a page's last column** (found
    2026-12-03, polout's plain-text cases). z51.c's `Plain_PrintWord`
    keeps a word only if `h + len < hsize`, and `Plain_PrintPlainGraphic`
    a fill only if `stoph < hsize`, where the column after the word or
    fill may be `hsize`: so a word or fill that ends in the last column
    is deleted, with warning 51.1 or 51.4. Warning 51.1's position is
    `word_save_mark`'s, which nothing sets there, so lout prints
    whatever its memory holds. polout tests `<=`, and gives the word's
    own position. Test: `plain-last-column` (differs), whose words
    of 20 characters and fill of 20 columns, in a page 20 columns wide,
    lout deletes.
57. **Lines deleted as too wide have no position** (found 2026-12-03,
    comparing the manuals in plain text). Error 23.7, "object deleted
    (too wide for ... paragraph)", gives the position of the line, and
    two kinds of line have none: the `ACAT` z12.c's `MinSize` makes for
    each line of an unfilled paragraph (`lines @Break` and the like),
    and the `NULL_CLOS` that z06.c's `Reduce` makes for a galley's stub
    token (`GSTUB_EXT`, `GSTUB_INT` or `GSTUB_NONE`, which z18.c's
    `TransferBegin` makes with `no_fpos`). Both are made with `New`, so
    the position is what recycled memory held:
    lout's messages name a line of another paragraph or file, or 1,1.
    polout gives each the position of its paragraph or of the stub's
    galley. Tests: `plain-lines-deleted` (differs), where lout gives
    three lines deleted from one paragraph three different positions
    (4,1, 7,1 and 6,13; polout 7,1 for each), and `plain-overfull-line`,
    where lout's positions happen to be right. In the expert's and
    design manuals in plain text these are the only messages that
    differ, with 51.1's (bug 56).
58. **`-r` with `-PDF` lays out its earlier runs for PostScript**
    (found 2026-12-03, reading z01.c). Each run but the last uses a
    null back end, and z01.c's `run` chooses `PS_NullBackEnd` for
    PDF as for PostScript, so in those runs `@BackEnd` is
    `PostScript`, and whatever depends on it, and the cross
    references written then, are PostScript's. Separate runs of
    `lout -PDF` are PDF's in every run. polout takes the null back
    end of the back end asked for (`LoutBackEnd.Null`), so `-r2
    -PDF` gives what two runs of `-PDF` give. Test:
    `pdf-runs-backend` (differs), where a tall object in every back
    end but PDF moves the page mark: lout's `-r2 -PDF` prints no page
    number for it, two runs print 1, as polout's `-r2` does. (Its
    tall object was in a `PostScript` branch until Phase 14.2, whose
    decision 22 takes that branch in PDF too; it is now `else`, with
    an empty `PDF` branch.)
59. **A link_source's option is never found** (found 2026-12-03,
    reading z48.c). `PDFPage_ProcessLinkKeyword` looks for the
    option (`__FitH` and the others) after the link's name, but at
    the link's end, where it is never found; the whole link,
    option and all, becomes the name, which no target has, so the
    annotation is left out with warnings 48.39 and 48.40. Had it
    been found, `PDFKeyword_Find`, which takes the first keyword
    that is a prefix, would have read `__FitH`, `__FitV`, `__FitR`,
    `__FitB`, `__FitBH` and `__FitBV` as `__Fit`. polout looks
    where the option is, and matches it whole. Test:
    `pdf-link-dest` (differs).
60. **A link_source's default destination has six elements** (found
    2026-12-03, `pdf-doc`). `PDFSourceAnnot_Write`'s case for
    `kFitNoChange` falls through to `kFit`'s, writing `/Dest [ 3 0
    R /XYZ null null null /Fit ]`, which is not a destination. polout
    writes `/XYZ null null null` alone. Test: `pdf-link-dest`.
61. **`__pick` skips a character after a comma** (found 2026-12-03,
    reading z48.c). `PDFPage_EvalExpr` steps over each separator and
    then a character more, the space it expects, so with no space
    `__pick(2,30,40)` is 0 where it should be 40. polout steps over
    the separator alone, as `__add` and the others do. Test:
    `pdf-pick` (differs).
62. **`__pick` fails unless it picks its last value** (found
    2026-12-03, reading z48.c). `PDFPage_EvalExpr` reads the values
    up to the one picked and then expects `)`, so `__pick(1, 3, 4)`
    is fatal error 48.32, "')' expected"; the diagrams package's
    `__pick(1, "scale")` (diagf, a `scale` of two numbers) reaches
    it. polout reads the rest. Test: `pdf-pick`.
63. **z48.c's assertions name no function** (found 2026-12-03,
    reading z48.c). Its `Assert` passes `assert` a condition rather
    than a message, so input that fails one (`__div(1, 0)`,
    `__pick(0, ...)`) prints "assert failed in " and nothing after.
    polout names the function. `__pick` of a negative number passes
    the C's assertion (`count != 0`) and counts down past 0, reading
    on past the expression; polout's assertion is `count >= 1`. Test:
    `pdf-div-zero` (differs).
64. **PDF expressions and links are held to 512 bytes** (found
    2026-12-03, reading z48.c). `PDFPage_CollectExpr` and
    `PDFPage_CollectLink` collect into buffers of 512 bytes, with
    fatal errors 48.34 and 48.35 past them, and the text a graphic's
    word becomes is held to the same by an assertion. polout's grow.
    Test: `pdf-long` (differs), a URI of 619 bytes, where lout
    stops with 48.35, and an expression of 610.
65. **A change of baseline mark with no font reads font 0** (found
    2026-12-03, reading z50.c). `PDF_PrintWord` and
    `PDF_DefineGraphicNames` ask for `FontHalfXHeight(currentfont)`
    when the baseline mark changes, before a font is set, where
    font 0 is no font (as in bug 35). The value is not used, since
    the font's change that follows sets it again, so nothing shows.
    polout gives 0 for no font. Test: `pdf-baselinemark` (made by
    the reference until bug 80's fix, by polout since).
66. **PDF has no unit of degrees** (found 2026-12-03, the User's Guide
    in PDF). The library's `lengths` gives `d` in PDF as
    `__mul(__loutd, x)`, as it gives `x dg` in PostScript, where `dg`
    does nothing; but z48.c has no `__loutd`, so the first angle in a
    graphic is fatal error 48.33. The pie package's `initialangle {
    0d }` reaches it, which stops the User's Guide in PDF at its fifth
    run (its pie graphs are PostScript, which lout does not draw in
    PDF; polout does from Phase 14.2). polout's `__loutd` is 1, as
    `dg` is. Test: `pdf-degrees` (differs), `__sin` of
    `__mul(__loutd, 30)`, written out since Phase 14.2: decision 22
    gives `30d` as PostScript's `30 dg` in PDF too.
67. **A filter's standard output lands where the buffer stands**
    (found 2026-11-23 in the filter spike; decided 2026-12-03). z40.c
    runs a `@Filter` command with `system()` without flushing stdio,
    so what the command writes to its standard output (rather than
    into `@FilterOut`) lands in lout's output ahead of what stdio
    still holds: a place set by the buffer's size, not by the
    document. The user chose a fix: polout flushes its standard
    output before each command. Test: `filter-stdout` (differs), a
    filter on the fourth page, whose line lout writes ahead of the
    first page and polout after it.
68. **prg2lout reads lines of at most 1023 bytes** (found 2026-12-03,
    comparing raw mode on system files). `NextChar` and
    `InputMatches` read the input with `fgets` into a buffer of
    `MAX_LINE` (1024), so a longer line is read in pieces, and a
    piece that doesn't end in a newline is taken as the end of the
    input: the output stops at that line, and a token open there is
    closed, with "program text ended within string" at column 1022.
    poprg2lout reads lines of any length. Test: `prg2lout-long-line`
    (differs).
69. **prg2lout's tokens are held to 1023 bytes** (found 2026-12-03).
    A quoted token is saved in a buffer of `MAX_LINE`, so a string
    that runs on over several lines (a newline in a string is skipped
    with a message, and the token goes on) stops prg2lout with
    "internal error (token too long)" and exit status 1. poprg2lout's
    tokens have no bound. Test: `prg2lout-long-token` (differs), an
    unclosed string over 12 lines of 100 characters.
70. **prg2lout's "cannot open error file" has no newline** (found
    2026-12-03, reading prg2lout.c). poprg2lout ends the message with
    one. Test: `prg2lout-error-file-unopened` (differs).
71. **prg2lout's hash sums signed characters** (found 2026-12-03,
    reading prg2lout.c). A byte from 128 up would give a negative
    index into the keyword table. Latent: no language's identifiers
    take such bytes, and every language gave the same output with
    them. poprg2lout sums them unsigned.
72. **`SetupOneToken`'s message has its arguments swapped** (found
    2026-12-03, reading prg2lout.c). "token %s is INNER but has no end
    delimiter" is given the header for the name and the name for the
    header. Latent: no table has such a token. poprg2lout gives them
    in order.
73. **prg2lout's file names are held to fixed buffers** (found
    2026-12-03, reading prg2lout.c). The names of the files are
    joined, with `strcpy`, into `file_names[1024]`, and each is
    copied into `file_name[512]`, past whose ends a longer list or
    name writes. Neither 1100 files nor a name of 606 characters
    showed in the reference's output; poprg2lout has no bound.
74. **RSL's `isin` leaves a brace open** (found 2026-12-03, reading
    prg2lout.c). `RSLIsInToken`'s command is `@A sym{element @PO`,
    so `x isin s` in RSL ends unbalanced, and lout says "unmatched {
    (inserted })" of its filter file. poprg2lout writes
    `@A sym{element} @PO`, as `~isin`'s `notelement` and the other
    RSL symbols are written; tools/mkprgtables makes the change as it
    dumps the tables, and PrgTables' first comment notes it. Test:
    `prg2lout-rsl-isin` (differs).
75. **prg2lout exits with 0 after two errors** (found 2026-12-03,
    reading prg2lout.c; decided 2026-12-03). After "missing -l
    option" and after "expected new delimiter here" (a Perl
    `s{...}` whose second part has no bracketing delimiter) prg2lout
    exits with status 0, where every other error exits with 1. The
    user chose to fix it: poprg2lout exits with 1. Tests:
    `prg2lout-no-language` and `prg2lout-bad-delimiter` (differs).
76. **RSL's `||` has its string and command swapped** (found
    2026-12-03, reading prg2lout.c; decided 2026-12-03).
    `RSLParToken` is `FixedToken("@Eq { dbar } @FA @PO", "@PO")`, so
    it starts with text no RSL holds and `||` never gets eq's double
    bar, as `|-`, `always` and the rest get their symbols. The user
    chose to fix it as `FixedToken("||", "@Eq { dbar } @FA @PO")`;
    tools/mkprgtables makes the change. Like `always` and `|-`, it
    needs the eq package. Test: `prg2lout-rsl-isin` (differs).
77. **A whole unquoted token keeps the brace count of an earlier
    one** (found 2026-12-03, reading prg2lout.c). `StartEmit` sets
    `brace_depth` to 0 for `PRINT_NODELIMS_UNQUOTED` but not for
    `PRINT_WHOLE_UNQUOTED`, whose `EndEmit` closes as many braces as
    the count says. Latent: no table has a whole unquoted token.
    poprg2lout resets the count for both.
78. **A bad hyphenation file is left open** (found 2026-12-03, by
    `make valgrind`'s `--track-fds`). `ReadCompressedTrie` (z36.c)
    returns after warnings 36.11, 36.12 and 36.20 without closing the
    unpacked `.lh` file it opened, so each language whose file is bad
    keeps a descriptor until exit. It shows in no output; polout's
    `LoutHyph` closes it. Test: `LoutHyphTest` (its `bad.lh`), under
    `make valgrind`.
79. **`@Next` fails an assertion on a galley** (found 2026-12-03,
    looking for bug 23's input). `Next` (z32.c) has no case for a
    galley (`HEAD`), so `@Next { 3 x @FootNote { f } }` stops with
    "assert failed in Next: head" on every run. polout passes over a
    galley as over a closure, and increments the number before it, or
    once the footnote is numbered, the footnote's number, the last
    one in the object. Test: `next-galley` (differs).
80. **A page's last text is left open in PDF** (found 2026-12-04, in
    `pdf-baselinemark`'s expected output). The PDF back end writes a
    pending `)]TJ` and `ET` only before its next write to the page
    (`PDFPage_Write`, z48.c), and `PDFPage_End` writes none, so a page
    whose last mark is text, with no `Q` after it, ends in an
    unterminated string (`[(helloendstream`); poppler draws the page
    blank. A document's pages end with `Q`, so only an object printed
    bare shows it. polout's `End` (LoutPDFWriter) closes it. Test:
    `pdf-baselinemark` (differs, made with polout).
81. **A scaled `@IncludeGraphic` is called `@SysIncludeGraphic`**
    (found 2026-12-04, including EPS in PDF). `BreakObject` (z13.c),
    after `InsertScale`, sets `x` to the `@Scale` it inserted before
    warning 13.7 asks whether `x` is an `INCGRAPHIC`, so the warning
    names `@SysIncludeGraphic` for either. polout's `BreakObject`
    (LoutBreak) asks before. Test: `incgraphic-too-wide` (differs,
    made with polout; its PostScript is the reference's).
82. **PDF's scales are rounded, or left out** (found 2026-12-04,
    rendering the User's Guide). `PDF_CoordScale` (z50.c) writes a
    scale only when a factor is more than 0.01 from 1, and
    `PDFPage_Scale` and `PDFPage_Rotate` (z48.c) write factors as
    `%.2f`. PostScript's `PS_CoordScale` writes every scale, as
    `%.4f`. Lout's factors are 1/128ths, so `0.9922` (a `@VScale` to
    fit, or `0.995 @Scale`) is left out, and `0.9492` is written as
    `0.95`. A scaled object then takes up to 1% more room or less than
    Lout gave it: the User's Guide's page 246 (the `@Graph` sources
    in `0.95 @Scale`) ends a few points lower than in PostScript, and
    a rotation's sines and cosines lose their third place. polout
    writes every scale, and scale and rotation factors as `%.4f`.
    Test: `pdf-scale` (differs, made with polout; rendered, the same
    as the reference's PostScript).
83. **A `@LinkDest @Null` first in `|` or `/` is lost** (found
    2026-12-04, with dsf's heading bookmarks). Manifest puts a split
    above each child of a `|` or `/` concatenation that has threads
    (`ReplaceWithSplit`, z05.c), and the printer looks for
    `LINK_DEST_NULL` only as itself: along the concatenation,
    `FirstDefiniteLDN` and `NextDefiniteWithGapLDN` (z23.c) pass a
    split whose child is one; across it, `FixAndPrintObject`'s
    `COL_THR`/`ROW_THR` loop prints each child through its thread
    but begins at the first definite child, so splits before it are
    never printed. `{ aa @LinkDest @Null |0i Beta }` and
    `{ dd @LinkDest @Null / Gamma }` write no `/DEST` for `aa` and
    `dd` (the reference, checked). polout's `LDN` (LoutPrint) takes a
    split's child in the printing direction, and the across loop
    begins at the first child. Test: `linkdest-first-in-cat` (differs,
    made with polout).
84. **An `@HSpan` or `@VSpan` out of place ends the run** (found
    2026-12-05, by the podoc session, with a document that used
    `@Tbl` without `@SysInclude { tbl }`). `MinSize` (z12.c) warns that
    an `@HSpan` or `@VSpan` whose child is not a spanner is "replaced
    by empty object (out of place)" (12.15) and sizes it 0, but
    keeps it, and `FixAndPrintObject` (z23.c) asserts that its child
    is a spanner, so lout stops with "assert failed in FAPO
    HSPAN/VSPAN!" and status 1, as lout 3.40 does. polout's
    `FixAndPrintObject` (LoutPrint) prints it as the empty object the
    warning says it is. Test: `span-out-of-place` (differs, made with
    polout).
85. **The word that replaces a deleted `@StartHSpan` has no
    underlining state** (found 2026-12-05, with bug 84). When
    `BuildSpanner` fails (12.10 or 12.12), `MinSize` (z12.c) puts an
    empty word made by `MakeWord` in the object's place; `NewWord`
    does not set `underline()`, so the field is whatever its memory
    held, and `FixAndPrintObject`'s ACAT case asserts it is
    `UNDER_OFF` or `UNDER_ON`. lout's memory happens to hold one;
    polout's word held neither, and `x @StartHSpan y` in a paragraph
    stopped with "assertion failed (105)". polout's `SizeSpan`
    (LoutSize) sets it off. Test: `start-hspan-not-in-column` (made
    with the reference).
86. **A font may have only about 500 entries of ligatures** (found
    2026-12-09, setting text in Font Awesome 6, decision 46). z37.c's
    ligature table is `2*MAX_CHARS` bytes, since each character's
    lists are found by a one-byte offset, so an AFM file with more is
    fatal error 37.2, and polout's font files were 37.73. Font
    Awesome 6 Free's icons are ligatures of their names, hundreds of
    them. polout's table is an array of `INTEGER`s that grows as
    needed, so the limit is gone, in AFM files and font files alike.
    Tests: `LoutFontsTest` (a 300th ligature, after 299 lists of two
    characters), `otf-shared-glyph`, `otf-pdf-shared-glyph` (2,705
    ligatures).
87. **A character the font lacks borrows its unaccented form's
    metrics even when the font lacks that too** (found 2026-12-09,
    setting `é` in Droid Sans Hebrew). `FontWordSize` (z37.c) gives a
    missing character the metrics of `unacc[ch]` whenever the two
    differ, without asking whether the font has `unacc[ch]`; in a font
    with no `e`, `é` gets `e`'s empty metrics, no width, and no
    warning, and is drawn as the font draws a glyph it lacks: nothing
    in PostScript, `.notdef`'s box from an embedded font file.
    polout's `WordSize` (LoutFonts) borrows only from a form the font
    has, as its `Shortfall` already did, and otherwise sets a space
    with warning 37.60. Test: `afm-unaccented-missing` (differs, made
    with polout; its font, `PoloutTestNoE.afm`, written by hand, has
    `a` but no `e`, so `à` still borrows and `é` does not).
88. **A locale whose collation can't be set ends the run** (found
    2026-12-23, running podoc's tests on NetBSD). Each run calls
    `setlocale(LC_COLLATE, "")` unless `-l`, and when it fails gives
    warning 1.30, "unable to initialize collation" (z01.c). That sets
    `error_seen`, and the parser (z06.c) ends a run whose definitions
    have given a warning (fatal error 6.14 or 6.39), so the run ends at
    the first definitions read, for a warning that is not about them.
    NetBSD's C library refuses `LC_COLLATE` for every locale tried but C
    (`C.UTF-8` and `en_US.UTF-8` among them), so there no document
    could be set in a UTF-8 locale without `-l`; elsewhere a locale that
    isn't installed does it. In polout the warning is still given, on
    every run (the user's choice, 2026-12-23), but no longer counts as
    one seen (`LoutDiag.Excuse`), and the run goes on, collating by
    byte. Test: `locale-missing` (differs, made with polout).

## Lout after 3.41

Checked 2026-12-05. polout ports, and is compared with, Jeffrey
Kingston's Lout 3.41 of June 2023
(`lout-2023_06_19`), downloaded from
his page <http://jeffreykingston.id.au/lout/> as
<http://jeffreykingston.id.au/lout/lout-3.41.tar.gz>, whose whatsnew
says it changes no function over 3.40, only what the current C
compiler warned of. William Bader keeps a fork at
github.com/william8000/lout (3.43.5 at c8caec6, 2026-10-30). Its tag 3.41 (2020) is 3.40 with two CVE fixes, a
different 3.41 from Kingston's, and it has merged Kingston's June 2023
changes since. Its C was compared with the tarball's, change by
change, for what alters behaviour. The reference stays Kingston's
3.41, and of the fork's changes polout takes three: an object too
high for any page, in a form of its own (decision 43), and
`SOURCE_DATE_EPOCH` and `--help` and `--version` (decision 44). The details, with each change's
commit, are in
[docs/developer/lout-github-fork.md](docs/developer/lout-github-fork.md);
lout's project page is <http://savannah.nongnu.org/projects/lout>.

- **Fixed in polout already.**
  - The CVE fixes: z02 `srcnext`'s overrun (upstream bug 11), and
    z33 `DbRetrieveNext`'s, z39 `strcollcmp`'s and
    `StringQuotedWord`'s fixed buffers (polout's text grows as needed;
    Phase 1.3, the C's fixed buffers).
  - Uninitialized row and column sizes in `CopyObject`,
    `insert_split`, `MinSize` and `BreakObject`: polout's nodes are
    zeroed when made or reused (`LoutList`).
  - z37's font count, an `unsigned short` that wraps at 65535 so that
    error 37.21 and 37.51 can never be given: polout's count is an
    `INTEGER`.
  - prg2lout's `ErrorHeader` buffer, overrun by a long file name,
    and z14's `kerned_glyphs` and the NULL checks in
    z07, z22 `SetTarget` and z48: Oberon checks bounds and NIL.
- **Messages only.** z22's 22.2, "FindSplitInGalley failed", is given
  an argument it has no place for; polout prints the same text, and
  it is an internal error. z08's "word is too long" `%ld` changes
  only C's types.
- **Moot under decision 22.** `include/tblf`'s `@PaintBox` names
  `col` for `p` in its PDF branch, which polout never takes.
- **Changes to output, not adopted** (each would make polout differ
  from the reference):
  - `CM` is 72 × 20 / 2.54 (566.93) where it was 567, and `SF` 4096
    where it was 256 (`MAX_FULL_LENGTH` falling from about 148 m to
    9.2 m), so every length in `c` moves a little;
  - z49's `/cm` written with three decimals;
  - z16 `AdjustSize` no longer stops for a negative size under
    `@Rotate`, writes its sizes to stderr, and changes the words of 16.5;
  - z03's PDF, bitmap and WebP files for `@IncludeGraphic` through
    pdftops, convert or magick, and `@name@start:end` segments;
- **Taken: `SOURCE_DATE_EPOCH`, `--help` and `--version`** (decision
  44), as the fork has them, but that polout's PDF creation date
  honours `SOURCE_DATE_EPOCH` too. Tests `epoch-ps`, `epoch-pdf`,
  `option-help`, `option-version`; `make test` passes on Fedora (245
  cases, 2026-12-05).
- **Taken, in polout's own form: an object too high for any page**
  (decision 43). A component of a forcing galley (`@Display` in a
  document's text is one) higher than twice the space for it is
  rejected with 19.12 or 19.14, "will try elsewhere". No page is
  higher, so the galley stops there, and the rest of the document is
  lost, with only that warning and exit status 0. Under `-p`, a
  120-line `@OneRow` after "Before." leaves a plain-text page with
  "Before." and nothing else, in lout 3.41 and, until decision 43,
  in polout; in PostScript the same (checked 2026-12-05). The fork
  (c8caec6, z19 `AttachGalley`) lets such a component overflow its
  page in plain text only, with new warnings 19.16 and 19.17,
  "object too high for %s space; page will overflow", since plain
  text cannot scale. polout does so in every back end
  (`LoutGalleys.AttachGalley`, `Overflow`), still scaling where the
  C scales, and only in the height (the fork's `dim == ROWM`).
  The 120-line `@OneRow` then comes out whole, overflowing its page,
  with "After." after it, in plain text and PostScript, with warning
  19.16, and with the size finder's own warning that the page's
  constraint is broken. In PostScript and PDF the overflowing page is
  printed with its top at the first page's height, which is the
  paper's (`%%DocumentMedia`, the PDF `/MediaBox`), so that it runs
  off the bottom of the paper, not the top (`PrintComponents`, only
  once an object has overflowed, so that no other output changes).
  Tests: `tall-object-plain`, `tall-object-ps` (differs, made with
  polout). Of lout's manuals, the User's Guide in plain text meets it:
  the `@Graph` summary (`gra_summ`, 51.3c for 21.6c) was rejected, and
  lout's plain text, and polout's until decision 43, stopped after 264
  lines, in its table of contents; polout's now runs to the end of the index, 28,979 lines. The
  manuals' PostScript and PDF, and the other manuals' plain text, are
  as they were (`make compare`, 2026-12-05). `make test` passes on Fedora
  (241 cases) and `gmake test` on the six BSD hosts (2026-12-05).

## Phase 1: The repository, the harness and the spikes [done]

### Phase 1.1: Repository files and the build [done]

- `README.md`, `AGENTS.md`, `PLAN.md` and the research (done
  2026-11-23).
- `COPYING` (decision 1) and `.gitignore` (`build/`) (done
  2026-11-23). `COPYING` is upstream's file, unchanged.
- `GNUmakefile` on poroff's model: `make`, `make test`, `make clean`,
  `make install`, `make uninstall`, `POC` from `PATH`, `.NOTPARALLEL`,
  `POC_LIBRARY_PATH` unexported (done 2026-11-23).
  - `tools/mkconfig` writes `LoutConfig` (`LibDir`), one for the build
    tree (`build/lib/polout`) and one for `$(LIBDIR)`, as poroff's
    `RoffConfig`.
  - The library is made as upstream's `install` target makes it: the
    five parts copied, files 644, an empty `locale`, then the
    initializing run, `polout -x -s .../include/init`, given the
    parts with `-I`, `-D`, `-F`, `-C` and `-H` so that it works on
    a copy staged under `DESTDIR`. The run writes no paths into what
    it makes (the reference's `.li` hold none, checked 2026-11-23).
    `make lib` makes the build tree's, which the case tests use.
  - `make uninstall` removes the programs, the files install copied
    and the `.li` and `.lp` polout writes, and then only directories
    left empty, so a `LIBDIR` shared with other files is safe.
  - Proved 2026-11-23 with poc 0.15.0, in a copy with stub programs
    (not committed) and the reference `lout` standing in for polout:
    `make` builds both programs, rebuilding only what changed;
    `make test` runs a unit test; `make lib` and `make install
    DESTDIR=...` make a library identical to the reference's
    re-initialized under `LC_ALL=C`, but for decision 12's 26 lines;
    `make uninstall` leaves only a file it didn't install.
- `data/`: upstream's `lout.lib` sources (not the generated `.li` and
  `.lp` files), as decision 4 says, with `prg2lout` changed to
  `poprg2lout` where the packages run it (decision 12) (done
  2026-11-23).
  - The parts are upstream's `include`, `data`, `font`, `maps` and
    `hyph`, the same files the reference's install holds less its
    `.li` and `.lp` (compared 2026-11-23). `locale` is made empty at
    install, as upstream's makefile does.
  - The change is to the 26 command words `"prg2lout -r -l<Lang>"`
    in the thirteen files, two in each, and nothing else: their
    comments naming prg2lout, and `include/README`'s, are left as
    upstream wrote them. `diff -r` against upstream shows those 26
    lines only.
- Check that the libraries used (pounix, Ropes, podatetime) are
  installed for `-OC` on Fedora and the six BSD hosts, and record it
  in AGENTS.md. zlib's version on each host is known (decision 8).
  (Done 2026-11-23: a program importing `UnixProcesses`, `UnixFiles`,
  `Ropes`, `Instants` and `Zlib` built under `-OC` and ran on Fedora
  and all six hosts, each with poc 0.15.0 (39d2137).)
- polibz, the zlib binding (decision 13), built and tested on Fedora
  and the six hosts (done 2026-11-23) and installed in `~/.local/lib/poc` before
  Phase 11 needs it.

### Phase 1.2: The reference and the harness [done]

- `REFERENCE` in the makefile (done 2026-11-23; since 2026-12-22 it has
  no default, and comes from `local.mk`, not in git).
- `REFERENCEZ`, likewise,
  the compressing reference (decision 8; built 2026-11-23) (done
  2026-11-23).
- `tools/runcase`, `tools/runcases`, `tools/mkcase`,
  `tools/normalize`, `tools/compare`, `make case NAME=...`, `make
  compare` and `test/corpus.txt` (done 2026-11-23). Testing says what
  they do.
- Prove the harness with the reference on both sides, and with a fake
  that differs (done 2026-11-23, reference 3.41, in a scratch copy):
  - Cases made by `mkcase` with the reference (a document, a missing
    file, two runs settling a cross reference, `-PDF -o`, prg2lout)
    all pass under `runcases` with the reference standing in for
    polout and poprg2lout.
  - A fake changing one word fails its cases with the diff, and one
    losing the exit status fails on the status; `runcases` exits 1.
  - `mkcase` refuses a case marked `differs`.
  - `compare` over the whole corpus, with the compressing reference
    standing in for polout, finds all 12 runs the same, in 1 min 54 s.
    A fake whose PDF has one xref offset a byte out is caught by
    `qpdf --check`, though the normalized bytes are the same.
- Measure the manuals (done 2026-11-23, reference 3.41, on Fedora), each
  in a fresh copy of upstream's `doc/`, under `LC_ALL=C`:

  | Manual | Runs (README) | Settles at | PostScript | `-p` | `-PDF` |
  |---|---|---|---|---|---|
  | slides | 2 | 2 | 0.1 s | 0.1 s | 0.1 s |
  | design | 3 | 3 | 0.2 s | 0.2 s | 0.2 s |
  | expert | 4 | 5 | 1.3 s | 1.4 s | 1.3 s |
  | user | 5 | 5 | 23 s | 2.4 s | 20 s |

  - Times are for the whole `-rN` invocation at the settling count.
    "Settles at" means one run more gave the same normalized output,
    for each back end. The Expert's Guide's README asks for `-r4`,
    but one page number (34 to 35) changes on run 5.
  - Each back end is run with lout's own `-rN`, as the READMEs say,
    so the corpus's `<runs>` is 1.
  - The last runs give only the messages the READMEs expect, but for
    the back ends the READMEs don't cover: in plain text, slides and
    design say `replacing unknown @Case option PlainText by
    PostScript` (114 and 1847 times).
  - The User's Guide does not survive two back ends, on the
    reference's side too, and polout must do the same. In `-p` it
    writes only the title pages and preface (4084 bytes, status 0,
    with `no @ChapterList galley target precedes ...`). In `-PDF`, run
    5 ends with `fatal error: PDFPage_EvalExpr: __add, __sub, __mul,
    __div, or a unit keyword was expected` (status 1), after ignoring
    both EPS files and 430 unknown colours. This is the PostScript
    the PDF back end can't do, for the "PDF that can do what
    PostScript does" extension.
  - Only the Expert's Guide prints a date (Testing).
  - Found: upstream bug 2 (PDF to a pipe).

### Phase 1.3: Spikes for the risks [done]

Each spike is a throwaway program. The
result is written here.

- **Reals.** Format every `%.2f`, `%.3f` and `%.4f` value the
  reference writes for the corpus with `RealDigits.Fixed` and with
  `snprintf` through a C part, from the same `REAL`. Count the
  differences.
  - Result (2026-11-23, poc 0.15.0, glibc on Fedora): **`RealDigits.Fixed`
    gives `printf`'s text for every value tried but negative zero.**
  - The C formats fixed-point reals with `%.1f` (messages, z17's gap
    echo, z19), `%.2f` (z13 and z23 messages, z38, z51, z50's and
    z48's PDF), `%.3f` (z49, z50) and `%.4f` (z49). The value is
    nearly always a `float`: a length in Lout's units divided as
    `(float) length / CM` (or `FR`, `DG`, `PT`), or a ratio of two.
  - The spike had a C part doing `(float) a / b` and
    `snprintf("%.*f")`, and an Oberon `Format` built on
    `RealDigits.Fixed`. 35,045,119 values, none different:
    - `k / d` as `REAL` for k from -300,000 to 300,000 and d each of
      567, 4096, 128, 20, 144, 240, 256, 1440 and 120, at 1 to 4
      decimals;
    - `x / y` as `REAL` for x from 1 to 1,500 and y from 1 to 1,500
      by 7, at 2 and 4 decimals;
    - every `k / 2^j` (exact ties), k from -5,000 to 5,000 and j
      from 1 to 20, at 1 to 4 decimals;
    - 4,000,001 `LONGREAL`s around hundredths and half-hundredths,
      for z48's doubles, at 2 decimals.
  - poc's `REAL` division gave the C's `float` quotient, bit for bit,
    in every case.
  - Negative zero: `printf` writes `-0.00` and the spike's `Format`
    `0.00`, since it tested `v < 0`. Testing the sign bit fixes it.
    The four manuals' PostScript has no `-0.0`.
  - `RealDigits` is poc's internal machinery, which the reference
    guide says a program does not import itself, so its interface may
    change. The user chose to import it anyway (decision 14).
  - Not tested: reading reals (`sscanf("%f")`, z17, z37, z48), and
    i386, whose x87 arithmetic may differ (exact comparisons are made
    on Fedora only).
  - i386 did differ (found 2026-11-24, Phase 5): see Phase 5's
    `LoutLibc.Float`.
- **Sorting.** Check whether any two lines of the corpus's `.li` and
  sorted `.ld` files compare equal. If any do, check whether a stable
  sort gives glibc `qsort`'s order.
  - Result (2026-11-23, reference 3.41): **no two different lines
    ever compare equal, so the sort's stability can't show, and any
    sort with the C's comparison gives the reference's order.**
  - The C sorts in one place, z45.c `SortLines` (`qsort`). It is
    called by `SortFile` (z33.c `DbConvert`, writing a `.li`) and by
    `DbLoad` (the in-memory index). `.ld` files are never sorted:
    sorted galleys, such as the index's entries, are sorted as `.li`
    lines whose second field is the sort key and whose third is a
    sequence number.
  - With `-l` the comparison is `strcmp`. Otherwise (`COLLATE = 1`)
    it is z39.c `strcollcmp`. That splits each line with
    `sscanf("%[^\t]\t%[^\t]\t%[^\t]")` and compares the three fields
    with `strcoll`, then the whole lines with `strcmp`. It returns 0
    only for identical lines, which are indistinguishable.
  - The split is the scanf's, not a plain split at tabs. Each `\t`
    of the format skips any run of white space, and an empty first
    field ends the scan. polout splits the same way.
  - Each field is copied into a `char[512]` (`MAX_BUFF`), so a
    longer field overruns the stack: an upstream bug, fixed
    (decision 9) by comparing the fields in place. No corpus line has
    a field that long.
  - Checked: the corpus's four `lout.li` files (11,496 lines) and the
    library's six `.li` files have no duplicate lines. Run under
    `LC_ALL=C`, every one is in `strcollcmp` order, which for all of
    them is also `strcmp` order. The exception is `data/standard.li`,
    which the reference's installing run sorted under
    `en_US.UTF-8` (upstream bug 1).
  - Run under `en_US.UTF-8`, all four manuals' `.li` files are in
    `strcollcmp` order with glibc's `strcoll`, and they differ from
    the `C` ones. The expert's and the user's PostScript differ too,
    in the index's order. So a collating polout needs the C library's
    `strcoll` (a C part), as the research said, but not its `qsort`.
  - `-M` under `LC_ALL=C` with the reference's library again gave
    `unresolved cross reference @Roman&&1` (upstream bug 1).
- **The node graph.** Build `Node` and its extensions, `LoutList`,
  and a toy `Manifest` that `CASE`s on kinds. Compile under `-OC
  -lto`, and measure allocation of a few million nodes against the
  C's allocator.
  - Result (2026-11-23, poc 0.15.0, Fedora): **the design compiles and
    works as planned, but the node churn is 4.3 times the C's time
    under the collector alone, and 2 times with free lists.**
  - The spike had `Node` (`kind`, `pred` and `succ` by dimension), the
    extensions `Word` (text as `POINTER TO ARRAY OF CHAR`), `Object`,
    `Gap` and `Link`, and `LoutList` (`Append`, `Delete`, `Link`,
    `DeleteLink`, `Child`, `DisposeObject`). A toy `Manifest` `CASE`s
    on `kind` and guards to the layout.
  - The C twin used lout's own allocator: free lists by size and
    `calloc` chunks of 1,020 `ALIGN`s (z31.c `GetMemory`, the `New`
    and `Dispose` macros).
  - The workload was 20 rounds of: build a 200,000-word paragraph
    (groups of 50 words and gaps under `ACAT`s, all through links),
    manifest it, dispose of it. That is 16 million C records, or 20
    million Oberon blocks, since a word's text is a block of its own.
  - Times, the best of three on Fedora, built with `-OC -lto
    -trap-heap-exhausted`, and the C with `cc -O2`:

    | Version | Time | Peak memory |
    |---|---|---|
    | C, lout's allocator | 0.28 s | 51 MB |
    | Oberon, collector only | 1.20 s | 133 MB |
    | Oberon, collector, 16 MB chunks | 1.10 s | 133 MB |
    | Oberon, free lists by layout | 0.56 s | 76 MB |

  - Under the collector alone, about 75% of the time is the
    collector: sweeping, marking and searching its free lists.
  - With free lists, as the C has (disposed nodes kept by layout,
    words by the length of their text, and reused by the next `New`),
    the collector falls to about 10%.
  - For scale: a settled run of the reference over the User's Guide
    takes 4.25 s and 155 MB. By `perf`, 23.5% of lout's own time is
    `DisposeObject` and 20% is `CopyObject`, which is this churn. At 2
    to 4 times the C's cost for that part, polout would take about
    6 to 10 s.
  - Free lists bring back the C's hazard: a node used after its
    `Dispose` is silently reused, where under the collector alone it
    is harmless. The plan is to start with the collector alone, keep
    `New` and `Dispose` in `LoutList` so that free lists can be added
    there without touching the algorithms, and decide when the
    corpus runs (Phase 7): decision 16.
- **Hooks and module size.** A skeleton of the layers with
  `LoutHooks`, to show poc's handling of one large galley module
  (about 6,000 lines from z18–z22).
  - Result (2026-11-23, poc 0.15.0, Fedora): **no trouble.** The
    skeleton was the spike's `LoutList`, a `LoutHooks` of two
    procedure variables (`Manifest`, `FlushGalley`), and a generated
    `LoutGalley` of 8,855 lines: 150 procedures that walk the graph,
    `CASE` on kinds, call each other, and call up through the hooks.
    The main module set the hooks, and one of them called back down
    into `LoutGalley`.
  - Built with `-OC -lto -trap-heap-exhausted`, the whole program
    compiled in 0.9 s and 100 MB. `LoutGalley.o` came to 569 KB.
  - It ran 12 million calls within the module and 18 million through
    the hooks in 0.05 s, so the procedure variables cost nothing that
    shows.
- **Running a filter.** `system()`'s semantics through pounix
  (`/bin/sh -c`, exit status, the files left).
  - Result (2026-11-23, poc 0.15.0, pounix as installed, Fedora):
    **`UnixProcesses` does it.** Its command is
    `NewCommand("sh")` with the arguments `-c` and the command, every
    stream inherited. Then `Start`, `Wait`, and the status `system()`
    returns, which is the exit code times 256 when `exited` is set
    and otherwise the signal. The core-dump bit (128) is lost, but
    no reference filter dumps core. Six filters were run through the
    reference (`lout -U -p`, `LC_ALL=C`) and through the spike, and
    the two agreed on every one:
    - `sort` gave its output.
    - `exit 3` gave "failure (status 768)", with the filter's own
      "oops" on lout's standard error before lout's messages.
    - A command that isn't there gave status 32512, with "sh: line 1:
      nosuchcommand: command not found". Bash names itself by
      `argv[0]`, and `system()`'s argv[0] is "sh", as `NewCommand("sh")`
      gives.
    - A filter that wrote `lout.err` had each of its lines passed on
      as a warning at the `@Filter`'s position, and the file was
      removed.
    - A filter that killed itself with SIGTERM gave status 15.
    - A filter that wrote to standard output put "to-stdout" into
      lout's own output, ahead of the text lout had buffered.
  - `NewCommand("sh")` finds `sh` on `PATH`, where `system()` runs
    `/bin/sh`. `NewCommand("/bin/sh")` would make bash's messages say
    "/bin/sh:", and pounix can't set `argv[0]` apart from the path.
    The two shells differ only under an odd `PATH`.
  - `system()` also ignores SIGINT and SIGQUIT in the parent while the
    child runs. polout doesn't need that.
  - What z40 leaves:
    - It removes `lout.err` after reading it.
    - It removes the filter's output `lout<n>` after parsing it, but
      only when the filter succeeds. A failed filter leaves its
      `lout<n>` if its redirection made one; the reference left
      `lout3` beside the document.
    - It removes the inputs `louti<n>` at `FilterScavenge`.
    - Under `-S` it runs nothing and warns 40.2.
    - The reference's default is unsafe (`lout -V`: "Safe execution
      ... is default: no").
  - Two behaviours are odd rather than plainly wrong, so they were
    for the user, who decided them on 2026-12-03 (Phase 12):
    - Whether a failed filter's `lout<n>` is removed: no, as in lout
      (HUH.md).
    - A filter's standard output landing in lout's output at a place
      that depends on how much lout has buffered: polout flushes
      first (upstream bug 67). The library's filters all redirect
      it.

## Phase 2: Foundations [done]

State, 2026-11-23 (poc 0.15.0, Fedora): `LoutLibc` (and `LoutLibc.c`),
`LoutIO`, `LoutStrings`, `LoutDiag`, `LoutKeywords`, `LoutNodes` and
`LoutList`, `LoutFiles`, `LoutCommand` and `polout` written; `make
test` passes their unit tests (`LoutIOTest`, `LoutStringsTest`,
`LoutDiagTest`, `LoutListTest`, `LoutFilesTest`) and 25 case tests
of the command line, made with the reference (`-V` with the
compressing one). The same `gmake test` passed on the six BSD hosts, 2026-11-23, poc
0.15.0. `LoutStrings.Fixed` gives glibc's `%.2f` for the
values tried, negative zero included. Fatal messages are left for the
cases, since they end the run.

The command line, as written (`LoutCommand` and `polout`, from z01):

- **Every flag of z01 is read, with its messages**, and the usage
  text and `-V` match the reference's, normalized. Each run reads the
  command line again, as the C's does, from the arguments read once
  (`LoutLibc.GetArg`, since `Args.Get` cuts an argument short).
  Checked against the reference (2026-11-23) for every message of set
  1 that the command line gives, alone and with others; what is left
  differs only where later phases are needed (opening the source
  files, the back ends' `Plain_PrintInitialize`) and for upstream bug
  10.
- **The locale is set in two parts**, as in the C: `LC_MESSAGES`
  once (warning 1.6) and `LC_COLLATE` on each run unless `-l`
  (warning 1.30). `LoutLibc.SetLocale` (which set `LC_ALL`) is gone.
  The C's message catalogue isn't opened: the library's `locale`
  directory is empty.
- **`-V`'s compile time** is the time `make` last found a source or
  the compiler changed: `$(BUILD)/compiled`, written with `date '+%H:%M:%S
  %b %e %Y'`, which `tools/mkconfig` puts in `LoutConfig.Compiled`.
- **The C's `assert` on `-r` given twice** (`-r2 -r3`) gives its
  internal error 1.2, as the reference does, rather than halting:
  the input is bad, not polout.
- **`-e`'s file is opened once** (upstream bug 8), and `-` is counted
  as a source file (upstream bug 7); upstream bugs 9 and 10 are fixed
  too.
- **A run does nothing yet past the command line**: polout opens no
  source file, so the initializing run `make lib` makes is empty.

Files, as written (`LoutFiles`, from z03):

- **A file is a `Word`** holding its name as defined, as in the C,
  with its number, type, path and the rest in `Sized`'s fields
  (`usedSuffix` is now a `BOOLEAN`), and its full name, once found,
  as its child. The table is an array by number and a hash table of
  names, whose order doesn't show; of two files with one name, the
  first defined is found, as in the C (z02's 3.27 rule on including
  a file twice depends on `FileNum`; it is ported with z02).
- **The C's limits that show in messages are kept**: 3.2 (65,535
  files), 3.5 and 3.6 (names of 2,048 and 512 bytes), 3.9 and 3.10
  (a position too long to print in 512), 3.15 (a path name of 512).
- **`EchoFilePos` is `FilePos(b, pos)`**, written into a buffer
  before `LoutDiag.Begin`, since it may give a fatal message and
  messages don't nest; `PosOfFile` takes a `VAR` result, since poc's
  procedures can't return records. `LoutFiles` sets
  `LoutDiag.FileName` and `FileSource`. The banner of a nested
  include was checked against the reference (2026-11-23).
- **An index older than its database is removed** by modification
  time, as the reference's `USE_STAT` build does; `LoutFilesTest`
  can't make one file newer than another within a second, so this
  waited for Phase 9, whose case `db-index-older` dates its stale
  index 2000-01-01 (the case file `older`). The index has polout's
  version line, so only its age makes polout rebuild it; the
  reference rebuilds it for its version, and the two agree. Without
  the dating polout keeps the stale index (checked 2026-12-03). If
  polout's version changes, the case's index must say the new one, or
  it tests only the version.
- **`OpenIncGraphicFile`** is left for Phase 7 (upstream bug 6).
- Upstream bug 5 is fixed.

The node graph, as written:

- **`LoutKeywords`** holds externs.h's 171 `KW_` strings, in its
  order. **`LoutNodes`** holds the 170 kinds, the gap, constraint and
  style records, the node records, the kind predicates, `Image` (z26's
  names, typos and all: `hspannner`), and the gap and constraint
  procedures. **`LoutList`** holds the list macros as procedures,
  `New`/`Dispose`, the definite-child walks and z07.
- **The records follow MemInit's layouts** (z31.c): `Node` has the
  kind and the two lists; `Link`, `CrossRef` and `ExtGalley` extend
  it; `Item` (what every object has: its position and the os2x flags)
  extends it and is extended by `GapObj` (the C's `GAP_OBJ` layout,
  also `TSPACE` and `TJUXTA`), `Symbol` and `Sized`; `Sized` (sizes,
  and what files and fonts keep) by `Word` and `Object`; `Object` by
  `Head`. The C's closure layout and its object layout are one record,
  `Object`. `INCLUDE`, `SYS_INCLUDE` and `CROSS_LIT`, which MemInit
  doesn't list, get `Object`.
- **Aliases get their own fields.** Where the C reuses one field
  under several names with different meanings (`spanner_count` and
  `spanner_sized`, `incg_type` and `filter_use_begin`, `shift_type`
  in `save_style`, `word_save_mark` over `fpos`, and the others in
  `LoutNodes`'s first comment), polout has a field for each, so no
  value is read as another's. A narrow C field that wraps (`spanner_fixed`
  in 6 bits, `spanner_sized` in 16, `uses_count` in 8) does not wrap
  in polout.
- **`New` gives a typed record and zeroed fields**; the C's free
  lists give whatever the record last held. Free lists are not kept
  (Phase 1.3); `Dispose` only marks the node `disposed`, as the C's
  debugging build does. `NewGapObj` and `NewObject` are `New` typed,
  since poc doesn't allow a type guard on a call's result.
- **`CopyObject` takes a flag for `no_fpos`**: the C compares the
  pointer with `no_fpos`, not the value, so a copied position equal
  to it is still used. Copying an `ENV` sets the `ENV`'s own position,
  as in the C.
- **The C's `assert`s halt** (code 105). They are compiled out of
  the reference, which carries on.

Open items from the node graph:

- **`word is too long`** (fatal 1.1, z31 `GetMem`) comes at a length
  that depends on the C's record sizes (2,040 bytes on x86-64, under
  `MAX_WORD`, 2,048). `NewWord` doesn't check it; settle it when z02
  and z08, which make long words, are ported.
- **`is_cat_op`** (externs.h) is `(x)<=TJUXTA` where `(x)==TJUXTA`
  is surely meant, so its one use (z06 `Parse`, before a galley
  transfer) skips any token below 110 on the stack, not only the
  concatenation operators. Decision 15: fixed in Phase 3
  (`LoutParser`); the check against the corpus waits for galleys
  (Phase 8), since until then no transfer is made.
- **`save_style` and the constraint share storage in the C**, and
  `shift_type` and `shift_gap` live inside `save_style`; z08 sets
  them for `HSHIFT` and `VSHIFT` and z16 reads them. Check, when z08
  and z16 are ported, that nothing writes a `save_style` to these
  nodes and expects the shift values to change with it.
- **What an `Item` costs** in memory, with every field of every
  layout above it, is to be measured in Phase 7.


- **Diagnostics** (`LoutDiag`, from z28): the message builder, the
  two formats (`-a`), file banners, error blocks, `-e`, and fatal exit
  with status 1.
- **Strings and words** (z39): string utilities, number formatting,
  and the C part.
- **The node graph** (`LoutNodes`, `LoutList`, from `externs.h` and
  z07 and z31): kinds, layouts, list operations, `MakeWord`,
  `CopyObject`, `DisposeObject`.
- **Files and positions** (z03): file numbers, search paths, file
  positions (done 2026-11-23). The `@Include` rules (including the
  3.27 rule on including a file twice) are z02's, in Phase 3.
- **Command line** (z01's parsing only): every option, with the C's
  messages and usage text. `-V` and `-u` match the reference's output
  (done 2026-11-23).

## Phase 3: Reading Lout [done]

State, 2026-11-23 (poc 0.15.0, Fedora): `LoutChars`, `LoutSymbols`,
`LoutTokens`, `LoutTidy`, `LoutHooks`, `LoutLex`, `LoutEnv`,
`LoutDefs`, `LoutParser` and `LoutPredef` written, and `polout` reads
its source files: it loads the predefined symbols, parses the
document and stops, writing nothing. `make test` passes the unit tests
(`LoutSymbolsTest` added) and 50 case tests, 25 of them new: 21 made
with the reference (errors in definitions, macros, `@Database`,
`@PrependGraphic`, `@Include`, braces, unknown symbols and lines too
long) and four `differs` cases (upstream bugs 11 to 14). The same `gmake
test` passed on the six BSD hosts, 2026-11-23, poc 0.15.0.

- **The library and the manuals parse.** `make lib` (`polout -x` over
  the library) succeeds, and the slides, the design paper and the
  Expert's Guide parse without a message, with `-PDF`, `-p` and
  PostScript, in 0.06 to 0.17 s and 30 to 88 MB each. The User's
  Guide reaches `@Filter`, which halts with 106 until Phase 12.
- **Error messages match the reference's** for 18 of 22 tests of
  bad definitions, 18 of them now cases; of the others, one is
  upstream bug 14 and three need later phases (a closure's layout,
  "no current font", and `langdef`'s language table).
- **The parts a later phase ports are hooks** (`LoutHooks`):
  procedure variables the parser and lexer call, set to stubs here.
  The galley transfer's stub returns its galley unchanged as a
  closure, so the parser undoes the transfer and keeps the galley as
  an object, which Phase 8 replaces. Cross references, `@Filter` and
  reading an environment from a database halt with 106 (Halt codes).
- **Upstream bugs 11 to 17** were found and fixed; bugs 4 and 9 have
  their tests settled.


- **The lexical analyser** (z02): character classes, `@` as a
  letter, longest-match delimiters, the include stack, `@Verbatim`
  and `@RawVerbatim`, and reading paragraph by paragraph.
- **Tokens** (z04) and **the symbol table** (z29, z30): scopes,
  visibility, import, export and extend.
- **Definitions** (z05) and **the parser** (z06), with the precedence
  table, named and body parameters, macros, `@Use` and `@Database`.
- Case tests: syntax errors and their messages, which polout can
  match before it can lay anything out.

## Phase 4: Objects, closures and manifest [done]

Begun and done 2026-11-23. Done so far, each with `make test` passing (poc
0.15.0, 2026-11-23):

- `LoutGaps` (z17: `GetGap`, `MinGap`, `ExtraGap`, `ActualGap`,
  `EchoLength`), with `LoutGapsTest`; bugs 18 and 19.
- `LoutStyle` (z11: `@Space`, `@Break`, `@YUnit`, `@ZUnit`) and
  `LoutColour` (z42 and z52, one table type for both), with
  `LoutStyleTest`.
- `LoutEnv`'s `ClosureExpand`, `ParameterCheck` and z47's
  environment cache; the parser now calls `LoutEnv` directly.
- `LoutObjectIO` (z41), with `LoutObjectIOTest`: eleven components
  of a small document are written to a database, printed, read back
  from where they were written and written again, the same. The
  closures it writes were checked by hand against the reference's
  cross reference database for the same source (2026-11-23); the
  reference writes `???` for verbatim and `@Case` values (z10), so
  those were checked against z41.c. Bugs 20 and 21. `@Filter`'s part
  (z40 `FilterWrite`) is a hook, `LoutHooks.FilterWrite`, until
  Phase 12.
- The unit tests now run with standard input from `/dev/null`: a
  test that parses, as `LoutObjectIOTest` does, would otherwise read
  the terminal after its file, since `LoutCommand.Parse` takes `-`
  as the source when none is named.
- z25 and z26's debugging output are not ported (the C's `DEBUG_ON`
  code); `EchoLength` is the part of z26 messages need.

- `LoutManifest` (z08, and z32's `Next`), with `LoutManifestTest`:
  29 components of a small document, each manifested in the C's
  initial style and printed, covering the closures, `@Case`,
  `@Next`, `@Plus`, `@Minus`, `@Underline`, words joined in a
  paragraph, the threads of marks in `/` and `|`, `@Open`,
  `@SetContext` and `@GetContext`, `@Common`, `@Rump`, `@Meld`,
  `@Insert`, `@OneOf`, `@Rotate`, `@HShift`, `@Scale`,
  `@Verbatim`, `@Tagged` and the `@Curr...` symbols, with their
  warnings. The words of each were checked against the reference's
  plain text for the same objects (2026-11-23, reference 3.41); an
  independent reading of the port against z08.c and z32.c found one
  difference (`@GetContext`'s copy took the wrong positions), now
  fixed. Bugs 22 to 28. Fonts, languages, small capitals, `@Filter`,
  cross references, `@Target` galleys and `@Enclose` are hooks in
  `LoutHooks` until their phases. `LoutLibc.ScanLong` (sscanf's
  `%d`) and `LoutCommand.BackEndName` moved there so that
  `LoutManifest` shares them.
- In-place kind changes, checked against the node types
  (`LoutList.New`): `Manifest` turns `UNDERLINE` into `ACAT` (both
  `Object`), `WORD` into `QWORD` (both `Word`) and `LINK_DEST` into
  `LINK_DEST_NULL` (both `Object`), so each keeps its record type,
  and the free lists, which go by record type, are not upset.
- `@Underline`, and `@Meld`, `@Common` and `@Rump` when a parameter
  is not a paragraph, set `padjust` off in the style `Manifest` was
  given, not in a copy, so the objects manifested after them in the
  same `|` or `/` concatenation lose an `@PAdjust` around it. Raised
  with the user, who chose on 2026-11-24 to keep lout's behaviour and
  document it in HUH.md, which now lists such odd behaviour kept.

Still to do: nothing.

- **Closures** (z09), **style** (z11), **gaps** (z17), **colour**
  (z42), **textures** (z52), **environments** (z47) and **object
  input-output** (z41).
- **Manifest** (z08), with every primitive operator.
- **Object echo** (z25, z26), where messages print objects.
- Check each in-place type change against the layouts (the research,
  "The object graph") and record the result here.

## Phase 5: Fonts, characters and languages [done]

- **Character maps** (z38): the LCM files and encodings.
- **Fonts** (z37): AFM, sizes, kerning, ligatures, composites,
  `@FontDef`, small capitals.
- **Languages** (z43) and **hyphenation** (z36): `.lh` to `.lp`
  (the reference's but for bug 36), and hyphenating words.
- Unit tests for each. The case test of `polout -x` on a copy of the
  library moves to Phase 9, since `-x` writes the databases' index
  files. It is `init-library` there, on a small library of its own.

State, 2026-11-24 (poc 0.15.0, Fedora):

- **Character maps** (`LoutMaps`, z38's `MapLoad` and the lookups)
  and **fonts** (`LoutFonts`, z37, and z38's `MapSmallCaps`, which
  needs the fonts and so lives there, breaking the C's cycle between
  z37 and z38) are written. `polout` initializes both and gives
  their operations to `LoutHooks`.
- `Font` is abstract (halt 107 for an operation not overridden), and
  `AfmFont` its one extension, as Design says.
- Upstream bugs 29 to 35 are fixed. The smaller fixes, which have no
  number because the C's result was only unset or the limit only a
  buffer's: an AFM ligature list with no `;` ends at the end of the
  line, where the C read on past it; names, tags and words have no
  length limit (the C's fixed buffers of 30 to 512); there are at
  most 65,535 fonts (error 37.21), where the C's check came only at
  102,400, after its 16-bit font numbers had wrapped; a number an
  AFM line lacks is 0, where the C used one it had not set, or the
  previous line's; blank lines in an extra AFM file are skipped,
  where the C acted again on the line before; and LCM lines have no
  length limit (z45's `ReadOneLine` cut them at 510 bytes).
- `LoutFontsTest` (53 tests) reads Times Base, Slope and TimesCE Base
  from `data/font` through `@FontDef`s the test writes, with the
  databases' lookup stubbed until Phase 9, and an AFM file and an LCM
  file it writes for bugs 29 to 34. Every size it checks was worked
  out by hand from the AFM files, and `PrintAll` and `Needed` agree
  with the C's code and with the reference's output for the same
  fonts. Three expectations first written wrong were the test's:
  `KPX f i -20`, `ogonek` twice in `LtLatin2.LCM` (the first, 158,
  is found), and `x`'s width.
- **Languages** (`LoutLanguages`, z43) and **hyphenation**
  (`LoutHyph`, z36) are written. The hyphenation module is above the
  languages and gives them its `ReadHyphTable`, which an initializing
  run calls from `langdef`, as the C's z43 calls z36. Upstream bugs
  36 to 39 are fixed. A packed file too short, or whose trie points
  outside itself, is error 36.17, where the C read on regardless
  (its case comes in Phase 6, when words are hyphenated);
  lines and words have no length limit (`MAX_BUFF`, `MAX_WORD`).
- `LoutHyphTest` (36 tests) defines five languages and hyphenates
  with lout's English patterns and a small file it writes, from the
  `.lh` files and again from the `.lp` files made of them. The
  English breaks agree with the C's rating over the reference's
  `english.lp`, worked out by a script for each word, and those
  inside ligatures with the reference's PostScript (2026-11-24). The
  test's first ligature words were wrong: Times has `fi` and `fl`,
  not `ff`.
- 13 new cases, 11 made with the reference: errors 36.1, 36.2, 36.6
  to 36.10, 36.13, 36.20 and 43.2, a placeholder file, and two
  marked `differs` (`hyph-pack`, bug 36; `langdef-too-many`, bug 37).
- poc gives no `NEW` of an array of 0 elements (a runtime error), so
  the packed trie's nodes are allocated one more than read.
- **Reals on 32-bit x86** (found 2026-11-24 on NetBSD i386 and OpenBSD i386).
  poc's `REAL` arithmetic there is the x87's, whose registers keep
  more precision than a float, and a `REAL` result widened to
  `LONGREAL` (for `LoutLibc.Int`, or printing) keeps it: `0.7f` of
  12p was 167.99999..., truncated to 167, where the C's float product
  is 168.0. `-opt 0` fixed it on OpenBSD but not on NetBSD. Now each
  `REAL` result that the C truncates or prints goes through
  `LoutLibc.Float` (or `FloatInt`), which rounds it to a float
  through a `volatile float` in C: `@Font`'s and `@Break`'s widths
  (`Fixed`, and the `w`, `b`, `r` and `d` units), the small capitals
  length and its `@Font` word, `@Scale`'s factors, `@BlankLineScale`,
  and the centimetres of `PrintLength`. The products with `double`
  constants (`0.1D0 * w`, `0.9D0 * w`) cannot truncate differently,
  since those constants are above their true values. New `REAL`
  arithmetic must do the same, and `LONGREAL` arithmetic that is
  truncated or printed must round each operation to a double
  (`LoutLibc.Double`): `RotateSize` did not, and gave `@Rotate`
  sizes a unit apart on i386 (POLOUT-BUGS.md, bug 3, fixed
  2026-12-05). `make test` passes on Fedora and the six
  BSD hosts (poc 0.15.0, 2026-11-24).
- `make test` passes: the unit tests and the 63 cases.

Still to do: nothing.

## Phase 6: Sizes, breaking and filling [done]

- **Size finder** (z12), **object breaking** (z13), **filling** (z14)
  with optimal paragraph breaking, **size constraints** (z15),
  **adjustment** (z16), **rotation** (z34), **counters** (z32).
- Cases: one-page documents with no galleys beyond the page, such as
  `@Illustration` under `-EPS`. Moved to Phase 7 (below).
- A case of error 36.17: a packed hyphenation file cut short, read
  when a word is hyphenated (Phase 5). Moved to Phase 7 (below).

State, 2026-12-03 (poc 0.16.0, Fedora):

- **Size constraints, adjustment and rotation** (`LoutConstraints`:
  z15, z16 and z34, which call each other, in one module), **object
  breaking** (`LoutBreak`, z13), **filling** (`LoutFill`, z14) and
  **the size finder** (`LoutSize`, z12) are written. The float and
  double arithmetic of z15 and z34 is the C's, and each `REAL` result
  that the C truncates goes through `LoutLibc.Float` (Phase 5).
- **Counters** (z32's `Next`) were ported with the manifest in Phase
  4 (`LoutManifest`, upstream bugs 23 to 25), so needed nothing new.
- `@IncludeGraphic`'s bounding box comes through a new hook,
  `LoutHooks.IncGraphicBBox`, which halts (106) until the PostScript
  back end (Phase 7) gives it z03's `OpenIncGraphicFile` and z49's
  `PS_FindBoundingBox`.
- Upstream bugs 40 and 42 to 45 are fixed; 41 turned out not to be a
  bug. The smaller fixes in `LoutFill`, which have no number because
  the C's result was only a byte it should not have read or a buffer
  too small: a word's last character, looked at before a hyphenation
  gap, is none when the word is empty, and the kern before a
  margin-kerned word's last characters is 0 when they are the whole
  word, where the C read the byte before the word's text; at most 20
  characters are kerned into the margin, and the C's buffer of 20
  that held them had no room for the 0X after them; and the last
  interval of a paragraph is not looked at as ending in a tab gap,
  which the C did through a null pointer when the interval was tight
  (it never is).
- `LoutSizeTest` (21 tests) builds a paragraph in Courier 10p as the
  manifest builds one, puts it in `1.5i @Wide`, and sizes it as a
  galley does, across and then down, which fills it. Its lines are
  the reference's for the same Lout (the test's first comment gives
  it), and so are the lines each is broken into again at `60p`; its
  height, 88 up and 554 down, agrees with the reference's baselines;
  and in `90d @Rotate` its sizes turn as they should. It checks the
  constraint operations and `RotateSize` alone too. Three heights
  first written wrong were the test's: words are measured from their
  mark, half the x-height above the baseline.
- **The cases move to Phase 7.** A run's output needs the galley
  printer (z23) and the PostScript back end (z49), and at least the
  root galley's part of z18 to z21 to reach them, none of which is
  written, so no document can be printed yet, even one page under
  `-EPS`. The cases of this phase,
  and 36.17's, are made with Phase 7's first output.
- `make test` passes: the unit tests and the 63 cases, on Fedora and
  the six BSD hosts (poc 0.16.0, 2026-12-03).

Still to do: nothing.

## Phase 7: The PostScript back end, the galley printer and galleys [done]

- **Galley transfer, attaching, flushing, the galley maker and galley
  service** (z18–z22), moved here from Phase 8 (decision 17), since
  nothing is printed without them.
- **The galley printer** (z23) and **print service** (z24).
- **Databases** (z33), with **the sort** they use (z45), and **time**
  (z35), moved here from Phase 9
  (decision 18): fonts come from `@FontDef` databases. The cases run
  with `-s`.
- **Cross references** (z10), moved here from Phase 9 (decision 18,
  later): every package document reaches `CrossAddTag`.
- **Vertical hyphenation** (z44), moved here from Phase 8 (decision
  17, later).
- **PostScript** (z49): headers, fonts and encodings, pages,
  `@Graphic`, `@IncludeGraphic` (including gunzip), `@PrependGraphic`,
  `@IncludeGraphicRepeated`, links.
- **EPS** (`-EPS`).
- First byte-identical PostScript for single-page cases.
- From Phase 6: cases of one-page documents with no galleys beyond
  the page, such as `@Illustration` under `-EPS`, which size, break
  and fill; and error 36.17, a packed hyphenation file cut short,
  read when a word is hyphenated.

State, 2026-12-03 (poc 0.16.0, Fedora):

- **Galleys** (`LoutGalleys`: z18 to z22 and z44), **the galley
  printer** (`LoutPrint`: z23, with z24's print service), **the back
  end** (`LoutBackEnd`, abstract, and `LoutPostScript`: z49),
  **databases** (`LoutDb`: z33, with z45's sorting), **time**
  (`LoutTime`: z35) and **cross references** (`LoutCross`: z10) are
  written. `LoutHooks` still stands in, halting 106, for optimal
  galleys (z46) and filters, so a run without `-s` halts in
  `FindOptimize` until Phase 8.
- Upstream bugs 6, 46 and 49 now have cases, and 50 to 55 are found
  and fixed (above).
- 16 new cases, 79 in all, pass with `make test`. Those made with the
  reference: `doc-hello`, `doc-paragraphs` (hyphenated),
  `doc-tbl-rotate`, `doc-eq`, `illustration-eps` (`-EPS`),
  `report-footnotes` (four pages, with footnotes and unresolved cross
  references), `graphic-repeated-links` (`@IncludeGraphicRepeated`,
  links) and `db-retrieve`. Those marked `differs`, each checked
  against the reference by hand: `eps-needs-resources`,
  `prepend-long-line`, `graphic-too-deep`, `eps-gz-space`,
  `hyph-packed-short`, `db-index-no-newline`,
  `db-index-other-version` and `db-index-unknown-symbol`.
- `tools/normalize` makes a database index's version line the same
  for both programs, and changes the date in the marker that ends an
  `@IncludeGraphicRepeated` form (`Lout_Marker_<date>`). The makefile leaves out of `cases.passed`'s
  prerequisites a case file whose name has a space, which make would
  split.
- `gmake test` passes, 79 of 79 cases, on the six BSD hosts, poc 0.16.0,
  2026-12-03, after pounix, argparser, ropes, podatetime and polibz
  were rebuilt there with 0.16.0 (each after its own tests passed),
  since poc 0.16.0 refuses a library 0.15.0 wrote.

## Phase 8: Galleys [done]

- **Optimal galleys** (z46); z18 to z22 and vertical hyphenation
  (z44) moved to Phase 7 (decision 17). Until z46, a run without
  `-s` halts (106) in `FindOptimize`.
- Decision 16's measurement of free lists, over the corpus.
- Cases grow from one page to multi-page documents with footnotes,
  floats, columns and running headers.
- The manuals in `make compare`, with `-s` (no cross references).

State, 2026-12-03 (poc 0.16.0, Fedora):

- **Optimal galleys** (`LoutOptimize`: z46's FindOptimize,
  SetOptimize, GazumpOptimize and CalculateOptimize, set into
  `LoutHooks`; DebugOptimize is left out with the C's debugging).
  A run without `-s` no longer halts there.
- **Cases**, 4 new, 83 in all, each over several runs, without `-s`,
  byte-identical to the reference's PostScript, `lout.li` and `.ld`:
  `optimize-pages` (a report with `@OptimizePages`, 3 runs, whose
  `.ld` holds `@OptGall {39 39 35 39 33}`), `book-floats` (a book of
  13 pages with contents, chapters, sections, figures, tables,
  footnotes, endnotes and running titles, 3 runs), `optimize-book`
  (the same book optimized, 4 runs, reaching GazumpOptimize) and
  `columns-headers` (two columns with running titles and footnotes,
  2 runs). The last two use a copy of the library's `book` or `doc`
  in the case, changed only in the option tested.
- **The manuals.** The PostScript of slides, design and expert, with
  every run their READMEs give (and so with cross references, which
  Phase 7 brought), is the same as the reference's, so the corpus
  needs no `-s`. The User's Guide halts (106) in
  `LoutHooks.FilterCreate`: it uses `@Filter`, Phase 12's, and is
  compared from then. Plain text and PDF wait for Phases 10 and 11.
- **Free lists** (decision 16), in `LoutList.New` and `Dispose`, one
  for each record layout, which `New` records in the node's new
  `layout` field (it fits in the padding after `kind` on 64-bit); a
  node made otherwise, such as `LoutEnv`'s cache entries, which
  extend Object, is left to the collector. A reused node is zeroed;
  a reused word gets new text, since other modules keep a word's text
  by pointer. Elapsed time, the best of three, the C's for
  comparison: slides 0.48 s without, 0.18 s with (lout 0.07 s);
  design 1.28 s, 0.43 s (0.18 s); expert 10.0 s, 4.2 s (1.31 s).
  Before them, allocation and collection were about half of polout's
  time by `perf`. With `POLOUT_NO_FREE_LISTS` set the 83 cases and
  the three manuals give the same output.
- **A node used after its Dispose**, found by the free lists: the
  PostScript back end's table of link destinations kept each name
  without linking it, as the C's `ltab_insert` does, so the printer
  disposed of the name and its node was reused, and `LinkCheck` gave
  49.14, "link name ... has no destination point", for names that had
  one (`book-floats`, `optimize-book`). A port bug, not upstream's:
  the name is linked now.
- **An oddity in GazumpOptimize**: z46.c tests
  `gall_dir(hd) == COLM && external_hor(dest)` twice, joined by `||`.
  The second was surely meant to be another case, probably ROWM and
  `external_ver`, but which is a guess, and the change would reach
  only an optimized horizontal galley, which no case or manual has.
  The user chose to keep the C's test (2026-12-03); it is in
  [HUH.md](HUH.md).
- **Halt codes**: `LoutSymbols`' scope-stack asserts halted with 106,
  the code for unported operations; they now halt with 105, as the
  other modules' asserts do.
- `make test` passes, 83 of 83 cases, on Fedora and on the six BSD
  hosts (2026-12-03, poc 0.16.0).

## Phase 9: Cross references and databases [done]

- Cross references (z10), databases (z33), the sort they use (z45)
  and time (z35) moved to Phase 7 (decision 18); this phase tests
  them over several runs.
- Multi-run cases: `lout.li` and the `.ld` and `.li` files compared
  with the reference's after each run. Bibliographies, indexes, sorted
  galleys, `@Merge`, `@OptimizePages`.
- The manuals in `make compare` with every run, until settled. With
  this phase, the User's Guide's five runs should match.
- Collation cases under a UTF-8 locale.

State, 2026-12-03 (poc 0.16.0, Fedora):

- **Compared after every run.** A case of several runs keeps, in
  `run<i>/`, what each run before the last left (Testing), and
  `tools/compare` compares the corpus's runs the same way. The
  multi-run cases of Phase 8 (`book-floats`, `columns-headers`,
  `optimize-book`, `optimize-pages`) gained theirs. The corpus has
  `slides-runs` (2 runs), `design-runs` (3), `expert-runs` (5) and
  `user-runs` (5), each without `-s`: the first three are the same as
  the reference's after every run (`lout.li`, the `.ld` and `.li`
  files and the PostScript), checked again after the bug 1 fix. The
  User's Guide halts (106) in each run at its first `@Filter`
  (Phase 12).
- **Upstream bug 1 is fixed** (the user's choice, 2026-12-03): every
  database index but `lout.li` is sorted and searched by `strcmp`.
- **New cases**, 8, 91 in all: `refs-index` (a report's
  bibliography and index over 3 runs), `collate-utf8` (`lout.li`'s
  sorted index and reference list under `en_US.UTF-8`, 3 runs),
  `db-library-locale` and `db-index-bytes` (bug 1),
  `ld-first-parameter` (bug 20), `lcm-code-256` (bug 29),
  `db-index-older` (an index older than its database, with the case
  file `older`) and `init-library` (`-x` on a small library, its
  `.lp` polout's, bug 36).
- **Collation cases** are skipped where `sort` shows the C library
  doesn't collate as glibc does (Testing): on the six BSD hosts.
- `make test` passes (91 of 91) on Fedora, and on the six BSD hosts (88
  of 88, 3 skipped), 2026-12-03.

## Phase 10: Plain text [done]

- **The plain-text back end** (z51): `-p` and `-P`, with character
  sizes.
- Cases from the User's Guide, section 3.6 and its tables.

State, 2026-12-03 (poc 0.16.0, Fedora):

- **`LoutPlain`** is z51's real back end: a page of characters, each
  word written where it falls, printed top line first without
  trailing spaces, with a form feed between pages under `-P`. Its
  REAL arithmetic is the C's, float quotients through
  `LoutLibc.Float`. `-EPS` with `-p` or `-P` reaches the C's
  `assert` in `Plain_PrintInitialize`, so it gives the C's message
  (1.2, status 1) rather than halting; the procedures the back end's
  flags keep the printer from calling halt (105). `LoutBackEnd`'s
  stand-in (`Later`, 106) is now PDF's alone.
- **Upstream bugs 56 and 57 are fixed**: what ends in a page's last
  column is printed, and lines deleted as too wide get their
  paragraph's position.
- **A porting bug, found by the User's Guide in plain text**: the C's
  `MoveLink(link, x, dir)` is a macro that reads `x` only after
  cutting `link` out of its list, so `MoveLink(link, NextDown(p),
  PARENT)` with `link` already just after `p` leaves it there.
  Oberon reads the argument first; given `link` itself, `MoveLink`
  cut it out of every list, and `SearchGalley` went round forever
  (z19.c's `AttachGalley` rejecting a galley; z18.c's
  `TransferComponent` and `TransferEnd`, polout's `FlushWidowed`).
  Both sites now call `LoutList.MoveLinkAfter`. The other macros taking an argument
  that a side effect could change (`Link`, `ReplaceNode`,
  `TransferLinks`, `MergeNode`) were checked: none reads one changed
  by its own work. Test: `plain-galley-reject`, a reduced User's
  Guide.
- **New cases**, 11, 102 in all: `plain-doc` (a document's fonts,
  sizes, lists, footnotes and contents, 2 runs), `plain-unpaginated`
  (2 runs), `plain-formfeed` (`-P`), `plain-sizes` (`-p` with
  character sizes), `plain-tbl` (a table with rules), `plain-graphic`
  (`@PlainGraphic`, and graphics plain text omits), `plain-eps`,
  `plain-galley-reject`, `plain-last-column` (bug 56),
  `plain-overfull-line` and `plain-lines-deleted` (bug 57).
- **The corpus**: the slides in plain text are the same as the
  reference's; the design and expert manuals' text is the same, and
  their messages differ only by bugs 56 and 57; the User's Guide
  halts (106) at its first `@Filter` (Phase 12).
- `make test` passes (102 of 102) on Fedora, and on the six BSD hosts
  (99 of 99, 3 skipped), 2026-12-03.

## Phase 11: PDF [done]

- **The PDF back end** (z48, z50): objects, fonts, pages, the
  graphics interpreter, links, `@DocInfo`.
- **Compression** (decision 8) through `LoutDeflate`, and the option
  that turns it off.
- The manuals through `-PDF`, also checked with `qpdf --check` and
  `pdftotext`.
- Upstream bug 2: PDF written to a pipe, fixed, with its case.

State, 2026-12-03 (poc 0.16.0, Fedora):

- **`LoutPDFWriter`** is z48: the PDF file's objects, its fonts and
  pages, the page's text and graphics state, the graphics
  interpreter (`__xsize` and the rest, `__add` to `__pick`, `__sin`
  and the like, through `LoutLibc`'s trigonometry, computed as the C
  does, in double rounded to float), links (sources, destinations,
  URIs) and the info dictionary. It counts every byte it writes, for
  the cross-reference table's offsets, rather than asking the file
  where it is (bug 2). **`LoutPDF`** is z50's back end, on
  `LoutBackEnd`'s record; `LoutBackEnd`'s stand-in (106) is gone.
  **`LoutDeflate`** compresses a page's content stream through
  polibz, with the C's buffers of 4096 bytes and its rule for when
  they are given to zlib, so the compressed bytes are the
  compressing reference's. `LoutTime.PDFDate` is the creation date.
- **`-z`**, polout's own, turns compression off (decision 8's
  option, its name settled 2026-12-04): it is in the usage message,
  listed in `docs/user/differences.md`, and `tools/runcase` drops
  it from the reference's arguments. The committed PDF cases use it
  and are compared with the uncompressed reference, but for
  `pdf-compressed`, which has a `compressed` file and is made and
  compared with the compressing one. Its bytes are zlib-ng's (Fedora's
  zlib); the BSDs' zlib compresses the same text into other bytes, so
  `tools/runcases` skips a compressed PDF case, with a "skip - " line,
  unless polout's libz is zlib-ng's. (`version` has a `compressed` file
  too, for `-V`'s "PDF compression on", and runs everywhere.)
- **Upstream bugs 2 and 58 to 66 are fixed**: the pipe, `-r` with
  `-PDF`, the link_source's option and default destination,
  `__pick`, z48's assertions, the 512-byte limits, font 0's
  x-height, and `__loutd`.
- **New cases**, 10, 112 in all: `pdf-doc` (a document's fonts,
  graphics, links and contents, 2 runs), `pdf-compressed` (2 runs),
  `pdf-baselinemark` (bug 65), and, differing by their bugs,
  `pdf-pipe`, `pdf-runs-backend`, `pdf-link-dest`, `pdf-pick`,
  `pdf-div-zero`, `pdf-long` and `pdf-degrees`. The cases that print
  the usage message gained `-z`'s line and are now `differs`.
- **The corpus**: the slides, design and expert manuals in PDF,
  compressed, are the same as the compressing reference's, each run
  of each (the PDF lines run once per process, as separate runs, for
  bug 58); `qpdf --check` finds no errors in polout's three, and
  `pdftotext` gives the same words from each as from the reference's
  (1423, 13995 and 39877). The User's Guide in PDF halts (106) at
  its first `@Filter` (Phase 12), as in PostScript and plain text;
  before `__loutd` it matched the reference's runs but for bug 20,
  and the reference stops at run 5 with 48.33 (bug 66).
- Not done, as in the C: the PDF link procedures `LinkSource`,
  `LinkDest`, `LinkURL` and `LinkCheck` of the back end are empty,
  as z50's are (its "still to do"); links come from the graphics
  interpreter's keywords. The pie package writes PostScript into a
  PDF graphic, which neither program draws.
- `make test` passes (112 of 112) on Fedora, and on the six BSD hosts
  (108 of 108, 4 skipped: the 3 collation cases and `pdf-compressed`),
  2026-12-03.

## Phase 12: Filters and poprg2lout [done]

- **Filters** (z40): `@Filter`, `@Pipe` and its relatives, `-S`/`-U`.
- **poprg2lout** (prg2lout.c): the tokenizer tables and every
  language, compared stand-alone with `prg2lout` and through `@CP`,
  `@Eiffel` and the rest.
- The User's Guide's chapter 12 examples.

State, 2026-12-03 (poc 0.16.0, Fedora):

- **`LoutFilter`** is z40: a filtered parameter copied into
  `louti<n>`, the command run as `system()` runs it (through
  `sh -c`, with its status as `system()` gives it) by pounix's
  `UnixProcesses`, `lout.err`'s lines as warnings, `lout<n>` read
  back in the parameter's scope, `-S`'s refusal (40.2), and the
  scavenging of the input files. `LoutHooks`' stand-in for filters
  (106) is gone. A failed filter leaves `lout<n>`, as lout does
  (HUH.md); polout flushes its standard output before each command
  (bug 67, the user's choice).
- **poprg2lout** is prg2lout.c but its tables: the command line,
  raw and non-raw modes, the tokenizer with its states, the
  keywords' hash, and the setup of each token. Its lines, tokens and
  file names have no bound. **`PrgTokens`** holds the C's TOKEN and
  LANGUAGE as records with open arrays. **`PrgTables`**, the 13
  languages and their tokens, is written by **`tools/mkprgtables`**,
  which compiles prg2lout.c itself with a small C program that
  prints its tables as Oberon, so that none of them is copied by
  hand; it first blanks the C's comments, since one holds an old
  copy of a Perl table, and it applies the tables' two fixes (bugs
  74 and 76), which PrgTables' first comment lists. Run it again
  only if prg2lout.c changes.
- **Compared stand-alone with prg2lout**, raw mode on system files:
  C (457), Python, Perl, Pod, Ruby, Tcl, Haskell (200 or 400 each),
  Java (177), JavaScript (199) and Eiffel (134), every difference
  (33 files) being bugs 68 and 69; and 87 command lines covering
  every option, with the same output, messages and status, and the
  same usage message.
- **Upstream bugs 67 to 77 are fixed**; 71, 72, 73 and 77 are latent.
  The user chose fixes for 67, 75 and 76, and to keep a failed
  filter's output file and the Perl regular expression's repeated
  operator (HUH.md).
- **New cases**, 47, 159 in all: 7 filter cases (`filter-begin`,
  `-database`, `-fail`, `-pipe`, `-pipes`, `-safe`, `-stdout`), 38
  of poprg2lout alone (one per language in raw mode, the options,
  each message, and the bugs), and `prg-languages` and
  `prg-options`, which use all 13 packages and their options
  through `@Filter`. A case may name its program in `program`
  (`prg2lout`); `tools/compare` gives each side its own prg2lout.
- **The corpus**: the User's Guide, whose chapter 12 runs
  poprg2lout through `@Filter`, is the same as the reference's in
  PostScript after each of its four runs but for the time it prints
  (an example of `@Time`, taken when each ran) and bug 50; in plain
  text but for bug 57's positions; in PDF the reference stops with
  48.33 (bug 66), and qpdf finds polout's sound. The slides, design
  and expert manuals are as they were.
- `make test` passes (159 of 159) on Fedora, and on the six BSD hosts
  (155 of 155, 4 skipped: the 3 collation cases and `pdf-compressed`),
  2026-12-03.

## Phase 13: The corpus, the BSD hosts and install [done]

- `make install` and `make uninstall`, the installed initializing
  run, and `-V`.
- `make valgrind` clean.
- `gmake test` on the six BSD hosts.
- `docs/user/differences.md` complete, and README's status updated.

Done 2026-12-03, with poc 0.16.0:

- **Install.** `make install PREFIX=<dir>` installs 314 files:
  the two programs, and the library with the initializing run's 6
  `.li` and 22 `.lp` files, each the same as the build tree's
  (`build/lib/polout`). Against the reference's `lout.lib` every one
  differs, as documented: the `.li` files in their version line and
  order (bug 1), with the same entries once sorted, and the `.lp`
  files in bug 36's byte. The installed `polout -V` says its version
  ("polout Version 0.1.0 (Basser Lout 3.41)") and the installed
  library's directories. The installed polout, run with a `PATH` of
  only the installed `bin`, ran `prg-languages` (filters running the
  installed poprg2lout) to the same output and messages as
  `build/bin`'s, but for the date and the library's path. With
  `DESTDIR=<dir> PREFIX=/opt/polout`, everything is staged under
  `<dir>`, and `-V` names `/opt/polout/lib/polout`. Installing over
  an installation works and writes the same files. `make uninstall`
  removes everything it installed, and `PREFIX` itself if empty
  (under `DESTDIR`, the directories above `PREFIX` stay).
- **`make valgrind`** ("Testing"): the unit tests and the
  168 cases under memcheck, every case passing, 222 logs with no
  error, no memory lost, nothing reachable but the collector's, and
  no descriptor open at exit. Getting there: fork children wrote
  logs with no summary (`--child-silent-after-fork`); and polout and
  poprg2lout left their files open at exit, as the C leaves them to
  `exit`, so `LoutIO` now keeps the files it opens and `CloseAll`
  closes them at every exit (fatal errors, poprg2lout's `Exit`, the
  end of polout's runs); and bug 78. `tools/runcases` looks for
  zlib-ng's libz in the program `tools/vgrun` runs, so
  `pdf-compressed` runs under valgrind too.
- **Cases for the fixed bugs**: every fix that shows in output now
  has a test or says why it has none. 9 new cases, all `differs`:
  `message-long-word` (bug 3), `runs-suffix-twice` (9),
  `verbatim-long-line` (16), `yield-else-among` (17),
  `incgraphic-bad-depth` (22), `next-strut` (24),
  `font-size-no-font` (35), `scale-galley-size` (40) and
  `next-galley` (79, found while looking for an input for bug 23,
  which is latent). 168 cases in all.
- **`docs/user/differences.md`** lists every fixed bug that shows,
  bugs 9, 22 and 79 added, each with its test.
- **The BSD hosts**: `gmake test` passes on all six (164 of 164
  cases, 4 skipped: the 3 collation cases and `pdf-compressed`), and
  on Fedora (168 of 168), 2026-12-03.

## Phase 14: After the port

Each item begins only by the user's decision, with its own
sub-phases written here first. The research, "Beyond the port", has
the analysis; in order of dependence:

- **PDF parity, the native part**: `@VMirror` and `@HMirror`,
  textures (as PDF patterns), font descriptors and widths, the link
  check, and JPEG and PNG for `@IncludeGraphic` (PNG needs inflate,
  decision 13).
- **PDF parity, `@Graphic`**: an interpreter for the PostScript that
  Lout's own packages write (`include/*.lpg` and their `@Graphic`
  text), turning it into PDF path operators, so Diag, Graph, Fig and
  the rest draw in PDF. EPS files in PDF output through it where it
  suffices, or through ghostscript as a filter.
- **OpenType and TrueType fonts**: metrics from `cmap`, `hmtx`,
  `kern` or `GPOS`, ligatures from `GSUB`; subset embedding in
  PostScript (Type 42, or CFF) and PDF (`FontFile2`, `FontFile3`).
- **UTF-8 input**: decoding, character classes and case from
  pounicode, fonts looked up by Unicode, hyphenation patterns
  converted, plain text written as UTF-8. Latin-1 stays the default
  unless the user decides otherwise.
- Message catalogues, and modules shared with poroff. Neither is to
  be done for now (the user, 2026-12-04): catalogues not at all, as
  upstream's translations are of 3.05 and messages stay English
  (decision 10); the font modules (`OpenType*`) become a shared
  library only when another program needs them.
- **Oberon-2 and Ada 2022 in poprg2lout** (decision 41): Phase 14.6.
- **Bidirectional text** (decision 47, open): Phase 14.8.
- **What Hebrew and Arabic need beyond bidi** (decision 48, open):
  shaping, marks and languages, Phase 14.9, after 14.8.
- **Chinese, Japanese and Korean, set horizontally** (decision 49,
  open): Phase 14.10.
- **Vertical text** (decision 50, open): Phase 14.11, after 14.10.

### Phase 14.1: PDF parity, the native part [done 2026-12-04]

Chosen by the user 2026-12-03. Everything here is new: lout 3.41
prints nothing for any of it in PDF (z50.c's stubs, `mirror_avail`
FALSE, z48.c's "we don't do font descriptors (yet)"), so every
result is a deliberate difference from the reference (decision 19),
checked by `qpdf --check`, by `pdftotext`, and by rendering with
ghostscript beside the reference's PostScript of the same source.
The header stays `%PDF-1.2`: nothing below needs more, but for a PNG
with alpha (`/SMask`, PDF 1.4), which raises it only in a file that
has one. Each sub-phase has its own cases, made by polout and
looked at by hand, each marked `differs`.

1. **Mirrors.** `mirrorAvail` for PDF too; z23's HMIRROR and
   VMIRROR then print through `CoordHMirror` and `CoordVMirror`,
   written as `-1 0 0 1 0 0 cm` and `1 0 0 -1 0 0 cm` inside the
   `q`/`Q` the C already brackets them with. Cases: `@HMirror` and
   `@VMirror` of words, of a rotated object, and nested.
2. **Links.** `LinkSource`, `LinkDest` and `LinkURL` for PDF, on the
   annotation machinery `LoutPDFWriter` already has for `@Graphic`'s
   `__link_source`: a `/Link` annotation whose `/Dest` is a named
   destination, the names gathered into the catalogue's `/Dests`
   (PDF 1.1); `@URLLink` a `/URI` action. `LinkCheck` warns, as
   PostScript's 49.14 does, of each source with no destination, under
   a new number, 50.5. bsf's `@CrossLink` and `@ExternalLink` then
   link in PDF, as they do in PostScript. Cases: a cross link in a
   document, one to a later page, a URL, a missing destination, a
   destination named twice.
3. **Font descriptors and widths.** Each font resource gets
   `/FirstChar`, `/LastChar` and `/Widths` from the metrics polout
   already reads (through the font's mapping, so the widths are those
   of the encoding the page uses), and a `/FontDescriptor` from the
   AFM (`/Flags`, `/FontBBox`, `/ItalicAngle`, `/Ascent`, `/Descent`,
   `/CapHeight`, `/StemV`), for every font, the standard 14 too
   (decision 21). Fonts stay unembedded (embedding is
   Phase 14's OpenType item). Cases: a word in each of the four
   faces of a family, a font with a remapped encoding, `Symbol`.
4. **JPEG and PNG for `@IncludeGraphic`.** Chosen by the file's
   first bytes, not its name. The size the object takes, which
   LoutSize now takes from `%%BoundingBox` through the
   `FindBoundingBox` hook, comes from the image: pixels at the
   density it records (JPEG's JFIF or EXIF density, PNG's `pHYs`), or
   72 per inch without one. JPEG goes in as it is (`/DCTDecode`,
   grey, RGB or CMYK from its SOF). PNG of 8 bits or fewer, not
   interlaced and without alpha, goes in as its `IDAT` data with
   `/DecodeParms << /Predictor 15 ... >>`, needing no inflate;
   palettes as `/Indexed`; interlaced, 16-bit and alpha images need
   inflate (polibz, decision 13), alpha written as an `/SMask`. In
   PostScript, a JPEG or PNG still gets the C's EPS diagnostics, and
   an EPS file in PDF still gets 50.4 until Phase 14's `@Graphic`
   item. Cases: a JPEG of each colour space, PNGs grey, RGB, palette,
   interlaced and with alpha, a file neither (50.4 as now), and
   `@IncludeGraphic` beside text to show the size. An image that
   needs a PDF later than the header's 1.2 (a progressive JPEG 1.3,
   a soft mask 1.4) raises the catalogue's `/Version`, since the
   header is written before any image is read.
5. **Textures** (decision 20). coltex's `@TextureCommand` writes
   PostScript whatever the back end: `scale hscale vscale angle
   hshift vshift 2 [bbox] xstep ystep { paintproc } LoutMakeTexture
   LoutSetTexture`. The PDF back end would read that text with a
   small evaluator for the operators coltex uses (`add`, `mul`,
   `div`, `neg`, `dup`, `pop`, `moveto`, `lineto`, `rlineto`, `arc`,
   `closepath`, `fill`, `stroke`, `setlinewidth`, `setdash`) and
   write an uncoloured tiling pattern (`/PatternType 1 /PaintType 2`)
   with its `/Matrix`, set by `/Pattern cs /Pn scn` with the current
   colour, so textured words draw as in PostScript. bsf's `@Box
   paint` gives PDF `"q f Q"` and drops the texture (data/ is not
   ours to change), so textured boxes stay solid in PDF; the
   evaluator is the seed of the `@Graphic` item's interpreter. Cases:
   each of coltex's textures on a word, scaled and rotated, a texture
   inside a colour change, and `@SetTexture` back to solid.
6. **The end**: the corpus's PDF compared as before, where its
   documents use none of the above; differences.md, README and
   AGENTS updated; `make valgrind`; the BSD hosts.

Progress, verified on Fedora with poc 0.16.0, 2026-12-03:

- **14.1.1, mirrors, done.** `LoutPDFWriter` keeps the current
  transformation matrix (`ctm`, saved with each `q`), so that links
  can be given in default user space; `Mirror` writes the `cm` and
  multiplies it in. Case `pdf-mirror` (words, rotated, scaled,
  nested, both at once); its pages render as polout's PostScript of
  the same source does under ghostscript, but for glyph
  rasterization.
- **14.1.2, links, done.** A `@LinkSource` is a `/Link` annotation
  whose `/Dest` is the name `PS.ConvertToPDFName` gives, its
  rectangle the object's box through the matrix (so rotated and
  mirrored links are right: checked against `pdftotext -bbox`); a
  `@LinkDest` an entry in the catalogue's `/Dests`, `[page /XYZ left
  top null]`; a `@URLLink` a `/URI` action, its `(`, `)` and `\`
  escaped. A source whose destination is not yet known is resolved
  again at its page's end and then at the file's end, where it is
  written as a dead link (no `/Dest`) if it has none. New warnings,
  the PostScript back end's own words: 50.5 "link name %s has no
  destination point", 50.6 "link destination %s ignored (there is
  already one at%s)", 50.7 "%s ignored; left parameter not a simple
  word". Since bsf's `@PageMark` makes a `@LinkDest`, every PDF made
  with the doc packages now has `/Dests`. Case `pdf-links`;
  `pdf-compressed`, `pdf-doc` and `pdf-runs-backend` remade.
- **14.1.3, font descriptors and widths, done.** LoutFonts now keeps
  what a descriptor needs from the AFM header (`Fonts.Descriptor`,
  the font's `desc`): `ItalicAngle`, `Ascender`, `Descender`,
  `CapHeight`, `StdVW`, `IsFixedPitch`, `FontBBox`, and
  `EncodingScheme FontSpecific` as symbolic; bad or missing values
  are no error, as in the C, which reads none of them. Of the 161
  AFM files in `data/font`, 2 (Symbol among them) lack `Ascender`,
  `Descender` and `CapHeight`, taken then from the bounding box, and
  81, the standard 14 among them, lack `StdVW`, guessed as 140 for a
  bold weight and 80 otherwise. Every font resource (decision 21)
  has `/FirstChar`, `/LastChar` and `/Widths` from the first size's
  metrics, which are the AFM's by the codes of the face's mapping,
  0 for a code not in the font, and a `/FontDescriptor`, written
  once for each PostScript font name. `/Flags`: fixed pitch 1,
  symbolic 4 or nonsymbolic 32, italic 64 where `ItalicAngle` is not
  0. Case `pdf-fonts` (Times' four faces, Courier, Helvetica, Symbol,
  Dingbats); the PDF cases that print text were remade, their
  differences only the new objects, the renumbering and the xref.
- **14.1.4, JPEG and PNG, done.** A new module, `LoutPDFImage`,
  reads a JPEG or PNG, known by its first bytes, into what an image
  XObject needs. The PDF back end wraps the size hook
  (`LoutHooks.IncGraphicBBox`, which the PostScript back end
  installs): in PDF, an image's size is its pixels at its density
  (JFIF, else EXIF IFD0's `XResolution`, `YResolution` and
  `ResolutionUnit`, for JPEG; `pHYs` in metres for PNG), else at 72
  to the inch, rounded to whole points, its lower left corner 0 0;
  any other file goes to PostScript's hook and then 50.4 as before.
  JPEG: baseline, extended and progressive Huffman (SOF0 to SOF2),
  8 bits, 1, 3 or 4 components; an Adobe CMYK one (APP14) gets
  `/Decode [1 0 1 0 1 0 1 0]`, as Photoshop's inverted inks need.
  PNG: grey, RGB and palette of 8 bits or fewer, not interlaced, as
  their IDAT data under `/Predictor 15`; otherwise inflated
  (`LoutDeflate.Inflate`, through polibz), unfiltered, Adam7 undone,
  16 bits cut to their high byte (PDF 1.2 to 1.4 have no 16), grey of
  fewer bits widened to 8, and alpha split into an `/SMask`, these
  deflated again when compressing and written as they are under `-z`
  (so that `pdf-images`' bytes don't depend on the zlib, as they did
  on the BSD hosts' first run);
  `tRNS` is ignored, the image drawn opaque. An image that can't be
  read gets the new warning 50.8 "image file %s ignored (%s)" and no
  size. The writer keeps one object per file, however often it is
  drawn, written after the stream of the first page that draws it,
  as fonts are; the page's resources get `/XObject` and the ProcSet
  `/ImageB /ImageC /ImageI`. Checked: `qpdf --check`; every lossless
  test image (grey, RGB, palette of 2 and 8 bits, one bit, alpha,
  grey with alpha, 16-bit grey, RGB and RGBA, interlaced RGB, palette
  and 4-bit grey) comes back from `pdfimages` the same pixel for
  pixel as PIL reads the file; JPEGs come back as they went in, and
  a CMYK one renders under ghostscript in the right hues; the page
  shows sizes, densities, scaling, rotation and transparency right.
  Cases `pdf-images`, `pdf-images-bad` and `ps-images` (the
  reference's, showing PostScript unchanged).
- **14.1.5, textures, done.** A new module, `LoutPDFTexture`,
  evaluates the text `@TextureCommand` gives (coltex's, or the
  user's) with a small stack machine: numbers, `[ ]` arrays, `{ }`
  procedures, `( )` strings, names, the Lout expressions (`__mul`,
  `__pt` and the rest) through the writer's evaluator, and the
  operators coltex's textures use: arithmetic, `dup`, `pop`, `exch`,
  the units (`pt`, `in`, `cm`, `em`, `sp`, `vs`, `ft`, `dg`), path
  construction (`moveto` to `arcn`, arcs as Bézier pieces of at most
  90°), painting and line state, and for the string texture
  `findfont`, `scalefont`, `setfont`, `charpath`, `flattenpath`,
  `pathbbox` and `show`, whose ink box comes from the AFM
  (`LoutFonts.InkBox`) of a font the document has loaded.
  `LoutMakeTexture` is run as in PostScript: the paint procedure
  becomes the pattern's content stream, its matrix translate · rotate
  · scale · scale, times the current transformation matrix when it
  is set (`LoutPDFWriter.SetPattern`), since a PDF pattern's
  `/Matrix` is to the page's default space. Each distinct pattern and
  matrix is one object (`/PatternType 1 /PaintType 2`, or 1 for the
  string texture, which paints its own colour as the PostScript's
  does), deflated when compressing, and set with the current colour
  through a page colour space `/PCSg`, `/PCSrgb` or `/PCScmyk`
  (`[/Pattern /DeviceRGB]` and so on). The PDF back end sets the
  colour and texture together, where PostScript's does: a word's and
  a graphic's. Going from no texture to `solid` writes nothing, so
  documents without textures are unchanged byte for byte. Text the
  evaluator can't run (an operator it does not have, a string
  texture in a font not loaded) gets the new warning 50.9 "texture
  not drawn, as PDF cannot (%s)", once for each texture, and is drawn
  solid; `-t` draws every texture solid, as in PostScript. Checked:
  `qpdf --check`; under ghostscript every texture of coltex, scaled,
  rotated, shifted, in grey, RGB and CMYK colours, nested and across
  a page break, draws pixel for pixel as polout's PostScript of the
  same source where gs keeps PostScript's pattern matrix (one word
  to a line), and otherwise differs by a phase of under a pixel,
  since gs's `makepattern` snaps the PostScript pattern to the
  device (`ps2pdf` writes its matrix as 0.04999 and 70.9 where the
  exact one is 0.05 and 70.85). bsf's `@Box paint` stays solid in
  PDF, as in the reference (data/ gives PDF `q f Q`). Cases
  `pdf-textures`, `pdf-textures-bad` and `pdf-textures-off` (`-t`).
  Every number the evaluator pushes, and every matrix product, is
  rounded to a float's precision (`LoutLibc.Float`), as gs keeps
  them, and numbers in the text are read by the C library (`sscanf`,
  correctly rounded), not by summing digits: on i386, x87 read
  triangular's `0.886` a float apart, giving `/YStep 141.76001`
  where the other hosts give `141.759995` (NetBSD i386 and OpenBSD i386,
  2026-12-03 and 2026-12-04).
- **14.1.6, the end, done (2026-12-04).** `docs/user/differences.md`
  lists what polout's PDF draws that lout's leaves out, with its
  tests; README.md and AGENTS.md say so. With poc 0.17.0 (5927bcaa),
  to which Fedora and the six hosts moved during this phase (pounix,
  argparser, Ropes, podatetime and polibz installed again on each),
  `make test` passes 177 of 177 cases on Fedora and 173 of 173, 4
  skipped, on the six BSD hosts,
  and `make valgrind` on Fedora finds no error (231 logs), 2026-12-04.

### Phase 14.2: PDF parity, `@Graphic` [done 2026-12-04]

Chosen by the user 2026-12-04, with decisions 22 and 23. A
PostScript interpreter in the PDF back end runs what Lout writes as
PostScript (the prologue z49 writes, the packages' `.lpg` files that
`@SysPrependGraphic` names, every `@Graphic` text, and EPS files),
and turns its painting into PDF operators. The `.lpg` files use 118
operators, and the manuals' PostScript 149 names in all (counted
2026-12-04, step 1): arithmetic, stacks,
dictionaries (`def`, `begin`, `end`, `known`, `where`, `store`),
control (`if`, `ifelse`, `for`, `forall`, `loop`, `repeat`, `exit`,
`stopped`, `exec`), strings and names (`cvs`, `cvn`, `cvx`,
`search`, `putinterval`, `getinterval`), paths (`moveto` to `arcn`,
`curveto`, `closepath`, `clip`), the matrix (`translate`, `rotate`,
`scale`, `currentmatrix`, `setmatrix`, `transform`), painting and
line state, and `findfont`, `scalefont`, `setfont`, `show`,
`stringwidth` and `currentpoint` for labels. As in 14.1, every
result is a deliberate difference from the reference (decision 19),
its cases made by polout, marked `differs`, and checked by
rendering. The oracle is the reference's PostScript of the same
source: polout's PDF and the reference's PostScript, rendered by
ghostscript at the same resolution, should match page for page,
within what anti-aliasing and gs's pattern snapping (14.1.5) move.

1. **The oracle and the inventory.** `tools/rendercompare` renders a
   document both ways (polout `-PDF`; the reference's PostScript)
   with `gs` and reports, page by page, how many pixels differ, with
   a difference image to look at. The inventory: the PostScript of
   the corpus and of the User's Guide's chapters on `@Diag`,
   `@Graph`, `@Fig`, `@Pie`, `@Tab`, equations and maths, as the
   reference writes it, run through a list of operators, so that the
   interpreter's set is the one Lout uses, not a guess.

   Done 2026-12-04 (poc 0.17.0). `tools/rendercompare REFDIR BINDIR
   OUTDIR DIR ARGS...` runs both in copies of DIR, renders both at
   the page size of the PostScript's `%%BoundingBox` (else gs takes
   Letter, and every page differs by its shift), blurs both by a
   pixel, and counts a page as differing when more than `LIMIT` (30)
   pixels differ by more than `FUZZ` (25%). The blur is needed:
   PDF's positions are rounded otherwise than PostScript's, so that
   whole glyphs and rules land a pixel over (slides 8, 19, 21, 29, 30
   and 34, which counted 0.4 to 17 blurred and 4 to 232 unblurred).
   On the slides (`-r2 all`) exactly the four drawings differ, by 810
   to 1,219 pixels: 36 (an ellipse, `@Graphic`), 38 (`@Diag`'s
   nodes), 40 and 42 (`@Graph`). The design, expert and user manuals
   can't be compared page for page yet: under `-PDF` the packages'
   `@BackEnd @Case` take their PDF branches, which leave drawings out
   and break pages otherwise (the design paper is 36 pages in PDF, 40
   in PostScript, and lout's own `-PDF` makes the same 36 pages with
   the same text), so they wait for decision 22's switch (step 4).

   The inventory: the tokens of the reference's PostScript of the
   four manuals (`-r2`/`-r3`/`-r5 all`; the User's Guide has every
   package's chapter, and the `.lpg` files and z49's prologue are in
   it, copied into the output) that are names in gs's systemdict,
   written as literals or not (a first count that left out every name
   written once as a literal lost `itransform`, which diagf writes as
   `/itransform cvx`). 149, leaving out `max` and `min` (bsf's and
   graphf's own procedures) and `copyright` (a glyph's name): the
   syntax `[` `]` `<<` `>>`; the names `$error`, `errordict`,
   `userdict`, `null`, `true` and `false`; and the operators

   `abs` `add` `aload` `and` `arc` `arcn` `array` `atan` `begin`
   `bind` `ceiling` `charpath` `cleartomark` `clip` `closepath`
   `concat` `concatmatrix` `copy` `cos` `count` `countdictstack`
   `counttomark` `currentcolor` `currentcolorspace` `currentdict`
   `currentfont` `currentlinewidth` `currentmatrix` `currentpoint`
   `currentrgbcolor` `curveto` `cvi` `cvlit` `cvn` `cvr` `cvs` `cvx`
   `def` `definefont` `dict` `dictstack` `div` `dup` `end` `eq`
   `exch` `exec` `exit` `exp` `fill` `findfont` `flattenpath`
   `floor` `for` `forall` `ge` `get` `getinterval` `grestore`
   `gsave` `gt` `handleerror` `idiv` `if` `ifelse` `index`
   `initgraphics` `itransform` `known` `languagelevel` `le` `length`
   `lineto` `ln` `load` `log` `loop` `lt` `makefont` `makepattern`
   `mark` `matrix` `mod` `moveto` `mul` `ne` `neg` `newpath` `not`
   `or` `pathbbox` `pathforall` `pdfmark` `pop` `put` `putinterval`
   `rand` `repeat` `restore` `rlineto` `rmoveto` `roll` `rotate`
   `round` `save` `scale` `scalefont` `search` `setcolor`
   `setcolorspace` `setdash` `setfont` `setgray` `sethsbcolor`
   `setlinecap` `setlinejoin` `setlinewidth` `setmatrix`
   `setmiterlimit` `setoverprint` `setrgbcolor` `setstrokeadjust`
   `show` `showpage` `sin` `sqrt` `stop` `stopped` `store` `string`
   `stringwidth` `stroke` `sub` `transform` `translate` `truncate`
   `type` `where` `xcheck`.

   The six `.lpg` files alone use 118 of them. `handleerror` and
   `showpage` are in the error handler that diagf, figf, graphf and
   pief put in `errordict`, and `pdfmark` is used only under
   `/pdfmark where`. It is a static count: some come from the EPS
   files the User's Guide includes (step 5), and a name made at run
   time (`cvn`, `cvx`, `exec`) is not seen; step 2's unit tests,
   which run each `.lpg` file, show any such.
2. **The interpreter.** A new module, `LoutPS`: objects (integer,
   real, boolean, name, string, array, procedure, dictionary, mark,
   null, font, and the operators themselves), the operand,
   dictionary and execution stacks, the scanner, the operators of
   the inventory but those that paint, and errors as PostScript's
   (`stopped`, `errordict`, which the prologues use), with a limit on
   steps so that a looping text ends with a warning. 14.1.5's
   evaluator (`LoutPDFTexture`) becomes a client of it. Unit tests:
   the operators, and each `.lpg` file and z49's prologue run
   without error.

   Done 2026-12-04 (poc 0.17.0), but for `LoutPDFTexture`, whose
   conversion moves to step 3: a texture's PaintProc paints, and so
   needs the PDF device that step 3 writes. `LoutPS` (about 3,500
   lines) has the objects, the three stacks, the scanner (with `__`
   expressions handed to a hook, as `LoutPDFTexture`'s were), the
   inventory's operators, and the graphics state and path, kept but
   painted through an abstract `Device` (`Paint`, `Show`,
   `MakePattern`, `FindFont`, `Width`, `GSave`, `GRestore`), which
   step 3 implements for PDF. Errors are PostScript's: an operator's
   error pushes the command and runs `errordict`'s procedure, whose
   default (`.errorhandler`) records `$error`'s `errorname` and
   `command` and unwinds to the nearest `stopped`, as gs does; a run
   that nothing catches ends with "error in OP", and one that passes
   `maxSteps` (50,000,000) or 300 nested procedures ends aborted.
   Integers are PostScript's 32 bits, overflowing to reals as the
   PLRM says: gs 10.06.0's are 64 bits (`2147483647 1 add` gives
   2147483648 as an integer there), which no Lout text needs, and
   arithmetic is done in `HUGEINT` so that i386 gives the same.
   z49's prologue is now `LoutPostScript.StartUp`, which the
   PostScript back end writes as before (177 of 177 cases unchanged)
   and the interpreter runs. `test/LoutPSTest` has 99 checks, each
   result gs 10.06.0's (but for how reals print, the messages, and
   integers past 32 bits): arithmetic, relations, the stack, control
   and errors, dictionaries, strings, matrices, paths, colours,
   fonts and the step limit; then StartUp's text and the six `.lpg`
   files (bsf, diagf, figf, graphf, pief, tabf) run, each ending ok
   with an empty stack.
3. **Painting into PDF.** The graphics state (the matrix, the path,
   colour, line width, cap, join, dash, clip, font) kept by the
   interpreter; `gsave`/`grestore` as `q`/`Q`; paths written in
   default user space, or under a `cm`, as PDF path operators;
   `stroke`, `fill`, `eofill` and `clip`; colours through the
   colour spaces 14.1 set up, with textures (`LoutSetTexture`) as
   14.1.5's patterns. `show` writes text with the PDF font
   resources (14.1.3), and `stringwidth` uses polout's metrics.
   `showpage`, `initgraphics` and the like are ignored or refused
   with a warning. 14.1.5's evaluator (`LoutPDFTexture`) becomes a
   client of the interpreter. Unit tests: content streams of small
   programs.

   Done 2026-12-04 (poc 0.17.0). `LoutPDFDevice` is the PDF device:
   its space is the stream's, mapped from LoutPS's device space by
   the inverse of a base matrix (for a page, `W.ctm` where the
   graphic starts). It remembers what the stream has been told at
   each level of `q` (colour, line width, cap, join, miter limit,
   dash) and writes an operator only when it changes; `gsave` writes
   `q` only when something is painted inside it, and `grestore` `Q`
   only after a `q` was written. A path is written in the stream's
   space; a stroke too when the matrix scales evenly (the width
   scaled with it), and otherwise under `q <matrix> cm … S Q`, so a
   line is as wide as PostScript draws it. Text is `BT … Tj ET` in
   the font `LoutPDFWriter.FontByName` gives, at 1 with the size in
   `Tm`, and `Width` and `charpath`'s box come from polout's
   metrics (`LoutFonts.InkBox`). A clip of text is `7 Tr`. A pattern
   is painted by running its PaintProc in a device of its own,
   whose stream becomes a `W.Pattern`; its matrix, from pattern
   space to the space it is painted in, is fixed when it is first
   painted. `LoutPDFTexture` is gone: a texture (`Dev.Texture`)
   runs coltex's command in the interpreter and takes the pattern
   it sets, solid if none, bad (warning 50.9, as before) if it fails
   or sets a colour, as `"1 setgray"` does. In lout's PostScript such
   a colour lasts until Lout's next colour, here white to the page's
   end; polout keeps Lout's colour. A string texture whose font has
   metrics, which 14.1.5 refused, is now drawn. `pdf-textures`
   renders the same as before, pixel for pixel at 100 dpi in gs;
   both texture cases were made again with `make polcase` for the
   new stream's spacing. Not reproduced: PostScript's `save` and
   `restore` of VM around each page, which no package's graphic
   depends on, and a clip of text, which intersects with the clip
   as a path's does. `setcolorspace` takes an array as the
   underlying space (`[/Pattern [/DeviceRGB]]`, as `LoutSetCCSP`
   makes it). `test/LoutPDFDeviceTest` has 16 streams, each checked
   by hand: fills, a curve, colours written once, strokes scaled
   evenly and not, a dash, `q` written lazily, a clip, a clip of no
   path (step 4), CMYK, and
   textures solid, bad and patterned; it found `Rg` written for
   `RG`. LoutPSTest has 100 checks. 177 of 177 cases pass.
4. **`@Graphic` and the packages.** The PDF back end runs z49's
   prologue and each `@SysPrependGraphic` file once per document,
   and each `@Graphic`'s text with `xsize`, `ysize`, `xmark`,
   `ymark` and the units set as `LoutGraphic` sets them; at `//`
   the object is printed in the interpreter's current matrix (`q`,
   `cm`, the object, `Q`). `@Case` on `@BackEnd` takes `PostScript`
   (decision 22). Cases, rendered beside the reference's PostScript:
   bsf's rules, boxes (now with textures) and margin notes; `@Diag`
   (shapes, links, arrows, labels, trees); `@Graph` (axes, data,
   ticks, keys); `@Fig`; `@Pie`; `@Tab`'s rules; equations and
   maths; a `@Graphic` of the user's own. The manuals' PDF then
   renders as their PostScript does.

   Begun 2026-12-04 (poc 0.17.0). What is done:
   - **Decision 22**: `LoutParser.OptimizeCase` looks first for a
     `PostScript` choice when the back end is PDF, then for the back
     end's own name or `else`, so data/ is unchanged and its PDF
     branches give way where there is a PostScript one; a branch
     `PDF` with no `PostScript` beside it is still taken.
   - **The session.** One PostScript state lasts a page
     (`Dev.BeginPage`, `Dev.EndPage`): Lout's own work and the
     graphics share it, as the C's PostScript shares the printer's.
     Every `q` and `Q` of the page goes through the device's levels
     (its `OpenQ` and `CloseQ` are `W.Push` and `W.Pop`), so Lout's
     `SaveGraphicState` is the interpreter's `gsave`, written at
     once, and `RestoreGraphicState` its `grestore`, after which the
     interpreter's matrix and the writer's are brought together
     (`Settle`, a `cm` of the one over the other). Lout's translates,
     rotations, scales and mirrors are told to the interpreter as the
     matrix they made; its colours, textures and fonts as the
     PostScript back end writes them (`ColourCommand`,
     `TextureCommand`, `size /Name LoutFont`). The operand and
     dictionary stacks last the page, so graphf's PRE leaves the
     `save` that its POST's `restore` takes. `__xsize` and the rest
     are defined by running `DefineGraphicNames`'s PostScript.
   - **The `__` rule.** A `@Graphic` whose text holds `__` is lout's
     PDF graphic language, whose keywords mean nothing in
     PostScript: it is written into the page as the C writes it.
     Everything else is run, and what can't be drawn gets new
     warning 50.10, once for each `@Graphic`.
   - **Forget.** After Lout's own writes the device can't know what
     the stream's colour and line state are, so it forgets them at
     each graphic and writes them again before it paints: a few bytes
     more, never a wrong colour.
   - **The cases**: the 17 PDF cases were looked at line by line and
     made again with `make polcase` (`pdf-div-zero` now `differs`):
     the page background is the PostScript form's `fill` and
     `stroke` (lout wrote its PDF branch, filling under a stray `S`),
     and `@MargSet`'s and `@DoBackground`'s "UNIMPLEMENTED" comments
     are gone. `pdf-textures-bad`'s string texture in Helvetica now
     draws, since the session knows the font. `pdf-degrees` and
     `pdf-runs-backend` have new inputs (upstream bugs 58 and 66).
     Upstream bug 80 was found in `pdf-baselinemark`'s expected
     output. 177 of 177 cases pass.
   - **Rendered** (`tools/rendercompare`): the slides (`-r2 all`) and
     the design paper (`-r3 all`) match the reference's PostScript on
     every page, the slides' page 42 `@Graph` labels included, with
     the same warnings. The expert's guide (`-r3`) differs on pages
     57 (50 pixels) and 64 (62), not by graphics: 64 was upstream bug
     82 and 57 `@Outline`, both found and fixed in step 6. `pdf-compressed`'s one
     page differs only where its `__` graphics are, which the
     reference's PostScript can't run.

   - **A clip of no path.** `newpath clip` is a clip to nothing in
     PostScript, hiding what follows; diagf's labels write it for a
     label not shown. LoutPS ignored it, so `@Diag` drew arrowheads
     and labels the reference hides; now the device writes
     `0 0 0 0 re W n`.
   - **New cases**, each rendered beside the reference's PostScript
     and the same, with the same messages, then made with
     `make polcase`: `pdf-graphic-bsf` (boxes with paint, texture,
     linewidth and margin, rules, underlines, colours in RGB and
     CMYK, a rotated box), `pdf-graphic-diag` (shapes, links,
     curves, labels, a `@Tree` in a `@Diag`, outline styles),
     `pdf-graphic-graph` (two graphs, with data, keys and `xlog`),
     `pdf-graphic-fig`, `pdf-graphic-pie` (detached slices, label
     radius, textures, fingers), `pdf-graphic-tab` (tbl's and tab's
     rules), `pdf-graphic-eq` (six equations), `pdf-graphic-user` (a
     `@Graphic` of the user's own, with a clip and `show`) and
     `pdf-graphic-loop` (`{ } loop` and an unknown name, each
     warning 50.10; never rendered, since gs would not stop). 186 of
     186 cases pass, 2026-12-04.

   To do: the User's Guide.
5. **EPS in PDF** (decision 23). The interpreter runs the EPS file
   between `%%BeginDocument` and its end as PostScript's
   `PrintGraphicInclude` brackets it; when it meets an operator it
   lacks (images, Level 2 resources), the file goes to `gs
   -sDEVICE=pdfwrite -dEPSCrop` through `LoutFilter`'s processes,
   and the one page of the result is read (a small reader: the
   cross-reference table or a scan for objects, the page's content
   and resources, inflating through `LoutDeflate`) and written as a
   form XObject. Without `gs`, or when it fails, 50.4 as now, with
   the reason. Cases: a vector EPS, an EPS with an image (through
   `gs`, skipped where `gs` is missing), a broken EPS.

   Done 2026-12-04 (poc 0.17.0, gs 10.06.0).
   - **The run** (`LoutPDFDevice.EPS`). The file's text, bracketed
     by `LoutStartEPSF` and `LoutEPSFCleanUp` as the PostScript back
     end brackets it, is run twice in the page's session:
     - first on a trial device, which paints nothing, so that a file
       that fails halfway leaves nothing on the page;
     - then, only if the trial ran and drew all of it, for real.
   - **The VM journal.** `LoutEPSFCleanUp`'s `restore` must undo what
     the file did to the dictionaries; LoutPS's `save` had kept only
     the graphics state. Now each dictionary records the save level
     it was made at, and a change to an older one is journaled. So
     `restore` undoes the file's `def`s in `userdict` and elsewhere,
     and so does `PS.Mark`/`PS.Release` around each of the two runs.
     The stacks are cut back to their depth before the run.
   - **gs** (`LoutPDFForm`). When the interpreter fails, as on
     `image`, `colorimage`, `imagemask`, `currentfile` or a filter,
     none of which LoutPS has, the file goes to:

         gs -q -dSAFER -dBATCH -dNOPAUSE -sDEVICE=pdfwrite -dEPSCrop
           -dCompatibilityLevel=1.4 -dAutoRotatePages=/None

     It is run through `UnixProcesses`, with no shell, all its
     streams on /dev/null. Under `-z` it also gets the flags that
     turn its compression off. It writes `lout.gs.pdf` beside the
     document, which is read and removed.
     - Level 1.4 keeps gs from writing object or cross-reference
       streams, so a small reader suffices. It reads the classic
       xref table and trailer, the first page's MediaBox, Resources,
       Group and one content stream, with the stream's own Filter.
     - Every object the page reaches is copied byte for byte, its
       references renumbered, and the page becomes a form XObject
       (`LoutPDFWriter.DrawForm`). It is written once, however often
       the file is drawn, as an image is.
     - With `-dEPSCrop`, gs takes `%%HiResBoundingBox` when there is
       one: the page's origin is that box's corner, and the content
       is clipped to it. So the form is placed at the HiRes corner in
       the EPS's space, else at the `%%BoundingBox` corner. A stroke
       that runs past the HiRes box is cut where lout's PostScript
       draws it whole: the box says it is the drawing's extent.
     - A file that runs too long (`PS.aborted`) does not go to gs,
       and under `-S` (safe execution) none is run.
   - **Warning 50.4** now ends with its reasons, in parentheses: the
     interpreter's ("undefined in image"), then "no gs to run", "-S
     runs no gs", "gs failed" or "gs wrote no PDF".
   - **Checked.** At 72 dpi and placed exactly: su_crest.eps (vector,
     run by LoutPS, the same but for anti-aliasing), and an image EPS
     with a HiRes box (through gs, the same but for the frame the
     HiRes box cuts). Also checked: a compressed `.eps.gz`; a broken
     file with gs, without gs on PATH, and under `-S`; and that
     every PDF passes `qpdf --check`.
   - **Cases**: `pdf-eps-interp`, `pdf-eps-gs` and `pdf-eps-bad`, the
     last two marked with a `gs` file. A case holding a `gs` file
     names the gs version that made it, and `tools/runcases` skips
     it unless `gs --version` is that version. `pdf-images`'s file
     of neither kind is an EPS file, and is now drawn. Upstream bug
     81 was found here (`incgraphic-too-wide`). 190 of 190 cases
     pass, 2026-12-04.
6. **The end**: the corpus compared as before and by rendering;
   differences.md, README and AGENTS; `make valgrind`; the BSD
   hosts.
   - **Upstream bug 82**, found by rendering the User's Guide (page
     254 drew a few points low): lout's PDF leaves out a scale within
     1% of 1 and writes scale and rotation factors as `%.2f`. polout
     writes every scale, with four decimals, as PostScript does
     (`pdf-scale`); eleven PDF cases were made again, differing only
     in their `cm` lines, lengths and offsets.
   - **`@Outline`**, found by rendering the expert's guide (page 57):
     the C's PDF ignores it. As PostScript's `outline` shows the word
     in white and strokes its charpath, polout writes the word in
     render mode 2 with a white fill, `q 1 g 2 Tr ... Q`
     (`pdf-outline`, the same as the reference's PostScript when
     rendered). The expert's guide (`-r5 all`) now matches on every
     page, 2026-12-04.
   - **A page's dictionaries restored**, found by rendering the User's
     Guide's graph chapter (graph symbols in tables drawn far too
     large or as dots): lout's PostScript brackets each page with
     `/pgsave save def` and `pgsave restore`, which the session did
     not, so that what one page defined in a dictionary outlived it.
     The guide leaves `lgraphdict` on the dictionary stack, and a
     `@Graph`'s objects define LoutGraphic's names in it; a graph
     symbol's `lgraphdict begin xmark ...` on a later page then found
     those. `LoutPDFDevice.BeginPage` now saves the dictionaries
     (`LoutPS.Mark`) and `EndPage` restores them; the prepend files
     are run before the first page, as the prologue is, so that they
     outlast it (`pdf-page-restore`, which the session without the
     restore draws wrong on its second page). 193 of 193 cases pass.
   - **The corpus**, 2026-12-04 (poc 0.17.0, gs 10.06.0). Rendered
     (`tools/rendercompare`) beside the reference's PostScript: the
     slides (`-r2 all`), the design paper (`-r3 all`) and the
     expert's guide (`-r5 all`) the same on every page; the User's
     Guide (`-r5 all`) the same but on pages 175 and 176 (167 and
     168 printed), where textures' patterns fall at another phase,
     as gs snaps PostScript's patterns to the device (14.1.5), and
     182 (174 printed), where both write the same 6.0938 scale and
     text positions and gs draws the scaled glyphs' edges a pixel
     apart; by eye the pages are the same. Their messages are the
     reference's but for the programs' names. `make compare`: the
     PostScript and plain text as before (the User's Guide's time,
     and upstream bugs 56 and 57), the PDF now differing from lout's
     throughout, as this phase means it to.
   - **i386's x87**, found on NetBSD i386 and OpenBSD i386, where ten cases
     that run PostScript failed by a thousandth here and there (`0
     1651 m` for `0 1651.001 m`). LoutPS rounded each matrix and
     point to a float only at the end of its expression, and the x87
     keeps the partial results, and a local variable's value, with
     more precision. Each operation of the interpreter's matrices,
     points, arcs, curves and colours is now rounded by itself
     (`LoutPS.FAdd`, `FSub`, `FMul`, `FDiv`), as SSE's float
     arithmetic and the C's round it; `Invert`, in double, rounds
     each operation to a double (`LoutLibc.Double`); and
     `LoutPDFWriter`'s ctm, pattern matrices and boxes do the same
     (`Affine`). No expected output changed on Fedora.
   - **`make valgrind`**: 193 of 193 cases, 249 logs, none failed,
     2026-12-04, before and after the x87 change. The renders were
     made again after it, with the same results.
   - **The BSD hosts**, 2026-12-04 (poc 0.17.0): the six BSD hosts pass 187 of 187 cases, with 6
     skipped: the 3 that collate as glibc does, `pdf-compressed`
     (zlib-ng's bytes), and `pdf-eps-bad` and `pdf-eps-gs`, which
     need gs 10.06.0 (the hosts have 10.07.1 or 10.08.0).


### Phase 14.3: OpenType and TrueType fonts [done 2026-12-04]

Chosen by the user 2026-12-04, with decisions 24 to 27. A font whose
`@Metrics` file ends in `.otf` or `.ttf` is read from that file: its
glyphs are reached by the names the `@Mapping` file gives each code,
its widths, bounding boxes, kerning and ligatures are taken as an AFM
file's would be, and PDF and PostScript embed a subset of it. Lout
reads no such font, so nothing here can match the reference
directly. The oracle is an AFM file that fontforge writes from the
same font: the reference with that AFM file and polout with the font
itself should lay out the same document the same, so that their
pages' PostScript is the same but for the font's definition, and
their renderings are the same once ghostscript is given the font.
Where fontforge reads more than polout does (its AFM file has every
ligature of every `GSUB` lookup, Arabic's among them, where polout
takes `liga`'s), or rounds otherwise, the AFM file is trimmed to
polout's rule, which is written down here. Messages are 37.71 on.
The new modules import nothing of Lout's (decision 27): they are
given a font file's bytes and do no input or output of their own.

1. **Test fonts and the oracle.** Small fonts committed under
   `test/fonts`, made by a fontforge script (`tools/mktestfonts`)
   from free fonts on Fedora, renamed as their licences ask and with
   the licences beside them: a TrueType font (from DejaVu Sans) and a
   CFF OpenType font (from Linux Libertine), each with the ASCII
   letters, `fi` and `fl` as `liga` ligatures, kerning pairs (in
   `kern`, in `GPOS` pair adjustment of both formats), a composite
   glyph (TrueType) and an accented one built by `seac`'s `endchar`
   (CFF), so the BSD hosts, which may have no such fonts, can run
   every case. `tools/mkafm` writes fontforge's AFM file for a font,
   trimmed as above, and an `@FontDef` naming it, for the reference.

   Done 2026-12-04 (fontforge 20251009). `tools/mktestfonts DIR`
   (with `mktestfonts.py`) writes `PoloutTestSans.ttf` (DejaVu Sans:
   `GPOS` and `kern`, `post` format 2, 227 glyphs),
   `PoloutTestSansK.ttf` (the same with `kern` alone and `post`
   format 3, so its names are found through `cmap`) and
   `PoloutTestSerif.otf` (Linux Libertine: CFF, 237 glyphs, its
   ligatures named `f_i` and `f_l`), each keeping the glyphs that
   `LtLatin1.LCM` names, their `liga` ligatures and the components
   of each, with four single pairs (format 1) added beside the class
   kerning (format 2) on pairs the classes leave alone. They are in
   `test/fonts` with the licences and a README; with
   `SOURCE_DATE_EPOCH` fixed, two runs write the same bytes.
   `tools/mkafm FONT AFM [LCM [RENAMED]]` writes the AFM file
   trimmed to polout's rules: only `liga` and `kern`, for script
   `latn` if the table has it, else `DFLT`, and its default language;
   a glyph found by the Unicode of an LCM name the font lacks
   (`f_i` for `fi`) given that name, since the reference finds glyphs
   only by name; ligatures whose glyphs lack codes dropped, which
   polout drops without the reference's warning 37.1. `RENAMED` is
   the font written with those names, so that ghostscript, which
   also finds glyphs by name, draws the reference's PostScript right.
   The `@FontDef` is written by hand. Checked: the reference sets a
   paragraph in each font through these AFM files, with the `fi` and
   `fl` ligatures, and gs (`-sFONTPATH`) draws it right.
2. **The font file reader** (`OpenType`, liftable). The table
   directory of a TrueType or OpenType file (and the first font of a
   collection, `ttcf`, refused for now with a message), and its
   tables `head`, `hhea`, `maxp`, `OS/2`, `post` (glyph names, format
   2), `name` (the PostScript name), `cmap` (formats 4 and 12, for
   the Unicode of a name that the font does not give), `hmtx`,
   `loca` and `glyf` (each glyph's box and a composite's
   components), `kern` (format 0), `GPOS` (lookup type 2, pair
   adjustment formats 1 and 2, through type 9 extensions) and `GSUB`
   (type 4 ligatures, through type 7 extensions), for the `kern` and
   `liga` features of script `DFLT` or `latn` with the default
   language. Every offset and length is checked against the file:
   a bad font is refused with a message, never a halt. Glyph names
   not in the font's `post` are found through their Unicode
   (`uniXXXX`, `uXXXXX`, and the Adobe Glyph List's names that the
   LCM files use, in a table `tools/mkglyphlist` writes from the
   `data/maps` files' names). Unit tests on the test fonts, against
   what fontforge says of them.

   polout's rules, so that its metrics are those of `tools/mkafm`'s
   AFM files (fontforge's rounding checked on the test fonts,
   fontforge 20251009, 2026-12-04: every width, box and pair):
   - A value v in font units is v × 1000 / `unitsPerEm` in
     thousandths. Widths (`WX`) are truncated; boxes (`B`) are
     rounded outward, the lower left down and the upper right up;
     kern values (`KPX`) are truncated toward zero. (Rounding to
     the nearest, or flooring kern values, missed pairs of
     `PoloutTestSansK`, whose 1316 pairs truncation matched.)
   - The script is `latn` if the table (`GSUB` or `GPOS`) has it,
     else `DFLT`, and its default language's features are taken.
   - A pair's kern is the sum, over the `kern` feature's lookups in
     `LookupList` order, of value1's `XAdvance` in the first subtable
     of each lookup that covers the pair. The `kern` table (format
     0) is read only when `GPOS` has no `kern` feature.
   - A `liga` ligature of components c1 … cn into g is Lout's
     sequence c1 … cn g, entered in lookup, subtable and ligature
     set order, and only when all its glyphs have codes.
   - A glyph is found by name in `post` (format 2) or the CFF
     charset; else the name's Unicode (`uniXXXX`, `uXXXXX`, or the
     glyph list's) is looked up in `cmap` (format 12, else 4).
   - A box is the curves' own, not the points' that `glyf`'s header
     gives (fontforge's: the header's top of `u`, 561, is a control
     point's; the curve's is 547), and a contour of one point, which
     draws nothing, is left out of it.

   Done 2026-12-04 (poc 0.17.0, fontforge 20251009). `OpenType`
   reads all of the above but CFF, and `OpenTypeAgl`, which
   `tools/mkglyphlist` writes from texlive's copy of the Adobe Glyph
   List and `data/maps`, gives the Unicode of 594 of the maps' 782
   names (the rest are `Ding.LCM`'s `a1` to `a204`, and
   `quotesinglebase` of `LtLatin2.LCM` and `LtLatin3.LCM`, the
   list's `quotesinglbase` misspelt). `test/OpenTypeTest` writes, for
   each TrueType test font, what an AFM file gives of the glyphs
   `LtLatin1.LCM` names: the same widths, boxes and ligatures as
   `tools/mkafm`'s AFM files, and the same kern pairs (1320 and
   1316); it also checks names, `NameUnicode`, and fonts that are not
   fonts or are spoilt a byte at a time, which are refused or read,
   never a halt. Checked on Fedora against fontforge's own reading of
   whole fonts (DejaVu Sans, Noto, Adwaita Mono, Caladea and others,
   12 in all, up to 8781 glyphs): every name, advance and box the
   same, boxes within 0.01 of a unit.
3. **CFF** (`OpenTypeCff`, liftable). The `CFF ` table's INDEXes and
   DICTs, its charset (the glyphs' names) and its Type 2 charstrings,
   run (subroutines, flex and hints included, `seac`'s `endchar`)
   to give each glyph's bounding box, as an AFM file's `B` has it,
   and the glyphs and subroutines each glyph uses. Unit tests against
   fontforge's boxes.

   Done 2026-12-04 (poc 0.17.0, fontforge 20251009). `OpenTypeCff`
   reads a version 1 `CFF ` table of one font, name-keyed or
   CID-keyed (`FDArray`, `FDSelect` formats 0 and 3), with charsets
   of formats 0 to 2 and the predefined ISOAdobe one; it refuses
   CFF2 and a table of several fonts with a message. It runs every
   Type 2 operator: the path operators, the four flexes, hints and
   their masks, local and global subroutines (to a depth of 10),
   `seac`'s `endchar` (base and accent through StandardEncoding and
   the charset), and the arithmetic and storage operators, `random`
   giving 0.5. A box is the curves' own, their extrema found; a
   moveto that draws nothing adds no point. A charstring that
   overflows the stack, calls a subroutine that is not there,
   recurses too deep or uses a reserved operator makes `Box` FALSE,
   never a halt. `OpenType` uses it for a CFF font's boxes and,
   unless it is CID-keyed, its glyph names, which take precedence
   over `post`'s; it refuses a font whose `CFF ` and `maxp` disagree
   on the number of glyphs. `tools/mkcfftest DIR` writes two bare CFF
   tables, `test/fonts/PoloutTestCharstrings.cff` (a glyph for each
   group of operators, and five that must fail) and
   `PoloutTestCid.cff` (two font DICTs); `test/OpenTypeTest` prints
   each glyph's name, box and `seac` components, the subroutines
   marked used, and the tables spoilt a byte at a time, which are
   refused or read, never a halt (also under valgrind). Its boxes are
   fontforge's but H's, where fontforge's `roll` leaves the stack as
   it was, operands and all (its points show `1 2 3` still there),
   against the Type 2 specification, which pops N and J; polout
   gives the box worked out by hand. `PoloutTestSerif.otf`'s 215
   glyphs that `LtLatin1.LCM` names have `tools/mkafm`'s widths and
   boxes.

   Checked on Fedora against fontforge's reading of whole fonts, the
   40 CFF OpenType fonts installed (STIX Two, TeX Gyre, Libertine,
   Quivira and others):
   - polout's box for each glyph starts where `hmtx`'s left side
     bearing says it does, in all of them (about 49,000 glyphs) but
     `texgyreadventor-bolditalic`'s `.notdef`, whose `hmtx` says 0
     and whose outline, by both polout and fontforge, starts at 50;
   - 10 of 12 fonts compared box for box are fontforge's exactly;
     STIX Two Text Bold Italic differs in 2215 glyphs, which
     fontforge shifts in x: its glyph `A` starts at 116 where its
     charstring (through a local and a global subroutine, the
     latter leaving 5 values for `hstem`) and `hmtx` say −54;
   - Quivira's charset names two glyphs `Ie` (972 and 1265) and
     repeats `.notdef`; fontforge renames the later ones, and polout
     finds the first.
4. **The font in Lout** (`LoutFonts`). `FontRead` reads an `.otf` or
   `.ttf` `@Metrics` file into a new extension of `Font`, whose
   tables are an AFM font's: each code of the `@Mapping` file is
   matched to a glyph by name, its metrics are the glyph's advance
   and box in thousandths of an em, its kern pairs those of the
   font's glyphs that have codes, its ligatures those of `liga`
   whose glyphs all have codes; the descriptor comes from `head`,
   `OS/2`, `post` and `hhea`, and 37.31's check of `FontName`
   against `@Name` from `name`. `@ExtraMetrics` is refused with such
   a font. The back ends are told which codes of each face are
   shown, for the subsets. Cases in PostScript (`-s`, the font
   named, not yet embedded) and plain text, whose pages are compared
   with the reference's using `tools/mkafm`'s AFM files: the same,
   but for the fonts' names.

   Done 2026-12-04 (poc 0.17.0, fontforge 20251009). The font is an
   `AfmFont` whose tables `ReadOpenType` fills, not a new extension:
   once read, an AFM font and a font file's are used alike, and only
   the back ends need more, the font's bytes and the glyph of each
   code (`OpenFont`, the field `open`, NIL for an AFM font). The rules:
   - code c gets the glyph its `@Mapping` name finds (CFF charset,
     then `post`, then the name's Unicode through `cmap`) only if c
     is the first code with that name (until decision 46, 2026-12-09,
     also only if no earlier code had that glyph, as an AFM file has
     one `C` line for each glyph);
     `LtLatin1.LCM`'s second `acute`, `cedilla`, `dieresis`, `hyphen`,
     `macron` and `space` are so not in the font, as with fontforge's
     AFM file (the reference warns the same);
   - `WX` is the advance in thousandths, truncated; the box is the
     glyph's (`glyf`'s, or the curves' own for CFF) rounded out;
     kern pairs are `GPOS`'s `kern` feature (script `latn`, else
     `DFLT`, its default language), summed over its lookups, else
     the `kern` table, truncated, entered as `ReadKernPairs` enters
     an AFM file's, first characters' pairs together;
   - the header, which fontforge's AFM file gets wrong in places:
     `UnderlinePosition` is `post`'s, which is the top of the line,
     less half the thickness, and both are scaled to thousandths and
     rounded (fontforge leaves them in font units, for DejaVu −85 and
     90 where they are −42 and 44); `XHeight` and `CapHeight` are
     `OS/2`'s, else the tops of `x` and `H`, else 500 and the ascent
     (fontforge guesses them from the glyphs: 440 for Libertine,
     whose `OS/2` says 429); `FontBBox` is `head`'s, rounded out
     (fontforge's is the glyphs', 1241 against 1240); `Ascender` and
     `Descender` are `hhea`'s. `tools/mkafm` now writes these lines
     so.
   Messages: 37.71 (fatal, a font file that cannot be read, with
   OpenType's reason), 37.72 (a glyph whose charstring cannot be run,
   warned once a font, with no ink), 37.73 (fatal, too many
   ligatures, the AFM path's 37.2 for a font file; gone with
   decision 46) and 37.74 (fatal,
   `@ExtraMetrics` with a font file); 37.31 compares `name`'s
   PostScript name with `@Name`. A font file is found on the font
   path as an AFM file is (`-F`).

   `tools/runcase` takes a case's optional `fonts` file, which names
   files of `test/fonts` to copy in, so cases share the fonts.
   `tools/otfref REFBINDIR CASE` runs such a case with the reference,
   each font replaced by `tools/mkafm`'s AFM file, and compares the
   output with the case's, whole, else from the first page.
   `tools/mkbadfont` spoils one glyph's charstring
   (`test/fonts/PoloutTestSerifBad.otf`, glyph `A`). 6 new cases,
   199 in all, made with `make polcase`: `otf-latin1` (PostScript
   `-s`) and `otf-latin1-plain` (`-p -s`), the three test fonts with
   every Latin-1 character, kern pairs, `fi` to `ffl` ligatures,
   underlining and a narrow adjusted, hyphenated column; and
   `otf-name-differs` (37.31), `otf-bad-glyph` (37.72),
   `otf-bad-file` (37.71) and `otf-extra-metrics` (37.74). otfref
   finds the first three the same as the reference's, in full
   (2026-12-04; the fonts are not yet embedded, so the PostScript
   names them as lout's does). 37.73 had no case: the test fonts
   had too few ligatures to fill the table. Telling the back ends
   which codes are shown is left to item 6 and 7, which need it.
5. **Subsets** (`OpenTypeSubset`, liftable). A TrueType subset keeps
   the glyph ids: the glyphs not used, nor components of one used,
   are emptied in `glyf` and `loca`, and `head`, `hhea`, `hmtx`,
   `maxp`, `cvt `, `fpgm` and `prep` are kept, with the checksums
   made again. A CFF subset keeps them too: the charstrings not used
   become `endchar`, the charset and subroutines are kept, and for
   PDF the font is made CID-keyed (`Adobe-Identity-0`, CID = glyph
   id). The subset tag is six capitals from a hash of the glyphs
   kept, so runs are reproducible. Checked by fontforge, `mutool`
   and ghostscript opening and drawing them.

   Done 2026-12-04, but for the CID conversion, changed so:
   `OpenTypeSubset.Subset` writes the TrueType subset (the tables
   above, `loca` long, `glyf` of the kept glyphs and the components
   of each kept composite, `head`'s checkSumAdjustment made again;
   `cmap`, `name`, `post` and the rest left out, as the back ends name
   glyphs by id), and for CFF calls `OpenTypeCff.Subset`, which knows
   the table: a bare CFF table, its Name INDEX the tagged name, its
   top DICT the font's but for the offsets (written again, as 5-byte
   integers so a two-pass layout is exact) and `UniqueID`, `XUID`
   and `CIDCount` (`CIDCount` written again as the glyph count),
   the strings the font's, the charstrings and subroutines not used
   made `endchar` and `return`, and a kept glyph whose charstring
   cannot be run (37.72) made `endchar` too, the glyph with no ink
   that polout's metrics give it, so that no reader meets the damage
   (item 6: `mutool` warned of the spoilt glyph), the private DICTs the font's with their `Subrs`
   moved after each. A seac's base and accent are kept, and run as
   glyphs, so their subroutines are kept too. **A name-keyed font
   stays name-keyed**, rather than made CID-keyed: seac finds its
   components by Standard Encoding names, and FreeType's seac fails
   in a CID-keyed font. Whether readers take a name-keyed CFF under
   `CIDFontType0` (CID = glyph id, which PDF 1.7, 5.6.3, gives for a
   CFF that is not CID-keyed) is checked in item 6; if not, the
   conversion is added there. A CID-keyed font gets an identity
   charset, so its CIDs are its glyph ids. An optional name for each
   kept glyph renames it in a new charset, for item 7's FontType 2,
   whose glyph names must be the LCM's, but for a seac's components,
   whose names seac needs. The tag is six capitals from an FNV hash
   of the font's PostScript name and the kept glyph ids.
   `test/OpenTypeSubsetTest` subsets the three test fonts and
   mkcfftest's tables (seac, subroutines local and global, renaming,
   CID-keyed), reads each subset again and checks that every glyph
   keeps its id, width, box and name, and that the others are empty;
   fontforge 20251009 opens every subset, with no validation fault
   the font itself lacks (2026-12-04). ghostscript and `mutool` see
   them in item 6 and 7, in the files that hold them.
6. **PDF.** A face from such a font is a `Type0` font, `Identity-H`,
   over a `CIDFontType2` (`FontFile2`, `/CIDToGIDMap /Identity`) or
   `CIDFontType0` (`FontFile3`, `/Subtype /CIDFontType0C`), with
   `/W` from Lout's widths (so readers place glyphs where Lout
   does), a descriptor, and a `ToUnicode` CMap from the glyphs'
   names. Its text is written as two-byte glyph ids, in words and
   in `@Graphic` (`LoutPDFDevice`'s `show`); the font streams are
   written at the end, when the glyphs used are known. The header
   becomes `%PDF-1.3` only in a file that embeds such a font. Cases
   made by polout (`differs`), checked by `qpdf --check`,
   `pdffonts`, `pdftotext` and rendering beside the reference's
   PostScript with the font given to ghostscript.

   Done 2026-12-04 (poc 0.17.0). `LoutPDFWriter` writes the forms
   above. A face's font entry shares one embed for each actual font
   and font file, whose object number is given when a page first
   uses it and whose objects are written after the pages: the
   `Type0` font, the CID font, the descriptor (flags and metrics as
   for a font with metrics), the subset (`OpenTypeSubset.Subset` of
   the glyphs shown, named `TAG+Name`, `@Name` being the name) and
   the `ToUnicode` CMap. The CMap maps each glyph id shown to the
   Unicode of the LCM's name of the first code that shows it, the
   name stripped of a `.suffix` and split at `_` for a ligature
   (`f_f_i` gives three characters), through `OpenType.NameUnicode`,
   in UTF-16 (surrogates above FFFF), 100 to a `bfchar` block. `/W`
   gives each glyph's width in thousandths from the font, as the
   metrics' `WX`. Text is the glyph ids, two bytes each, in the
   literal strings words were written in, escaped as `\ooo` outside
   32 to 126, so a stream holds no 0X. `@Graphic`'s `show`,
   `charpath` and the rest of `LoutPDFDevice` write text in such a
   font the same way, through `LoutPDFWriter.Text`, and a pattern's
   resources name the embed. With compression the font file and
   CMap are deflated. A CFF font makes the catalog's `/Version`
   `/1.3` (14.1's way of raising the version), as `FontFile3` needs.
   **A name-keyed CFF is embedded as it is** under `CIDFontType0`:
   ISO 32000-1, 9.7.4.2, says a CFF without CIDFont operators is
   taken with CID = glyph id, and gs 10.06.0, `mutool` 1.28.2,
   poppler 26.01.0 and `pdfcpu validate -mode strict` all read it so, so
   item 5's conversion to CID-keyed is not needed. New warning
   50.12, "font %s not embedded in PDF (%s)", when the subset cannot
   be made (the font was read, so only a table that reading does not
   check can cause it; no case, as no test font does); the font is
   then named, with no `FontFile`, as for an AFM font.

   4 new cases, 203 in all, made with `make polcase` and checked by
   hand: `otf-pdf` (`otf-latin1`'s document in PDF), `otf-pdf-graphic`
   (`show` and `charpath stroke` in two of the fonts, in
   `@Graphic`), `otf-pdf-bad-glyph` (37.72, `A` drawn as nothing)
   and `otf-pdf-name-differs` (the subset named for `@Name`). Each
   passes `qpdf --check` and `pdfcpu validate -mode strict`, with and
   without `-z`; `pdffonts` shows the fonts embedded, subset and with
   `ToUnicode`; `pdftotext` gives the text, ligatures and accented
   letters included; gs, `mutool draw` and `pdftoppm` render it alike
   (edge pixels apart), with no warning from any. `otf-pdf`'s pages
   at 100 dpi differ from `otf-latin1`'s PostScript, drawn by gs on
   A4 with `tools/mkafm`'s renamed fonts on `-sFONTPATH`, in 0.02 to
   0.06% of their pixels, a few glyphs drawn a pixel apart; with the
   fonts as they are, gs finds `quoteright` and `hyphen` by name and
   misses, so the renamed ones are needed (item 1).
7. **PostScript.** The pages are kept until the end, as only then
   are the glyphs used known, and the fonts are written as resources
   before the first page: TrueType as Type 42 (`sfnts` strings under
   65535 bytes, split at glyph boundaries; `CharStrings` from the
   LCM's names to glyph ids), CFF as a FontType 2 font through
   `StartData`, read from an `ASCII85Decode` filter so the file stays
   text, raising the document's `%%LanguageLevel` to 3. `LoutRecode`
   then re-encodes them as any font. They are listed as supplied
   resources, not needed ones. Cases made by polout (`differs`), and
   renders beside the reference's with the font given to ghostscript.

   Done 2026-12-04 (poc 0.17.0). `LoutPostScript` writes its output
   to a temporary file (`LoutIO.Temp`, C's `tmpfile`), noting where
   the `%%LanguageLevel` line and `%%BeginSetup` are; at the last
   page `LoutPSFonts.Make` gathers each face of an open OpenType or
   TrueType font (`LoutFonts.EachFace`), one font for each `@Name`,
   keeping every glyph a code of a face's mapping gives (not only
   those shown, as `@Graphic` may show any), and makes its subset
   and its resource (`OpenTypePS`, liftable); then the file is
   copied out with the resources after `%%BeginSetup`, and the
   LanguageLevel made 3 if a CFF font is among them. With no such
   font the output is byte for byte as before; a fatal error copies
   it as it is (`LoutDiag.AtFatal`). Pages are unchanged
   (`%%IncludeResource`, `LoutRecode`): only the trailer differs,
   listing the fonts as supplied, not needed (`Fonts.Needed` skips
   them), so `tools/otfref` compares the pages up to `%%Trailer`.
   The Type 42 font is written as fontforge writes one: `FontBBox`
   in ems, `sfnts` strings cut at tables and at glyphs (loca), each
   with a byte 0 more, at most 65532 bytes; `CharStrings` maps each
   LCM name shown to its glyph id. A CFF font is
   `/FontSetInit /ProcSet findresource begin`, then
   `currentfile /ASCII85Decode filter cvx exec` and the ASCII85 of
   `/Name len StartData` and the subset's bytes (no `end`:
   `StartData` ends FontSetInit's dictionary itself, as gs's
   `gs_cff.ps` shows), and the font copied with the first face's
   encoding and with each name the subset does not give its glyph
   added to `CharStrings` as an alias. New warnings 49.24, "font %s
   not embedded in PostScript (%s)", for a CID-keyed CFF font, whose
   glyphs have no names, or a subset that cannot be made, and 49.25
   when no temporary file can be made; the font is then needed, as
   an AFM font. No case shows either: fontforge 20251009 spun
   without end converting the test serif to CID-keyed, and the
   others cannot be caused from a test. Since decision 51
   (2026-12-17) a CID-keyed font is embedded (`otf-cid`, its font
   made by `tools/mkcidfont`), and 49.24 is only for a subset that
   cannot be made.

   Found here: a glyph whose charstring cannot be run (37.72) was
   made a bare `endchar` in the CFF subset, so in PostScript it
   advanced by `defaultWidthX`, not by the hmtx width Lout set the
   line with; `OpenTypeCff.Subset` now takes the widths, and makes
   such a glyph `w - nominalWidthX endchar`. PDF placed it right
   already (`/W`); `otf-pdf-bad-glyph`'s font stream changed.

   1 new case, 204 in all: `otf-graphic` (`otf-pdf-graphic` in
   PostScript); `otf-latin1`, `otf-name-differs` and `otf-bad-glyph`
   made again. Rendered by gs 10.06.0 at 72 dpi on A4 with no
   `FONTPATH`, so drawn from the fonts embedded, Type 42 and
   FontType 2, `otf-latin1`'s three pages, `otf-graphic`'s and
   `otf-bad-glyph`'s are the same, pixel for pixel, as the
   reference's PostScript with `tools/mkafm`'s renamed fonts on
   `-sFONTPATH`; `otf-name-differs`' differ, rightly, where gs
   substitutes Times-Roman for the reference's `PoloutTestSerifX`.
8. **The rest.** A document set in system fonts on Fedora (Libertine,
   DejaVu, TeX Gyre) through the three back ends, rendered; `make
   valgrind`; the BSD hosts; the User's documentation (how to write
   such an `@FontDef`) and `docs/user/differences.md`; AGENTS.md.

   Done 2026-12-04 (poc 0.17.0). A document in system fonts from
   `~/.fonts` (Libertinus Serif, CFF; DejaVu Sans with its faces and
   DejaVu Sans Mono, TrueType; TeX Gyre Pagella, CFF), declared in a
   database of `@FontDef`s, runs through PostScript, PDF and plain
   text; plain text warns only of an `@Graphic` too wide for it. PS
   and PDF each embed its 11 fonts, the PostScript as LanguageLevel
   3; the PDF passes `qpdf --check`, `pdffonts` shows each font
   embedded, subset and with `ToUnicode`, and `pdftotext` gives its
   text. Rendered at 100 dpi by gs, which loaded no system font, so
   drew the embedded ones, its PostScript and PDF differ by 309
   pixels on page 1 and none on page 2. A family mixing an AFM face
   and font files, and an upper-case `.TTF`, were tried too.
   `make valgrind` is clean (262 logs). `docs/user/fonts.md` says how
   to declare such a font and what each back end does with it;
   `docs/user/differences.md` has the PDF and PostScript entries.
   Embedding permissions (`fsType`) are read but not acted on
   (decision 28). 204 cases; passing on Fedora and the six BSD hosts
   (198 of 198 there, the usual 6 skipped).

### Phase 14.4: UTF-8 input through the fonts' mappings [done 2026-12-04]

Chosen by the user 2026-12-04, with decisions 29 to 31. Under `-8`
the input is UTF-8. In Lout a byte of a word is a code in its font's
encoding, which the font's `@Mapping` (LCM) file gives: a Latin-2
document is written in Latin-2 bytes for fonts mapped by
`LtLatin2.LCM`. So a word is kept in UTF-8 until it is set, when it
is sized (`LoutFonts.WordSize`) or made small capitals, and is then
turned into its font's codes, each character into the code whose
glyph name stands for it (by the Adobe Glyph List, `OpenTypeAgl`);
from there on it is an 8-bit word as now. Words that are never set
(file names, tags, keys, link targets, `@Case` values, database
text) stay UTF-8, though Manifest gives them a font too: turning
them when Manifest gives the font, as first written, turned
`@IncludeGraphic`'s file names and cross references' tags into
codes, which the next run's database could not read
(2026-12-04).

The oracle is the reference on the same document in 8-bit: a case's
UTF-8 document, converted by `iconv` to the encoding its fonts'
mappings give (ISO-8859-1 for `LtLatin1.LCM`, ISO-8859-2 for
`LtLatin2.LCM`), is run by the reference, and polout under `-8` must
write the same output, but for plain text (decision 31), which is
the reference's converted back to UTF-8, and for whatever this
section lists as differing. Messages 2.50 on (reading) and 37.80 on
(translating); new code imports pounicode (`Utf8`, `Unicode`),
installed with poc 0.17.0 on Fedora and the six hosts (2026-12-04).

1. **Reading.** `-8` (`LoutCommand`, and the usage message). The
   lexer checks each file's UTF-8 as it reads it (`SrcNext`, whose
   blocks may end inside a sequence); a bad sequence is error 2.50
   at its line and column, and each of its bytes is read as `?`.
   Character classes: a byte of a sequence whose character is a
   Unicode letter (pounicode's `Unicode.IsLetter`) is a letter, so
   that symbol names may hold any letters, as Latin-1 letters may in
   8-bit; the others are others, so a sequence of others is a word
   of its own, joined to its neighbours as any other character is.
   Columns in messages count characters. A quoted string's `\ddd`
   of 128 or more is a code of the word's font (decision 34), and
   the word is raw. `@Verbatim`, `@RawVerbatim`, filter files and
   databases are read the same way. The lexer's cases, under `-8`.
2. **Characters to codes.** `LoutMaps` gives each mapping a table
   from character to code, built from its glyph names through the
   AGL (with `uniXXXX` and `uXXXXX` names); where two codes name one
   character, the lower is taken. A word is turned into its font's
   codes when it is set (`LoutFonts.Turn`, from `WordSize` and
   `MapSmallCaps`, and from `LoutSize.Compress` for the word joined
   to one sized already): a word carries the mapping its codes are
   in (`textMap`: 0 UTF-8, -1 raw codes, else a mapping; copied with
   it), so that a word set again in another mapping's font is turned
   from those codes, and `@Char`'s word is made of its font's
   mapping. (No word of the four manuals was turned twice, checked
   2026-12-04 while words were turned in Manifest.) A character with no code is a
   space, and warning 37.80 names it and the font. Words made after
   Manifest (hyphenation's pieces, small capitals) are made from
   turned words. Cases: Latin-1 text in the usual fonts, Latin-2 in
   `latin2.ld`'s, small capitals, hyphenation and kerning of accented
   words, `@Char`, a character with no code.
3. **Words without a font.** What is written and read back, and
   what leaves the program: database files (`.li`, `.ld`; checked to
   be written from unturned words, else turned back), sorting
   (`-l` sorts by bytes, which in UTF-8 is by character), file names,
   messages (a word quoted in one is shown in UTF-8), PostScript's
   DSC comments, PDF's text strings (outline, document information),
   written as UTF-16BE where they hold a character above 127.
   Cases: cross references and an index with accented keys over
   several runs, `@Include` of a file with an accented name.
4. **Plain text.** Under `-8`, plain text is written in UTF-8, each
   code turned back into its character through its font's mapping;
   widths are counted in codes, one a character, as now. Cases.
5. **The rest.** The manuals in UTF-8 (converted by `iconv`) under
   `-8` against the reference on the originals; `make valgrind`; the
   BSD hosts; the user's documentation; AGENTS.md.


Findings (2026-12-04, poc 0.17.0):

- **Messages.** Error 2.50 (an invalid UTF-8 sequence, its bytes read
  as `?`), warning 2.51 (a quoted word with both `\ddd` over 127 and
  UTF-8, kept as bytes, so raw) and warning 37.80 (a character with
  no code in its font, set as a space). Messages are written in
  UTF-8: a word quoted in one goes through `LoutText.Say`, a code
  through `LoutText.SayCode` (37.60, 12.2, 51.1, 51.4).
- **Written and read back** (`LoutText`). Under `-8` the text of a
  word that leaves a run to be read by the next is its UTF-8: turned
  words are turned back through their mapping. This holds for database
  entries (`LoutObjectIO.WriteObject`) and for the keys of cross
  references and of galleys' tags (`LoutCross.Key`,
  `LoutGalleys.FlushGalley`). A raw word with codes over 127 is
  written as a quoted word with `\ddd`, which reads back raw.
  Written from codes, as first done, the next run reported each code
  as an invalid sequence. A document under `-8` and its Latin-1 twin
  under the reference write the same `.ld` and `lout.li` once they are
  put in one encoding (`iconv`), but for `lout.li`'s version line.
- **PDF.** Link names (`ConvertToPDFName`) make one `_` per
  character, as the reference does for a Latin-1 byte, so names match
  the twin's. Document information holding a character over 255 is
  written in UTF-16BE with its byte order mark, and otherwise in
  Latin-1 (`LoutPDFWriter.InfoString`). PDF has no outlines, so that
  is the only text string. DSC comments hold page labels and font
  names, which are ASCII, so nothing more was needed there. Sorting
  keys are compared by byte, which in UTF-8 is by character.
- **Plain text.** A raw word's codes map through its font's mapping
  (`H.FontMapping`), so Symbol's `"\345"` prints as ∑. A code with no
  character prints `?`. Symbol's α, typed or written `a`, is code 97,
  which plain text prints as `a` (decision 33): a code below 128 is
  ASCII in every mapping. Accepted, as decision 33 implies.
- **Cases.** `utf8-text` (accents, a quoted `\ddd`, `@Char`, Symbol,
  small capitals, an `@Include` of a file with an accented name),
  `utf8-plain` (the same in plain text), `utf8-cross` (tags, index
  entries and a footnote over three runs, without `-s`, which turns
  the databases off), `utf8-errors` (2.50, 2.51, 37.80), `utf8-pdf`
  (accented text, Symbol, UTF-16BE document information). They are
  made by polout (`make polcase`), since the reference reads no UTF-8.
  They were checked against the reference on Latin-1 twins (`iconv`)
  with α and Œ left out:
  - `utf8-text` writes the same PostScript as its twin but for the
    library path in `@PrependGraphic`.
  - `utf8-cross` writes the same PostScript, messages and `.ld` file
    as its twin, and the same `lout.li` but for its version line.
  - In `utf8-pdf`, `qpdf --check` passes, and `pdfinfo` and
    `pdftotext` show the characters.
- **The manuals** (step 5). Each was run under `-8` and without it,
  with all its runs. The slides, design and expert manuals are ASCII.
  The User's Guide has two Latin-1 files (`bas_lang`'s "Português" and
  a comment in `equ_math`), converted by `iconv` for the `-8` runs.
  Without the conversion, error 2.50 is given, as it should be.
  - PostScript and PDF are the same under `-8` as without it, but for
    the time the User's Guide prints, and the messages are the same.
  - Plain text is the same once the output without `-8` is converted
    to UTF-8, but in the slides, where Symbol's ↑ and ≠ now print as
    those characters (decision 31).
- **Tests.** 209 cases, 5 of them new. `make test` and `make valgrind`
  are clean (269 logs) on Fedora. `gmake test` passes on the six BSD
  hosts, 203 of 203 cases with 6 skipped, as before. Checked
  2026-12-04 with poc 0.17.0.

### Phase 14.5: Any glyph the font has, under `-8` [done 2026-12-04]

Chosen by the user 2026-12-04, with decisions 35 to 38: decision
30's second step. Under `-8` a character that its font's `@Mapping`
gives no code, but that the font has a glyph for, is set from that
glyph, not replaced by a space (37.80 stays for a character the font
has no glyph for). A face is given extra pages as a document needs
them (decision 35): each page is a face of its own, a child of the
face in the font tree, with a mapping polout makes (no `.LCM` file),
whose codes below 128 are the base mapping's and whose other codes
are given to characters in the order they are first set. `Turn`
puts a word with a character the base mapping lacks on a page whole,
and gives it the page's font of the same size: the first page that
has all its characters, else the first with room for those it lacks,
else a new page. A word needing more codes than one page holds is
split into pieces, as `MapSmallCaps` splits a word (see "As built").
Without such characters nothing changes, so every case so far writes
what it does now.

The oracle is partly the reference: a page word's metrics, kerns and
ligatures are its glyphs', which the reference sets the same when an
`.LCM` file gives those glyphs codes, so a case's document is run by
the reference with a mapping written for it that holds the page's
characters, and polout's widths and line breaks must match; its
PostScript and PDF are checked by rendering (`gs`, `pdftotext`) and
`qpdf --check`, and made by `make polcase` (`differs`).

1. **Each face's glyphs.** An AFM font keeps every `CharMetrics`
   line, not only those its mapping names: per glyph its name, its
   character (the AGL, `uniXXXX`, `uXXXXX`; none for a name with no
   character), its width and box, its kern pairs and ligatures, by
   glyph. An OpenType font has `cmap` and its glyph tables already
   (`OpenType`). Read when the face is read, only under `-8`; the
   base font's tables are made as now. A unit test, with the
   reference's AFM files and the test fonts.
2. **Page mappings** (`LoutMaps`). A mapping made, not read, that
   grows: `Add(m, name, char)` gives the next free code; its vector,
   its two Unicode tables and its four maps are kept as a read one's,
   the maps from Unicode (pounicode's case and decomposition,
   decision 38). Mappings past `maxMap - 1` (the C's 19, which pages
   would soon use up): the table grows. A unit test.
3. **Pages** (`LoutFonts`). A page face and its fonts, of each size
   asked for, made from the base face's glyphs; when a character is
   given a code, its metrics go into each size's font of the page,
   and the page's kerns and ligatures are made again from its
   glyphs'. A page starts with the base mapping's ASCII and the
   glyphs of the font's ligatures of ASCII (`fi`, `fl`, ...), so
   that words on it keep them, and a character's case partner joins
   it (decision 38). `Turn` places words; a word's `wordFont` becomes
   the page's font, and `FamilyAndFace` names a page's font as its
   base face's, so messages don't change. Small capitals of a page
   word (`MapSmallCaps`) take the page's upper case. Cases: widths and
   breaks against the reference with a written mapping.
4. **Hyphenation** (decision 37). Each hyphenation file's encoding (a
   table in `LoutHyph`, by file name, with the mapping that holds it:
   `LtLatin1`, `LtLatin2`, `LtKOI8`); a page word is turned into it
   by Unicode to be hyphenated, and its breaks put back in the page's
   codes. Cases: a Czech and a Polish word set in a Latin-1 font.
5. **PostScript.** A page's encoding vector and its fonts
   (`/fntN`, `LoutRecode`) are written where the held output's fonts
   go (Phase 14.3), when every page is complete, since a page may
   grow after the page that first uses it; without a temporary file
   it is error 49.25 as for embedded fonts. An embedded font's subset
   (Type 42, FontType 2) holds its pages' glyphs, its `CharStrings`
   or `Encoding` naming them. Cases.
6. **PDF.** An AFM page is a simple font whose encoding, an object
   with `/Differences`, is written at the end; an OpenType page
   shares its face's embedding (Type0, `Identity-H`, by glyph id),
   its `ToUnicode` naming the pages' glyphs. Cases, with
   `qpdf --check` and `pdftotext`.
7. **Plain text and the rest.** Plain text turns a page's codes back
   into UTF-8 by its mapping (decision 31), as any other's; database
   files and cross references never hold codes, so are untouched.
   `docs/user/utf8.md` and `docs/user/differences.md`;
   `make valgrind`; the BSD hosts.

**As built** (2026-12-04, poc 0.17.0). Done: `LoutGlyphs` (new), page
mappings in `LoutMaps`, pages in `LoutFonts`, `LoutHyph`'s encodings,
`LoutPDF`'s fonts of pages, and `OpenTypeAgl` grown to the whole AGL.
Where it differs from the plan above, or settles what the plan left
open:

- **A word too big for one page** is split (`MapPages`, through a
  new hook that `Manifest` calls where it calls `MapSmallCaps`, for
  a word to be set): into pieces, each as many of its characters as
  a new page has room for, joined as `MapSmallCaps` joins its pieces
  (no gap, no break), so that `Turn` puts each on a page. A new
  page's room is 128 less the codes it gives the face's ligatures
  (`fi`, `fl`: 126 in the test font). In small capitals each
  character's capital is counted too, and each piece is made small
  capitals. Kerning and ligatures stop at the seams, and the word is
  not hyphenated, which a word of more than 126 different characters
  beyond ASCII never needs. This was first built as new warning
  37.81 with the characters past the page's room set as spaces; the
  user chose the split (2026-12-04). Warning 37.81 stays for a word
  that is not split: one that `Manifest` does not take to be set
  (`ok` false) but is sized and printed all the same; no case
  reaches it. Cases `utf8-page-overflow` and `utf8-page-overflow-pdf`.
  Found after the phase (2026-12-04, making a demonstration with
  Noto Emoji): `Manifest` joins words with no space between them
  (`ManifestAcat`) after it has manifested each, so a word too big for
  a page, made of shorter ones, escaped the split and gave 37.81. The
  reader makes a word of each emoji, so 150 emoji written together did
  this; so did a word and a quoted word. `ManifestAcat` now splits
  each word it joined, once all are joined, keeping its underline flag
  (else `FixAcatCol` halted at an ACAT of pieces with no flag set,
  under `@Underline` or not). Case `utf8-page-joined`
  (docs/developer/POLOUT-BUGS.md, 1).
  Found with it: each piece was drawn over the end of the one before
  (by 55.7 units in `utf8-page-overflow-pdf`), since a word's size
  is its characters' widths at its size, each truncated, as lout's
  are, but its glyphs are drawn at their full widths; between words
  a space hides this. The gap between pieces is now marked
  (`pageJoin`, a field of polout's in GAP_OBJ, set only by
  `MapPages`, so small capitals are as lout's), and sizing gives it
  `LoutFonts.Shortfall` of the piece before: the piece's glyphs'
  widths, and in PDF its kerns, from the unscaled face (as PDF's
  `PrintWord` draws them; PostScript's kerns are sized), taken to
  its size and rounded, less its size. The pieces of
  `utf8-page-overflow` and `utf8-page-overflow-pdf` moved by 58 and
  56 units, and render without overlap (ghostscript and poppler,
  600 dpi), 2026-12-04 (docs/developer/POLOUT-BUGS.md, 2).
  With both fixed, `make test` passes on Fedora and the six BSD hosts
  (212 of 212 cases there, 6 skipped), poc 0.17.0, 2026-12-04.
- **Small capitals count capitals**: `MapSmallCaps` turns a word
  counting the capitals of its characters as characters it needs
  (`TurnCaps`), so it goes to a page with room for them too; else a
  page with room for the word alone took it, and its capitals did not
  fit, leaving those letters lower case at full size.
- **Joining words** (`LoutSize.Compressible`) turns the second word
  before comparing fonts, as `Compress` did after: else a word on a
  page could be joined to one in the face's own mapping, or the
  pieces of a split word, on two pages, joined again.
- **Only recoded faces have pages**: a face whose `@Mapping` is not
  recoded (Symbol, ZapfDingbats) is set by its font's own encoding,
  which polout cannot extend, so its characters stay 37.80.
- **Plain text** (`-p`, `-P`) has pages too, for the codes: they turn
  back into UTF-8 by their mapping, as decision 31 says, with no
  kerns or ligatures, as plain text has none. Case `utf8-page-plain`.
- **The AGL is whole** (4,281 names, `tools/mkglyphlist`), not only
  the LCM files' names, since an AFM font's glyphs are found by name
  (decision 36), and PDF's `ToUnicode` names glyphs the same way; the
  module's entries are set in procedures of 200, as clang took
  minutes over one body of thousands of statements. An AFM file's
  `mu` is U+00B5, the AGL's, not Greek U+03BC, which such a font
  then lacks (37.80); an OpenType font's `cmap` has both.
- **A page character's unaccented form** (which kerning falls back
  on, as `KernLength` does for any mapping) is the ASCII letter its
  glyph's name begins with, when the name is a letter and one accent
  (`eogonek`, `Zcaron`), else none: pounicode's decomposition was not
  needed for this.
- **Case partners** (decision 38) are pounicode's simple upper and
  lower case, put onto the page with the character while it has
  room, so `@S` (small capitals) reaches page characters. Lout has
  no other case operation (decision 38's `@Case` is Lout's selection,
  not case).
- **Hyphenation's encodings** (decision 37) are by the hyphenation
  file's name: Latin-2 (`LtLatin2.LCM`) for Czech, Polish, Slovak,
  Croatian, Slovenian and Upper Sorbian, KOI8-R (`LtKOI8.LCM`) for
  Russian, Latin-3 (`LtLatin3.LCM`) for Esperanto, whose patterns
  use ĉ, ĝ, ĥ, ĵ, ŝ and ŭ, Latin-1 for the rest. Magyar's patterns
  are Latin-1, with `õ` and `û` standing for `ő` and `ű` (as lout's
  Latin-1 Hungarian has them), so a page word with `ő` or `ű` is not
  hyphenated; as before, nothing hyphenates them.
- **PostScript** prints a page's mapping (`pvecN`) and its fonts on
  every PostScript page that uses it, as `MapEnsurePrinted` prints a
  read mapping, rather than once where the held output's fonts go
  (item 5): a page mapping only grows, and its codes never change, so
  a later printing only adds names, and no temporary file is needed.
  An embedded OpenType font's subset holds its pages' glyphs.
- **PDF**: an AFM page is a simple font, its `/Differences` the
  page mapping as each PDF page leaves it; an OpenType page shares
  its face's Type0 `Identity-H` font, its `ToUnicode` from the
  glyphs' names (`OpenType.NameUnicode`).

Tests: `LoutGlyphsTest` (new; an AFM source made by hand, and
`PoloutTestSerifX.otf`'s glyphs, compared with the lines of the AFM
file fontforge writes for it: the same), page mappings in
`LoutFontsTest`, and 7 cases made by `make polcase` (`differs`),
checked by `gs` renders, `pdftotext` and `qpdf --check`:
`utf8-page-afm`, `utf8-page-afm-pdf`, `utf8-page-otf`,
`utf8-page-otf-pdf`, `utf8-page-overflow`, `utf8-page-overflow-pdf`
and `utf8-page-plain`, 216 in all, on a new test font, `PoloutTestSerifX.otf`
(`tools/mktestfonts`, with Latin Extended-A, Greek and Cyrillic) and
its AFM file (`tools/mkafm`). The reference was not used as an
oracle for widths with a written mapping, as item 3 planned: the
unit test checks the glyphs' metrics against fontforge's, and the
renders show the lines set as the glyphs' widths give.

### PDF bookmarks, `@Bookmark` (decision 39) [done 2026-12-04]

- **`level @Bookmark title`** (`N.bookmark`, `K.bookmark`) is made by
  manifest (`LoutManifest`) into a `@LinkDest @Null` of three
  children: its level and its title as words, and an empty body. So
  it is placed as `@LinkDest @Null` is, and changes no layout: the
  PostScript of a book and a report, without the pdfmark lines,
  renders the same, pixel for pixel, as polout's before it; and
  `LoutPrint`, finding three children, gives it to the back end's
  `Bookmark` where a destination goes. The title is manifested
  where the bookmark is, with its messages held and dropped
  (`LoutDiag`'s error blocks) and its cross references disposed of,
  since the heading's own copy of the title gives both: under `-s` an
  unresolved number in a heading would otherwise be told twice.
- **The title** is flattened by `LoutText.Bookmark`: its words in
  order, a space wherever there was white space or a gap of some
  width (`x: |2s y`, from `@ColonSep`), only the body of an
  operator (`@I`, `@Font`), one child of a split (the threads of `|`
  and `/`, whose two children lead to the same object), cut before
  `maxWord` bytes. `LoutOutline.TextString` writes it as a PDF
  string: `( ) \` escaped, control and high bytes as `\ddd`; under
  `-8`, Latin-1 where it can be, else UTF-16BE with a byte order mark.
- **The tree** (`LoutOutline`): the level is the number the left
  parameter begins with (`-1`, `0f`, `3f`; `x` is 0); a bookmark is
  the child of the nearest earlier one of a smaller level. Items
  are closed (`/Count` minus the children). dsf gives a part -1 and
  every other heading its `contentsindent`, so a chapter, appendix,
  preface or index after a part is under that part, as LaTeX's
  hyperref puts them.
- **dsf**: `@HeadingBookmark` in `@LargeScaleStructure`, put before
  the heading's text in `@MinorTitle` (whose right parameter is not
  used) and in the major and very major headings: `@LongNum title`,
  or for a part `bypassnumber @ColonSep title`. Database files
  (`.ld`) holding a heading's text hold it too. It is joined to the text by
  `|0i`, not `&`: with `&` the text, which bsf's `@DotSep` makes a
  `|` of number and title, became one word of a paragraph, which
  could neither break nor be centred, so a long heading was deleted
  as too wide (in plain text, the expert and user manuals) and a
  part's title was set at the left. With `|0i` the bookmark leads a
  `|`, where upstream bug 83 lost it; fixed. Found by `make compare`
  against polout without bookmarks (2026-12-04): after the fix the
  four manuals' plain text is as before, and their PostScript the
  same without the pdfmark lines.
- **PDF**: the outline items and root are written before the
  catalogue, which gets `/Outlines` and `/PageMode /UseOutlines`;
  each item goes to `/XYZ` at the left and top of the heading's box.
- **PostScript**: a `/DEST` pdfmark named `LOUT_bookmark_N` where
  each bookmark is, and after the last page an `/OUT` pdfmark for
  each, in the tree's order, with `/Count`, and a `/DOCVIEW` for the
  page mode. `/View`'s point is turned from the current user space
  into the default (`transform matrix defaultmatrix itransform`),
  since gs, unlike for `/Rect`, takes it as it is. Through
  `gs -sDEVICE=pdfwrite` (with `-sPAPERSIZE=a4`, which the
  PostScript does not set) the book case gives the same tree, pages
  and points as polout's own PDF, each point the top of its heading
  (`pdftotext -bbox`).
- **Plain text** ignores it.

Tests: 4 new cases made by `make polcase` (`differs`), checked by
hand, by `qpdf --check` and `qpdf --json` on fresh runs and by gs:
`bookmark-book-pdf` and `bookmark-book-ps` (a part, chapters,
sections, a subsection, an appendix, a title with `( ) \`),
`bookmark-direct` (levels, a title with `@B`, an empty title) and
`bookmark-utf8` (`-8`, Greek and Latin-1 titles); and 12 cases with
headings remade by polout and marked `differs`, after checking that
only the bookmarks and dsf's text in `.ld` files differ, their
PostScript the same without the pdfmark lines and their PDF pages
rendering the same: `book-floats`, `collate-utf8`,
`db-library-locale`, `ld-first-parameter`, `optimize-book`,
`optimize-pages`, `pdf-compressed`, `pdf-doc`, `plain-galley-reject`,
`refs-index`, `report-footnotes`, `utf8-cross`; and 2 more:
`linkdest-first-in-cat` (upstream bug 83) and `long-heading-plain`
(a heading too wide for a line, whose plain text and messages are
the reference's); 224 cases in all. `make test` and `make valgrind`
pass on Fedora, and `gmake test` on the six BSD hosts, with poc 0.17.0,
2026-12-05.

### Phase 14.6: Oberon-2 and Ada 2022 in poprg2lout [done]

Decision 41. Two languages that prg2lout lacks, each with a package
pair in `data/include`, and nested comments in Oberon-2 and Haskell.
There is no reference for either language, so their cases are made
by polout (`make polcase`, `differs`) and checked by hand.

**What the languages need** (2026-12-05, from `PrgTokens`,
`PrgTables` and poprg2lout's scanner):

- **Oberon-2** fits the tables as they are, but for its comments.
  Keywords: the report's 34 reserved words (`ARRAY` to `WITH`, all
  capitals, case-sensitive, so the keywords' hash serves);
  predeclared names are identifiers (decision 41). Strings: `"..."`
  and `'...'`, with no escapes. Numbers: digits, `A` to `F`, `H`,
  `X`, `.`, `E` and `D` (`0FFH`, `41X`, `1.0D2`); a sign in an
  exponent is printed as an operator, as C's `1e-3` already is.
  Operators and delimiters: the report's table (`:=`, `#`, `..`,
  `^`, `~`, `&`, `|`, ...), most of which are tokens already.
  Comments: `(* ... *)`, which nest.
- **Ada 2022** needs more of the scanner:
  The section numbers below are the Ada 2022 Reference Manual's.
  - keywords are case-insensitive (2.9: "some or all of the letters
    of a reserved word may be in upper case"): its 74 reserved words,
    `abort` to `xor`, Ada 2012's 73 and `parallel` (counted from
    `Text/RM-02.TXT`, 2026-12-05);
  - `'` is an attribute tick after an identifier, `)` or `all`
    (`X'First`, `T'(...)`, `A'Length`), and a character literal
    (`'x'`) elsewhere, which a context-free token can't say. A
    reserved word after a tick is an attribute's name, an
    identifier, not a keyword (2.9's note: `X'Access`, `T'Range`,
    `T'Digits`, `T'Delta`, `T'Mod`);
  - strings `"..."`, in which `""` is a quote (2.6): the existing
    escape may serve (escape `"`, legal after it `"`), to be tried,
    else a flag on the token;
  - comments `--` to the end of the line, as Haskell's; numbers with
    `_` and based literals (2.4.2: `16#FF_FF#`, `2#1010#E3`); Ada
    2022's `@` (the target name, 5.2.1) and `[ ]` (aggregates) as
    tokens.
- **Comment escapes** as the other languages have them, `(*@ ... *)`
  for Oberon-2 and `--@` for Ada, so a comment can hold Lout.
- The package pairs, on `eiffel` and `eiffelf`'s model, defining
  `@Oberon` and `@Ada` and their options, calling
  `poprg2lout -r -lOberon` and `-lAda`. Upstream's `modula` and `pas`
  are quick hacks in Lout alone, not models.

**Steps:**

1. **The scanner** (`poprg2lout.Mod`, `PrgTokens`): a token flag for
   nesting, so that its start string inside it opens a level and its
   end delimiter closes one; a language flag for case-insensitive
   keywords (hashed and looked up in one case); the tick rule, as a
   language flag that turns `'` after an identifier, `)` or a
   keyword named in the language into an operator, and the word
   after such a tick into an identifier, keyword or not. Each new field
   defaults to what prg2lout does, so the 13 languages but Haskell
   write what they wrote.
2. **`PrgExtra`**, a module written by hand (`PrgTables` is
   generated from prg2lout.c by `tools/mkprgtables` and must stay
   so): the Oberon-2 and Ada languages and their tokens, and the
   nesting flag set on Haskell's comment tokens. The languages are
   listed in alphabetical order with the others, so the usage
   message (`-u`) and the language list in messages name all 15.
3. **The packages**: `oberon`, `oberonf`, `ada` and `adaf` in
   `data/include`, and their lines in `data/include/README`; AGENTS.md's
   rule on `data/` names decision 41.
4. **Cases**, made by `make polcase` and checked by hand: poprg2lout
   alone on each language in raw and non-raw mode, and through
   `@Filter` with each package's options; one case for each hard
   point: nested comments (Oberon-2 and Haskell, with `(*@`, `{-@`
   inside), each case of Ada keywords, ticks against character
   literals (`X'First`, `Character'('a')`, `'''`), `""` in strings,
   based numbers, `@` and `[ ]`. `prg2lout-haskell`, whose input
   holds a nested comment, and the cases whose output holds the
   usage message, are remade by polout and marked `differs`. A
   module of polout's own source set with `@Oberon`.
5. **Documents**: `docs/user/differences.md` (the two languages,
   nested Haskell comments, the usage message), a user's guide page
   for both languages, README and NEWS.md's `## Unreleased`.
6. `make test` and `make valgrind` on Fedora, `gmake test` on the six
   BSD hosts.

**Done** (2026-12-05, poc 0.17.0):

1. **The scanner.** `PrgTokens.TokenDesc` has four new fields, each
   FALSE or NIL by default, so the 13 languages but Haskell write what
   they wrote: `nests` (the token's start string inside it opens a
   level, its end closes one), `doubledEnd` (the end delimiter
   doubled stands for itself, Ada's `""`), `tickAfter` (a tick after
   this token is an attribute's) and `stopBefore` (a token with no
   end delimiter ends before this string, so that `1..10` is a
   number, `..` and a number). `LanguageDesc` has `caseless` (keywords
   are hashed and looked up in lower case, but printed as written),
   `tick` (the token a tick becomes after a `tickAfter` token) and
   `tickWords` (keywords a tick may follow, Ada's `all`). A word after
   an attribute's tick is never a keyword (`X'Range`). poprg2lout
   reads its languages from `PrgExtra.languages`. `tools/mkprgtables`
   now exports `PrgTables`' tokens, so `PrgExtra` can use them; the
   regenerated module differs only by those export marks.
2. **`PrgExtra`**: Ada's and Oberon-2's languages, and
   `HaskellCommentToken.nests`. The languages are in prg2lout's
   alphabetical order, Ada first and Oberon after Nonpareil, so the
   usage message lists 15.
   - As in OP2's scanner, inside a nested comment `(*)` opens a level:
     the opener is looked for before the end.
   - `PrgTables.AllPrintable` holds `\` twice (before `]` and before
     `{`), as the C's string does; Ada's character literals, one
     start string for each printable character, are made from it
     without the duplicate, which `SetupLanguage` refuses
     ("starting delimiter appears twice").
   - A start string holding a backslash must not go through `T.S`,
     which reads `\ddd` as an octal escape; `PrgExtra.Str` copies it
     as it is.
   - An exponent's sign is not part of its number, in Ada and
     Oberon-2 as in C (`1.0E-3`: number, `-`, number), and is
     documented so.
3. **The packages** `ada`, `adaf`, `oberon` and `oberonf`, made from
   `eiffel` and `eiffelf` (the language's name, the setup symbol, the
   filter's `-l` and the header, which credits Kingston's file), and
   their lines in `include/README`. AGENTS.md's rule on `data/`
   already named them.
4. **Cases**, made by polout (`differs`) and checked by hand, 7 new,
   232 in all: `prg2lout-ada` and `prg2lout-oberon` (raw: keywords'
   case, ticks, `'''`, `Character'('x')`, `""`, based numbers, `..`,
   `@`, `[ ]`, `<>`, `/=`, both escapes, nested comments with `(*)`),
   `prg2lout-ada-file` and `prg2lout-oberon-file` (not raw, with `-p`;
   `(*@` inside a comment opens a level, not an escape),
   `prg2lout-haskell-nested` (three levels, `{-@` inside, and an
   escape), `prg-ada-oberon` (both packages in PostScript, in each
   style; `#` is drawn as not-equal under `symbol`, as C's `!=` is)
   and `prg-oberon-module` (`src/polout.Mod`, three pages).
   `prg2lout-haskell`, `prg2lout-usage` and `prg2lout-no-args` are
   remade by polout and marked `differs`. The PostScript of the two
   document cases was rendered with gs and looked at.
5. **Documents**: `docs/user/programs.md`, `differences.md` (the
   library's four files, the two languages, nested Haskell comments),
   README.md and NEWS.md.
6. **Tests**: `make test` (232 of 232) and `make valgrind` (301
   logs, none failed) on Fedora, and `gmake test` on the six BSD hosts
   (226 of 226, 6 skipped), 2026-12-05, poc 0.17.0.

The phase is done (2026-12-05).

### Phase 14.7: A straight quote (decision 42) [done 2026-12-05]

With lout's mappings `'` is `quoteright` in every font, and
`@Char quotesingle` is dropped (warning 8.32), so program text can't
show a straight quote. Under `-8`, `@Char` now reaches any glyph the
font has, and poprg2lout can write `'` and `` ` `` as `@Char
quotesingle` and `@Char grave`. Without `-8` nothing changes.

**Done** (2026-12-05, poc 0.17.0):

1. **`@Char` of any glyph.** In `Manifest`, a `@Char` whose name the
   word's font mapping has no code for is, under `-8`, given to the
   hook `FontGlyphChar` (`LoutFonts.GlyphChar`), which finds the
   glyph in the face by name and puts it on a page of the face
   (decision 35), as a character with no code is put. The word's
   `textMap` is then the page's mapping. A missing glyph is still
   warning 8.32.
2. **Glyph runes.** A page's codes are given to characters, but
   `quotesingle` (U+0027) and `grave` (U+0060) are below 128, where
   a code is always ASCII (decision 33), and some glyph names have no
   character at all. Such a glyph stands on a page for a *glyph
   rune*, `LoutMaps.glyphRunes` (110000H, past Unicode) plus its
   index in a registry of names (`GlyphRune`, `GlyphName`). A rune is
   the same in every face, so a word turned again for another face
   (`TurnCaps`: small capitals, a word in two faces) finds its glyph
   by name (`GlyphOf`). What leaves a run (plain text, messages,
   databases, hyphenation) shows a rune as its name's character, or
   none, through `LoutMaps.Shown`, so plain text and pdftotext show
   `'`.
3. **poprg2lout `-q`.** In quoted text (`EndEmit`), `'` and `` ` ``
   are written as `{@Char quotesingle}` and `{@Char grave}`, each one
   column; poprg2lout's usage message lists `-q`. A standalone
   document made with `-q` sets `straightquotes { Yes }`.
4. **The packages.** Each program package's `@...Setup` and symbol
   have `straightquotes { No }`, whose `Yes` adds `-q` to the
   filter's command: `adaf`, `bluef`, `cprintf`, `eiffelf`,
   `haskellf`, `javaf`, `javascriptf`, `npf`, `oberonf`, `perlf`,
   `pythonf`, `rslf`, `rubyf`, `tclf`. Not `podf`.
5. **Cases**, made by polout (`differs`) and checked by hand, but
   `char-glyph-latin1` (the reference: without `-8` `@Char
   quotesingle` is still dropped): `char-glyph` (PostScript: Courier,
   Times roman, italic and bold, `@Char Lslash`, small capitals, one
   word in two faces, a missing glyph), `char-glyph-pdf`,
   `char-glyph-plain`, `prg-straight` (`@CP` and `@Oberon` with and
   without `straightquotes`) and `prg2lout-straight`; the usage
   cases `prg2lout-usage` and `prg2lout-no-args` remade. 6 new, 239
   in all. `LoutFontsTest` checks the runes.
6. **Documents**: `docs/user/utf8.md`, `programs.md` and
   `differences.md`.
7. **Tests**: `make test` (239 of 239) and `make valgrind` (311
   logs, none failed) on Fedora, and `gmake test` on the six BSD hosts
   (233 of 233, 6 skipped), 2026-12-05.

The phase is done (2026-12-05).

### Phase 14.8: Bidirectional text (decision 47) [not begun]

Under `-8`, text in right-to-left scripts is set in the order it is
read, alone or mixed with left-to-right text, by the Unicode
Bidirectional Algorithm (UAX #9). Today polout sets every word left to
right in the order it is typed: Hebrew in Droid Sans Hebrew comes out
with each word's letters, and the words, reversed (seen 2026-12-09).
lout does no bidi, so every case is made by polout (`differs`); the
oracles are Unicode's conformance tests and `fribidi` (1.0.16 on Fedora,
2026-12-09). Decision 47's questions are to be answered first.

1. **Unicode's data.** A tool writes tables from the Unicode
   Character Database: each character's bidi class
   (`DerivedBidiClass.txt`), its mirror (`BidiMirroring.txt`) and its
   paired bracket (`BidiBrackets.txt`), as `tools/mkprgtables` writes
   `PrgTables`. Unicode's version is named in the tables.
2. **The algorithm**, as a module that imports nothing of Lout's
   (decision 47's (4)): from a paragraph's characters and its base
   direction, their levels (rules P, X, W, N and I, with isolates and
   brackets); from a line's levels, its order (rules L1 to L4). Its
   test runs `BidiTest.txt` and `BidiCharacterTest.txt`, all of them.
3. **Levels before filling.** In `FillObject`'s port (LoutFill), a
   paragraph's words are classified while still UTF-8, before
   `LoutFonts.Turn`: each gap counts as a space (WS), each object
   that is not a word (a `@Box`, a `@Graphic`) as U+FFFC (ON), and a
   word in another font or a symbol's body takes part as its
   characters. A word holding more than one level is split at each
   change into pieces joined by gaps of no width, unbreakable; a
   ligature or kern across a change is lost, as it is in any
   renderer, and hyphenation sees the pieces.
4. **Order after filling.** Lines are broken in the order the text is
   read, as UAX #9 asks. Then each line's runs of words and gaps are
   reversed from its highest level down (L2), trailing white space
   taking the paragraph's level (L1). A line's size is the sum of its
   parts, so `adjust` and the other fill styles are unchanged in
   width. A word at an odd level is drawn with its characters
   reversed, each mirrored character drawn as its mirror (L4).
5. **Marking direction**: the controls in the text, and the symbols
   decision 47's (1) chooses. A control is not drawn.
6. **Base direction and fill styles** (decision 47's (2), (3)): a
   right-to-left paragraph's `ragged` lines are flush right, its
   `outdent` and indents on the right, and its last line under
   `adjust` flush right.
7. **Output.** PostScript and PDF draw a line's words in their new
   order. In PDF, text drawn reversed is marked (`/ReversedChars`
   marked content, or `/ActualText` in reading order), so that
   copying gives the order it is read in; checked with `pdftotext`.
   Plain text is written in visual order, as a terminal shows it.
   Cross-reference keys, databases and index sorting keep reading
   order.
8. **Cases**, each checked by hand and against `fribidi`: a Hebrew
   paragraph; Hebrew with digits and Latin names in it; English with
   Hebrew in it; brackets and mirroring; isolates and the symbols; a
   word split across levels; each fill style right to left; PDF
   copy; plain text. A test font with Hebrew, by `tools/mktestfonts`
   from a free font, its licence beside it.
9. **Documents**: a user's guide, `docs/user/bidi.md`, and
   `differences.md`.

### Phase 14.9: Hebrew and Arabic (decision 48) [not begun]

After 14.8, which orders their text, what the two scripts need from
their fonts, under `-8` and with OpenType fonts only (an AFM file has
no shaping). Today pofonts reads `GSUB` lookup types 1 and 4 (single
and ligature substitution) and `GPOS` type 2 (pair kerning), and
`LoutOpenType` takes the features of script `latn`, else `DFLT`
(2026-12-09). The oracle is HarfBuzz's `hb-shape` (on Fedora,
2026-12-09), which gives a word's glyphs and their positions; lout
cannot set either script. Decision 48's questions are to be answered
first.

1. **The script's features.** A word's features come from the
   script its characters are in (`hebr`, `arab`), else `latn`, else
   `DFLT`, and the word's language where the font has it, in
   `LoutOpenType`. A word in two scripts is split, as 14.8 splits
   levels.
2. **More of `GSUB`**, in pofonts: multiple (2), alternate (3),
   contextual (5), chaining contextual (6) and extension (7)
   substitution, applied in the font's lookup order, as the features
   ask, over a word's glyphs.
3. **Arabic joining.** Each character's joining type
   (`ArabicShaping.txt`, written into tables as in 14.8.1) gives its
   form in the word, isolated, initial, medial or final, and the
   features `isol`, `init`, `medi`, `fina`, then `rlig`, `calt`,
   `liga` choose its glyph. U+200C and U+200D break and join. A word
   is shaped in reading order, before 14.8 reverses it.
4. **Glyphs, not codes.** A shaped word is a list of glyphs, many of
   which (the joining forms) have no character and no code in any
   mapping. They go onto pages of the face by glyph id, as 14.5 and
   14.7 put glyphs with no code there; a word's size is its glyphs'
   advances. PDF's `ToUnicode` gives each form its character, and a
   ligature its characters, so copying gives the text.
5. **Marks.** `GPOS` mark-to-base, mark-to-ligature and mark-to-mark
   (types 4, 5, 6), in pofonts, place Hebrew's points (niqqud) and
   cantillation, and Arabic's harakat, over their letters; a mark has
   no width of its own in the word. Single adjustment (1) too.
   Cursive attachment (3) only if decision 48's (1) brings a script
   that needs it.
6. **Line breaking and hyphenation.** Neither script is hyphenated.
   Hebrew's maqaf (U+05BE) is a place a line may break after, as a
   hyphen is. Arabic-Indic and Persian digits are ordered by 14.8.
7. **Languages**, if decision 48's (2) adds them: Hebrew and Arabic
   in `langdefs`, with no hyphenation patterns, their base direction
   right to left (decision 47's (2)), and their words for the
   packages (Chapter, Contents) in `locale`.
8. **Cases**, against `hb-shape` for glyphs and positions: Arabic
   words in each joining form, with ZWJ and ZWNJ, `lam-alef`, marks
   on letters and on ligatures; Hebrew with points and cantillation;
   a word mixing scripts; PDF copy. Test fonts subset from free fonts
   (Noto Sans Hebrew, Noto Naskh Arabic, under the OFL) by
   `tools/mktestfonts`.
9. **Documents**: `docs/user/bidi.md` (or a guide of its own),
   `fonts.md`, `differences.md`.

### Phase 14.10: Chinese, Japanese and Korean, set horizontally (decision 49) [not begun]

Under `-8`, Chinese, Japanese and Korean set left to right, in fonts
that hold them. None can be today (2026-12-09): the CJK fonts on Fedora
are collections (`NotoSansCJK-*.ttc`, five fonts in each, and the
variable `NotoSerifCJK-VF.ttc`), which pofonts refuses (`ttcf`,
polout's fatal error 37.71); the variable ones' outlines are CFF2,
which pofonts does not read; and Lout breaks lines only at spaces, so
a run of Chinese is one word that cannot be broken. lout sets none of
it, so every case is made by polout (`differs`); the oracles are
`hb-shape` for glyphs and their advances, and a browser, by eye, for
line breaks. Decision 49's questions are to be answered first.

1. **Collections**, in pofonts: a `.ttc` or `.otc` file is read by
   the index of the font in it, which `@Metrics` names (as
   `file.ttc:1`, or another form decision 49 may choose), and its
   tables, shared between fonts, found through that font's
   directory. `tools/mkfontdefs` writes a family for each font in a
   collection.
2. **CFF2**, in pofonts, for the default instance of a variable
   font, if decision 49's (3) asks for it: its charstrings without
   blending, and `vsindex` and `blend` read past.
3. **Breaking between characters.** A run of characters that UAX #14
   lets break between (ideographs, kana, and the like) is split, in
   `FillObject`'s port, into a word for each character, joined by
   gaps of no width that may break; a gap is unbreakable where UAX #14
   forbids a break (before `。`, `、`, `」`, small kana; after `「`).
   Unicode's line-break classes come from `LineBreak.txt`, written
   into tables as 14.8.1 writes the bidi classes. `adjust` then
   spreads a line's space between its characters, as CJK text is
   justified. How many words a book makes, and the time and memory
   they take, is measured on a long text first.
4. **Mixed text.** Between a CJK character and a Latin letter or
   digit, a gap of a quarter em (a style option, 0 to turn it off),
   breakable. No hyphenation in CJK; Latin words in it hyphenate as
   their language does.
5. **CID fonts**, if decision 49's (2) chooses them: a font file is
   written as a 2-byte font, PDF `Type0` over a `CIDFontType0` or
   `CIDFontType2` with `Identity-H`, `/W` widths and `ToUnicode`,
   and in PostScript a CIDFont (CIDFontType 0 or 2) with an
   `Identity-H` CMap, so a document's thousands of characters need
   one font per face, its subset keeping glyph ids as now. Words are
   drawn in 2-byte codes, their glyph ids. (A CID-keyed CFF font is
   already embedded in PostScript as a CIDFont since decision 51, but
   under a FontType 3 font of 1-byte codes, shown by name.)
6. **Punctuation width**: the font's `halt` and `chws` features (or
   `palt`), where it has them, so that a run of CJK punctuation is
   not two full ems of space, as decision 49 may choose.
7. **Cases**, against `hb-shape` and by eye: Chinese and Japanese
   paragraphs in each fill style; the forbidden breaks; Chinese with
   Latin words and digits; Korean with spaces; a collection's second
   font; PDF copy and plain text. A test font subset from a free CJK
   font (Noto Sans CJK, under the OFL) by `tools/mktestfonts`, small
   enough to commit.
8. **Documents**: a user's guide, `docs/user/cjk.md`, and `fonts.md`,
   `differences.md`.

### Phase 14.11: Vertical text (decision 50) [not begun]

After 14.10: Chinese and Japanese set top to bottom, in columns read
from right to left. Lout's design helps. Turned a quarter clockwise,
a block of horizontal lines is that layout, its first line the
rightmost column, so a vertical paragraph can be horizontal lines
turned, as `@Rotate` turns them, with each CJK glyph drawn turned
back upright and Latin left lying on its side, as it is set. Lout's
galleys can flow sideways (`horizontally`, KW_HORIZ in externs.h, in
the expert's guide), into targets laid out across a page. PDF has
vertical writing of its own (`Identity-V`, `/W2`), and PostScript
too (`WMode` 1). `hb-shape --direction=ttb` is the oracle for glyphs
and vertical advances (on Fedora, 2026-12-09). Decision 50's questions
are to be answered first.

1. **Spike: galleys and turning.** Lout sizes an object before it
   turns it. Whether a galley can flow into a target inside a turned
   object, or into targets that are themselves turned, decides
   whether vertical documents are a matter of packages or need a new
   kind of fill. Done first, with its result written here before the
   rest is planned in detail.
2. **Vertical metrics**, in pofonts: `vhea` and `vmtx` (advance
   heights and top side bearings), and `VORG` for CFF fonts, a
   glyph's vertical origin; where a font has none, an em and the
   ascender, as `hb-shape` assumes.
3. **Vertical forms**: the `vert` and `vrt2` features (`GSUB` type 1,
   which pofonts reads), so that `、`, `。`, brackets and the long
   vowel mark take their vertical shapes; `vkrn` and `vpal` where
   the font has them, and 14.9's lookups if the font needs them.
4. **Setting a vertical line.** In a vertical paragraph, a CJK
   character's size along its line is its vertical advance, and
   across it the glyph's width; it is drawn upright, turned against
   the paragraph's turn about its vertical origin. A Latin word is
   set as in a horizontal line, so lies on its side. Short runs of
   digits (tate-chu-yoko), by a symbol, are set horizontally in one
   cell, their width condensed to an em if need be.
5. **Output.** In PDF, a vertical run of a CID font is drawn with
   `Identity-V` and the font's `/W2`, so viewers select and copy it
   as vertical text; in PostScript, by the font's `WMode` 1. Plain
   text writes it in reading order, a line for each column.
6. **Documents**, as decision 50's (3) chooses: a vertical paragraph
   and display in a horizontal document first; then, if the spike
   allows, a document whose pages are vertical (columns right to
   left, the binding on the right, notes and page numbers), in a
   package of its own beside `doc` and `book`.
7. **Cases**, against `hb-shape --direction=ttb` and by eye: a
   vertical paragraph of Chinese and of Japanese; punctuation and
   brackets; Latin and tate-chu-yoko in it; each fill style; PDF copy
   and selection, with `pdftotext`; plain text.
8. **Documents**: `docs/user/cjk.md`, `differences.md`.
