MODULE LoutGapsTest;
(* Tests of LoutGaps: reading widths and gaps from words, and the
   separations MinGap, ExtraGap and ActualGap give. The expected
   lengths are the C's float arithmetic, checked with a C program;
   the warnings go to standard error, compared with
   LoutGapsTest.errors. *)

IMPORT Out, D := LoutDiag, LS := LoutStrings, LoutHooks, N := LoutNodes,
  L := LoutList, G := LoutGaps;

VAR
  failures: INTEGER;
  style: N.Style;
  line: INTEGER;  (* each word is on a line of its own *)

PROCEDURE Report(ok: BOOLEAN; name: ARRAY OF CHAR);
BEGIN
  IF ok THEN Out.String("ok   - ") ELSE Out.String("FAIL - "); INC(failures) END;
  Out.String(name); Out.Ln
END Report;

PROCEDURE Name(VAR b: LS.Buffer; f: INTEGER);
BEGIN LS.Append(b, "gaps.lt")
END Name;

PROCEDURE Source(VAR b: LS.Buffer; f: INTEGER);
BEGIN LS.Append(b, ' file "'); Name(b, f); LS.Char(b, 22X)
END Source;

PROCEDURE FontSize(fnum: INTEGER; x: N.Node): INTEGER;
BEGIN RETURN 200 + fnum
END FontSize;

PROCEDURE Word(s: ARRAY OF CHAR): N.Word;
  VAR p: D.Pos;
BEGIN
  INC(line); D.SetPos(p, 1, line, 1);
  RETURN L.MakeWord(N.word, s, p)
END Word;

PROCEDURE Width(s: ARRAY OF CHAR; want: INTEGER; name: ARRAY OF CHAR);
  VAR w: INTEGER;
BEGIN
  w := G.GetWidth(Word(s), style);
  IF w # want THEN Out.String("# got "); Out.Int(w, 0); Out.Ln END;
  Report(w = want, name)
END Width;

PROCEDURE Gap(s: ARRAY OF CHAR; width, units, mode, inc: INTEGER;
              nobreak: BOOLEAN; name: ARRAY OF CHAR);
  VAR g: N.Gap; i: INTEGER; ok: BOOLEAN;
BEGIN
  G.GetGap(Word(s), style, g, i);
  ok := (g.width = width) & (g.units = units) & (g.mode = mode)
    & (i = inc) & (g.nobreak = nobreak);
  IF ~ok THEN
    Out.String("# got "); Out.Int(g.width, 0); Out.Char(" ");
    Out.Int(g.units, 0); Out.Char(" "); Out.Int(g.mode, 0); Out.Char(" ");
    Out.Int(i, 0); Out.Ln
  END;
  Report(ok, name)
END Gap;

PROCEDURE Widths;
  VAR x: N.Node; p: D.Pos; o: N.Item;
BEGIN
  Width("2.5c", 1417, "centimetres, truncated");
  Width("0.3c", 170, "a fraction of a centimetre");
  Width("1i", 1440, "inches");
  Width("1.1p", 22, "points");
  Width("1.5m", 180, "ems");
  Width("2f", 400, "font sizes");
  Width("2s", 200, "space widths");
  Width("0.5v", 120, "vspaces");
  Width("2y", 14, "y units");
  Width("3z", 27, "z units");
  Width("-2c", 1134, "a sign is warned of and ignored");
  Width("", 2835, "an empty width is 5c");
  Width("+", 2835, "a sign alone is 5c");
  Width("c", 2835, "no number is 5c");
  Width("+x2", 2835, "no number after a sign is 5c");
  Width("2", 2835, "no unit is 5c");
  Width("2cc", 2835, "more after the unit is 5c");
  Width("2w", 2835, "w is not a width's unit");
  Width("2r", 2835, "r is not a width's unit");
  Width("2q", 2835, "an unknown unit is 5c");
  Width("99999999999c", MAX(INTEGER), "too large saturates");
  x := L.New(N.acat); o := x(N.Item);
  INC(line); D.SetPos(p, 1, line, 1); o.pos := p;
  Report(G.GetWidth(x, style) = 2835, "not a word is 5c")
END Widths;

PROCEDURE Gaps;
  VAR x: N.Node; p: D.Pos; o: N.Item; g: N.Gap; i: INTEGER;
