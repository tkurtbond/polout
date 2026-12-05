# Porting Basser Lout to Oberon-2

This document covers the scope, potential and risks of polout, a port
of Basser Lout 3.41 to idiomatic Oberon-2 built with poc, the
Peaseblossom Oberon Compiler. It was written on 2026-11-23 and is the
basis of [PLAN.md](../../PLAN.md). The questions it leaves open are
listed at the end, under "Open questions".

Most of what follows was checked against the source rather than taken
from the documentation. The source is the tarball
`/usr/local/sw/src/doctools/lout-2023_06_19` (since 2026-12-05,
`/usr/local/sw/src/doctools/lout/lout-2023_06_19`), measured with `wc`,
`grep` and short scripts. The documentation is the four manuals in
`/usr/local/sw/versions/lout/3.41/lout.doc`: the design paper, the
Expert's Guide, the User's Guide and the slides. Facts about poc come
from `~/Repos/Oberon/Peaseblossom/doc/users-guide.md`,
`reference-guide.md` and its `rtl/llvm` sources (poc 0.15.0 on atla).

## Summary

- **What it is.** Lout is Jeffrey H. Kingston's document formatting
  system, developed from 1991 to 2023. Version 3.41 (June 2023) only
  made the C compile cleanly. The last functional changes were in
  3.40 (2013).
  - Lout is a small functional language. It has four concepts:
    objects, definitions, cross references and galleys.
  - Everything else is written in Lout itself, as packages:
    documents, reports, books, slides, tables, equations, diagrams,
    graphs, pie charts and program listings.
  - The program is about 52,000 lines of C in 52 files (`z01.c` to
    `z52.c`, plus `externs.h`), together with `prg2lout.c` (5,535
    lines).
  - The data that ships with it includes 22 hyphenation pattern
    files, 161 AFM font metric files, character maps, and Lout
    packages and databases.
- **What is hard.**
  - Every node of the document graph is one C `union rec`. Ten
    overlaid layouts and about 160 type codes share it.
  - Nodes are joined by doubly linked lists in two directions through
    separate `LINK` records, forming a DAG.
  - Memory is managed by hand, through Lout's own allocator.
  - The 52 files call one another in one big cycle. The parser is
    reentered from the database reader. Galley flushing, attaching
    and sizing call one another recursively.
  - Floating-point numbers are written with `printf`. Byte-identical
    output depends on getting that exactly right.
- **What makes it feasible.**
  - The C is carefully written by one author. It is commented
    function by function, with no `setjmp`/`longjmp`, no threads and
    no signals.
  - Its libc use is narrow: stdio, `system`, `qsort`, `strcoll`,
    `time` and `stat`.
  - The language and its implementation are documented in detail: the
    design paper describes the data structure and the galley
    algorithms.
  - Every output is text, apart from the PDF streams, which are not
    compressed here, so outputs compare byte for byte.
  - Lout's own manuals form a large regression corpus that exercises
    nearly every feature. The User's Guide alone is 327 pages and
    needs five runs.

## Lout

### How a run works

`lout` reads its input in this order:

1. Its initialization.
2. The definitions and setup files the document `@SysInclude`s.
3. The document itself, one paragraph at a time.

Every word is looked up in a symbol table. The operator-precedence
parser (`z06.c`) builds objects (`z07`). Closures (symbol invocations)
are expanded (`z09`) and made "manifest" (`z08`), which evaluates
style, fonts, gaps and cross references.

Galleys are the core of the layout (`z18`–`z22`). Each galley is a
stream of components that flows into targets (pages, columns,
footnote areas). Sizes are computed upward (`z12`), and size
constraints are passed downward (`z15`, `z16`). Words are broken and
filled into paragraphs (`z13`, `z14`), with hyphenation (`z36`) and
optimal breaking. Optimal page breaking (`z46`) takes two runs. When a
component is complete, the galley printer (`z23`) writes it through
the back end:

- PostScript: `z49`
- PDF: `z48` and `z50`
- plain text: `z51`

Cross references (`z10`) and sorted galleys (indexes, bibliographies)
are written to a database during the run (`z33`, with an external
sort in `z45`) and read back on the next run. A cross reference
therefore always lags one run behind. The User's Guide needs five
runs.

### The files a run reads and writes

- **Reads:**
  - the input files, or standard input given as `-`;
  - `@Include` files, from the current directory and then the
    `-I` directories and the system include directory;
  - `@Database` files (`.ld`) and their index files (`.li`);
  - font metrics (`font/*.AFM`) and character maps (`maps/*.LCM`);
  - hyphenation files (`hyph/*.lh`), compiled into packed `.lp`
    files;
  - EPS files for `@IncludeGraphic`.
