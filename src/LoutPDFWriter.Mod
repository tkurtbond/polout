MODULE LoutPDFWriter;
(* LoutPDFWriter: the writing of a PDF file, its objects, fonts, pages
   and their content streams, for the PDF back end (LoutPDF), and the
   keywords of @Graphic in PDF: __xsize and its kin, arithmetic, links
   and document information.

   Every byte of the file goes out through this module, which counts
   them: the C asked ftell for the offsets of objects and the length of
   a page's stream, and ftell fails on a pipe, so PDF written to one
   had a broken cross-reference table (PLAN.md, upstream bug 2).

   Fixed here, as recorded in PLAN.md's upstream bugs: the option of a
   link_source (__FitH and the rest) was looked for at the end of the
   link rather than where it is, so it was never found and became part
   of the link's name, and had it been found, __Fit would have been
   taken for __FitH and the others whose names it begins;
   __FitNoChange, the default, fell through to /Fit as well, writing a
   destination of six elements; __pick skipped a character after a
   comma that had no space after it, and did not read the values after
   the one it picked, so that it failed with 48.32 unless it picked the
   last; the C's assertions here named no function ("assert failed in "
   and nothing after); expressions, links and the text a graphic
   word becomes are no longer held to 512 bytes (48.34, 48.35 and an
   assertion); and __loutd, the unit of lengths' d, is known.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z48.c,
   but for its compression (LoutDeflate) and what was compiled out:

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

IMPORT LoutIO, LoutLibc, LS := LoutStrings, LoutDiag, C := LoutCommand,
  Time := LoutTime, LoutDeflate;

