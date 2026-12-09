MODULE LoutGlyphsTest;
(* Tests of LoutGlyphs (PLAN.md, Phase 14.5): an AFM source built by
   hand, as LoutFonts builds one from a file's lines, with glyphs found
   by Unicode (through the AGL, uniXXXX and uXXXXX names) and by name,
   their kerns and ligatures, and the ligatures and kerns that name a
   glyph the font has not, which are dropped; then an OpenType source,
   test/fonts/PoloutTestSerifX.otf, whose glyphs are printed as an AFM
   file's CharMetrics lines, and which were compared by hand with the
   lines of PoloutTestSerifX.afm, which tools/mkafm wrote from the same
   font with fontforge: the same, 2026-12-04. *)

IMPORT Out, LoutIO, LS := LoutStrings, G := LoutGlyphs, OT := LoutOpenType;

VAR failures: INTEGER;

PROCEDURE Report(ok: BOOLEAN; name: ARRAY OF CHAR);
BEGIN
  IF ok THEN Out.String("ok   - ") ELSE Out.String("FAIL - "); INC(failures) END;
  Out.String(name); Out.Ln
END Report;

PROCEDURE Box(wx, llx, lly, urx, ury: INTEGER; VAR b: G.Box);
BEGIN
  b.wx := wx; b.llx := llx; b.lly := lly; b.urx := urx; b.ury := ury;
  b.ink := TRUE
END Box;

PROCEDURE Glyph(s: G.Source; name: ARRAY OF CHAR; wx: INTEGER);
  VAR b: G.Box;
BEGIN Box(wx, 10, 0, wx - 10, 700, b); G.AddGlyph(s, name, b)
END Glyph;

PROCEDURE Lig(s: G.Source; a, b, c: ARRAY OF CHAR);
  VAR n: ARRAY 3 OF LS.String;
BEGIN
  n[0] := LS.New(a); n[1] := LS.New(b); n[2] := LS.New(c);
  G.AddLigature(s, n, 3)
END Lig;

PROCEDURE IsName(s: G.Source; g: LONGINT; name: ARRAY OF CHAR): BOOLEAN;
  VAR b: LS.Buffer; r: LS.String;
BEGIN
  IF g = G.none THEN RETURN FALSE END;
  s.Name(g, b); r := LS.Result(b);
  RETURN LS.Equal(r^, name)
END IsName;

PROCEDURE Afm;
  VAR s: G.Source; b: G.Box; l: G.Ligature; a, v, f, i, fi, l2: LONGINT;
