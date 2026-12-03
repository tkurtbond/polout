MODULE LoutBackEnd;
(* LoutBackEnd: the back end, PostScript, PDF or plain text, as an
   abstract record whose type-bound procedures each back end overrides
   (PLAN.md, Design). It replaces the C's BACK_END, a record of flags
   and function pointers, and its global BackEnd.

   The record here is itself the C's null back ends (PS_NullBackEnd,
   Plain_NullBackEnd), which every run but the last uses: each of its
   procedures does nothing but PrintLength. A real back end extends it
   and overrides them all. Until Phases 10 and 11 bring plain text and
   PDF, Later stands for their real back ends: it has their flags, and
   halts with code 106 when it is asked to print a page.

   Also z24's EightBitToPrintForm, for CHAR_OUT = 0, the form in which
   the PostScript and PDF back ends print a character in a string, and
   z23's TotalWordCount.

   Translated to Oberon-2 for polout from Basser Lout 3.41's externs.h
   (struct back_end_rec), z01.c (the choice of back end), z24.c, z49.c
   (PS_PrintLength, PS_NullBackEnd), z50.c (PDF_PrintLength and its
   flags) and z51.c (Plain_PrintLength, Plain_NullBackEnd):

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

IMPORT LoutIO, LoutLibc, LS := LoutStrings, N := LoutNodes,
  H := LoutHooks, C := LoutCommand, Fonts := LoutFonts, Maps := LoutMaps;

