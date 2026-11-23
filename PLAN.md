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

Each phase ends with its tests passing on atla, under valgrind where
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
- **The reference** is lout 3.41 built on atla in
  `/usr/local/sw/versions/lout/3.41` with the makefile's shipped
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
     `$(PREFIX)/bin`, with `PREFIX` defaulting to `~/.local/polout`.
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
   keeps upstream's form and credits it, for example "polout Version
   0.1.0 (Basser Lout 3.41)"; the exact text is settled with the
   user in Phase 2, when `-V` is written. `tools/normalize` replaces
   both programs' version strings in these fixed places with one
   token, so comparisons hold. The version numbers start at 0.1.0 and
   are kept in one module each.
7. **poprg2lout** (open). Recommended: in scope, ported after
   polout's filters work (Phase 12). Stand-alone tests may come
   earlier.
8. **PDF compression** (decided 2026-11-23): **on**, as lout built
   with `PDF_COMPRESSION = 1`: page streams are deflated at
   `Z_DEFAULT_COMPRESSION` and marked `/FlateDecode`, through the
   zlib binding polibz (decision 13), linked with the system's zlib.
   - **Which zlib** (checked 2026-11-23): atla has only zlib-ng's
     compatible library (`zlib-ng-compat` 2.3.3, whose `zlib.h` says
     "1.3.1.zlib-ng"); Fedora 44 packages no zlib itself. The BSDs'
     base systems have zlib 1.3.2 (FreeBSD 15.1, OpenBSD 7.9) and
     1.3.1 (NetBSD 11.0). zlib 1.4 (released 2026-11-05) is packaged
     nowhere.
   - **Deflate's bytes depend on the library**: on the slides, zlib
     1.4 and zlib-ng 2.3.3 gave PDFs of 55,057 and 55,201 bytes with
     the same text (2026-11-23). So compressed PDF is compared byte
     for byte only on atla, where polout and the reference load the
     same `libz.so.1`.
   - **The compressing reference** (built 2026-11-23, by the user's
     decision): the upstream tree's makefile was changed to
     `PDF_COMPRESSION = 1` and `ZLIB = -lz` (the original is kept as
     `makefile.orig`), built with `PREFIX` set to the reference's, and
     its `lout` and `prg2lout` installed in
     `/usr/local/sw/versions/lout/3.41-zlib/bin`. They use the
     3.41 reference's library. Two runs of it and a test build linked
     the same way gave the same PDF but for its date. (zlib 1.4 was
     first fetched, verified by its signature, and unpacked in the
     tree as `zlib/`; the reference no longer uses it.)
   - **Committed PDF cases**, which run on every host, need
     uncompressed output. polout gets an option to turn compression
     off (named in Phase 11; the C turns it off only in debug mode),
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
    **polibz** (`~/Repos/Oberon/polibz`), binding the standard zlib
    API (`zlib.h`, linked `-lz`), on polibtls's and polibfyaml's
    model. It deflates and inflates, in zlib, raw and gzip formats,
    and computes Adler-32 and CRC-32.
    - Worth a library because polout needs zlib in more than one
      place once the later work comes: page streams now, then PNG
      images and embedded fonts (the research, "Beyond the port"),
      and other projects can use it.
    - The standard API, not zlib-ng's native one (`zlib-ng.h`, `zng_`
      names), because it is the one every host has: atla's zlib-ng
      through its compatible library, the BSDs' base zlib. OpenBSD
      7.9 has no zlib-ng package (checked 2026-11-23).
    - polout's PDF back end reaches it through one module
      (`LoutDeflate`).
    - State, 2026-11-23: written, and `make test` (105 checks, 9 halt
      tests, an example) and `make valgrind` pass on atla (poc 0.15.0,
      zlib-ng-compat 2.3.3); `gmake test` passes on the six BSD hosts
      against their base zlib; installed in `~/.local/lib/poc` on all
      seven. Its own PLAN.md has the design and findings.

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
- **Diagnostics** are built in pieces (`LoutDiag.Begin(set, num,
  kind, pos)`, `Str`, `Int`, `End`), keeping the C's set and number
  for each message. A fatal error ends the run with status 1 and
  never halts.