- **Writes:**
  - the output, to standard output or `-o file`;
  - the cross-reference database `lout.li` (and `lout.lix` while it
    is being built), plus `.ld` files beside the document, named
    after `-c`;
  - `.li` index files beside any database without one;
  - `.lp` packed hyphenation files beside their `.lh` (`-x` forces
    this);
  - temporary files: `lout.eps` for compressed graphics, and the
    filter files `louti`, `lout` and `lout.err`.
- **Environment:** `LOUTLIB` overrides the library directory.
- **Initializing run:** installing runs `lout -x -s
  $(LOUTLIBDIR)/include/init`, which writes every `.li` and `.lp` in
  the library.

### Command line

The command line is `z01.c`'s usage text, as `lout -u` prints it:

- input and output:
  - `-o file`, `-e file` (error file), `-c file` (cross-reference
    database name), `-i file` and `-h file`;
  - `-` for standard input;
- directories: `-I`, `-C`, `-D`, `-F` and `-H`;
- back ends: `-p`/`-P` (plain text, optionally with character sizes),
  `-PDF`/`-Z` and `-EPS`;
- behaviour:
  - `-s` (no cross references);
  - `-S`/`-U` (safe or unsafe execution, which gates `system()`);
  - `-l`/`-L` (`memcmp` or `strcoll` collation);
  - `-k` (no kerning), `-t` (no textures);
  - `-a` (alternative error format), `-w` (word count);
  - `-r<n>` (run n times);
  - `-M` and `-m`;
- information: `-V`, `-u`;
- `--option{value}` (setting a `@Use` option);
- `-x` (initializing run);
- `-d...` (debugging, compiled out of the reference).

The User's Guide documents only a few of these, so the C is the
authority.

### State upstream

There is no version control upstream: "Still no move to a version
control system. It just isn't worth my time" (`whatsnew`, 3.40).
Some details of the tarball:

- `externs.h`'s `LOUT_VERSION` still says "Basser Lout Version 3.40
  (June 2013)". The string appears in the output, in the PostScript
  `%%Creator:` line and the PDF `/Creator` and `/Producer` entries.
  polout writes its own version there (PLAN.md, decision 6), and
  `tools/normalize` makes the two agree.
- `lout -V` also prints when it was compiled, from `__DATE__` and
  `__TIME__`.
- The User's Guide itself lists known bugs. For example, reading back
  a cross-reference database can take a literal word for a symbol
  invocation, with messages mentioning `AttachEnv` or `SetTarget`
  (User's Guide 2.8, footnote).
- The reference was built as the makefile ships, with these settings:
  - `CHARIN = 1` (Latin-1 input) and `CHAROUT = 0`;
  - `USELOC = 1`, `COLLATE = 1` and `PDF_COMPRESSION = 0`;
  - `DBFIX = 0`, `USESTAT = 1` (indexes are rebuilt when out of
    date) and `SAFEDFT = 0`;
  - debugging off.
- The message catalogues were not installed (`lout.lib/locale` is
  empty), so the reference prints only its built-in English messages.

## The target: Oberon-2 with poc

The facts about poc that matter to polout:

- **Size model.** Under `-OC`, `INTEGER` is 32 bits and `LONGINT`
  64. That is `-OC` as the sibling projects use it, and it matches
  C's `int` and `long` on the hosts.
- **Reals.** `REAL` is IEEE single precision and `LONGREAL` double,
  as C's `float` and `double` are.
- **Memory.** The runtime has a garbage collector, so Lout's
  allocator (`z31`) is not needed.
- **C parts.** A module may have a C part (`<Module>.c` beside
  `<Module>.Mod`). That is the way to call `snprintf`, `strcoll`,
  `system` and `stat` if the libraries don't already.
- **Libraries.** pounix provides `UnixProcesses` and `UnixFiles`
  (running a command, removing and renaming files, file times).
  Ropes provides strings of any length, and podatetime local time.
- **What Oberon-2 lacks.** It has no varargs, no unions, no bit
  fields, no `goto` and no cyclic imports. Each has an answer below.

## Mapping the C to Oberon-2

### The object graph: `union rec`

Every node starts with `olist[2]`, a pair of `opred`/`osucc`
pointers, one pair for the parent dimension and one for the child
dimension. A `LINK` node joins a parent to a child and sits on both
their lists. All lists are circular and doubly linked.

The rest of the node is one of ten layouts (`os1`–`os10` in
`externs.h`):

- **Word:** words and quoted words, with the string inline as a
  flexible array.
- **Closure:** symbol invocations.
- **Head:** galley headers.
- **General object:** the catenations, `@Font`, `@Break` and the
  other operators.
- **Link.**
- **Gap object:** gaps, plus the paragraph breaker's saved state.
- **Symbol:** symbol table entries.
- **Cross-reference record.**
- **External galley.**
- **Uses list and hash bucket.**

The general fields (`FIRST_UNION`..`FOURTH_UNION`) are themselves
unions punned by type. A word record, for example, doubles as a font
record, a database node and a file definition.

The design keeps the graph as it is and gives it types:

- **Node layouts are record types, kinds are data.** An abstract
  `Node` holds the two lists and the type code (`kind`). Its
  extensions are the layouts: `Word`, `Closure`, `Head`, `Gap`,
  `Symbol`, `CrossRef`, `ExtGalley`, `Link` and the general `Object`.
  - The type codes remain an enumeration of constants, because the
    algorithms `CASE` on them throughout. Turning 160 codes into 160
    record types would rewrite every algorithm.
  - Each punned field becomes a named field of the extension that
    uses it. The C accessor macros (`type(x)`, `fpos(x)`,
    `back(x, dim)`...) become short inline procedures or plain field
    access.
- **Words** hold their text as `POINTER TO ARRAY OF CHAR`, in place
  of the inline `ostring[]` and the `MAX_WORD` (2048) limit.
- **Lists** keep Lout's operations (`Link`, `DeleteLink`,
  `TransferLinks`, `MoveLink`, `Child`, `Parent`, `NextDown`...) in
  one module, `LoutList`. The algorithms are written against those
  operations as in the C. This is the one place where staying close
  to the C pays: the galley code moves links about in ways the design
  paper explains only in outline.
