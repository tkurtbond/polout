MODULE LoutStyle;
(* LoutStyle: the changes @Space, @Break, @YUnit and @ZUnit make to a
   style, from their left parameters: words that name options (lower
   case letters first) or gaps, alone or in a paragraph.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z11.c
   (SpaceChange, BreakChange, YUnitChange, ZUnitChange; EchoStyle is
   for the C's debugging output only, and is left out), with z08.c's
   GetScaleFactor, which BreakChange uses before manifest does:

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

IMPORT LoutDiag, LoutLibc, K := LoutKeywords, N := LoutNodes,
  L := LoutList, G := LoutGaps;

CONST
  broken = 105;  (* halt: as LoutList's *)

TYPE
  Node = N.Node;

PROCEDURE Max(a, b: INTEGER): INTEGER;
BEGIN IF a > b THEN RETURN a ELSE RETURN b END
END Max;

(* The text of word x *)
PROCEDURE Text(x: Node): N.Word;
BEGIN RETURN x(N.Word)
END Text;

(* beginsbreakstyle: an option, not a gap *)
PROCEDURE IsOption(c: CHAR): BOOLEAN;
BEGIN RETURN (c >= "a") & (c <= "z")
END IsOption;

(* A length changed by a gap's width w and its increment inc *)
PROCEDURE Changed(old, w, inc: INTEGER): INTEGER;
  VAR res: INTEGER;
BEGIN
  IF inc = N.gapAbs THEN res := w
  ELSIF inc = N.gapInc THEN res := old + w
  ELSE res := Max(old - w, 0)
  END;
  RETURN res
END Changed;

(* GetScaleFactor(x): the scale factor in word x, 1.0 if there is none
   or it is out of 0.01..100 *)
PROCEDURE GetScaleFactor*(x: Node): REAL;
  VAR w: N.Word; f: REAL; p: LoutDiag.Pos;
BEGIN
  N.GetPos(x, p);
  IF ~N.IsWord(x.kind) THEN
    LoutDiag.Error(8, 3, "replacing invalid scale factor by 1.0",
      LoutDiag.warn, p);
    f := 1.0
  ELSE
    w := x(N.Word);
    IF ~LoutLibc.ScanReal(w.text^, 0, f) THEN
      LoutDiag.Begin(8, 4, "replacing invalid scale factor %s by 1.0",
        LoutDiag.warn, p);
      LoutDiag.S(w.text^); LoutDiag.End;
      f := 1.0
    ELSIF LONG(f) < 0.01D0 THEN  (* the C compares in double *)
      LoutDiag.Begin(8, 5, "replacing undersized scale factor %s by 1.0",
        LoutDiag.warn, p);
      LoutDiag.S(w.text^); LoutDiag.End;
      f := 1.0
    ELSIF f > 100 THEN
      LoutDiag.Begin(8, 6, "replacing oversized scale factor %s by 1.0",
        LoutDiag.warn, p);
      LoutDiag.S(w.text^); LoutDiag.End;
      f := 1.0
    END
  END;
  RETURN f
END GetScaleFactor;

(* changespace: one word of @Space's left parameter *)
PROCEDURE ChangeSpace(VAR style: N.Style; x: Node);
  VAR w: N.Word; g: N.Gap; inc: INTEGER;
    p: LoutDiag.Pos;
BEGIN
  ASSERT(N.IsWord(x.kind), broken);
  w := Text(x); N.GetPos(x, p);
  IF IsOption(w.text[0]) THEN
    IF w.text^ = "lout" THEN style.spaceStyle := N.spaceLout
    ELSIF w.text^ = "compress" THEN style.spaceStyle := N.spaceCompress
    ELSIF w.text^ = "separate" THEN style.spaceStyle := N.spaceSeparate
    ELSIF w.text^ = "troff" THEN style.spaceStyle := N.spaceTroff
    ELSIF w.text^ = "tex" THEN style.spaceStyle := N.spaceTex
    ELSE
      LoutDiag.Begin(11, 1, "unknown option to %s symbol (%s)",
        LoutDiag.warn, p);
      LoutDiag.S(K.space); LoutDiag.S(w.text^); LoutDiag.End
    END
  ELSE
    G.GetGap(x, style, g, inc);
    IF (inc # N.gapAbs) & (g.units # style.spaceGap.units) THEN
      LoutDiag.Begin(11, 2, "spacing %s is not compatible with current spacing",
        LoutDiag.warn, p);
      LoutDiag.S(w.text^); LoutDiag.End
    ELSE
      style.spaceGap.units := g.units; style.spaceGap.mode := g.mode;
      style.spaceGap.width := Changed(style.spaceGap.width, g.width, inc)
    END
  END
END ChangeSpace;

(* A word of a paragraph that is not empty *)
PROCEDURE Full(y: Node): BOOLEAN;
  VAR w: N.Word;
BEGIN w := Text(y); RETURN w.text[0] # 0X
END Full;

(* SpaceChange(style, x): style changed by @Space's left parameter x *)
PROCEDURE SpaceChange*(VAR style: N.Style; x: Node);
  VAR link, y: Node; p: LoutDiag.Pos;
BEGIN
  CASE x.kind OF
  | N.nullClos:
  | N.word, N.qword: IF Full(x) THEN ChangeSpace(style, x) END
  | N.acat:
    link := L.Down(x);
    WHILE link # x DO
      y := L.Child(link);
      IF (y.kind = N.gapObj) OR (y.kind = N.nullClos) THEN (* skip *)
      ELSIF N.IsWord(y.kind) THEN
        IF Full(y) THEN ChangeSpace(style, y) END
      ELSE
        N.GetPos(x, p);
        LoutDiag.Begin(11, 3, "invalid left parameter of %s",
          LoutDiag.warn, p);
        LoutDiag.S(K.space); LoutDiag.End
      END;
      link := L.NextDown(link)
    END
  ELSE
    N.GetPos(x, p);
    LoutDiag.Begin(11, 4, "invalid left parameter of %s", LoutDiag.warn, p);
    LoutDiag.S(K.space); LoutDiag.End
  END
END SpaceChange;

(* changebreak: one word of @Break's left parameter, but for setoutdent
   and blanklinescale, which take the word after *)
PROCEDURE ChangeBreak(VAR style: N.Style; x: Node);
  VAR w: N.Word; g: N.Gap; inc: INTEGER; p: LoutDiag.Pos;

  PROCEDURE Fill(fill, display: INTEGER);
  BEGIN style.fillStyle := fill; style.displayStyle := display
  END Fill;

BEGIN
  w := Text(x); N.GetPos(x, p);
  IF IsOption(w.text[0]) THEN
    IF w.text^ = "hyphen" THEN style.hyphStyle := N.hyphOn
    ELSIF w.text^ = "nohyphen" THEN style.hyphStyle := N.hyphOff
    ELSIF w.text^ = "adjust" THEN Fill(N.fillOn, N.displayAdjust)
    ELSIF w.text^ = "outdent" THEN Fill(N.fillOn, N.displayOutdent)
    ELSIF w.text^ = "ragged" THEN Fill(N.fillOn, N.displayLeft)
    ELSIF w.text^ = "cragged" THEN Fill(N.fillOn, N.displayCentre)
    ELSIF w.text^ = "rragged" THEN Fill(N.fillOn, N.displayRight)
    ELSIF w.text^ = "oragged" THEN Fill(N.fillOn, N.displayORagged)
    ELSIF w.text^ = "lines" THEN Fill(N.fillOff, N.displayLeft)
    ELSIF w.text^ = "clines" THEN Fill(N.fillOff, N.displayCentre)
    ELSIF w.text^ = "rlines" THEN Fill(N.fillOff, N.displayRight)
    ELSIF w.text^ = "olines" THEN Fill(N.fillOff, N.displayORagged)
    ELSIF w.text^ = "unbreakablefirst" THEN style.nobreakfirst := TRUE
    ELSIF w.text^ = "breakablefirst" THEN style.nobreakfirst := FALSE
    ELSIF w.text^ = "unbreakablelast" THEN style.nobreaklast := TRUE
    ELSIF w.text^ = "breakablelast" THEN style.nobreaklast := FALSE
    ELSIF w.text^ = "marginkerning" THEN style.marginkerning := TRUE
    ELSIF w.text^ = "nomarginkerning" THEN style.marginkerning := FALSE
    ELSE
      LoutDiag.Begin(11, 5, "found unknown option to %s symbol (%s)",
        LoutDiag.warn, p);
      LoutDiag.S(K.break); LoutDiag.S(w.text^); LoutDiag.End
    END
  ELSE
    G.GetGap(x, style, g, inc);
    IF (inc # N.gapAbs) & (g.units # style.lineGap.units) THEN
      LoutDiag.Begin(11, 6,
        "line spacing %s is not compatible with current spacing",
        LoutDiag.warn, p);
      LoutDiag.S(w.text^); LoutDiag.End
    ELSE
      style.lineGap.units := g.units; style.lineGap.mode := g.mode;
      style.lineGap.width := Changed(style.lineGap.width, g.width, inc)
    END
  END
END ChangeBreak;

(* BreakChange(style, x): style changed by @Break's left parameter x *)
PROCEDURE BreakChange*(VAR style: N.Style; x: Node);
  VAR link, y: Node; w: N.Word; g: N.Gap; inc: INTEGER; p: LoutDiag.Pos;

  (* the word after setoutdent or blanklinescale is missing *)
  PROCEDURE Missing(): BOOLEAN;
  BEGIN RETURN (L.NextDown(link) = x) OR (L.NextDown(L.NextDown(link)) = x)
  END Missing;

BEGIN
  N.GetPos(x, p);
  CASE x.kind OF
  | N.nullClos:
  | N.word, N.qword:
    IF Full(x) THEN
      w := Text(x);
      IF w.text^ = "setoutdent" THEN
        LoutDiag.Begin(11, 11, "width missing after %s in %s",
          LoutDiag.warn, p);
        LoutDiag.S("setoutdent"); LoutDiag.S(K.break); LoutDiag.End
      ELSE ChangeBreak(style, x)
      END
    END
  | N.acat:
    link := L.Down(x);
    WHILE link # x DO
      y := L.Child(link);
      IF (y.kind = N.gapObj) OR (y.kind = N.nullClos) THEN (* skip *)
      ELSIF N.IsWord(y.kind) THEN
        IF Full(y) THEN
          w := Text(y);
          IF w.text^ = "setoutdent" THEN
            IF Missing() THEN
              LoutDiag.Begin(11, 11, "width missing after %s in %s",
                LoutDiag.warn, p);
              LoutDiag.S("setoutdent"); LoutDiag.S(K.break); LoutDiag.End
            ELSE
              link := L.NextDown(L.NextDown(link));
              y := L.Child(link);
              G.GetGap(y, style, g, inc);
              style.outdentLen := Changed(style.outdentLen, g.width, inc)
            END
          ELSIF w.text^ = "blanklinescale" THEN
            IF Missing() THEN
              LoutDiag.Begin(11, 12, "scale factor missing after %s in %s",
                LoutDiag.warn, p);
              LoutDiag.S("blanklinescale"); LoutDiag.S(K.break); LoutDiag.End
            ELSE
              link := L.NextDown(L.NextDown(link));
              y := L.Child(link);
              style.blanklinescale := LoutLibc.FloatInt(GetScaleFactor(y) * N.sf)
            END
          ELSE ChangeBreak(style, y)
          END
        END
      ELSE
        LoutDiag.Begin(11, 7, "invalid left parameter of %s",
          LoutDiag.warn, p);
        LoutDiag.S(K.break); LoutDiag.End
      END;
      link := L.NextDown(link)
    END
  ELSE
    LoutDiag.Begin(11, 8, "invalid left parameter of %s", LoutDiag.warn, p);
    LoutDiag.S(K.break); LoutDiag.End
  END
END BreakChange;

(* YUnitChange and ZUnitChange: a unit changed by a gap, which must be
   of fixed units *)
PROCEDURE UnitChange(VAR unit: INTEGER; VAR style: N.Style; x: Node;
                     num: INTEGER; name: ARRAY OF CHAR);
  VAR g: N.Gap; inc: INTEGER; p: LoutDiag.Pos;
BEGIN
  G.GetGap(x, style, g, inc);
  IF g.units # N.fixedUnit THEN
    N.GetPos(x, p);
    LoutDiag.Begin(11, num, "this unit not allowed with %s symbol",
      LoutDiag.warn, p);
    LoutDiag.S(name); LoutDiag.End
  ELSE unit := Changed(unit, g.width, inc)
  END
END UnitChange;

PROCEDURE YUnitChange*(VAR style: N.Style; x: Node);
  VAR u: INTEGER;
BEGIN
  u := style.yunit; UnitChange(u, style, x, 9, K.yunit); style.yunit := u
END YUnitChange;

PROCEDURE ZUnitChange*(VAR style: N.Style; x: Node);
  VAR u: INTEGER;
BEGIN
  u := style.zunit; UnitChange(u, style, x, 10, K.zunit); style.zunit := u
END ZUnitChange;

END LoutStyle.
