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
  Time := LoutTime, LoutDeflate, Img := LoutPDFImage, Form := LoutPDFForm,
  OT := LoutOpenType, Cff := OpenTypeCff, Subset := OpenTypeSubset,
  Ch := LoutChars, Utf8, Outline := LoutOutline;

CONST
  Broken = 105;      (* halt: a structure not as an operation needs *)
  bufferSize = 1024; (* kBufferSize: the buffer of a page's unmarked start *)

  (* the link keywords, PDF_LINK_KEYWORD *)
  linkSource = 0; linkExternal = 1; linkURI = 2; linkTarget = 3;
  linkTargetForExport = 4;

  (* the options of a link_source, PDF_LINK_DEST_OPTION *)
  fitNoChange = 0; fit = 1; fitH = 2; fitV = 3; fitR = 4; fitB = 5;
  fitBH = 6; fitBV = 7;
  fitXYZ = 8;  (* polout's: the destination's top left, for @LinkSource *)

  (* the graphic keywords *)
  xsize = 0; ysize = 1; xmark = 2; ymark = 3;

  (* the arithmetic keywords *)
  add = 0; sub = 1; mul = 2; div = 3; sin = 4; cos = 5; pick = 6;

  (* the units *)
  in = 0; cm = 1; pt = 2; em = 3; loutf = 4; loutv = 5; louts = 6;
  loutd = 7;  (* polout's: see FileInit *)

  (* the document information keywords *)
  author = 0; title = 1; subject = 2; keywords = 3;

  (* the colour spaces of SetPattern's colours *)
  gray* = 0; rgb* = 1; cmyk* = 2;

TYPE
  Table = ARRAY 8 OF ARRAY 32 OF CHAR;

  (* A font's widths and descriptor (PLAN.md, Phase 14.1.3, decision
     21), which the C does not write: without them a viewer that
     substitutes a font spaces it by its own widths, not the AFM's
     that Lout set the words with. widths[i] is code first + i's. *)
  Ints* = POINTER TO ARRAY OF INTEGER;
  Longs* = POINTER TO ARRAY OF LONGINT;
  Strings* = POINTER TO ARRAY OF LS.String;
  FontInfo* = POINTER TO RECORD
    first*, last*: INTEGER;
    widths*: Ints;
    bbox*: ARRAY 4 OF INTEGER;
    italicAngle*: REAL;
    ascent*, descent*, capHeight*, stemV*: INTEGER;
    fixedPitch*, symbolic*: BOOLEAN;
    (* An OpenType or TrueType font's (PLAN.md, Phase 14.3.6), NIL for
       an AFM file's: the font, and by code of the face's mapping, the
       glyph (0 if none) and the mapping's name for it, for ToUnicode *)
    open*: OT.Font;
    gid*: Longs;
    names*: Strings
  END;

  (* An OpenType or TrueType font embedded (decisions 25 and 26), one
     for all the entries of its name: a Type0 font, Identity-H, whose
     codes are glyph ids, over a CIDFont, written at the end of the
     file, when the glyphs used are known, as a subset of them *)
  Embed = POINTER TO RECORD
    next: Embed;
    actual: LS.String;
    info: FontInfo;
    used: Cff.Used;      (* by glyph *)
    names: Strings;      (* by glyph: the first name that gives it *)
    obj: LONGINT         (* the Type0 font's, 0 until a page has it *)
  END;

  FontEntry = POINTER TO RECORD
    next: FontEntry;
    pdfName, short, actual: LS.String;  (* "/F<n>", Lout's, PostScript's *)
    encodingObj, obj: LONGINT;          (* 0 if none, or none yet *)
    inUse, inPdf: BOOLEAN;              (* on this page; written *)
    info: FontInfo;
    embed: Embed                        (* NIL but for an open font *)
  END;

  (* a font's descriptor, written once for all its entries *)
  Descriptor = POINTER TO RECORD
    next: Descriptor;
    actual: LS.String;
    obj: LONGINT
  END;

  (* an image file, one object however often it is drawn (PLAN.md,
     Phase 14.1.4); written after the stream of the first page that
     draws it, as a font is, since the stream is open while the page
     is drawn *)
  ImageEntry = POINTER TO RECORD
    next: ImageEntry;
    key, pdfName: LS.String;  (* the file's full name; "/Im<n>" *)
    obj, smaskObj: LONGINT;   (* smaskObj 0 if none *)
    img: Img.Image;           (* NIL once written *)
    isForm: BOOLEAN;          (* gs's page of an EPS file, not an image *)
    form: Form.Form;          (* NIL once written *)
    x, y: REAL;               (* the form's f.x and f.y *)
    onPage: BOOLEAN
  END;

  (* A texture's tiling pattern (PLAN.md, Phase 14.1.5), made by
     LoutPDFDevice from the PostScript of coltex's @TextureCommand:
     its matrix is the one LoutMakeTexture makes, from the pattern's
     space to the space of the moment it is set in, as makepattern
     takes it; content is its PDF content stream, and font the
     PostScript name of the font its text is shown in, or NIL *)
  Pattern* = POINTER TO PatternDesc;
  PatternDesc* = RECORD
    paintType*: INTEGER;
    bbox*: ARRAY 4 OF REAL;
    xStep*, yStep*: REAL;
    matrix*: ARRAY 6 OF REAL;
    content*, font*: LS.String
  END;

  (* a pattern as set, its matrix now to the page's default space: one
     object for all that are the same, written as an image is *)
  PatternEntry = POINTER TO RECORD
    next: PatternEntry;
    pat: Pattern;
    m: ARRAY 6 OF REAL;
    pdfName: LS.String;       (* "/P<n>" *)
    obj: LONGINT;
    written, onPage: BOOLEAN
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
    export: BOOLEAN;
    named: BOOLEAN           (* from @LinkDest, polout's own *)
  END;

  Source = POINTER TO RECORD
    next: Source;
    type, dest: INTEGER;
    obj, page: LONGINT;
    llx, lly, urx, ury: INTEGER;
    target: Target;          (* NIL while unresolved *)
    name, fileSpec: LS.String;
    written: BOOLEAN;
    named: BOOLEAN           (* from @LinkSource, polout's own *)
  END;

  Offsets = POINTER TO ARRAY OF LONGINT;
  Reals = POINTER TO ARRAY OF REAL;
  FontEntries = POINTER TO ARRAY OF FontEntry;

VAR
  out: LoutIO.File;
  count: LONGINT;          (* bytes written to out *)
  compressing: BOOLEAN;

  (* objects: offset[n] the offset of object n, 0 until written *)
  offset: Offsets;
  nextObj: LONGINT;

  (* fonts and encodings *)
  fonts: FontEntry;
  current: FontEntry;      (* the last set by FontSet, for Glyph *)
  embeds: Embed;
  encodings: Encoding;
  descriptors: Descriptor;
  images: ImageEntry;
  imageCount: LONGINT;
  patterns: PatternEntry;
  patternCount: LONGINT;
  version: INTEGER;        (* the PDF 1.x the document needs *)

  (* the document *)
  pageCount: LONGINT;
  pages: Longs;            (* the object of each page *)
  pagesRoot: LONGINT;
  hBound, vBound: INTEGER;
  docInfo: ARRAY 4 OF LS.String;
  targets: Target;
  sources: Source;
  hasExported: BOOLEAN;
  bookmarks: Outline.Outline;  (* @Bookmark's, decision 39 *)

  (* the page *)
  pageObj, contents, lengthObj, start: LONGINT;
  usesFonts, hasText, hasGraphics, usesImages: BOOLEAN;
  usesPatterns: BOOLEAN;
  spaces: SET;                 (* the pattern colour spaces it uses *)
  hScale, vScale: REAL;
  hOrigin, vOrigin, lineWidth: INTEGER;
  vars: ARRAY 4 OF INTEGER;    (* g_graphics_vars *)
  units: ARRAY 8 OF INTEGER;   (* g_units *)
  etPending, tjPending, valid: BOOLEAN;
  buffering: BOOLEAN;          (* g_in_buffering_mode *)
  buffer: LS.Buffer;           (* g_buffer *)
  origins: Ints;               (* g_qsave_stack, two to an entry *)
  (* The current transformation matrix, from Lout's units on the page
     to PDF's default user space, kept with q and Q: polout's own, not
     the C's, for the rectangles of @LinkSource and its kin, which the
     back end is given in the coordinates of the moment, where
     PostScript's pdfmark transforms them itself *)
  ctm: ARRAY 6 OF REAL;
  ctms: Reals;                 (* six to an entry of origins' two *)
  (* current at each q, one to an entry of origins' two: a Q restores
     the font Tf set, which is part of PDF's graphics state, so a word
     after it must be coded for the font set before the q (polout
     bug 5) *)
  currents: FontEntries;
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

(* F4(b, r): r as %.4f, as the PostScript back end writes a scale; the
   C's PDF wrote scale and rotation factors as %.2f, so that a 0.9492
   @Scale became 0.95 (PLAN.md, upstream bug 82) *)
PROCEDURE F4(VAR b: LS.Buffer; r: REAL);
BEGIN LS.Fixed(b, r, 4)
END F4;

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

(* The embedding of the open font info.open named actual, made the
   first time; each code's name is the glyph's for ToUnicode, if no
   other code gave it one first *)
PROCEDURE EmbedOf(actual: ARRAY OF CHAR; info: FontInfo): Embed;
  VAR m: Embed; c, g, n: LONGINT; own: ARRAY 256 OF CHAR;
BEGIN
  m := embeds;
  WHILE (m # NIL) & ~((m.info.open = info.open) & LS.Equal(m.actual^, actual)) DO
    m := m.next
  END;
  IF m = NIL THEN
    NEW(m); m.actual := LS.New(actual); m.info := info; m.obj := 0;
    n := info.open.numGlyphs;
    NEW(m.used, n); NEW(m.names, n);
    FOR g := 0 TO n - 1 DO m.used[g] := FALSE; m.names[g] := NIL END;
    m.next := embeds; embeds := m
  END;
  (* each glyph's name, for ToUnicode: the first code's with it, or,
     where several codes share it, the code's whose name is the glyph's
     own (Jomolhari's cmap gives fi its Thorn) *)
  FOR c := 0 TO LEN(info.gid^) - 1 DO
    g := info.gid[c];
    IF (g > 0) & (g < LEN(m.names^)) & (info.names[c] # NIL) THEN
      IF m.names[g] = NIL THEN m.names[g] := info.names[c]
      ELSE
        OT.GlyphName(info.open, g, own);
        IF (own # m.names[g]^) & (own = info.names[c]^) THEN
          m.names[g] := info.names[c]
        END
      END
    END
  END;
  RETURN m
END EmbedOf;

(* PDFFont_AddFont(short, actual, encoding): a new entry each time, as
   the C has it (JeffK's "if (TRUE)"), the newest found first *)
PROCEDURE AddFont*(short, actual, encoding: ARRAY OF CHAR; info: FontInfo);
  VAR e, f: FontEntry; n: LONGINT; b: LS.Buffer;
BEGIN
  n := 0; f := fonts; WHILE f # NIL DO INC(n); f := f.next END;
  NEW(e);
  LS.Clear(b); LS.Append(b, "/F"); U(b, n); e.pdfName := LS.Result(b);
  e.short := LS.New(short); e.actual := LS.New(actual);
  e.encodingObj := FindEncoding(encoding);
  e.obj := 0; e.inUse := FALSE; e.inPdf := FALSE; e.info := info;
  e.embed := NIL;
  IF (info # NIL) & (info.open # NIL) THEN e.embed := EmbedOf(actual, info) END;
  e.next := fonts; fonts := e
END AddFont;

PROCEDURE FindFont(short: ARRAY OF CHAR): FontEntry;
  VAR e: FontEntry;
BEGIN
  e := fonts;
  WHILE (e # NIL) & ~LS.Equal(e.short^, short) DO e := e.next END;
  RETURN e
END FindFont;

(* ActualName(short): the PostScript name of the font whose short name
   ("fnt1") is short, or NIL, for LoutPDFDevice's findfont *)
PROCEDURE ActualName*(short: ARRAY OF CHAR): LS.String;
  VAR e: FontEntry;
BEGIN
  e := FindFont(short);
  IF e = NIL THEN RETURN NIL ELSE RETURN e.actual END
END ActualName;

(* FontByName(psName): the resource name ("/F<n>") of the font whose
   PostScript name is psName, used on this page: Lout's entry for it if
   it has one, else a new one, with no encoding of Lout's; for the
   PostScript of @Graphic, which names fonts so (LoutPDFDevice) *)
PROCEDURE ByName(psName: ARRAY OF CHAR): FontEntry;
  VAR e: FontEntry;
BEGIN
  e := fonts;
  WHILE (e # NIL) & ~LS.Equal(e.actual^, psName) DO e := e.next END;
  RETURN e
END ByName;

PROCEDURE FontByName*(psName: ARRAY OF CHAR): LS.String;
  VAR e: FontEntry;
BEGIN
  e := ByName(psName);
  IF e = NIL THEN AddFont(psName, psName, "", NIL); e := fonts END;
  e.inUse := TRUE; usesFonts := TRUE;
  RETURN e.pdfName
END FontByName;

(* A REAL as PDF has it: whole, or with one or two decimals *)
PROCEDURE RealNum(VAR b: LS.Buffer; r: REAL);
BEGIN
  IF r = ENTIER(r) THEN LS.Int(b, ENTIER(r))
  ELSIF r * 10 = ENTIER(r * 10) THEN LS.Fixed(b, r, 1)
  ELSE LS.Fixed(b, r, 2)
  END
END RealNum;

(* The descriptor object of e's font, written the first time *)
PROCEDURE DescriptorObj(e: FontEntry): LONGINT;
  CONST fixedPitch = 1; symbolic = 4; nonsymbolic = 32; italic = 64;
  VAR d: Descriptor; i: FontInfo; b: LS.Buffer; flags, n: LONGINT;
BEGIN
  d := descriptors;
  WHILE (d # NIL) & ~LS.Equal(d.actual^, e.actual^) DO d := d.next END;
  IF d = NIL THEN
    NEW(d); d.actual := e.actual; d.next := descriptors; descriptors := d;
    i := e.info;
    flags := 0;
    IF i.fixedPitch THEN INC(flags, fixedPitch) END;
    IF i.symbolic THEN INC(flags, symbolic) ELSE INC(flags, nonsymbolic) END;
    IF i.italicAngle # 0 THEN INC(flags, italic) END;
    d.obj := WriteNewObj();
    LS.Clear(b);
    L(b, "<<|/Type /FontDescriptor|/FontName /"); LS.Append(b, e.actual^);
    L(b, "|/Flags "); LS.Int(b, flags);
    L(b, "|/FontBBox [");
    FOR n := 0 TO 3 DO
      IF n > 0 THEN LS.Char(b, " ") END; LS.Int(b, i.bbox[n])
    END;
    L(b, "]|/ItalicAngle "); RealNum(b, i.italicAngle);
    L(b, "|/Ascent "); LS.Int(b, i.ascent);
    L(b, "|/Descent "); LS.Int(b, i.descent);
    L(b, "|/CapHeight "); LS.Int(b, i.capHeight);
    L(b, "|/StemV "); LS.Int(b, i.stemV);
    L(b, "|>>|endobj|");
    Put(b)
  END;
  RETURN d.obj
END DescriptorObj;

(* PDFFont_WriteFontResource, with the widths and descriptor *)
PROCEDURE WriteFontResource(e: FontEntry);
  VAR b: LS.Buffer; desc, j: LONGINT;
BEGIN
  IF ~e.inPdf & (e.embed # NIL) THEN
    (* written at the end (WriteEmbeds), its object named now *)
    e.inPdf := TRUE;
    IF e.embed.obj = 0 THEN e.embed.obj := New() END;
    e.obj := e.embed.obj
  ELSIF ~e.inPdf THEN
    e.inPdf := TRUE;
    IF e.info # NIL THEN desc := DescriptorObj(e) ELSE desc := 0 END;
    IF e.obj = 0 THEN e.obj := New() END;
    WriteObj(e.obj);
    LS.Clear(b);
    L(b, "<<|/Type /Font|/Subtype /Type1|/Name "); LS.Append(b, e.pdfName^);
    L(b, "|/BaseFont /"); LS.Append(b, e.actual^); L(b, "|");
    Put(b);
    IF e.encodingObj # 0 THEN
      Lit("/Encoding "); Ref(e.encodingObj); Lit("|")
    END;
    IF desc # 0 THEN
      LS.Clear(b);
      L(b, "/FirstChar "); LS.Int(b, e.info.first);
      L(b, "|/LastChar "); LS.Int(b, e.info.last);
      L(b, "|/Widths [");
      FOR j := 0 TO e.info.last - e.info.first DO
        (* sixteen to a line, to keep the lines short *)
        IF j MOD 16 = 0 THEN L(b, "|") ELSE LS.Char(b, " ") END;
        LS.Int(b, e.info.widths[j])
      END;
      L(b, "|]|/FontDescriptor "); Put(b); Ref(desc); Lit("|")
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

(* Mark: the page marked, as a drawing of LoutPDFDevice's marks it, so
   that the q ... Q around it is kept *)
PROCEDURE Mark*;
BEGIN FlushBuffer; hasGraphics := TRUE
END Mark;

(* GetCTM(m): the ctm, from Lout's coordinates now to the page's
   default space, for LoutPDFDevice *)
PROCEDURE GetCTM*(VAR m: ARRAY OF REAL);
  VAR i: INTEGER;
BEGIN FOR i := 0 TO 5 DO m[i] := ctm[i] END
END GetCTM;

(* PDFPage_End: the stream ended; its length *)
PROCEDURE End(): LONGINT;
  VAR len: LONGINT;
BEGIN
  IF buffering THEN LS.Clear(buffer); FlushBuffer END;
  (* text still open is closed here: the C leaves it to the next write,
     so a page whose last mark is text, with no Q after it, ended in
     the middle of a string (upstream bug 80) *)
  IF tjPending THEN tjPending := FALSE; StreamLit(")]TJ|") END;
  IF etPending THEN etPending := FALSE; StreamLit("ET|"); valid := FALSE END;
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
  VAR o: Ints; m: Longs; r: Reals; i: LONGINT;
    c: FontEntries;
BEGIN
  IF originTop + 2 > LEN(origins^) THEN
    NEW(o, 2 * LEN(origins^));
    FOR i := 0 TO originTop - 1 DO o[i] := origins[i] END;
    origins := o;
    NEW(r, 3 * LEN(origins^));
    FOR i := 0 TO 3 * originTop - 1 DO r[i] := ctms[i] END;
    ctms := r;
    NEW(c, LEN(origins^) DIV 2);
    FOR i := 0 TO originTop DIV 2 - 1 DO c[i] := currents[i] END;
    currents := c
  END;
  origins[originTop] := hOrigin; origins[originTop + 1] := vOrigin;
  FOR i := 0 TO 5 DO ctms[3 * originTop + i] := ctm[i] END;
  currents[originTop DIV 2] := current;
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
  VAR i: INTEGER;
BEGIN
  ASSERT(originTop >= 2, Broken);
  DEC(originTop, 2);
  hOrigin := origins[originTop]; vOrigin := origins[originTop + 1];
  FOR i := 0 TO 5 DO ctm[i] := ctms[3 * originTop + i] END;
  current := currents[originTop DIV 2]; currents[originTop DIV 2] := NIL;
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
  usesFonts := TRUE;
  current := e
END FontSet;

(* Glyph ids, as Identity-H codes them: two bytes, in a literal string,
   each escaped that is not printable, or is one of its delimiters *)
PROCEDURE GidByte(VAR b: LS.Buffer; v: LONGINT);
BEGIN
  IF (v < 32) OR (v > 126) OR (v = ORD("(")) OR (v = ORD(")")) OR (v = ORD("\")) THEN
    LS.Char(b, "\");
    LS.Char(b, CHR(ORD("0") + v DIV 64));
    LS.Char(b, CHR(ORD("0") + v DIV 8 MOD 8));
    LS.Char(b, CHR(ORD("0") + v MOD 8))
  ELSE LS.Char(b, CHR(v))
  END
END GidByte;

(* The glyph of code ch of entry e, its id appended to b, and noted as
   used *)
PROCEDURE Gid(e: FontEntry; ch: CHAR; VAR b: LS.Buffer);
  VAR g: LONGINT;
BEGIN
  g := e.info.gid[ORD(ch)];
  IF (g < 0) OR (g >= LEN(e.embed.used^)) THEN g := 0 END;
  e.embed.used[g] := TRUE;
  GidByte(b, g DIV 256); GidByte(b, g MOD 256)
END Gid;

(* IsOpen(): whether the font FontSet set last is an OpenType or
   TrueType font's, whose text goes through Glyph *)
PROCEDURE IsOpen*(): BOOLEAN;
BEGIN RETURN (current # NIL) & (current.embed # NIL)
END IsOpen;

(* Glyph(ch): code ch of the font FontSet set last, an open font, into
   the page's text, as its glyph's id *)
PROCEDURE Glyph*(ch: CHAR);
  VAR b: LS.Buffer;
BEGIN
  ASSERT(IsOpen(), Broken);
  LS.Clear(b); Gid(current, ch, b); Write(b.s^)
END Glyph;

(* Text(psName, s, b): if the font named psName, as FontByName finds
   it, is an open font, s as a string of its glyph ids appended to b,
   parentheses and all, and TRUE; else FALSE, for LoutPDFDevice's show *)
PROCEDURE Text*(psName: ARRAY OF CHAR; VAR s: ARRAY OF CHAR;
                VAR b: LS.Buffer): BOOLEAN;
  VAR e: FontEntry; k: LONGINT;
BEGIN
  e := ByName(psName);
  IF (e = NIL) OR (e.embed = NIL) THEN RETURN FALSE END;
  LS.Char(b, "("); k := 0;
  WHILE s[k] # 0X DO Gid(e, s[k], b); INC(k) END;
  LS.Char(b, ")");
  RETURN TRUE
END Text;

(* GlyphText(psName, glyph, b, w): if the font named psName is an open
   font that has a glyph named glyph, other than .notdef, that glyph's
   id as a string appended to b, parentheses and all, its advance in
   thousandths of an em in w, and TRUE; else FALSE. For glyphshow in
   PDF (LoutPDFDevice), of a glyph no code of the font's mapping gives:
   the glyph is kept in the subset, with a width in /W, and in
   ToUnicode under its own name if no code gave it one *)
PROCEDURE GlyphText*(psName, glyph: ARRAY OF CHAR; VAR b: LS.Buffer;
                     VAR w: REAL): BOOLEAN;
  VAR e: FontEntry; g: LONGINT;
BEGIN
  e := ByName(psName);
  IF (e = NIL) OR (e.embed = NIL) THEN RETURN FALSE END;
  g := OT.GlyphByName(e.info.open, glyph);
  IF (g <= 0) OR (g >= LEN(e.embed.used^)) THEN RETURN FALSE END;
  e.embed.used[g] := TRUE;
  IF e.embed.names[g] = NIL THEN e.embed.names[g] := LS.New(glyph) END;
  LS.Char(b, "("); GidByte(b, g DIV 256); GidByte(b, g MOD 256); LS.Char(b, ")");
  w := OT.Thousandths(e.info.open, OT.Advance(e.info.open, g), 0);
  RETURN TRUE
END GlyphText;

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

(* x * a + y * b + c, each operation's result rounded to a float, as
   LoutPS's FAdd and the rest: on 32-bit x86 the x87 keeps the partial
   results with more precision, which moved points by 0.001 there *)
PROCEDURE Affine(x, a, y, b, c: REAL): REAL;
BEGIN
  RETURN LoutLibc.Float(LoutLibc.Float(LoutLibc.Float(x * a) + LoutLibc.Float(y * b)) + c)
END Affine;

(* ctm := [a b c d e f] x ctm, as cm does *)
PROCEDURE Concat(a, b, c, d, e, f: REAL);
  VAR m: ARRAY 6 OF REAL;
BEGIN
  m[0] := Affine(a, ctm[0], b, ctm[2], 0); m[1] := Affine(a, ctm[1], b, ctm[3], 0);
  m[2] := Affine(c, ctm[0], d, ctm[2], 0); m[3] := Affine(c, ctm[1], d, ctm[3], 0);
  m[4] := Affine(e, ctm[0], f, ctm[2], ctm[4]);
  m[5] := Affine(e, ctm[1], f, ctm[3], ctm[5]);
  ctm := m
END Concat;

(* The box in default user space that holds the box llx .. ury of the
   current coordinates, whatever the rotation or mirroring *)
PROCEDURE UserRect(VAR llx, lly, urx, ury: INTEGER);
  VAR x, y: ARRAY 4 OF REAL; i: INTEGER; x0, x1, y0, y1, px, py: REAL;
BEGIN
  x[0] := llx; y[0] := lly; x[1] := urx; y[1] := lly;
  x[2] := urx; y[2] := ury; x[3] := llx; y[3] := ury;
  FOR i := 0 TO 3 DO
    px := Affine(x[i], ctm[0], y[i], ctm[2], ctm[4]);
    py := Affine(x[i], ctm[1], y[i], ctm[3], ctm[5]);
    IF (i = 0) OR (px < x0) THEN x0 := px END;
    IF (i = 0) OR (px > x1) THEN x1 := px END;
    IF (i = 0) OR (py < y0) THEN y0 := py END;
    IF (i = 0) OR (py > y1) THEN y1 := py END
  END;
  llx := SHORT(ENTIER(LoutLibc.Float(x0 + 0.5))); lly := SHORT(ENTIER(LoutLibc.Float(y0 + 0.5)));
  urx := SHORT(ENTIER(LoutLibc.Float(x1 + 0.5))); ury := SHORT(ENTIER(LoutLibc.Float(y1 + 0.5)))
END UserRect;

PROCEDURE Scale*(h, v: REAL);
  VAR b: LS.Buffer;
BEGIN
  LS.Clear(b); F4(b, h); LS.Append(b, " 0 0 "); F4(b, v); L(b, " 0 0 cm|");
  Write(b.s^);
  Concat(h, 0, 0, v, 0, 0);
  hScale := LoutLibc.Float(hScale * h); vScale := LoutLibc.Float(vScale * v)
END Scale;

PROCEDURE Rotate*(radians: REAL);
  VAR b: LS.Buffer; c, s: REAL;
BEGIN
  c := LoutLibc.Cos(radians); s := LoutLibc.Sin(radians);
  LS.Clear(b); F4(b, c); LS.Char(b, " "); F4(b, s); LS.Char(b, " ");
  F4(b, -s); LS.Char(b, " "); F4(b, c); L(b, " 0 0 cm|");
  Write(b.s^);
  Concat(c, s, -s, c, 0, 0)
END Rotate;

(* @HMirror (h) or @VMirror (~h): polout's own, as the C's PDF back end
   had no mirrors *)
PROCEDURE Mirror*(h: BOOLEAN);
BEGIN
  IF h THEN WriteLit("-1 0 0 1 0 0 cm|"); Concat(-1, 0, 0, 1, 0, 0)
  ELSE WriteLit("1 0 0 -1 0 0 cm|"); Concat(1, 0, 0, -1, 0, 0)
  END
END Mirror;

(* Transform(m, text): text, LoutPDFDevice's cm of m, written, and the
   ctm moved by m with it, so that what the page writes next, and the Q
   that ends it, know where they are *)
PROCEDURE Transform*(VAR m: ARRAY OF REAL; text: ARRAY OF CHAR);
BEGIN Write(text); Concat(m[0], m[1], m[2], m[3], m[4], m[5])
END Transform;

PROCEDURE Translate*(dh, dv: REAL);
  VAR b: LS.Buffer;
BEGIN
  LS.Clear(b); LS.Append(b, "1 0 0 1 "); F(b, dh); LS.Char(b, " "); F(b, dv);
  L(b, " cm|"); Write(b.s^);
  Concat(1, 0, 0, 1, dh, dv);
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
  t.export := export; t.named := FALSE;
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
  s.fileSpec := NIL; s.written := FALSE; s.named := FALSE;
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
  IF (s.type = linkSource) & (t = NIL) & ~s.named THEN RETURN END;
  WriteObj(s.obj);
  LS.Clear(b);
  L(b, "<<|/Type /Annot|/Subtype /Link|/Rect [ ");
  LS.Int(b, s.llx); LS.Char(b, " "); LS.Int(b, s.lly); LS.Char(b, " ");
  LS.Int(b, s.urx); LS.Char(b, " "); LS.Int(b, s.ury);
  L(b, " ]|/Border [ 0 0 0 ]|");
  Put(b);
  CASE s.type OF
  | linkSource:
    IF t = NIL THEN  (* @LinkSource with no destination: a dead link *)
      Lit(">>|endobj|"); s.written := TRUE; RETURN
    END;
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
    | fitXYZ: LS.Append(b, " /XYZ "); LS.Int(b, t.llx); LS.Char(b, " ");
      LS.Int(b, t.ury); LS.Append(b, " null")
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

(* @LinkSource, @LinkDest and @URLLink, polout's own (PLAN.md, Phase
   14.1), where the C's PDF back end had nothing: the box llx .. ury is
   in the coordinates of the moment, as the back end is given it, and
   the name is a PDF name already (LoutPostScript.ConvertToPDFName).
   A destination is written into the catalogue's /Dests, as
   PostScript's pdfmark /DEST makes a named destination, and a source
   finds it by name, now or at the end *)
PROCEDURE LinkSource*(name: ARRAY OF CHAR; llx, lly, urx, ury: INTEGER);
  VAR s: Source;
BEGIN
  UserRect(llx, lly, urx, ury);
  s := NewSource(linkSource, Sub(name, 0, LS.Length(name)), llx, lly, urx,
    ury, fitXYZ);
  s.named := TRUE
END LinkSource;

PROCEDURE LinkDest*(name: ARRAY OF CHAR; llx, lly, urx, ury: INTEGER);
BEGIN
  UserRect(llx, lly, urx, ury);
  Begin;  (* NewTarget's page has its stream *)
  NewTarget(Sub(name, 0, LS.Length(name)), llx, lly, urx, ury, TRUE);
  targets.named := TRUE
END LinkDest;

(* @Bookmark, polout's own (decision 39): a bookmark whose
   destination is the top left of the box, its level and title as
   LoutOutline takes them; the outline is written at the end *)
PROCEDURE Bookmark*(level, title: ARRAY OF CHAR; llx, lly, urx, ury: INTEGER);
  VAR it: Outline.Item;
BEGIN
  UserRect(llx, lly, urx, ury);
  Begin;  (* as LinkDest: the page has its stream *)
  it := Outline.Add(bookmarks, level, title);
  it.page := pageObj; it.x := llx; it.y := ury
END Bookmark;

(* The document's outline, if it has bookmarks: its object, or 0 *)
PROCEDURE WriteOutline(): LONGINT;
  VAR root: LONGINT; it: Outline.Item; b: LS.Buffer;

  PROCEDURE Key(key: ARRAY OF CHAR; i: Outline.Item);
  BEGIN
    IF i # NIL THEN Lit(key); Ref(i.obj); Lit("|") END
  END Key;

BEGIN
  IF bookmarks.root.first = NIL THEN RETURN 0 END;
  root := New();
  it := bookmarks.root.first;
  WHILE it # NIL DO it.obj := New(); it := Outline.Next(it) END;
  it := bookmarks.root.first;
  WHILE it # NIL DO
    WriteObj(it.obj);
    LS.Clear(b); L(b, "<<|/Title ");
    Outline.TextString(b, it.title^); L(b, "|/Parent "); Put(b);
    IF it.parent = bookmarks.root THEN Ref(root) ELSE Ref(it.parent.obj) END;
    Lit("|");
    Key("/Prev ", it.prev); Key("/Next ", it.next);
    Key("/First ", it.first); Key("/Last ", it.last);
    LS.Clear(b);
    IF it.children > 0 THEN  (* closed: minus its children *)
      LS.Append(b, "/Count -"); U(b, it.children); L(b, "|")
    END;
    LS.Append(b, "/Dest ["); Put(b); Ref(it.page);
    LS.Clear(b); LS.Append(b, " /XYZ "); LS.Int(b, it.x); LS.Char(b, " ");
    LS.Int(b, it.y); L(b, " null ]|>>|endobj|"); Put(b);
    it := Outline.Next(it)
  END;
  WriteObj(root);
  Lit("<<|/Type /Outlines|");
  Key("/First ", bookmarks.root.first); Key("/Last ", bookmarks.root.last);
  LS.Clear(b); LS.Append(b, "/Count "); U(b, bookmarks.root.children);
  L(b, "|>>|endobj|"); Put(b);
  RETURN root
END WriteOutline;

(* url as it is: written as a PDF string, escaped *)
PROCEDURE LinkURL*(url: ARRAY OF CHAR; llx, lly, urx, ury: INTEGER);
  VAR s: Source; b: LS.Buffer; i: LONGINT;
BEGIN
  UserRect(llx, lly, urx, ury);
  LS.Clear(b); i := 0;
  WHILE url[i] # 0X DO
    IF (url[i] = "(") OR (url[i] = ")") OR (url[i] = 5CX) THEN
      LS.Char(b, 5CX)
    END;
    LS.Char(b, url[i]); INC(i)
  END;
  s := NewSource(linkURI, Sub(b.s^, 0, b.len), llx, lly, urx, ury, 0)
END LinkURL;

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

(* Document information s as a PDF string, in parentheses as the C
   wrote it. Under -8, s is UTF-8: if each of its characters is below
   256 it is written as their bytes, Latin-1, as the same document in
   Latin-1 without -8 writes it; else as UTF-16BE, with its byte order
   mark, which PDF takes for a text string beyond PDFDocEncoding *)
PROCEDURE InfoString(VAR b: LS.Buffer; VAR s: ARRAY OF CHAR);
  CONST hex = "0123456789ABCDEF";
  VAR i, k: LONGINT; r: Utf8.Rune; wide, ok: BOOLEAN; t: LS.Buffer;

  PROCEDURE H16(v: LONGINT);
  BEGIN
    LS.Char(b, hex[v DIV 4096 MOD 16]); LS.Char(b, hex[v DIV 256 MOD 16]);
    LS.Char(b, hex[v DIV 16 MOD 16]); LS.Char(b, hex[v MOD 16])
  END H16;

BEGIN
  IF ~Ch.utf8 THEN LS.Char(b, "("); LS.Append(b, s); LS.Char(b, ")"); RETURN END;
  (* the characters, and whether any is 256 or more; bytes that are
     not UTF-8 are kept as they are *)
  LS.Clear(t); wide := FALSE; ok := TRUE; i := 0;
  WHILE ok & (s[i] # 0X) DO
    IF s[i] < 80X THEN LS.Char(t, s[i]); INC(i)
    ELSIF Utf8.Decode(s, i, r) THEN
      IF r >= 256 THEN wide := TRUE ELSE LS.Char(t, CHR(r)) END
    ELSE ok := FALSE
    END
  END;
  IF ~ok THEN LS.Char(b, "("); LS.Append(b, s); LS.Char(b, ")")
  ELSIF ~wide THEN LS.Char(b, "("); LS.Append(b, t.s^); LS.Char(b, ")")
  ELSE
    LS.Append(b, "<FEFF"); i := 0;
    WHILE s[i] # 0X DO
      IF s[i] < 80X THEN H16(ORD(s[i])); INC(i)
      ELSE
        k := i; IF ~Utf8.Decode(s, i, r) THEN r := 0FFFDH; i := k + 1 END;
        IF r >= 10000H THEN
          DEC(r, 10000H); H16(0D800H + r DIV 1024); H16(0DC00H + r MOD 1024)
        ELSE H16(r)
        END
      END
    END;
    LS.Char(b, ">")
  END
END InfoString;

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

(* Images, polout's own (PLAN.md, Phase 14.1.4) *)

PROCEDURE FindImage(key: ARRAY OF CHAR): ImageEntry;
  VAR e: ImageEntry;
BEGIN
  e := images;
  WHILE (e # NIL) & ~LS.Equal(e.key^, key) DO e := e.next END;
  RETURN e
END FindImage;

(* KnownImage(key): whether the image of file key has been drawn
   before, so that it need not be read again *)
PROCEDURE KnownImage*(key: ARRAY OF CHAR): BOOLEAN;
  VAR e: ImageEntry;
BEGIN e := FindImage(key); RETURN (e # NIL) & ~e.isForm
END KnownImage;

(* KnownForm(key): whether gs's form of EPS file key has been drawn
   before, so that gs need not run again *)
PROCEDURE KnownForm*(key: ARRAY OF CHAR): BOOLEAN;
  VAR e: ImageEntry;
BEGIN e := FindImage(key); RETURN (e # NIL) & e.isForm
END KnownForm;

(* DrawImage(key, img, w, h): the image of file key, img (NIL if
   KnownImage(key)), drawn w by h from the origin of the moment *)
PROCEDURE DrawImage*(key: ARRAY OF CHAR; img: Img.Image; w, h: INTEGER);
  VAR e: ImageEntry; b: LS.Buffer;
BEGIN
  e := FindImage(key);
  IF e = NIL THEN
    ASSERT(img # NIL, Broken);
    NEW(e); e.key := LS.New(key);
    INC(imageCount);
    LS.Clear(b); LS.Append(b, "/Im"); U(b, imageCount); e.pdfName := LS.Result(b);
    e.obj := New();
    IF img.smask # NIL THEN e.smaskObj := New() ELSE e.smaskObj := 0 END;
    e.img := img; e.isForm := FALSE; e.form := NIL;
    IF img.version > version THEN version := img.version END;
    e.next := images; images := e
  END;
  e.onPage := TRUE; usesImages := TRUE;
  FlushBuffer;  (* a mark *)
  LS.Clear(b); L(b, "q|"); LS.Int(b, w); L(b, " 0 0 "); LS.Int(b, h); L(b, " 0 0 cm|");
  LS.Append(b, e.pdfName^); L(b, " Do|Q|");
  Write(b.s^)
END DrawImage;

(* DrawForm(key, f): gs's form of EPS file key, f (NIL if
   KnownForm(key)), drawn with its origin at f.x f.y from the origin of
   the moment (PLAN.md, Phase 14.2.5). Its objects are numbered now
   and written as an image's are. *)
PROCEDURE DrawForm*(key: ARRAY OF CHAR; f: Form.Form);
  VAR e: ImageEntry; b: LS.Buffer; i: LONGINT;
BEGIN
  e := FindImage(key);
  IF e = NIL THEN
    ASSERT(f # NIL, Broken);
    NEW(e); e.key := LS.New(key);
    INC(imageCount);
    LS.Clear(b); LS.Append(b, "/Im"); U(b, imageCount); e.pdfName := LS.Result(b);
    e.obj := New(); e.smaskObj := 0; e.img := NIL;
    e.isForm := TRUE; e.form := f; e.x := f.x; e.y := f.y;
    FOR i := 0 TO f.count - 1 DO Form.Map(f, i, New()) END;
    IF f.version > version THEN version := f.version END;
    e.next := images; images := e
  END;
  ASSERT(e.isForm, Broken);
  e.onPage := TRUE; usesImages := TRUE;
  FlushBuffer;  (* a mark *)
  LS.Clear(b); L(b, "q|1 0 0 1 "); LS.Fixed(b, e.x, 4); LS.Char(b, " "); LS.Fixed(b, e.y, 4);
  L(b, " cm|");
  LS.Append(b, e.pdfName^); L(b, " Do|Q|");
  Write(b.s^)
END DrawForm;

(* gs's form f, as object n, and the objects it refers to *)
PROCEDURE WriteFormObjs(n: LONGINT; f: Form.Form);
  VAR b: LS.Buffer; i, pos, len: LONGINT;
BEGIN
  FOR i := 0 TO f.count - 1 DO
    Form.Object(f, i, b, pos, len);
    WriteObj(Form.Number(f, i)); Put(b);
    IF len >= 0 THEN
      Lit("|stream|"); LoutIO.Bytes(out, f.pdf^, pos, len); INC(count, len);
      Lit("|endstream")
    END;
    Lit("|endobj|")
  END;
  Form.Head(f, b);
  WriteObj(n); Put(b);
  Lit("|stream|"); LoutIO.Bytes(out, f.pdf^, f.dataPos, f.dataLen);
  INC(count, f.dataLen);
  Lit("|endstream|endobj|")
END WriteFormObjs;

(* An image XObject, as object n; smask the object of its soft mask,
   or 0 *)
PROCEDURE WriteImageObj(n: LONGINT; img: Img.Image; smask: LONGINT);
  VAR b: LS.Buffer;
BEGIN
  WriteObj(n);
  LS.Clear(b);
  L(b, "<<|/Type /XObject|/Subtype /Image|/Width "); U(b, img.width);
  L(b, "|/Height "); U(b, img.height);
  L(b, "|/ColorSpace "); LS.Append(b, img.colorSpace^);
  L(b, "|/BitsPerComponent "); U(b, img.bits);
  IF img.filter # "" THEN L(b, "|/Filter "); LS.Append(b, img.filter) END;
  IF img.parms[0] # 0X THEN L(b, "|/DecodeParms "); LS.Append(b, img.parms^) END;
  IF img.decode[0] # 0X THEN L(b, "|/Decode "); LS.Append(b, img.decode^) END;
  Put(b);
  IF smask # 0 THEN Lit("|/SMask "); Ref(smask) END;
  LS.Clear(b); L(b, "|/Length "); U(b, img.len); L(b, "|>>|stream|"); Put(b);
  LoutIO.Bytes(out, img.data^, 0, img.len); INC(count, img.len);
  Lit("|endstream|endobj|")
END WriteImageObj;

(* The images first drawn on this page, written *)
PROCEDURE WriteImages;
  VAR e: ImageEntry;
BEGIN
  e := images;
  WHILE e # NIL DO
    IF e.onPage & (e.form # NIL) THEN
      WriteFormObjs(e.obj, e.form);
      e.form := NIL  (* gs's file no longer needed *)
    ELSIF e.onPage & (e.img # NIL) THEN
      IF e.smaskObj # 0 THEN WriteImageObj(e.smaskObj, e.img.smask, 0) END;
      WriteImageObj(e.obj, e.img, e.smaskObj);
      e.img := NIL  (* its data no longer needed *)
    END;
    e := e.next
  END
END WriteImages;

(* Patterns *)

(* r with up to six decimals, as few as it needs *)
PROCEDURE Num(VAR b: LS.Buffer; r: REAL);
  VAR t: LS.Buffer; i: LONGINT;
BEGIN
  LS.Clear(t); LS.Fixed(t, r, 6);
  i := t.len;
  WHILE t.s[i - 1] = "0" DO DEC(i) END;
  IF t.s[i - 1] = "." THEN DEC(i) END;
  t.s[i] := 0X;
  IF (t.s[0] = "-") & (t.s[1] = "0") & (t.s[2] = 0X) THEN t.s[0] := "0"; t.s[1] := 0X END;
  LS.Append(b, t.s^)
END Num;

PROCEDURE SamePattern(e: PatternEntry; p: Pattern; VAR m: ARRAY OF REAL): BOOLEAN;
  VAR i: INTEGER; q: Pattern;
  PROCEDURE Same(a, b: LS.String): BOOLEAN;
  BEGIN RETURN (a = NIL) & (b = NIL) OR (a # NIL) & (b # NIL) & LS.Equal(a^, b^)
  END Same;
BEGIN
  q := e.pat;
  IF (q # p) & ((q.paintType # p.paintType) OR (q.xStep # p.xStep)
      OR (q.yStep # p.yStep) OR ~Same(q.content, p.content)
      OR ~Same(q.font, p.font)) THEN RETURN FALSE
  END;
  FOR i := 0 TO 3 DO IF q.bbox[i] # p.bbox[i] THEN RETURN FALSE END END;
  FOR i := 0 TO 5 DO IF e.m[i] # m[i] THEN RETURN FALSE END END;
  RETURN TRUE
END SamePattern;

(* SetPattern(p, space, comps, n): pattern p the colour for filling
   and stroking, as it is set now; if it is uncoloured, in the colour
   whose n components, of colour space space (gray, rgb or cmyk), are
   comps *)
PROCEDURE SetPattern*(p: Pattern; space: INTEGER; VAR comps: ARRAY OF REAL;
    n: INTEGER);
  VAR e: PatternEntry; m: ARRAY 6 OF REAL; b, c: LS.Buffer; i: INTEGER;
BEGIN
  (* p's matrix, then the ctm, as makepattern takes the CTM *)
  m[0] := Affine(p.matrix[0], ctm[0], p.matrix[1], ctm[2], 0);
  m[1] := Affine(p.matrix[0], ctm[1], p.matrix[1], ctm[3], 0);
  m[2] := Affine(p.matrix[2], ctm[0], p.matrix[3], ctm[2], 0);
  m[3] := Affine(p.matrix[2], ctm[1], p.matrix[3], ctm[3], 0);
  m[4] := Affine(p.matrix[4], ctm[0], p.matrix[5], ctm[2], ctm[4]);
  m[5] := Affine(p.matrix[4], ctm[1], p.matrix[5], ctm[3], ctm[5]);
  e := patterns;
  WHILE (e # NIL) & ~SamePattern(e, p, m) DO e := e.next END;
  IF e = NIL THEN
    NEW(e); e.pat := p; e.m := m;
    INC(patternCount);
    LS.Clear(b); LS.Append(b, "/P"); U(b, patternCount); e.pdfName := LS.Result(b);
    e.obj := New(); e.written := FALSE;
    e.next := patterns; patterns := e
  END;
  e.onPage := TRUE; usesPatterns := TRUE;
  LS.Clear(b);
  IF p.paintType = 1 THEN
    LS.Append(b, "/Pattern cs "); LS.Append(b, e.pdfName^);
    LS.Append(b, " scn /Pattern CS "); LS.Append(b, e.pdfName^); LS.Append(b, " SCN ")
  ELSE
    INCL(spaces, space);
    LS.Clear(c);
    FOR i := 0 TO n - 1 DO Num(c, comps[i]); LS.Char(c, " ") END;
    LS.Append(c, e.pdfName^);
    CASE space OF
    | gray: LS.Append(b, "/PCSg")
    | rgb: LS.Append(b, "/PCSrgb")
    | cmyk: LS.Append(b, "/PCScmyk")
    END;
    LS.Append(b, " cs "); LS.Append(b, c.s^); LS.Append(b, " scn ");
    CASE space OF
    | gray: LS.Append(b, "/PCSg")
    | rgb: LS.Append(b, "/PCSrgb")
    | cmyk: LS.Append(b, "/PCScmyk")
    END;
    LS.Append(b, " CS "); LS.Append(b, c.s^); LS.Append(b, " SCN ")
  END;
  Write(b.s^)
END SetPattern;

(* The patterns first set on this page, written.  A pattern's font
   that polout does not embed is a font dictionary of its own object,
   not one direct in the pattern's resources: poppler takes a direct
   font for an object it cannot find, and its pdffonts and pdftotext
   then report "xref num ... not found" and rebuild the file's cross
   references (polout bug 6) *)
PROCEDURE WritePatterns;
  VAR e: PatternEntry; b: LS.Buffer; i: INTEGER; p: Pattern;
    data: LoutDeflate.Bytes; len, fobj: LONGINT; fe: FontEntry;
BEGIN
  e := patterns;
  WHILE e # NIL DO
    IF e.onPage & ~e.written THEN
      p := e.pat;
      WriteObj(e.obj);
      LS.Clear(b);
      L(b, "<<|/Type /Pattern|/PatternType 1|/PaintType "); LS.Int(b, p.paintType);
      L(b, "|/TilingType 1|/BBox [");
      FOR i := 0 TO 3 DO LS.Char(b, " "); Num(b, p.bbox[i]) END;
      L(b, " ]|/XStep "); Num(b, p.xStep); L(b, "|/YStep "); Num(b, p.yStep);
      L(b, "|/Matrix [");
      FOR i := 0 TO 5 DO LS.Char(b, " "); Num(b, e.m[i]) END;
      L(b, " ]|/Resources << ");
      fobj := 0;
      IF p.font # NIL THEN
        fe := ByName(p.font^);
        IF (fe # NIL) & (fe.embed # NIL) THEN
          IF fe.embed.obj = 0 THEN fe.embed.obj := New() END;
          L(b, "/Font << /F1 "); U(b, fe.embed.obj); L(b, " 0 R >> ")
        ELSE
          fobj := New();
          L(b, "/Font << /F1 "); U(b, fobj); L(b, " 0 R >> ")
        END
      END;
      L(b, ">>|");
      IF compressing THEN
        LoutDeflate.Deflate(p.content^, LS.Length(p.content^), data, len);
        L(b, "/Filter /FlateDecode|")
      ELSE len := LS.Length(p.content^)
      END;
      L(b, "/Length "); U(b, len); L(b, "|>>|stream|"); Put(b);
      IF compressing THEN LoutIO.Bytes(out, data^, 0, len); INC(count, len)
      ELSE Raw(p.content^)
      END;
      Lit("|endstream|endobj|");
      IF fobj # 0 THEN
        WriteObj(fobj);
        LS.Clear(b);
        L(b, "<< /Type /Font /Subtype /Type1 /BaseFont /");
        LS.Append(b, p.font^); L(b, " >>|endobj|"); Put(b)
      END;
      e.written := TRUE
    END;
    e := e.next
  END
END WritePatterns;

(* EvalExpr(s, pos, v): the value v of the expression of @Graphic's
   keywords at s[pos], such as __mul(__pt, 2), pos moved past it *)
PROCEDURE EvalExpr*(VAR s: ARRAY OF CHAR; VAR pos: LONGINT; VAR v: REAL);
BEGIN Eval(s, pos, v)
END EvalExpr;

(* Pages *)

(* PDFPage_Init(scale, lineWidth): a new page *)
PROCEDURE PageInit*(scale: REAL; lw: INTEGER);
  VAR e: FontEntry; im: ImageEntry; pe: PatternEntry;
BEGIN
  usesFonts := FALSE; hasText := FALSE; hasGraphics := FALSE;
  usesImages := FALSE; usesPatterns := FALSE; spaces := {};
  contents := 0; lengthObj := 0; start := 0;
  hScale := scale; vScale := scale;
  hOrigin := 0; vOrigin := 0;
  ctm[0] := scale; ctm[1] := 0; ctm[2] := 0; ctm[3] := scale;
  ctm[4] := 0; ctm[5] := 0;
  lineWidth := lw;
  vars[xsize] := 0; vars[ysize] := 0; vars[xmark] := 0; vars[ymark] := 0;
  units[loutf] := 0; units[loutv] := 0; units[louts] := 0;
  etPending := FALSE; tjPending := FALSE; valid := FALSE;
  e := fonts; WHILE e # NIL DO e.inUse := FALSE; e := e.next END;
  im := images; WHILE im # NIL DO im.onPage := FALSE; im := im.next END;
  pe := patterns; WHILE pe # NIL DO pe.onPage := FALSE; pe := pe.next END;
  originTop := 0; markTop := 0;
  LS.Clear(buffer);
  buffering := TRUE;  (* so as to drop the whole stream, if it can be *)
  INC(pageCount);
  pageObj := New()
END PageInit;

(* PDFPage_Cleanup: the page's stream, fonts, annotations and object *)
PROCEDURE PageCleanup*;
  VAR len: LONGINT; e: FontEntry; s, prev, next: Source; hasAnnot: BOOLEAN;
    b: LS.Buffer; p: Longs; i: LONGINT; im: ImageEntry; pe: PatternEntry;
    res: BOOLEAN;
BEGIN
  hasAnnot := FALSE;
  ASSERT(originTop = 0, Broken);
  IF contents # 0 THEN
    len := End();
    WriteObj(lengthObj);
    LS.Clear(b); U(b, len); L(b, "|endobj|"); Put(b);
    e := fonts; WHILE e # NIL DO WriteFontResource(e); e := e.next END;
    WriteImages; WritePatterns
  END;

  s := sources;
  WHILE s # NIL DO
    IF s.page = pageObj THEN
      hasAnnot := TRUE;
      (* a @LinkSource's destination may have come later on its page *)
      IF s.named & (s.target = NIL) THEN
        s.target := FindTarget(s.name^);
        IF s.target # NIL THEN s.name := NIL END
      END;
      IF ~s.named OR (s.target # NIL) THEN WriteSource(s) END
    END;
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
  res := usesFonts OR hasText OR hasGraphics OR usesImages OR usesPatterns;
  IF res THEN Lit("/Resources|<<|") END;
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
  IF usesImages THEN
    Lit("/XObject <<");
    im := images;
    WHILE im # NIL DO
      IF im.onPage THEN
        LS.Clear(b); LS.Char(b, " "); LS.Append(b, im.pdfName^); LS.Char(b, " ");
        Put(b); Ref(im.obj)
      END;
      im := im.next
    END;
    Lit(" >>|")
  END;
  IF usesPatterns THEN
    Lit("/ColorSpace <<");
    IF gray IN spaces THEN Lit(" /PCSg [/Pattern /DeviceGray]") END;
    IF rgb IN spaces THEN Lit(" /PCSrgb [/Pattern /DeviceRGB]") END;
    IF cmyk IN spaces THEN Lit(" /PCScmyk [/Pattern /DeviceCMYK]") END;
    Lit(" >>|/Pattern <<");
    pe := patterns;
    WHILE pe # NIL DO
      IF pe.onPage THEN
        LS.Clear(b); LS.Char(b, " "); LS.Append(b, pe.pdfName^); LS.Char(b, " ");
        Put(b); Ref(pe.obj)
      END;
      pe := pe.next
    END;
    Lit(" >>|")
  END;
  IF hasText OR hasGraphics OR usesImages THEN
    Lit("/ProcSet [ /PDF");
    IF hasText THEN Lit(" /Text") END;
    IF usesImages THEN Lit(" /ImageB /ImageC /ImageI") END;
    Lit(" ]|")
  END;
  IF res THEN Lit(">>|") END;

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
  fonts := NIL; encodings := NIL; descriptors := NIL;
  current := NIL; embeds := NIL;
  images := NIL; imageCount := 0; version := 2;
  patterns := NIL; patternCount := 0;
  pageCount := 0; NEW(pages, 64);
  pagesRoot := New();
  hBound := h; vBound := v;
  FOR i := 0 TO 3 DO docInfo[i] := NIL END;
  targets := NIL; sources := NIL; hasExported := FALSE;
  Outline.Init(bookmarks);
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

(* Embedded fonts *)

(* The Unicode of glyph name n, as UTF-16 in hex, appended to b: a
   ligature's name ("f_f_i") gives each of its parts', a suffix
   (".sc", ".alt") is dropped, as the Adobe Glyph List specification
   says; FALSE if a part has none *)
PROCEDURE UnicodeHex(VAR b: LS.Buffer; n: ARRAY OF CHAR): BOOLEAN;
  VAR part: ARRAY 64 OF CHAR; i, j, v, w: LONGINT; any: BOOLEAN;

  PROCEDURE Hex4(v: LONGINT);
    VAR k: INTEGER; d: LONGINT;
  BEGIN
    FOR k := 3 TO 0 BY -1 DO
      d := ASH(v, -4 * k) MOD 16;
      IF d < 10 THEN LS.Char(b, CHR(ORD("0") + d))
      ELSE LS.Char(b, CHR(ORD("A") + d - 10))
      END
    END
  END Hex4;

BEGIN
  i := 0; WHILE (i < LEN(n)) & (n[i] # 0X) & (n[i] # ".") DO INC(i) END;
  IF i = 0 THEN RETURN FALSE END;
  n[i] := 0X;
  i := 0; any := FALSE;
  LOOP
    j := 0;
    WHILE (n[i] # 0X) & (n[i] # "_") DO
      IF j < LEN(part) - 1 THEN part[j] := n[i]; INC(j) END;
      INC(i)
    END;
    part[j] := 0X;
    v := OT.NameUnicode(part);
    IF v < 0 THEN RETURN FALSE END;
    IF v >= 10000H THEN
      w := v - 10000H;
      Hex4(0D800H + w DIV 400H); Hex4(0DC00H + w MOD 400H)
    ELSE Hex4(v)
    END;
    any := TRUE;
    IF n[i] = 0X THEN EXIT END;
    INC(i)
  END;
  RETURN any
END UnicodeHex;

PROCEDURE GidHex(VAR b: LS.Buffer; g: LONGINT);
  CONST digits = "0123456789ABCDEF";
  VAR d: ARRAY 17 OF CHAR; k: INTEGER;
BEGIN
  d := digits;
  FOR k := 3 TO 0 BY -1 DO LS.Char(b, d[ASH(g, -4 * k) MOD 16]) END
END GidHex;

(* A stream object n of the bytes data[0 .. len-1], compressed if the
   file is, its dictionary's other entries extra *)
PROCEDURE WriteStreamObj(n: LONGINT; VAR data: ARRAY OF CHAR; len: LONGINT;
                         extra: ARRAY OF CHAR);
  VAR b: LS.Buffer; z: LoutDeflate.Bytes; zlen: LONGINT;
BEGIN
  WriteObj(n);
  LS.Clear(b); L(b, "<< "); L(b, extra);
  IF compressing THEN
    LoutDeflate.Deflate(data, len, z, zlen);
    L(b, "/Filter /FlateDecode ")
  ELSE zlen := len
  END;
  L(b, "/Length "); U(b, zlen); L(b, " >>|stream|"); Put(b);
  IF compressing THEN LoutIO.Bytes(out, z^, 0, zlen)
  ELSE LoutIO.Bytes(out, data, 0, len)
  END;
  INC(count, zlen);
  Lit("|endstream|endobj|")
END WriteStreamObj;

(* The ToUnicode CMap of m, from its glyphs' names, as object n *)
PROCEDURE WriteToUnicode(m: Embed; n: LONGINT);
  VAR b, u, all: LS.Buffer; g, k, lines: LONGINT;
BEGIN
  LS.Clear(all);
  L(all, "/CIDInit /ProcSet findresource begin|12 dict begin|begincmap|");
  L(all, "/CIDSystemInfo << /Registry (Adobe) /Ordering (UCS) /Supplement 0 >> def|");
  L(all, "/CMapName /Adobe-Identity-UCS def|/CMapType 2 def|");
  L(all, "1 begincodespacerange|<0000> <FFFF>|endcodespacerange|");
  (* a block holds at most 100 *)
  LS.Clear(b); k := 0;
  FOR g := 1 TO LEN(m.used^) - 1 DO
    LS.Clear(u);
    IF m.used[g] & (m.names[g] # NIL) & UnicodeHex(u, m.names[g]^) THEN
      LS.Char(b, "<"); GidHex(b, g); L(b, "> <"); LS.Append(b, u.s^); L(b, ">|");
      INC(k);
      IF k = 100 THEN
        U(all, k); L(all, " beginbfchar|"); LS.Append(all, b.s^); L(all, "endbfchar|");
        LS.Clear(b); k := 0
      END
    END
  END;
  IF k > 0 THEN
    U(all, k); L(all, " beginbfchar|"); LS.Append(all, b.s^); L(all, "endbfchar|")
  END;
  L(all, "endcmap|CMapName currentdict /CMap defineresource pop|end|end|");
  lines := all.len;
  WriteStreamObj(n, all.s^, lines, "")
END WriteToUnicode;

(* m's Type0 font, CIDFont, descriptor, subset and ToUnicode CMap. A
   TrueType font is a CIDFontType2 whose glyphs are its CIDs
   (/CIDToGIDMap /Identity); a CFF font a CIDFontType0, its program
   FontFile3's CIDFontType0C, of PDF 1.3 *)
PROCEDURE WriteEmbed(m: Embed);
  CONST fixedPitch = 1; symbolic = 4; nonsymbolic = 32; italic = 64;
  VAR b: LS.Buffer; f: OT.Font; i: FontInfo; keep: Cff.Used;
    tag: ARRAY 8 OF CHAR; name: LS.Buffer; data: OT.Bytes;
    g, len, flags, cid, desc, file, tu, k, run: LONGINT;
    ok, cff: BOOLEAN; why: ARRAY 256 OF CHAR;
BEGIN
  f := m.info.open; i := m.info;
  cff := f.outlines = OT.cff;
  NEW(keep, LEN(m.used^));
  FOR g := 0 TO LEN(keep^) - 1 DO keep[g] := m.used[g] END;
  Subset.Tag(f, f.psName, keep, tag);
  LS.Clear(name); LS.Append(name, tag); LS.Char(name, "+"); LS.Append(name, m.actual^);
  ok := Subset.Subset(f, keep, name.s^, NIL, data, len, why);
  IF ~ok THEN
    LoutDiag.Begin(50, 12, "font %s not embedded in PDF (%s)", LoutDiag.warn,
      LoutDiag.none);
    LoutDiag.S(m.actual^); LoutDiag.S(why); LoutDiag.End;
    (* named as the font, which a viewer may have *)
    LS.Clear(name); LS.Append(name, m.actual^)
  END;
  IF cff & (version < 3) THEN version := 3 END;
  cid := New(); desc := New(); tu := New();
  IF ok THEN file := New() ELSE file := 0 END;

  WriteObj(m.obj);
  LS.Clear(b); L(b, "<<|/Type /Font|/Subtype /Type0|/BaseFont /");
  LS.Append(b, name.s^); L(b, "|/Encoding /Identity-H|/DescendantFonts [ ");
  U(b, cid); L(b, " 0 R ]|/ToUnicode "); U(b, tu); L(b, " 0 R|>>|endobj|");
  Put(b);

  WriteObj(cid);
  LS.Clear(b); L(b, "<<|/Type /Font|/Subtype ");
  IF cff THEN L(b, "/CIDFontType0") ELSE L(b, "/CIDFontType2") END;
  L(b, "|/BaseFont /"); LS.Append(b, name.s^);
  L(b, "|/CIDSystemInfo << /Registry (Adobe) /Ordering (Identity) /Supplement 0 >>");
  L(b, "|/FontDescriptor "); U(b, desc); L(b, " 0 R");
  IF ~cff THEN L(b, "|/CIDToGIDMap /Identity") END;
  (* each used glyph's width, its run of neighbours in one array *)
  L(b, "|/W ["); Put(b);
  g := 1; k := 0;
  WHILE g < LEN(m.used^) DO
    IF m.used[g] THEN
      LS.Clear(b);
      IF k MOD 8 = 0 THEN L(b, "|") ELSE LS.Char(b, " ") END;
      U(b, g); L(b, " [");
      run := 0;
      WHILE (g < LEN(m.used^)) & m.used[g] DO
        IF run > 0 THEN LS.Char(b, " ") END;
        LS.Int(b, OT.Thousandths(f, OT.Advance(f, g), 0));
        INC(run); INC(g)
      END;
      LS.Char(b, "]"); Put(b); INC(k)
    ELSE INC(g)
    END
  END;
  Lit("|]|>>|endobj|");

  flags := 0;
  IF i.fixedPitch THEN INC(flags, fixedPitch) END;
  IF i.symbolic THEN INC(flags, symbolic) ELSE INC(flags, nonsymbolic) END;
  IF i.italicAngle # 0 THEN INC(flags, italic) END;
  WriteObj(desc);
  LS.Clear(b);
  L(b, "<<|/Type /FontDescriptor|/FontName /"); LS.Append(b, name.s^);
  L(b, "|/Flags "); LS.Int(b, flags);
  L(b, "|/FontBBox [");
  FOR k := 0 TO 3 DO
    IF k > 0 THEN LS.Char(b, " ") END; LS.Int(b, i.bbox[k])
  END;
  L(b, "]|/ItalicAngle "); RealNum(b, i.italicAngle);
  L(b, "|/Ascent "); LS.Int(b, i.ascent);
  L(b, "|/Descent "); LS.Int(b, i.descent);
  L(b, "|/CapHeight "); LS.Int(b, i.capHeight);
  L(b, "|/StemV "); LS.Int(b, i.stemV);
  IF file # 0 THEN
    IF cff THEN L(b, "|/FontFile3 ") ELSE L(b, "|/FontFile2 ") END;
    U(b, file); L(b, " 0 R")
  END;
  L(b, "|>>|endobj|");
  Put(b);

  IF file # 0 THEN
    LS.Clear(b);
    IF cff THEN L(b, "/Subtype /CIDFontType0C ")
    ELSE L(b, "/Length1 "); U(b, len); LS.Char(b, " ")
    END;
    WriteStreamObj(file, data^, len, b.s^)
  END;
  WriteToUnicode(m, tu)
END WriteEmbed;

(* Every embedded font a page used *)
PROCEDURE WriteEmbeds;
  VAR m: Embed;
BEGIN
  m := embeds;
  WHILE m # NIL DO
    IF m.obj # 0 THEN WriteEmbed(m) END;
    m := m.next
  END
END WriteEmbeds;

(* PDFFile_Cleanup: the links left, the pages, the catalogue, the
   document's information, the cross references and the trailer *)
PROCEDURE FileCleanup*;
  VAR s: Source; t: Target; dests, catalog, info, xref, outline: LONGINT;
    b: LS.Buffer;
BEGIN
  s := sources;
  WHILE s # NIL DO
    ASSERT(s.target = NIL, Broken);
    t := FindTarget(s.name^);
    IF t # NIL THEN s.target := t; WriteSource(s)
    ELSIF s.named THEN WriteSource(s)  (* LinkCheck warns of it *)
    END;
    s := s.next
  END;

  WritePages;
  WriteEmbeds;

  dests := 0;
  IF hasExported THEN
    dests := WriteNewObj();
    Lit("<<|");
    t := targets;
    WHILE t # NIL DO
      IF t.export THEN
        LS.Clear(b); LS.Char(b, "/"); LS.Append(b, t.name^); LS.Append(b, " [ ");
        Put(b); Ref(t.page);
        IF t.named THEN
          LS.Clear(b); LS.Append(b, " /XYZ "); LS.Int(b, t.llx); LS.Char(b, " ");
          LS.Int(b, t.ury); L(b, " null ]|"); Put(b)
        ELSE Lit(" /XYZ null null null ]|")
        END
      END;
      t := t.next
    END;
    Lit(">>|endobj|")
  END;

  outline := WriteOutline();

  catalog := WriteNewObj();
  Lit("<<|/Type /Catalog|/Pages "); Ref(pagesRoot); Lit("|");
  IF hasExported THEN Lit("/Dests "); Ref(dests); Lit("|") END;
  IF outline # 0 THEN
    Lit("/Outlines "); Ref(outline); Lit("|/PageMode /UseOutlines|")
  END;
  IF version > 2 THEN
    (* an image needs a later PDF than the header's, written first *)
    LS.Clear(b); LS.Append(b, "/Version /1."); U(b, version); L(b, "|"); Put(b)
  END;
  Lit(">>|endobj|");

  info := WriteNewObj();
  LS.Clear(b);
  L(b, "<<|/Creator ("); LS.Append(b, C.Version); L(b, ")|/Producer (");
  LS.Append(b, C.Version); L(b, ")|/CreationDate (");
  Time.PDFDate(b); L(b, ")|");
  IF docInfo[author] # NIL THEN
    LS.Append(b, "/Author "); InfoString(b, docInfo[author]^); L(b, "|")
  END;
  IF docInfo[title] # NIL THEN
    LS.Append(b, "/Title "); InfoString(b, docInfo[title]^); L(b, "|")
  END;
  IF docInfo[subject] # NIL THEN
    LS.Append(b, "/Subject "); InfoString(b, docInfo[subject]^); L(b, "|")
  END;
  IF docInfo[keywords] # NIL THEN
    LS.Append(b, "/Keywords "); InfoString(b, docInfo[keywords]^); L(b, "|")
  END;
  L(b, ">>|endobj|");
  Put(b);

  xref := WriteXREF();

  LS.Clear(b); L(b, "trailer|<<|/Size "); U(b, nextObj); L(b, "|/Root "); Put(b);
  Ref(catalog); Lit("|/Info "); Ref(info);
  LS.Clear(b); L(b, " >>|startxref|"); U(b, xref); L(b, "|%%EOF|"); Put(b);

  s := sources;
  WHILE s # NIL DO
    IF (s.target = NIL) & ~s.named THEN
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
  NEW(origins, 64); NEW(ctms, 3 * 64); NEW(currents, 32); NEW(marks, 32);
  LS.Clear(buffer); LS.Clear(expr); LS.Clear(link);
  NEW(offset, 256); NEW(pages, 64)
END LoutPDFWriter.
