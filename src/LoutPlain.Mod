MODULE LoutPlain;
(* LoutPlain: the plain-text back end (-p, -P), an extension of
   LoutBackEnd.BackEnd. A page is a grid of characters, each
   C.plainCharWidth wide and C.plainCharHeight high; each word is
   written into it where it falls, and the page is printed top line
   first, each line without its trailing spaces, with a form feed
   after each page but the last under -P. Fonts, colours, underlines
   and links mean nothing here, and the back end's flags keep the
   printer from asking for scaling, rotation, mirroring, graphics or
   included graphics, whose procedures halt (105) as the C's assert.

   How it differs from the C, besides bugs fixed (PLAN.md, "Upstream
   bugs"): under -8 (Phase 14.4, decision 31) each cell of the page
   is a character, a word's codes turned back into Unicode through its
   font's mapping, and the page is written in UTF-8; without -8 it is
   bytes, as the C's.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z51.c:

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

IMPORT LoutDiag, LoutIO, LoutLibc, K := LoutKeywords, N := LoutNodes,
  LS := LoutStrings, C := LoutCommand, B := LoutBackEnd, Ch := LoutChars,
  Maps := LoutMaps, Utf8, Text := LoutText, H := LoutHooks;

CONST
  broken = 105;  (* halt: as LoutList's; the C's assert *)
  formFeed = 0CX;

TYPE
  Node = N.Node;

  BackEnd = POINTER TO RECORD (B.BackEndDesc) END;

VAR
  out: LoutIO.File;      (* out_fp *)
  hsize, vsize: INTEGER; (* the page's size in characters *)
  page: POINTER TO ARRAY OF LONGINT;  (* line i, column j at i*hsize + j:
                                         a byte, or under -8 a character *)
  prologueDone: BOOLEAN;

(* The C's ceiling(a, b), ((a) - 1)/(b) + 1, b > 0, whose division
   truncates *)
PROCEDURE Ceiling(a, b: INTEGER): INTEGER;
  VAR q: INTEGER;
BEGIN
  q := a - 1;
  IF q >= 0 THEN q := q DIV b ELSE q := -((-q) DIV b) END;
  RETURN q + 1
END Ceiling;

(* The C's ((float) a / b) + 0.5, truncated: the quotient a float,
   the sum a double *)
PROCEDURE Nearest(a, b: INTEGER): INTEGER;
  VAR r: REAL;
BEGIN
  r := a; r := LoutLibc.Float(r / b);
  RETURN LoutLibc.Int(LONG(r) + 0.5D0)
END Nearest;

(* The C's (float) a / b, truncated *)
PROCEDURE Down(a, b: INTEGER): INTEGER;
  VAR r: REAL;
BEGIN
  r := a; RETURN LoutLibc.FloatInt(r / b)
END Down;

(* A page of h by v, all spaces *)
PROCEDURE NewPage(h, v: INTEGER);
  VAR newH, newV: INTEGER; i: LONGINT;
BEGIN
  newH := Ceiling(h, C.plainCharWidth);
  newV := Ceiling(v, C.plainCharHeight);
  IF (page = NIL) OR (newH # hsize) OR (newV # vsize) THEN
    hsize := newH; vsize := newV;
    NEW(page, LONG(hsize) * vsize)
  END;
  FOR i := 0 TO LEN(page^) - 1 DO page[i] := ORD(" ") END
END NewPage;

(* The page just ended, top line first, each without trailing spaces *)
PROCEDURE PrintPage;
  VAR i, j, jmax: INTEGER; base, n: LONGINT; u: ARRAY 8 OF CHAR;
BEGIN
  FOR i := vsize - 1 TO 0 BY -1 DO
    base := LONG(i) * hsize;
    jmax := hsize - 1;
    WHILE (jmax >= 0) & (page[base + jmax] = ORD(" ")) DO DEC(jmax) END;
    FOR j := 0 TO jmax DO
      IF Ch.utf8 THEN
        n := 0;
        IF Utf8.Encode(SHORT(page[base + j]), u, n) THEN LoutIO.Bytes(out, u, 0, n)
        ELSE LoutIO.Char(out, "?")
        END
      ELSE LoutIO.Char(out, CHR(page[base + j]))
      END
    END;
    LoutIO.Ln(out)
  END
END PrintPage;

PROCEDURE (b: BackEnd) PrintInitialize*(fp: LoutIO.File; encapsulated: BOOLEAN);
BEGIN
  (* the C's assert, which input reaches (-EPS with -p or -P), so it is
     the C's diagnostic rather than a halt, as LoutCommand's for -r *)
  IF encapsulated THEN
    LoutDiag.Begin(1, 2, "assert failed in %s", LoutDiag.intern, LoutDiag.none);
    LoutDiag.S("Plain_PrintInitialize"); LoutDiag.End
  END;
  out := fp; prologueDone := FALSE
END PrintInitialize;

PROCEDURE (b: BackEnd) PrintBeforeFirstPage*(h, v: INTEGER; label: ARRAY OF CHAR);
BEGIN
  page := NIL; NewPage(h, v); prologueDone := TRUE
END PrintBeforeFirstPage;

PROCEDURE (b: BackEnd) PrintBetweenPages*(h, v: INTEGER; label: ARRAY OF CHAR);
BEGIN
  PrintPage;
  IF C.plainFormFeed THEN LoutIO.Char(out, formFeed) END;
  NewPage(h, v)
END PrintBetweenPages;

PROCEDURE (b: BackEnd) PrintAfterLastPage*;
BEGIN
  IF prologueDone THEN PrintPage END
END PrintAfterLastPage;

(* The character of code c of word w: under -8 its Unicode, through
   its font's mapping, "?" if that has none; a raw word's code (a
   library file's, decision 32, or a quoted \ddd, decision 34) is its
   font's, and Latin-1 in a font with no mapping. Without -8, the
   byte. *)
PROCEDURE Rune(w: N.Word; c: CHAR): LONGINT;
  VAR u: LONGINT; m: INTEGER;
BEGIN
  IF ~Ch.utf8 OR (c < 80X) OR (w.textMap = N.utf8Text) THEN RETURN ORD(c) END;
  m := w.textMap;
  (* a raw word's codes are its font's, if the font has a mapping:
     Symbol's "\345" is a summation sign *)
  IF m = N.rawText THEN
    IF w.wordFont <= 0 THEN RETURN ORD(c) END;
    m := H.FontMapping(w.wordFont, w.pos);
    IF m <= 0 THEN RETURN ORD(c) END
  END;
  u := Maps.Unicode(m, c);
  IF u < 0 THEN u := ORD("?") END;
  RETURN u
END Rune;

(* The cells word w takes: its bytes, but under -8 a word that is
   still UTF-8 takes a cell a character *)
PROCEDURE Length(w: N.Word): LONGINT;
BEGIN
  IF Ch.utf8 & (w.textMap = N.utf8Text) THEN
    RETURN Ch.CountIn(TRUE, w.text^, 0, LS.Length(w.text^))
  END;
  RETURN LS.Length(w.text^)
END Length;

(* Word w's text put at page[p] on: a character a cell *)
PROCEDURE Put(w: N.Word; p: LONGINT);
  VAR i: LONGINT; r: Utf8.Rune;
BEGIN
  i := 0;
  WHILE w.text[i] # 0X DO
    IF Ch.utf8 & (w.textMap = N.utf8Text) & (w.text[i] >= 80X) THEN
      (* not turned into codes: in a font with no mapping *)
      IF Utf8.Decode(w.text^, i, r) THEN page[p] := r
      ELSE page[p] := ORD("?")
      END
    ELSE page[p] := Rune(w, w.text[i]); INC(i)
    END;
    INC(p)
  END
END Put;

(* x where its marks cross at (hpos, vpos), if it lies within the
   page. The C's test was h + len < hsize, which deletes a word ending
   in the page's last column (upstream bug 56); here it is <= *)
PROCEDURE (b: BackEnd) PrintWord*(x: N.Word; hpos, vpos: INTEGER);
  VAR h, v: INTEGER;
BEGIN
  INC(B.totalWordCount);
  h := Nearest(hpos, C.plainCharWidth);
  v := Down(vpos, C.plainCharHeight);
  IF (h >= 0) & (h + Length(x) <= hsize) & (v >= 0) & (v < vsize) THEN
    Put(x, LONG(v) * hsize + h)
  ELSE
    LoutDiag.Begin(51, 1, "word %s deleted (internal error, off page at %d,%d)",
      LoutDiag.warn, x.pos);
    Text.Say(x); LoutDiag.I(h); LoutDiag.I(v); LoutDiag.End
  END
END PrintWord;

(* The rectangle of z, its left edge at xmk and its top at ymk, filled
   with copies of word x, line by line from the top. Its columns are
   starth to stoph - 1, so stoph may be hsize: the C's stoph < hsize
   deleted a fill ending in the page's last column (upstream bug 56).
   The C tests only
   that the top is on or above the page's foot and the foot below its
   top, so a fill crossing the foot or the top would be written outside
   its page. No input was found that places one so (tried 2026-12-03,
   with @VShift and negative gaps, the reference under valgrind), so
   this is not counted among upstream's bugs; the two tests added here
   only keep an index from trapping if one ever does, deleting it as
   one off the page is *)
PROCEDURE (b: BackEnd) PrintPlainGraphic*(x: Node; xmk, ymk: INTEGER; z: Node);
  VAR i, len, starth, startv, stoph, stopv, h, v: INTEGER; w: N.Word;
    r: REAL;
BEGIN
  h := 0; v := 0;
  IF ~N.IsWord(x.kind) THEN
    LoutDiag.Begin(51, 2, "left parameter of %s must be a simple word",
      LoutDiag.warn, x(N.Item).pos);
    LoutDiag.S(K.plaingraphic); LoutDiag.End;
    RETURN
  END;
  w := x(N.Word);
  len := SHORT(LS.Length(w.text^));
  IF len = 0 THEN
    LoutDiag.Begin(51, 3, "left parameter of %s must be a non-empty word",
      LoutDiag.warn, x(N.Item).pos);
    LoutDiag.S(K.plaingraphic); LoutDiag.End;
    RETURN
  END;
  starth := Nearest(xmk, C.plainCharWidth);
  startv := Down(ymk, C.plainCharHeight);
  (* the C's (float) xmk + size: a float sum *)
  r := xmk; r := LoutLibc.Float(r + N.Size(z, N.colm));
  r := LoutLibc.Float(r / C.plainCharWidth);
  stoph := LoutLibc.Int(LONG(r) + 0.5D0);
  r := ymk; r := LoutLibc.Float(r - N.Size(z, N.rowm));
  stopv := LoutLibc.FloatInt(r / C.plainCharHeight);
  IF (starth >= 0) & (stoph <= hsize) & (startv >= 0) & (stopv < vsize)
     & (stopv >= 0) & (startv <= vsize) THEN
    i := 0;
    FOR v := startv - 1 TO stopv BY -1 DO
      FOR h := starth TO stoph - 1 DO
        IF i = len THEN i := 0 END;
        page[LONG(v) * hsize + h] := Rune(w, w.text[i]); INC(i)
      END
    END
  ELSE
    LoutDiag.Begin(51, 4, "fill %s deleted (internal error, off page at %d,%d)",
      LoutDiag.warn, x(N.Item).pos);
    Text.Say(w); LoutDiag.I(h); LoutDiag.I(v); LoutDiag.End
  END
END PrintPlainGraphic;

(* What the flags keep the printer from asking: the C's asserts *)

PROCEDURE (b: BackEnd) CoordTranslate*(xdist, ydist: INTEGER);
BEGIN HALT(broken)
END CoordTranslate;

PROCEDURE (b: BackEnd) CoordRotate*(amount: INTEGER);
BEGIN HALT(broken)
END CoordRotate;

PROCEDURE (b: BackEnd) CoordScale*(hfactor, vfactor: REAL);
BEGIN HALT(broken)
END CoordScale;

PROCEDURE (b: BackEnd) SaveGraphicState*(x: Node);
BEGIN HALT(broken)
END SaveGraphicState;

PROCEDURE (b: BackEnd) RestoreGraphicState*;
BEGIN HALT(broken)
END RestoreGraphicState;

PROCEDURE (b: BackEnd) PrintGraphicObject*(x: Node);
BEGIN HALT(broken)
END PrintGraphicObject;

PROCEDURE (b: BackEnd) DefineGraphicNames*(x: Node);
BEGIN HALT(broken)
END DefineGraphicNames;

PROCEDURE (b: BackEnd) SaveTranslateDefineSave*(x: Node; xdist, ydist: INTEGER);
BEGIN HALT(broken)
END SaveTranslateDefineSave;

PROCEDURE (b: BackEnd) PrintGraphicInclude*(x: Node; colmark, rowmark: INTEGER);
BEGIN HALT(broken)
END PrintGraphicInclude;

(* The plain-text back end *)
PROCEDURE New*(): B.BackEnd;
  VAR b: BackEnd;
BEGIN
  NEW(b); B.SetFlags(b, C.plain); RETURN b
END New;

END LoutPlain.
