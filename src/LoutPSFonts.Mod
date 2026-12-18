MODULE LoutPSFonts;
(* LoutPSFonts: the OpenType and TrueType fonts the PostScript back end
   embeds (PLAN.md, Phase 14.3.7, decisions 25 and 26), made when the
   last page is printed, when every face is known.

   One font is embedded for each PostScript name (@Name) that an open
   font's face has, under that name, which the pages already ask for
   (%%IncludeResource, LoutRecode). Its subset keeps every glyph that
   a code of the mapping of a face of that name gives, not only those
   the pages show: PostScript's @Graphic may show any of them, and
   what it shows is not known. Faces of one name whose metrics files
   differ are taken to be the first's. A CID-keyed CFF font, whose
   glyphs have no names to be shown by, is embedded as a CIDFont under
   a FontType 3 font that shows them by name (decision 51). A font that
   cannot be embedded, a damaged one, is warned of and left needed, as
   an AFM file's font is.

   New code for polout, under the GNU General Public License, version 3
   or later (COPYING). *)

IMPORT LoutDiag, LoutIO, LS := LoutStrings, N := LoutNodes,
  Fonts := LoutFonts, Maps := LoutMaps, OT := LoutOpenType,
  Cff := OpenTypeCff, Subset := OpenTypeSubset, PSF := OpenTypePS;

