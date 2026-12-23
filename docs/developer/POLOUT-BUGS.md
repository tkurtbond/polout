# Bugs in polout

Bugs found in polout's own code, as distinct from bugs in the C it
ports, which PLAN.md lists as "Upstream bugs". Each entry says how it
was found, what it does, its cause, its fix and the case that tests
it. Numbers are never reused.

## 1. A word joined from shorter ones skips the split [fixed 2026-12-04]

- **Found:** 2026-12-04, making a demonstration of `-8` with Noto
  Emoji, after Phase 14.5.
- **What:** under `-8`, a word with more characters beyond its font's
  mapping than a page of the face holds is to be split into pieces,
  each on a page of its own (PLAN.md, Phase 14.5, `MapPages`). A word
  made by joining shorter words was not split: it gave warning 37.81
  ("too many different characters in one word") and had characters
  replaced by spaces. The reader makes each emoji a word of its own,
  so 150 emoji written with no spaces did this; so does a word
  followed by a quoted word with no space between.
- **Cause:** `ManifestAcat` (`src/LoutManifest.Mod`) calls `MapPages`
  on each word as it manifests it, and only then joins adjacent words
  with no gap between them, so the joined word was never split.
- **Fix:** `ManifestAcat` splits each word it joined, once all are
  joined. The split word must keep the joined word's underline flag:
  without it `FixAcatCol` (`src/LoutPrint.Mod`) halted with code 105
  on the ACAT of pieces.
- **Case:** `utf8-page-joined`.

## 2. A split word's pieces are drawn over each other [fixed 2026-12-04]

- **Found:** 2026-12-04, checking case `utf8-page-joined` by eye; also
  in the committed `utf8-page-overflow-pdf`.
- **What:** where one piece of a split word ends and the next begins,
  the next piece was drawn over the last letters of the one before
  (in `utf8-page-overflow-pdf`, the Ž that begins the second piece
  covered the ż that ends the first, 55.7 units or about 2.8pt).
- **Cause:** a word's width is the sum of its characters' widths at
  its font's size, each truncated to whole units (`ScaleInto` and
  `WordSize` in `src/LoutFonts.Mod`, as lout's `FontChange` and
  `FontWordSize` do), while PostScript and PDF draw its glyphs at
  their full widths. Between ordinary words the space hides this.
  The pieces of a split word are joined with no space, so the next
  piece starts where the truncated widths end: about half a unit
  short per glyph, which over 125 glyphs is plain to see.
- **Fix:** the gap `MapPages` puts between pieces is marked
  (`pageJoin`, a field of polout's in GAP_OBJ, copied by
  `CopyObject`), and when an ACAT is sized (`SizeCatParallel`,
  `src/LoutSize.Mod`) such a gap is given `LoutFonts.Shortfall` of
  the piece before it: how far the piece is drawn beyond its size.
  That is its glyphs' widths from the unscaled face (with PDF's
  kerns, also unscaled, as `LoutPDF.PrintWord` draws them;
  PostScript's kerns are sized, as `LoutPostScript` draws them),
  taken to the piece's size and rounded, less its size. Only
  `MapPages` marks its gaps, so small capitals, which lout joins
  the same way, are still set as lout sets them. The pieces in
  `utf8-page-overflow` and `utf8-page-overflow-pdf` moved by 58
  and 56 units, and render without overlap in ghostscript and
  poppler at 600 dpi.
- **Case:** `utf8-page-overflow`, `utf8-page-overflow-pdf`,
  `utf8-page-joined`.

## 3. `@Rotate` sizes differ on 32-bit x86 [fixed 2026-12-05]