- **Type changes in place.** There are about 15 assignments of the
  form `type(x) = NEW`:
  - z06:651 gives `GAP_OBJ`, z06:1137 `LBR` and z06:1403 `PAR`;
  - z08:1595 turns a `WORD` into a `QWORD`;
  - z08:1664 gives `ACAT`, z08:2180 `LINK_DEST_NULL` and z21:496
    `SCALE`;
  - z22:598 gives `RECEIVING` and z22:1047 `DEAD`;
  - a few change cross-reference and shift subtypes (`cross_type`,
    `shift_type`, `cs_type`).

  Each must be checked against the layouts:
  - If the old and new kinds share a layout, only `kind` changes.
  - If they don't, a new node is made and the links are moved to it.
  The research has not yet checked which case each one is. That is
  done as each module is ported.
- **Memory.** `New`, `NewWord`, `Dispose` and `DisposeObject`
  (`z31`, macros in `externs.h`) become allocation and unlinking.
  - Dispose no longer frees anything. It still unlinks wherever the
    C relies on that.
  - `DeleteNode` keeps the design paper's rule that a node goes when
    its last parent link goes. The garbage collector then reclaims
    it.
  - The C's memory statistics (`-dm`) are dropped with the rest of
    the debugging code.
- **Fixed sizes.** Lout's fixed limits include:
  - `MAX_WORD`;
  - `MAX_BUFF` (512), used by error messages and file names;
  - `MAX_HCOPIES`, the running header copies;
  - `MAX_FILES` and the hash table sizes.

  These become open arrays, or are kept where a limit is part of
  observable behaviour (an error message that names it). Each is
  listed in PLAN.md as it is met.

### The call graph

A script over `externs.h`'s prototypes (293 functions, grouped by
file) and each file's calls found these cycles:

- With every call counted, 47 of the 52 files form one strongly
  connected component. Most of it is caused by the diagnostics:
  - `Error` (z28) calls `PrintUsage` (z01) and file positions (z03);
  - the debug echo routines (z25, z26, z27) are called from
    everywhere.
- With calls into z01 and z25–z28 left out, the cycle shrinks to 34
  files.
- With calls into the lexer and parser hooked as well (see below), and
  also three small upward calls (`ReplaceWithTidy`, `GetScaleFactor`,
  and `CrossAddTag`/`CrossMake` from z09), two components remain:
  - **z03 with z07.** The file service makes words, and object
    service echoes file positions.
  - **26 files:** z05, z06, z08, z10–z23, z33, z36–z38, z43, z44,
    z46, z49, z52.

The real recursions inside those 26 files are:

- **The parser is reentered.**
  - Parse → `CrossExpand` → `DbRetrieve` → Parse: reading a
    database entry back.
  - Parse → `ReadDefinitions` → `DbLoad`.
  - Filters (z40) and object input (z41) call the lexer and parser.
