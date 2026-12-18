# OpenType and TrueType fonts

polout can set a document in an OpenType (`.otf`) or TrueType
(`.ttf`) font, read from the font file itself, where lout reads only
AFM files, which hold the metrics of Type 1 fonts and of the
PostScript printer's built-in fonts. Nothing new is written in the
document: a font is declared with `@FontDef`, as any font is, and its
`@Metrics` names the font file instead of an AFM file (PLAN.md,
Phase 14.3, decisions 24 to 27).

## Declaring a font

Each face is one `@FontDef`, usually kept in a database file of its
own, which the document names with `@Database @FontDef`:

    { @FontDef
        @Tag { LSerif-Base }
        @Family { LSerif }
        @Face { Base }
        @Name { LibertinusSerif-Regular }
        @Metrics { LibertinusSerif-Regular.otf }
        @Mapping { LtLatin1.LCM }
    }

    { @FontDef
        @Tag { LSerif-Slope }
        @Family { LSerif }
        @Face { Slope }
        @Name { LibertinusSerif-Italic }
        @Metrics { LibertinusSerif-Italic.otf }
        @Mapping { LtLatin1.LCM }
    }

- `@Tag` is the family and face joined by `-`, and `@Family` and
  `@Face` are the names the document uses, as in
  `{ LSerif Slope } @Font`. The faces `Base`, `Slope`, `Bold` and
  `BoldSlope` are the ones `@I`, `@B` and `@BI` ask for.
- `@Metrics` ending in `.otf` or `.ttf` (in either case) names a font
  file. It is found as an AFM file is: in the directories given by
  `-F`, then in the library's `font` directory.
- `@Name` is the name the output gives the font. The font is
  embedded under it, so it need not be the font's own PostScript
  name, but if the two differ polout warns (37.31), as it does when
  an AFM file's `FontName` differs. The font's PostScript name is the
  first in its `name` table that the OpenType specification allows:
  1 to 63 printable ASCII characters, none of `[](){}<>/%`.
- `@Mapping` is the character map (LCM file), which says which glyph
  name each of the 256 input codes shows. `LtLatin1.LCM` gives
  Latin-1. A code shows the glyph of that name, found by the font's
  own glyph names, or else through the name's Unicode value and the
  font's `cmap`. A code whose glyph the font lacks is replaced by a
  space, with a warning, as for an AFM font.
- `@ExtraMetrics` cannot be given with a font file (error 37.74).

The document then reads the database and uses the family:

    @Database @FontDef { myfonts }
    @SysInclude { doc }
    @Document
      @InitialFont { LSerif Base 11p }
    //
    @Text @Begin
    ...
    @End @Text

A family may mix font files and AFM files, face by face.

`@Metrics` may also give a font file's absolute path, in quotes, as
in `@Metrics { "/usr/share/fonts/urw-base35/URWBookman-Light.otf" }`;
then no `-F` is needed. Unquoted, a name beginning with `/` is fatal
error "illegal font metrics file name (quotes needed?)".

## Making the databases

`tools/mkfontdefs` writes a database for each family of the fonts it
is given, `<Family>.ld`, into the directory `-o` names:

    tools/mkfontdefs -o ~/fontdefs ~/.fonts /usr/share/fonts/lm
    tools/mkfontdefs -o ~/fontdefs        # every font fc-list knows

Each family's name is its typographic family with everything but
letters and digits taken out (`Noto Serif` is `NotoSerif`), and each
face's its subfamily (`SemiBoldItalic`). Regular, Italic, Bold and
Bold Italic are named `Base`, `Slope`, `Bold` and `BoldSlope`, and
also `Roman`, `Italic` and `BoldItalic`, the faces lout's packages
ask for; a family without those names gets them from its faces'
weights and slopes (URW Bookman's `Light` is its `Base`). A face
beginning with a digit has the digits moved to its end (Latin
Modern's `10 Regular` is `Regular10`), since in a font change a
word beginning with a digit is a size. `@Family` and `@Face` are
quoted, since a family or face holding a digit (`C059`, Latin
Modern's) is error 37.12 or 37.13 unquoted, in lout as in polout.
`@Metrics` is the file's
absolute path, so no `-F` is needed, and `@Mapping` is
`LtLatin1.LCM`, or the file `-m` names. Font collections (`.ttc`,
`.otc`) are left out, and a variable font gives its default instance.
The tool's first comment says the rest.

## What is read from the font

The metrics are those an AFM file of the font would give: each
glyph's advance width and bounding box in thousandths of an em, the
kerning of the font's `kern` feature (`GPOS`), or else of its `kern`
table, and the ligatures of its `liga` feature (`fi`, `ffl` and the
like) whose glyphs all have codes. The descriptor (heights,
underline) comes from the font's `head`, `hhea`, `OS/2` and `post`
tables. The input is still 8-bit, so each face shows at most 255 of
the font's glyphs, those its mapping names.

Each character is drawn with the glyph the font's own `cmap` gives
its name, so a font whose `cmap` gives several characters one glyph
(Font Awesome's lowercase letters are its capitals) draws each with
it, and a font whose `cmap` is not what its glyphs' names say draws
what the `cmap` says: StandardSymbolsPS gives Latin-1's code points
Symbol's glyphs, so it wants Symbol's mapping, not `LtLatin1.LCM`.
In PDF, text copied from a glyph that several characters share is
one of them, the one whose name is the glyph's, else the first.
A font may have any number of ligatures.

A glyph whose outline cannot be read gets warning 37.72, and is set
with its width but drawn as nothing. A file polout cannot read at all,
such as a font collection (`.ttc`), is fatal error 37.71.

## The back ends

- **PDF**: each face used is embedded as a subset of the glyphs the
  document shows, named `ABCDEF+Name`, with a `ToUnicode` map, so its
  text can be searched and copied. TrueType fonts are embedded as
  `FontFile2`, CFF (`.otf`) fonts as `FontFile3`. `@Graphic` can show
  text in them too.
- **PostScript**: each font is embedded in the document's setup,
  under its `@Name`, a TrueType font as a Type 42 font and a CFF font
  as a FontType 2 font. Its subset keeps every glyph its mappings
  name, so that PostScript in `@Graphic` may show any of them. A CFF
  font makes the document LanguageLevel 3. A CID-keyed CFF font, whose
  glyphs have no names, is embedded as a CIDFont, under a FontType 3
  font of its `@Name` that shows each glyph by name. A font whose
  subset cannot be made is not embedded (warning 49.24), and must be
  supplied to the printer as an AFM font's is.
- **Plain text**: only the metrics are used.

## Licences

A font's licence may restrict embedding it in documents. polout
does not act on the font's own embedding flags (`OS/2`'s `fsType`,
PLAN.md decision 28): it embeds a subset of every font it is given,
even one whose flags forbid embedding. Check the licence of a font
before distributing documents that embed it.
