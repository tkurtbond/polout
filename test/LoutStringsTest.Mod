MODULE LoutStringsTest;
(* Tests of LoutStrings, with what printf and z39.c give for each. *)

IMPORT Out, S := LoutStrings;

VAR failures: INTEGER;

PROCEDURE Report(ok: BOOLEAN; name: ARRAY OF CHAR);
BEGIN
  IF ok THEN Out.String("ok   - ") ELSE Out.String("FAIL - "); INC(failures) END;
  Out.String(name); Out.Ln
END Report;

PROCEDURE Is(VAR b: S.Buffer; want, name: ARRAY OF CHAR);
BEGIN
  Report(S.Equal(b.s^, want) & (b.len = S.Length(want)), name);
  IF ~S.Equal(b.s^, want) THEN
    Out.String("  got: "); Out.String(b.s^); Out.Ln
  END
END Is;

PROCEDURE Predicates;
  VAR small: ARRAY 3 OF CHAR;
BEGIN
  Report(S.Length("") = 0, "Length of empty");
  Report(S.Length("abc") = 3, "Length");
  small := "ab";
  Report(S.Equal(small, "ab") & ~S.Equal(small, "abc") & ~S.Equal(small, "a"),
    "Equal ignores the array's size");
  Report(S.BeginsWith("@Include", "@Inc") & S.BeginsWith("x", "")
    & ~S.BeginsWith("@In", "@Inc"), "BeginsWith");
  Report(S.BeginsWithWord("@Include x", "@Include")
    & S.BeginsWithWord("@Include9", "@Include")
    & ~S.BeginsWithWord("@IncludeX", "@Include")
    & ~S.BeginsWithWord("@Includez", "@Include"), "BeginsWithWord");
  Report(S.EndsWith("file.lt", ".lt") & S.EndsWith(".lt", ".lt")
    & ~S.EndsWith("lt", ".lt") & S.EndsWith("x", ""), "EndsWith");
  Report(S.Contains("abcabd", "abd") & S.Contains("a", "")
    & ~S.Contains("abcab", "abd") & ~S.Contains("", "a"), "Contains")
END Predicates;

PROCEDURE Buffers;
  VAR b: S.Buffer; i: INTEGER; r: S.String; w: ARRAY 6 OF CHAR;
BEGIN
  S.Clear(b); Is(b, "", "Clear");
  S.Append(b, "abc"); S.Char(b, "d"); Is(b, "abcd", "Append and Char");
  FOR i := 1 TO 100 DO S.Append(b, "0123456789") END;
  Report((b.len = 1004) & (b.s[1003] = "9") & (b.s[1004] = 0X), "grows");
  S.Truncate(b, 2); Is(b, "ab", "Truncate");
  r := S.Result(b); S.Char(b, "c");
  Report(S.Equal(r^, "ab") & (LEN(r^) = 3), "Result is a copy");
  S.Clear(b); S.Int(b, 0); S.Char(b, " "); S.Int(b, 42); S.Char(b, " ");
  S.Int(b, -7); S.Char(b, " "); S.Int(b, MIN(LONGINT));
  Is(b, "0 42 -7 -9223372036854775808", "Int");
  S.Clear(b); S.FiveInt(b, 0); S.Char(b, " "); S.FiveInt(b, 123);
  S.Char(b, " "); S.FiveInt(b, -12); S.Char(b, " "); S.FiveInt(b, 1234567);
  Is(b, "00000 00123 -00012 1234567", "FiveInt");
  S.Clear(b); S.QuotedWord(b, 'a"b\c'); Is(b, '"a\"b\\c"', "QuotedWord");
  S.Clear(b); S.QuotedWord(b, ""); Is(b, '""', "QuotedWord, empty");
  w[0] := 09X; w[1] := "~"; w[2] := 7FX; w[3] := 0E9X; w[4] := 0FFX; w[5] := 0X;
  S.Clear(b); S.QuotedWord(b, w);
  Is(b, '"\011~\177\351\377"', "QuotedWord, octal");
  S.Clear(b);
  FOR i := 1 TO 600 DO S.QuotedWord(b, "\") END;
  Report(b.len = 600 * 4, "QuotedWord past 512 bytes")
END Buffers;

(* v as %.<d>f is want, as glibc's printf writes the double v *)
PROCEDURE Real(v: LONGREAL; d: INTEGER; want: ARRAY OF CHAR);
  VAR b: S.Buffer; name: S.Buffer;
BEGIN
  S.Clear(b); S.Fixed(b, v, d);
  S.Clear(name); S.Append(name, "Fixed: "); S.Append(name, want);
  Report(S.Equal(b.s^, want), name.s^);
  IF ~S.Equal(b.s^, want) THEN Out.String("  got: "); Out.String(b.s^); Out.Ln END
END Real;

PROCEDURE Reals;
BEGIN
  Real(0, 2, "0.00"); Real(-0.0, 2, "-0.00");
  Real(0.005D0, 2, "0.01"); Real(0.005, 2, "0.00"); Real(0.015, 2, "0.01");
  Real(2.5, 0, "2"); Real(3.5, 0, "4"); Real(-1.25, 1, "-1.2");
  Real(123456.789, 3, "123456.789");
  Real(1.0D20, 2, "100000000000000000000.00");
  Real(1.0E20, 2, "100000002004087734272.00");
  Real(0.0001, 2, "0.00"); Real(-0.0001, 2, "-0.00");
  Real(9.999, 2, "10.00"); Real(0.5, 4, "0.5000")
END Reals;

BEGIN
  failures := 0;
  Predicates; Buffers; Reals;
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END LoutStringsTest.
