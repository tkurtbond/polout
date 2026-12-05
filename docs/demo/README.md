# A demonstration of `-8`, OpenType fonts and PDF

`demo.pdf` is made from `demo.lout` by polout under `-8`, polout's own
option for UTF-8 input. It shows text in many alphabets, mathematics,
Chinese, Japanese (kanji, hiragana and katakana) and Korean, and
emoji. The fonts are all Noto, read straight from their `.ttf` and
`.otf` files, with no AFM files, and each `@FontDef` in `myfonts.ld`
has only `LtLatin1.LCM` as its mapping. polout sets every character
beyond Latin-1 from a page of the face that it makes as words need
one. `docs/user/utf8.md` and `docs/user/fonts.md` explain how.

To make it again, from the top of the tree:

    make demo

This runs `docs/demo/mkdemo build/bin/polout` when `demo.pdf` is older
than polout, its library or the files here. `mkdemo` takes the polout
to run (by default the `polout` on `PATH`). It runs polout in a new
directory under `$TMPDIR` (`make demo` sets that to `build/tmp`),
since a Lout run writes files beside its input, and removes the
directory when done.
It finds the fonts by file name under `$FONTDIRS`, or else under
`~/.fonts`, `~/.local/share/fonts`, `/usr/share/fonts` and
`/usr/local/share/fonts`:

- `NotoSerif-Regular.ttf`, `-Italic`, `-Bold` and `-BoldItalic`
- `NotoSansMath-Regular.ttf`
- `NotoEmoji-Regular.ttf` (the black and white emoji, not Noto Color
  Emoji)
- `NotoSerifCJK-Regular.ttc`

The CJK fonts come only as a collection (`.ttc`), and polout does not
read collections (error 37.71). `ttcface` therefore writes faces 0, 1
and 2 (Japanese, Korean and Simplified Chinese, in the order Google
ships them) as fonts of their own. Each is about 25 MB, so a run
takes about 75 MB under `$TMPDIR`.

What the demonstration shows besides what it says:

- Lout breaks lines only at spaces. A Chinese or Japanese sentence has
  none, so it is one word and cannot be broken. Here each sentence is
  short enough for its line.
- Lout ends a word where its last character's ink ends, not where its
  advance ends (`last_adjust`, z37.c), and polout does the same. In
  Korean, where a word can end in a glyph whose ink stops well short
  of its advance, such as 의, and the font's space is narrow, the space
  after such a word looks thin.
- A font from the CJK collections has some 65,000 glyphs. polout
  keeps glyph ids when it subsets a font, so each of the three CJK
  subsets is about 240 KB even for a few glyphs. Most of the PDF's
  size is these subsets.