TYPE
  Embed = POINTER TO RECORD
    next: Embed;
    name, metrics: LS.String;  (* @Name, @Metrics *)
    font: OT.Font;
    keep: Cff.Used;            (* by glyph *)
    names: Cff.Names;          (* by glyph: the first name it is shown by *)
    enc: PSF.Encoding;         (* the first face's *)
    glyphs: PSF.Glyphs;        (* each name shown by, and its glyph *)
    n: LONGINT;
    res: OT.Bytes;             (* the resource, NIL if not made *)
    len: LONGINT
  END;

VAR
  embeds, last: Embed;
  level3: BOOLEAN;

PROCEDURE Find(name: ARRAY OF CHAR): Embed;
  VAR m: Embed;
BEGIN
  m := embeds;
  WHILE (m # NIL) & ~LS.Equal(m.name^, name) DO m := m.next END;
  RETURN m
END Find;

PROCEDURE NewName(s: ARRAY OF CHAR): Cff.Name;
  VAR n: Cff.Name;
BEGIN
  NEW(n, LS.Length(s) + 1); COPY(s, n^); RETURN n
END NewName;

(* g shown by name, if no glyph is yet *)
PROCEDURE AddGlyph(m: Embed; name: Cff.Name; g: LONGINT);
  VAR i: LONGINT; gs: PSF.Glyphs;
BEGIN
  FOR i := 0 TO m.n - 1 DO
    IF m.glyphs[i].name^ = name^ THEN RETURN END
  END;
  IF m.n = LEN(m.glyphs^) THEN
    NEW(gs, 2 * m.n);
    FOR i := 0 TO m.n - 1 DO gs[i] := m.glyphs[i] END;
    m.glyphs := gs
  END;
  m.glyphs[m.n].name := name; m.glyphs[m.n].gid := g; INC(m.n);
  m.keep[g] := TRUE;
  IF m.names[g] = NIL THEN m.names[g] := name END
END AddGlyph;

(* A face, for Fonts.EachFace *)
PROCEDURE Face(face: N.Word; psName, metrics: ARRAY OF CHAR; f: Fonts.Font);
  VAR m: Embed; c, g: LONGINT; name: Cff.Name; first: BOOLEAN; s: LS.String;
BEGIN
  IF (f = NIL) OR (f.open = NIL) THEN RETURN END;
  m := Find(psName); first := m = NIL;
  IF first THEN
    NEW(m); m.next := NIL;
    IF last = NIL THEN embeds := m ELSE last.next := m END;
    last := m;
    m.name := LS.New(psName); m.metrics := LS.New(metrics);
    m.font := f.open.font;
    NEW(m.keep, m.font.numGlyphs); NEW(m.names, m.font.numGlyphs);
    FOR g := 0 TO m.font.numGlyphs - 1 DO m.keep[g] := FALSE; m.names[g] := NIL END;
    IF m.font.numGlyphs > 0 THEN m.keep[0] := TRUE END;
    FOR c := 0 TO 255 DO m.enc[c] := NIL END;
    NEW(m.glyphs, 64); m.n := 0; m.res := NIL; m.len := 0
  ELSIF ~LS.Equal(m.metrics^, metrics) THEN RETURN
  END;
  FOR c := 1 TO 255 DO
    g := f.open.gid[c];
    IF (g > 0) & (g < m.font.numGlyphs) & (face.fontMapping # 0) THEN
      s := Maps.CharName(face.fontMapping, CHR(c));
      name := NewName(s^);
      AddGlyph(m, name, g);
      IF first THEN m.enc[c] := name END
    END
  END
END Face;

(* The fonts to embed, made: each face's glyphs gathered, each font's
   subset made and written as a resource *)
PROCEDURE Make*;
  VAR m: Embed; ok: BOOLEAN; sub: OT.Bytes; subLen: LONGINT;
    why: ARRAY 256 OF CHAR;
BEGIN
  embeds := NIL; last := NIL; level3 := FALSE;
  Fonts.EachFace(Face);
  m := embeds;
  WHILE m # NIL DO
    ok := Subset.Subset(m.font, m.keep, m.name^, m.names, sub, subLen, why);
    IF ok THEN
      IF (m.font.outlines = OT.cff) & m.font.cffFont.cid THEN
        ok := PSF.CidType3(m.font, sub, subLen, m.name^, m.enc, m.glyphs, m.n,
          m.res, m.len, why);
        IF ok THEN level3 := TRUE END
      ELSIF m.font.outlines = OT.trueType THEN
        ok := PSF.Type42(m.font, sub, subLen, m.name^, m.enc, m.glyphs, m.n,
          m.res, m.len, why)
      ELSE
        ok := PSF.Type2(sub, subLen, m.name^, m.enc, m.glyphs, m.n, m.res,
          m.len, why);
        IF ok THEN level3 := TRUE END
      END
    END;
    IF ~ok THEN
      m.res := NIL;
      LoutDiag.Begin(49, 24, "font %s not embedded in PostScript (%s)",
        LoutDiag.warn, LoutDiag.none);
      LoutDiag.S(m.name^); LoutDiag.S(why); LoutDiag.End
    END;
    m := m.next
  END
END Make;

(* Whether a font named name is embedded, for Fonts.Needed *)
PROCEDURE Supplied*(name: ARRAY OF CHAR): BOOLEAN;
  VAR m: Embed;
BEGIN
  m := Find(name); RETURN (m # NIL) & (m.res # NIL)
END Supplied;

(* Whether any font is embedded *)
PROCEDURE Any*(): BOOLEAN;
  VAR m: Embed;
BEGIN
  m := embeds;
  WHILE (m # NIL) & (m.res = NIL) DO m := m.next END;
  RETURN m # NIL
END Any;

(* Whether a font embedded needs LanguageLevel 3: a CFF font's
   FontSet resource, and a CIDFont *)
PROCEDURE Level3*(): BOOLEAN;
BEGIN RETURN level3
END Level3;

(* The DSC comment's lines of the fonts embedded, after the first
   line of %%DocumentSuppliedResources *)
PROCEDURE ListSupplied*(fp: LoutIO.File);
  VAR m: Embed;
BEGIN
  m := embeds;
  WHILE m # NIL DO
    IF m.res # NIL THEN
      LoutIO.String(fp, "%%+ font "); LoutIO.String(fp, m.name^); LoutIO.Ln(fp)
    END;
    m := m.next
  END
END ListSupplied;

(* Each font embedded, as its resource *)
PROCEDURE Write*(fp: LoutIO.File);
  VAR m: Embed;
BEGIN
  m := embeds;
  WHILE m # NIL DO
    IF m.res # NIL THEN LoutIO.Bytes(fp, m.res^, 0, m.len) END;
    m := m.next
  END
END Write;

(* Forgets the fonts, which take room *)
PROCEDURE Clear*;
BEGIN embeds := NIL; last := NIL; level3 := FALSE
END Clear;

BEGIN Clear
END LoutPSFonts.
