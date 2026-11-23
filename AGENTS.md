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

As of 2026-11-23: the research, PLAN.md, this file and README.md
exist, and nothing else does. Decisions 1–6 and 8–13 are answered.
Decision 7 (poprg2lout's scope) is open; it does not hold up Phase 1.
The zlib binding, polibz (decision 13), is in `~/Repos/Oberon/polibz`
(github.com/tkurtbond/polibz). It passes its tests on atla (with
valgrind) and the six BSD hosts, and is installed for `-OC` on all
seven.

## Sibling projects

Most conventions here come from the sibling Oberon projects in
`~/Repos/Oberon`. Read their `AGENTS.md` before redesigning anything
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

## Reference material

| What | Where |
|---|---|
| Upstream source (the C being ported) | `/usr/local/sw/src/doctools/lout-2023_06_19` (tarball, no version control; built in place, so it holds `.o` files and `Log.make*`) |
| The reference build (atla) | `/usr/local/sw/versions/lout/3.41`: `bin/lout`, `bin/prg2lout`, data in `lout.lib/` (`include`, `data`, `font`, `maps`, `hyph`, `locale`), `lout.man/`, `lout.doc/`. Not on `PATH`; `/usr/bin/lout` is Fedora's, a different build |
| The compressing reference (atla) | `/usr/local/sw/versions/lout/3.41-zlib/bin`: `lout` and `prg2lout` built with `PDF_COMPRESSION = 1` and linked with the system's `libz.so.1` (zlib-ng-compat), using 3.41's `lout.lib` (PLAN.md, decision 8) |
| Lout's manuals | `lout.doc/` above: `design/lout-design.pdf` (the design paper), `expert/lout-expert.pdf` (the language), `user/lout-user.pdf` (the packages), `slides/lout-slides.pdf`, each with its Lout source and `outfile.ps` |
| poc | `/usr/bin/poc` (0.15.0 on atla, 2026-11-23); `~/Repos/Oberon/Peaseblossom/doc/users-guide.md`, `reference-guide.md` |
| Oberon-2 report | `~/Reference/Computer/Languages/Oberon/Oberon2.pdf` |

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

Not yet written. It will be a `GNUmakefile` on poroff's and podoc's
model: `make` builds `polout` and `poprg2lout` into `build/bin`, one
lowercase main module each (`src/polout.Mod`, `src/poprg2lout.Mod`), with
poc finding the other modules from their imports; `make test`,
`make compare` (atla only), `make case`, `make clean`, `make install`,
`make uninstall`, `make valgrind`. `POC` comes from `PATH`, output goes
under `build/`, the makefile has `.NOTPARALLEL` and leaves
`POC_LIBRARY_PATH` unexported, and libraries come from `POCLIBDIR`
(`~/.local/lib/poc`). Programs are built with `-lto`, and with
`-opt 2` on 32-bit x86, where poc's default is 0. The size model is
`-OC` (decision 5). PDF compression links zlib through polibz
(decisions 8 and 13): on atla zlib-ng's compatible library
(`zlib-ng-compat-devel`), on the BSDs their base system's.

## Test

PLAN.md, "Testing", has the details. In short:

- `make test` runs the unit tests (`test/<Name>Test.Mod`, printing
  `ok   - `/`FAIL - `) and the case tests (`test/cases/<name>/`, one
  directory per case, since a Lout run reads and writes several files)
  through `tools/runcases`. It needs no reference and runs on every
  host.
- `make case NAME=...` makes a case's expected files with the
  reference (`tools/mkcase`).
- `make compare` runs polout and the reference over `test/corpus.txt`
  (lout's own manuals, the packages' examples), each run repeated
  until the cross references settle, and keeps outputs and diffs in
  `build/compare`.
- `tools/normalize` changes only the dates, times and paths that
  differ between runs or builds.

A difference from the reference is a bug until the user agrees it is
deliberate, and then it is listed in `docs/user/differences.md` with
its test.

## The machines

**atla** (this machine, Fedora 44, x86-64) is the main development and
test machine: poc, valgrind, the reference build, ghostscript (`gs`,
`ps2pdf`) and poppler-utils (`pdftotext`, `pdfinfo`).

### Testing on the BSD hosts

The hosts are poroff's: alerik (FreeBSD 15.1 amd64), rackhir (FreeBSD
15.1 arm64), artos (NetBSD 11.0 amd64), yishana (NetBSD 11.0 i386),
jherek (OpenBSD 7.9 amd64) and cymoril (OpenBSD 7.9 i386). Each has
poc, gmake and git. Whether each has a lout package has not been
checked; it is only needed for looking at a difference by hand. rackhir
builds packages, so ask before running anything heavy there.

Log in by `ssh <host>`. Put `/usr/pkg/bin:/usr/local/bin` on `PATH` and
use `gmake`. Copy the working tree there (`tar` without `build/` and
`.git`) into a directory under `~/tmp`, run `gmake test`, judge by
make's exit status and by counting `FAIL` and `assertion failed` lines,
and remove it all when done. Never work in a checkout on a host.
poroff's AGENTS.md has the loop that does all six at once. Each host
needs the libraries polout uses installed for `-OC` in
`~/.local/lib/poc`. Exact comparisons are made on atla only, against
the reference build. On the BSDs polout runs only its own committed
expected outputs.

## Conventions

- **Claim only what has been verified**, here and in PLAN.md, with the
  date and the version that showed it.
- **Throwaway work goes under `/usr/local/sw/tmp`**, in a directory for
  the session that is removed when done. `/tmp` is a RAM disk on atla.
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
  wrong, is raised with the user one case at a time.
- **Comments explain why.**
- **Record decisions and findings in PLAN.md as they happen**,
  including the upstream bugs found and whether polout reproduces each.
- **Commit only when asked.** Commit messages are short and say why.

## Halt codes

None assigned yet. The runtime uses 10 to 20 and the po* libraries 61
to 99, so polout's start at 100.

| Code | Module | Meaning |
|---|---|---|