- **Manifest and cross references.** Manifest → `CrossExpand` → …
  → Manifest. The galley code (z21, z22) and optimal galleys (z46)
  call Manifest too.
- **Galleys.**
  - `FlushGalley` (z20) ↔ `AttachGalley` (z19).
  - `FlushGalley` ↔ `Promote`/`FlushInners` (z22).
  - z18 `TransferComponent` → `FlushGalley`.
  - z22 → `FixAndPrintObject` (z23) → the back end.
- **Sizes.** `MinSize` (z12) → `BreakObject` (z13) → `FillObject`
  (z14), and z15 ↔ z16 (constraints and adjustment).
- **Services that call one another:**
  - font (z37) ↔ character maps (z38);
  - hyphenation (z36) ↔ languages (z43);
  - style (z11) → gaps (z17) → style;
  - font → database (`DbRetrieve` for `@FontDef`).
- **Back-end calls from the core.** z12 and z05 call
  `PS_FindBoundingBox` and `PS_IncGRepeated` directly, rather than
  through the `BACK_END` record.

The design follows poroff's answer:

- **Layers, not C files.** Modules are layered bottom to top:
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
  12. the galley printer and the back ends;
  13. the supervisor.
- **Hooks for calls that go up.** Upward calls go through procedure
  variables in one module, `LoutHooks`: `Parse`, `Manifest`,
  `FlushGalley`, `AttachGalley` and the back end. The top module
  sets them at start-up.
- **The back end is an abstract record** with type-bound procedures,
  extended by `LoutPS`, `LoutPDF` and `LoutPlain`. It replaces the
  C's record of function pointers (`BACK_END`). The calls z12 and z05
  make directly to `PS_FindBoundingBox` and `PS_IncGRepeated` go
  through it as well.
- **Tight recursions** stay in one module, or go through a hook:
  - the galley group (z18–z22) as one or two modules;
  - z15/z16 as one module;
  - z37/z38 as one module.

  Phase 1.3's spike measures what poc compiles comfortably.

### Style, gaps and constraints

`STYLE`, `GAP` and `CONSTRAINT` are small value structs with bit
fields. They become records copied by assignment, so `StyleCopy` and
`GapCopy` become `:=`. The bit fields become `BOOLEAN`s and small
`INTEGER`s or `SET`s. Nothing depends on how they are packed, because
styles are never written to files. The context stack inside `STYLE`
points at nodes and so stays a pointer.

`FULL_LENGTH` is `int`, in units where `PT` = 20 and `CM` = 567
(also `IN` = 1440 and `EM` = 120; checked in `externs.h`). It becomes `INTEGER`, which keeps its 32-bit
overflow behaviour under `-OC`.

### Diagnostics without varargs

`Error(set, num, fmt, etype, pos, ...)` is called 607 times. Its four
kinds are:

- `WARN`: printed, or kept when inside an error block;
- `FATAL`: print and `exit(1)`;
- `FATAL_WITH_USAGE`: the same, plus the usage text;
- `INTERN`: internal error, `exit(1)`.

The message format is:

- normally `  %6s: msg`, the line and column, after a per-file
  banner;
- with `-a`, `file:line:col: msg`.

The format string goes through `catgets` when `USELOC` is set. The
reference has no catalogues, so messages are always English.

polout's `LoutDiag` builds a message in pieces:

```
Begin(set, num, kind, pos); Str(...); Int(...); Word(...); End
```

`End` does what `Error` does, including the error blocks
(`EnterErrorBlock`/`LeaveErrorBlock`) that hold warnings back.

The set and number are kept with every message, so a message can be
traced to its C origin, and catalogues could return later.

`FATAL` is bad input, not a programmer error. It ends the run with
status 1 through the runtime's exit, never through `HALT`, after
closing the output as the C's `exit` does.

### Characters: Latin-1 and LCM maps

`FULL_CHAR` is `unsigned char`. Input is 8-bit. Each font has an
encoding, given by a character mapping file (`maps/*.LCM`) that says:

- the PostScript glyph name of each code;
- its upper-case, lower-case and unaccented forms;
- its accent.

There is no UTF-8. The User's Guide promises ISO Latin-1 plus the
Symbol font, with Latin-2 through separate fonts. Oberon's `CHAR` is
8 bits, so this maps directly onto it.

Accepting UTF-8 input would change what Lout is. Words would have to
be translated into each font's encoding as they are measured. That
is a later extension (decision 3), not part of the port; "Beyond the
port" weighs it.