- **Words** are `POINTER TO ARRAY OF CHAR`. The C's fixed limits are
  kept only where a message shows them.
- **Floating point** is computed with `REAL` wherever the C uses
  `float`, and formatted as Phase 1.3 decides.
- **One C part** (`LoutLibc.c`) for what neither poc's runtime nor
  the libraries provide. Candidates are `snprintf` for reals,
  `strcoll`, `qsort` (if needed for its order) and `sscanf("%f")`.
  zlib comes through its own binding (decision 13).
- **Room for what comes after the port.** The port keeps upstream's
  behaviour, but these choices keep Phase 14 open (the research,
  "Beyond the port"):
  - **Characters are reached through one module** (`LoutChars`):
    character classes, case, accents and the LCM maps. Nothing else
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

None assigned yet.

## Testing

- **Case tests.** Each case is a directory
  `test/cases/<name>/`, holding:
  - its input files;
  - `args`, the command line after the program's name;
  - optionally `runs`, the number of runs (default 1);
  - the expected `out`, `err` and `status` of the last run (left out
    when empty or 0);
  - `files/`, the files the runs leave that are compared (`lout.li`,
    `*.ld`, `*.li`).

  `tools/runcase` copies the case to `build/cases/<name>`, runs it
  there with standard input from `/dev/null`, normalizes and compares.
  Expected files are made by the reference with the same
  `tools/runcase` (`tools/mkcase`, or `make case NAME=<name>`), and
  are committed, so `make test` needs no reference and runs on every
  host. An empty `differs` file marks a case showing a deliberate
  difference (decision 2): its expected files are polout's, checked by
  hand, and `mkcase` refuses to remake them.
- **Locale and names.** Every test runs with `LC_ALL=C` unless the
  case says otherwise (collation cases use a UTF-8 locale), and
  `LOUTLIB` and `POLOUTLIB` are unset. The reference is run as
  `lout` and polout as `polout`, each by its bare name from `PATH`.
- **Normalizing** (`tools/normalize`), applied to everything compared:
  - the `%%CreationDate:` line and the PDF `/CreationDate`;
  - the library directory in paths;
  - `-V`'s compile time;
  - the program's name where the C writes it literally (decision 12),
    in the reference's messages and usage;
  - the version strings, in `-V`, `%%Creator:`, `/Creator` and
    `/Producer` (decision 6). A PDF's byte offsets in its `xref`
    table shift with the string's length, so the PDF is compared
    after normalizing and recomputing the offsets, or with the
    version strings padded to the same length; Phase 1.2 chooses.

  PDF cases committed for every host run with compression off
  (decision 8); compressed PDF is compared on atla only, against the
  reference built with compression.

  Dates printed by `@Date` and `@Moment` are not normalized. Cases
  avoid them, and the corpus runs the reference and polout in the same
  minute and treats a date-only difference as a known cause. Phase 1.2
  measures how often that happens.
- **Unit tests** for modules with logic worth testing alone (lists,
  the symbol table, AFM reading, hyphenation, real formatting):
  `test/<Name>Test.Mod`, printing `ok   - ` and `FAIL - `, as in the
  sibling projects.
- **`make compare`** runs on atla only, where the reference is. It
  runs polout and the reference side by side over a corpus too large
  to commit as expected files:
  - the four manuals in `lout.doc`;
  - each of them through `-p`, `-PDF` and `-EPS` where that makes
    sense;
  - the examples gathered from the User's Guide.

  `test/corpus.txt` has a line `<dir> <runs> <args>` for each run. Each
  run happens in a fresh copy, under `build/compare`, where the
  outputs and diffs are kept.
- **Checking pages by eye.** `ps2pdf` and `pdftotext`, or `gs`, render
  both sides when a difference has to be understood.