CONST
  Broken = 105;      (* halt: a structure not as an operation needs *)
  bufferSize = 1024; (* kBufferSize: the buffer of a page's unmarked start *)

  (* the link keywords, PDF_LINK_KEYWORD *)
  linkSource = 0; linkExternal = 1; linkURI = 2; linkTarget = 3;
  linkTargetForExport = 4;

  (* the options of a link_source, PDF_LINK_DEST_OPTION *)
  fitNoChange = 0; fit = 1; fitH = 2; fitV = 3; fitR = 4; fitB = 5;
  fitBH = 6; fitBV = 7;

  (* the graphic keywords *)
  xsize = 0; ysize = 1; xmark = 2; ymark = 3;

  (* the arithmetic keywords *)
  add = 0; sub = 1; mul = 2; div = 3; sin = 4; cos = 5; pick = 6;

  (* the units *)
  in = 0; cm = 1; pt = 2; em = 3; loutf = 4; loutv = 5; louts = 6;
  loutd = 7;  (* polout's: see FileInit *)

  (* the document information keywords *)
  author = 0; title = 1; subject = 2; keywords = 3;

TYPE
  Table = ARRAY 8 OF ARRAY 32 OF CHAR;

  FontEntry = POINTER TO RECORD
    next: FontEntry;
    pdfName, short, actual: LS.String;  (* "/F<n>", Lout's, PostScript's *)
    encodingObj, obj: LONGINT;          (* 0 if none, or none yet *)
    inUse, inPdf: BOOLEAN               (* on this page; written *)
  END;

  Encoding = POINTER TO RECORD
    next: Encoding;
    name: LS.String;
    obj: LONGINT
  END;

  Target = POINTER TO RECORD
    next: Target;
    name: LS.String;
    page: LONGINT;
    llx, lly, urx, ury: INTEGER;
    export: BOOLEAN
  END;

  Source = POINTER TO RECORD
    next: Source;
    type, dest: INTEGER;
    obj, page: LONGINT;
    llx, lly, urx, ury: INTEGER;
    target: Target;          (* NIL while unresolved *)
    name, fileSpec: LS.String;
    written: BOOLEAN
  END;

  Offsets = POINTER TO ARRAY OF LONGINT;
  Ints = POINTER TO ARRAY OF INTEGER;
  Longs = POINTER TO ARRAY OF LONGINT;

VAR
  out: LoutIO.File;
  count: LONGINT;          (* bytes written to out *)
  compressing: BOOLEAN;

  (* objects: offset[n] the offset of object n, 0 until written *)
  offset: Offsets;
  nextObj: LONGINT;

  (* fonts and encodings *)
  fonts: FontEntry;
  encodings: Encoding;

  (* the document *)
  pageCount: LONGINT;
  pages: Longs;            (* the object of each page *)
  pagesRoot: LONGINT;
  hBound, vBound: INTEGER;
  docInfo: ARRAY 4 OF LS.String;
  targets: Target;
  sources: Source;
  hasExported: BOOLEAN;

  (* the page *)
  pageObj, contents, lengthObj, start: LONGINT;
  usesFonts, hasText, hasGraphics: BOOLEAN;
  hScale, vScale: REAL;
  hOrigin, vOrigin, lineWidth: INTEGER;
  vars: ARRAY 4 OF INTEGER;    (* g_graphics_vars *)
  units: ARRAY 8 OF INTEGER;   (* g_units *)
  etPending, tjPending, valid: BOOLEAN;
  buffering: BOOLEAN;          (* g_in_buffering_mode *)
  buffer: LS.Buffer;           (* g_buffer *)
  origins: Ints;               (* g_qsave_stack, two to an entry *)
  originTop: LONGINT;
  marks: Longs;                (* g_qsave_marking_stack *)
  markTop: LONGINT;

  (* @Graphic's keywords, collected across words *)
  expr, link: LS.Buffer;
  exprDepth, linkDepth, linkKeyword: INTEGER;

  unitKw, graphicKw, arithKw, linkKw, destKw, externalKw, docInfoKw: Table;
  nUnit, nGraphic, nArith, nLink, nDest, nDocInfo: INTEGER;

(* Text *)

(* L(b, s): s appended to b, a "|" in s as a newline: for the many
   literals here, as Oberon's strings have no escapes *)
PROCEDURE L(VAR b: LS.Buffer; s: ARRAY OF CHAR);
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE (i < LEN(s)) & (s[i] # 0X) DO
    IF s[i] = "|" THEN LS.Char(b, 0AX) ELSE LS.Char(b, s[i]) END;
    INC(i)
  END
END L;

(* U(b, i): i as printf's %u of an int: a negative i as 2^32 + i *)
PROCEDURE U(VAR b: LS.Buffer; i: LONGINT);
  VAR h: HUGEINT; d: ARRAY 24 OF CHAR; n: INTEGER;
BEGIN
  h := i;
  IF h < 0 THEN h := h + 4294967296 END;
  n := 0;
  REPEAT d[n] := CHR(ORD("0") + SHORT(SHORT(h MOD 10))); h := h DIV 10; INC(n)
  UNTIL h = 0;
  WHILE n > 0 DO DEC(n); LS.Char(b, d[n]) END
END U;

(* F(b, r): r as printf's %.2f *)
PROCEDURE F(VAR b: LS.Buffer; r: REAL);
BEGIN LS.Fixed(b, r, 2)
END F;

PROCEDURE At(VAR s: ARRAY OF CHAR; i: LONGINT): CHAR;
BEGIN
  IF (i >= 0) & (i < LEN(s)) THEN RETURN s[i] ELSE RETURN 0X END
END At;

PROCEDURE IsSpace(c: CHAR): BOOLEAN;
BEGIN RETURN (c = " ") OR (c >= 09X) & (c <= 0DX)
END IsSpace;

PROCEDURE IsDigit(c: CHAR): BOOLEAN;
BEGIN RETURN (c >= "0") & (c <= "9")
END IsDigit;

(* s[from .. from+n-1], copied *)
PROCEDURE Sub(VAR s: ARRAY OF CHAR; from, n: LONGINT): LS.String;
  VAR r: LS.String; i: LONGINT;
BEGIN
  NEW(r, n + 1);
  FOR i := 0 TO n - 1 DO r[i] := s[from + i] END;
  r[n] := 0X;
  RETURN r
END Sub;

(* PDFKeyword_Find: the first of t[0 .. n-1] that begins s[pos ..], or -1 *)
PROCEDURE Find(VAR t: Table; n: INTEGER; VAR s: ARRAY OF CHAR; pos: LONGINT): INTEGER;
  VAR i: INTEGER; k: LONGINT;
BEGIN
  FOR i := 0 TO n - 1 DO
    k := 0;
    WHILE (t[i][k] # 0X) & (At(s, pos + k) = t[i][k]) DO INC(k) END;
    IF t[i][k] = 0X THEN RETURN i END
  END;
  RETURN -1
END Find;

(* z48's Assert, which input can reach: the C's message, naming the
   function, where the C's named none *)
PROCEDURE Assert(ok: BOOLEAN; where: ARRAY OF CHAR);
BEGIN
  IF ~ok THEN
    LoutDiag.Begin(1, 2, "assert failed in %s", LoutDiag.intern, LoutDiag.none);
    LoutDiag.S(where); LoutDiag.End
  END
END Assert;

(* Output, counted *)

(* Raw(s): s written as it is, for the back end's own lines *)
PROCEDURE Raw*(s: ARRAY OF CHAR);
  VAR n: LONGINT;
BEGIN
  n := LS.Length(s);
  LoutIO.Bytes(out, s, 0, n); INC(count, n)
END Raw;

PROCEDURE Put(VAR b: LS.Buffer);
BEGIN LoutIO.Bytes(out, b.s^, 0, b.len); INC(count, b.len)
END Put;

(* Lit(s): a literal, "|" a newline *)
PROCEDURE Lit(s: ARRAY OF CHAR);
  VAR b: LS.Buffer;
BEGIN LS.Clear(b); L(b, s); Put(b)
END Lit;

(* The compressed bytes of a page's stream *)
PROCEDURE Deflated(VAR buf: ARRAY OF CHAR; pos, n: LONGINT);
BEGIN LoutIO.Bytes(out, buf, pos, n); INC(count, n)
END Deflated;

(* Objects *)

(* PDFObject_New: a new object's number, not yet written *)
PROCEDURE New(): LONGINT;
  VAR o: Offsets; i: LONGINT;
BEGIN
  IF nextObj >= LEN(offset^) THEN
    NEW(o, 2 * LEN(offset^));
    FOR i := 0 TO LEN(offset^) - 1 DO o[i] := offset[i] END;
    offset := o
  END;
  offset[nextObj] := 0;
  INC(nextObj);
  RETURN nextObj - 1
END New;

PROCEDURE Ref(n: LONGINT);
  VAR b: LS.Buffer;
BEGIN LS.Clear(b); U(b, n); LS.Append(b, " 0 R"); Put(b)
END Ref;

(* PDFObject_WriteObj: object n begins here *)
PROCEDURE WriteObj(n: LONGINT);
  VAR b: LS.Buffer;
BEGIN
  ASSERT(offset[n] = 0, Broken);
  offset[n] := count;
  LS.Clear(b); U(b, n); L(b, " 0 obj|"); Put(b)
END WriteObj;

PROCEDURE WriteNewObj(): LONGINT;
  VAR n: LONGINT;
BEGIN n := New(); WriteObj(n); RETURN n
END WriteNewObj;

(* Fonts *)

(* PDFFile_BeginFontEncoding(name): an encoding's object begins; its
   names follow through Raw *)
PROCEDURE BeginFontEncoding*(name: ARRAY OF CHAR);
  VAR e: Encoding;
BEGIN
  NEW(e); e.obj := WriteNewObj();
  Lit("<<|/Type /Encoding|/Differences [ 0|");
  e.name := LS.New(name); e.next := encodings; encodings := e
END BeginFontEncoding;

PROCEDURE EndFontEncoding*;
BEGIN Lit("]|>>|endobj|")
END EndFontEncoding;

(* PDFFont_FindFontEncoding: "" for the C's NULL *)
PROCEDURE FindEncoding(name: ARRAY OF CHAR): LONGINT;
  VAR e: Encoding;
BEGIN
  e := encodings;
  WHILE (e # NIL) & ~LS.Equal(e.name^, name) DO e := e.next END;
  IF e # NIL THEN RETURN e.obj ELSE RETURN 0 END
END FindEncoding;

(* PDFFont_AddFont(short, actual, encoding): a new entry each time, as
   the C has it (JeffK's "if (TRUE)"), the newest found first *)
PROCEDURE AddFont*(short, actual, encoding: ARRAY OF CHAR);
  VAR e, f: FontEntry; n: LONGINT; b: LS.Buffer;
BEGIN
  n := 0; f := fonts; WHILE f # NIL DO INC(n); f := f.next END;
  NEW(e);
  LS.Clear(b); LS.Append(b, "/F"); U(b, n); e.pdfName := LS.Result(b);
  e.short := LS.New(short); e.actual := LS.New(actual);
  e.encodingObj := FindEncoding(encoding);
  e.obj := 0; e.inUse := FALSE; e.inPdf := FALSE;
  e.next := fonts; fonts := e
END AddFont;

PROCEDURE FindFont(short: ARRAY OF CHAR): FontEntry;
  VAR e: FontEntry;
BEGIN
  e := fonts;
  WHILE (e # NIL) & ~LS.Equal(e.short^, short) DO e := e.next END;
  RETURN e
END FindFont;

(* PDFFont_WriteFontResource *)
PROCEDURE WriteFontResource(e: FontEntry);
  VAR b: LS.Buffer;
BEGIN
  IF ~e.inPdf THEN
    e.inPdf := TRUE;
    IF e.obj = 0 THEN e.obj := New() END;
    WriteObj(e.obj);
    LS.Clear(b);
    L(b, "<<|/Type /Font|/Subtype /Type1|/Name "); LS.Append(b, e.pdfName^);
    L(b, "|/BaseFont /"); LS.Append(b, e.actual^); L(b, "|");
    Put(b);
    IF e.encodingObj # 0 THEN
      Lit("/Encoding "); Ref(e.encodingObj); Lit("|")
    END;
    Lit(">>|endobj|")
  END
END WriteFontResource;

(* The page's stream *)

(* PDFPage_WriteStream *)
PROCEDURE WriteStream(s: ARRAY OF CHAR);
BEGIN
  IF s[0] # 0X THEN
    IF compressing THEN LoutDeflate.Write(s) ELSE Raw(s) END
  END
END WriteStream;

PROCEDURE StreamLit(s: ARRAY OF CHAR);
  VAR b: LS.Buffer;
BEGIN LS.Clear(b); L(b, s); WriteStream(b.s^)
END StreamLit;

(* PDFPage_Begin: the stream's object begun, if it is not *)
PROCEDURE Begin;
  VAR b: LS.Buffer;
BEGIN
  IF contents = 0 THEN
    contents := WriteNewObj();
    lengthObj := New();
    Lit("<< /Length "); Ref(lengthObj);
    IF compressing THEN Lit(" /Filter /FlateDecode") END;
    Lit(" >>|stream|");
    start := count;
    IF compressing THEN LoutDeflate.Begin(Deflated) END;
    LS.Clear(b); F(b, hScale); LS.Append(b, " 0 0 "); F(b, vScale);
    L(b, " 0 0 cm|"); WriteStream(b.s^);
    LS.Clear(b); U(b, lineWidth); L(b, " w|"); WriteStream(b.s^)
  END
END Begin;

(* PDFPage_FlushBuffer: buffering ends, as the page is marked *)
PROCEDURE FlushBuffer;
BEGIN
  IF buffering THEN
    buffering := FALSE;
    markTop := 0;
    WriteStream(buffer.s^)
  END
END FlushBuffer;

(* PDFPage_End: the stream ended; its length *)
PROCEDURE End(): LONGINT;
  VAR len: LONGINT;
BEGIN
  IF buffering THEN LS.Clear(buffer); FlushBuffer END;
  IF compressing THEN LoutDeflate.End; Lit("|") END;
  ASSERT(contents # 0, Broken);
  len := count - start;
  Lit("endstream|endobj|");
  RETURN len
END End;

(* PDFPage_Write(s): s into the page's stream. A page's stream starts
   buffered, so that q ... Q with no mark between them can be dropped,
   until the first mark (FlushBuffer) *)
PROCEDURE Write*(s: ARRAY OF CHAR);
BEGIN
  IF s[0] # 0X THEN
    Begin;
    IF buffering THEN
      IF buffer.len + LS.Length(s) > bufferSize - 1 THEN
        FlushBuffer; WriteStream(s)
      ELSE LS.Append(buffer, s)
      END
    ELSE
      IF tjPending THEN tjPending := FALSE; StreamLit(")]TJ|") END;
      IF etPending THEN
        etPending := FALSE; StreamLit("ET|");
        valid := FALSE  (* Td is not allowed *)
      END;
      WriteStream(s)
    END
  END
END Write;

PROCEDURE WriteLit(s: ARRAY OF CHAR);
  VAR b: LS.Buffer;
BEGIN LS.Clear(b); L(b, s); Write(b.s^)
END WriteLit;

(* PDFHasValidTextMatrix: may Td move from the last text *)
PROCEDURE HasValidTextMatrix*(): BOOLEAN;
BEGIN RETURN valid
END HasValidTextMatrix;

(* PDFPage_Push: q, with the origin saved *)
PROCEDURE Push*;
  VAR o: Ints; m: Longs; i: LONGINT;
BEGIN
  IF originTop + 2 > LEN(origins^) THEN
    NEW(o, 2 * LEN(origins^));
    FOR i := 0 TO originTop - 1 DO o[i] := origins[i] END;
    origins := o
  END;
  origins[originTop] := hOrigin; origins[originTop + 1] := vOrigin;
  INC(originTop, 2);
  IF buffering THEN
    IF markTop >= LEN(marks^) THEN
      NEW(m, 2 * LEN(marks^));
      FOR i := 0 TO markTop - 1 DO m[i] := marks[i] END;
      marks := m
    END;
    marks[markTop] := buffer.len; INC(markTop)
  END;
  WriteLit("q|")
END Push;

(* PDFPage_Pop: Q, or, if nothing was marked since its q, neither *)
PROCEDURE Pop*;
BEGIN
  ASSERT(originTop >= 2, Broken);
  DEC(originTop, 2);
  hOrigin := origins[originTop]; vOrigin := origins[originTop + 1];
  IF buffering THEN
    ASSERT(markTop > 0, Broken);
    DEC(markTop);
    LS.Truncate(buffer, marks[markTop])
  ELSE
    ASSERT(markTop = 0, Broken);
    WriteLit("|Q|")
  END
END Pop;

(* PDFFont_Set(size, short): Tf, which may come inside BT ... ET *)
PROCEDURE FontSet*(size: INTEGER; short: ARRAY OF CHAR);
  VAR e: FontEntry; b: LS.Buffer; et: BOOLEAN;
BEGIN
  e := FindFont(short);
  IF e = NIL THEN
    LoutDiag.Begin(48, 42, "cannot find font entry for name %s", LoutDiag.fatal,
      LoutDiag.none);
    LoutDiag.S(short); LoutDiag.End
  END;
  LS.Clear(b); LS.Append(b, e.pdfName^); LS.Char(b, " "); U(b, size);
  L(b, " Tf|");
  IF tjPending THEN tjPending := FALSE; StreamLit(")]TJ|") END;
  et := etPending; etPending := FALSE;
  Write(b.s^);
  etPending := et;
  e.inUse := TRUE;
  usesFonts := TRUE
END FontSet;

(* Text *)

PROCEDURE OpenString;
BEGIN
  IF tjPending THEN tjPending := FALSE ELSE WriteLit("[(") END
END OpenString;

PROCEDURE OpenBT;
BEGIN
  FlushBuffer;
  hasText := TRUE;
  IF tjPending THEN tjPending := FALSE; StreamLit(")]TJ|") END;
  IF etPending THEN etPending := FALSE
  ELSE WriteLit("BT|"); valid := TRUE
  END
END OpenBT;

(* PDFText_OpenXY: text at (hpos, vpos) *)
PROCEDURE OpenXY*(hpos, vpos: INTEGER);
  VAR b: LS.Buffer;
BEGIN
  OpenBT;
  LS.Clear(b); LS.Append(b, "1 0 0 1 "); LS.Int(b, hpos); LS.Char(b, " ");
  LS.Int(b, vpos); L(b, " Tm|"); Write(b.s^);
  OpenString
END OpenXY;

(* PDFText_OpenX: text moved hpos along the line *)
PROCEDURE OpenX*(hpos: INTEGER);
  VAR b: LS.Buffer;
BEGIN
  OpenBT;
  LS.Clear(b); LS.Int(b, hpos); L(b, " 0 Td|"); Write(b.s^);
  OpenString
END OpenX;

PROCEDURE Kern*(k: INTEGER);
  VAR b: LS.Buffer;
BEGIN
  LS.Clear(b); LS.Char(b, ")"); LS.Int(b, -k); LS.Char(b, "("); Write(b.s^)
END Kern;

(* PDFText_Close: ")]TJ" and "ET" left pending, for the next text may
   continue them *)
PROCEDURE Close*;
BEGIN
  ASSERT(contents # 0, Broken);
  tjPending := TRUE; etPending := TRUE
END Close;

(* Transformations *)

PROCEDURE Scale*(h, v: REAL);
  VAR b: LS.Buffer;
BEGIN
  LS.Clear(b); F(b, h); LS.Append(b, " 0 0 "); F(b, v); L(b, " 0 0 cm|");
  Write(b.s^);
  hScale := LoutLibc.Float(hScale * h); vScale := LoutLibc.Float(vScale * v)
END Scale;

PROCEDURE Rotate*(radians: REAL);
  VAR b: LS.Buffer; c, s: REAL;
BEGIN
  c := LoutLibc.Cos(radians); s := LoutLibc.Sin(radians);
  LS.Clear(b); F(b, c); LS.Char(b, " "); F(b, s); LS.Char(b, " ");
  F(b, -s); LS.Char(b, " "); F(b, c); L(b, " 0 0 cm|");
  Write(b.s^)
END Rotate;

PROCEDURE Translate*(dh, dv: REAL);
  VAR b: LS.Buffer;
BEGIN
  LS.Clear(b); LS.Append(b, "1 0 0 1 "); F(b, dh); LS.Char(b, " "); F(b, dv);
  L(b, " cm|"); Write(b.s^);
  (* the C's int += float *)
  hOrigin := LoutLibc.FloatInt(LoutLibc.Float(hOrigin) + dh);
  vOrigin := LoutLibc.FloatInt(LoutLibc.Float(vOrigin) + dv)
END Translate;

(* PDFPage_PrintUnderline *)
PROCEDURE PrintUnderline*(x1, x2, y, thickness: INTEGER);
  VAR b: LS.Buffer;
BEGIN
  FlushBuffer;  (* a mark *)
  LS.Clear(b); LS.Append(b, "q "); LS.Int(b, thickness); LS.Append(b, " w ");
  LS.Int(b, x1); LS.Char(b, " "); LS.Int(b, y); LS.Append(b, " m ");
  LS.Int(b, x2); LS.Char(b, " "); LS.Int(b, y); L(b, " l s Q|");
  Write(b.s^)
END PrintUnderline;

(* PDFPage_SetVars: the values of __xsize and the rest, for the
   graphic that follows *)
PROCEDURE SetVars*(xs, ys, xm, ym, lf, lv, ls: INTEGER);
BEGIN
  vars[xsize] := xs; vars[ysize] := ys; vars[xmark] := xm; vars[ymark] := ym;
  units[loutf] := lf; units[loutv] := lv; units[louts] := ls
END SetVars;

(* Links *)

PROCEDURE NewTarget(name: LS.String; llx, lly, urx, ury: INTEGER;
  export: BOOLEAN);
  VAR t: Target;
BEGIN
  NEW(t); t.name := name;
  Assert(contents # 0, "PDFTargetAnnot_New");
  t.page := pageObj;
  t.llx := llx; t.lly := lly; t.urx := urx; t.ury := ury;
  t.export := export;
  t.next := targets; targets := t;
  IF export THEN hasExported := TRUE END
END NewTarget;

PROCEDURE FindTarget(name: ARRAY OF CHAR): Target;
  VAR t: Target;
BEGIN
  t := targets;
  WHILE (t # NIL) & ~LS.Equal(t.name^, name) DO t := t.next END;
  RETURN t
END FindTarget;

PROCEDURE NewSource(type: INTEGER; name: LS.String; llx, lly, urx, ury: INTEGER;
  dest: INTEGER): Source;
  VAR s: Source; t: Target;
BEGIN
  NEW(s);
  s.llx := llx; s.lly := lly; s.urx := urx; s.ury := ury;
  s.obj := New(); s.page := pageObj;
  s.type := type; s.dest := dest;
  s.fileSpec := NIL; s.written := FALSE;
  t := NIL;
  IF type = linkSource THEN t := FindTarget(name^) END;
  s.target := t;
  IF t # NIL THEN s.name := NIL ELSE s.name := name END;
  s.next := sources; sources := s;
  RETURN s
END NewSource;

(* PDFSourceAnnot_Write: the annotation, unless it is a link_source
   whose target is not yet known *)
PROCEDURE WriteSource(s: Source);
  VAR b: LS.Buffer; t: Target;
BEGIN
  t := s.target;
  IF (s.type = linkSource) & (t = NIL) THEN RETURN END;
  WriteObj(s.obj);
  LS.Clear(b);
  L(b, "<<|/Type /Annot|/Subtype /Link|/Rect [ ");
  LS.Int(b, s.llx); LS.Char(b, " "); LS.Int(b, s.lly); LS.Char(b, " ");
  LS.Int(b, s.urx); LS.Char(b, " "); LS.Int(b, s.ury);
  L(b, " ]|/Border [ 0 0 0 ]|");
  Put(b);
  CASE s.type OF
  | linkSource:
    Lit("/Dest [ "); Ref(t.page);
    LS.Clear(b);
    CASE s.dest OF
    | fitNoChange: LS.Append(b, " /XYZ null null null")
    | fit: LS.Append(b, " /Fit")
    | fitH: LS.Append(b, " /FitH "); U(b, t.ury)
    | fitV: LS.Append(b, " /FitV "); U(b, t.llx)
    | fitR:
      LS.Append(b, " /FitR "); U(b, t.llx); LS.Char(b, " "); U(b, t.lly);
      LS.Char(b, " "); U(b, t.urx); LS.Char(b, " "); U(b, t.ury)
    | fitB: LS.Append(b, " /FitB")
    | fitBH: LS.Append(b, " /FitBH "); U(b, t.ury)
    | fitBV: LS.Append(b, " /FitBV "); U(b, t.llx)
    END;
    L(b, " ]|"); Put(b)
  | linkExternal:
    LS.Clear(b);
    LS.Append(b, "/A << /Type /Action /S /GoToR /D ("); LS.Append(b, s.name^);
    L(b, ") /F|("); LS.Append(b, s.fileSpec^); L(b, ") >>|");
    Put(b)
  | linkURI:
    LS.Clear(b);
    L(b, "/A << /Type /Action /S /URI /URI|("); LS.Append(b, s.name^);
    L(b, ") >>|");
    Put(b)
  END;
  Lit(">>|endobj|");
  s.written := TRUE
END WriteSource;

(* PDFPage_ProcessLinkKeyword: the link collected in link: its name, up
   to the end or to white space before "__", then an option *)
(* the option of a link_source at s[pos ..], or -1: a whole word,
   where the C's PDFKeyword_Find took the first keyword that is a
   prefix, so __Fit for __FitH, __FitBH and the rest, unseen in the C
   only because it never looked where the option is *)
PROCEDURE FindDest(VAR s: ARRAY OF CHAR; pos: LONGINT): INTEGER;
  VAR i: INTEGER; k: LONGINT; c: CHAR;
BEGIN
  FOR i := 0 TO nDest - 1 DO
    k := 0;
    WHILE (destKw[i][k] # 0X) & (At(s, pos + k) = destKw[i][k]) DO INC(k) END;
    c := At(s, pos + k);
    IF (destKw[i][k] = 0X) & ((c = 0X) OR IsSpace(c)) THEN RETURN i END
  END;
  RETURN -1
END FindDest;

PROCEDURE ProcessLink;
  VAR n, parm: LONGINT; hasParm: BOOLEAN; j, llx, lly, urx, ury: INTEGER;
    s: Source; name: LS.String;
BEGIN
  n := 0;
  WHILE (At(link.s^, n) # 0X) & ~(IsSpace(At(link.s^, n)) &
      (At(link.s^, n + 1) = "_") & (At(link.s^, n + 2) = "_")) DO
    INC(n)
  END;
  hasParm := At(link.s^, n) # 0X; parm := n + 1;
  IF n = 0 THEN
    LoutDiag.Error(48, 22, "PDFPage_ProcessLinkKeyword: empty link-name / URI; ignored.",
      LoutDiag.warn, LoutDiag.none)
  ELSE
    (* the object's box in PDF's default user space *)
    llx := LoutLibc.FloatInt(LoutLibc.Float(hOrigin) * hScale);
    lly := LoutLibc.FloatInt(LoutLibc.Float(vOrigin) * vScale);
    urx := LoutLibc.FloatInt(LoutLibc.Float(hOrigin + vars[xsize]) * hScale);
    ury := LoutLibc.FloatInt(LoutLibc.Float(vOrigin + vars[ysize]) * vScale);
    CASE linkKeyword OF
    | linkSource:
      j := fitNoChange;
      name := Sub(link.s^, 0, n);
      IF hasParm THEN
        (* the C looked for the option at the link's end, never found
           it, and took the whole of the link as its name *)
        j := FindDest(link.s^, parm);
        IF j < 0 THEN j := fitNoChange; name := Sub(link.s^, 0, link.len) END
      END;
      s := NewSource(linkSource, name, llx, lly, urx, ury, j)
    | linkExternal, linkURI:
      s := NewSource(linkKeyword, Sub(link.s^, 0, n), llx, lly, urx, ury, 0);
      IF linkKeyword = linkExternal THEN
        n := 0;
        IF hasParm & (Find(externalKw, 1, link.s^, parm) = 0) THEN
          INC(parm, LS.Length(externalKw[0]));
          n := link.len - parm
        END;
        IF n = 0 THEN
          LoutDiag.Error(48, 24, "PDFPage_ProcessLinkKeyword: empty file spec",
            LoutDiag.fatal, LoutDiag.none)
        END;
        s.fileSpec := Sub(link.s^, parm, n)
      END
    | linkTarget, linkTargetForExport:
      NewTarget(Sub(link.s^, 0, n), llx, lly, urx, ury,
        linkKeyword = linkTargetForExport)
    END
  END
END ProcessLink;

(* PDFPage_CollectLink: s[pos ..] into link, to the ">>" that closes
   the link's "<<" *)
PROCEDURE CollectLink(VAR s: ARRAY OF CHAR; VAR pos: LONGINT);
  VAR ch: CHAR;
BEGIN
  WHILE At(s, pos) # 0X DO
    ch := s[pos]; INC(pos); LS.Char(link, ch);
    IF (ch = "<") & (At(s, pos) = "<") THEN
      LS.Char(link, "<"); INC(pos); INC(linkDepth)
    ELSIF (ch = ">") & (At(s, pos) = ">") THEN
      ASSERT(linkDepth # 0, Broken);
      DEC(linkDepth);
      IF linkDepth = 0 THEN
        LS.Truncate(link, link.len - 1);  (* not the outermost ">>" *)
        ProcessLink;
        INC(pos);
        RETURN
      ELSE LS.Char(link, ">"); INC(pos)
      END
    END
  END
END CollectLink;

(* Expressions *)

(* PDFPage_GetFloat: the number at s[pos], skipped as the C skips it *)
PROCEDURE GetFloat(VAR s: ARRAY OF CHAR; VAR pos: LONGINT; VAR v: REAL);
BEGIN
  IF LoutLibc.ScanReal(s, pos, v) THEN
    WHILE IsSpace(At(s, pos)) DO INC(pos) END;
    IF (At(s, pos) = "-") OR (At(s, pos) = "+") THEN INC(pos) END;
    WHILE IsDigit(At(s, pos)) OR (At(s, pos) = ".") DO INC(pos) END
  ELSE
    LoutDiag.Error(48, 21,
      "PDFPage_GetFloat: unable to evaluate number for Lout graphic keyword processing",
      LoutDiag.fatal, LoutDiag.none)
  END
END GetFloat;

(* PDFPage_EvalExpr: the expression at s[pos], in float as the C has it *)
PROCEDURE Eval(VAR s: ARRAY OF CHAR; VAR pos: LONGINT; VAR v: REAL);
  VAR i: INTEGER; val1, val2: REAL; n: LONGINT;
BEGIN
  WHILE IsSpace(At(s, pos)) DO INC(pos) END;
  WHILE At(s, pos) = "_" DO INC(pos) END;
  WHILE At(s, pos) = "+" DO INC(pos) END;
  IF IsDigit(At(s, pos)) OR (At(s, pos) = ".") THEN GetFloat(s, pos, v)
  ELSIF At(s, pos) = "-" THEN
    INC(pos); Eval(s, pos, val1); v := -val1
  ELSE
    i := Find(arithKw, nArith, s, pos);
    IF i >= 0 THEN
      INC(pos, LS.Length(arithKw[i]));
      WHILE IsSpace(At(s, pos)) DO INC(pos) END;
      IF At(s, pos) # "(" THEN
        LoutDiag.Error(48, 30, "PDFPage_EvalExpr: '(' expected",
          LoutDiag.fatal, LoutDiag.none)
      END;
      INC(pos); Eval(s, pos, val1);
      val2 := 0;
      IF (i <= div) OR (i = pick) THEN
        IF i = pick THEN
          n := ENTIER(val1);
          Assert(n >= 1, "PDFPage_EvalExpr")
        ELSE n := 1
        END;
        IF At(s, pos) # "," THEN
          LoutDiag.Error(48, 31, "PDFPage_EvalExpr: ',' expected",
            LoutDiag.fatal, LoutDiag.none)
        END;
        (* each value after one separator, a comma or other; the C
           skipped a comma and then a character more *)
        REPEAT INC(pos); Eval(s, pos, val2); DEC(n) UNTIL n = 0;
        (* __pick's values after the one it picks, which the C did not
           read, so that it failed with 48.32 unless the last was
           picked: diagf's __pick(1, "scale"), of scale { 1 1 } *)
        IF i = pick THEN
          LOOP
            WHILE IsSpace(At(s, pos)) DO INC(pos) END;
            IF At(s, pos) = "," THEN INC(pos) END;
            WHILE IsSpace(At(s, pos)) DO INC(pos) END;
            IF (At(s, pos) = ")") OR (At(s, pos) = 0X) THEN EXIT END;
            Eval(s, pos, val1)
          END
        END
      END;
      IF At(s, pos) # ")" THEN
        LoutDiag.Error(48, 32, "PDFPage_EvalExpr: ')' expected",
          LoutDiag.fatal, LoutDiag.none)
      END;
      INC(pos);
      CASE i OF
      | add: v := LoutLibc.Float(val1 + val2)
      | sub: v := LoutLibc.Float(val1 - val2)
      | mul: v := LoutLibc.Float(val1 * val2)
      | div:
        Assert(val2 # 0, "PDFPage_EvalExpr");
        v := LoutLibc.Float(val1 / val2)
      | sin: v := LoutLibc.SinDeg(val1)
      | cos: v := LoutLibc.CosDeg(val1)
      | pick: v := val2
      END
    ELSE
      i := Find(graphicKw, nGraphic, s, pos);
      IF i >= 0 THEN
        INC(pos, LS.Length(graphicKw[i])); v := vars[i]
      ELSE
        i := Find(unitKw, nUnit, s, pos);
        IF i >= 0 THEN
          INC(pos, LS.Length(unitKw[i])); v := units[i]
        ELSE
          LoutDiag.Error(48, 33,
            "PDFPage_EvalExpr: __add, __sub, __mul, __div, or a unit keyword was expected",
            LoutDiag.fatal, LoutDiag.none)
        END
      END
    END
  END
END Eval;

(* PDFPage_CollectExpr: s[pos ..] into expr, to the ")" that closes it,
   and then its value *)
PROCEDURE CollectExpr(VAR s: ARRAY OF CHAR; VAR pos: LONGINT;
  VAR hasResult: BOOLEAN; VAR v: REAL);
  VAR ch: CHAR; p: LONGINT;
BEGIN
  hasResult := FALSE;
  WHILE At(s, pos) # 0X DO
    ch := s[pos]; INC(pos); LS.Char(expr, ch);
    IF ch = "(" THEN INC(exprDepth)
    ELSIF ch = ")" THEN
      ASSERT(exprDepth # 0, Broken);
      DEC(exprDepth);
      IF exprDepth = 0 THEN
        p := 0; Eval(expr.s^, p, v);
        hasResult := TRUE;
        RETURN
      END
    END
  END
END CollectExpr;

(* PDFPage_ProcessDocInfoKeyword: the rest of s *)
PROCEDURE DocInfo(i: INTEGER; VAR s: ARRAY OF CHAR; VAR pos: LONGINT);
  VAR n: LONGINT;
BEGIN
  n := 0; WHILE At(s, pos + n) # 0X DO INC(n) END;
  docInfo[i] := Sub(s, pos, n);
  INC(pos, n)
END DocInfo;

(* PDFPage_WriteGraphic(s): a word of a graphic's PostScript-like text,
   its "__" keywords replaced, into the page *)
PROCEDURE WriteGraphic*(s: ARRAY OF CHAR);
  VAR str: LS.Buffer; pos: LONGINT; v: REAL; has: BOOLEAN; i: INTEGER;
BEGIN
  IF s[0] = 0X THEN RETURN END;
  LS.Clear(str); pos := 0;

  (* an expression or a link that began in an earlier word *)
  IF exprDepth # 0 THEN
    CollectExpr(s, pos, has, v);
    IF has THEN F(str, v) END
  END;
  IF linkDepth # 0 THEN CollectLink(s, pos) END;

  WHILE At(s, pos) # 0X DO
    IF (s[pos] = "_") & (At(s, pos + 1) = "_") THEN
      INC(pos, 2);
      i := Find(graphicKw, nGraphic, s, pos);
      IF i >= 0 THEN
        INC(pos, LS.Length(graphicKw[i])); LS.Int(str, vars[i])
      ELSE
        i := Find(linkKw, nLink, s, pos);
        IF i >= 0 THEN
          INC(pos, LS.Length(linkKw[i]));
          WHILE IsSpace(At(s, pos)) DO INC(pos) END;
          LS.Clear(link); INC(linkDepth); linkKeyword := i;
          CollectLink(s, pos)
        ELSE
          i := Find(docInfoKw, nDocInfo, s, pos);
          IF i >= 0 THEN
            INC(pos, LS.Length(docInfoKw[i])); DocInfo(i, s, pos)
          ELSE
            i := Find(arithKw, nArith, s, pos);
            IF i >= 0 THEN
              LS.Clear(expr); LS.Append(expr, arithKw[i]);
              INC(pos, LS.Length(arithKw[i]));
              WHILE IsSpace(At(s, pos)) DO INC(pos) END;
              IF At(s, pos) # "(" THEN
                LoutDiag.Error(48, 36, "PDFPage_WriteGraphic: '(' expected",
                  LoutDiag.fatal, LoutDiag.none)
              END;
              LS.Char(expr, "("); INC(exprDepth);
              INC(pos); CollectExpr(s, pos, has, v);
              IF has THEN F(str, v) END
            ELSE
              (* a misspelling, perhaps *)
              LoutDiag.Error(48, 37,
                "PDFPage_WriteGraphic: '__' encountered while processing @Graphic",
                LoutDiag.warn, LoutDiag.none);
              LS.Append(str, "__")
            END
          END
        END
      END
    ELSE LS.Char(str, s[pos]); INC(pos)
    END
  END;

  FlushBuffer;  (* a mark *)
  Write(str.s^)
END WriteGraphic;

(* Pages *)

(* PDFPage_Init(scale, lineWidth): a new page *)
PROCEDURE PageInit*(scale: REAL; lw: INTEGER);
  VAR e: FontEntry;
BEGIN
  usesFonts := FALSE; hasText := FALSE; hasGraphics := FALSE;
  contents := 0; lengthObj := 0; start := 0;
  hScale := scale; vScale := scale;
  hOrigin := 0; vOrigin := 0;
  lineWidth := lw;
  vars[xsize] := 0; vars[ysize] := 0; vars[xmark] := 0; vars[ymark] := 0;
  units[loutf] := 0; units[loutv] := 0; units[louts] := 0;
  etPending := FALSE; tjPending := FALSE; valid := FALSE;
  e := fonts; WHILE e # NIL DO e.inUse := FALSE; e := e.next END;
  originTop := 0; markTop := 0;
  LS.Clear(buffer);
  buffering := TRUE;  (* so as to drop the whole stream, if it can be *)
  INC(pageCount);
  pageObj := New()
END PageInit;

(* PDFPage_Cleanup: the page's stream, fonts, annotations and object *)
PROCEDURE PageCleanup*;
  VAR len: LONGINT; e: FontEntry; s, prev, next: Source; hasAnnot: BOOLEAN;
    b: LS.Buffer; p: Longs; i: LONGINT;
BEGIN
  hasAnnot := FALSE;
  ASSERT(originTop = 0, Broken);
  IF contents # 0 THEN
    len := End();
    WriteObj(lengthObj);
    LS.Clear(b); U(b, len); L(b, "|endobj|"); Put(b);
    e := fonts; WHILE e # NIL DO WriteFontResource(e); e := e.next END
  END;

  s := sources;
  WHILE s # NIL DO
    IF s.page = pageObj THEN hasAnnot := TRUE; WriteSource(s) END;
    s := s.next
  END;

  IF pageCount > LEN(pages^) THEN
    NEW(p, 2 * LEN(pages^));
    FOR i := 0 TO LEN(pages^) - 1 DO p[i] := pages[i] END;
    pages := p
  END;
  pages[pageCount - 1] := pageObj;
  WriteObj(pageObj);

  LS.Clear(b); L(b, "<<|/Type /Page|/CropBox [ 0 0 "); U(b, hBound);
  LS.Char(b, " "); U(b, vBound); L(b, " ]|/Parent "); Put(b);
  Ref(pagesRoot); Lit("|");
  IF contents # 0 THEN Lit("/Contents "); Ref(contents); Lit("|") END;
  IF usesFonts OR hasText OR hasGraphics THEN Lit("/Resources|<<|") END;
  IF usesFonts THEN
    Lit("/Font <<");
    e := fonts;
    WHILE e # NIL DO
      IF e.inUse THEN
        LS.Clear(b); LS.Char(b, " "); LS.Append(b, e.pdfName^); LS.Char(b, " ");
        Put(b);
        ASSERT(e.obj # 0, Broken);
        Ref(e.obj)
      END;
      e := e.next
    END;
    Lit(" >>|")
  END;
  IF hasText OR hasGraphics THEN
    Lit("/ProcSet [ /PDF");
    IF hasText THEN Lit(" /Text") END;
    Lit(" ]|")
  END;
  IF usesFonts OR hasText OR hasGraphics THEN Lit(">>|") END;

  IF hasAnnot THEN
    (* the annotations of this page, those written now forgotten *)
    Lit("/Annots [");
    s := sources; prev := NIL;
    WHILE s # NIL DO
      next := s.next;
      IF s.page = pageObj THEN
        Lit(" "); Ref(s.obj);
        IF s.written THEN
          IF prev = NIL THEN sources := next ELSE prev.next := next END
        ELSE prev := s
        END
      ELSE prev := s
      END;
      s := next
    END;
    Lit(" ]|")
  END;
  Lit(">>|endobj|")
END PageCleanup;

(* The file *)

(* Init(fp): the file the PDF goes to, nothing yet written *)
PROCEDURE Init*(fp: LoutIO.File);
BEGIN out := fp; count := 0
END Init;

(* PDFFile_Init(h, v, IN, CM, PT, EM): the header; pages h by v *)
PROCEDURE FileInit*(h, v, inch, centimetre, point, ems: INTEGER);
  VAR i: INTEGER;
BEGIN
  compressing := C.compress;
  Lit("%PDF-1.2|");
  Raw(""); LoutIO.Char(out, "%"); LoutIO.Char(out, 0E2X);
  LoutIO.Char(out, 0E3X); LoutIO.Char(out, 0CFX); LoutIO.Char(out, 0D3X);
  LoutIO.Char(out, 0AX); INC(count, 6);
  NEW(offset, 256); nextObj := 1;
  fonts := NIL; encodings := NIL;
  pageCount := 0; NEW(pages, 64);
  pagesRoot := New();
  hBound := h; vBound := v;
  FOR i := 0 TO 3 DO docInfo[i] := NIL END;
  targets := NIL; sources := NIL; hasExported := FALSE;
  units[in] := inch; units[cm] := centimetre; units[pt] := point;
  units[em] := ems;
  (* lengths' d, of degrees, is __mul(__loutd, x) in PDF, as it is
     x dg in PostScript, where dg does nothing; the C has no __loutd,
     and stopped with 48.33 at the first angle in a graphic *)
  units[loutd] := 1;
  exprDepth := 0; linkDepth := 0
END FileInit;

PROCEDURE WritePages;
  VAR b: LS.Buffer; i: LONGINT;
BEGIN
  WriteObj(pagesRoot);
  Lit("<<|/Type /Pages|/Kids [ ");
  FOR i := 0 TO pageCount - 1 DO Ref(pages[i]); Lit(" ") END;
  LS.Clear(b); L(b, " ]|/Count "); U(b, pageCount);
  L(b, "|/MediaBox [ 0 0 "); U(b, hBound); LS.Char(b, " "); U(b, vBound);
  L(b, " ]|>>|endobj|");
  Put(b)
END WritePages;

(* PDFFile_WriteXREF: the table; where it starts *)
PROCEDURE WriteXREF(): LONGINT;
  VAR xref, i: LONGINT; b: LS.Buffer; k: INTEGER;
BEGIN
  xref := count;
  LS.Clear(b); L(b, "xref|0 "); U(b, nextObj); L(b, "|0000000000 65535 f |");
  Put(b);
  FOR i := 1 TO nextObj - 1 DO
    LS.Clear(b); U(b, offset[i]);
    k := SHORT(10 - b.len);
    LS.Clear(b); WHILE k > 0 DO LS.Char(b, "0"); DEC(k) END;
    U(b, offset[i]); L(b, " 00000 n |");
    Put(b);
    IF offset[i] = 0 THEN
      LS.Clear(b); LS.Append(b, "PDFFile_WriteXREF: undefined object number: ");
      U(b, i);
      LoutDiag.Begin(48, 39, "%s", LoutDiag.warn, LoutDiag.none);
      LoutDiag.S(b.s^); LoutDiag.End
    END
  END;
  RETURN xref
END WriteXREF;

(* PDFFile_Cleanup: the links left, the pages, the catalogue, the
   document's information, the cross references and the trailer *)
PROCEDURE FileCleanup*;
  VAR s: Source; t: Target; dests, catalog, info, xref: LONGINT;
    b: LS.Buffer;
BEGIN
  s := sources;
  WHILE s # NIL DO
    ASSERT(s.target = NIL, Broken);
    t := FindTarget(s.name^);
    IF t # NIL THEN s.target := t; WriteSource(s) END;
    s := s.next
  END;

  WritePages;

  dests := 0;
  IF hasExported THEN
    dests := WriteNewObj();
    Lit("<<|");
    t := targets;
    WHILE t # NIL DO
      IF t.export THEN
        LS.Clear(b); LS.Char(b, "/"); LS.Append(b, t.name^); LS.Append(b, " [ ");
        Put(b); Ref(t.page); Lit(" /XYZ null null null ]|")
      END;
      t := t.next
    END;
    Lit(">>|endobj|")
  END;

  catalog := WriteNewObj();
  Lit("<<|/Type /Catalog|/Pages "); Ref(pagesRoot); Lit("|");
  IF hasExported THEN Lit("/Dests "); Ref(dests); Lit("|") END;
  Lit(">>|endobj|");

  info := WriteNewObj();
  LS.Clear(b);
  L(b, "<<|/Creator ("); LS.Append(b, C.Version); L(b, ")|/Producer (");
  LS.Append(b, C.Version); L(b, ")|/CreationDate (");
  Time.PDFDate(b); L(b, ")|");
  IF docInfo[author] # NIL THEN
    LS.Append(b, "/Author ("); LS.Append(b, docInfo[author]^); L(b, ")|")
  END;
  IF docInfo[title] # NIL THEN
    LS.Append(b, "/Title ("); LS.Append(b, docInfo[title]^); L(b, ")|")
  END;
  IF docInfo[subject] # NIL THEN
    LS.Append(b, "/Subject ("); LS.Append(b, docInfo[subject]^); L(b, ")|")
  END;
  IF docInfo[keywords] # NIL THEN
    LS.Append(b, "/Keywords ("); LS.Append(b, docInfo[keywords]^); L(b, ")|")
  END;
  L(b, ">>|endobj|");
  Put(b);

  xref := WriteXREF();

  LS.Clear(b); L(b, "trailer|<<|/Size "); U(b, nextObj); L(b, "|/Root "); Put(b);
  Ref(catalog); Lit("|/Info "); Ref(info);
  LS.Clear(b); L(b, " >>|startxref|"); U(b, xref); L(b, "|%%EOF|"); Put(b);

  s := sources;
  WHILE s # NIL DO
    IF s.target = NIL THEN
      LS.Clear(b);
      LS.Append(b, "PDFFile_Cleanup: unresolved link annotation named ");
      LS.Append(b, s.name^);
      LoutDiag.Begin(48, 40, "%s", LoutDiag.warn, LoutDiag.none);
      LoutDiag.S(b.s^); LoutDiag.End
    END;
    s := s.next
  END
END FileCleanup;

PROCEDURE Set(VAR t: Table; VAR n: INTEGER; s: ARRAY OF CHAR);
BEGIN COPY(s, t[n]); INC(n)
END Set;

BEGIN
  nUnit := 0;
  Set(unitKw, nUnit, "in"); Set(unitKw, nUnit, "cm"); Set(unitKw, nUnit, "pt");
  Set(unitKw, nUnit, "em"); Set(unitKw, nUnit, "loutf");
  Set(unitKw, nUnit, "loutv"); Set(unitKw, nUnit, "louts");
  Set(unitKw, nUnit, "loutd");
  nGraphic := 0;
  Set(graphicKw, nGraphic, "xsize"); Set(graphicKw, nGraphic, "ysize");
  Set(graphicKw, nGraphic, "xmark"); Set(graphicKw, nGraphic, "ymark");
  nArith := 0;
  Set(arithKw, nArith, "add"); Set(arithKw, nArith, "sub");
  Set(arithKw, nArith, "mul"); Set(arithKw, nArith, "div");
  Set(arithKw, nArith, "sin"); Set(arithKw, nArith, "cos");
  Set(arithKw, nArith, "pick");
  nLink := 0;
  Set(linkKw, nLink, "link_source=<<"); Set(linkKw, nLink, "link_external=<<");
  Set(linkKw, nLink, "link_URI=<<"); Set(linkKw, nLink, "link_target=<<");
  Set(linkKw, nLink, "link_target_for_export=<<");
  nDest := 0;
  Set(destKw, nDest, "__FitNoChange"); Set(destKw, nDest, "__Fit");
  Set(destKw, nDest, "__FitH"); Set(destKw, nDest, "__FitV");
  Set(destKw, nDest, "__FitR"); Set(destKw, nDest, "__FitB");
  Set(destKw, nDest, "__FitBH"); Set(destKw, nDest, "__FitBV");
  COPY("__link_to=", externalKw[0]);
  nDocInfo := 0;
  Set(docInfoKw, nDocInfo, "author="); Set(docInfoKw, nDocInfo, "title=");
  Set(docInfoKw, nDocInfo, "subject="); Set(docInfoKw, nDocInfo, "keywords=");
  NEW(origins, 64); NEW(marks, 32);
  LS.Clear(buffer); LS.Clear(expr); LS.Clear(link);
  NEW(offset, 256); NEW(pages, 64)
END LoutPDFWriter.