### Fonts

`z37` reads Adobe AFM files for widths, kerning, ligatures and
composites. It also builds the sized-font tables, handles `@FontDef`
(stored in `fontdefs.ld`, a Lout database) and small capitals. The
`FONT_INFO` record holds C arrays indexed by character code, and they
become `ARRAY 256 OF ...`.

poroff plans its own AFM reader (its Phase 5.2, not begun on
2026-11-23). Sharing one module is worth considering once both exist,
but neither project should wait for the other.

### Hyphenation

`z36` uses TeX's patterns (Liang's algorithm) from `hyph/*.lh`. It
packs them into a binary trie (`.lp`) on first use, or on `-x`. The
packed file is written with big-endian integers (`BePutInt`,
`BeGetChar`), so it is portable between hosts.

polout reads and writes the same `.lp` format. It must, because an
installed library is shared by runs, and so a polout-written `.lp`
can be compared byte for byte with the reference's.

### Databases, the cross-reference file and sorting

A database is two text files:

- `.ld`: Lout objects, one entry per invocation in braces;
- `.li`: an index of tag → file, offset and line, sorted.

`z33` writes entries during the run and builds the index at the end.
It reads entries back by seeking (`fseek`/`ftell`). Sorting is
`qsort` over lines (z45), comparing with `strcoll` or `memcmp`
(`-l`/`-L`, default `COLLATE = 1`).

Byte-identical index files need:

- **The same comparison.** `strcoll` under the test locale; polout
  calls it through a C part. Under `LC_ALL=C`, `strcoll` is
  `strcmp`.
- **A sort that orders equal keys as the C's does.** `qsort` is not
  stable, and glibc's order for equal keys is an implementation
  detail. Either the keys never compare equal (to be checked: the
  lines include file and offset), or polout calls `qsort` through the
  C part too. The research has not settled which one holds. Phase 1.3
  measures it on the corpus's `.li` files.

poc's `Files` riders give the seeking (`Set` and `Pos`), so seeking
needs nothing new. (Superseded on 2026-11-23: polout's files go through C's
  stdio; PLAN.md, "Design".)

### Floating point

The output uses `printf` with `%.4f` (PostScript `rotate`, `scale`,
line width), `%.2f` (PDF matrices, the PDF graphics arithmetic in
z48) and `%.3fc`/`%.2fs`/`%.2ff` (lengths in messages and in the
plain-text back end). The values are mostly C `float`s promoted to
`double`.

The C also parses EPS `%%BoundingBox:` lines and PDF graphics values
with `sscanf("%f")`, and computes with `sin`/`cos` (rotation, z15,
z34, z48).

Byte-identical output needs two things:

- the same rounding of the same binary value, which glibc does
  exactly (the decimal expansion of the binary value, then round half
  to even);
- the same `float` arithmetic before formatting.

Oberon's `REAL` is IEEE single, so the arithmetic can match if
`REAL`s are used wherever the C uses `float`. There are two options
for the formatting:

- poc's `RealDigits.Fixed`. It is internal to the runtime, and its
  rounding has not been checked against glibc.
- `snprintf` through a C part. This is exact by construction.

Phase 1.3 tests both on every formatted value in the corpus. The
default is the C part, unless `RealDigits` matches. (It matched, and
polout imports `RealDigits`: PLAN.md, decision 14.)

### Processes and files

- **`system()` is called in two places.**
  - z40 runs `@Filter` (the commands behind `@Pipe` and prg2lout's
    `@CP` and its relatives). It writes `louti`, runs the command
    through the shell, reads `lout` and `lout.err` back, and reports
    each line of `lout.err` as a warning.
  - z03 gunzips compressed EPS into `lout.eps`.

  Both are gated by `SafeExecution` (`-S`/`-U`). polout runs them with
  `/bin/sh -c` through pounix's `UnixProcesses` (`system()`'s own
  semantics), and keeps the same file names and the same warnings.
- **File operations** (remove, rename, `stat` for index ages) come
  from pounix's `UnixFiles`. (Superseded on 2026-11-23: polout's files go through C's
  stdio; PLAN.md, "Design".)
- **Time.** The time for `@Moment`, `@Date` and the `%%CreationDate:`
  line comes from `time`/`localtime` (z35), through podatetime or a C
  part.

### The back ends

- **PostScript (z49, 2,264 lines)** is the default and the most
  important back end. It writes:
  - a DSC-conforming header, with fonts, encodings and resources
    listed;
  - the prologue from `include/`;
  - pages;
  - `@Graphic` text passed through unchecked;
  - EPS inclusion, `@IncludeGraphicRepeated` forms, `@PrependGraphic`
    files;
  - pdfmark links.