- **`make valgrind`** runs the case tests under memcheck with the
  sibling projects' `poc-gc.supp`.
- **The BSD hosts** run `gmake test` at the end of each phase from
  Phase 4 on (AGENTS.md, "Testing on the BSD hosts").

## Phase 1: The repository, the harness and the spikes

### Phase 1.1: Repository files and the build

- `README.md`, `AGENTS.md`, `PLAN.md` and the research (done
  2026-11-23).
- `COPYING` (decision 1) and `.gitignore` (`build/`).
- `GNUmakefile` on poroff's model: `make`, `make test`, `make clean`,
  `make install`, `make uninstall`, `POC` from `PATH`, `.NOTPARALLEL`,
  `POC_LIBRARY_PATH` unexported.
- `data/`: upstream's `lout.lib` sources (not the generated `.li` and
  `.lp` files), as decision 4 says, with `prg2lout` changed to
  `poprg2lout` where the packages run it (decision 12).
- Check that the libraries used (pounix, Ropes, podatetime) are
  installed for `-OC` on atla and the six BSD hosts, and record it
  in AGENTS.md. zlib's version on each host is known (decision 8).
- polibz, the zlib binding (decision 13), built and tested on atla
  and the six hosts (done 2026-11-23) and installed in `~/.local/lib/poc` before
  Phase 11 needs it.

### Phase 1.2: The reference and the harness

- `REFERENCE` (default `/usr/local/sw/versions/lout/3.41/bin`) in the
  makefile.
- `REFERENCEZ` (default `/usr/local/sw/versions/lout/3.41-zlib/bin`),
  the compressing reference (decision 8; built 2026-11-23).
- `tools/runcase`, `tools/runcases`, `tools/mkcase`,
  `tools/normalize`, `tools/compare`.
- Prove the harness with the reference on both sides, and with a fake
  that differs.
- Measure the manuals:
  - how many runs each needs to settle;
  - whether `@Date` shows in their output;
  - how long each run takes with the reference.

### Phase 1.3: Spikes for the risks

Each spike is a throwaway program under `/usr/local/sw/tmp`. The
result is written here.

- **Reals.** Format every `%.2f`, `%.3f` and `%.4f` value the
  reference writes for the corpus with `RealDigits.Fixed` and with
  `snprintf` through a C part, from the same `REAL`. Count the
  differences.
- **Sorting.** Check whether any two lines of the corpus's `.li` and
  sorted `.ld` files compare equal. If any do, check whether a stable
  sort gives glibc `qsort`'s order.
- **The node graph.** Build `Node` and its extensions, `LoutList`,
  and a toy `Manifest` that `CASE`s on kinds. Compile under `-OC
  -lto`, and measure allocation of a few million nodes against the
  C's allocator.
- **Hooks and module size.** A skeleton of the layers with
  `LoutHooks`, to show poc's handling of one large galley module
  (about 6,000 lines from z18–z22).
- **Running a filter.** `system()`'s semantics through pounix
  (`/bin/sh -c`, exit status, the files left).

## Phase 2: Foundations

- **Diagnostics** (`LoutDiag`, from z28): the message builder, the
  two formats (`-a`), file banners, error blocks, `-e`, and fatal exit
  with status 1.
- **Strings and words** (z39): string utilities, number formatting,
  and the C part.
- **The node graph** (`LoutNodes`, `LoutList`, from `externs.h` and
  z07 and z31): kinds, layouts, list operations, `MakeWord`,
  `CopyObject`, `DisposeObject`.
- **Files and positions** (z03): file numbers, search paths, file
  positions, the `@Include` rules (including the 3.27 rule on
  including a file twice).