BEGIN
  Gap("", 0, N.fixedUnit, N.edgeMode, N.gapAbs, FALSE, "empty is 0ie");
  Gap("1c", 567, N.fixedUnit, N.edgeMode, N.gapAbs, FALSE, "a width alone");
  Gap("+0.5vx", 120, N.fixedUnit, N.markMode, N.gapInc, FALSE,
    "an increment, mark mode");
  Gap("-2sh", 200, N.fixedUnit, N.hyphMode, N.gapDec, FALSE,
    "a decrement, hyphenation mode");
  Gap("1wo", 4096, N.nextUnit, N.overMode, N.gapAbs, FALSE, "w, overstrike");
  Gap("0.5bk", 2048, N.frameUnit, N.kernMode, N.gapAbs, FALSE, "b, kerning");
  Gap("0.3rt", 1228, N.availUnit, N.tabMode, N.gapAbs, FALSE, "r, tabulation");
  Gap("2r", 4096, N.availUnit, N.edgeMode, N.gapAbs, FALSE, "over 1r is 1r");
  Gap("1fe", 200, N.fixedUnit, N.edgeMode, N.gapAbs, FALSE, "font sizes, edge");
  Gap("30d", 3840, N.degUnit, N.edgeMode, N.gapAbs, FALSE, "degrees");
  Gap("-30d", -3840, N.degUnit, N.edgeMode, N.gapAbs, FALSE,
    "negative degrees are absolute");
  Gap("540d", 23040, N.degUnit, N.edgeMode, N.gapAbs, FALSE, "540 is 180");
  Gap("-540d", -23040, N.degUnit, N.edgeMode, N.gapAbs, FALSE, "-540 is -180");
  Gap("1000000000d", -10240, N.degUnit, N.edgeMode, N.gapAbs, FALSE,
    "a large angle is reduced exactly");
  Gap("999999999999999999999999999999999999999999999d", 0, N.degUnit,
    N.edgeMode, N.gapAbs, FALSE, "an infinite angle is 0");
  Gap("1cu", 567, N.fixedUnit, N.edgeMode, N.gapAbs, TRUE, "unbreakable");
  Gap("1cxu", 567, N.fixedUnit, N.markMode, N.gapAbs, TRUE,
    "unbreakable after a mode");
  Gap("1chu", 567, N.fixedUnit, N.hyphMode, N.gapAbs, FALSE,
    "hyphenation is not unbreakable");
  Gap("1cq", 567, N.fixedUnit, N.edgeMode, N.gapAbs, FALSE,
    "an unknown mode keeps the width");
  Gap("1cxz", 567, N.fixedUnit, N.markMode, N.gapAbs, FALSE,
    "more after the gap is warned of");
  Gap("x", 0, N.fixedUnit, N.edgeMode, N.gapAbs, FALSE, "no width is 0ie");
  Gap("+2", 0, N.fixedUnit, N.edgeMode, N.gapInc, FALSE, "no unit is 0ie");
  x := L.New(N.acat); o := x(N.Item);
  INC(line); D.SetPos(p, 1, line, 1); o.pos := p;
  G.GetGap(x, style, g, i);
  Report((g.width = 0) & (g.mode = N.edgeMode), "not a word is 0ie")
END Gaps;

PROCEDURE Separations;
  VAR g: N.Gap;
