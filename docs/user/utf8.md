# UTF-8 input

polout reads a document written in UTF-8 when given `-8`, an option
of its own (PLAN.md, Phase 14.4, decisions 29 to 34). Without `-8`
it reads bytes, as lout does, each byte a code in its font's
encoding: Latin-1 for the usual fonts, whose `@Mapping` is
`LtLatin1.LCM`.

    polout -8 report.lout > report.ps
    polout -8 -PDF report.lout > report.pdf
    polout -8 -p report.lout > report.txt

A file found in polout's library (`include`, `data`, `font`, `maps`,
`hyph`, `locale`) is read as before, byte by byte, under `-8` too
(decision 32): its words are codes, as lout reads them. Every other
file is UTF-8: the files on the command line and what they include,
`@Verbatim` and `@RawVerbatim` files, filter output and the
document's own databases, and any file found through `-I` or `-D`
outside the library.

## How characters are set

A word keeps its characters until it is set. Then each character is
turned into the code of the word's font that stands for it: the code
whose glyph name, in the font's `@Mapping` file, names that
character by the Adobe Glyph List (or as `uniXXXX`). So `é` in Times
is code 233 (`eacute` in `LtLatin1.LCM`), and a font mapped by
`LtLatin2.LCM` sets `ő` and `č` from the same UTF-8 document. The
output is then what lout writes for the same document in the
encoding the fonts' mappings give.

- A character below 128 is its own code, in any font: `a` in Symbol
  is Symbol's code 97, α, as it is in lout.
- A character the font has no code for is set as a space, with
  warning 37.80, which names the character and the font: `€` and
  `Ā` in Times, or `é` in Symbol.
- `@Char` names a glyph, as before.
- In a quoted word, `\ddd` of 128 or more is a code of the word's
  font, not a character (decision 34): `{ Symbol Base } @Font "\345"`
  is Symbol's ∑, as in lout. Such a word is set as it is written,
  code by code. A quoted word that has both `\ddd` over 127 and
  typed UTF-8 is set as bytes, with warning 2.51.

## Bad input

A byte sequence that is not UTF-8 is error 2.50, at its line and
column (columns count characters), and each of its bytes is read as
`?`. A Latin-1 document given `-8` by mistake shows each accented
letter this way.

## What leaves the program

- **PostScript and PDF** are written as without `-8`: the page
  content holds the fonts' codes.
- **Plain text** (`-p`, `-P`) is written in UTF-8, each code turned
  back into its character through its font's mapping, so Symbol's
  `"\345"` prints as ∑ (decision 31). A code with no character (one
  whose glyph name the AGL does not know) is written as `?`. Symbol's
  α prints as `a`, since it is code 97, the ASCII letter.
- **Messages** are in UTF-8: a word they quote is shown as it was
  typed, and a code as its character.
- **Database files** (`.li`, `.ld`, the cross-reference database
  `lout.li` and the index files) are written in UTF-8 and read back
  as UTF-8 by the next run; a word set from `\ddd` codes is written
  as a quoted word with `\ddd`. So cross-reference tags and index
  entries may hold any characters, and sort by character (byte order
  in UTF-8 is character order). A document's databases must be made
  again if it changes between `-8` and no `-8`.
- **PDF link targets** are named from their tags, one `_` for each
  character outside ASCII, as lout names them from Latin-1.
- **PDF document information** (`__title=`, `__author=` and the
  others, written with `@Graphic`) is written in Latin-1 if every
  character has a Latin-1 code, else in UTF-16 (with its byte order
  mark), as PDF's text strings may be.
- **File names** are used as they are written, in UTF-8.
