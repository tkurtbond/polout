MODULE LoutObjectIOTest;
(* Tests of LoutObjectIO: a small document is parsed, each of its
   components (closures of @A and @F) is written to database
   file a.ld, and the file is printed. Each is then read back, from
   where AppendToFile said it was, and written to b.ld, which must be
   the same; and each read back must begin on the line it was said to
   begin on, which the C got wrong after a @Verbatim. Runs in the
   directory it is started in, writing in.lt, a.ld and b.ld there. *)

IMPORT Out, LoutDiag, LoutIO, LS := LoutStrings, N := LoutNodes,
  L := LoutList, F := LoutFiles, S := LoutSymbols, T := LoutTokens,
  Lex := LoutLex, C := LoutCommand, H := LoutHooks, Predef := LoutPredef,
  P := LoutParser, E := LoutEnv, Col := LoutColour, O := LoutObjectIO;

CONST
  max = 32;

VAR
  failures: INTEGER;
  db: INTEGER;  (* the database file written *)
  count: INTEGER;
  pos, lnum: ARRAY max OF INTEGER;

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
  Line("def @B named n { dflt } named @Sub { s } right x { n x }");
  Line("def @C precedence 50 left l right r { l r }");
  Line("def @D { d }");
  Line("def @E named a { 1 } { a }");
  Line("def @F body x { x }");
  Line("@A { hello world }");
  Line("//");
  Line('@A { "quoted\"word" and  { x | y } "" }');
  Line("//");
  Line("@A { a / b // c ^/ d //1.5vx e }");
  Line("//");
  Line("@A { @B n { one two } @Sub { three } { four } }");
  Line("//");
  Line("@A { left @C right }");
  Line("//");
  Line("@A { @OneCol { x } @Font { Times Base 12p } y {} z");
  Line("  on a new line }");
  Line("//");
  Line("@A { @Verbatim @Begin");
  Line("line one");
  Line("line two");
  Line("@End @Verbatim }");
  Line("//");
  Line("@A { 1c @Wide { x } @E a { 2 } @Null @D }");
  Line("//");
  Line("@F { body text }");
  Line("//");
  Line("@A { @Verbatim { one line } }");
  Line("//");
  Line("@A { x @Case { x @Yield 1 else @Yield 2 } }");
  LoutIO.Char(f, 0AX);
  IF ~LoutIO.Close(f) THEN Report(FALSE, "in.lt written") END
END Source;

(* Each component but the first is @Null // the closure *)
PROCEDURE Component(x: N.Node);
BEGIN
  IF x # NIL THEN
    IF x.kind = N.vcat THEN x := L.Child(L.LastDown(x)) END;
    O.AppendToFile(x, db, pos[count], lnum[count]); INC(count)
  END
END Component;

PROCEDURE Ignore(x: N.Node);
END Ignore;

(* The text of file name *)
PROCEDURE Text(name: ARRAY OF CHAR; VAR b: LS.Buffer);
  VAR f: LoutIO.File; c: INTEGER;
BEGIN
  LS.Clear(b);
  f := LoutIO.Open(name, "r");
  IF f # NIL THEN
    c := LoutIO.Get(f);
    WHILE c # LoutIO.eof DO LS.Char(b, CHR(c)); c := LoutIO.Get(f) END;
    IF LoutIO.Close(f) THEN END
  END
END Text;

PROCEDURE Run;
  VAR t, res, x: N.Node; i, a, b, p2, l2: INTEGER; p: LoutDiag.Pos;
    ta, tb: LS.Buffer; linesOk: BOOLEAN; f: LoutIO.File;
BEGIN
  LoutDiag.Init; S.Init; Lex.Init; F.Init;
  a := F.DefineFile("in.lt", "", LoutDiag.none, F.sourceFile, F.sourcePath);
  C.Parse(1);
  Col.Init(C.useTexture); Predef.Init; E.Init; O.Init;
  a := F.DefineFile("a", F.dataSuffix, LoutDiag.none, F.databaseFile,
    F.databasePath);
  b := F.DefineFile("b", F.dataSuffix, LoutDiag.none, F.databaseFile,
    F.databasePath);
  db := a; count := 0;
  H.TransferComponent := Component; H.TransferEnd := Component;
  H.TransferInit := Ignore;
  S.PushScope(S.startSym, FALSE, FALSE);
  Lex.Push(F.FirstFile(F.sourceFile), 0, F.sourceFile, 1, FALSE);
  P.InitParser(C.crossDbName^);
  t := T.NewToken(N.begin, LoutDiag.none, 0, 0, N.beginPrec, S.startSym);
  res := H.parse(t, S.startSym, TRUE, TRUE);
  H.TransferEnd(res);  (* as main does *)
  O.CloseFiles;
  Report(count = 11, "every component written");
  Text("a.ld", ta);
  Out.String(ta.s^);

  O.Init; db := b; linesOk := TRUE;
  FOR i := 0 TO count - 1 DO
    x := O.ReadFromFile(a, pos[i], lnum[i]);
    N.GetPos(x, p);
    IF p.line # lnum[i] THEN
      linesOk := FALSE;
      Out.String("  component "); Out.Int(i, 0); Out.String(" is on line ");
      Out.Int(p.line, 0); Out.String(", not "); Out.Int(lnum[i], 0); Out.Ln
    END;
    O.AppendToFile(x, b, p2, l2);
    IF (p2 # pos[i]) OR (l2 # lnum[i]) THEN
      linesOk := FALSE;
      Out.String("  component "); Out.Int(i, 0);
      Out.String(" written somewhere else"); Out.Ln
    END
  END;
  (* a is still marked as written, which in a new run it would not
     be, so CloseFiles will rename a.ldx again: an empty one will do *)
  f := LoutIO.Open("a.ldx", "w"); IF LoutIO.Close(f) THEN END;
  O.CloseFiles;
  Report(linesOk, "each read back from where it was written");
  Text("b.ld", tb);
  Report(LS.Equal(ta.s^, tb.s^), "written again the same");
  Report(F.LineCount(a) = F.LineCount(b), "line counts the same")
END Run;

BEGIN
  failures := 0;
  Source; Run;
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END LoutObjectIOTest.
