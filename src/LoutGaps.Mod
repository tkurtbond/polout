MODULE LoutGaps;
(* LoutGaps: widths and gaps. A width is a word such as 2.5c; a gap is
   a width with an optional increment before it and a mode and
   unbreakability after it, such as +0.5vx or 1su. Here they are read
   from words, and the separation a gap gives between two objects is
   worked out.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z17.c
   (GetWidth, GetGap, MinGap, ExtraGap, ActualGap; EchoGap is for the
   C's debugging output only, and is left out), with z26.c's
   EchoLength (the rest of z26.c is debugging output, but for Image,
   which is LoutNodes.Image):

   THE LOUT DOCUMENT FORMATTING SYSTEM (VERSION 3.41)
   COPYRIGHT (C) 1991, 2023 Jeffrey H. Kingston

   This program is free software; you can redistribute it and/or modify
   it under the terms of the GNU General Public License as published by
   the Free Software Foundation; either Version 3, or (at your option)
   any later version.

   This program is distributed in the hope that it will be useful,
   but WITHOUT ANY WARRANTY; without even the implied warranty of
   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
   GNU General Public License for more details (COPYING). *)

IMPORT LoutDiag, LoutLibc, LoutHooks, LS := LoutStrings, K := LoutKeywords,
  N := LoutNodes;

CONST
  broken = 105;  (* halt: as LoutList's *)

  (* the letters of units, modes and unbreakability (externs.h, CH_) *)
  unitCm = "c"; unitIn = "i"; unitPt = "p"; unitEm = "m"; unitFt = "f";
  unitSp = "s"; unitVs = "v"; unitWd = "w"; unitBd = "b"; unitRl = "r";
  unitDg = "d"; unitYu = "y"; unitZu = "z";
  modeEdge = "e"; modeHyph = "h"; modeMark = "x"; modeOver = "o";
  modeKern = "k"; modeTabl = "t";
  noBreak = "u";
  incGap = "+"; decGap = "-";

  (* ExtraGap's dir *)
  fwd* = 0; back* = 1;

TYPE
  Node = N.Node;

PROCEDURE Min(a, b: INTEGER): INTEGER;
BEGIN IF a < b THEN RETURN a ELSE RETURN b END
END Min;

PROCEDURE Max(a, b: INTEGER): INTEGER;
BEGIN IF a > b THEN RETURN a ELSE RETURN b END
END Max;

(* the C's division of ints, which truncates where DIV floors; b > 0 *)
PROCEDURE Quot(a, b: INTEGER): INTEGER;
BEGIN
  IF (a < 0) # (b < 0) THEN RETURN -((-a) DIV b) ELSE RETURN a DIV b END
END Quot;

(* numericchar: what the C steps over once sscanf has read a number *)
PROCEDURE Numeric(c: CHAR): BOOLEAN;
BEGIN RETURN (c >= "0") & (c <= "9") OR (c = ".")
END Numeric;

(* The length of num units of the letter c that does not depend on the
   kind of gap (all but w, b, r and d); found is FALSE for any other c *)
PROCEDURE Fixed(num: REAL; c: CHAR; x: Node; VAR style: N.Style;
                VAR found: BOOLEAN): INTEGER;
  VAR f: REAL;
BEGIN
  found := TRUE;
  CASE c OF
  | unitCm: f := num * N.cm
  | unitIn: f := num * N.in
  | unitPt: f := num * N.pt
  | unitEm: f := num * N.em
  | unitFt: f := num * LoutHooks.FontSize(style.font, x)
  | unitSp: f := num * style.spaceGap.width
  | unitVs: f := num * style.lineGap.width
  | unitYu: f := num * style.yunit
  | unitZu: f := num * style.zunit
  ELSE found := FALSE; f := 0
  END;
  RETURN LoutLibc.FloatInt(f)
END Fixed;

(* GetWidth(x, style): the width in word x, a number and a unit. The C
   gives 5c for every error, and so does this. *)
PROCEDURE GetWidth*(x: Node; VAR style: N.Style): INTEGER;
  VAR w: N.Word; num: REAL; i, res: INTEGER; c: CHAR; found: BOOLEAN;
    tail: LS.Buffer; p: LoutDiag.Pos;
BEGIN
  N.GetPos(x, p); res := 5 * N.cm;
  IF ~N.IsWord(x.kind) THEN
    LoutDiag.Error(17, 11, "width is not a simple word (replacing with 5c)",
      LoutDiag.warn, p)
  ELSE
    w := x(N.Word); i := 0;
    IF (w.text[0] = "+") OR (w.text[0] = "-") THEN
      LoutDiag.Begin(17, 12, "ignoring initial %c character in width",
        LoutDiag.warn, p);
      LoutDiag.C(w.text[0]); LoutDiag.End;
      i := 1
    END;
    IF w.text[i] = 0X THEN
      LoutDiag.Error(17, 13, "width is empty (replacing with 5c)",
        LoutDiag.warn, p)
    ELSIF ~LoutLibc.ScanReal(w.text^, i, num) THEN
      (* the C gives the word from after the sign *)
      LoutDiag.Begin(17, 14, "width missing from %s (replacing with 5c)",
        LoutDiag.warn, p);
      LS.Clear(tail);
      WHILE w.text[i] # 0X DO LS.Char(tail, w.text[i]); INC(i) END;
      LoutDiag.S(tail.s^); LoutDiag.End
    ELSE
      WHILE Numeric(w.text[i]) DO INC(i) END;
      c := w.text[i];
      IF c = 0X THEN
        LoutDiag.Begin(17, 15, "unit missing from width %s (5c substituted)",
          LoutDiag.warn, p);
        LoutDiag.S(w.text^); LoutDiag.End
      ELSIF w.text[i + 1] # 0X THEN
        LoutDiag.Begin(17, 16,
          "extra character(s) at end of width %s (5c substituted)",
          LoutDiag.warn, p);
        LoutDiag.S(w.text^); LoutDiag.End
      ELSE
        res := Fixed(num, c, x, style, found);
        IF found THEN (* done *)
        ELSIF (c = unitWd) OR (c = unitBd) OR (c = unitRl) OR (c = unitDg)
        THEN
          LoutDiag.Begin(17, 17,
            "'%c' unit not allowed in width (5c substituted)",
            LoutDiag.warn, p);
          LoutDiag.C(c); LoutDiag.End;
          res := 5 * N.cm
        ELSE
          LoutDiag.Begin(17, 18, "unknown unit in width %s (5c substituted)",
            LoutDiag.warn, p);
          LoutDiag.S(w.text^); LoutDiag.End;
          res := 5 * N.cm
        END
      END
    END
  END;
  RETURN res
END GetWidth;

(* An angle in degrees, brought into -180..180 as the C does it, by
   adding or taking 360 until it is there. The C's float arithmetic is
   exact below 2^26, where this does the same. Above, the C rounds, and
   an angle over about 2^32, or an infinite one (a long string of
   digits), never gets there: the C loops for ever. Here such an angle
   is first reduced exactly, in LONGREAL, by 360 times powers of two
   (each difference is exact, by Sterbenz's lemma), and an infinite
   one is 0 (PLAN.md, upstream bug 18). *)
PROCEDURE Degrees(num: REAL): REAL;
  CONST exact = 67108864.0D0;  (* 2^26 *)
  VAR r, y: LONGREAL; neg: BOOLEAN;
BEGIN
  IF (num # num) OR (ABS(num) > MAX(REAL)) THEN num := 0
  ELSIF ABS(num) >= exact THEN
    neg := num < 0; r := ABS(num);
    WHILE r >= exact DO
      y := 360; WHILE y * 2 <= r DO y := y * 2 END;
      r := r - y
    END;
    (* r is a whole multiple of 8 below 2^26, so a REAL holds it *)
    IF neg THEN r := -r END;
    num := SHORT(r)
  END;
  WHILE num > 180.0 DO num := SHORT(num - 360.0D0) END;
  WHILE num < -180.0 DO num := SHORT(num + 360.0D0) END;
  ASSERT((num >= -180.0) & (num <= 180.0), broken);
  RETURN num
END Degrees;

(* GetGap(x, style, gap, inc): the gap in word x, and its increment
   (gapAbs, gapInc or gapDec). An empty word is 0ie; after an error the
   gap is 0ie too, but for one whose width was read before its mode
   was found wrong, which keeps its width, as in the C. *)
PROCEDURE GetGap*(x: Node; VAR style: N.Style; VAR gap: N.Gap;
                  VAR inc: INTEGER);
  VAR w: N.Word; num: REAL; i, width: INTEGER; c: CHAR; found, ok: BOOLEAN;
    p: LoutDiag.Pos;
BEGIN
  N.GetPos(x, p);
  gap.nobreak := FALSE; gap.width := 0; gap.units := N.fixedUnit;
  gap.mode := N.edgeMode; inc := N.gapAbs;
  IF ~N.IsWord(x.kind) THEN
    LoutDiag.Error(17, 1, "gap is not a simple word", LoutDiag.warn, p)
  ELSE
    w := x(N.Word); i := 0;
    IF w.text[0] # 0X THEN
      IF w.text[0] = incGap THEN inc := N.gapInc; i := 1
      ELSIF w.text[0] = decGap THEN inc := N.gapDec; i := 1
      END;
      IF ~LoutLibc.ScanReal(w.text^, i, num) THEN
        LoutDiag.Begin(17, 2, "width missing from %s", LoutDiag.warn, p);
        LoutDiag.S(w.text^); LoutDiag.End;
        LoutDiag.Begin(17, 3, "%s, %s and %s must be enclosed in double quotes",
          LoutDiag.warn, p);
        LoutDiag.S(K.vcatNj); LoutDiag.S(K.hcatNj); LoutDiag.S(K.acatNj);
        LoutDiag.End
      ELSE
        WHILE Numeric(w.text[i]) DO INC(i) END;
        c := w.text[i]; INC(i); ok := TRUE;
        width := Fixed(num, c, x, style, found);
        IF found THEN gap.units := N.fixedUnit
        ELSIF c = unitWd THEN
          width := LoutLibc.FloatInt(num * N.fr); gap.units := N.nextUnit
        ELSIF c = unitBd THEN
          width := LoutLibc.FloatInt(num * N.fr); gap.units := N.frameUnit
        ELSIF c = unitRl THEN
          width := LoutLibc.FloatInt(num * N.fr); gap.units := N.availUnit
        ELSIF c = unitDg THEN
          IF inc = N.gapDec THEN num := -num END;
          inc := N.gapAbs;
          num := Degrees(num);
          width := LoutLibc.FloatInt(num * N.dg); gap.units := N.degUnit
        ELSE
          LoutDiag.Begin(17, 4, "units letter missing from %s",
            LoutDiag.warn, p);
          LoutDiag.S(w.text^); LoutDiag.End;
          ok := FALSE
        END;
        IF ok THEN
          IF (gap.units = N.availUnit) & (width > N.fr) THEN
            LoutDiag.Begin(17, 5, "%.1fr too large (1.0r substituted)",
              LoutDiag.warn, p);
            LoutDiag.R(num); LoutDiag.End;
            width := N.fr
          END;
          gap.width := width;
          c := w.text[i];
          CASE c OF
          | noBreak, 0X: gap.mode := N.edgeMode
          | modeEdge: gap.mode := N.edgeMode; INC(i)
          | modeHyph: gap.mode := N.hyphMode; INC(i)
          | modeMark: gap.mode := N.markMode; INC(i)
          | modeOver: gap.mode := N.overMode; INC(i)
          | modeKern: gap.mode := N.kernMode; INC(i)
          | modeTabl: gap.mode := N.tabMode; INC(i)
          ELSE
            LoutDiag.Begin(17, 7, "unknown gap mode in %s",
              LoutDiag.warn, p);
            LoutDiag.S(w.text^); LoutDiag.End;
            ok := FALSE
          END
        END;
        IF ok THEN
          IF w.text[i] = noBreak THEN
            IF gap.mode = N.hyphMode THEN
              LoutDiag.Begin(17, 9,
                "replacing self-contradictory gap %s by breakable version",
                LoutDiag.warn, p);
              LoutDiag.S(w.text^); LoutDiag.End
            ELSE gap.nobreak := TRUE
            END;
            INC(i)
          END;
          IF w.text[i] # 0X THEN
            LoutDiag.Begin(17, 8, "invalid width or gap %s",
              LoutDiag.warn, p);
            LoutDiag.S(w.text^); LoutDiag.End
          END
        END
      END
    END
  END
END GetGap;

(* MinGap(a, b, c, gap): the least separation of the marks of two
   objects with gap between them, the first with forward length a, the
   second with back length b and forward length c *)
PROCEDURE MinGap*(a, b, c: INTEGER; VAR gap: N.Gap): INTEGER;
  VAR w, res: INTEGER;
BEGIN
  CASE gap.units OF
  | N.fixedUnit: w := gap.width
  | N.frameUnit, N.availUnit: w := 0
  | N.nextUnit: w := Quot(gap.width * (b + c), N.fr)
  ELSE HALT(broken)
  END;
  CASE gap.mode OF
  | N.addHyph, N.hyphMode, N.edgeMode: res := Min(N.maxFullLength, a + w + b)
  | N.markMode:
    IF LoutHooks.fractionalSpacing THEN
      res := Max(w, a + b + LoutLibc.Int(0.1D0 * w))
    ELSE res := Max(w, a + b)
    END
  | N.overMode: res := w
  | N.kernMode: res := Max(Max(a, b), w)
  | N.tabMode: res := a + b
  ELSE HALT(broken)
  END;
  RETURN res
END MinGap;

(* ExtraGap(a, b, gap, dir): how much a (dir = fwd) or b (dir = back)
   could grow without changing MinGap(a, b, c, gap) *)
PROCEDURE ExtraGap*(a, b: INTEGER; VAR gap: N.Gap; dir: INTEGER): INTEGER;
  VAR w, tmp, res: INTEGER;
BEGIN
  IF gap.units = N.fixedUnit THEN w := gap.width ELSE w := 0 END;
  CASE gap.mode OF
  | N.addHyph, N.hyphMode, N.edgeMode, N.tabMode: res := 0
  | N.markMode:
    IF LoutHooks.fractionalSpacing THEN
      res := Max(0, LoutLibc.Int(0.9D0 * w) - a - b)
    ELSE res := Max(0, w - a - b)
    END
  | N.overMode: res := N.maxFullLength
  | N.kernMode:
    tmp := Max(a, Max(b, w));
    IF dir = back THEN res := tmp - b ELSE res := tmp - a END
  ELSE HALT(broken)
  END;
  RETURN res
END ExtraGap;

(* ActualGap(prevf, b, f, gap, frameSize, mk): the separation of the
   marks of an object of forward length prevf and one of size (b, f)
   with gap between them, in a frame of size frameSize in which the
   first lies at mk *)
PROCEDURE ActualGap*(prevf, b, f: INTEGER; VAR gap: N.Gap;
                     frameSize, mk: INTEGER): INTEGER;
  VAR w, w2: INTEGER;
BEGIN
  CASE gap.units OF
  | N.fixedUnit: w := gap.width
  | N.frameUnit:
    IF gap.width > N.fr THEN w := N.maxFullLength
    ELSE w := Quot(gap.width * frameSize, N.fr)
    END
  | N.availUnit:
    w := Max(Quot(gap.width * (frameSize - b - f), N.fr), 0)
  | N.nextUnit: w := Quot(gap.width * (b + f), N.fr)
  ELSE HALT(broken)
  END;
  w2 := 0;
  CASE gap.mode OF
  | N.noMode:
    LoutDiag.Error(17, 10, "cannot continue after previous error(s)",
      LoutDiag.fatal, LoutDiag.none)
  | N.addHyph, N.hyphMode, N.edgeMode: w2 := prevf + w + b
  | N.markMode:
    IF LoutHooks.fractionalSpacing THEN
      w2 := Max(w, prevf + b + LoutLibc.Int(0.1D0 * w))
    ELSE w2 := Max(w, prevf + b)
    END
  | N.overMode: w2 := w
  | N.kernMode: w2 := Max(Max(prevf, b), w)
  | N.tabMode: w2 := Max(w + b - mk, prevf + b)
  ELSE HALT(broken)
  END;
  RETURN Min(N.maxFullLength, w2)
END ActualGap;

(* EchoLength (z26.c): length len as the back end prints a vertical
   length, or INF for the largest *)
PROCEDURE EchoLength*(VAR b: LS.Buffer; len: INTEGER);
BEGIN
  IF len = N.maxFullLength THEN LS.Append(b, "INF")
  ELSE LoutHooks.PrintLength(b, len, N.rowm)
  END
END EchoLength;

END LoutGaps.
