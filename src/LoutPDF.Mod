MODULE LoutPDF;
(* LoutPDF: the PDF back end, an extension of LoutBackEnd.BackEnd that
   overrides its procedures, writing through LoutPDFWriter. It keeps
   the graphics state as the PostScript back end does. Where the C
   left mirrors and the links of @LinkSource and its kin "still to
   do", polout has its own (PLAN.md, Phase 14.1): mirrors as cm, and
   links as the PostScript back end's pdfmarks make them, named
   destinations with the same names, checked at the end as there.
   @IncludeGraphic of a JPEG or PNG file is polout's own too
   (LoutPDFImage). An EPS file is run by LoutPS on the page
   (LoutPDFDevice.EPS), after a trial run that keeps a failure off the
   page; what it can't run is made a form by gs, when gs is on PATH
   and -S is not given (LoutPDFForm, decision 23), and otherwise left
   out with warning 50.4 and the reasons. So are textures polout's
   own, as tiling patterns (LoutPDFDevice, through LoutPS), set with the colour
   as the PostScript back end sets them. Links come from @Graphic's
   keywords too (LoutPDFWriter).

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
  F := LoutFiles, PS := LoutPostScript, W := LoutPDFWriter,
  H := LoutHooks, Img := LoutPDFImage, Dev := LoutPDFDevice, Form := LoutPDFForm,
  Interp := LoutPS;

CONST
  broken = 105;    (* halt: as LoutList's *)
  noFont = 0; noColour = 0; noTexture = 0;
  maxGs = 50;      (* MAX_GS *)
  linkBuckets = 1031;
  louteps = "lout.eps";  (* OpenIncGraphicFile's copy of a compressed file *)

TYPE
  Flags = POINTER TO ARRAY OF BOOLEAN;
  Strings = POINTER TO ARRAY OF LS.String;
  Node = N.Node;

  BackEnd = POINTER TO RECORD (B.BackEndDesc) END;

  (* a name of @LinkDest or @LinkSource, with where it was *)
  Link = POINTER TO RECORD
    next: Link;
    name: LS.String;
    pos: LoutDiag.Pos
  END;

  GraphicsState = RECORD
    font, colour, texture: INTEGER;
    pattern: W.Pattern;
    baselinemark, cpexists: BOOLEAN;
    currenty, xheight2: INTEGER
  END;

VAR
  prologueDone: BOOLEAN;
  gsStack: ARRAY maxGs OF GraphicsState;
  gsTop: INTEGER;
  currentfont, currentcolour, currenttexture: INTEGER;
  (* the current texture's pattern, NIL if it is solid or not drawn *)
  currentpattern: W.Pattern;
  warned: Flags;  (* the textures 50.9 was given *)
  pdfColours: Strings;  (* each colour's PDF operators, once made *)
  currentbaselinemark: BOOLEAN;
  currentxheight2: INTEGER;
  cpexists: BOOLEAN;     (* whether a current point exists *)
  currenty: INTEGER;     (* if so, its y coordinate *)
  lastHpos: INTEGER;     (* PrintWord's last_hpos *)
  linkDests: ARRAY linkBuckets OF Link;
  linkSources: Link;     (* in reverse order *)
  psBBox: PROCEDURE (x, y: Node): BOOLEAN;  (* PostScript's, for EPS *)

(* The half x-height in font f, or 0 for no font *)
PROCEDURE XHeight2(f: INTEGER): INTEGER;
BEGIN
  IF currentbaselinemark OR (f = noFont) THEN RETURN 0
  ELSE RETURN Fonts.HalfXHeight(f)
  END
END XHeight2;

(* The PDF operators that set colour col. Under PDF coltex gives its
   PostScript commands (decision 22), "r g b LoutSetRGBColor" and "c m
   y k LoutSetCMYKColor", which become what its PDF branch gave, "r g b
   rg r g b RG" and "c m y k k c m y k K", with the numbers' text kept,
   so that a page is the same as before. Other text is run as
   PostScript; what does not run is taken to be PDF, as it was. *)
PROCEDURE PDFColour(col: INTEGER): LS.String;
  VAR w: N.Word; words: ARRAY 6 OF LS.String; n, i: INTEGER; pos: LONGINT;
    b, ops: LS.Buffer; new: Strings; op: ARRAY 3 OF CHAR;

  PROCEDURE IsNumber(s: LS.String): BOOLEAN;
    VAR i: LONGINT;
  BEGIN
    i := 0;
    WHILE (s[i] >= "0") & (s[i] <= "9") OR (s[i] = ".") DO INC(i) END;
    RETURN (i > 0) & (s[i] = 0X)
  END IsNumber;

BEGIN
  IF col >= LEN(pdfColours^) THEN
    NEW(new, 2 * col);
    FOR i := 0 TO SHORT(LEN(new^)) - 1 DO
      IF i < LEN(pdfColours^) THEN new[i] := pdfColours[i] ELSE new[i] := NIL END
    END;
    pdfColours := new
  END;
  IF pdfColours[col] = NIL THEN
    w := Col.ColourCommand(col);
    (* its words, up to six *)
    n := 0; pos := 0;
    LOOP
      WHILE (w.text[pos] # 0X) & (w.text[pos] <= " ") DO INC(pos) END;
      IF w.text[pos] = 0X THEN EXIT END;
      IF n = LEN(words) THEN n := 0; EXIT END;
      LS.Clear(b);
      WHILE w.text[pos] > " " DO LS.Char(b, w.text[pos]); INC(pos) END;
      words[n] := LS.Result(b); INC(n)
    END;
    op := "";
    IF (n = 4) & LS.Equal(words[3]^, "LoutSetRGBColor") THEN op := "rg"
    ELSIF (n = 5) & LS.Equal(words[4]^, "LoutSetCMYKColor") THEN op := "k"
    END;
    FOR i := 0 TO n - 2 DO
      IF ~IsNumber(words[i]) THEN op := "" END
    END;
    LS.Clear(b);
    IF op # "" THEN
      FOR i := 0 TO n - 2 DO LS.Append(b, words[i]^); LS.Char(b, " ") END;
      LS.Append(b, op); LS.Char(b, " ");
      FOR i := 0 TO n - 2 DO LS.Append(b, words[i]^); LS.Char(b, " ") END;
      op[0] := CAP(op[0]); op[1] := CAP(op[1]); LS.Append(b, op)
    ELSIF Dev.Colour(w.text^, ops) THEN LS.Append(b, ops.s^)
    ELSE LS.Append(b, w.text^)
    END;
    pdfColours[col] := LS.Result(b)
  END;
  RETURN pdfColours[col]
END PDFColour;

(* The colour col's operators and a space *)
PROCEDURE WriteColour(col: INTEGER);
  VAR b: LS.Buffer; t: LS.String;
BEGIN
  t := PDFColour(col);
  LS.Clear(b); LS.Append(b, t^); LS.Char(b, " "); W.Write(b.s^)
END WriteColour;

(* The colour components and colour space of colour col, from its PDF
   operators, "r g b rg r g b RG", "c m y k k c m y k K" or "g g g G":
   in PDF a pattern's colour is given apart from it; black in gray if
   there is no colour yet, as PDF's is *)
PROCEDURE Components(col: INTEGER; VAR comps: ARRAY OF REAL; VAR n, space: INTEGER);
  VAR w: LS.String; pos, start: LONGINT; t: LS.Buffer; r, f: REAL; c: CHAR;
    ok: BOOLEAN;
BEGIN
  n := 0;
  IF col > 0 THEN
    w := PDFColour(col); pos := 0; ok := TRUE;
    LOOP
      WHILE (w[pos] # 0X) & (w[pos] <= " ") DO INC(pos) END;
      c := w[pos];
      IF ~((c >= "0") & (c <= "9") OR (c = ".")) OR (n = 4) THEN EXIT END;
      r := 0; start := pos;
      WHILE (w[pos] >= "0") & (w[pos] <= "9") DO
        r := r * 10 + ORD(w[pos]) - ORD("0"); INC(pos)
      END;
      IF w[pos] = "." THEN
        INC(pos); f := 1;
        WHILE (w[pos] >= "0") & (w[pos] <= "9") DO
          f := f / 10; r := r + f * (ORD(w[pos]) - ORD("0")); INC(pos)
        END
      END;
      comps[n] := r; INC(n)
    END;
    LS.Clear(t);
    WHILE (w[pos] # 0X) & (w[pos] > " ") DO LS.Char(t, w[pos]); INC(pos) END;
    IF (n = 3) & LS.Equal(t.s^, "rg") THEN space := W.rgb
    ELSIF (n = 4) & LS.Equal(t.s^, "k") THEN space := W.cmyk
    ELSIF (n = 1) & LS.Equal(t.s^, "g") THEN space := W.gray
    ELSE n := 0
    END
  END;
  IF n = 0 THEN comps[0] := 0; n := 1; space := W.gray END
END Components;

(* The pattern of texture pat, or NIL if it is solid; 50.9, once, if
   PDF cannot draw it *)
PROCEDURE Pattern(pat: INTEGER; x: Node): W.Pattern;
  VAR w: N.Word; p: W.Pattern; msg: ARRAY 128 OF CHAR; pos: LoutDiag.Pos;
    new: Flags; i: LONGINT;
BEGIN
  p := NIL;
  IF (pat > 0) & C.useTexture THEN
    w := Col.TextureCommand(pat);
    IF Dev.Texture(w.text^, p, msg) = Dev.bad THEN
      IF pat >= LEN(warned^) THEN
        NEW(new, 2 * pat);
        FOR i := 0 TO LEN(new^) - 1 DO new[i] := (i < LEN(warned^)) & warned[i] END;
        warned := new
      END;
      IF ~warned[pat] THEN
        warned[pat] := TRUE;
        N.GetPos(x, pos);
        LoutDiag.Begin(50, 9, "texture not drawn, as PDF cannot (%s)", LoutDiag.warn, pos);
        LoutDiag.S(msg); LoutDiag.End
      END;
      p := NIL
    END
  END;
  RETURN p
END Pattern;

(* SetColourAndTexture(col, pat, x): these the current colour and
   texture, as the PostScript back end's are: a texture is a pattern in
   PDF, and a colour while there is one is its colour; x is where 50.9
   goes *)
PROCEDURE SetColourAndTexture(col, pat: INTEGER; x: Node);
  VAR colourChanged, patternChanged: BOOLEAN; old: W.Pattern;
    comps: ARRAY 4 OF REAL; n, space: INTEGER; w: N.Word;
BEGIN
  colourChanged := col # currentcolour;
  currentcolour := col;
  (* the session told what the PostScript back end writes *)
  IF colourChanged & (col > 0) THEN w := Col.ColourCommand(col); Dev.Tell(w.text^) END;
  patternChanged := FALSE;
  IF pat # currenttexture THEN
    IF pat > 0 THEN w := Col.TextureCommand(pat); Dev.Tell(w.text^) END;
    currenttexture := pat;
    old := currentpattern;
    currentpattern := Pattern(pat, x);
    patternChanged := (old # NIL) OR (currentpattern # NIL)
  END;
  IF currentpattern # NIL THEN
    IF colourChanged OR patternChanged THEN
      Components(currentcolour, comps, n, space);
      W.SetPattern(currentpattern, space, comps, n)
    END
  ELSIF currentcolour > 0 THEN
    IF colourChanged OR patternChanged THEN WriteColour(currentcolour) END
  ELSIF patternChanged THEN
    W.Write("0 g 0 G ")  (* from a pattern back to PDF's own black *)
  END
END SetColourAndTexture;

PROCEDURE FontSet(x: Node);
  VAR name: LS.String; t: LS.Buffer;
BEGIN
  name := Fonts.Name(currentfont);
  W.FontSet(Fonts.Size(currentfont, x), name^);
  (* the session told, as the PostScript back end's font change is
     written, for @Graphic's show *)
  name := W.ActualName(name^);
  IF name # NIL THEN
    LS.Clear(t); LS.Int(t, Fonts.Size(currentfont, x)); LS.Append(t, " /");
    LS.Append(t, name^); LS.Append(t, " LoutFont"); Dev.Tell(t.s^)
  END
END FontSet;

PROCEDURE (b: BackEnd) PrintInitialize*(fp: LoutIO.File; enc: BOOLEAN);
  VAR i: INTEGER;
BEGIN
  ASSERT(~enc, broken);  (* -EPS goes with PostScript only *)
  W.Init(fp);
  prologueDone := FALSE;
  gsTop := -1;
  currentfont := noFont;
  currentbaselinemark := FALSE;
  currentcolour := noColour;
  currenttexture := noTexture;
  currentpattern := NIL;
  NEW(warned, 16);
  FOR i := 0 TO 15 DO warned[i] := FALSE END;
  NEW(pdfColours, 16);
  FOR i := 0 TO 15 DO pdfColours[i] := NIL END;
  cpexists := FALSE;
  lastHpos := 0;
  FOR i := 0 TO linkBuckets - 1 DO linkDests[i] := NIL END;
  linkSources := NIL
END PrintInitialize;

PROCEDURE (b: BackEnd) PrintLength*(VAR buf: LS.Buffer; length, dim: INTEGER);
BEGIN
  LS.Clear(buf);
  LS.Fixed(buf, LoutLibc.Float(LoutLibc.Float(length) / N.cm), 3);
  LS.Char(buf, "c")
END PrintLength;

(* The widths and descriptor of face's font, from its first size, whose
   metrics are the AFM file's, by the codes of its mapping, which are
   those the page's strings use (PLAN.md, Phase 14.1.3) *)
PROCEDURE FontInfo(face: N.Word): W.FontInfo;
  VAR f: Fonts.Font; i: W.FontInfo; c, first, last: INTEGER;
    m: Fonts.Metrics;
BEGIN
  f := Fonts.Get(face.fontNum);
  first := -1; last := -1;
  FOR c := 1 TO 255 DO
    IF f.Known(CHR(c)) THEN
      IF first < 0 THEN first := c END;
      last := c
    END
  END;
  NEW(i);
  IF first < 0 THEN first := 32; last := 32 END;  (* a font with nothing *)
  i.first := first; i.last := last;
  NEW(i.widths, last - first + 1);
  FOR c := first TO last DO
    IF f.Known(CHR(c)) THEN f.GetMetrics(CHR(c), m); i.widths[c - first] := m.right
    ELSE i.widths[c - first] := 0
    END
  END;
  i.bbox := f.desc.bbox; i.italicAngle := f.desc.italicAngle;
  i.ascent := f.desc.ascent; i.descent := f.desc.descent;
  i.capHeight := f.desc.capHeight; i.stemV := f.desc.stemV;
  i.fixedPitch := f.desc.fixedPitch; i.symbolic := f.desc.symbolic;
  IF f.open # NIL THEN
    (* embedded, its text as glyph ids (PLAN.md, Phase 14.3.6) *)
    i.open := f.open.font;
    NEW(i.gid, 256); NEW(i.names, 256);
    FOR c := 0 TO 255 DO
      i.gid[c] := f.open.gid[c];
      IF f.open.gid[c] > 0 THEN i.names[c] := Maps.CharName(face.fontMapping, CHR(c))
      ELSE i.names[c] := NIL
      END
    END
  END;
  RETURN i
END FontInfo;

(* A font's resource comment, which the C writes into the PDF as it is,
   and its entry in the font list *)
PROCEDURE (b: BackEnd) PrintPageSetupForFont*(face: N.Word; page: INTEGER;
    fontName, shortName: ARRAY OF CHAR);
  VAR enc: LS.String; l: LS.Buffer;
BEGIN
  LS.Clear(l); LS.Append(l, "%%IncludeResource: font "); LS.Append(l, fontName);
  LS.Char(l, 0AX); W.Raw(l.s^);
  IF face.fontRecoded THEN
    (* PDF has no pages to print an encoding for: it is printed once,
       but a page's mapping (PLAN.md, Phase 14.5), which grows as words
       need it, is printed again for each page, and the font entry made
       here, with its widths, is the newest, found first *)
    IF Maps.IsPage(face.fontMapping) THEN B.MapEnsurePrinted(face.fontMapping, page)
    ELSE B.MapEnsurePrinted(face.fontMapping, 1)
    END;
    enc := Maps.EncodingName(face.fontMapping);
    W.AddFont(shortName, fontName, enc^, FontInfo(face))
  ELSE W.AddFont(shortName, fontName, "", FontInfo(face))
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

(* Each @PrependGraphic and @SysPrependGraphic file run in the
   interpreter, once, as the PostScript back end puts it in the
   prologue (PLAN.md, Phase 14.2). The C's PDF reads none of them, so
   one that cannot be read is passed over here, as there; one that
   fails gets 50.11. It is run before the first page begins, as the
   prologue comes before the first page's save, so that the pages'
   restores leave what it defines *)
PROCEDURE Prepend;
  VAR fnum: INTEGER; fp: LoutIO.File; line, text, msg: LS.Buffer;
    pos: LoutDiag.Pos; name: LS.String; ok: BOOLEAN;
BEGIN
  fnum := F.FirstFile(F.prependFile);
  WHILE fnum # F.noFile DO
    fp := F.OpenFile(fnum, FALSE, FALSE);
    IF fp # NIL THEN
      LS.Clear(text);
      WHILE LoutIO.ReadLine(fp, line) DO LS.Append(text, line.s^); LS.Char(text, 0AX) END;
      ok := LoutIO.Close(fp);
      IF ~Dev.Define(text.s^, msg) THEN
        F.PosOfFile(fnum, pos); name := F.FileName(fnum);
        LoutDiag.Begin(50, 11, "%s file %s not run in full, as PDF cannot (%s)",
          LoutDiag.warn, pos);
        LoutDiag.S(K.prepend); LoutDiag.S(name^); LoutDiag.S(msg.s^); LoutDiag.End
      END
    END;
    fnum := F.NextFile(fnum)
  END
END Prepend;

PROCEDURE (b: BackEnd) PrintBeforeFirstPage*(h, v: INTEGER;
    label: ARRAY OF CHAR);
BEGIN
  W.FileInit(h DIV N.pt, v DIV N.pt, N.in, N.cm, N.pt, N.em);
  B.FontPageSetup;
  W.PageInit(LoutLibc.Float(1.0 / N.pt), N.pt DIV 2);
  Prepend;
  Dev.BeginPage(N.pt DIV 2);
  B.FontPageResources;
  Fonts.AdvanceCurrentPage;
  prologueDone := TRUE
END PrintBeforeFirstPage;

(* The graphics state is not reset here, as the C does not reset it *)
PROCEDURE (b: BackEnd) PrintBetweenPages*(h, v: INTEGER; label: ARRAY OF CHAR);
BEGIN
  Dev.EndPage; W.PageCleanup;
  W.PageInit(LoutLibc.Float(1.0 / N.pt), N.pt DIV 2);
  Dev.BeginPage(N.pt DIV 2);
  B.FontPageResources;
  B.FontPageSetup;
  Fonts.AdvanceCurrentPage
END PrintBetweenPages;

PROCEDURE (b: BackEnd) PrintAfterLastPage*;
BEGIN
  IF prologueDone THEN Dev.EndPage; W.PageCleanup; W.FileCleanup END
END PrintAfterLastPage;

(* Each character and kern goes to the page alone, as the C writes
   them: the compressed stream depends on the pieces it is fed in. An
   open font's character is its glyph's id *)
PROCEDURE PrintChar(ch: CHAR);
  VAR l: LS.Buffer;
BEGIN
  IF W.IsOpen() THEN W.Glyph(ch)
  ELSE LS.Clear(l); B.AppendPrintForm(l, ch); W.Write(l.s^)
  END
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
  SetColourAndTexture(x.wordColour, x.wordTexture, x);

  vpos := vpos - currentxheight2;
  (* @Outline, which the C's PDF ignores: as PostScript's outline shows
     the word in white and strokes its charpath in the colour, the word
     is drawn in render mode 2, filled white and stroked, in a q of its
     own, which Q ends with the colour and mode as they were. W.Write
     ends the text before it, so the word is placed afresh *)
  IF x.wordOutline THEN W.Write("q 1 g 2 Tr ") END;
  move := ~(cpexists & (currenty = vpos) & W.HasValidTextMatrix());
  IF move THEN currenty := vpos; cpexists := TRUE END;

  (* ligature sequences to ligature characters, in a text of x's own
     from the first on, since a copy may share it *)
  f := Fonts.Get(x.wordFont);
  s := x.text;
  p := 0; q := 0;
  REPEAT
    IF q < p THEN s[q] := s[p] END;
    INC(q); INC(p);
    IF x.wordLigatures & f.Ligature(s^, p - 1, next, code) THEN
      IF s = x.text THEN L.Own(x); s := x.text END;
      s[q-1] := code; p := next
    END
  UNTIL s[p] = 0X;
  IF q < p THEN s[q] := 0X END;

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
  W.Close;
  IF x.wordOutline THEN W.Write("Q ") END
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

(* Lout's transformations are told to the session (LoutPDFDevice), as
   PostScript's are made in its one graphics state: Moved(before), after
   one, before the ctm it began with *)
PROCEDURE Moved(VAR before: Interp.Matrix);
  VAR after: Interp.Matrix;
BEGIN W.GetCTM(after); Dev.Transformed(before, after)
END Moved;

PROCEDURE (b: BackEnd) CoordTranslate*(xdist, ydist: INTEGER);
  VAR m: Interp.Matrix;
BEGIN
  IF (xdist # 0) OR (ydist # 0) THEN W.GetCTM(m); W.Translate(xdist, ydist); Moved(m) END;
  cpexists := FALSE
END CoordTranslate;

(* Whole degrees only, as the C has it *)
PROCEDURE (b: BackEnd) CoordRotate*(amount: INTEGER);
  VAR t: INTEGER; m: Interp.Matrix;
BEGIN
  (* the C's (amount / DG) % 360, both truncating *)
  IF amount >= 0 THEN t := amount DIV N.dg MOD 360
  ELSE t := -((-amount) DIV N.dg MOD 360)
  END;
  IF t # 0 THEN W.GetCTM(m); W.Rotate(LoutLibc.Radians(t)); Moved(m) END;
  cpexists := FALSE
END CoordRotate;

(* Every scale is written, as the PostScript back end writes it: the
   C's PDF left out one within 1% of 1 in both directions, so that a
   0.9922 @VScale, which Lout made to fit, did not (PLAN.md, upstream
   bug 82) *)
PROCEDURE (b: BackEnd) CoordScale*(hfactor, vfactor: REAL);
  VAR m: Interp.Matrix;
BEGIN
  W.GetCTM(m); W.Scale(hfactor, vfactor); Moved(m);
  cpexists := FALSE
END CoordScale;

(* Mirrors are polout's own in PDF (PLAN.md, Phase 14.1) *)
PROCEDURE (b: BackEnd) CoordHMirror*;
  VAR m: Interp.Matrix;
BEGIN W.GetCTM(m); W.Mirror(TRUE); Moved(m); cpexists := FALSE
END CoordHMirror;

PROCEDURE (b: BackEnd) CoordVMirror*;
  VAR m: Interp.Matrix;
BEGIN W.GetCTM(m); W.Mirror(FALSE); Moved(m); cpexists := FALSE
END CoordVMirror;

PROCEDURE (b: BackEnd) SaveGraphicState*(x: Node);
  VAR pos: LoutDiag.Pos;
BEGIN
  Dev.Save;  (* q, through the session *)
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
  gsStack[gsTop].pattern := currentpattern;
  gsStack[gsTop].cpexists := cpexists;
  gsStack[gsTop].currenty := currenty;
  gsStack[gsTop].xheight2 := currentxheight2
END SaveGraphicState;

PROCEDURE (b: BackEnd) RestoreGraphicState*;
BEGIN
  Dev.Restore;  (* Q, if the level the session ends wrote its q *)
  currentfont := gsStack[gsTop].font;
  currentbaselinemark := gsStack[gsTop].baselinemark;
  currentcolour := gsStack[gsTop].colour;
  currenttexture := gsStack[gsTop].texture;
  currentpattern := gsStack[gsTop].pattern;
  cpexists := gsStack[gsTop].cpexists;
  currenty := gsStack[gsTop].currenty;
  currentxheight2 := gsStack[gsTop].xheight2;
  DEC(gsTop)
END RestoreGraphicState;

(* x's text into t, words as they are and gaps as a space or a newline,
   as the PostScript back end prints it *)
PROCEDURE GraphicText(x: Node; VAR t: LS.Buffer);
  VAR link, y: Node; w: N.Word; pos: LoutDiag.Pos;
BEGIN
  IF (x.kind = N.word) OR (x.kind = N.qword) THEN
    w := x(N.Word); LS.Append(t, w.text^)
  ELSIF x.kind = N.acat THEN
    link := L.Down(x);
    WHILE link # x DO
      y := L.Child(link);
      IF y.kind = N.gapObj THEN
        IF y(N.Item).vspace > 0 THEN LS.Char(t, 0AX)
        ELSIF y(N.Item).hspace > 0 THEN LS.Char(t, " ")
        END
      ELSIF N.IsWord(y.kind) OR (y.kind = N.acat) THEN
        GraphicText(y, t)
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
END GraphicText;

(* @Graphic's text x written into the page as it is, its "__"
   keywords replaced, as the C's PDF writes all of it *)
PROCEDURE WritePDFGraphic(x: Node);
  VAR link, y: Node; w: N.Word; nl: ARRAY 2 OF CHAR;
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
      ELSIF N.IsWord(y.kind) OR (y.kind = N.acat) THEN WritePDFGraphic(y)
      END;
      link := L.NextDown(link)
    END
  END
END WritePDFGraphic;

(* @Graphic's text x run in polout's PostScript interpreter, painting
   the page (PLAN.md, Phase 14.2): where the C's PDF wrote it into the
   page as it is, PDF operators that its packages' PDF branches
   held, those branches now give way to their PostScript ones
   (decision 22). It runs in the page's session (LoutPDFDevice), whose
   state is PostScript's at this point: the page's line width, Lout's
   colour, texture and font, and whatever the graphics before it left.
   What cannot be drawn gets 50.10, once for each @Graphic. Text with
   "__" in it is lout's PDF graphic language, whose keywords (__xsize,
   __link_source and the rest) mean nothing in PostScript: it is
   written as the C writes it. *)
PROCEDURE (b: BackEnd) PrintGraphicObject*(x: Node);
  VAR t, msg: LS.Buffer; pos: LoutDiag.Pos;
BEGIN
  LS.Clear(t); GraphicText(x, t);
  IF LS.Contains(t.s^, "__") THEN WritePDFGraphic(x); RETURN END;
  IF ~Dev.Graphic(t.s^, msg) THEN
    N.GetPos(x, pos);
    LoutDiag.Begin(50, 10, "%s not drawn in full, as PDF cannot (%s)", LoutDiag.warn, pos);
    LoutDiag.S(K.graphic); LoutDiag.S(msg.s^); LoutDiag.End
  END
END PrintGraphicObject;

(* The values of __xsize and the rest for @Graphic x *)
PROCEDURE (b: BackEnd) DefineGraphicNames*(x: Node);
  VAR o: N.Object; size: INTEGER; t: LS.Buffer;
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
  SetColourAndTexture(o.saveStyle.colour, o.saveStyle.texture, x);
  IF currentfont <= 0 THEN size := 12 * N.pt
  ELSE size := Fonts.Size(currentfont, x)
  END;
  W.SetVars(N.Size(x, N.colm), N.Size(x, N.rowm), N.Back(x, N.colm),
    N.Fwd(x, N.rowm), size, o.saveStyle.lineGap.width,
    o.saveStyle.spaceGap.width);
  (* LoutGraphic's names, defined in the session as PostScript defines
     them: they outlast the graphic, as there, where grestore leaves
     them *)
  LS.Clear(t);
  LS.Int(t, N.Size(x, N.colm)); LS.Char(t, " "); LS.Int(t, N.Size(x, N.rowm));
  LS.Char(t, " "); LS.Int(t, N.Back(x, N.colm)); LS.Char(t, " ");
  LS.Int(t, N.Fwd(x, N.rowm)); LS.Char(t, " "); LS.Int(t, size); LS.Char(t, " ");
  LS.Int(t, o.saveStyle.lineGap.width); LS.Char(t, " ");
  LS.Int(t, o.saveStyle.spaceGap.width); LS.Append(t, " LoutGraphic");
  Dev.Tell(t.s^)
END DefineGraphicNames;

PROCEDURE (b: BackEnd) SaveTranslateDefineSave*(x: Node; xdist, ydist: INTEGER);
BEGIN
  b.SaveGraphicState(x);
  b.CoordTranslate(xdist, ydist);
  b.DefineGraphicNames(x);
  b.SaveGraphicState(x)
END SaveTranslateDefineSave;

(* JPEG and PNG images, polout's own (PLAN.md, Phase 14.1.4) *)

(* What the file fp is, from its first bytes; fp left at its start *)
PROCEDURE ImageKind(fp: LoutIO.File): INTEGER;
  VAR head: ARRAY 8 OF CHAR; n: LONGINT; ok: BOOLEAN;
BEGIN
  n := LoutIO.Read(fp, head, 0, 8);
  ok := LoutIO.Seek(fp, 0, LoutLibc.fromStart);
  RETURN Img.Sniff(head, n)
END ImageKind;

(* LoutHooks.IncGraphicBBox in PDF: a JPEG or PNG file's size in points
   at its density, its lower left corner at 0 0; any other file
   PostScript's, an EPS file's bounding box, which PrintGraphicInclude
   then refuses, as the C does *)
PROCEDURE ImageBBox(x, y: Node): BOOLEAN;
  VAR w, full: N.Word; fp: LoutIO.File; cp, ok, done: BOOLEAN;
    kind, wd, ht: INTEGER; img: Img.Image; why: ARRAY 64 OF CHAR;
BEGIN
  IF C.backEnd # C.pdf THEN RETURN psBBox(x, y) END;
  w := y(N.Word);
  fp := F.OpenIncGraphicFile(w.text^, x.kind = N.sincgraphic,
    C.safeExecution, full, w.pos, cp);
  IF fp = NIL THEN RETURN psBBox(x, y) END;  (* its message *)
  kind := ImageKind(fp);
  IF kind = Img.none THEN
    done := LoutIO.Close(fp);
    IF cp THEN done := LoutLibc.Remove(louteps) END;
    RETURN psBBox(x, y)
  END;
  ok := Img.Read(fp, C.compress, img, why);
  done := LoutIO.Close(fp);
  IF cp THEN done := LoutLibc.Remove(louteps) END;
  wd := 0; ht := 0;
  IF ok THEN Img.Size(img, wd, ht)
  ELSE
    LoutDiag.Begin(50, 8, "image file %s ignored (%s)", LoutDiag.warn, w.pos);
    LoutDiag.S(w.text^); LoutDiag.S(why); LoutDiag.End
  END;
  w.back[N.colm] := 0; w.back[N.rowm] := 0;
  w.fwd[N.colm] := wd; w.fwd[N.rowm] := ht;
  RETURN ok
END ImageBBox;

PROCEDURE (b: BackEnd) PrintGraphicInclude*(x: Node; colmark, rowmark: INTEGER);
  CONST image = 0; knownImage = 1; eps = 2; knownForm = 3;
  VAR c: Node; y, full: N.Word; pos: LoutDiag.Pos; fp: LoutIO.File;
    cp, ok, done: BOOLEAN; img: Img.Image; why, gsWhy: ARRAY 64 OF CHAR;
    text, msg: LS.Buffer; kind, res: INTEGER; form: Form.Form;
BEGIN
  c := L.Child(L.Down(x)); y := c(N.Word);
  fp := F.OpenIncGraphicFile(y.text^, x.kind = N.sincgraphic,
    C.safeExecution, full, y.pos, cp);
  ASSERT(fp # NIL, broken);  (* the size hook opened it *)
  img := NIL; form := NIL;
  IF W.KnownImage(full.text^) THEN done := LoutIO.Close(fp); kind := knownImage
  ELSIF W.KnownForm(full.text^) THEN done := LoutIO.Close(fp); kind := knownForm
  ELSIF ImageKind(fp) = Img.none THEN
    kind := eps; PS.EPSText(fp, y.pos, text)  (* which closes fp *)
  ELSE
    kind := image;
    ok := Img.Read(fp, C.compress, img, why); ASSERT(ok, broken);
    done := LoutIO.Close(fp)
  END;
  b.SaveGraphicState(x);
  b.CoordTranslate(colmark - N.Back(x, N.colm), rowmark - N.Fwd(x, N.rowm));
  IF kind <= knownImage THEN
    W.DrawImage(full.text^, img, N.Back(x, N.colm) + N.Fwd(x, N.colm),
      N.Back(x, N.rowm) + N.Fwd(x, N.rowm))
  ELSE
    (* as PostScript's PrintGraphicInclude places it: run by the
       interpreter, or else made a form by gs (decision 23) *)
    b.CoordScale(N.pt, N.pt);
    b.CoordTranslate(-N.Back(y, N.colm), -N.Back(y, N.rowm));
    IF kind = knownForm THEN W.DrawForm(full.text^, NIL)
    ELSE
      res := Dev.EPS(text.s^, msg);
      IF res = Interp.failed THEN
        IF C.safeExecution THEN gsWhy := "-S runs no gs"
        ELSIF cp & Form.Make(louteps, C.compress, form, gsWhy)
          OR ~cp & Form.Make(full.text^, C.compress, form, gsWhy) THEN
          (* gs's page begins at %%HiResBoundingBox's corner, if any *)
          IF ~Form.HiRes(text.s^, form.x, form.y) THEN
            form.x := N.Back(y, N.colm); form.y := N.Back(y, N.rowm)
          END;
          form.x := form.x - form.box[0]; form.y := form.y - form.box[1];
          W.DrawForm(full.text^, form);
          res := Interp.ok
        END
      END;
      IF res # Interp.ok THEN
        IF res = Interp.failed THEN LS.Append(msg, "; "); LS.Append(msg, gsWhy) END;
        N.GetPos(x, pos);
        LoutDiag.Begin(50, 4, "cannot include EPS file in PDF output; EPS file %s ignored (%s)",
          LoutDiag.warn, pos);
        LoutDiag.S(y.text^); LoutDiag.S(msg.s^); LoutDiag.End
      END
    END
  END;
  IF cp THEN done := LoutLibc.Remove(louteps) END;
  b.RestoreGraphicState
END PrintGraphicInclude;

(* Links, polout's own: what PostScript's back end does, in PDF *)

PROCEDURE NewLink(w: N.Word): Link;
  VAR l: Link;
BEGIN
  NEW(l); l.name := LS.New(w.text^); l.pos := w.pos; RETURN l
END NewLink;

PROCEDURE Hash(s: ARRAY OF CHAR): INTEGER;
  VAR h: LONGINT; i: LONGINT;
BEGIN
  h := 0; i := 0;
  WHILE s[i] # 0X DO h := (h * 31 + ORD(s[i])) MOD linkBuckets; INC(i) END;
  RETURN SHORT(h)
END Hash;

PROCEDURE FindDest(s: ARRAY OF CHAR): Link;
  VAR l: Link;
BEGIN
  l := linkDests[Hash(s)];
  WHILE (l # NIL) & ~LS.Equal(l.name^, s) DO l := l.next END;
  RETURN l
END FindDest;

PROCEDURE (b: BackEnd) LinkSource*(name: Node; llx, lly, urx, ury: INTEGER);
  VAR pdf: LS.Buffer; l: Link;
BEGIN
  PS.ConvertToPDFName(name, pdf);
  W.LinkSource(pdf.s^, llx, lly, urx, ury);
  l := NewLink(name(N.Word)); l.next := linkSources; linkSources := l
END LinkSource;

PROCEDURE (b: BackEnd) Bookmark*(level, title: Node; llx, lly, urx, ury: INTEGER);
  VAR lv, t: N.Word;
BEGIN
  lv := level(N.Word); t := title(N.Word);
  W.Bookmark(lv.text^, t.text^, llx, lly, urx, ury)
END Bookmark;

(* A destination, unless one of its name is already printed: 50.6 is
   PostScript's 49.13 *)
PROCEDURE (b: BackEnd) LinkDest*(name: Node; llx, lly, urx, ury: INTEGER);
  VAR w: N.Word; prev, l: Link; pdf, at: LS.Buffer; h: INTEGER;
BEGIN
  w := name(N.Word);
  prev := FindDest(w.text^);
  IF prev = NIL THEN
    PS.ConvertToPDFName(name, pdf);
    W.LinkDest(pdf.s^, llx, lly, urx, ury);
    l := NewLink(w); h := Hash(w.text^);
    l.next := linkDests[h]; linkDests[h] := l
  ELSE
    F.FilePos(at, prev.pos);
    LoutDiag.Begin(50, 6, "link destination %s ignored (there is already one at%s)",
      LoutDiag.warn, w.pos);
    LoutDiag.S(w.text^); LoutDiag.S(at.s^); LoutDiag.End
  END
END LinkDest;

(* 50.7 is PostScript's 49.22 *)
PROCEDURE (b: BackEnd) LinkURL*(url: Node; llx, lly, urx, ury: INTEGER);
  VAR pos: LoutDiag.Pos;
BEGIN
  IF N.IsWord(url.kind) THEN
    W.LinkURL(url(N.Word).text^, llx, lly, urx, ury)
  ELSE
    N.GetPos(url, pos);
    LoutDiag.Begin(50, 7, "%s ignored; left parameter not a simple word",
      LoutDiag.warn, pos);
    LoutDiag.S(K.linkUrl); LoutDiag.End
  END
END LinkURL;

(* At the end of the run: a destination for each source, in the order
   the sources came, as PostScript's 49.14 *)
PROCEDURE (b: BackEnd) LinkCheck*;
  VAR l, rev, next: Link;
BEGIN
  rev := NIL; l := linkSources;
  WHILE l # NIL DO next := l.next; l.next := rev; rev := l; l := next END;
  linkSources := rev;
  l := linkSources;
  WHILE l # NIL DO
    IF FindDest(l.name^) = NIL THEN
      LoutDiag.Begin(50, 5, "link name %s has no destination point",
        LoutDiag.warn, l.pos);
      LoutDiag.S(l.name^); LoutDiag.End
    END;
    l := l.next
  END
END LinkCheck;

(* The PDF back end *)
PROCEDURE New*(): B.BackEnd;
  VAR b: BackEnd;
BEGIN
  NEW(b); B.SetFlags(b, C.pdf); RETURN b
END New;

BEGIN
  (* PostScript's body, which installs its hook, has run, as this
     module imports it *)
  psBBox := H.IncGraphicBBox; H.IncGraphicBBox := ImageBBox
END LoutPDF.