BEGIN
  N.SetGap(g, FALSE, FALSE, TRUE, N.fixedUnit, N.edgeMode, 100);
  Report(G.MinGap(10, 20, 30, g) = 130, "MinGap, edge");
  Report(G.ExtraGap(10, 20, g, G.fwd) = 0, "ExtraGap, edge");
  Report(G.ActualGap(10, 20, 30, g, 1000, 0) = 130, "ActualGap, edge");
  g.width := N.maxFullLength;
  Report(G.MinGap(10, 20, 30, g) = N.maxFullLength, "MinGap is at most the most");
  Report(G.ActualGap(10, 20, 30, g, 1000, 0) = N.maxFullLength,
    "ActualGap is at most the most");

  N.SetGap(g, FALSE, FALSE, TRUE, N.fixedUnit, N.markMode, 100);
  LoutHooks.fractionalSpacing := TRUE;
  Report(G.MinGap(10, 20, 0, g) = 100, "MinGap, mark, the gap");
  Report(G.MinGap(50, 60, 0, g) = 120, "MinGap, mark, fractional");
  Report(G.ExtraGap(10, 20, g, G.fwd) = 60, "ExtraGap, mark, fractional");
  Report(G.ActualGap(50, 60, 0, g, 1000, 0) = 120, "ActualGap, mark, fractional");
  LoutHooks.fractionalSpacing := FALSE;
  Report(G.MinGap(50, 60, 0, g) = 110, "MinGap, mark, whole");
  Report(G.ExtraGap(10, 20, g, G.fwd) = 70, "ExtraGap, mark, whole");
  LoutHooks.fractionalSpacing := TRUE;

  N.SetGap(g, FALSE, FALSE, TRUE, N.fixedUnit, N.overMode, 100);
  Report(G.MinGap(10, 20, 0, g) = 100, "MinGap, overstrike");
  Report(G.ExtraGap(10, 20, g, G.fwd) = N.maxFullLength, "ExtraGap, overstrike");

  N.SetGap(g, FALSE, FALSE, TRUE, N.fixedUnit, N.kernMode, 100);
  Report(G.MinGap(150, 20, 0, g) = 150, "MinGap, kerning");
  Report(G.ExtraGap(150, 20, g, G.fwd) = 0, "ExtraGap, kerning, forward");
  Report(G.ExtraGap(150, 20, g, G.back) = 130, "ExtraGap, kerning, back");

  N.SetGap(g, FALSE, FALSE, TRUE, N.fixedUnit, N.tabMode, 500);
  Report(G.MinGap(10, 20, 0, g) = 30, "MinGap, tabulation");
  Report(G.ActualGap(10, 20, 30, g, 1000, 100) = 420, "ActualGap, tabulation");
  Report(G.ActualGap(10, 20, 30, g, 1000, 600) = 30,
    "ActualGap, tabulation past the tab");

  N.SetGap(g, FALSE, FALSE, TRUE, N.nextUnit, N.edgeMode, 2048);
  Report(G.MinGap(10, 20, 30, g) = 55, "MinGap, w");
  Report(G.MinGap(0, -1, -2, g) = -2, "MinGap, w, truncating as C does");
  Report(G.ActualGap(10, 20, 30, g, 1000, 0) = 55, "ActualGap, w");

  N.SetGap(g, FALSE, FALSE, TRUE, N.frameUnit, N.edgeMode, 2048);
  Report(G.MinGap(10, 20, 30, g) = 30, "MinGap, b");
  Report(G.ActualGap(10, 20, 30, g, 1000, 0) = 530, "ActualGap, b");
  g.width := N.fr + 1;
  Report(G.ActualGap(10, 20, 30, g, 1000, 0) = N.maxFullLength,
    "ActualGap, over 1b");

  N.SetGap(g, FALSE, FALSE, TRUE, N.availUnit, N.edgeMode, 2048);
  Report(G.ActualGap(10, 20, 30, g, 1000, 0) = 505, "ActualGap, r");
  Report(G.ActualGap(10, 20, 30, g, 40, 0) = 30, "ActualGap, r, no room")
END Separations;

PROCEDURE Length(len: INTEGER; want: ARRAY OF CHAR);
  VAR b: LS.Buffer; s: LS.String;
BEGIN
  LS.Clear(b); G.EchoLength(b, len); s := LS.Result(b);
  IF s^ # want THEN Out.String("# got "); Out.String(s^); Out.Ln END;
  Report(s^ = want, want)
END Length;

PROCEDURE Lengths;
BEGIN
  Length(567, "1.000c"); Length(1417, "2.499c"); Length(0, "0.000c");
  Length(-284, "-0.501c"); Length(N.maxFullLength, "INF")
END Lengths;

BEGIN
  failures := 0; line := 0;
  D.FileName := Name; D.FileSource := Source;
  LoutHooks.FontSize := FontSize;
  N.SetGap(style.spaceGap, FALSE, FALSE, TRUE, N.fixedUnit, N.edgeMode, 100);
  N.SetGap(style.lineGap, FALSE, FALSE, TRUE, N.fixedUnit, N.edgeMode, 240);
  style.yunit := 7; style.zunit := 9; style.font := 0;
  Widths; Gaps; Separations; Lengths;
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END LoutGapsTest.
