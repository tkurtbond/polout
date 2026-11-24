MODULE LoutStyleTest;
(* Tests of LoutStyle and LoutColour: the changes @Space, @Break,
   @YUnit, @ZUnit, @SetColour, @SetUnderlineColour and @SetTexture
   make to a style. The warnings go to standard error, compared with
   LoutStyleTest.errors. *)

IMPORT Out, D := LoutDiag, LS := LoutStrings, LoutHooks, N := LoutNodes,
  L := LoutList, St := LoutStyle, C := LoutColour;

VAR
  failures: INTEGER;
  style: N.Style;
  line: INTEGER;  (* each object is on a line of its own *)

PROCEDURE Report(ok: BOOLEAN; name: ARRAY OF CHAR);
BEGIN
  IF ok THEN Out.String("ok   - ") ELSE Out.String("FAIL - "); INC(failures) END;
  Out.String(name); Out.Ln
END Report;

PROCEDURE Name(VAR b: LS.Buffer; f: INTEGER);
BEGIN LS.Append(b, "style.lt")
END Name;

PROCEDURE Source(VAR b: LS.Buffer; f: INTEGER);
BEGIN LS.Append(b, ' file "'); Name(b, f); LS.Char(b, 22X)
END Source;

PROCEDURE FontSize(fnum: INTEGER; x: N.Node): INTEGER;
BEGIN RETURN 200
END FontSize;

PROCEDURE Pos(VAR p: D.Pos);
BEGIN INC(line); D.SetPos(p, 1, line, 1)
END Pos;

PROCEDURE Word(s: ARRAY OF CHAR): N.Word;
  VAR p: D.Pos;
BEGIN Pos(p); RETURN L.MakeWord(N.word, s, p)
END Word;

PROCEDURE Object(kind: INTEGER): N.Node;
  VAR x: N.Node; o: N.Item; p: D.Pos;
BEGIN x := L.New(kind); o := x(N.Item); Pos(p); o.pos := p; RETURN x
END Object;

(* A paragraph of the words in s, which are separated by spaces, with
   a gap object between each two *)
PROCEDURE Para(s: ARRAY OF CHAR): N.Node;
  VAR x, g: N.Node; i, j: INTEGER; w: ARRAY 64 OF CHAR;
BEGIN
  x := Object(N.acat); i := 0;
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

PROCEDURE Fresh;
BEGIN
  N.SetGap(style.spaceGap, FALSE, FALSE, TRUE, N.fixedUnit, N.edgeMode, 100);
  N.SetGap(style.lineGap, FALSE, FALSE, TRUE, N.fixedUnit, N.edgeMode, 240);
  style.yunit := 7; style.zunit := 9; style.font := 0;
  style.spaceStyle := N.spaceLout; style.hyphStyle := N.hyphOff;
  style.fillStyle := N.fillOff; style.displayStyle := N.displayLeft;
  style.outdentLen := 0; style.blanklinescale := N.sf;
  style.nobreakfirst := FALSE; style.nobreaklast := FALSE;
  style.marginkerning := FALSE;
  style.colour := 0; style.underlineColour := 0; style.texture := 1
END Fresh;

PROCEDURE ScaleFactors;
BEGIN
  Report(St.GetScaleFactor(Word("0.5")) = 0.5, "a scale factor");
  Report(St.GetScaleFactor(Word("100")) = 100, "100 is a scale factor");
  Report(St.GetScaleFactor(Word("x")) = 1, "not a number is 1");
  Report(St.GetScaleFactor(Word("0.005")) = 1, "too small is 1");
  Report(St.GetScaleFactor(Word("101")) = 1, "too large is 1");
  Report(St.GetScaleFactor(Object(N.acat)) = 1, "not a word is 1")
END ScaleFactors;

PROCEDURE Spaces;
BEGIN
  Fresh;
  St.SpaceChange(style, Word("tex"));
  Report(style.spaceStyle = N.spaceTex, "@Space tex");
  St.SpaceChange(style, Word("+0.5s"));
  Report(style.spaceGap.width = 150, "@Space an increment");
  St.SpaceChange(style, Word("-2s"));
  Report(style.spaceGap.width = 0, "@Space a decrement is at least 0");
  St.SpaceChange(style, Para("troff 1c"));
  Report((style.spaceStyle = N.spaceTroff) & (style.spaceGap.width = 567),
    "@Space a paragraph");
  St.SpaceChange(style, Word("+1r"));
  Report(style.spaceGap.width = 567, "@Space incompatible units");
  St.SpaceChange(style, Word("loose"));
  Report(style.spaceStyle = N.spaceTroff, "@Space unknown option");
  St.SpaceChange(style, Word(""));
  Report(style.spaceGap.width = 567, "@Space empty");
  St.SpaceChange(style, Object(N.vcat));
  Report(style.spaceGap.width = 567, "@Space not a word")
END Spaces;

PROCEDURE Breaks;
  VAR x: N.Node;
