# NEWS

What changed in each release of polout and poprg2lout, newest first.
Each section is `## x.y.z (yyyy-mm-dd)`; `make dist` refuses a version
without one. What is not yet released is under `## Unreleased`.

## Unreleased

- **Faster**: a word's text is allocated once, not twice, which takes
  about a tenth off the time the User's Guide takes in PostScript.
  Copies of a word share its text, nodes are smaller, and links are made
  and removed with less work, which take off about another fifth in
  PostScript and a seventh in PDF.
- **A locale whose sort order can't be set no longer stops polout**, as
  it stops lout (PLAN.md, upstream bug 88). On NetBSD that was every
  UTF-8 locale. polout still warns, `unable to initialize collation`,
  and sorts by byte.
- **The version strings say that the programs are ports**: `polout
  Version x.y.z (ported from Basser Lout 3.41)` and `poprg2lout Version
  x.y.z (ported from prg2lout 2.5)`, in `--version` and `-V`, PostScript's
  `%%Creator`, PDF's `/Creator` and `/Producer`, and database indexes,
  which are made again once for it.

## 0.5.0 (2026-12-23)

- **A font's glyph shared by several characters is set for each of
  them.** Some fonts draw their lowercase letters with their capitals'
  glyphs, say, and lowercase text in them came out as spaces. A font
  may also have any number of ligatures: a font file with too many,
  such as Font Awesome 6 Free, or an AFM file with more than about 500
  entries of them, was a fatal error, in lout too (PLAN.md, decision
  46, upstream bug 86). Tests `otf-shared-glyph`,
  `otf-pdf-shared-glyph`.
- **CID-keyed OpenType fonts** are embedded in PostScript, where
  polout warned that it could not embed them (decision 51). The
  PostScript needs LanguageLevel 3. Tests `otf-cid`, `otf-pdf-cid`.
- **`tools/mkfontdefs`**, new, writes `@FontDef` databases for the font
  files or directories it is given, or for every font installed
  ([docs/user/fonts.md](docs/user/fonts.md)).
- **`glyphshow` in a `@Graphic`** is drawn in PDF, where such a graphic
  was not drawn in full (polout bug 7). Tests `pdf-glyphshow`,
  `otf-pdf-glyphshow`.
- Fixed: a character a font lacks took its unaccented form's metrics
  even when the font lacks that too; it is now a space, with warning
  37.60 (upstream bug 87). Test `afm-unaccented-missing`.
- Fixed, in PDF: the word after a `Q` could be set in the wrong
  characters, when an OpenType font was set inside the matching `q`
  (polout bug 5); and a texture made of a string made poppler rebuild
  the file (polout bug 6). Tests `otf-pdf-font-after-q`,
  `pdf-texture-string-font`.
- **Building polout needs one more library**, pofonts, which has
  polout's OpenType modules, now shared with poroff. The README lists
  every library with the version it needs, pounicode among them, which
  it left out before; all of them have releases.

## 0.4.0 (2026-12-05)

- **`SOURCE_DATE_EPOCH`**, as lout's GitHub fork has it: when set to
  a number of seconds since 1970, it is the time `@Moment&&now`
  gives, and the creation date of PostScript and PDF, so that output
  can be reproduced (PLAN.md, decision 44). The time is local, as in
  the fork; set `TZ=UTC0` too for UTC. Tests `epoch-ps`,
  `epoch-pdf`.
- **`--help` and `--version`**, as the fork has them: the usage
  message and the version on standard output. Tests `option-help`,
  `option-version`.
- **An `@HSpan` or `@VSpan` out of place no longer stops the run**
  with "assertion failed (105)", as when a document uses `@Tbl`
  without `@SysInclude { tbl }`; it is an empty object, as warning
  12.15 says (upstream bug 84; lout fails too). Nor does
  `x @StartHSpan y` outside a table (upstream bug 85). Tests
  `span-out-of-place`, `start-hspan-not-in-column`.