BEGIN
  s := G.NewAfm();
  (* not in the AGL's order nor the alphabet's, as in a file *)
  Glyph(s, "V", 722); Glyph(s, "A", 722); Glyph(s, "f", 333);
  Glyph(s, "i", 278); Glyph(s, "fi", 556); Glyph(s, "l", 278);
  Glyph(s, "zacute", 444); Glyph(s, "uni0105", 444);
  Glyph(s, "u1F600", 1000); Glyph(s, "Wacute.alt", 944);
  Glyph(s, "mu", 500); Glyph(s, "A", 1);
  Lig(s, "f", "i", "fi");
  Lig(s, "f", "l", "fl");  (* fl is not a glyph: dropped *)
  Lig(s, "f", "f", "fi");
  G.AddKern(s, "A", "V", -135);
  G.AddKern(s, "V", "A", -120);
  G.AddKern(s, "A", "nosuch", -50);  (* dropped *)
  G.AddKern(s, "A", "V", -1);  (* given twice: the first is kept *)
  G.Finish(s);

  a := s.ByName("A"); v := s.ByName("V"); f := s.ByName("f");
  i := s.ByName("i"); fi := s.ByName("fi");
  Report(a = 1, "a name given twice is its first glyph");
  Report((v = 0) & (s.ByName("nosuch") = G.none), "found by name, or not");
  Report(s.Find(41H) = a, "A by its Unicode");
  Report(s.Find(17AH) = s.ByName("zacute"), "zacute by the AGL");
  Report(s.Find(105H) = s.ByName("uni0105"), "uni0105 by its name's form");
  Report(s.Find(1F600H) = s.ByName("u1F600"), "u1F600 too");
  Report((s.Find(0B5H) = s.ByName("mu")) & (s.Find(3BCH) = G.none),
    "mu is the AGL's U+00B5, not Greek's");
  Report(s.Find(1E82H) = G.none, "a variant's name has no Unicode");
  Report(s.Find(42H) = G.none, "a character not in the font");
  Report(IsName(s, s.Find(17AH), "zacute"), "a glyph's name");
  s.GetBox(f, b);
  Report((b.wx = 333) & (b.llx = 10) & (b.urx = 323) & (b.ury = 700) & b.ink,
    "a glyph's box");
  Report((s.Kern(a, v) = -135) & (s.Kern(v, a) = -120), "kerns");
  Report((s.Kern(a, a) = 0) & (s.Kern(v, v) = 0), "no kern");
  l := s.Ligatures(f);
  Report((l # NIL) & (l.n = 2) & (l.c[0] = f) & (l.c[1] = i) & (l.lig = fi),
    "f's first ligature");
  l2 := s.ByName("l");
  Report((l.next # NIL) & (l.next.c[1] = f) & (l.next.next = NIL),
    "one whose ligature is not a glyph is dropped");
  Report((s.Ligatures(a) = NIL) & (s.Ligatures(l2) = NIL),
    "glyphs that begin none")
END Afm;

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

PROCEDURE Open;
  VAR d: OT.Bytes; len: LONGINT; f: OT.Font; why: ARRAY 128 OF CHAR;
    s: G.Source; l: G.Ligature; fi, ff: LONGINT;

  (* U+u's glyph as a CharMetrics line, with its kerns with A, V, T *)
  PROCEDURE C(u: LONGINT);
    VAR g: LONGINT; b: G.Box; nb: LS.Buffer; n: LS.String;
  BEGIN
    g := s.Find(u);
    Out.String("U+"); Out.HexDigits(u, 4); Out.String(": ");
    IF g = G.none THEN Out.String("none")
    ELSE
      s.GetBox(g, b); s.Name(g, nb); n := LS.Result(nb);
      Out.String("WX "); Out.Int(b.wx, 0); Out.String(" ; N ");
      Out.String(n^); Out.String(" ; B "); Out.Int(b.llx, 0); Out.Char(" ");
      Out.Int(b.lly, 0); Out.Char(" "); Out.Int(b.urx, 0); Out.Char(" ");
      Out.Int(b.ury, 0);
      IF ~b.ink THEN Out.String(" (no ink)") END;
      IF s.ByName(n^) # g THEN Out.String(" (not by name)") END
    END;
    Out.Ln
  END C;

BEGIN
  ReadFile("../../test/fonts/PoloutTestSerifX.otf", d, len);
  IF ~OT.Open(d, len, f, why) THEN
    Report(FALSE, "PoloutTestSerifX.otf opens"); RETURN
  END;
  s := G.NewOpen(f);
  C(20H); C(41H); C(0E5H); C(100H); C(142H); C(17AH); C(17FH); C(386H);
  C(3B1H); C(3BCH); C(3C2H); C(401H); C(416H); C(44FH); C(0B5H);
  C(4E00H); C(1F600H);
  Report(s.Find(0) = G.none, "U+0000 is no glyph");
  Report(s.ByName(".notdef") = G.none, ".notdef is none");
  fi := s.ByName("f_i"); ff := s.ByName("f");
  l := s.Ligatures(ff);
  WHILE (l # NIL) & (l.lig # fi) DO l := l.next END;
  Report((l # NIL) & (l.n = 2) & (l.c[1] = s.Find(69H)), "f i is f_i");
  Report(s.Kern(s.Find(41H), s.Find(56H)) < 0, "A V kerns")
END Open;

BEGIN
  failures := 0;
  Afm; Open;
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END LoutGlyphsTest.