- **Found:** 2026-12-05, setting lout's manuals with `gmake manuals`
  on OpenBSD 7.9 i386: the design and expert manuals'
  PDF differed from Fedora's (and OpenBSD amd64's), a few `@Rotate`d objects
  a unit apart (design page 38's arrows, expert pages 19 and 46),
  and the interpreter's coordinates off by a thousandth after them.
- **What:** an object rotated by `@Rotate` could be a unit smaller
  on i386 than on hosts with SSE, so that what followed it moved: a
  30° arrowhead 0.12c wide was given a size of -1 where the
  C, and polout elsewhere, give -2 (`68 -1 0 -1 ... LoutGr2` for
  `68 -2 0 -1 ... LoutGr2`), in PostScript and PDF alike.
- **Cause:** `RotateSize` (`src/LoutConstraints.Mod`, from z34.c's)
  computes the rotated corners in `LONGREAL`, with libm's `atan2`,
  `sqrt`, `cos` and `sin`, and truncates them to units. The C does
  this in `double`. On i386 poc's arithmetic is the x87's, whose
  registers keep 64 bits of mantissa between operations and in local
  variables, so a corner that is 34.0 in double was 33.99... there,
  and truncated to 33. Phase 5 rounded the `REAL` results that are
  truncated or printed to a float (`LoutLibc.Float`), and Phase 14.2
  the interpreter's arithmetic; `RotateSize`'s doubles were missed.
- **Fix:** each operation of `RotateSize`, and each of libm's
  results, is rounded to a double (`LoutLibc.Double`), as SSE's
  arithmetic and the C's are. No expected output changed on Fedora;
  lout's four manuals set on OpenBSD i386 are now the same as Fedora's but
  for the time the User's Guide prints, and Fedora's are unchanged.
  The other `LONGREAL` arithmetic was looked at: `LoutGaps.Degrees`
  is exact; `OpenType.ThousandthsReal` divides font units by units
  per em before rounding, which double rounding could change only
  for a quotient within an ulp of a half or whole, and is left.
- **Case:** `rotate-arrows` (the design manual's `@DoubleArrow`,
  made with the reference), which fails on OpenBSD i386 without the fix.

## 4. A sub-subsection's bookmark ends a first run [fixed 2026-12-05]

- **Found:** 2026-12-05, by another session setting a small book
  with all four levels of heading: polout stopped with "fatal error:
  too many error messages", exit status 1, even with `-r3`, where
  lout 3.41 ran to the end with status 0. The same book with three
  levels ran.
- **What:** on a run without a cross-reference database (a first
  run, or `-s`), a book whose headings go down to `@SubSubSection`
  ended with message 28.6 partway through its messages.
- **Cause:** `@Bookmark` (decision 39, `LoutManifest`) manifests a
  copy of the heading's title to read its text, inside an error
  block that is never printed, to drop the messages that the
  heading's own copy gives as well. But such a block holds its
  messages until it is left, and there is room for only twenty (the
  C's `MAX_ERRORS`). A sub-subsection's number holds unresolved
  `@ChapterList`, `@SectionList`, `@SubSectionList` and
  `@SubSubSectionList` references, more than twenty messages for one
  title. lout has no `@Bookmark`, so it never held them.
- **Fix:** `LoutDiag.Silence` and `Unsilence`, polout's own: in
  between, warnings are dropped, neither written nor held, so no
  limit applies; fatal errors are still fatal. `@Bookmark` uses them
  in place of the error block. The book's messages, on its first run
  and with `-r3`, are now the same as lout's, and its PostScript is
  too but for the bookmarks' pdfmarks (checked on Fedora).
- **Case:** `bookmark-subsubsection` (made with polout, `differs`
  for the pdfmarks; its messages are the reference's), which fails
  without the fix; and `LoutDiagTest` for `Silence`.

## 5. A word after a `Q` is coded for the font set inside its `q` [fixed 2026-12-09]

- **Found:** 2026-12-09, setting the User's Guide in Optima (a
  TrueType font) in PDF: on page 182 the `striped @Texture` example
  showed as `WXVMTIH$8I\XYVI`, in the text and on the page.
- **What:** in PDF, a word in an AFM font that came after a `@Graphic`
  (here a `@Box` in a table cell) in an OpenType or TrueType font was
  written as that font's two-byte glyph ids, and so shown as pairs of
  wrong characters in the AFM font.
- **Cause:** the back end set the graphic's font inside its `q`, and
  the `Q` after it restored both PDF's font and the back end's
  `currentfont`, so the next word needed no `Tf`. But
  `LoutPDFWriter`'s `current`, the font `Tf` last set, which says
  whether a word goes out as bytes or as glyph ids, was not kept with
  `q` and `Q`, and stayed the graphic's. lout has no open fonts, and
  every AFM font's codes are bytes, so this could not show there.
- **Fix:** `LoutPDFWriter.Push` saves `current` with the origin and
  matrix, and `Pop` restores it.
- **Case:** `otf-pdf-font-after-q` (made with polout, `differs`),
  whose "After." was `#HVGT` without the fix.

## 6. A string texture's font makes poppler rebuild the file [fixed 2026-12-09]

- **Found:** 2026-12-09, with item 5: `pdffonts` (poppler 26.01.0) on
  the User's Guide in PDF printed "Internal Error: xref num 966484979
  not found but needed, try to reconstruct", in Times as well as
  Optima. `qpdf --check` passed it.
- **What:** in PDF, a `string @Texture` whose font is not embedded
  (Times-Roman, by default) wrote its font dictionary direct in the
  tiling pattern's resources. poppler names a direct font by a hash
  of the dictionary that it then looks up as an object number, so its
  tools report a missing object and rebuild the cross-reference
  table, and pdffonts lists no fonts. The PDF is not invalid, but
  other programs give every font its own object.
- **Fix:** `LoutPDFWriter.WritePatterns` writes such a font as an
  object of its own, after the pattern's, and refers to it.
- **Case:** `pdf-texture-string-font` (made with polout, `differs`),
  which pdffonts reads without the message; `pdf-textures` and
  `pdf-textures-bad` were made again, differing only by the new
  object and the renumbering.

## 7. `glyphshow` is not an operator in PDF [fixed 2026-12-17]

- **Found:** 2026-12-17, after decision 51: a `@Graphic` showing a
  CID-keyed font's glyphs by name, as `CidType3`'s `BuildGlyph` does,
  could not be drawn in PDF.
- **What:** the PostScript interpreter that draws `@Graphic` in PDF
  (Phase 14.2) had no `glyphshow`, for any font, so a graphic that
  used it was not drawn in full, with warning 50.10.
- **Fix:** `LoutPS.OpGlyphShow` takes a name or a string and asks the
  device; `LoutPDFDevice.GlyphShow` shows the glyph by the code the
  font's mapping gives it, as `show` does (`LoutFonts.GlyphCode`), else,
  in an OpenType or TrueType font, by its glyph id, kept in the subset
  and given its name in `ToUnicode` (`LoutPDFWriter.GlyphText`). A
  glyph the font does not have is warning 50.10 and no advance, where
  PostScript shows `.notdef`.
- **Cases:** `pdf-glyphshow` (Times, by code, and a missing glyph) and
  `otf-pdf-glyphshow` (by code and by glyph id, in a name-keyed and a
  CID-keyed CFF font), made with polout (`differs`).
