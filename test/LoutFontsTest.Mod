MODULE LoutFontsTest;
(* Tests of LoutFonts and LoutMaps: fonts are set by @Font's left
   parameters, read from the AFM files in data/font through @FontDefs
   written to fonts.ld (the databases are a later phase, so the test
   finds each @FontDef in fonts.ld itself), and words are measured,
   with ligatures, kerning, missing glyphs, composites and small
   capitals. The sizes expected were worked out by hand from the AFM
   files (the comments say how). Runs in the directory it is started
   in, writing fonts.ld and fonts.out there; the warnings go to
   standard error, compared with LoutFontsTest.errors. *)

IMPORT Out, D := LoutDiag, LoutIO, LS := LoutStrings, N := LoutNodes,
  L := LoutList, F := LoutFiles, S := LoutSymbols, Lex := LoutLex,
  C := LoutCommand, H := LoutHooks, Predef := LoutPredef,
  P := LoutParser, E := LoutEnv, Col := LoutColour, O := LoutObjectIO,
  Maps := LoutMaps, Fonts := LoutFonts, Libc := LoutLibc;

CONST
  entries = 5;

VAR
  failures: INTEGER;
  db: INTEGER;  (* fonts.ld *)
  tags: ARRAY entries OF ARRAY 32 OF CHAR;
  pos, lnum: ARRAY entries OF INTEGER;
  style: N.Style;
  line: INTEGER;

PROCEDURE Report(ok: BOOLEAN; name: ARRAY OF CHAR);
BEGIN
  IF ok THEN Out.String("ok   - ") ELSE Out.String("FAIL - "); INC(failures) END;
  Out.String(name); Out.Ln
END Report;

(* fonts.ld, with the offset and line of each entry *)
PROCEDURE Database;
  VAR f: LoutIO.File; offset, n, e: INTEGER;
  PROCEDURE Line(s: ARRAY OF CHAR);
  BEGIN
    LoutIO.String(f, s); LoutIO.Char(f, 0AX);
    INC(offset, SHORT(LS.Length(s)) + 1); INC(n)
  END Line;
  PROCEDURE Entry(tag, family, face, name, metrics, extra, mapping: ARRAY OF CHAR);
  BEGIN
    COPY(tag, tags[e]); pos[e] := offset; lnum[e] := n; INC(e);
    Line("{ @FontDef");
    Line("    @Tag { "); Line(tag); Line(" }");
    Line("    @Family { "); Line(family); Line(" }");
    Line("    @Face { "); Line(face); Line(" }");
    Line("    @Name { "); Line(name); Line(" }");
    Line("    @Metrics { "); Line(metrics); Line(" }");
    IF extra # "" THEN Line("    @ExtraMetrics { "); Line(extra); Line(" }") END;
    Line("    @Mapping { "); Line(mapping); Line(" }");
    Line("}"); Line("")
  END Entry;
BEGIN
  f := LoutIO.Open("fonts.ld", "w"); offset := 0; n := 1; e := 0;
  Entry("Times-Base", "Times", "Base", "Times-Roman", "Ti-Rm", "",
    "LtLatin1.LCM");
  Entry("TimesCE-Base", "TimesCE", "Base", "Times-Roman", "Ti-Rm", "Ti-Rm+",
    "LtLatin2.LCM");
  Entry("Times-Slope", "Times", "Slope", "Times-Italic", "Ti-It", "",
    "LtLatin1.LCM");
  Entry("Test-Base", "Test", "Base", "Test", "Test", "", "Test.LCM");
  Entry("Test-Plain", "Test", "Plain", "Test", "Test", "", "-");
  IF ~LoutIO.Close(f) THEN Report(FALSE, "fonts.ld written") END
END Database;

(* Test, an AFM file, and Test.LCM, its mapping, which upstream bugs
   29 to 34 are tested with. Test has 300 kern pairs, each of a
   different size, after StartKernPairs 0 (bug 31), A has 300 empty
   ligature lists ("L ;", bug 32), B has 300 ligatures, B z to y 299
   times and then B c to a, which fill the C's table past its 507
   entries (upstream bug 86), and Bogus, in Test.LCM, is not in
   Test (bug 33). In Test.LCM, Bogus's map has no ";" after it (bug
   30), and code 201 has no name. *)
