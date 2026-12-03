MODULE LoutSizeTest;
(* Tests of LoutSize, LoutBreak, LoutFill and LoutConstraints: a
   paragraph in Courier 10p, built as the manifest builds one, is put
   in @Wide and @Rotate and sized, which breaks it into lines; then
   gaps and constraints are tried alone. Courier's characters are all
   600 wide at 1000, so 120 at 10p (200), and the words' widths are 120
   a character. The lines expected are those of the reference, lout
   3.41, run with -EPS on

     @SysInclude { langdefs }
     @SysDatabase @FontDef { fontdefs }
     { Courier Base 10p } @Font black @SetColour English @Language
     { nohyphen 1.2fx } @Break
     { 1.5i @Wide { ab cde fghij k lmnop qrs tu vwxyz abc de fgh } }

   which sets "ab cde fghij k", "lmnop qrs tu vwxyz" and "abc de fgh"
   and a bounding box of 108 by 32 points (2160 by 640 at 20 a point);
   with 90d @Rotate before 1.5i @Wide, 32 by 108; and with 60p @Wide
   of the first or second line alone, that line broken in two (checked
   2026-12-03).
   The heights of the words come from Courier's glyphs (the comments
   say how). Runs in the directory it is started in, writing fonts.ld
   there. *)

IMPORT Out, D := LoutDiag, LoutIO, LS := LoutStrings, N := LoutNodes,
  L := LoutList, F := LoutFiles, S := LoutSymbols, Lex := LoutLex,
  C := LoutCommand, H := LoutHooks, Predef := LoutPredef,
  P := LoutParser, E := LoutEnv, Col := LoutColour, O := LoutObjectIO,
  Maps := LoutMaps, Fonts := LoutFonts, Size := LoutSize,
  B := LoutBreak, K := LoutConstraints, G := LoutGaps;

CONST
  max = N.maxFullLength;
  colm = N.colm; rowm = N.rowm;

VAR
  failures: INTEGER;
  db: INTEGER;  (* fonts.ld *)
  style: N.Style;
  line: INTEGER;

PROCEDURE Report(ok: BOOLEAN; name: ARRAY OF CHAR);
BEGIN
  IF ok THEN Out.String("ok   - ") ELSE Out.String("FAIL - "); INC(failures) END;
  Out.String(name); Out.Ln
END Report;

(* fonts.ld, with Courier Base, which Retrieve finds at offset 0 *)
PROCEDURE Database;
  VAR f: LoutIO.File;
  PROCEDURE Line(s: ARRAY OF CHAR);
  BEGIN LoutIO.String(f, s); LoutIO.Char(f, 0AX)
  END Line;
BEGIN
  f := LoutIO.Open("fonts.ld", "w");
  Line("{ @FontDef");
  Line("    @Tag { Courier-Base }");
  Line("    @Family { Courier }");
  Line("    @Face { Base }");
  Line("    @Name { Courier }");
  Line("    @Metrics { Cr }");
  Line("    @Mapping { LtLatin1.LCM }");
  Line("}");
  IF ~LoutIO.Close(f) THEN Report(FALSE, "fonts.ld written") END
END Database;

PROCEDURE Retrieve(dbx: N.Node; gall: BOOLEAN; sym: N.Node;
    tag: ARRAY OF CHAR; VAR seq: LS.String; VAR dfnum: INTEGER;
    VAR dfpos: LONGINT; VAR dlnum: INTEGER; VAR cont: LONGINT): BOOLEAN;
BEGIN
  IF tag = "Courier-Base" THEN
    dfnum := db; dfpos := 0; dlnum := 1; cont := 0; RETURN TRUE
  END;
  RETURN FALSE
END Retrieve;

PROCEDURE Pos(VAR p: D.Pos);
BEGIN INC(line); D.SetPos(p, db, line, 1)
END Pos;

PROCEDURE Word(s: ARRAY OF CHAR): N.Word;
  VAR p: D.Pos;
BEGIN Pos(p); RETURN L.MakeWord(N.word, s, p)
END Word;

(* the words of s, with a space between each two, as an ACAT, or a
   word alone *)
PROCEDURE Para(s: ARRAY OF CHAR): N.Node;
  VAR x: N.Node; o: N.Object; g: N.GapObj; w: N.Word; i, j: INTEGER;
    t: ARRAY 64 OF CHAR; p: D.Pos;
