# AGENTS.md

Notes for agents (and people) working in this repository.

## What this is

polout is a port of Basser Lout 3.41, Jeffrey H. Kingston's document
formatting system, to idiomatic Oberon-2, built with poc, the
Peaseblossom Oberon Compiler. It is one program, `polout` (upstream's
`lout`), which reads Lout source and writes PostScript, PDF or plain
text, plus its helper `poprg2lout` (upstream's `prg2lout`), which
formats program text for Lout. It reads lout's packages and data
unchanged, but for the command name `prg2lout` in the program-text
packages, and is tested against the C original, byte for byte.

Upstream's names (`lout`, `prg2lout`) mean the C programs, the
reference build, or the language; polout's names mean the port.

Beyond the port, three extensions are to be kept in view from the
start: UTF-8 input, OpenType and TrueType fonts, and PDF that can do
what PostScript does. The research's "Beyond the port" and PLAN.md's
"Design" say how the port leaves room for them.

Read [docs/developer/lout-port.md](docs/developer/lout-port.md) (the
research) before writing code. It records what the C does that
Oberon-2 can't say directly, and what to do instead. The plan, phase
by phase, is [PLAN.md](PLAN.md), and each phase's state is recorded
there.

The research's questions are listed in PLAN.md's "Decisions", with
the user's answers, dated. Do not settle an open one silently.
Raise it with the user, then record the decision there.

## Status

As of 2026-12-05: Phases 1 to 13 and 14.1 to 14.7 are done. The research,
PLAN.md, this file, README.md, `COPYING`, `.gitignore`, the
`GNUmakefile`, `tools/` (`mkconfig` and the harness), `test/corpus.txt`
and `data/` (the library sources) exist; Phase 2 began the Oberon source (`src/`).
The harness was proved with the reference standing in for polout.
The spikes' results (reals, sorting, the node graph, hooks, filters)
are in PLAN.md's Phase 1.3. Phase 2, the foundations, is done
(2026-11-23): PLAN.md's Phase 2 says what is written and tested,
down to z01's command line, with 25 case tests made with the
reference. Phase 3, reading Lout, is done (2026-11-23): polout
parses its input, the library and three of the four manuals, and
passes 50 case tests, 25 of them its syntax errors. Phase 4,
objects, closures and manifest, is done (2026-11-23): gaps, styles,
colours, environments, database files and manifest (z08), each with
unit tests, passing on Fedora and the six BSD hosts; upstream bugs 22
to 28 are fixed. Phase 5, fonts, characters and languages, is done
(2026-11-24): character maps, fonts, languages and hyphenation, with
unit tests and 63 cases, passing on Fedora and the six BSD hosts;
upstream bugs 29 to 39 are fixed. REAL results that the C truncates
or prints go through `LoutLibc.Float` (PLAN.md, Phase 5), for i386's
x87. Phase 6, sizes, breaking and filling, is done (2026-12-03):
the size finder, object breaking, filling, constraints, adjustment
and rotation, with a unit test whose lines are the reference's,
passing on Fedora and the six BSD hosts; upstream bugs 40 and 42 to 45
are fixed. Its cases move to Phase 7, since nothing can be printed
before it. Phase 7, the PostScript back end, the galley printer and
galleys, is done (2026-12-03): galleys with vertical hyphenation
(z18–z22, z44), the printer (z23, z24), PostScript and EPS (z49),
databases (z33, z45), time (z35) and cross references (z10, moved in
from Phase 9 since every package document reaches it), with 16 new
cases, 79 in all, of PostScript byte-identical to the reference's
under `-s` but where a fix differs; upstream bugs 50 to 55 are fixed;
passing on Fedora and the six BSD hosts. Phase 8, optimal galleys
(z46), is done (2026-12-03): with 4 multi-run cases, 83 in all,
without `-s`, and the PostScript of the slides, design and expert
manuals, with all their runs, the same as the reference's; the User's
Guide waits for `@Filter` (Phase 12). Free lists (decision 16) are
kept, 2.4 to 3 times faster; `POLOUT_NO_FREE_LISTS` turns them off.
Phase 9, cross references and databases, is done (2026-12-03): cases
of several runs are compared after every run (`run<i>/`), and the
slides, design and expert manuals match the reference's after each of
their runs without `-s`; upstream bug 1 is fixed (indexes but
`lout.li` in byte order); 8 new cases, 91 in all, passing on Fedora and
the six BSD hosts, where the 3 cases in `en_US.UTF-8` are skipped,
since their C libraries don't collate as glibc does.
Phase 10, plain text, is done (2026-12-03): the plain-text back end
(z51, `-p` and `-P`), with 11 new cases, 102 in all; the slides in
plain text match the reference's, and the design and expert manuals'
text does, their messages differing only by upstream bugs 56 and 57,
which are fixed; passing on Fedora and the six BSD hosts.
Phase 11, PDF, is done (2026-12-03): the PDF back end (z48, z50) and
compression (`LoutDeflate`, through polibz), with `-z`, polout's own,
turning compression off for the committed cases (its name settled
2026-12-04, `-zq` being usage message 1.36); 10 new cases, 112 in all; the slides, design and expert
manuals in compressed PDF match the compressing reference's after
each run, and pass `qpdf --check`; upstream bugs 2 and 58 to 66 are
fixed. `pdf-compressed`, whose bytes are zlib-ng's, is skipped where
polout's zlib is another, as on the BSDs; passing on Fedora and the
six BSD hosts. The C's `MoveLink` reads its second argument after
its own work, which a port must keep (`LoutList.MoveLinkAfter`).
Phase 12, filters and poprg2lout, is done (2026-12-03): `@Filter`
(z40, `LoutFilter`, through pounix) and poprg2lout, whose tables
(`PrgTables`) `tools/mkprgtables` writes from prg2lout.c itself;
poprg2lout matches prg2lout on every language and option but for
its bugs, 68 to 77, fixed (75 and 76 as the user chose); 47 new
cases, 159 in all. The User's Guide now runs to its end, the same
as the reference's but for the time it prints and fixed bugs, in
PostScript, plain text and PDF, each run; in plain text that end
was, in both, the table of contents (264 lines), since the `@Graph`
summary is too high for a plain-text page, until decision 43 let it
overflow and polout's ran to the index (2026-12-05).
Phase 13, install, valgrind and the BSD hosts, is done (2026-12-03):
`make install` (with `PREFIX` and `DESTDIR`) and `make uninstall`
work, and the installed initializing run writes the same `.li` and
`.lp` files as the build tree's; `make valgrind` runs the unit tests
and every case under memcheck, with no error, leak or open
descriptor (polout and poprg2lout close their files before every
exit, `LoutIO.CloseAll`); upstream bugs 78 and 79 are fixed, and
every fixed bug that shows has a test, or says why it has none,
with 9 new cases, 168 in all;
`docs/user/differences.md` is complete; passing on Fedora and the six
BSD hosts.
Phase 14.1, PDF parity, the native part, is done (2026-12-03): in
PDF, mirrors, links, font widths and descriptors (every font),
JPEG and PNG for `@IncludeGraphic` (`LoutPDFImage`, inflating
through `LoutDeflate`) and textures as tiling patterns
(`LoutPDFTexture`, a small evaluator of coltex's PostScript), always
on (decision 19); new warnings 50.5 to 50.9; cases made by polout
with `make polcase` and marked `differs` (`tools/mkpolcase`), 177 in
all; the manuals' PDF renders as the reference's, page for page, but
where polout draws what lout leaves out; passing on Fedora and the six
BSD hosts with poc 0.17.0, 2026-12-04.
Phase 14.2, PDF parity for `@Graphic`, is done (2026-12-04): in
PDF, a PostScript interpreter (`LoutPS`, with `LoutPDFDevice` turning
its painting into PDF) runs the prologue, the packages' `.lpg` files,
every `@Graphic` and EPS files; `@BackEnd @Case` takes its PostScript
branch under `-PDF` (decision 22); EPS the interpreter can't run goes
through `gs -sDEVICE=pdfwrite` when gs is on `PATH`, as a form XObject
(`LoutPDFForm`), else warning 50.4 (decision 23); textures are drawn
by the interpreter (`LoutPDFTexture` is gone); each page's
dictionaries are restored at its end, as `pgsave restore` restores
them; upstream bugs 80 to 82 and `@Outline` are fixed. The slides,
design and expert manuals' PDF renders as the reference's PostScript,
page for page, and the User's Guide's but for three pages that
ghostscript draws a pixel apart (PLAN.md 14.2, step 6). Interpreter
arithmetic rounds each operation to a float, so that i386's x87 gives
SSE's results. 193 cases; `make valgrind` clean; passing on Fedora and
the six BSD hosts, where the cases that need gs 10.06.0 are skipped.
Phase 14.3, OpenType and TrueType fonts, is done (2026-12-04): a
`@FontDef` whose `@Metrics` ends in `.otf` or `.ttf` reads the font
file in place of an AFM file (decision 24): widths, bounding boxes,
`GPOS` or `kern` kerning and `liga` ligatures, through modules that
import nothing of Lout's (`OpenType`, `OpenTypeCff`,
`OpenTypeSubset`, `OpenTypePS`, `OpenTypeAgl`; decision 27), which
since 2026-12-07 are pofonts', a library shared with poroff (decision
45; below). PDF
embeds subsets that keep glyph ids as `FontFile2` and `FontFile3`;
PostScript embeds them as Type 42 and FontType 2 (`LoutPSFonts`),
holding its output in a temporary file until the fonts are known
(decisions 25, 26); fonts' `fsType` is not acted on (decision 28).
The oracle is the reference with AFM files fontforge writes
(`tools/mkafm`, `tools/otfref`). `docs/user/fonts.md` is the user's
guide. 204 cases; `make valgrind` clean; passing on Fedora and the six
BSD hosts.
Phase 14.4, UTF-8 input, is done (2026-12-04): under `-8`, polout's
own option (decision 29), the document's files are read as UTF-8
(error 2.50 for a bad sequence) and the library's as bytes
(decision 32); a word is turned into its font's codes when it is set
(`LoutFonts.Turn`), by the font's mapping and the AGL, a character
with no code being a space with warning 37.80 (decision 33), and a
quoted `\ddd` over 127 being a font code (decision 34). What leaves a
run is UTF-8 (`LoutText`): database files and cross-reference keys,
messages and plain text (decision 31); PDF document information
above Latin-1 is UTF-16BE. The four manuals under `-8` write the same
PostScript and PDF as without it, and the same plain text but for
Symbol's characters; `docs/user/utf8.md` is the user's guide.
209 cases; `make valgrind` clean; passing on Fedora and the six BSD
hosts.
Phase 14.5, any glyph, is done (2026-12-04): under `-8` a character
with no code in its font's mapping, but a glyph in the font, is set
from that glyph, its word going whole onto a page of the face, a
font polout makes whose codes from 128 are given as words need them
(decision 35; `LoutGlyphs`, page mappings in `LoutMaps`); AFM fonts
by glyph name through the whole AGL, OpenType by `cmap` (decision
36); a page word hyphenated in its patterns' encoding (decision 37);
case partners from pounicode, for `@S` (decision 38); a word too big
for one page split across pages (the user's choice), new warning
37.81 where one cannot be.
216 cases; `make valgrind` clean; passing on Fedora and the six BSD
hosts.
After Phase 14.5 (2026-12-04, the user's choices): `-z` keeps its
name, and characters after it are usage message 1.36 (the case
`option-z-extra`; 217 cases, passing `make test` on Fedora); message
catalogues are not to be done; modules shared with poroff wait until
another program needs them.
PDF bookmarks (decision 39, 2026-12-04, the user's choices): a new
primitive, `level @Bookmark title`, and one edit to dsf, so that
every heading has a nested bookmark, in PDF as `/Outlines`, in
PostScript as pdfmarks; 12 cases with headings remade by polout
(`differs`) and 6 new, 224 in all, upstream bug 83 fixed, passing `make test` on Fedora and the six BSD hosts (2026-12-05);
`docs/user/bookmarks.md` is the user's guide.
Lout's manuals (decision 40, 2026-12-05, the user's choices): upstream's
`doc/` in `manuals/`, set in PDF by `make manuals`, installed by
`make install-manuals`, and attached to each release.
Phase 14.6, Oberon-2 and Ada 2022 in poprg2lout, is done
(2026-12-05; decision 41): `-lAda` and `-lOberon` (`PrgExtra`, with
new scanner fields in `PrgTokens`), the packages `ada` and `oberon`
(`@Ada`, `@Oberon`), and nested Haskell comments;
`docs/user/programs.md` is the user's guide. 232 cases; `make
valgrind` clean; passing on Fedora and the six BSD hosts.
Polout bug 3 (2026-12-05): `RotateSize` rounds each operation to
a double, so that `@Rotate` sizes on i386 are those of hosts with
SSE; with it, lout's manuals set on OpenBSD i386 are the same as Fedora's
(case `rotate-arrows`, 225 cases).
Polout bug 4 (2026-12-05): `@Bookmark`'s copy of a heading's title
dropped its messages by holding them in an error block, which has room
for twenty, so a book with sub-subsections ended its first run with
"too many error messages"; its messages are now dropped by
`LoutDiag.Silence` (case `bookmark-subsubsection`, 233 cases, passing
`make test` on Fedora and the six BSD hosts).
Phase 14.7, a straight quote, is done (2026-12-05; decision 42):
under `-8`, `@Char name` reaches any glyph the font has by that
name, through a page (`LoutFonts.GlyphChar`), a glyph whose name's
character is below 128 or missing standing on a page for a glyph
rune (`LoutMaps.glyphRunes`, shown as its name's character by
`LoutMaps.Shown`); poprg2lout's `-q` writes `'` and `` ` `` as
`@Char quotesingle` and `@Char grave`, and the program packages'
`straightquotes` option passes it. 239 cases; `make test` and `make
valgrind` pass on Fedora, and `gmake test` on the six BSD hosts.
After 0.3.0 (2026-12-05; decision 44): `SOURCE_DATE_EPOCH`, `--help`
and `--version`, as lout's GitHub fork has them (cases `epoch-ps`,
`epoch-pdf`, `option-help`, `option-version`); 245 cases, passing
`make test` and `make valgrind` on Fedora, and `gmake test` on the six
BSD hosts.
Upstream bugs 84 and 85 (2026-12-05, found by the podoc session): an
`@HSpan` or `@VSpan` out of place, as in `@Tbl` without its
`@SysInclude`, is the empty object warning 12.15 says, where lout
asserts; the word that replaces a deleted `@StartHSpan` is not
underlined (cases `span-out-of-place`, `start-hspan-not-in-column`);
247 cases, passing `make test` and `make valgrind` on Fedora, and
`gmake test` on the six BSD hosts.
Polout bugs 5 and 6 (2026-12-09, found setting the User's Guide in
Optima): in PDF, a word after a `Q` was coded for an OpenType font
set inside its `q`; a string texture's font, direct in its pattern,
made poppler rebuild the file (cases `otf-pdf-font-after-q`,
`pdf-texture-string-font`); 249 cases, passing `make test` and
`make valgrind` on Fedora with poc 0.19.0, polibz installed again for
it, and `gmake test` on the six BSD hosts (243 cases, 6 skipped),
whose libraries poc 0.19.0 wrote.
Decision 46 (2026-12-09, the user's choices, after a sweep of Fedora's
fonts with `tools/mkfontdefs`): in a font file a glyph shared by
several codes is each one's, and a font's ligatures have no limit
(upstream bug 86, errors 37.2 and 37.73 gone); cases
`otf-shared-glyph`, `otf-pdf-shared-glyph`, with
`test/fonts/PoloutTestShared.ttf` (`tools/mksharedfont`); 251 cases,
passing `make test` and `make valgrind` on Fedora with poc 0.19.0, and
`gmake test` on the six BSD hosts (245 cases, 6 skipped).
Upstream bug 87 (2026-12-09): a character the font lacks borrows its
unaccented form's metrics only if the font has that form, else it is
a space with warning 37.60 (case `afm-unaccented-missing`); 252
cases, passing `make test` and `make valgrind` on Fedora, and `gmake
test` on the six BSD hosts (246 cases, 6 skipped).
Decision 51 (2026-12-17, the user's choices, after pofonts' Phase 2):
a font file's PostScript name is pofonts' `OpenType.PostScriptName`,
the first the specification allows, in place of polout's own; a
CID-keyed CFF font is embedded in PostScript, as a CIDFont under a
FontType 3 font (`OpenTypePS.CidType3`, pofonts' Phase 3), where it
was warning 49.24 (cases `otf-cid`, `otf-pdf-cid`,
`otf-postscript-name`, with fonts from `tools/mkcidfont`); 255 cases,
passing `make test` and `make valgrind` on Fedora, and `gmake test` on
the five x86 BSD hosts (249 cases, 6 skipped).
Polout bug 7 (2026-12-17): the PostScript interpreter that draws
`@Graphic` in PDF has `glyphshow`, showing a glyph by its code in the
font's mapping, else, in an OpenType or TrueType font, by its glyph id
(cases `pdf-glyphshow`, `otf-pdf-glyphshow`); pofonts has a test of
`OpenTypePS` (`OpenTypePSTest`, its Phase 3); 257 cases, passing
`make test` and `make valgrind` on Fedora, and `gmake test` (with
pofonts' own) on the five x86 BSD hosts (251
cases, 6 skipped).
Upstream bug 88 is fixed (2026-12-23): a locale whose collation can't be
set, as every UTF-8 locale on NetBSD, is warned of and the run goes on
(case `locale-missing`); 258 cases, passing `make test` on Fedora, and
`gmake test` on the five x86 BSD hosts (252 cases, 6 skipped).
Copies of a word share its text (2026-12-23): `CopyObject` made over
40% of all allocations, copying words' texts. A module that changes, in
place, the text of a word it did not just make calls `LoutList.Own`
first, also when it does so through a pointer (`s := w.text`). An
`Object` node stays under 512 bytes with the heap's header (a test in
`LoutListTest`), beyond which poc's heap searches for a free block. The
User's Guide takes about a fifth less time in PostScript, a seventh in
PDF, with the same output, as have all the manuals; cases
`copied-word`, `copied-word-pdf`, `copied-word-plain`; 261 cases,
passing `make test` and `make valgrind` on Fedora, and `gmake test` on
the six BSD hosts (255 cases, 6 skipped), all with poc 0.23.0.
The version strings say that the programs are ports (2026-12-24,
decision 6): "(ported from Basser Lout 3.41)" and "(ported from prg2lout
2.5)"; still 261 cases, passing `make test` on Fedora, `make valgrind`'s
checks there (its cases run in ten parts at once, by a script), and
`gmake test` on the six BSD hosts (255 cases, 6 skipped), all at 122e9ec.
Decisions 1–46, 51 and 52 are answered; 47 (bidirectional text, Phase 14.8),
48 (Hebrew and Arabic, Phase 14.9), 49 (Chinese, Japanese and Korean,
Phase 14.10) and 50 (vertical text, Phase 14.11) are open
(2026-12-09).
The zlib binding, polibz (decision 13), is a project of its own
(<https://github.com/tkurtbond/polibz>). It passes its tests on Fedora (with
valgrind) and the six BSD hosts, and is installed for `-OC` on all
seven. pounix, Ropes, podatetime and polibz are installed for `-OC`
on Fedora and the six hosts: a program importing a module of each
built and ran on all seven with poc 0.15.0 (39d2137), 2026-11-23.
On the six hosts they were installed again with poc 0.16.0 (with
argparser, which ropes' tests use), 2026-12-03.
With poc 0.16.0 (8f7c2ec1), on all seven since 2026-12-03, a clean
build passes `make test` (63 of 63 cases) on Fedora and the six hosts,
2026-12-03. poc 0.16.0 no longer takes `-trap-heap-exhausted`, and it
refuses a library that another version of poc installed, so each
library must be installed again when poc changes.
With poc 0.17.0 (5927bcaa), on all seven since 2026-12-04, pounix,
argparser, Ropes, podatetime and polibz were installed again on Fedora
(by the poc release) and on the six hosts, and polout passes
`make test` on all seven, 2026-12-04. A library tree copied to a host
must leave out its build directories (`build`, `poc-build`), whose
stamps make `install` skip the build.
pofonts is installed for `-OC` on Fedora and the six hosts since
2026-12-07 (8088433), and polout (cfd2eaa) passes `make test` with it
on all seven (poc 0.17.0).

## Sibling projects

Most conventions here come from the sibling Oberon projects,
checked out beside this one (`../poroff` and so on). Read their `AGENTS.md` before redesigning anything
they already settled:

- **poroff**: the closest model, a port of heirloom troff and its
  preprocessors. Its harness (`tools/runcases`, `mkcase`, `compare`,
  `normalize`, `reffix`), its PLAN.md's form, its decisions on
  exactness and on bugs in the C (decisions 2, 9, 10, 11), and its
  research's notes on porting C by meaning. Its AFM reader (its
  Phase 5.2, not begun on 2026-11-23) may later be shared.
