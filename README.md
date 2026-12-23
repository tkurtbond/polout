# polout

This software is developed with the aid of AI.

A port of Basser Lout 3.41 (June 2023), Jeffrey H. Kingston's
document formatting system, to idiomatic Oberon-2, built with the
Peaseblossom Oberon Compiler (`poc`). It reads what lout 3.41 reads
and uses its packages, fonts, character maps, hyphenation patterns and
databases. Its output matches lout's: PostScript, PDF and plain text.
Its commands are `polout` and `poprg2lout`, so it can be installed
beside lout.

**Status:** the port is done (2026-12-03). polout and poprg2lout
build and pass their tests on Linux (Fedora, amd64), FreeBSD (amd64,
arm64), NetBSD and OpenBSD (amd64, i386). Lout's four manuals come
out of polout the same as out of lout 3.41, in PostScript, plain text
and PDF and after every run, but for the time and date they print
and the bugs in lout that polout fixes, listed in
[docs/user/differences.md](docs/user/differences.md). The research is
in [docs/developer/lout-port.md](docs/developer/lout-port.md), and
the plan, phase by phase, is in [PLAN.md](PLAN.md).

After the port, polout's PDF does what lout's leaves out (Phase 14.1,
2026-12-03): `@HMirror` and `@VMirror`, links (`@LinkSource`,
`@LinkDest`, `@URLLink`, and so the doc packages' cross links), font
widths and descriptors, JPEG and PNG images through `@IncludeGraphic`,
and textures, as tiling patterns. Since Phase 14.2 (2026-12-04) it
also draws what is written in PostScript: a PostScript interpreter in
the PDF back end runs `@Graphic` (so the diagram, graph, figure, pie
and table packages, and equations, draw in PDF), and EPS files, with
`gs` (Ghostscript), when it is on PATH, for what the interpreter
can't run, such as images.

Since Phase 14.3 (2026-12-04) polout reads OpenType and TrueType
fonts: a `@FontDef` whose `@Metrics` names an `.otf` or `.ttf` file
takes its metrics, kerning and ligatures from the font, and the font
is embedded, as a subset, in PDF and in PostScript (Type 42 and
FontType 2). [docs/user/fonts.md](docs/user/fonts.md) says how.

Since Phase 14.4 (2026-12-04) polout reads UTF-8 documents, given
`-8`: each character is set as its font's code, by the font's
mapping, and plain text, messages and databases are written in
UTF-8. Since Phase 14.5 (2026-12-04) a character the font's mapping
has no code for is set from the font's own glyph, if it has one, so
any glyph of an AFM or OpenType font can be used.
[docs/user/utf8.md](docs/user/utf8.md) says how.

Since 2026-12-04 polout's PDF has bookmarks for chapters, sections
and the other headings, nested, and its PostScript has them as
pdfmarks for ps2pdf; a new symbol, `@Bookmark`, makes others.
[docs/user/bookmarks.md](docs/user/bookmarks.md) says how.

Since Phase 14.6 polout formats Ada (2022) and Oberon-2 programs,
with the packages `ada` and `oberon` and poprg2lout's `-lAda` and
`-lOberon`, as it formats the other languages, and Haskell's block
comments nest. [docs/user/programs.md](docs/user/programs.md) says
how.

## Why

- A Lout with bounds-checked arrays and a garbage collector. The C
  builds every document from about 160 kinds of node, overlaid in one
  C union and freed by hand. In Oberon-2 they become record types the
  compiler checks.
- Lout itself (the language, the galley model, the packages) is
  small, regular and well documented, and is worth keeping alive and
  readable.
- A typesetter wherever poc builds, needing only poc's runtime, libc
  and zlib: Linux, FreeBSD, NetBSD and OpenBSD, on amd64, i386 and arm64.
- Oberon modules others can reuse: AFM metrics, Liang hyphenation,
  a PostScript writer, a PDF writer.
- Room to grow after the port: UTF-8 input, OpenType and TrueType
  fonts, and PDF output that draws everything PostScript does.

## How it fits

    polout [options] file ...   > out.ps     (PostScript, the default)
    polout -PDF  file ...       > out.pdf
    polout -p    file ...       > out.txt    (plain text)

A document usually takes several runs. Each run writes the
cross-reference database (`lout.li`, `*.ld`), and the next run reads
it. polout keeps the files those runs write in lout's formats.

## Building

It needs [`poc`](https://github.com/tkurtbond/peaseblossom) (0.21.0, the
version it is tested with), GNU make, zlib, and these poc libraries, at
these versions or later, installed for `-OC` in `~/.local/lib/poc`
(`POCLIBDIR`), pounicode before Ropes. A library works only with the poc
that built it, so install each again after upgrading poc.

| Library | Version | Install |
|---|---|---|
| [pounicode](https://github.com/tkurtbond/pounicode) | 0.1.0 | `make install` |
| [oberon-ropes](https://github.com/tkurtbond/oberon-ropes) | 0.1.0 | `make -f pocGNUmakefile install` |
| [pounix](https://github.com/tkurtbond/pounix) | 0.1.0 | `make install` |
| [poDateTime](https://github.com/tkurtbond/poDateTime) | 1.0.0 | `make install` |
| [polibz](https://github.com/tkurtbond/polibz) | 0.1.0 | `make install` |
| [pofonts](https://github.com/tkurtbond/pofonts) | 0.1.0 | `make install` |

Then:

    make                  # build/bin/polout, build/bin/poprg2lout
    make test             # unit and case tests; needs no lout
    make install          # into ~/.local (PREFIX), or
    make install PREFIX=/usr/local DESTDIR=...
    make manuals          # lout's four manuals in PDF, in build/manuals
    make install-manuals  # them, into $(PREFIX)/share/doc/polout
    make uninstall

`make install` installs the programs in `$(PREFIX)/bin` and lout's
library in `$(PREFIX)/lib/polout`, where the installed polout looks
for it, and ends with the library's initializing run (`polout -x`).
`polout -V` says where it looks. `make valgrind` runs the tests under
valgrind. Testing against the original (`make case`, `make compare`)
needs lout 3.41 built from source, with and without PDF compression,
in `REFERENCE` and `REFERENCEZ` (see AGENTS.md); ghostscript, poppler-utils and qpdf are used to
check PostScript and PDF output, and `tools/rendercompare` renders
polout's PDF beside lout's PostScript. A few cases need the version
of gs named in their `gs` file, and are skipped elsewhere.

## Lout's manuals

`manuals/` holds lout 3.41's four manuals, by Jeffrey H. Kingston,
unchanged: the design paper (`design`), the Expert's Guide (`expert`,
the language), the User's Guide (`user`, the packages) and the
introductory slides (`slides`). Their author owns their copyright and
lets them be copied and modified freely if his authorship is
acknowledged ([manuals/README](manuals/README)). `make manuals` sets
them in PDF with polout; they describe lout, so where they say `lout`
and `prg2lout`, read `polout` and `poprg2lout`, and polout's own
additions are in [docs/user](docs/user).

## Releases

Each release on GitHub has the source, `polout-x.y.z.tar.gz`, lout's
four manuals set by polout (`lout-*.pdf`), their SHA-256 sums in
`SHA256SUMS`, and `SHA256SUMS.asc`, that file signed
with gpg by T. Kurt Bond's key,
`2A83 B710 14EF CA1C 8F30  FB40 E4C8 24CF 66BC 045C`. To check a
download:

    gpg --verify SHA256SUMS.asc SHA256SUMS
    sha256sum -c SHA256SUMS      # Linux, FreeBSD
    cksum -a sha256 -c SHA256SUMS                  # NetBSD (silent if it matches)
    sha256 -C SHA256SUMS polout-x.y.z.tar.gz       # OpenBSD

The release's tag, `vx.y.z`, is signed with the same key
(`git tag -v vx.y.z`). [NEWS.md](NEWS.md) says what each release
changed.

## Licence

Lout is under the GNU General Public License, version 3 or (at your
option) any later version. polout is a translation of it, so it is
under the same licence; see `COPYING` and PLAN.md, decision 1.
