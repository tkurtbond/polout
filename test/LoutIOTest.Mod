MODULE LoutIOTest;
(* Tests of LoutIO and LoutLibc. It writes io.tmp in the directory it
   runs in (build/test), reads it back, renames it to io2.tmp and
   removes that. *)

IMPORT Out, IO := LoutIO, LoutLibc;

CONST Name = "io.tmp"; Name2 = "io2.tmp";

VAR failures: INTEGER;

PROCEDURE Report(ok: BOOLEAN; name: ARRAY OF CHAR);
BEGIN
  IF ok THEN Out.String("ok   - ") ELSE Out.String("FAIL - "); INC(failures) END;
  Out.String(name); Out.Ln
END Report;

PROCEDURE Files;
  VAR f: IO.File; buf: ARRAY 16 OF CHAR; i, n, t: LONGINT; c: INTEGER;
    ok: BOOLEAN;
BEGIN
  f := IO.Open(Name, "w");
  Report(f # NIL, "Open for writing");
  IO.String(f, "hello"); IO.Ln(f); IO.Char(f, 0X); IO.Char(f, 0FFX);
  buf := "0123456789"; IO.Bytes(f, buf, 2, 3);
  Report(IO.Tell(f) = 11, "Tell while writing");
  Report(IO.Close(f), "Close");
  f := IO.Open(Name, "r");
  c := IO.Get(f);
  Report(c = ORD("h"), "Get");
  IO.Unget(f, c);
  Report(IO.Get(f) = ORD("h"), "Unget");
  n := IO.Read(f, buf, 0, 5);
  Report((n = 5) & (buf[0] = "e") & (buf[3] = "o") & (buf[4] = 0AX), "Read");
  Report((IO.Get(f) = 0) & (IO.Get(f) = 255), "Get of 0X and 0FFX");
  Report(IO.Tell(f) = 8, "Tell while reading");
  n := IO.Read(f, buf, 10, 6);
  Report((n = 3) & (buf[10] = "2") & (buf[12] = "4"), "Read at the end");
  Report(IO.Get(f) = IO.eof, "eof");
  Report(IO.Seek(f, 1, IO.fromStart) & (IO.Get(f) = ORD("e")), "Seek from start");
  Report(IO.Seek(f, -2, IO.fromEnd) & (IO.Get(f) = ORD("3")), "Seek from end");
  Report(IO.Seek(f, -3, IO.fromHere) & (IO.Get(f) = 0FFH), "Seek from here");
  Report(~IO.Error(f), "no error");
  ok := IO.Close(f);
  Report(IO.Open("no such file", "r") = NIL, "Open of a missing file");
  Report(LoutLibc.ModTime(Name, t) & (t > 1700000000), "ModTime");
  Report(~LoutLibc.ModTime("no such file", t), "ModTime of a missing file");
  Report(LoutLibc.Rename(Name, Name2) & ~LoutLibc.ModTime(Name, t), "Rename");
  Report(LoutLibc.Remove(Name2) & ~LoutLibc.Remove(Name2), "Remove");
  Report((IO.stdin # NIL) & (IO.stdout # NIL) & (IO.stderr # NIL), "standard files")
END Files;

PROCEDURE Line(VAR s: ARRAY OF CHAR; a, b, c: ARRAY OF CHAR);
  VAR i, j: INTEGER;
  PROCEDURE Add(x: ARRAY OF CHAR);
    VAR k: INTEGER;
  BEGIN k := 0; WHILE x[k] # 0X DO s[j] := x[k]; INC(j); INC(k) END
  END Add;
BEGIN
  j := 0; Add(a); s[j] := 09X; INC(j); Add(b); s[j] := 09X; INC(j); Add(c);
  s[j] := 0X; i := 0
END Line;

(* In the C locale, which make runs everything in *)
PROCEDURE Collation;
  VAR a, b: ARRAY 64 OF CHAR;
BEGIN
  Report(LoutLibc.SetCollate(), "SetCollate");
  Report((LoutLibc.Collate("a", "b") < 0) & (LoutLibc.Collate("b", "a") > 0)
    & (LoutLibc.Collate("a", "a") = 0), "Collate");
  Line(a, "x", "b", "1"); Line(b, "x", "c", "0");
  Report(LoutLibc.CollateLines(a, b) < 0, "CollateLines, second field");
  Line(a, "x", "b", "1"); Line(b, "x", "b", "0");
  Report(LoutLibc.CollateLines(a, b) > 0, "CollateLines, third field");
  (* an empty field ends sscanf's scan: the third fields are then not
     compared, but the whole lines are *)
  Line(a, "x", "", "a"); Line(b, "x", "", "b");
  Report(LoutLibc.CollateLines(a, b) < 0, "CollateLines, empty field");
  Line(a, "x", "y", "z"); Line(b, "x", "y", "z");
  Report(LoutLibc.CollateLines(a, b) = 0, "CollateLines, equal")
END Collation;

BEGIN
  failures := 0;
  Files; Collation;
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END LoutIOTest.