- **Command line** (z01's parsing only): every option, with the C's
  messages and usage text. `-V` and `-u` match the reference's output.

## Phase 3: Reading Lout

- **The lexical analyser** (z02): character classes, `@` as a
  letter, longest-match delimiters, the include stack, `@Verbatim`
  and `@RawVerbatim`, and reading paragraph by paragraph.
- **Tokens** (z04) and **the symbol table** (z29, z30): scopes,
  visibility, import, export and extend.
- **Definitions** (z05) and **the parser** (z06), with the precedence
  table, named and body parameters, macros, `@Use` and `@Database`.
- Case tests: syntax errors and their messages, which polout can
  match before it can lay anything out.

## Phase 4: Objects, closures and manifest

- **Closures** (z09), **style** (z11), **gaps** (z17), **colour**
  (z42), **textures** (z52), **environments** (z47) and **object
  input-output** (z41).
- **Manifest** (z08), with every primitive operator.
- **Object echo** (z25, z26), where messages print objects.
- Check each in-place type change against the layouts (the research,
  "The object graph") and record the result here.

## Phase 5: Fonts, characters and languages

- **Character maps** (z38): the LCM files and encodings.
- **Fonts** (z37): AFM, sizes, kerning, ligatures, composites,
  `@FontDef`, small capitals.
- **Languages** (z43) and **hyphenation** (z36): `.lh` to `.lp`
  (byte-identical with the reference's), and hyphenating words.
- Unit tests for each, plus a case test of `polout -x` on a copy of the
  library.

## Phase 6: Sizes, breaking and filling

- **Size finder** (z12), **object breaking** (z13), **filling** (z14)
  with optimal paragraph breaking, **size constraints** (z15),
  **adjustment** (z16), **rotation** (z34), **counters** (z32).
- Cases: one-page documents with no galleys beyond the page, such as
  `@Illustration` under `-EPS`.

## Phase 7: The PostScript back end and the galley printer

- **The galley printer** (z23) and **print service** (z24).
- **PostScript** (z49): headers, fonts and encodings, pages,
  `@Graphic`, `@IncludeGraphic` (including gunzip), `@PrependGraphic`,
  `@IncludeGraphicRepeated`, links.
- **EPS** (`-EPS`).
- First byte-identical PostScript for single-page cases.

## Phase 8: Galleys

- **Galley transfer, attaching, flushing, the galley maker and galley
  service** (z18–z22), **vertical hyphenation** (z44), and **optimal
  galleys** (z46).
- Cases grow from one page to multi-page documents with footnotes,
  floats, columns and running headers.
- The manuals in `make compare`, with `-s` (no cross references).

## Phase 9: Cross references and databases

- **Cross references** (z10), **databases** (z33), **the external
  sort** (z45), **time** (z35).
- Multi-run cases: `lout.li` and the `.ld` and `.li` files compared
  with the reference's after each run. Bibliographies, indexes, sorted
  galleys, `@Merge`, `@OptimizePages`.
- The manuals in `make compare` with every run, until settled. With
  this phase, the User's Guide's five runs should match.
- Collation cases under a UTF-8 locale.

## Phase 10: Plain text

- **The plain-text back end** (z51): `-p` and `-P`, with character
  sizes.
- Cases from the User's Guide, section 3.6 and its tables.

## Phase 11: PDF

- **The PDF back end** (z48, z50): objects, fonts, pages, the
  graphics interpreter, links, `@DocInfo`.
- **Compression** (decision 8) through `LoutDeflate`, and the option
  that turns it off.
- The manuals through `-PDF`, also checked with `pdfinfo` and
  `pdftotext`.

## Phase 12: Filters and poprg2lout

- **Filters** (z40): `@Filter`, `@Pipe` and its relatives, `-S`/`-U`.
- **poprg2lout** (prg2lout.c): the tokenizer tables and every
  language, compared stand-alone with `prg2lout` and through `@CP`,
  `@Eiffel` and the rest.
- The User's Guide's chapter 12 examples.

## Phase 13: The corpus, the BSD hosts and install

- `make install` and `make uninstall`, the installed initializing
  run, and `-V`.
- `make valgrind` clean.
- `gmake test` on the six BSD hosts.
- `docs/user/differences.md` complete, and README's status updated.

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
- Message catalogues, and modules shared with poroff.