BEGIN
  o := L.NewObject(N.acat); x := o; Pos(p); o.pos := p;
  o.saveStyle := style;
  i := 0;
  WHILE s[i] # 0X DO
    j := 0;
    WHILE (s[i] # 0X) & (s[i] # " ") DO t[j] := s[i]; INC(i); INC(j) END;
    t[j] := 0X;
    IF L.Down(x) # x THEN
      g := L.NewGapObj(); Pos(p); g.pos := p;
      g.hspace := 1; g.vspace := 0; g.underline := N.underOff;
      g.gap := style.spaceGap;
      L.Link(x, g)
    END;
    w := Word(t);
    w.wordFont := style.font; w.wordColour := 1;
    w.wordUnderlineColour := 1; w.wordTexture := 1;
    w.wordOutline := FALSE; w.wordLanguage := 1;
    w.wordLigatures := TRUE; w.wordStrut := FALSE;
    w.wordBaselinemark := FALSE; w.wordHyph := FALSE;
    w.underline := N.underOff;
    L.Link(x, w);
    IF s[i] = " " THEN INC(i) END
  END;
  RETURN x
END Para;

(* one of x's sizes, as "back+fwd" *)
PROCEDURE Dim(x: N.Node; dim: INTEGER);
BEGIN Out.Int(N.Back(x, dim), 0); Out.Char("+"); Out.Int(N.Fwd(x, dim), 0)
END Dim;

(* x's structure, and the size of each object in it *)
PROCEDURE Show(x: N.Node; indent: INTEGER);
  VAR link, y: N.Node; i: INTEGER;
BEGIN
  FOR i := 1 TO indent DO Out.String("  ") END;
  IF N.IsWord(x.kind) THEN
    Out.Char('"'); Out.String(x(N.Word).text^); Out.Char('"')
  ELSIF x.kind = N.gapObj THEN
    Out.String("gap "); Out.Int(x(N.GapObj).gap.width, 0)
  ELSE
    CASE x.kind OF
    | N.acat: Out.String("acat")
    | N.hcat: Out.String("hcat")
    | N.vcat: Out.String("vcat")
    | N.wide: Out.String("wide")
    | N.rotate: Out.String("rotate")
    ELSE Out.String("kind "); Out.Int(x.kind, 0)
    END
  END;
  IF x.kind # N.gapObj THEN
    Out.Char(" "); Dim(x, colm); Out.String(" x "); Dim(x, rowm)
  END;
  Out.Ln;
  IF ~N.IsWord(x.kind) & (x.kind # N.gapObj) THEN
    link := L.Down(x);
    WHILE link # x DO
      y := L.Child(link); Show(y, indent + 1); link := L.NextDown(link)
    END
  END
END Show;

(* the words of line x (an ACAT, or a word), appended to b *)
PROCEDURE Text(x: N.Node; VAR b: LS.Buffer);
  VAR link, y: N.Node; first: BOOLEAN;
BEGIN
  IF N.IsWord(x.kind) THEN LS.Append(b, x(N.Word).text^)
  ELSE
    link := L.Down(x); first := TRUE;
    WHILE link # x DO
      y := L.Child(link);
      IF N.IsWord(y.kind) THEN
        IF ~first THEN LS.Char(b, " ") END;
        LS.Append(b, y(N.Word).text^); first := FALSE
      END;
      link := L.NextDown(link)
    END
  END
END Text;

(* whether VCAT x's lines are those of lines, separated by "/" *)
PROCEDURE Lines(x: N.Node; lines: ARRAY OF CHAR): BOOLEAN;
  VAR link, y: N.Node; b: LS.Buffer; first: BOOLEAN;
BEGIN
  IF x.kind # N.vcat THEN RETURN FALSE END;
  LS.Clear(b); link := L.Down(x); first := TRUE;
  WHILE link # x DO
    y := L.Child(link);
    IF y.kind # N.gapObj THEN
      IF ~first THEN LS.Char(b, "/") END;
      Text(y, b); first := FALSE
    END;
    link := L.NextDown(link)
  END;
  RETURN LS.Equal(b.s^, lines)
END Lines;

(* the style of the reference's paragraph: nohyphen, 1.2fx, adjust *)
PROCEDURE InitialStyle;
BEGIN
  N.SetGap(style.lineGap, FALSE, FALSE, FALSE, N.fixedUnit, N.markMode,
    240);
  style.vadjust := FALSE; style.hadjust := FALSE; style.padjust := FALSE;
  style.spaceStyle := N.spaceLout;
  N.SetGap(style.spaceGap, FALSE, FALSE, TRUE, N.fixedUnit, N.edgeMode, N.em);
  style.hyphStyle := N.hyphOff; style.fillStyle := N.fillOn;
  style.displayStyle := N.displayAdjust;
  style.smallCaps := N.smallCapsOff;
  style.font := 0; style.colour := 1; style.underlineColour := 1;
  style.texture := 1; style.outline := FALSE; style.language := 1;
  style.yunit := 0; style.zunit := 0; style.outdentLen := 0;
  style.smallcapsLen := 0; style.blanklinescale := N.sf;
  style.nobreakfirst := FALSE; style.nobreaklast := FALSE;
  style.baselinemark := FALSE; style.strut := FALSE; style.ligatures := TRUE;
  style.marginkerning := FALSE;
  style.context.key := NIL; style.context.value := NIL;
  style.context.env := NIL; style.context.style := NIL
END InitialStyle;

(* @Font's left parameter, "Courier Base 10p" *)
PROCEDURE SetFont;
  VAR x: N.Node; g: N.GapObj;
BEGIN
  x := L.New(N.acat);
  L.Link(x, Word("Courier")); g := L.NewGapObj(); L.Link(x, g);
  L.Link(x, Word("Base")); g := L.NewGapObj(); L.Link(x, g);
  L.Link(x, Word("10p"));
  Fonts.Change(style, x)
END SetFont;

(* text in s, in 1.5i @Wide, in a holder, as a galley would hold it;
   the @Wide is returned *)
PROCEDURE Wide(s: ARRAY OF CHAR): N.Object;
  VAR w: N.Object; hold: N.Node;
BEGIN
  w := L.NewObject(N.wide); Pos(w.pos);
  N.SetConstraint(w.constraint, max, 2160, max);
  L.Link(w, Para(s));
  hold := L.New(N.acat); L.Link(hold, w);
  RETURN w
END Wide;

(* x, a child of its holder, sized as a galley sizes it: across, then
   down; the extras made are counted *)
PROCEDURE Sized(x: N.Node): N.Node;
  VAR extras: N.Node;
BEGIN
  extras := L.New(N.acat);
  x := Size.MinSize(x, colm, extras);
  x := Size.MinSize(x, rowm, extras);
  Report(L.Down(extras) = extras, "no indexes made");
  RETURN x
END Sized;

PROCEDURE Paragraph;
  CONST text = "ab cde fghij k lmnop qrs tu vwxyz abc de fgh";
  VAR w, r: N.Object; x, y: N.Node; c: N.Constraint; xcb, xcf, xrb, xrf: INTEGER;
BEGIN
  (* one word: 5 * 120; up to f's, h's and i's tops (629 * 200 / 1000 =
     125.8, 125), down to j's bottom (-157 * 200 / 1000 = -31.4, 31) *)
  x := Para("fghij"); x := Sized(x);
  Show(x, 0);
  Report((N.Back(x, colm) = 0) & (N.Fwd(x, colm) = 600),
    "a word is 120 a character wide");

  (* a short paragraph, which fits in a line *)
  w := Wide("ab cde"); x := Sized(w);
  Show(x, 0);
  y := L.Child(L.Down(w));
  Report((y.kind = N.acat) & (N.Fwd(y, colm) = 720),
    "a line that fits is left as it is, 6 characters wide");
  Report((N.Back(w, colm) = 0) & (N.Fwd(w, colm) = 2160),
    "@Wide is enlarged to its width");

  (* the reference's paragraph, broken into three lines *)
  w := Wide(text); x := Sized(w);
  Show(x, 0);
  y := L.Child(L.Down(w));
  Report(Lines(y, "ab cde fghij k/lmnop qrs tu vwxyz/abc de fgh"),
    "the paragraph is broken as the reference breaks it");
  Report((N.Back(y, colm) = 0) & (N.Fwd(y, colm) = 2160),
    "its widest line is 18 characters");
  (* words are measured from their mark, half the x-height (426 * 200
     / 1000 / 2 = 42.6) above the baseline: up to j's top (657 * 200 /
     1000 - 42.6 = 88.8, 88), then 240 + 240 to the last line's mark
     and down to g's bottom (42.6 + 157 * 200 / 1000 = 74), 642 in
     all, which the reference's baselines show: 512, 272 and 32, and g
     31.4 below the last *)
  Report((N.Back(y, rowm) = 88) & (N.Fwd(y, rowm) = 554),
    "its height is 88 up and 554 down");

  (* the same, rotated by 90 degrees *)
  r := L.NewObject(N.rotate); Pos(r.pos);
  r.constraint.sparec := 90 * N.dg;
  w := Wide(text); L.DeleteLink(L.Up(w)); L.Link(r, w);
  x := L.New(N.acat); L.Link(x, r);
  x := Sized(r);
  Show(x, 0);
  (* anticlockwise: what was right is up, what was down is right *)
  Report((N.Back(r, colm) = 88) & (N.Fwd(r, colm) = 554)
    & (N.Back(r, rowm) = 2160) & (N.Fwd(r, rowm) = 0),
    "rotated, it is 642 wide and 2160 high");

  (* RotateSize alone, by 180 degrees: the sizes swap ends *)
  K.RotateSize(xcb, xcf, xrb, xrf, y, 180 * N.dg);
  IF (xcb # 2160) OR (xcf # 0) OR (xrb # 554) OR (xrf # 88) THEN
    Out.Int(xcb, 0); Out.Char(" "); Out.Int(xcf, 0); Out.Char(" ");
    Out.Int(xrb, 0); Out.Char(" "); Out.Int(xrf, 0); Out.Ln
  END;
  Report((xcb = 2160) & (xcf = 0) & (xrb = 554) & (xrf = 88),
    "turned over, its sizes swap ends");

  (* broken again, more narrowly: 10 characters *)
  N.SetConstraint(c, max, 1200, max);
  y := B.BreakObject(y, c);
  Report(N.FitsConstraint(N.Back(y, colm), N.Fwd(y, colm), c),
    "broken again, it fits 10 characters");
  Show(y, 0);
  (* each line broken alone, as the reference breaks it in 60p @Wide:
     "ab cde" and "fghij k", "lmnop qrs" and "tu vwxyz" *)
  x := L.Child(L.Down(y));
  Report(Lines(x, "ab cde/fghij k"), "the first line is broken in two");
  x := L.Child(L.NextDown(L.NextDown(L.Down(y))));
  Report(Lines(x, "lmnop qrs/tu vwxyz"), "the second line is broken in two");
  x := L.Child(L.LastDown(y));
  Report(x.kind = N.acat, "the third line fits")
END Paragraph;

PROCEDURE Constraints;
  VAR c, d: N.Constraint; b, f: INTEGER; g: N.Gap;
BEGIN
  N.SetConstraint(c, 100, 300, 250); N.SetConstraint(d, 150, 200, 400);
  K.MinConstraint(c, d);
  Report((c.bc = 100) & (c.bfc = 200) & (c.fc = 250),
    "MinConstraint takes the least of each");
  b := 10; f := 20; K.EnlargeToConstraint(b, f, c);
  Report((b = 10) & (f = 190), "EnlargeToConstraint grows fwd to bfc");
  Report(K.ScaleToConstraint(100, 300, c) = N.sf * 200 DIV 400,
    "ScaleToConstraint: 200 of 400 is half");
  N.SetGap(g, FALSE, FALSE, FALSE, N.fixedUnit, N.edgeMode, 120);
  Report(G.MinGap(600, 0, 720, g) = 720, "an edge gap: fwd + width + back")
END Constraints;

PROCEDURE Run;
  VAR a: INTEGER; cs, root, dbx: N.Node;
BEGIN
  D.Init; S.Init; Lex.Init; F.Init;
  a := F.DefineFile("in.lt", "", D.none, F.sourceFile, F.sourcePath);
  C.Parse(1);
  Col.Init(C.useTexture); Predef.Init; Maps.Init; Fonts.Init; E.Init; O.Init;
  Database;
  db := F.DefineFile("fonts", F.dataSuffix, D.none, F.databaseFile,
    F.databasePath);
  F.AddToPath(F.fontPath, L.MakeWord(N.word, "../../data/font", D.none));
  F.AddToPath(F.mappingPath, L.MakeWord(N.word, "../../data/maps", D.none));
  S.PushScope(S.startSym, FALSE, FALSE);
  Lex.Push(F.FirstFile(F.sourceFile), 0, F.sourceFile, 1, FALSE);
  P.InitParser(C.crossDbName^);
  H.DbRetrieve := Retrieve;
  cs := L.New(N.crossSym); root := L.New(N.acat); dbx := L.New(N.acat);
  L.Link(root, cs); L.Link(dbx, cs);
  Predef.fontDefSym.crossSym := cs;

  line := 0;
  InitialStyle; SetFont;
  (* space: WX 600 at 1000, 120 at 10p *)
  Report((style.font = 2) & (style.spaceGap.width = 120),
    "Courier Base 10p is font 2, with a space of 120");
  Paragraph;
  Constraints
END Run;

BEGIN
  failures := 0;
  Run;
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END LoutSizeTest.