- **podoc**: a program rather than a library: its case tests,
  `GNUmakefile`, and halt codes from 100.
- **pounix**: processes and files (`UnixProcesses`, `UnixFiles`), for
  `@Filter`, `@IncludeGraphic` of compressed files, `-S`/`-U`, and
  removing and renaming files.
- **Ropes**: strings with no fixed bound (file names, search paths,
  messages built from pieces).
- **pounicode**: `Utf8`, `Unicode`, `Utf8Strings`, `Utf8Files`, if
  decision 3 brings UTF-8 input.
- **podatetime**: dates for `@Moment` and the PostScript and PDF
  creation dates.
- **polibtls**: the fullest notes on testing on the BSD hosts, and,
  with **polibfyaml**, the model for a library binding a C library.
- **polibz**: the zlib binding (decision 13), for compressed PDF.
- **pofonts**: the OpenType, TrueType and CFF modules (decision 45),
  moved there from here on 2026-12-07 and shared with poroff. Change
  them there, `make install` there, then run polout's tests here.
  polout's rules on them (latn else DFLT, kerns summed, boxes from
  the charstrings, glyphs by name) are its own module,
  `LoutOpenType`, whose font record extends the library's; the other
  modules import it as `OT`. `OpenTypeTest`, of those rules, stays here;
  `OpenTypeSubsetTest` moved with the modules. The tools that make the
  test fonts (`tools/mktestfonts`, `mkcfftest`, `mkbadfont`, `mkafm`)
  are still here; `tools/mkglyphlist` moved.