PROCEDURE TestFiles;
  VAR b: LS.Buffer; i, k: INTEGER; name: ARRAY 2 OF CHAR;
    value: ARRAY 3 OF CHAR;
  PROCEDURE Ln;
  BEGIN LS.Char(b, 0AX)
  END Ln;
  PROCEDURE Metrics(code: INTEGER; name: ARRAY OF CHAR);
    VAR j: INTEGER;
  BEGIN
    LS.Append(b, "C "); LS.Int(b, code);
    LS.Append(b, " ; WX 500 ; N "); LS.Append(b, name);
    LS.Append(b, " ; B 0 0 500 500 ;");
    IF name = "A" THEN
      FOR j := 1 TO 300 DO LS.Append(b, " L ;") END
    ELSIF name = "B" THEN
      FOR j := 1 TO 299 DO LS.Append(b, " L z y ;") END;
      LS.Append(b, " L c a ;")
    END;
    Ln
  END Metrics;
  PROCEDURE Code(code: INTEGER; name, map, value: ARRAY OF CHAR);
  BEGIN
    LS.Int(b, code); LS.Char(b, 9X);
    LS.Char(b, CHR(ORD("0") + code DIV 64));
    LS.Char(b, CHR(ORD("0") + code DIV 8 MOD 8));
    LS.Char(b, CHR(ORD("0") + code MOD 8));
    IF name # "" THEN LS.Char(b, 9X); LS.Append(b, name) END;
    IF map # "" THEN
      LS.Char(b, 9X); LS.Append(b, map); LS.Char(b, " "); LS.Append(b, value)
    END;
    Ln
  END Code;
  PROCEDURE Write(file: ARRAY OF CHAR);
    VAR f: LoutIO.File;
  BEGIN
    f := LoutIO.Open(file, "w"); LoutIO.String(f, b.s^);
    IF ~LoutIO.Close(f) THEN Report(FALSE, "test file written") END
  END Write;
BEGIN
  name[1] := 0X; value[1] := ";"; value[2] := 0X;
  LS.Clear(b);
  LS.Append(b, "StartFontMetrics 4.1"); Ln;
  LS.Append(b, "FontName Test"); Ln;
  LS.Append(b, "XHeight 500"); Ln;
  LS.Append(b, "StartCharMetrics 53"); Ln;
  Metrics(32, "space");
  FOR i := ORD("A") TO ORD("Z") DO name[0] := CHR(i); Metrics(i, name) END;
  FOR i := ORD("a") TO ORD("z") DO name[0] := CHR(i); Metrics(i, name) END;
  LS.Append(b, "EndCharMetrics"); Ln;
  LS.Append(b, "StartKernPairs 0"); Ln;
  FOR k := 0 TO 299 DO
    LS.Append(b, "KPX "); LS.Char(b, CHR(ORD("A") + k DIV 26));
    LS.Char(b, " "); LS.Char(b, CHR(ORD("a") + k MOD 26));
    LS.Append(b, " -"); LS.Int(b, k + 1); Ln
  END;
  LS.Append(b, "EndKernPairs"); Ln;
  LS.Append(b, "EndFontMetrics"); Ln;
  Write("Test");

  LS.Clear(b);
  LS.Append(b, "# Test.LCM, for LoutFontsTest"); Ln;
  Code(32, "space", "", "");
  FOR i := ORD("A") TO ORD("Z") DO
    name[0] := CHR(i); Code(i, name, "", "")
  END;
  FOR i := ORD("a") TO ORD("z") DO
    name[0] := CHR(i); value[0] := CHR(i - 32); Code(i, name, "UC", value)
  END;
  Code(200, "Bogus", "UC", "A");
  Code(201, "", "", "");
  Code(202, "Next", "UC", "A;");
  Write("Test.LCM")
END TestFiles;

