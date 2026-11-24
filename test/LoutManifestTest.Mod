MODULE LoutManifestTest;
(* Tests of LoutManifest: a small document is parsed, and each of its
   components is manifested, as a real object, in the C's initial
   style, and printed: a word as itself, quoted if it was, with _ after
   it if underlined; a gap as <width>, with ^ for a mark; a thread as
   its kind and how many objects it joins; a closure as its symbol's
   name; anything else as its kind and its children in braces. The
   warnings go to standard error, compared with LoutManifestTest.errors.
   Runs in the directory it is started in, writing in.lt there. *)

IMPORT Out, LoutDiag, LoutIO, LS := LoutStrings, N := LoutNodes,
  L := LoutList, F := LoutFiles, S := LoutSymbols, T := LoutTokens,
  Lex := LoutLex, C := LoutCommand, H := LoutHooks, Predef := LoutPredef,
  P := LoutParser, E := LoutEnv, Col := LoutColour, M := LoutManifest;

VAR
  failures, count: INTEGER;
  style: N.Style;
  initEnv: N.Node;  (* the environment TransferInit is given *)

PROCEDURE Report(ok: BOOLEAN; name: ARRAY OF CHAR);
BEGIN
  IF ok THEN Out.String("ok   - ") ELSE Out.String("FAIL - "); INC(failures) END;
  Out.String(name); Out.Ln
END Report;

PROCEDURE Source;
  VAR f: LoutIO.File;
  PROCEDURE Line(s: ARRAY OF CHAR);
  BEGIN LoutIO.String(f, s); LoutIO.Char(f, 0AX)
  END Line;
BEGIN
  f := LoutIO.Open("in.lt", "w");
  Line("def @A right x { x }");
  Line("def @E named a { 1 } { a }");
  Line("def @R right x { x @R x }");
  Line("@A { hello world }");
  Line("//");
  Line("@A { {@Next 9} {@Next a99b} {@Next x0} {@Next 0099} {@Next abc}");
  Line("  {@Next 1x199} {@Next 99999999999} }");
  Line("//");
  Line("@A { {3 @Plus 4} {3 @Minus 10} {x @Plus 1} {2147483647 @Plus 1}");
  Line("  {-2147483648 @Minus 1} {2147483648 @Plus 0} }");
  Line("//");
  Line("@A { b @Case { a @Yield 1 b @Yield 2 else @Yield 3 } }");
  Line("//");
  Line("@A { zz @Case { a @Yield 1 else @Yield 3 } }");
  Line("//");
  Line("@A { q @Case { { a c } @Yield 1 b @Yield 2 } }");
  Line("//");
  Line("@A { {x y} @Case { a @Yield 1 } }");
  Line("//");
  Line("@A { x @Case y }");
  Line("//");
  Line("@A { @Underline { u v } w }");
  Line("//");
  Line('@A { "a"b c"d"e  f }');
  Line("//");
  Line("@A { a ^/ b / c }");
  Line("//");
  Line("@A { a | b ^| c }");
  Line("//");
  Line("@A { @E @Open { a } }");
  Line("//");
  Line("@A { x @Open { y } }");
  Line("//");
  Line("@A { { k @Yield v } @SetContext { @GetContext k } }");
  Line("//");
  Line("@A { { k @Yield v } @SetContext { { k @Yield w } @SetContext");
  Line("  { @GetContext k } @GetContext k @GetContext none } }");
  Line("//");
  Line("@A { { a b c } @Common { a b d } }");
  Line("//");
  Line("@A { { a b c } @Rump { a b d } }");
  Line("//");
  Line("@A { { a b } @Meld { b c } }");
  Line("//");
  Line("@A { @CurrYUnit @CurrZUnit @CurrLang @CurrFamily }");
  Line("//");
  Line("@A { ins @Insert { a b } }");
  Line("//");
  Line("@A { @OneOf { x | y } }");
  Line("//");
  Line("@A { 30d @Rotate x 5p @Rotate y 2d @HShift z 1c @Wide w }");
  Line("//");
  Line("@A { 2 @Scale x }");
  Line("//");
  Line("@A { @Verbatim { one  two } }");
  Line("//");
  Line("@A { x @Tagged y }");
  Line("//");
  Line("@A { @R z }");
  Line("//");
  Line("@A { @HContract { a ^/ b } }");
  Line("//");
  Line("@A { a &2s b &0i c }");
  LoutIO.Char(f, 0AX);
  IF ~LoutIO.Close(f) THEN Report(FALSE, "in.lt written") END
END Source;

PROCEDURE Echo(x: N.Node);
  VAR link, y: N.Node; w: N.Word; g: N.GapObj; i: N.Item; n: INTEGER;
    s: LS.String; first: BOOLEAN;