## Reference material

| What | Where |
|---|---|
| Upstream source (the C being ported) | Jeffrey Kingston's own Lout 3.41 of June 2023, a tarball (no version control), `lout-2023_06_19`. Downloaded from his page <http://jeffreykingston.id.au/lout/>, as <http://jeffreykingston.id.au/lout/lout-3.41.tar.gz>; savannah's releases stop at 3.40 |
| William Bader's fork (not the reference) | <https://github.com/william8000/lout>, 3.43.5 at c8caec6 (2026-10-30). Its own "3.41" (2020) is 3.40 with two CVE fixes, not Kingston's; it merged Kingston's June 2023 changes later. What it changes, and what that means for polout, is [docs/developer/lout-github-fork.md](docs/developer/lout-github-fork.md), summed up in PLAN.md's "Lout after 3.41". Lout's project page, which the fork points to, is <http://savannah.nongnu.org/projects/lout> |
| The reference build | `REFERENCE` in `local.mk` names its `bin`: `bin/lout`, `bin/prg2lout`, data in `lout.lib/` (`include`, `data`, `font`, `maps`, `hyph`, `locale`), `lout.man/`, `lout.doc/`. Not on `PATH`; Fedora's own `lout` package is a different build |
| The compressing reference | `REFERENCEZ` in `local.mk` names its `bin`: `lout` and `prg2lout` built with `PDF_COMPRESSION = 1` and linked with the system's `libz.so.1` (zlib-ng-compat), using 3.41's `lout.lib` (PLAN.md, decision 8) |
| Lout's manuals | `lout.doc/` above: `design/lout-design.pdf` (the design paper), `expert/lout-expert.pdf` (the language), `user/lout-user.pdf` (the packages), `slides/lout-slides.pdf`, each with its Lout source and `outfile.ps`. The installed sources hold the leftovers of runs (`lout.li`, `.ld` files); the corpus uses `manuals/`, a copy of the upstream tree's pristine `doc/`, instead |
| poc | 0.23.0; Peaseblossom's `doc/users-guide.md`, `reference-guide.md` |
| Oberon-2 report | H. Moessenboeck and N. Wirth, "The Programming Language Oberon-2" |