CONST
  notYet = 106;  (* halt: as LoutHooks' *)

TYPE
  Node = N.Node;

  BackEnd* = POINTER TO BackEndDesc;
  BackEndDesc* = RECORD
    code*: INTEGER;  (* C.plain, C.postScript or C.pdf *)
    scaleAvail*, rotateAvail*, mirrorAvail*, graphicAvail*,
    incGraphicAvail*, plainGraphicAvail*, fractionalSpacingAvail*,
    usesFontMetrics*, colourAvail*: BOOLEAN
  END;

  (* plain text's and PDF's real back ends, until they are ported *)
  Later = POINTER TO RECORD (BackEndDesc) END;

VAR
  current*: BackEnd;        (* the C's BackEnd *)
  totalWordCount*: LONGINT; (* z23's TotalWordCount, for -w *)
  printForm: ARRAY 256 OF ARRAY 5 OF CHAR;

(* The back end's procedures, as the null back ends have them *)

(* PrintInitialize(fp, encapsulated): fp the output *)
PROCEDURE (b: BackEnd) PrintInitialize*(fp: LoutIO.File; encapsulated: BOOLEAN);
END PrintInitialize;

(* PrintLength(buff, length, dim), appending to buf: centimetres, or
   in plain text, characters across and lines down *)
PROCEDURE (b: BackEnd) PrintLength*(VAR buf: LS.Buffer; length, dim: INTEGER);
  VAR r: REAL;
BEGIN
  r := length;
  IF b.code = C.plain THEN
    IF dim = N.colm THEN
      r := r / C.plainCharWidth; LS.Fixed(buf, LoutLibc.Float(r), 2);
      LS.Char(buf, "s")
    ELSE
      r := r / C.plainCharHeight; LS.Fixed(buf, LoutLibc.Float(r), 2);
      LS.Char(buf, "f")
    END
  ELSE
    r := r / N.cm; LS.Fixed(buf, LoutLibc.Float(r), 3); LS.Char(buf, "c")
  END
END PrintLength;

(* PrintPageSetupForFont(face, font_curr_page, font_name, short_name) *)
PROCEDURE (b: BackEnd) PrintPageSetupForFont*(face: N.Word; page: INTEGER;
  fontName, shortName: ARRAY OF CHAR);
END PrintPageSetupForFont;

(* PrintPageResourceForFont(font_name, first) *)
PROCEDURE (b: BackEnd) PrintPageResourceForFont*(fontName: ARRAY OF CHAR;
  first: BOOLEAN);
END PrintPageResourceForFont;

(* PrintMapping(m) *)
PROCEDURE (b: BackEnd) PrintMapping*(m: INTEGER);
END PrintMapping;

(* PrintBeforeFirstPage(h, v, label): pages of h by v *)
PROCEDURE (b: BackEnd) PrintBeforeFirstPage*(h, v: INTEGER;
  label: ARRAY OF CHAR);
END PrintBeforeFirstPage;

(* PrintBetweenPages(h, v, label) *)
PROCEDURE (b: BackEnd) PrintBetweenPages*(h, v: INTEGER; label: ARRAY OF CHAR);
END PrintBetweenPages;

PROCEDURE (b: BackEnd) PrintAfterLastPage*;
END PrintAfterLastPage;

(* PrintWord(x, hpos, vpos): non-empty word x, its marks crossing at
   (hpos, vpos) *)
PROCEDURE (b: BackEnd) PrintWord*(x: N.Word; hpos, vpos: INTEGER);
END PrintWord;

(* PrintPlainGraphic(x, xmk, ymk, z) *)
PROCEDURE (b: BackEnd) PrintPlainGraphic*(x: Node; xmk, ymk: INTEGER; z: Node);
END PrintPlainGraphic;

(* PrintUnderline(fnum, col, pat, xstart, xstop, ymk) *)
PROCEDURE (b: BackEnd) PrintUnderline*(fnum, col, pat, xstart, xstop,
  ymk: INTEGER);
END PrintUnderline;

PROCEDURE (b: BackEnd) CoordTranslate*(xdist, ydist: INTEGER);
END CoordTranslate;

(* CoordRotate(amount), in N.dg units *)
PROCEDURE (b: BackEnd) CoordRotate*(amount: INTEGER);
END CoordRotate;

PROCEDURE (b: BackEnd) CoordScale*(hfactor, vfactor: REAL);
END CoordScale;

PROCEDURE (b: BackEnd) CoordHMirror*;
END CoordHMirror;

PROCEDURE (b: BackEnd) CoordVMirror*;
END CoordVMirror;

(* SaveGraphicState(x): x only for messages *)
PROCEDURE (b: BackEnd) SaveGraphicState*(x: Node);
END SaveGraphicState;

PROCEDURE (b: BackEnd) RestoreGraphicState*;
END RestoreGraphicState;

PROCEDURE (b: BackEnd) PrintGraphicObject*(x: Node);
END PrintGraphicObject;

PROCEDURE (b: BackEnd) DefineGraphicNames*(x: Node);
END DefineGraphicNames;

PROCEDURE (b: BackEnd) SaveTranslateDefineSave*(x: Node; xdist, ydist: INTEGER);
END SaveTranslateDefineSave;

PROCEDURE (b: BackEnd) PrintGraphicInclude*(x: Node; colmark, rowmark: INTEGER);
END PrintGraphicInclude;

PROCEDURE (b: BackEnd) LinkSource*(name: Node; llx, lly, urx, ury: INTEGER);
END LinkSource;

PROCEDURE (b: BackEnd) LinkDest*(name: Node; llx, lly, urx, ury: INTEGER);
END LinkDest;

PROCEDURE (b: BackEnd) LinkURL*(url: Node; llx, lly, urx, ury: INTEGER);
END LinkURL;

PROCEDURE (b: BackEnd) LinkCheck*;
END LinkCheck;

(* Later: a page printed in plain text or PDF *)

PROCEDURE (b: Later) PrintBeforeFirstPage*(h, v: INTEGER; label: ARRAY OF CHAR);
BEGIN HALT(notYet)
END PrintBeforeFirstPage;

PROCEDURE (b: Later) PrintBetweenPages*(h, v: INTEGER; label: ARRAY OF CHAR);
BEGIN HALT(notYet)
END PrintBetweenPages;

(* The back ends' flags, as the C's records have them *)
PROCEDURE SetFlags*(b: BackEnd; code: INTEGER);
  VAR fancy: BOOLEAN;
BEGIN
  b.code := code;
  fancy := code # C.plain;
  b.scaleAvail := fancy; b.rotateAvail := fancy;
  b.mirrorAvail := code = C.postScript;
  b.graphicAvail := fancy; b.incGraphicAvail := fancy;
  b.plainGraphicAvail := ~fancy;
  b.fractionalSpacingAvail := fancy; b.usesFontMetrics := fancy;
  b.colourAvail := fancy
END SetFlags;

(* The null back end for code *)
PROCEDURE Null*(code: INTEGER): BackEnd;
  VAR b: BackEnd;
BEGIN NEW(b); SetFlags(b, code); RETURN b
END Null;

(* The real back end for plain text or PDF, which a later phase ports *)
PROCEDURE Pending*(code: INTEGER): BackEnd;
  VAR b: Later;
BEGIN NEW(b); SetFlags(b, code); RETURN b
END Pending;

(* H.PrintLength, by the current back end *)
PROCEDURE PrintLength(VAR buf: LS.Buffer; length, dim: INTEGER);
BEGIN current.PrintLength(buf, length, dim)
END PrintLength;

(* Select(b): b the back end of this run, with what the layers below
   need of it set in LoutHooks *)
PROCEDURE Select*(b: BackEnd);
BEGIN
  current := b;
  H.PrintLength := PrintLength;
  H.fractionalSpacing := b.fractionalSpacingAvail;
  H.scaleAvail := b.scaleAvail
END Select;

(* For LoutFonts' and LoutMaps' printing, which takes procedures *)

PROCEDURE PageSetup(face: N.Word; page: INTEGER; psName, firstSize: ARRAY OF CHAR);
BEGIN current.PrintPageSetupForFont(face, page, psName, firstSize)
END PageSetup;

PROCEDURE PageResource(psName: ARRAY OF CHAR; first: BOOLEAN);
BEGIN current.PrintPageResourceForFont(psName, first)
END PageResource;

PROCEDURE Mapping(m: INTEGER);
BEGIN current.PrintMapping(m)
END Mapping;

(* FontPrintPageSetup *)
PROCEDURE FontPageSetup*;
BEGIN Fonts.PageSetup(PageSetup)
END FontPageSetup;

(* FontPrintPageResources *)
PROCEDURE FontPageResources*;
BEGIN Fonts.PageResources(PageResource)
END FontPageResources;

(* MapEnsurePrinted(m, curr_page) *)
PROCEDURE MapEnsurePrinted*(m, page: INTEGER);
BEGIN Maps.EnsurePrinted(m, page, Mapping)
END MapEnsurePrinted;

(* MapPrintEncodings *)
PROCEDURE MapPrintEncodings*;
BEGIN Maps.PrintEncodings(Mapping)
END MapPrintEncodings;

(* EightBitToPrintForm[ch] written to f *)
PROCEDURE PrintForm*(f: LoutIO.File; ch: CHAR);
BEGIN LoutIO.String(f, printForm[ORD(ch)])
END PrintForm;

(* z24's table, for CHAR_OUT = 0: in a PostScript string, \ooo for
   the control characters and those past 126, and \ before ( ) \;
   nothing for 0X, which ends the C's strings *)
PROCEDURE InitPrintForm;
  VAR i: INTEGER;
BEGIN
  FOR i := 0 TO 255 DO
    IF (i < 32) OR (i > 126) THEN
      printForm[i][0] := "\";
      printForm[i][1] := CHR(ORD("0") + i DIV 64);
      printForm[i][2] := CHR(ORD("0") + i DIV 8 MOD 8);
      printForm[i][3] := CHR(ORD("0") + i MOD 8);
      printForm[i][4] := 0X
    ELSIF (i = ORD("(")) OR (i = ORD(")")) OR (i = ORD("\")) THEN
      printForm[i][0] := "\"; printForm[i][1] := CHR(i);
      printForm[i][2] := 0X
    ELSE
      printForm[i][0] := CHR(i); printForm[i][1] := 0X
    END
  END;
  printForm[0][0] := 0X
END InitPrintForm;

BEGIN
  InitPrintForm;
  current := Null(C.postScript)
END LoutBackEnd.