BEGIN
  IF N.IsWord(x.kind) THEN
    w := x(N.Word);
    IF x.kind = N.qword THEN Out.Char(22X) END;
    Out.String(w.text^);
    IF x.kind = N.qword THEN Out.Char(22X) END;
    IF w.underline = N.underOn THEN Out.Char("_") END
  ELSIF x.kind = N.gapObj THEN
    g := x(N.GapObj);
    Out.Char("<"); Out.Int(g.gap.width, 0);
    IF g.gap.mark THEN Out.Char("^") END;
    Out.Char(">")
  ELSIF (x.kind = N.colThr) OR (x.kind = N.rowThr) THEN
    s := N.Image(x.kind); Out.String(s^); Out.Char("/");
    n := 0; link := L.Down(x);
    WHILE link # x DO INC(n); link := L.NextDown(link) END;
    Out.Int(n, 0)
  ELSIF x.kind = N.closure THEN
    y := T.Actual(x); s := S.SymName(y); Out.String(s^)
  ELSE
    s := N.Image(x.kind); Out.String(s^);
    i := x(N.Item);
    IF i.underline = N.underOn THEN Out.Char("_") END;
    Out.Char("{"); first := TRUE;
    link := L.Down(x);
    WHILE link # x DO
      y := L.Child(link);
      IF y.kind # N.env THEN
        IF ~first THEN Out.Char(" ") END;
        Echo(y); first := FALSE
      END;
      link := L.NextDown(link)
    END;
    Out.Char("}")
  END
END Echo;

(* Each component but the first is @Null // the closure *)
PROCEDURE Component(x: N.Node);
  VAR bt, ft: M.Threads; target, crs, enclose, hold: N.Node; s: N.Style;
BEGIN
  IF x # NIL THEN
    IF x.kind = N.vcat THEN x := L.Child(L.LastDown(x)) END;
    (* held, as the C's galleys hold their components *)
    hold := L.New(N.acat);
    IF L.Up(x) # x THEN L.DeleteLink(L.Up(x)) END;
    L.Link(hold, x);
    bt[0] := NIL; bt[1] := NIL; ft[0] := NIL; ft[1] := NIL;
    target := NIL; crs := NIL; enclose := NIL; s := style;
    x := M.Manifest(x, initEnv, s, bt, ft, target, crs, TRUE, FALSE, enclose,
      FALSE);
    INC(count); Out.Int(count, 2); Out.String(": "); Echo(x); Out.Ln;
    L.DisposeObject(hold)
  END
END Component;

(* env, kept, and held as the C's root galley holds it *)
PROCEDURE Init(env: N.Node);
  VAR hold: N.Node;
BEGIN initEnv := env; hold := L.New(N.acat); L.Link(hold, env)
END Init;

PROCEDURE InitialStyle;
BEGIN
  N.SetGap(style.lineGap, FALSE, FALSE, FALSE, N.fixedUnit, N.markMode,
    18 * N.pt);
  style.vadjust := FALSE; style.hadjust := FALSE; style.padjust := FALSE;
  style.spaceStyle := N.spaceLout;
  N.SetGap(style.spaceGap, FALSE, FALSE, TRUE, N.fixedUnit, N.edgeMode, N.em);
  style.hyphStyle := N.hyphUndef;
  style.smallCaps := N.smallCapsOff;
  style.font := 0; style.colour := 0; style.underlineColour := 0;
  style.texture := 1; style.outline := FALSE; style.language := 0;
  style.yunit := 0; style.zunit := 0;
  style.baselinemark := FALSE; style.strut := FALSE; style.ligatures := TRUE;
  style.context.key := NIL; style.context.value := NIL;
  style.context.env := NIL; style.context.style := NIL
END InitialStyle;

PROCEDURE Run;
  VAR t, res: N.Node; a: INTEGER;
BEGIN
  LoutDiag.Init; S.Init; Lex.Init; F.Init;
  a := F.DefineFile("in.lt", "", LoutDiag.none, F.sourceFile, F.sourcePath);
  C.Parse(1);
  Col.Init(C.useTexture); Predef.Init; E.Init; M.Init;
  InitialStyle; count := 0;
  H.TransferComponent := Component; H.TransferEnd := Component;
  H.TransferInit := Init;
  S.PushScope(S.startSym, FALSE, FALSE);
  Lex.Push(F.FirstFile(F.sourceFile), 0, F.sourceFile, 1, FALSE);
  P.InitParser(C.crossDbName^);
  t := T.NewToken(N.begin, LoutDiag.none, 0, 0, N.beginPrec, S.startSym);
  res := H.parse(t, S.startSym, TRUE, TRUE);
  H.TransferEnd(res);
  Report(count = 29, "every component manifested")
END Run;

BEGIN
  failures := 0;
  Source; Run;
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END LoutManifestTest.