Both reference programs say they are older than they are: `lout -V`
prints "Basser Lout Version 3.40 (June 2013)" (`LOUT_VERSION` in
`externs.h` was not changed for 3.41), and `prg2lout -V` prints
"prg2lout Version 2.5 (November 2006)". `lout -V` also prints the time
it was compiled. The reference was built with lout's makefile as
shipped (`OSUNIX`, `CHARIN = 1`, `USELOC = 1`, `COLLATE = 1`,
`PDF_COMPRESSION = 0`, debugging off) and `PREFIX` set to the install
directory. The compressing reference differs only in
`PDF_COMPRESSION = 1` and `ZLIB = -lz`; the upstream tree's makefile
now holds those, with the original kept as `makefile.orig`, so the
`.o` files and `lout` in the tree are the compressing build. Its
unused `zlib/` directory is zlib 1.4, fetched first. polout says its
own version where these say theirs (decision 6). Checked 2026-11-23.

## Build

A `GNUmakefile` on poroff's and podoc's model (its first comment
says the rest): `make` builds each `src/<program>.Mod` (`polout`,
`poprg2lout`, lower case; the other modules `Lout...` and `Prg...`)
into `build/bin`, with poc finding the other modules from their
imports. Also `make test`, `make lib` (the build tree's library, for
the cases), `make clean`, `make install`, `make uninstall`,
`make polcase NAME=...` (a case's expected files made by polout),
`make manuals` and `make install-manuals` (lout's four manuals in PDF,
in `build/manuals`, installed in `$(PREFIX)/share/doc/polout`;
decision 40),
needing the reference (`REFERENCE`, `REFERENCEZ`), `make compare` and
`make case NAME=...`, and `make valgrind` (the unit tests and the
cases under memcheck, with leaks and open descriptors checked;
PLAN.md, "Testing").
`POC` comes from `PATH`, output goes under `build/`, the makefile has
`.NOTPARALLEL`, leaves `POC_LIBRARY_PATH` unexported, runs everything
with `LC_ALL=C` and without `LOUTLIB` or `POLOUTLIB`, and takes
libraries from `POCLIBDIR` (`~/.local/lib/poc`). Programs are built
with `-OC` (decision 5) and `-lto`, and with
`-opt 2` on 32-bit x86, where poc's default is 0.

Where polout finds its library is compiled in, in `LoutConfig`,
which `tools/mkconfig` writes: one for the build tree
(`build/lib/polout`), one for `$(LIBDIR)` (`$(PREFIX)/lib/polout`),
and `make install` installs programs built with the second. The
library is `data/` installed as upstream's makefile installs
`lout.lib`, ending with the initializing run (`polout -x`).

PDF compression links zlib through polibz (decisions 8 and 13): on
Fedora zlib-ng's compatible library (`zlib-ng-compat-devel`), on the
BSDs their base system's.

`data/` is upstream's library sources and must stay so, but for the
26 `"poprg2lout -r -l..."` command words of decision 12 and
`include/dsf`'s `@HeadingBookmark` of decision 39, and the Oberon-2
and Ada packages of decision 41 (`oberon`, `oberonf`, `ada`, `adaf`,
and their lines in `include/README`), and the `straightquotes`
option of decision 42 in the 14 program packages but `podf`: never
edit it
otherwise, and never write generated files (`.li`, `.lp`) into it.

`manuals/` is upstream's `doc/` without its three `outfile.ps`
(decision 40), and must stay so: never edit it, and never run lout or
polout in it, since a run leaves `lout.li` and `.ld` files beside its
input. `make manuals` and the corpus run them in copies. Its
`README` holds Kingston's permission to copy and modify the manuals
if his authorship is acknowledged.

## Test

PLAN.md, "Testing", has the details. In short:

- `make test` runs the unit tests (`test/<Name>Test.Mod`, printing
  `ok   - `/`FAIL - `) and the case tests (`test/cases/<name>/`, one
  directory per case, since a Lout run reads and writes several files)
  through `tools/runcases`. It needs no reference and runs on every
  host.
- `make case NAME=...` makes a case's expected files with the
  reference (`tools/mkcase`). `make polcase NAME=...` makes them
  with polout (`tools/mkpolcase`), for a case whose `differs` file
  says why the reference can't (a deliberate difference, such as
  Phase 14.1's PDF); such results are checked by hand first.
- `make compare` runs polout and the reference over `test/corpus.txt`
  (lout's own manuals in PostScript, plain text and PDF, later the
  packages' examples), each with enough runs that the cross
  references settle, and keeps outputs and diffs in `build/compare`
  (`tools/compare`). PDF is compared with the compressing reference,
  and polout's PDF is checked with `qpdf --check`. The whole corpus
  takes about 2 minutes, most of it the User's Guide.
- `tools/normalize` changes only the dates, times, paths, version
  strings, PDF offsets and the program's name in messages, which
  differ between runs, builds or programs.
- Never run lout or polout in a case's own directory: what a run
  leaves there becomes an input of the case.

A difference from the reference is a bug until the user agrees it is
deliberate, and then it is listed in `docs/user/differences.md` with
its test.

## Making a release

A release is a signed tag, `vx.y.z`, and a GitHub release with the
source tarball, `polout-x.y.z.tar.gz` (HEAD's tracked files and
`COMMIT`), lout's four manuals set by polout (`lout-slides.pdf`,
`lout-design.pdf`, `lout-expert.pdf`, `lout-user.pdf`; decision 40),
`SHA256SUMS` (their SHA-256 sums) and `SHA256SUMS.asc` (that file
signed with gpg). The version is in `src/LoutCommand.Mod` and
`src/poprg2lout.Mod`; `NEWS.md` has a section for each release,
`## x.y.z (yyyy-mm-dd)`, newest first. On the model of ArgParser's and
Peaseblossom's. To release:

1. Write its section in `NEWS.md`, under `## Unreleased` (`git log
   v<last>..`), then `make set-version NEW=x.y.z`, which gives that
   heading the version and the date.
2. `make test`, `make valgrind` and `make compare` on Fedora, and the
   BSD hosts (below).
3. Commit ("polout x.y.z") and push.
4. `make distcheck`, then `make dist-sign`. `make dist` refuses a
   working tree that differs from HEAD, versions that differ between
   the two programs, a `NEWS.md` without the version's section, and a
   tag `vx.y.z` on another commit. Each run writes a new tarball, so
   sign and publish the one `distcheck` checked. `make dist` makes the
   manuals' PDFs too (`make manuals`), and distcheck sets them again
   from the tarball and checks them with `qpdf`.
5. Tag, signed, and push the tag: `git tag -s vx.y.z -m "polout
   x.y.z"`, `git tag -v vx.y.z`, `git push origin vx.y.z`.
6. Publish: `gh release create vx.y.z
   build/dist/{polout-x.y.z.tar.gz,lout-*.pdf,SHA256SUMS,SHA256SUMS.asc} --title
   "polout x.y.z" --notes-file <notes>`, the notes being `NEWS.md`'s
   section, without its decision and bug numbers and test names, and how
   to build and verify (README.md).

gpg asks for the key's passphrase for the tag and the signature; in a
terminal, with `GPG_TTY=$(tty)`. `GPG_KEY` names a key other than the
default for `make dist-sign`.

## The machines

The main development and test machine is **Fedora** 44 on x86-64: poc, valgrind, the reference build, ghostscript (`gs`,
`ps2pdf`), poppler-utils (`pdftotext`, `pdfinfo`) and qpdf (12.3.2).

### Testing on the BSD hosts

`AGENTS.local.md`, if it is there, says how to reach the hosts and where
things are on the development machine: read it. It is not in git, and what
it names stays out of the tracked files.

The hosts are poroff's: FreeBSD 15.1 amd64, FreeBSD
15.1 arm64, NetBSD 11.0 amd64, NetBSD 11.0 i386,
OpenBSD 7.9 amd64 and OpenBSD 7.9 i386. Each has
poc, gmake and git. Whether each has a lout package has not been
checked; it is only needed for looking at a difference by hand.

Log in by `ssh <host>`. Put `/usr/pkg/bin:/usr/local/bin` on `PATH` and
use `gmake`. Copy the working tree there (`tar` without `build/` and
`.git`) into a directory under `~/tmp`, run `gmake test`, judge by
make's exit status and by counting `FAIL` and `assertion failed` lines,
and remove it all when done. Never work in a checkout on a host.
poroff's AGENTS.md has the loop that does all six at once. Each host
needs the libraries polout uses installed for `-OC` in
`~/.local/lib/poc`. Exact comparisons are made on Fedora only, against
the reference build. On the BSDs polout runs only its own committed
expected outputs.

## Conventions

- **Claim only what has been verified**, here and in PLAN.md, with the
  date and the version that showed it.
- **Throwaway work goes in a directory for the session**, outside the
  repository, removed when done.
- **Nothing tracked names a person's machine**: no home directories or
  other local paths, no host names. `git grep` for them before a commit. A
  machine is called by its system; a tool takes other trees from its
  arguments, the environment or `local.mk`.
  A Lout run writes beside its input (`lout.li`, `*.ld`, `*.li`,
  `lout.eps`, filter files), so tests and comparisons run in copies,
  never in `lout.doc` or `lout.lib`.
- **Port by meaning, not by line.** Each module says in its first
  comment which C files and functions it comes from, and gives the GPL
  header (decision 1). Follow the research's mappings (the object
  graph, the node types, the style records, diagnostics). Where the C
  is unclear, read it until it is clear and write down what it does.
  Don't guess.
- **Programmer errors halt** with the codes in PLAN.md, "Halt codes"
  (from 100), listed below as they are assigned. Bad input never halts.
  It gets the C's diagnostic, with the same message number.
- **Bugs in the C are fixed, not kept**, memory bugs and others alike
  (decision 9), without asking first. Each fix that shows in output
  is recorded in PLAN.md and `docs/user/differences.md`, with a test.
  Behaviour that is only odd, where it is not clear upstream is
  wrong, is raised with the user one case at a time; what the user
  chooses to keep is documented in [HUH.md](HUH.md).
- **Bugs in polout's own code** found after the phase that wrote it
  are recorded in
  [docs/developer/POLOUT-BUGS.md](docs/developer/POLOUT-BUGS.md),
  numbered, with cause, fix and case.
- **Comments explain why.**
- **Record decisions and findings in PLAN.md as they happen**,
  including the upstream bugs found and whether polout reproduces each.
- **Commit only when asked.** Commit messages are short and say why.

## Halt codes

The runtime uses 10 to 20 and the po* libraries 61
to 99, so polout's start at 100.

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