## 0.3.0 (2026-12-05)

- **An object too high for any page overflows it.** Such an object,
  a `@Display` more than twice as high as the page's text, say, now
  overflows its page, with the new warning 19.16 or 19.17, "object
  too high for ... space; page will overflow", in every back end.
  lout 3.41 warns "will try elsewhere" and loses the rest of the
  document; the User's Guide in plain text, for one, stopped in its
  table of contents (PLAN.md, decision 43). Tests
  `tall-object-plain`, `tall-object-ps`.
- **Lout's source** is recorded: Kingston's 3.41 tarball, from
  <http://jeffreykingston.id.au/lout/>, and what William Bader's
  GitHub fork changes since, and which of it polout takes
  ([docs/developer/lout-github-fork.md](docs/developer/lout-github-fork.md)).

## 0.2.0 (2026-12-05)

- **Lout's manuals** are in `manuals/`, unchanged; `make manuals`
  sets them in PDF and `make install-manuals` installs them in
  `$(PREFIX)/share/doc/polout`. Each release has them in PDF beside
  the source.
- **Ada and Oberon-2 programs.** New packages `ada` and `oberon`
  (`@Ada`, `@Oberon`), and poprg2lout's `-lAda` and `-lOberon`:
  Ada 2022's reserved words in any case, attributes, based numbers
  and `""` in strings; Oberon-2's nested comments. Haskell's block
  comments nest too. See
  [docs/user/programs.md](docs/user/programs.md).
- **Straight quotes in programs.** Under `-8`, `@Char` reaches any
  glyph the font has, so `@Char quotesingle` is a straight quote;
  the program packages' new option `straightquotes { Yes }` (and
  poprg2lout's `-q`) sets a program's `'` and `` ` `` straight. See
  [docs/user/programs.md](docs/user/programs.md).
- **Fixed:** a book with sub-subsections ended its first run with
  "too many error messages", from the copies of headings' titles
  that make PDF bookmarks (polout bug 4).
- **Fixed:** `@Rotate` sizes on 32-bit x86 now match those of other
  hosts, so lout's manuals set there are the same as on x86-64
  (polout bug 3).

## 0.1.0 (2026-12-05)

The first release.

- **The port.** polout and poprg2lout are Basser Lout 3.41 and
  prg2lout ported to Oberon-2, built with poc. They read lout's
  packages, fonts, character maps, hyphenation patterns and databases
  unchanged, and write PostScript, PDF and plain text the same as
  lout 3.41's, but for the bugs in lout that polout fixes, which
  [docs/user/differences.md](docs/user/differences.md) lists, each
  with its test. Lout's four manuals come out the same as lout's in
  each form, after every run.
- **PDF does what PostScript does.** Mirrors, links, font widths and
  descriptors, JPEG and PNG images, textures, and `@Graphic` and EPS
  drawn by a PostScript interpreter in the PDF back end, so the
  diagram, graph, figure, pie and table packages and equations draw in
  PDF. EPS the interpreter can't run goes through `gs` when it is on
  `PATH`.
- **OpenType and TrueType fonts** (`.otf`, `.ttf` named by `@Metrics`),
  with kerning and ligatures, embedded as subsets in PDF and
  PostScript ([docs/user/fonts.md](docs/user/fonts.md)).
- **UTF-8 input** with `-8`, and any glyph a font has, through pages
  polout makes ([docs/user/utf8.md](docs/user/utf8.md)).
- **PDF bookmarks**: `level @Bookmark title`, and one for every
  heading of the doc packages, as `/Outlines` in PDF and pdfmarks in
  PostScript ([docs/user/bookmarks.md](docs/user/bookmarks.md)).
- `-z` writes PDF uncompressed.
- `make install` installs into `~/.local` by default (`PREFIX`), with
  lout's library in `$(PREFIX)/lib/polout`.
