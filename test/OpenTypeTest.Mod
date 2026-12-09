MODULE OpenTypeTest;
(* Tests of OpenType on the test fonts (test/fonts, PLAN.md, Phase
   14.3.1): for each glyph that LtLatin1.LCM names, its code, width,
   name, box and ligatures, and the kern pairs among them, written as
   an AFM file writes them, in thousandths rounded as fontforge rounds
   (PLAN.md, 14.3.2), so that they can be compared with the AFM file
   that tools/mkafm writes from the same font. The expected output was
   so compared, 2026-12-04 (fontforge 20251009): the same lines, the
   KPX lines but for their order. Then the header fields, names the
   fonts do not have, NameUnicode's cases, and fonts that are not
   fonts. Then the charstrings of tools/mkcfftest's CFF tables, which
   use every Type 2 operator: each glyph's box, which that tool's
   comments give, and which fontforge gave too, but for H, where
   fontforge's roll leaves the stack as it was (PLAN.md, 14.3.3); and
   the table spoilt one byte at a time, as Bad spoils a font. *)

IMPORT Out, LoutIO, OT := LoutOpenType, Lib := OpenType, Agl := OpenTypeAgl, Cff := OpenTypeCff;

CONST maxCodes = 256;

VAR
  lcmName: ARRAY maxCodes OF ARRAY 32 OF CHAR;  (* "" if none *)

PROCEDURE ReadFile(name: ARRAY OF CHAR; VAR d: OT.Bytes; VAR len: LONGINT);
  VAR fp: LoutIO.File; n, i: LONGINT; b: OT.Bytes;
