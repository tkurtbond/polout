MODULE LoutDiagTest;
(* Tests of LoutDiag. Its messages go to standard error, which make
   compares with LoutDiagTest.errors; this prints only what it checks
   itself. Fatal errors end the run, so they are tested by the cases. *)

IMPORT Out, D := LoutDiag, LS := LoutStrings;

VAR failures: INTEGER;

PROCEDURE Report(ok: BOOLEAN; name: ARRAY OF CHAR);
BEGIN
  IF ok THEN Out.String("ok   - ") ELSE Out.String("FAIL - "); INC(failures) END;
  Out.String(name); Out.Ln
END Report;

(* as z03's FullFileName and EchoFileSource would say them *)
PROCEDURE Name(VAR b: LS.Buffer; f: INTEGER);
BEGIN
  IF f = 1 THEN LS.Append(b, "doc.lt") ELSE LS.Append(b, "other") END
END Name;

PROCEDURE Source(VAR b: LS.Buffer; f: INTEGER);
BEGIN LS.Append(b, ' file "'); Name(b, f); LS.Char(b, 22X)
END Source;

PROCEDURE Positions;
  VAR p: D.Pos; b: LS.Buffer;
BEGIN
  D.SetPos(p, 1, 12, 3);
  LS.Clear(b); D.FileLine(b, p);
  Report(LS.Equal(b.s^, "12,3"), "FileLine");
  LS.Clear(b); D.FileLine(b, D.none);
  Report(b.len = 0, "FileLine of none");
  D.SetPos(p, 1, 0, 0); LS.Clear(b); D.FileLine(b, p);
  Report(b.len = 0, "FileLine with no line");
  D.SetPos(p, 1, 5000000, 9000); LS.Clear(b); D.FileLine(b, p);
  Report(LS.Equal(b.s^, "5000000,9000"), "FileLine past the C's bit fields");
  D.SetPos(p, 1, 12, 3); LS.Clear(b); D.AltFilePos(b, p);
  Report(LS.Equal(b.s^, "doc.lt:12:3"), "AltFilePos");
  D.SetPos(p, 2, 0, 0); LS.Clear(b); D.AltFilePos(b, p);
  Report(LS.Equal(b.s^, "other"), "AltFilePos with no line");
  LS.Clear(b); D.AltFilePos(b, D.none);
  Report(b.len = 0, "AltFilePos of none")
END Positions;

PROCEDURE Messages;
  VAR p, q: D.Pos; i: INTEGER;
BEGIN
  D.SetPos(p, 1, 12, 3); D.SetPos(q, 2, 7, 1);
  Report(~D.Seen(), "nothing seen");
  D.Error(1, 1, "a plain warning", D.warn, p);
  Report(D.Seen(), "seen");
  D.Begin(1, 2, "%s and %d, %c, %u%%", D.warn, p);
  D.S("word"); D.I(-5); D.C("@"); D.I(-1); D.End;
  D.Begin(1, 3, "[%6s] [%2d] [%o] [%.2f] [%.1f]", D.warn, q);
  D.S("ab"); D.I(7); D.I(8); D.R(2.675); D.R(-0.04); D.End;
  D.Error(1, 4, "no file, no banner change", D.warn, D.none);
  D.Error(1, 5, "back to doc", D.warn, p);
  (* a block that is printed at once *)
  D.EnterErrorBlock(TRUE);
  D.Error(2, 1, "in a printing block", D.warn, p);
  D.LeaveErrorBlock(TRUE);
  (* held, then forgotten *)
  D.EnterErrorBlock(FALSE);
  D.Error(2, 2, "forgotten", D.warn, q);
  D.LeaveErrorBlock(FALSE);
  (* held, then written, after an inner block forgotten *)
  D.EnterErrorBlock(FALSE);
  D.Error(2, 3, "held one", D.warn, q);
  D.EnterErrorBlock(FALSE);
  D.Error(2, 4, "inner, forgotten", D.warn, p);
  D.LeaveErrorBlock(FALSE);
  D.Error(2, 5, "held two", D.warn, p);
  D.LeaveErrorBlock(TRUE);
  (* twenty held, the most there is room for *)
  D.EnterErrorBlock(FALSE);
  FOR i := 1 TO 20 DO D.Begin(2, 6, "held %d", D.warn, p); D.I(i); D.End END;
  D.LeaveErrorBlock(FALSE);
  (* silenced: more than twenty dropped in a block that holds, and
     one in a block that prints, none written and no fatal error *)
  D.Silence;
  D.EnterErrorBlock(FALSE);
  FOR i := 1 TO 30 DO D.Begin(2, 7, "silenced %d", D.warn, p); D.I(i); D.End END;
  D.EnterErrorBlock(TRUE);
  D.Error(2, 8, "silenced, printing block", D.warn, p);
  D.LeaveErrorBlock(TRUE);
  D.LeaveErrorBlock(TRUE);
  D.Unsilence;
  D.Error(2, 9, "after the silence", D.warn, p);
  D.CheckErrorBlocks;
  (* -a *)
  D.altFormat := TRUE;
  D.Error(3, 1, "alternative", D.warn, p);
  D.Error(3, 2, "alternative, no position", D.warn, D.none);
  D.EnterErrorBlock(FALSE);
  D.Error(3, 3, "alternative, held", D.warn, q);
  D.LeaveErrorBlock(TRUE);
  D.altFormat := FALSE;
  Report(TRUE, "messages written")
END Messages;

BEGIN
  failures := 0;
  D.FileName := Name; D.FileSource := Source;
  Positions; Messages;
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END LoutDiagTest.
