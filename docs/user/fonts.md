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
  an AFM file's `FontName` differs.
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

## What is read from the font

The metrics are those an AFM file of the font would give: each
glyph's advance width and bounding box in thousandths of an em, the
kerning of the font's `kern` feature (`GPOS`), or else of its `kern`
table, and the ligatures of its `liga` feature (`fi`, `ffl` and the
like) whose glyphs all have codes. The descriptor (heights,
underline) comes from the font's `head`, `hhea`, `OS/2` and `post`
tables. The input is still 8-bit, so each face shows at most 255 of
the font's glyphs, those its mapping names.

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
  glyphs have no names, is not embedded (warning 49.24), and must be
  supplied to the printer as an AFM font's is.
- **Plain text**: only the metrics are used.

## Licences

A font's licence may restrict embedding it in documents. polout
does not act on the font's own embedding flags (`OS/2`'s `fsType`,
PLAN.md decision 28): it embeds a subset of every font it is given,
even one whose flags forbid embedding. Check the licence of a font
before distributing documents that embed it.