BEGIN
  fp := LoutIO.Open(name, "r");
  ASSERT(fp # NIL);
  NEW(d, 65536); len := 0;
  LOOP
    IF len + 65536 > LEN(d^) THEN
      NEW(b, 2 * LEN(d^));
      FOR i := 0 TO len - 1 DO b[i] := d[i] END;
      d := b
    END;
    n := LoutIO.Read(fp, d^, len, 65536);
    IF n <= 0 THEN EXIT END;
    INC(len, n)
  END;
  IF LoutIO.Close(fp) THEN END
END ReadFile;

(* The LCM file's names: lines of code, octal code, name *)
PROCEDURE ReadLcm(name: ARRAY OF CHAR);
  VAR d: OT.Bytes; len, i, j, code, field: LONGINT; w: ARRAY 64 OF CHAR;
    comment: BOOLEAN;
BEGIN
  FOR i := 0 TO maxCodes - 1 DO lcmName[i] := "" END;
  ReadFile(name, d, len);
  i := 0;
  WHILE i < len DO
    comment := d[i] = "#"; field := 0; code := -1;
    WHILE (i < len) & (d[i] # 0AX) DO
      WHILE (i < len) & ((d[i] = " ") OR (d[i] = 9X)) DO INC(i) END;
      j := 0;
      WHILE (i < len) & (d[i] > " ") DO
        IF j < LEN(w) - 1 THEN w[j] := d[i]; INC(j) END;
        INC(i)
      END;
      w[j] := 0X;
      IF (j > 0) & ~comment THEN
        IF field = 0 THEN
          code := 0; j := 0;
          WHILE w[j] # 0X DO code := code * 10 + ORD(w[j]) - ORD("0"); INC(j) END
        ELSIF (field = 2) & (code >= 0) & (code < maxCodes) & (w # "-none-") THEN
          COPY(w, lcmName[code])
        END;
        INC(field)
      END
    END;
    INC(i)
  END
END ReadLcm;

PROCEDURE Int(v: LONGINT);
BEGIN Out.Int(v, 0)
END Int;

(* The AFM file's character metrics and kern pairs for f *)
PROCEDURE Metrics(f: OT.Font);
  VAR c, c2, g, k, i: LONGINT; x0, y0, x1, y1: LONGREAL; gid: ARRAY maxCodes OF LONGINT;
    s: ARRAY 64 OF CHAR; l: OT.Ligature; ok: BOOLEAN;

  (* the code of glyph g, -1 if none; the first, as LoutMaps's *)
  PROCEDURE Code(g: LONGINT): LONGINT;
    VAR c: LONGINT;
  BEGIN
    FOR c := 0 TO maxCodes - 1 DO
      IF gid[c] = g THEN RETURN c END
    END;
    RETURN -1
  END Code;

BEGIN
  FOR c := 0 TO maxCodes - 1 DO
    gid[c] := 0;
    IF lcmName[c] # "" THEN gid[c] := OT.GlyphByName(f, lcmName[c]) END
  END;
  FOR c := 0 TO maxCodes - 1 DO
    g := gid[c];
    IF (g > 0) & (Code(g) = c) THEN
      ok := OT.Box(f, g, x0, y0, x1, y1);
      Out.String("C "); Int(c); Out.String(" ; WX ");
      Int(OT.Thousandths(f, OT.Advance(f, g), 0));
      Out.String(" ; N "); Out.String(lcmName[c]);
      IF ok THEN
        Out.String(" ; B "); Int(OT.ThousandthsReal(f, x0, -1));
        Out.Char(" "); Int(OT.ThousandthsReal(f, y0, -1));
        Out.Char(" "); Int(OT.ThousandthsReal(f, x1, 1));
        Out.Char(" "); Int(OT.ThousandthsReal(f, y1, 1))
      END;
      Out.String(" ;");
      l := OT.Ligatures(f);
      WHILE l # NIL DO
        IF (l.c[0] = g) & (Code(l.lig) >= 0) THEN
          ok := TRUE;
          FOR i := 1 TO l.n - 1 DO ok := ok & (Code(l.c[i]) >= 0) END;
          IF ok THEN
            Out.String(" L");
            FOR i := 1 TO l.n - 1 DO
              Out.Char(" "); Out.String(lcmName[Code(l.c[i])])
            END;
            Out.Char(" "); Out.String(lcmName[Code(l.lig)]); Out.String(" ;")
          END
        END;
        l := l.next
      END;
      Out.Ln
    END
  END;
  FOR c := 0 TO maxCodes - 1 DO
    IF (gid[c] > 0) & (Code(gid[c]) = c) THEN
      FOR c2 := 0 TO maxCodes - 1 DO
        IF (gid[c2] > 0) & (Code(gid[c2]) = c2) THEN
          k := OT.Kern(f, gid[c], gid[c2]);
          k := OT.Thousandths(f, k, 0);
          IF k # 0 THEN
            Out.String("KPX "); Out.String(lcmName[c]); Out.Char(" ");
            Out.String(lcmName[c2]); Out.Char(" "); Int(k); Out.Ln
          END
        END
      END
    END
  END;
  OT.GlyphName(f, 1, s);
  IF f.bad THEN Out.String("bad") ELSE Out.String("not bad") END; Out.Ln
END Metrics;

PROCEDURE Header(f: OT.Font);
BEGIN
  Out.String("FontName "); Out.String(f.psName); Out.Ln;
  Out.String("outlines "); Int(f.outlines);
  Out.String(" numGlyphs "); Int(f.numGlyphs);
  Out.String(" unitsPerEm "); Int(f.unitsPerEm); Out.Ln;
  Out.String("FontBBox "); Int(OT.Thousandths(f, f.xMin, -1)); Out.Char(" ");
  Int(OT.Thousandths(f, f.yMin, -1)); Out.Char(" ");
  Int(OT.Thousandths(f, f.xMax, 1)); Out.Char(" ");
  Int(OT.Thousandths(f, f.yMax, 1)); Out.Ln;
  Out.String("ItalicAngle "); Int(ENTIER(f.italicAngle * 10)); Out.String("/10");
  Out.String(" IsFixedPitch "); IF f.isFixedPitch # 0 THEN Out.String("true")
  ELSE Out.String("false") END; Out.Ln;
  Out.String("UnderlinePosition "); Int(f.underlinePosition);
  Out.String(" UnderlineThickness "); Int(f.underlineThickness); Out.Ln;
  Out.String("hhea "); Int(f.ascender); Out.Char(" "); Int(f.descender);
  Out.Char(" "); Int(f.lineGap); Out.Ln;
  Out.String("OS/2 "); Int(f.os2Version); Out.Char(" "); Int(f.weightClass);
  Out.Char(" "); Int(f.fsType); Out.Char(" "); Int(f.typoAscender);
  Out.Char(" "); Int(f.typoDescender); Out.String(" xHeight ");
  Int(f.xHeight); Out.String(" capHeight "); Int(f.capHeight); Out.Ln;
  Out.String("post format "); Out.HexDigits(f.postFormat, 1); Out.Ln
END Header;

PROCEDURE Font(name: ARRAY OF CHAR; metrics: BOOLEAN);
  VAR d: OT.Bytes; len: LONGINT; f: OT.Font; why: ARRAY 128 OF CHAR;
BEGIN
  Out.String("# "); Out.String(name); Out.Ln;
  ReadFile(name, d, len);
  IF OT.Open(d, len, f, why) THEN
    Header(f);
    IF metrics THEN Metrics(f) END
  ELSE Out.String("refused: "); Out.String(why); Out.Ln
  END
END Font;

(* names and Unicodes *)
PROCEDURE Names;
  VAR d: OT.Bytes; len: LONGINT; f: OT.Font; why: ARRAY 128 OF CHAR;
    s: ARRAY 64 OF CHAR;

  PROCEDURE U(s: ARRAY OF CHAR);
  BEGIN
    Out.String(s); Out.Char(" ");
    IF OT.NameUnicode(s) < 0 THEN Out.String("none") ELSE Out.HexDigits(OT.NameUnicode(s), 1) END;
    Out.Ln
  END U;

  PROCEDURE G(s: ARRAY OF CHAR);
  BEGIN
    Out.String(s); Out.Char(" "); Int(OT.GlyphByName(f, s)); Out.Ln
  END G;

BEGIN
  Out.String("# names"); Out.Ln;
  U("uni00E9"); U("uni00e9"); U("uniD800"); U("uni00E9A"); U("u1F600");
  U("u110000"); U("uE9"); U("eacute"); U("quotesinglebase"); U("fi");
  U("a1");
  IF Agl.Unicode("zzz") = -1 THEN Out.String("zzz none") ELSE Out.String("zzz?") END;
  Out.Ln;
  ReadFile("../../test/fonts/PoloutTestSans.ttf", d, len);
  IF OT.Open(d, len, f, why) THEN
    G("A"); G("eacute"); G("uni00E9"); G("Eacute"); G("nosuch"); G(".notdef");
    OT.GlyphName(f, 1, s); Out.String("1 is "); Out.String(s); Out.Ln;
    OT.GlyphName(f, OT.GlyphByName(f, "fi"), s);
    Out.String("fi is "); Out.String(s); Out.Ln
  END;
  ReadFile("../../test/fonts/PoloutTestSansK.ttf", d, len);
  IF OT.Open(d, len, f, why) THEN
    G("A"); G("eacute"); G("uni00E9"); G("Eacute"); G("nosuch");
    OT.GlyphName(f, 1, s); Out.String("1 is ["); Out.String(s); Out.Char("]"); Out.Ln
  END
END Names;

(* not fonts, fonts cut short, and fonts spoilt: refused or not, never a
   halt *)
PROCEDURE Bad(name: ARRAY OF CHAR);
  VAR d, e: OT.Bytes; len, i, j, j0, k, opened, bad: LONGINT; f: OT.Font;
    why: ARRAY 128 OF CHAR; l: OT.Ligature; c: Lib.Ints;
    x0, y0, x1, y1: LONGREAL;

  PROCEDURE Try(name: ARRAY OF CHAR; n: LONGINT);
  BEGIN
    Out.String(name); Out.String(": ");
    IF OT.Open(e, n, f, why) THEN Out.String("opened") ELSE Out.String(why) END;
    Out.Ln
  END Try;

BEGIN
  Out.String("# bad "); Out.String(name); Out.Ln;
  ReadFile(name, d, len);
  NEW(e, len);
  FOR i := 0 TO len - 1 DO e[i] := d[i] END;
  Try("short", 8);
  Try("cut", len DIV 2);
  e[0] := "t"; e[1] := "t"; e[2] := "c"; e[3] := "f"; Try("ttcf", len);
  e[0] := "w"; e[1] := "O"; e[2] := "F"; e[3] := "F"; Try("woff", len);
  FOR i := 0 TO 3 DO e[i] := d[i] END;
  (* one byte at a time made 0FFX, and everything asked of the font *)
  opened := 0; bad := 0; i := 0;
  WHILE i < len DO
    e[i] := 0FFX;
    IF OT.Open(e, len, f, why) THEN
      INC(opened);
      FOR j := 0 TO 255 DO
        IF lcmName[j] # "" THEN
          k := OT.GlyphByName(f, lcmName[j]);
          IF OT.Box(f, k, x0, y0, x1, y1) THEN END;
          Lib.Components(f, k, c, j0);
          k := OT.Kern(f, k, j) + OT.Advance(f, k)
        END
      END;
      l := OT.Ligatures(f);
      IF f.bad THEN INC(bad) END
    END;
    e[i] := d[i];
    INC(i, 1 + i DIV 64)
  END;
  Out.String("spoilt: "); Int(opened); Out.String(" opened, ");
  Int(bad); Out.String(" of them found bad"); Out.Ln
END Bad;

(* v to three places *)
PROCEDURE Dec(v: LONGREAL);
  VAR k: LONGINT;
BEGIN
  IF v < 0 THEN Out.Char("-"); v := -v END;
  k := ENTIER(v * 1000 + 0.5);
  Out.Int(k DIV 1000, 0);
  IF k MOD 1000 # 0 THEN
    Out.Char("."); k := k MOD 1000;
    WHILE k # 0 DO Out.Char(CHR(ORD("0") + k DIV 100)); k := k MOD 100 * 10 END
  END
END Dec;

(* A bare CFF table's glyphs: name, box, and what Mark finds *)
PROCEDURE Charstrings(name: ARRAY OF CHAR);
  VAR d: OT.Bytes; len, g, i, base, accent: LONGINT; c: Cff.Cff;
    why: ARRAY 128 OF CHAR; s: ARRAY 64 OF CHAR; x0, y0, x1, y1: LONGREAL;
    u: Cff.Used;
BEGIN
  Out.String("# "); Out.String(name); Out.Ln;
  ReadFile(name, d, len);
  IF ~Cff.Open(d, 0, len, c, why) THEN
    Out.String("refused: "); Out.String(why); Out.Ln; RETURN
  END;
  IF c.cid THEN Out.String("CID-keyed") ELSE Out.String("name-keyed") END;
  Out.Char(" "); Int(c.numGlyphs); Out.Ln;
  FOR g := 0 TO c.numGlyphs - 1 DO
    Cff.GlyphName(c, g, s);
    Int(g); Out.String(" ["); Out.String(s); Out.String("] ");
    IF Cff.Box(c, g, x0, y0, x1, y1) THEN
      Dec(x0); Out.Char(" "); Dec(y0); Out.Char(" "); Dec(x1); Out.Char(" "); Dec(y1)
    ELSE Out.String("cannot be run")
    END;
    IF Cff.Mark(c, g, base, accent) & (base >= 0) THEN
      Out.String(" seac "); Int(base); Out.Char(" "); Int(accent)
    END;
    Out.Ln
  END;
  Out.String("global subrs used:");
  FOR i := 0 TO LEN(c.gUsed^) - 1 DO
    IF c.gUsed[i] THEN Out.Char(" "); Int(i) END
  END;
  Out.Ln;
  i := 0;
  WHILE (i < 2) & (c.cid OR (i = 0)) DO
    u := Cff.LocalUsed(c, i);
    Out.String("local subrs used, font DICT "); Int(i); Out.Char(":");
    FOR g := 0 TO LEN(u^) - 1 DO
      IF u[g] THEN Out.Char(" "); Int(g) END
    END;
    Out.Ln; INC(i)
  END;
  IF c.bad THEN Out.String("bad") ELSE Out.String("not bad") END;
  Out.Ln
END Charstrings;

(* A bare CFF table spoilt one byte at a time, everything asked of it *)
PROCEDURE BadCff(name: ARRAY OF CHAR);
  VAR d, e: OT.Bytes; len, i, g, base, accent, opened, bad: LONGINT;
    c: Cff.Cff; why: ARRAY 128 OF CHAR; s: ARRAY 64 OF CHAR;
    x0, y0, x1, y1: LONGREAL; u: Cff.Used;
BEGIN
  Out.String("# bad "); Out.String(name); Out.Ln;
  ReadFile(name, d, len);
  NEW(e, len);
  FOR i := 0 TO len - 1 DO e[i] := d[i] END;
  IF Cff.Open(e, 0, len DIV 2, c, why) THEN Out.String("cut: opened")
  ELSE Out.String("cut: "); Out.String(why)
  END;
  Out.Ln;
  e[0] := 2X;
  IF Cff.Open(e, 0, len, c, why) THEN Out.String("CFF2: opened")
  ELSE Out.String("CFF2: "); Out.String(why)
  END;
  Out.Ln;
  e[0] := d[0];
  opened := 0; bad := 0;
  FOR i := 0 TO len - 1 DO
    e[i] := 0FFX;
    IF Cff.Open(e, 0, len, c, why) THEN
      INC(opened);
      FOR g := 0 TO c.numGlyphs - 1 DO
        Cff.GlyphName(c, g, s);
        IF Cff.Box(c, g, x0, y0, x1, y1) THEN END;
        IF Cff.Mark(c, g, base, accent) THEN END
      END;
      u := Cff.LocalUsed(c, 0);
      IF c.bad THEN INC(bad) END
    END;
    e[i] := d[i]
  END;
  Out.String("spoilt: "); Int(opened); Out.String(" opened, ");
  Int(bad); Out.String(" of them found bad"); Out.Ln
END BadCff;

BEGIN
  ReadLcm("../../data/maps/LtLatin1.LCM");
  Font("../../test/fonts/PoloutTestSans.ttf", TRUE);
  Font("../../test/fonts/PoloutTestSansK.ttf", TRUE);
  Font("../../test/fonts/PoloutTestSerif.otf", TRUE);
  Names;
  Bad("../../test/fonts/PoloutTestSans.ttf");
  Bad("../../test/fonts/PoloutTestSerif.otf");
  Charstrings("../../test/fonts/PoloutTestCharstrings.cff");
  Charstrings("../../test/fonts/PoloutTestCid.cff");
  BadCff("../../test/fonts/PoloutTestCharstrings.cff");
  BadCff("../../test/fonts/PoloutTestCid.cff")
END OpenTypeTest.
