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