(* The databases' DbRetrieve, finding the entries of fonts.ld *)
PROCEDURE Retrieve(dbx: N.Node; gall: BOOLEAN; sym: N.Node;
    tag: ARRAY OF CHAR; VAR seq: LS.String; VAR dfnum: INTEGER;
    VAR dfpos: LONGINT; VAR dlnum: INTEGER; VAR cont: LONGINT): BOOLEAN;
  VAR i: INTEGER;
BEGIN
  FOR i := 0 TO entries - 1 DO
    IF tags[i] = tag THEN
      dfnum := db; dfpos := pos[i]; dlnum := lnum[i]; cont := 0;
      RETURN TRUE
    END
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

(* @Font's left parameter, the words of s *)
PROCEDURE Para(s: ARRAY OF CHAR): N.Node;
  VAR x, g: N.Node; o: N.Item; i, j: INTEGER; w: ARRAY 64 OF CHAR; p: D.Pos;
BEGIN
  x := L.New(N.acat); o := x(N.Item); Pos(p); o.pos := p;
  i := 0;
  WHILE s[i] # 0X DO
    j := 0;
    WHILE (s[i] # 0X) & (s[i] # " ") DO w[j] := s[i]; INC(i); INC(j) END;
    w[j] := 0X;
    IF L.Down(x) # x THEN g := L.NewGapObj(); L.Link(x, g) END;
    L.Link(x, Word(w));
    IF s[i] = " " THEN INC(i) END
  END;
  RETURN x
END Para;

PROCEDURE Change(s: ARRAY OF CHAR);
BEGIN Fonts.Change(style, Para(s))
END Change;

(* Word s, in the style's font, measured *)
PROCEDURE Measure(s: ARRAY OF CHAR; ligatures: BOOLEAN): N.Word;
  VAR w: N.Word;
BEGIN
  w := Word(s);
  w.wordFont := style.font; w.wordColour := 1; w.wordLanguage := 1;
  w.wordLigatures := ligatures; w.wordStrut := FALSE;
  w.wordBaselinemark := FALSE;
  Fonts.WordSize(w);
  RETURN w
END Measure;

PROCEDURE Size(name: ARRAY OF CHAR; s: ARRAY OF CHAR; ligatures: BOOLEAN;
               width, up, down: INTEGER);
  VAR w: N.Word;
BEGIN
  w := Measure(s, ligatures);
  IF (w.back[N.colm] # 0) OR (w.fwd[N.colm] # width)
      OR (w.back[N.rowm] # up) OR (w.fwd[N.rowm] # down) THEN
    Out.String("  "); Out.String(s); Out.String(": ");
    Out.Int(w.back[N.colm], 0); Out.Char(" "); Out.Int(w.fwd[N.colm], 0);
    Out.Char(" "); Out.Int(w.back[N.rowm], 0); Out.Char(" ");
    Out.Int(w.fwd[N.rowm], 0); Out.Ln;
    Report(FALSE, name)
  ELSE Report(TRUE, name)
  END
END Size;

(* The text of file name, printed *)
PROCEDURE Print(name: ARRAY OF CHAR);
  VAR f: LoutIO.File; c: INTEGER;
BEGIN
  f := LoutIO.Open(name, "r");
  c := LoutIO.Get(f);
  WHILE c # LoutIO.eof DO Out.Char(CHR(c)); c := LoutIO.Get(f) END;
  IF LoutIO.Close(f) THEN END
END Print;

(* x's structure, for the small capitals *)
PROCEDURE Show(x: N.Node);
  VAR link: N.Node;
BEGIN
  IF N.IsWord(x.kind) THEN
    Out.Char('"'); Out.String(x(N.Word).text^); Out.String('" font ');
    Out.Int(x(N.Word).wordFont, 0)
  ELSIF x.kind = N.gapObj THEN Out.String("gap")
  ELSE
    IF x.kind = N.oneCol THEN Out.String("onecol")
    ELSIF x.kind = N.acat THEN Out.String("acat")
    ELSIF x.kind = N.vshift THEN
      Out.String("vshift "); Out.Int(x(N.Object).shiftGap.width, 0)
    ELSE Out.String("kind "); Out.Int(x.kind, 0)
    END;
    Out.String(" (");
    link := L.Down(x);
    WHILE link # x DO
      IF link # L.Down(x) THEN Out.String(", ") END;
      Show(L.Child(link));
      link := L.NextDown(link)
    END;
    Out.String(")")
  END
END Show;

(* Page mappings (Phase 14.5, decision 35): a page has its base's
   codes below 128, and gives 128 to 255 in order, a name given again
   keeping its first code *)
PROCEDURE Pages;
  VAR base, p, q, i: INTEGER; c, c2: CHAR; s: LS.String; ok: BOOLEAN;
    r, r2: LONGINT;
BEGIN
  base := Maps.Load("LtLatin1.LCM", D.none, TRUE);
  p := Maps.NewPage(base);
  Report(Maps.IsPage(p) & ~Maps.IsPage(base), "a page is a page, its base not");
  s := Maps.EncodingName(p);
  Report(LS.Equal(s^, "pvec1"), "the first page is pvec1");
  Report(Maps.Room(p) = 128, "a new page has 128 codes free");
  s := Maps.CharName(p, "A");
  Report(LS.Equal(s^, "A") & (Maps.Unicode(p, "A") = 41H),
    "A is the base's");
  Report((Maps.Map(p, Maps.upper, "a") = "A")
    & (Maps.Map(p, Maps.lower, "A") = "a"), "and so are a's and A's maps");
  Report((Maps.Code(p, 0E9H) = 0X) & (Maps.Unicode(p, 80X) = -1),
    "no code above 127 is given yet");
  c := Maps.AddChar(p, "zacute", 17AH);
  c2 := Maps.AddChar(p, "Zacute", 179H);
  Report((c = 80X) & (c2 = 81X), "codes are given from 128, in order");
  s := Maps.CharName(p, 80X);
  Report(LS.Equal(s^, "zacute") & (Maps.Unicode(p, 80X) = 17AH)
    & (Maps.Code(p, 17AH) = 80X) & (Maps.CharEncoding("zacute", p) = 80X),
    "a code given has its name and Unicode");
  Maps.SetMap(p, Maps.upper, c, c2); Maps.SetMap(p, Maps.lower, c2, c);
  Report((Maps.Map(p, Maps.upper, c) = c2) & (Maps.Map(p, Maps.lower, c2) = c),
    "a code given takes its case partners");
  c := Maps.AddChar(p, "zacute", 17AH);
  Report((c = 82X) & (Maps.CharEncoding("zacute", p) = 80X),
    "a name given again keeps its first code");
  Report(Maps.Room(p) = 125, "three codes are used");
  ok := TRUE;
  FOR i := 3 TO 127 DO
    IF Maps.AddChar(p, "a", 61H) = 0X THEN ok := FALSE END
  END;
  Report(ok & (Maps.Room(p) = 0), "a page holds 128 codes");
  Report(Maps.AddChar(p, "b", 62H) = 0X, "and no more");
  q := Maps.NewPage(base);
  s := Maps.EncodingName(q);
  Report(LS.Equal(s^, "pvec2") & (Maps.Room(q) = 128)
    & (Maps.Code(q, 17AH) = 0X), "the next page is pvec2, and empty");

  (* glyph runes (decision 42): a glyph by name, beyond every Unicode *)
  r := Maps.GlyphRune("quotesingle"); r2 := Maps.GlyphRune("glyph7");
  Report((r >= Maps.glyphRunes) & (r2 = r + 1)
    & (Maps.GlyphRune("quotesingle") = r), "a glyph rune is the same each time");
  s := Maps.GlyphName(r2);
  Report(LS.Equal(s^, "glyph7"), "and has its name");
  c := Maps.AddChar(q, "quotesingle", r); c2 := Maps.AddChar(q, "glyph7", r2);
  Report((Maps.Code(q, r) = c) & (Maps.Unicode(q, c) = r)
    & (Maps.Shown(q, c) = 27H) & (Maps.Shown(q, c2) = -1)
    & (Maps.Shown(q, "A") = 41H),
    "a page's glyph rune is shown as its name's Unicode, or none")
END Pages;

PROCEDURE Run;
  VAR a: INTEGER; t, cs, root, dbx, x, parent: N.Node; w: N.Word;
    out: LoutIO.File; none: BOOLEAN; code: CHAR; i, px, py, k: INTEGER;
    s: LS.String; f: Fonts.Font; saved: N.Style; t2: ARRAY 3 OF CHAR;
    m: INTEGER; mt: Fonts.Metrics;
BEGIN
  D.Init; S.Init; Lex.Init; F.Init;
  (* a source file, below the database files on the lexer's stack, as
     in a run; never read *)
  a := F.DefineFile("in.lt", "", D.none, F.sourceFile, F.sourcePath);
  C.Parse(1);
  Col.Init(C.useTexture); Predef.Init; Maps.Init; Fonts.Init; E.Init; O.Init;
  db := F.DefineFile("fonts", F.dataSuffix, D.none, F.databaseFile,
    F.databasePath);
  F.AddToPath(F.fontPath, L.MakeWord(N.word, "../../data/font", D.none));
  F.AddToPath(F.mappingPath, L.MakeWord(N.word, "../../data/maps", D.none));
  (* the current directory, for Test and Test.LCM *)
  F.AddToPath(F.fontPath, L.MakeWord(N.word, "", D.none));
  F.AddToPath(F.mappingPath, L.MakeWord(N.word, "", D.none));
  S.PushScope(S.startSym, FALSE, FALSE);
  Lex.Push(F.FirstFile(F.sourceFile), 0, F.sourceFile, 1, FALSE);
  P.InitParser(C.crossDbName^);
  H.DbRetrieve := Retrieve;

  (* the font databases: one, which Retrieve stands for *)
  cs := L.New(N.crossSym); root := L.New(N.acat); dbx := L.New(N.acat);
  L.Link(root, cs); L.Link(dbx, cs);
  Predef.fontDefSym.crossSym := cs;

  (* the first font: Times Base, read at 1000 (font 1), then 12p (2) *)
  line := 0;
  Change("Times Base 12p");
  Report(style.font = 2, "Times Base 12p is font 2");
  Report(Fonts.Size(1, NIL) = 1000, "font 1 is the AFM's size");
  Report(Fonts.Size(2, NIL) = 240, "font 2 is 12p");
  s := Fonts.FamilyAndFace(2);
  Report(LS.Equal(s^, "Times Base"), "its family and face");
  s := Fonts.Name(1);
  Report(LS.Equal(s^, "fnt1"), "font 1's name");
  s := Fonts.Name(2);
  Report(LS.Equal(s^, "fnt1"), "font 2's name is font 1's");
  (* space: WX 250 at 1000, (250 * 240) / 1000 = 60 *)
  Report((style.spaceGap.width = 60) & (style.spaceGap.units = N.fixedUnit)
    & (style.spaceGap.mode = N.edgeMode), "the space gap is the space's width");
  (* XHeight 450 *)
  Report((Fonts.HalfXHeight(1) = 225) & (Fonts.HalfXHeight(2) = 54),
    "half x-heights 225, and 54 scaled");

  Change("50p");
  Report(style.font = 1, "50p is font 1 again");

  (* at 1000, with half x-height 225:
     A: WX 722, B 15 0 706 674; V: WX 722, B 16 -11 697 662; KPX A V -135.
     722 + 722 - 135, and V's last adjust 697 - 722 = -25: 1284.
     Up 674 - 225 = 449; down 225 - -11 = 236 *)
  Size("AV kerned", "AV", TRUE, 1284, 449, 236);
  (* V: B 16 -11 697 662, A: B 15 0 706 674; KPX V A -135.
     722 + 722 - 135, A's last adjust 706 - 722 = -16 *)
  Size("VA kerned", "VA", TRUE, 1293, 449, 236);
  (* f: WX 333, B 20 0 383 683, L i fi; fi: WX 556, B 31 0 521 683.
     556 + 521 - 556 = 521; up 683 - 225 = 458, down 225 - 0 *)
  Size("fi a ligature", "fi", TRUE, 521, 458, 225);
  (* i: WX 278, B 16 0 253 683; KPX f i -20.
     333 + 278 - 20 + 253 - 278 = 566 *)
  Size("fi without ligatures", "fi", FALSE, 566, 458, 225);
  (* ffi: f then fi: 333 + 556 - 35 = 854 *)
  Size("ffi is f fi", "ffi", TRUE, 854, 458, 225);
  (* fl: WX 556, B 32 0 521 683; and a: WX 444, B 37 -10 442 460.
     "afl": 444 + 556 - 35 = 965; up 458, down 235 *)
  Size("a ligature after a letter", "afl", TRUE, 965, 458, 235);
  Size("the empty word", "", TRUE, 0, 0, 0);

  (* 12p: each scaled by 240/1000, truncated: A and V 173, the kern
     -32, V's last adjust -6: 308; up 674*240/1000 = 161 less 54 is
     107, the C scaling up (449 * 240) / 1000 = 107 directly; down
     (-236 * 240) / 1000 = -56 *)
  Change("12p");
  Report(style.font = 2, "12p is font 2 again");
  Size("AV at 12p", "AV", TRUE, 308, 107, 56);

  (* smaller by 3p: 180 *)
  Change("-3p");
  Report((style.font = 3) & (Fonts.Size(3, NIL) = 180), "-3p is font 3, 9p");
  Change("+3p");
  Report(style.font = 2, "+3p is font 2");

  (* another face in the family, and a family name for a face *)
  Change("Slope");
  Report((style.font = 5) & (Fonts.Size(5, NIL) = 240), "Slope 12p is font 5");
  s := Fonts.Family(5);
  Report(LS.Equal(s^, "Times"), "Slope's family");
  s := Fonts.Face(5);
  Report(LS.Equal(s^, "Slope"), "Slope's face");
  Change("Base");
  Report(style.font = 2, "Base is font 2");
  saved := style;
  Change("Times Nonesuch");  (* 37.46 *)
  Change("Times");           (* 37.45 *)
  Change("Times Base 0p");   (* 37.50 *)
  Report(style.font = saved.font, "failed changes change no font");

  (* the other options *)
  Change("nolig smallcaps nostrut baselinemark");
  Report(~style.ligatures & (style.smallCaps = N.smallCapsOn) & ~style.strut
    & style.baselinemark, "options");
  Change("lig nosmallcaps strut xheight2mark");
  Report(style.ligatures & (style.smallCaps = N.smallCapsOff) & style.strut
    & ~style.baselinemark, "options undone");

  (* a character not in the font: replaced by a space (37.60); x is
     WX 500, the space 250, each scaled to 12p, and the space's urx
     is 0, so no last adjustment: 120 + 60 *)
  t2[0] := "x"; t2[1] := 1X; t2[2] := 0X;
  w := Measure(t2, TRUE);
  Report((w.text[1] = " ") & (w.fwd[N.colm] = 120 + 60),
    "a missing glyph is a space");

  (* small capitals: 0.7f of 12p is 168, a new size (font 6); half
     x-heights 54 and (225 * 168) / 1000 = 37, so a shift of 17 *)
  style.smallcapsLen := Libc.Int(0.7 * N.fr);
  parent := L.New(N.acat);
  w := Measure("Hello", TRUE); L.Link(parent, w);
  x := Fonts.MapSmallCaps(w, style);
  Out.String("# "); Show(x); Out.Ln;
  Report(L.Parent(L.Up(x)) = parent, "small capitals replace the word");
  w := Measure("HELLO", TRUE); L.Link(parent, w);
  x := Fonts.MapSmallCaps(w, style);
  Out.String("# "); Show(x); Out.Ln;
  w := Measure("hi there", TRUE); L.Link(parent, w);
  x := Fonts.MapSmallCaps(w, style);
  Out.String("# "); Show(x); Out.Ln;
  Report(Fonts.Size(6, NIL) = 168, "small capitals are 0.7f");

  (* Latin-2, with Ti-Rm+'s extra characters and composites:
     CC Aogonek 2 ; PCC A 0 0 ; PCC ogonek 300 0 ; and Aogonek is
     0A1X in LtLatin2.LCM. ogonek is there twice, at 158 and 178: the
     C's name table finds the first *)
  Change("TimesCE Base 50p");
  Report(style.font = 7, "TimesCE Base is font 7");
  f := Fonts.Get(7);
  i := f.Composite(0A1X);
  Report(i > 0, "Aogonek is a composite");
  f.Piece(i, code, px, py);
  Report((code = "A") & (px = 0) & (py = 0), "its first piece");
  f.Piece(i + 1, code, px, py);
  Report((code = 9EX) & (px = 300) & (py = 0), "its second piece");
  f.Piece(i + 2, code, px, py);
  Report(code = 0X, "and no more");
  Report(f.Composite("A") = 0, "A is not a composite");
  (* Aogonek: C -1 ; WX 722 ; N Aogonek ; B 15 0 706 674 in Ti-Rm+:
     722 - 16 *)
  Size("an extra character", 0A1X, TRUE, 706, 449, 225);
  (* KPX A V -135, used for Aogonek V, whose unaccented forms are A V *)
  k := Fonts.KernLength(f, 2, 0A1X, "V");
  Report(k = -135, "kerning of the unaccented characters");

  (* Test, made by TestFiles: font 8, mapping Test.LCM *)
  Change("Test Base 50p");
  Report(style.font = 8, "Test Base is font 8");
  f := Fonts.Get(8); m := Fonts.Mapping(8, D.none);
  (* bug 30: Bogus's map, with no ";", is read, and the line after *)
  Report(Maps.CharEncoding("Bogus", m) = 0C8X, "Bogus is 200");
  Report(Maps.Map(m, Maps.upper, 0C8X) = "A", "a map with no ; ends the line");
  Report(Maps.Map(m, Maps.upper, 0CAX) = "A", "and the next line is read");
  (* a code with no name has none, not the name before it *)
  s := Maps.CharName(m, 0C9X);
  Report(LS.Equal(s^, ".notdef"), "a code with no name");
  Report(Maps.Map(m, Maps.upper, "q") = "Q", "q's upper case");
  (* bug 31: 300 kerns, each its own size: KPX L n -300, the last *)
  Report(Fonts.KernLength(f, m, "L", "n") = -300, "the 300th kern size");
  Report(Fonts.KernLength(f, m, "A", "a") = -1, "the first kern size");
  Report(Fonts.KernLength(f, m, "A", "B") = 0, "no kern");
  (* bug 32: A's 300 empty ligature lists; "AB", 500 + 500, no
     ligature or kern; up 500 - 250, down 250 *)
  Size("empty ligature lists", "AB", TRUE, 1000, 250, 250);
  (* bug 86: B's 300th ligature, past the C's 507 entries: "Bc" is a,
     500 wide; without ligatures, 500 + 500 less KPX B c's 29 *)
  Size("the 300th ligature", "Bc", TRUE, 500, 250, 250);
  Size("no ligatures", "Bc", FALSE, 971, 250, 250);
  (* bug 33: Bogus is in Test.LCM, not in Test *)
  f.GetMetrics(0C8X, mt);
  Report((mt.up = 0) & (mt.down = 0) & (mt.left = 0) & (mt.right = 0)
    & (mt.lastAdjust = 0) & ~f.Known(0C8X), "a character not in the font");
  (* bug 34: @Mapping { - }, no characters, so A has no glyph (37.60),
     nor has space; and it is not recoded *)
  Change("Plain");
  Report(style.font = 9, "Test Plain is font 9");
  Report(Fonts.Mapping(9, D.none) = 0, "with no mapping");
  w := Measure("A", TRUE);
  Report((w.text[0] = " ") & (w.fwd[N.colm] = 0), "a word in no mapping");

  Pages;

  (* the PostScript for the fonts *)
  out := LoutIO.Open("fonts.out", "w");
  Fonts.PrintAll(out);
  none := Fonts.Needed(out, NIL);
  IF LoutIO.Close(out) THEN END;
  Report(~none, "fonts are needed");
  Print("fonts.out")
END Run;

BEGIN
  failures := 0;
  Database; TestFiles; Run;
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END LoutFontsTest.
