MODULE LoutPDF;
(* LoutPDF: the PDF back end, an extension of LoutBackEnd.BackEnd that
   overrides its procedures, writing through LoutPDFWriter. It keeps
   the graphics state as the PostScript back end does, but has no
   textures, mirrors, included EPS files or links of @LinkSource and
   its kin, which the C left "still to do"; links in PDF come from
   @Graphic's keywords instead (LoutPDFWriter).

   Fixed here (PLAN.md, "Upstream bugs"): a change of baseline mark
   before any font asked for the half x-height of font 0, which is no
   font.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z50.c:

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
  LS := LoutStrings, L := LoutList, C := LoutCommand, B := LoutBackEnd,
  Fonts := LoutFonts, Maps := LoutMaps, Col := LoutColour,
  W := LoutPDFWriter;

CONST
  broken = 105;    (* halt: as LoutList's *)
  noFont = 0; noColour = 0; noTexture = 0;
  maxGs = 50;      (* MAX_GS *)

TYPE
  Node = N.Node;

  BackEnd = POINTER TO RECORD (B.BackEndDesc) END;

  GraphicsState = RECORD
    font, colour, texture: INTEGER;
    baselinemark, cpexists: BOOLEAN;
    currenty, xheight2: INTEGER
  END;

VAR
  prologueDone: BOOLEAN;
  gsStack: ARRAY maxGs OF GraphicsState;
  gsTop: INTEGER;
  currentfont, currentcolour, currenttexture: INTEGER;
  currentbaselinemark: BOOLEAN;
  currentxheight2: INTEGER;
  cpexists: BOOLEAN;     (* whether a current point exists *)
  currenty: INTEGER;     (* if so, its y coordinate *)
  lastHpos: INTEGER;     (* PrintWord's last_hpos *)

(* The half x-height in font f, or 0 for no font *)
PROCEDURE XHeight2(f: INTEGER): INTEGER;
BEGIN
  IF currentbaselinemark OR (f = noFont) THEN RETURN 0
  ELSE RETURN Fonts.HalfXHeight(f)
  END
END XHeight2;

(* The colour col, if it changes, as its command and a space *)
PROCEDURE SetColour(col: INTEGER);
  VAR w: N.Word; b: LS.Buffer;
BEGIN
  IF col # currentcolour THEN
    currentcolour := col;
    IF currentcolour > 0 THEN
      w := Col.ColourCommand(currentcolour);
      LS.Clear(b); LS.Append(b, w.text^); LS.Char(b, " "); W.Write(b.s^)
    END
  END
END SetColour;

PROCEDURE FontSet(x: Node);
  VAR name: LS.String;
BEGIN
  name := Fonts.Name(currentfont);
  W.FontSet(Fonts.Size(currentfont, x), name^)
END FontSet;

PROCEDURE (b: BackEnd) PrintInitialize*(fp: LoutIO.File; enc: BOOLEAN);
BEGIN
  ASSERT(~enc, broken);  (* -EPS goes with PostScript only *)
  W.Init(fp);
  prologueDone := FALSE;
  gsTop := -1;
  currentfont := noFont;
  currentbaselinemark := FALSE;
  currentcolour := noColour;
  currenttexture := noTexture;
  cpexists := FALSE;
  lastHpos := 0
END PrintInitialize;

PROCEDURE (b: BackEnd) PrintLength*(VAR buf: LS.Buffer; length, dim: INTEGER);
BEGIN
  LS.Clear(buf);
  LS.Fixed(buf, LoutLibc.Float(LoutLibc.Float(length) / N.cm), 3);
  LS.Char(buf, "c")
END PrintLength;

(* A font's resource comment, which the C writes into the PDF as it is,
   and its entry in the font list *)
PROCEDURE (b: BackEnd) PrintPageSetupForFont*(face: N.Word; page: INTEGER;
    fontName, shortName: ARRAY OF CHAR);
  VAR enc: LS.String; l: LS.Buffer;
BEGIN
  LS.Clear(l); LS.Append(l, "%%IncludeResource: font "); LS.Append(l, fontName);
  LS.Char(l, 0AX); W.Raw(l.s^);
  IF face.fontRecoded THEN
    (* PDF has no pages to print an encoding for: it is printed once *)
    B.MapEnsurePrinted(face.fontMapping, 1);
    enc := Maps.EncodingName(face.fontMapping);
    W.AddFont(shortName, fontName, enc^)
  ELSE W.AddFont(shortName, fontName, "")
  END
END PrintPageSetupForFont;

(* The C's was always commented out *)
PROCEDURE (b: BackEnd) PrintPageResourceForFont*(fontName: ARRAY OF CHAR;
    first: BOOLEAN);
END PrintPageResourceForFont;

PROCEDURE (b: BackEnd) PrintMapping*(m: INTEGER);
  VAR name, ch: LS.String; i: INTEGER; l: LS.Buffer;
BEGIN
  name := Maps.EncodingName(m);
  W.BeginFontEncoding(name^);
  FOR i := 0 TO 255 DO
    ch := Maps.CharName(m, CHR(i));
    LS.Clear(l); LS.Char(l, "/"); LS.Append(l, ch^);
    IF (i + 1) MOD 8 # 0 THEN LS.Char(l, " ") ELSE LS.Char(l, 0AX) END;
    W.Raw(l.s^)
  END;
  W.EndFontEncoding
END PrintMapping;

PROCEDURE (b: BackEnd) PrintBeforeFirstPage*(h, v: INTEGER;
    label: ARRAY OF CHAR);
BEGIN
  W.FileInit(h DIV N.pt, v DIV N.pt, N.in, N.cm, N.pt, N.em);
  B.FontPageSetup;
  W.PageInit(LoutLibc.Float(1.0 / N.pt), N.pt DIV 2);
  B.FontPageResources;
  Fonts.AdvanceCurrentPage;
  prologueDone := TRUE
END PrintBeforeFirstPage;

(* The graphics state is not reset here, as the C does not reset it *)
PROCEDURE (b: BackEnd) PrintBetweenPages*(h, v: INTEGER; label: ARRAY OF CHAR);
BEGIN
  W.PageCleanup;
  W.PageInit(LoutLibc.Float(1.0 / N.pt), N.pt DIV 2);
  B.FontPageResources;
  B.FontPageSetup;
  Fonts.AdvanceCurrentPage
END PrintBetweenPages;

PROCEDURE (b: BackEnd) PrintAfterLastPage*;
BEGIN
  IF prologueDone THEN W.PageCleanup; W.FileCleanup END
END PrintAfterLastPage;

(* Each character and kern goes to the page alone, as the C writes
   them: the compressed stream depends on the pieces it is fed in *)
PROCEDURE PrintChar(ch: CHAR);
  VAR l: LS.Buffer;
BEGIN
  LS.Clear(l); B.AppendPrintForm(l, ch); W.Write(l.s^)
END PrintChar;

(* Non-empty word x, its marks crossing at (hpos, vpos); its text is
   changed in place, each ligature's characters to the ligature's, as
   the C's is *)
PROCEDURE (b: BackEnd) PrintWord*(x: N.Word; hpos, vpos: INTEGER);
  VAR f, kf: Fonts.Font; p, q, next: LONGINT; code: CHAR; s: LS.String;
    ksize, mapping: INTEGER; move: BOOLEAN;
BEGIN
  INC(B.totalWordCount);
  IF x.wordBaselinemark # currentbaselinemark THEN
    currentbaselinemark := x.wordBaselinemark;
    currentxheight2 := XHeight2(currentfont)
  END;
  IF x.wordFont # currentfont THEN
    currentfont := x.wordFont;
    currentxheight2 := XHeight2(currentfont);
    FontSet(x)
  END;
  SetColour(x.wordColour);  (* PDF has no textures *)

  vpos := vpos - currentxheight2;
  move := ~(cpexists & (currenty = vpos) & W.HasValidTextMatrix());
  IF move THEN currenty := vpos; cpexists := TRUE END;

  (* ligature sequences to ligature characters *)
  f := Fonts.Get(x.wordFont);
  s := x.text;
  p := 0; q := 0;
  REPEAT
    s[q] := s[p]; INC(q); INC(p);
    IF x.wordLigatures & f.Ligature(s^, p - 1, next, code) THEN
      s[q-1] := code; p := next
    END
  UNTIL s[p] = 0X;
  s[q] := 0X;

  IF move THEN W.OpenXY(hpos, vpos) ELSE W.OpenX(hpos - lastHpos) END;
  lastHpos := hpos;

  (* kerns are the original face's: PDF's units are its, Uwe says *)
  PrintChar(s[0]);
  mapping := f.table.fontMapping;
  kf := Fonts.Get(f.face.fontNum);
  p := 1;
  WHILE s[p] # 0X DO
    ksize := Fonts.KernLength(kf, mapping, s[p-1], s[p]);
    IF ksize # 0 THEN W.Kern(ksize) END;
    PrintChar(s[p]);
    INC(p)
  END;
  W.Close
END PrintWord;

PROCEDURE (b: BackEnd) PrintPlainGraphic*(x: Node; xmk, ymk: INTEGER; z: Node);
BEGIN HALT(broken)  (* only plain text has plain graphics *)
END PrintPlainGraphic;

PROCEDURE (b: BackEnd) PrintUnderline*(fnum, col, pat, xstart, xstop,
    ymk: INTEGER);
  VAR f: Fonts.Font;
BEGIN
  f := Fonts.Get(fnum);
  W.PrintUnderline(xstart, xstop, ymk - f.underlinePos, f.underlineThick)
END PrintUnderline;

PROCEDURE (b: BackEnd) CoordTranslate*(xdist, ydist: INTEGER);
BEGIN
  IF (xdist # 0) OR (ydist # 0) THEN W.Translate(xdist, ydist) END;
  cpexists := FALSE
END CoordTranslate;

(* Whole degrees only, as the C has it *)
PROCEDURE (b: BackEnd) CoordRotate*(amount: INTEGER);
  VAR t: INTEGER;
BEGIN
  (* the C's (amount / DG) % 360, both truncating *)
  IF amount >= 0 THEN t := amount DIV N.dg MOD 360
  ELSE t := -((-amount) DIV N.dg MOD 360)
  END;
  IF t # 0 THEN W.Rotate(LoutLibc.Radians(t)) END;
  cpexists := FALSE
END CoordRotate;

PROCEDURE (b: BackEnd) CoordScale*(hfactor, vfactor: REAL);
BEGIN
  IF (ABS(hfactor - 1.0) > 0.01) OR (ABS(vfactor - 1.0) > 0.01) THEN
    W.Scale(hfactor, vfactor)
  END;
  cpexists := FALSE
END CoordScale;

PROCEDURE (b: BackEnd) SaveGraphicState*(x: Node);
  VAR pos: LoutDiag.Pos;
BEGIN
  W.Push;
  INC(gsTop);
  IF gsTop >= maxGs THEN
    N.GetPos(x, pos);
    LoutDiag.Begin(50, 1, "rotations, graphics etc. too deeply nested (max is %d)",
      LoutDiag.fatal, pos);
    LoutDiag.I(maxGs); LoutDiag.End
  END;
  gsStack[gsTop].font := currentfont;
  gsStack[gsTop].baselinemark := currentbaselinemark;
  gsStack[gsTop].colour := currentcolour;
  gsStack[gsTop].texture := currenttexture;
  gsStack[gsTop].cpexists := cpexists;
  gsStack[gsTop].currenty := currenty;
  gsStack[gsTop].xheight2 := currentxheight2
END SaveGraphicState;

PROCEDURE (b: BackEnd) RestoreGraphicState*;
BEGIN
  W.Pop;
  currentfont := gsStack[gsTop].font;
  currentbaselinemark := gsStack[gsTop].baselinemark;
  currentcolour := gsStack[gsTop].colour;
  currenttexture := gsStack[gsTop].texture;
  cpexists := gsStack[gsTop].cpexists;
  currenty := gsStack[gsTop].currenty;
  currentxheight2 := gsStack[gsTop].xheight2;
  DEC(gsTop)
END RestoreGraphicState;

PROCEDURE (b: BackEnd) PrintGraphicObject*(x: Node);
  VAR link, y: Node; w: N.Word; pos: LoutDiag.Pos; nl: ARRAY 2 OF CHAR;
BEGIN
  nl[0] := 0AX; nl[1] := 0X;
  IF (x.kind = N.word) OR (x.kind = N.qword) THEN
    w := x(N.Word); W.WriteGraphic(w.text^)
  ELSIF x.kind = N.acat THEN
    link := L.Down(x);
    WHILE link # x DO
      y := L.Child(link);
      IF y.kind = N.gapObj THEN
        IF y(N.Item).vspace > 0 THEN W.Write(nl)
        ELSIF y(N.Item).hspace > 0 THEN W.Write(" ")
        END
      ELSIF N.IsWord(y.kind) OR (y.kind = N.acat) THEN
        b.PrintGraphicObject(y)
      ELSIF (y.kind = N.wide) OR N.IsIndex(y.kind) THEN
        (* ignored: @Wide, and indexes Manifest sometimes inserts *)
      ELSE
        N.GetPos(x, pos);
        LoutDiag.Begin(50, 2, "error in left parameter of %s", LoutDiag.warn, pos);
        LoutDiag.S(K.graphic); LoutDiag.End
      END;
      link := L.NextDown(link)
    END
  ELSE
    N.GetPos(x, pos);
    LoutDiag.Begin(50, 3, "error in left parameter of %s", LoutDiag.warn, pos);
    LoutDiag.S(K.graphic); LoutDiag.End
  END
END PrintGraphicObject;

(* The values of __xsize and the rest for @Graphic x *)
PROCEDURE (b: BackEnd) DefineGraphicNames*(x: Node);
  VAR o: N.Object; size: INTEGER;
BEGIN
  ASSERT(x.kind = N.graphic, broken);
  o := x(N.Object);
  IF o.saveStyle.baselinemark # currentbaselinemark THEN
    currentbaselinemark := o.saveStyle.baselinemark;
    currentxheight2 := XHeight2(currentfont)
  END;
  IF o.saveStyle.font # currentfont THEN
    currentfont := o.saveStyle.font;
    IF currentfont > 0 THEN
      currentxheight2 := XHeight2(currentfont);
      FontSet(x)
    END
  END;
  SetColour(o.saveStyle.colour);
  IF currentfont <= 0 THEN size := 12 * N.pt
  ELSE size := Fonts.Size(currentfont, x)
  END;
  W.SetVars(N.Size(x, N.colm), N.Size(x, N.rowm), N.Back(x, N.colm),
    N.Fwd(x, N.rowm), size, o.saveStyle.lineGap.width,
    o.saveStyle.spaceGap.width)
END DefineGraphicNames;

PROCEDURE (b: BackEnd) SaveTranslateDefineSave*(x: Node; xdist, ydist: INTEGER);
BEGIN
  b.SaveGraphicState(x);
  b.CoordTranslate(xdist, ydist);
  b.DefineGraphicNames(x);
  b.SaveGraphicState(x)
END SaveTranslateDefineSave;

PROCEDURE (b: BackEnd) PrintGraphicInclude*(x: Node; colmark, rowmark: INTEGER);
  VAR y: Node; w: N.Word; pos: LoutDiag.Pos;
BEGIN
  y := L.Child(L.Down(x)); w := y(N.Word);
  N.GetPos(x, pos);
  LoutDiag.Begin(50, 4, "cannot include EPS file in PDF output; EPS file %s ignored",
    LoutDiag.warn, pos);
  LoutDiag.S(w.text^); LoutDiag.End
END PrintGraphicInclude;

(* The PDF back end; its links, as the C's, do nothing *)
PROCEDURE New*(): B.BackEnd;
  VAR b: BackEnd;
BEGIN
  NEW(b); B.SetFlags(b, C.pdf); RETURN b
END New;

END LoutPDF.