BEGIN
  Fresh;
  St.BreakChange(style, Word("hyphen"));
  Report(style.hyphStyle = N.hyphOn, "@Break hyphen");
  St.BreakChange(style, Para("cragged unbreakablefirst marginkerning"));
  Report((style.fillStyle = N.fillOn) & (style.displayStyle = N.displayCentre)
    & style.nobreakfirst & style.marginkerning, "@Break a paragraph");
  St.BreakChange(style, Word("2.0vx"));
  Report((style.lineGap.width = 480) & (style.lineGap.mode = N.markMode),
    "@Break a line gap");
  St.BreakChange(style, Word("+1r"));
  Report(style.lineGap.width = 480, "@Break incompatible units");
  St.BreakChange(style, Para("setoutdent 2s olines"));
  Report((style.outdentLen = 200) & (style.fillStyle = N.fillOff)
    & (style.displayStyle = N.displayORagged), "@Break setoutdent");
  St.BreakChange(style, Para("setoutdent +1s"));
  Report(style.outdentLen = 300, "@Break setoutdent an increment");
  St.BreakChange(style, Para("blanklinescale 0.5"));
  Report(style.blanklinescale = 128, "@Break blanklinescale");
  St.BreakChange(style, Para("blanklinescale 0.3"));
  Report(style.blanklinescale = 76, "@Break blanklinescale, truncated");
  St.BreakChange(style, Para("adjust setoutdent"));
  Report(style.outdentLen = 300, "@Break setoutdent missing");
  St.BreakChange(style, Para("blanklinescale"));
  Report(style.blanklinescale = 76, "@Break blanklinescale missing");
  St.BreakChange(style, Word("setoutdent"));
  Report(style.outdentLen = 300, "@Break setoutdent alone");
  St.BreakChange(style, Word("blanklinescale"));
  Report(style.blanklinescale = 76, "@Break blanklinescale alone");
  St.BreakChange(style, Word("loose"));
  Report(style.fillStyle = N.fillOn, "@Break unknown option");
  x := Para("ragged");  L.Link(x, Object(N.vcat));
  St.BreakChange(style, x);
  Report(style.displayStyle = N.displayLeft, "@Break not a word in a paragraph");
  St.BreakChange(style, Object(N.vcat));
  Report(style.displayStyle = N.displayLeft, "@Break not a word")
END Breaks;

PROCEDURE Units;
BEGIN
  Fresh;
  St.YUnitChange(style, Word("1c"));
  Report(style.yunit = 567, "@YUnit");
  St.ZUnitChange(style, Word("+1p"));
  Report(style.zunit = 29, "@ZUnit an increment");
  St.YUnitChange(style, Word("1r"));
  Report(style.yunit = 567, "@YUnit not fixed");
  St.ZUnitChange(style, Word("1w"));
  Report(style.zunit = 29, "@ZUnit not fixed")
END Units;

PROCEDURE Colours;
  VAR w: N.Word;
BEGIN
  Fresh; C.Init(TRUE);
  C.ColourChange(style, Word("red"));
  Report((style.colour = 1) & (style.underlineColour = 1), "@SetColour");
  C.ColourUnderlineChange(style, Word("blue"));
  Report((style.colour = 1) & (style.underlineColour = 2),
    "@SetUnderlineColour");
  C.ColourChange(style, Word("blue"));
  Report((style.colour = 2) & (style.underlineColour = 2),
    "@SetColour a colour seen before");
  C.ColourChange(style, Word("nochange"));
  Report(style.colour = 2, "@SetColour nochange");
  C.ColourUnderlineChange(style, Word("red"));
  C.ColourChange(style, Word(""));
  Report((style.colour = 2) & (style.underlineColour = 2),
    "@SetColour empty sets the underline colour");
  C.ColourChange(style, Object(N.acat));
  Report(style.colour = 2, "@SetColour not a word");
  w := C.ColourCommand(1);
  Report(w.text^ = "red", "ColourCommand");
  Report(w.wordColour = 1, "the colour's word knows its number");
  w := C.TextureCommand(1);
  Report(w.text^ = "LoutTextureSolid", "texture 1 is solid");
  C.TextureChange(style, Word("LoutTextureStriped"));
  Report(style.texture = 2, "@SetTexture");
  C.TextureChange(style, Object(N.acat));
  Report(style.texture = 2, "@SetTexture not a word");
  C.Init(FALSE); style.texture := 1;
  C.TextureChange(style, Word("LoutTextureStriped"));
  Report(style.texture = 1, "@SetTexture ignored with -t");
  C.TextureChange(style, Object(N.acat));
  C.ColourChange(style, Word("green"));
  Report(style.colour = 1, "a run begins with no colours")
END Colours;

BEGIN
  failures := 0; line := 0;
  D.FileName := Name; D.FileSource := Source;
  LoutHooks.FontSize := FontSize;
  ScaleFactors; Spaces; Breaks; Units; Colours;
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END LoutStyleTest.