- **PDF (z48, 3,715 lines, and z50).** A direct PDF writer with its
  own interpreter for a subset of PostScript graphics (`g_graphics_vars`
  arithmetic). It is much weaker than PostScript ("Beyond the port",
  "What PDF lacks"). With `PDF_COMPRESSION = 1` it deflates page
  streams through zlib; the reference was built with 0, and a second,
  compressing reference with 1. polout compresses (PLAN.md,
  decisions 8 and 13).
- **Plain text (z51).** A character grid. Each character is 1/10 inch
  wide and 20 points high by default; `-p`/`-P` take the sizes.

The order is PostScript first, because it alone is needed for the
corpus, then plain text (small), then PDF (large, and less used).

### Debugging code

`DEBUGGING = 0` in the reference, so every `ifdebug`/`debugN(...)` is
compiled out, and so are the `-d` flags. The echo routines
(`EchoObject`, `EchoStyle`, `EchoGap`, `EchoConstraint`) stay only
where a non-debug message prints their result, such as "broken size
constraint". polout leaves out the rest, along with z27 apart from
what non-debug code calls.

### prg2lout

`prg2lout.c` is one self-contained C program (5,535 lines). It is a
table-driven tokenizer for 13 languages that writes Lout. It shares
nothing with lout except the conventions, and it is ported as its own
main module with a few modules of its own. Packages call it through
`@Filter` (Lout's `cprint`, `eiffel` and the rest), so lout's filter
support must work before prg2lout can be tested inside a document.
Stand-alone (`prg2lout -l lang ... | lout -s`), it can be tested
first.

## Testing

### The reference

The reference is lout 3.41 built on atla in
`/usr/local/sw/versions/lout/3.41`, with the shipped settings (see
"State upstream"). The BSD hosts have older or no lout packages (not
checked), so exact comparison is done on atla only, as in poroff.

### Comparing outputs

- **Runs.** Each case gives its input files and the number of runs
  (or "until `lout.li` stops changing", with a limit). What is
  compared:
  - standard output and standard error after the last run;
  - optionally every run's;
  - the files the runs leave: `lout.li`, `*.ld` and `*.li`.

  Each case runs in a fresh copy of its directory under `build/`.
- **Normalizing.** What changes between runs and builds is:
  - the `%%CreationDate:` line and the PDF `/CreationDate`;
  - `@Moment`/`@Date` text where a document prints it (the manuals
    print the date, so the corpus needs a fixed time);
  - the library paths in messages and in `-V`;
  - the compile time in `-V`.

  A fixed time is better than normalizing afterwards. polout and the
  reference can both be run under a fixed `SOURCE_DATE_EPOCH`-like
  setting only if the C reads one, and it does not. So the
  normalizer rewrites dates, and the corpus prefers documents that
  don't print `@Date`. The User's Guide does print it, which is
  checked in Phase 1.2.
- **Locale.** Runs use `LC_ALL=C`, and collation then is `strcmp`.
  This is the case to match first. A second set of cases under
  `C.UTF-8` or `en_US.UTF-8` checks `strcoll`.
- **Checking the meaning as well as the bytes.** ghostscript renders
  the PostScript (`gs -sDEVICE=txtwrite` or `pdftotext` after
  `ps2pdf`), to look at a difference by hand.

### The corpus

- `lout.doc/design`, `expert`, `user` and `slides`, the four manuals.
  Together they exercise most packages: doc, report, book, slides,
  tbl, eq, math, diag, graph, pie, the programming-language printers,
  bibliographies, indexes and cross references.
- The User's Guide's small examples, which show what each feature
  should print (its chapters 1–12). They are good case tests.
- The same documents through `-PDF`, `-p`, `-P` and `-EPS`.
- prg2lout's examples in User's Guide chapter 12.

## Potential

- A memory-safe Lout. The C manipulates a pointer graph by hand, and
  the User's Guide's known crash is in that code.
- Lout kept alive on modern systems. Upstream has no version control
  and no tests.
- Reusable modules: AFM metrics, Liang hyphenation, a DSC PostScript
  writer, a small PDF writer, all usable by poroff and podoc.
- After the port: UTF-8 input, OpenType and TrueType fonts, and
  PDF as capable as PostScript ("Beyond the port").

## Beyond the port

The user asked (2026-11-23) that three extensions be kept in view
while porting: UTF-8 input, OpenType and TrueType fonts, and making
PostScript-only features work in PDF. None is part of the port, but
each shapes choices made during it ("Design" in PLAN.md, "Room for
what comes after the port"). They are related. UTF-8 needs fonts
reached by Unicode, which needs more than 256 glyphs per font, which
needs fonts embedded, which is also what OpenType and TrueType need.

### What PDF lacks that PostScript has

Read from z48 and z50, and from the packages in `include`
(2026-11-23):

- **`@Graphic`.** The PDF back end does not interpret PostScript.
  `PDFPage_WriteGraphic` copies the left parameter's words into the
  page's content stream, replacing only its own `__` keywords
  (`__xsize`, `__mul(...)`, `__link_source=<<...>>` and so on), so
  only PDF operators work there. The packages branch on `@BackEnd`:
  - `diagf` has 64 `PDF @Yield` branches, and 55 are empty, so most
    of `@Diag` draws nothing in PDF;
  - `graphf` has 18, and seven say "PDF does nothing";
  - `figf` (19), `eqf` (18), `mathf` (18), `bsf` (8), `dsf` (2) and
    `tabf` (1) have PDF branches; how complete each is has not been
    checked.

  The PostScript these packages need lives in six prologue files
  (`bsf.lpg`, `diagf.lpg`, `figf.lpg`, `graphf.lpg`, `pief.lpg`,
  `tabf.lpg`, 6,268 lines in all) and in `@Graphic` text. They use a
  plain subset of PostScript: arithmetic, stacks, dictionaries,
  `if`/`ifelse`/`for`, `cvx`/`cvs`/`exec`, paths (`moveto`, `lineto`,
  `rlineto`, `arc`, `curveto`), `stroke`, `fill`, `setdash`,
  `setlinewidth`, `setlinecap`, `gsave`/`grestore`, and `show` for a
  few labels.
- **`@IncludeGraphic` of EPS.** `PDF_PrintGraphicInclude` only warns
  (message 50.4, "cannot include EPS file in PDF output").
- **`@VMirror` and `@HMirror`.** The back-end record says they are
  unavailable, though PDF can mirror with one `cm`.
- **Textures** (`@SetTexture`). "PDF textures not implemented" (z50).
- **Fonts.** A font resource is only `/BaseFont /Name`, with no
  `/Widths` and no `/FontDescriptor` ("we don't do font descriptors
  (yet)", z48). The 14 base fonts work everywhere; other fonts depend
  on the viewer substituting. PostScript doesn't embed fonts either
  (it assumes the printer has them), but there the user can supply
  them with `@PrependGraphic`.
- **Link checking.** `PDF_LinkCheck` is a stub ("still to do").

How to close each gap:

- **The native gaps** (mirroring, textures as PDF tiling patterns,
  font descriptors and widths from the AFM, the link check) are small
  and need nothing new.
- **`@Graphic`.** There are three ways:
  1. **An interpreter in polout for the PostScript subset above**,
     run over the prologues and each `@Graphic` text. It keeps a
     graphics state and turns paths and painting into PDF operators.
     At `//`, where Lout prints the right parameter inside the
     left's coordinate system, it writes `q`, the current matrix as
     `cm`, and the object, then `Q`. Lout's packages then draw in
     PDF unchanged, and the PDF branches can be ignored or kept.
  2. Running ghostscript to turn PostScript into PDF. That is what
     users do now (`ps2pdf`); built into polout it adds a large
     external dependency and gives up polout's own PDF.
  3. Writing full PDF branches in the packages. That is a lot of
     work in Lout and PDF operators, and it diverges from upstream's
     packages.

  The first is recommended. Its size is bounded by what Lout's own
  packages use, which a spike can list exactly.
- **EPS in PDF.** Arbitrary EPS needs all of PostScript (fonts,
  images, Level 2 and 3). The interpreter handles simple vector EPS.
  For the rest, ghostscript can be run as a filter (as gunzip is,
  under `-S`/`-U`). Separately, `@IncludeGraphic` in PDF output could
  take what PDF holds natively: JPEG as is (`/DCTDecode`), PNG by
  inflating and re-deflating (zlib, PLAN.md decision 13), and pages
  of other PDF files as form XObjects (which needs a PDF reader).

### OpenType and TrueType fonts

Lout reads only AFM files for metrics, and leaves the glyphs to the
printer or viewer. An OpenType or TrueType font has to be read and
embedded too:

- **Metrics** from the font file's tables: `cmap` (characters to
  glyphs), `hmtx` (widths), `head` and `hhea` or `OS/2` (the
  bounding box and heights), `kern` or `GPOS` (pair kerning), and
  `GSUB` (ligatures). Lout's model, of widths, pair kerning and
  ligatures, takes only the simple parts of these: no contextual
  shaping, which Lout's languages don't need.
- **Embedding**, subset to the glyphs used:
  - PDF: `FontFile2` for TrueType outlines, `FontFile3`
    (`/OpenType`) for CFF outlines, as a `CIDFontType2`/`Type0` font
    with `Identity-H` when more than 256 glyphs are used, with a
    `ToUnicode` map so text can be copied and searched;
  - PostScript: Type 42 for TrueType outlines, and CFF (`FontType
    2`, LanguageLevel 3) or a conversion to Type 1 for CFF outlines.
- **Where it plugs in**: a second extension of the font record beside
  the AFM font, chosen in `@FontDef` by the file's extension. The
  back ends' font handling has to become "named or embedded".

This is a large piece of work, roughly the size of a back end. It
overlaps with what poroff would need for the same fonts, so a shared
library is worth considering when the time comes.

### UTF-8 input

Lout's characters are bytes. A byte's meaning comes from the current
font's LCM map, which gives its glyph name, case forms and accent.
UTF-8 input would mean:

- **Reading**: the lexer decodes UTF-8 (pounicode's `Utf8`), and its
  character classes cover Unicode letters, so a word can hold any
  letters. Words stay byte strings, holding UTF-8.
- **Fonts by Unicode**: a character is looked up in the font by code
  point: through `cmap` for OpenType and TrueType, and through glyph
  names and the Adobe Glyph List for AFM fonts. A font then shows more
  than 256 glyphs, and so needs re-encoding in pieces (PostScript) or
  CID fonts (PDF), as above.
- **Case and accents** (small capitals, `@Upper`-style packages,
  unaccented sorting keys) from Unicode's tables (pounicode's
  `Unicode`) instead of the LCM maps.
- **Hyphenation**: the `.lh` patterns are in Latin-1 (or other 8-bit
  sets for some languages), so they are converted when loaded, and
  words are hyphenated by code point.
- **Sorting** already uses `strcoll`, which works on UTF-8 under a
  UTF-8 locale.
- **Plain text** output written in UTF-8.
- **Choosing it**: per run (a command-line option), per file, or by
  default. The packages and data stay Latin-1, so a mixed run has to
  be possible. This is for the user to decide later.

The port prepares for it only by keeping character knowledge in one
module and words as byte strings (PLAN.md, "Design").

## Risks

- **Galley code.** The galley code (z18–z22, z46) is the least
  documented part and depends most on link order. Porting it by
  meaning needs the design paper and careful reading, and its bugs
  will show only as different page breaks. Mitigation: port it late,
  after the lower layers are verified, and compare page by page on
  the corpus.
- **Floating-point formatting** (above). The Phase 1.3 spike settles
  it.
- **Sort order for equal keys** (above). The Phase 1.3 spike settles
  it.
- **Size of the work.** About 52,000 lines of C, about the same as
  troff in poroff.
- **Output dates** in documents that print `@Date`.

## Licence

Lout is under the GPL, version 3 or (at your option) any later
version (`COPYING`, and every source file's header). polout
translates it, so polout is a derived work and must be under the GPL
version 3 or later. The packages and data it ships are Lout's under
the same licence. The hyphenation files carry their own notices
("the copyright of hyphenation files is a swamp", `whatsnew`); each
is kept as upstream ships it.

## Scope

- **In:** `lout` with all three back ends and EPS, compressed PDF,
  `prg2lout`, and the library data (`include`, `data`, `font`,
  `maps`, `hyph`). In polout they are named `polout` and
  `poprg2lout` (PLAN.md, decision 4).
- **After the port:** UTF-8 input, OpenType and TrueType fonts, PDF
  parity ("Beyond the port"); later still, message catalogues
  (`locale`).
- **Out:**
  - the debugging code (`-d`, `DEBUGGING`);
  - the DOS and Mac variants (`OS_DOS`, `OS_MAC`);
  - `CHARIN`/`CHAROUT` settings other than the reference's.

## Open questions

These went to the user, and the answers are recorded in PLAN.md,
"Decisions" (all but 7 answered 2026-11-23, and decisions 12 and 13
added from the answers):

1. The licence (GPL v3 or later, which follows from upstream).
2. The exactness target.
3. Characters: Latin-1 as upstream, or UTF-8.
4. Command names, install prefix and data layout.
5. The size model.
6. The version strings polout prints and writes.
7. prg2lout in scope.
8. PDF compression.
9. Memory bugs in the C.
10. Message catalogues.
11. The order of the back ends.
