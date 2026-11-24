MODULE LoutSymbolsTest;
(* Tests of LoutSymbols: inserting and searching symbols through the
   scope stack, FullSymName, and the uses relation. *)

IMPORT Out, LoutDiag, LS := LoutStrings, K := LoutKeywords,
  N := LoutNodes, S := LoutSymbols;

VAR failures: INTEGER;

PROCEDURE Report(ok: BOOLEAN; name: ARRAY OF CHAR);
BEGIN
  IF ok THEN Out.String("ok   - ") ELSE Out.String("FAIL - "); INC(failures) END;
  Out.String(name); Out.Ln
END Report;

(* A symbol named str, enclosed by encl *)
PROCEDURE Def(str: ARRAY OF CHAR; encl: N.Symbol): N.Symbol;
BEGIN
  RETURN S.InsertSym(str, N.local, LoutDiag.none, N.defaultPrec, FALSE,
    FALSE, 0, encl, NIL)
END Def;

PROCEDURE Find(str: ARRAY OF CHAR): N.Symbol;
BEGIN RETURN S.SearchSym(str, 0, LS.Length(str))
END Find;

PROCEDURE Scopes;
  VAR a, b, x, ax: N.Symbol;
BEGIN
  a := Def("@A", S.startSym); b := Def("@B", S.startSym);
  x := Def("@X", a); ax := Def("@A", a);
  S.PushScope(S.startSym, FALSE, FALSE);
  Report(Find("@A") = a, "a symbol of the start scope is found");
  Report(Find("@Nope") = NIL, "an unknown name is not found");
  Report(Find("@X") = NIL, "a local of @A is not found outside it");
  Report(S.SearchSym("x@By", 1, 2) = b, "a name within a string is found");
  S.PushScope(a, FALSE, FALSE);
  Report(Find("@X") = x, "a local of @A is found inside it");
  Report(Find("@A") = ax, "an inner symbol hides an outer one");
  Report(Find("@B") = b, "an outer symbol is found from inside");
  S.PopScope;
  Report(Find("@A") = a, "popping the scope shows the outer symbol");
  S.PopScope
END Scopes;

(* FullSymName: the C gave only the innermost 20 names *)
PROCEDURE FullNames;
  VAR s: N.Symbol; i: INTEGER; name: ARRAY 4 OF CHAR; want: LS.Buffer;
    got: LS.String;
BEGIN
  s := S.startSym; LS.Clear(want);
  FOR i := 0 TO 24 DO
    name[0] := "s"; name[1] := CHR(ORD("a") + i); name[2] := 0X;
    s := Def(name, s);
    IF i > 0 THEN LS.Append(want, ".") END;
    LS.Append(want, name)
  END;
  got := S.FullSymName(s, ".");
  Report(got^ = want.s^, "FullSymName of 25 levels gives every name");
  got := S.FullSymName(Def("@T", S.startSym), ".");
  Report(got^ = "@T", "FullSymName of a symbol of the start scope")
END FullNames;

PROCEDURE Uses;
  VAR a, b, c: N.Symbol;
BEGIN
  a := Def("@UA", S.startSym); b := Def("@UB", S.startSym);
  c := Def("@UC", S.startSym);
  S.InsertUses(a, b); S.InsertUses(b, c);
  S.FlattenUses;
  Report(S.SearchUses(a, b), "a symbol uses what it invokes");
  Report(S.SearchUses(a, c), "uses is transitive");
  Report(~S.SearchUses(c, a), "uses is not symmetric")
END Uses;

BEGIN
  failures := 0;
  LoutDiag.Init; S.Init;
  S.startSym := S.InsertSym(K.start, N.local, LoutDiag.none, N.noPrec, TRUE,
    FALSE, 0, NIL, NIL);
  Scopes; FullNames; Uses;
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END LoutSymbolsTest.
