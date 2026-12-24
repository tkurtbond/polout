MODULE LoutFonts;
(* LoutFonts: fonts. @FontDef entries are read from the font databases
   as fonts are asked for, and their AFM files (and extra AFM files,
   which add characters and composites) are read for metrics,
   ligatures, composite characters and kerning. Every size of every
   face used has its own font number. Words are measured here, and set
   in small capitals.

   A @FontDef whose @Metrics ends in .otf or .ttf names an OpenType or
   TrueType font file instead (decision 24, PLAN.md 14.3.4), polout's
   own: ReadOpenType reads it through OpenType, which is given the
   file's bytes, and enters what an AFM file of it would give, by the
   rules PLAN.md 14.3.4 lists (tools/mkafm writes such an AFM file for
   the reference, and tools/otfref compares the two). Each code of the
   @Mapping gets the glyph its name finds; the gid table (OpenFont) is
   kept for the back ends, which embed the font. Its new messages are
   37.71, 37.72 and 37.74.

   Each sized font is a Font, an abstract type: its metrics, ligatures,
   kerning and composite characters are got through its methods, so
   that OpenType and TrueType fonts may be added beside AfmFont, the
   AFM font (PLAN.md, Design). A font number is an index into a table
   of them; 0 is no font.

   The tree of families, faces and sizes is the C's, made of words
   (z37.c's comment draws it): fontRoot's children are the families,
   a family's are its faces, and a face's are its PostScript name, its
   AFM file name (whose child is the extra AFM file name, if any), and
   then its sizes, each a word naming the font in PostScript, holding
   its number, size, half x-height, bounding box and space width.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z37.c
   (FontInit, ReadCharMetrics, ReadCompositeMetrics, FontRead,
   FontChange, FontKernLength, FontWordSize, FontSize, FontHalfXHeight,
   FontMapping, FontName, FontFamily, FontFace, FontFamilyAndFace,
   FontPrintAll, FontPrintPageSetup, FontPrintPageResources,
   FontAdvanceCurrentPage, FontPageUsed, FontNeeded, FontGlyphHeight,
   FontGlyphWidth) and z38.c (DoWord, DoVShift, DoAddGap,
   MapSmallCaps), which is here rather than in LoutMaps because it
   needs the fonts, breaking the C's cycle between z37 and z38.

   Where this differs from the C (PLAN.md, upstream bugs 31 to 35):
   - the kerning tables grow as needed, and a kern pair's index into
     the kern sizes is an INTEGER, where the C's tables were too small
     by one for some files, its index was a byte that wrapped past 255
     sizes, and a StartKernPairs count of 0 or less wrote past its
     table of sizes;
   - the ligature table grows as needed, with no limit, where the C's
     could overflow through ends of ligature lists that it did not
     check, and held at most 507 entries (error 37.2, which polout
     does not give);
   - the metrics of characters a font does not have are 0, where the
     C's were never set;
   - @Mapping { - } (mapping 0) is a mapping with no characters, where
     the C crashed;
   - a font size with a syntax error when there is no font yet is
     error 37.48, where the C read font 0, which does not exist;
   - there are at most 65535 fonts (error 37.21), where the C's check
     came only at 102400, after its 16-bit font numbers had wrapped;
   - a ligature list in an AFM file that ends without ";" ends at the
     end of the line, where the C read on past it;
   - names, tags and words have no length limit, where the C copied
     them into fixed buffers (tags of 100 characters, kern pair names
     of 30, composite names of 100, words of 512);
   - a number that an AFM line lacks is 0, where the C used a value it
     had not set, or one left from an earlier line;
   - blank lines in an extra AFM file are skipped, where the C acted
     again on the line before.
   The C's other limits, which its messages give, are kept.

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

IMPORT D := LoutDiag, LoutIO, LS := LoutStrings, N := LoutNodes,
  L := LoutList, K := LoutKeywords, C := LoutCommand, F := LoutFiles,
  H := LoutHooks, P := LoutPredef, S := LoutSymbols, Maps := LoutMaps,
  Tidy := LoutTidy, ObjectIO := LoutObjectIO, Txt := LoutText,
  Gaps := LoutGaps,
  Libc := LoutLibc, OT := LoutOpenType, Ch := LoutChars, Utf8,
  G := LoutGlyphs, U := Unicode;

CONST
  broken = 105;    (* halt: the font tree is not as an operation needs *)
  abstract = 107;  (* halt: an abstract Font's operation *)
  maxChars = 256;  (* MAX_CHARS *)
  maxFont = 65535;  (* MAX_FONT *)
  szDft = 1000;    (* SZ_DFT: the size of a font as read *)
  defaultXHeight = 500;  (* DEFAULT_XHEIGHT *)
  maxFamilyAndFace = 80;  (* FontFamilyAndFace's buffer *)
  initFonts = 100;  (* INIT_FINFO_SIZE *)

  (* MapSmallCaps' states *)
  init = 0; allNon = 1; allTrans = 2; mixedNon = 3; mixedTrans = 4;

TYPE
  Node = N.Node;
  IntArray = POINTER TO ARRAY OF INTEGER;
  Longs = POINTER TO ARRAY OF LONGINT;

  (* struct metrics: a character's size, relative to the font's half
     x-height, and how much its ink goes past its width when it ends a
     word *)
  Metrics* = RECORD
    up*, down*, left*, right*, lastAdjust*: INTEGER
  END;

  (* What a PDF font descriptor needs from the AFM file's header, in its
     units (PLAN.md, Phase 14.1.3): the C reads none of it but the
     bounding box. Missing values are filled in by FontRead. *)
  Descriptor* = RECORD
    bbox*: ARRAY 4 OF INTEGER;  (* FontBBox *)
    italicAngle*: REAL;
    ascent*, descent*, capHeight*, stemV*: INTEGER;
    fixedPitch*, symbolic*: BOOLEAN
  END;

  (* An OpenType or TrueType font file read in place of an AFM file
     (PLAN.md, Phase 14.3.4): the font, and the glyph of each code of
     the face's mapping, 0 if the code has none, for the back ends *)
  OpenFont* = POINTER TO OpenFontDesc;
  OpenFontDesc* = RECORD
    font-: OT.Font;
    gid-: ARRAY maxChars OF LONGINT;
    (* first[c]: the first code with c's glyph, which the ligature
       lists hold for every code with it; 0 if c has none *)
    first: ARRAY maxChars OF INTEGER
  END;

  (* FONT_INFO's fields that are not the AFM font's *)
  Font* = POINTER TO FontDesc;
  FontDesc* = RECORD
    table-: N.Word;  (* font_table: this size's record *)
    face-: N.Word;   (* original_face *)
    underlinePos-, underlineThick-: INTEGER;
    desc-: Descriptor;
    open-: OpenFont  (* NIL if the metrics are an AFM file's *)
  END;
  FontArray = POINTER TO ARRAY OF Font;

  (* a composite character's piece: COMPOSITE *)
  Piece = RECORD
    code: CHAR;
    x, y: INTEGER
  END;
  Pieces = POINTER TO ARRAY maxChars OF Piece;

  (* the kerning tables a face's sizes share: for each first
     character, 0 or the index in kc and kv of the second characters
     it kerns with, in decreasing order and ended by 0, and their kern
     sizes' indexes in each size's ks *)
  Kerns = POINTER TO KernsDesc;
  KernsDesc = RECORD
    kt: ARRAY maxChars OF INTEGER;
    kc, kv: IntArray
  END;

  (* Any glyph (Phase 14.5, decision 35): under -8, a face whose
     mapping is recoded can set any glyph its font has, through pages:
     faces polout makes, each with a mapping of its own (LoutMaps'
     page mappings), whose codes from 128 are given to characters as
     words need them. Extra is what a face's pages share, made when
     the face is read; the font's glyphs (src) are read the first time
     a word needs a page. *)
  Page = POINTER TO PageDesc;
  Extra = POINTER TO ExtraDesc;
  ExtraDesc = RECORD
    src: G.Source;      (* NIL until tried, or if it could not be read *)
    tried: BOOLEAN;
    afm: INTEGER;       (* the AFM file's number; 0 for OpenType *)
    open: OT.Font;      (* the OpenType font, or NIL *)
    xh2: INTEGER;       (* the face's half x-height, as read *)
    fixedPitch: BOOLEAN;
    base: N.Word;       (* the face *)
    pages, last: Page
  END;
  (* a page: its face, a child of the base's family, and its mapping;
     the glyph of each code, G.none if none; and for OpenType, the
     glyph ids the back ends read *)
  PageDesc = RECORD
    face: N.Word;
    map: INTEGER;
    glyph: ARRAY maxChars OF LONGINT;
    open: OpenFont;
    next: Page
  END;

  (* FONT_INFO's tables: metrics, lig, cmp and ks are this size's;
     composite and kerns are shared by the face's sizes *)
  AfmFont = POINTER TO AfmFontDesc;
  AfmFontDesc = RECORD (FontDesc)
    metrics: POINTER TO ARRAY maxChars OF Metrics;
    (* lig[ch] is 1 if ch is not in the font, 0 if it is and begins no
       ligature, and otherwise the start, less 256, of the lists of
       ligatures beginning with ch: each ch, the characters following,
       the ligature, 0; and a 0 after the last *)
    lig: IntArray;
    ligTop: INTEGER;
    composite: POINTER TO ARRAY maxChars OF INTEGER;  (* 0: not one *)
    cmp: Pieces;  (* from 1; each composite's pieces end with code 0X *)
    cmpTop: INTEGER;
    kerns: Kerns;
    ks: IntArray;  (* the kern sizes, from 1; ks[0] is their end; or NIL *)
    extra: Extra   (* NIL but for a face that may have pages *)
  END;

  (* a size of a page's face: its ligatures and kerns are the glyphs',
     from the font's source, not tables of codes *)
  PageFont = POINTER TO PageFontDesc;
  PageFontDesc = RECORD (AfmFontDesc)
    page: Page
  END;

  (* the back end's PrintPageSetupForFont and PrintPageResourceForFont *)
  PageSetupProc* = PROCEDURE (face: N.Word; page: INTEGER;
    psName, firstSize: ARRAY OF CHAR);
  PageResourceProc* = PROCEDURE (psName: ARRAY OF CHAR; first: BOOLEAN);
  (* EachFace's: a face, its PostScript name, its metrics file's name
     as @Metrics gives it, and its first size *)
  FaceProc* = PROCEDURE (face: N.Word; psName, metrics: ARRAY OF CHAR;
    f: Font);
  (* Needed's: TRUE if the back end supplies the font itself *)
  SuppliedProc* = PROCEDURE (psName: ARRAY OF CHAR): BOOLEAN;

VAR
  currPage-: INTEGER;  (* font_curr_page *)
  fonts: FontArray;  (* finfo, by font number *)
  count: INTEGER;      (* font_count *)
  seq: INTEGER;        (* font_seqnum *)
  fontRoot, fontUsed: Node;
  empty: LS.String;
  fcWord: N.Word;      (* MapSmallCaps' font_change_word *)
  fcLength: INTEGER;   (* and font_change_length *)

(* Font: the operations an abstract font does not have *)

(* Whether ch is in the font *)
PROCEDURE (f: Font) Known*(ch: CHAR): BOOLEAN;
BEGIN HALT(abstract); RETURN FALSE
END Known;

PROCEDURE (f: Font) GetMetrics*(ch: CHAR; VAR m: Metrics);
BEGIN HALT(abstract)
END GetMetrics;

(* ch, not in the font, given the metrics of from, and so in it *)
PROCEDURE (f: Font) Borrow*(ch, from: CHAR);
BEGIN HALT(abstract)
END Borrow;

(* Whether a ligature begins at s[p]: if so, code is its character and
   next is the index after the characters it replaces *)
PROCEDURE (f: Font) Ligature*(VAR s: ARRAY OF CHAR; p: LONGINT;
                              VAR next: LONGINT; VAR code: CHAR): BOOLEAN;
BEGIN HALT(abstract); RETURN FALSE
END Ligature;

(* Whether ch1 and ch2 are a kern pair, and if so, k its kern *)
PROCEDURE (f: Font) Kern*(ch1, ch2: CHAR; VAR k: INTEGER): BOOLEAN;
BEGIN HALT(abstract); RETURN FALSE
END Kern;

(* 0, or the index of the first of ch's pieces if it is a composite *)
PROCEDURE (f: Font) Composite*(ch: CHAR): INTEGER;
BEGIN HALT(abstract); RETURN 0
END Composite;

(* Piece i of a composite: its code, 0X after the last, and offsets *)
PROCEDURE (f: Font) Piece*(i: INTEGER; VAR code: CHAR; VAR x, y: INTEGER);
BEGIN HALT(abstract)
END Piece;

(* This font scaled from size old to size new *)
PROCEDURE (f: Font) Scaled(new, old: INTEGER): Font;
BEGIN HALT(abstract); RETURN NIL
END Scaled;

(* The C's (v * new) / old, in int, which truncates *)
PROCEDURE Scale(v, new, old: INTEGER): INTEGER;
  VAR q: LONGINT;
BEGIN
  q := LONG(v) * new;
  IF q >= 0 THEN q := q DIV old ELSE q := -((-q) DIV old) END;
  RETURN SHORT(q)
END Scale;

(* The C's a / b, b > 0, which truncates *)
PROCEDURE Quot(a, b: INTEGER): INTEGER;
BEGIN
  IF a >= 0 THEN RETURN a DIV b ELSE RETURN -((-a) DIV b) END
END Quot;

(* AfmFont *)

PROCEDURE (f: AfmFont) Known*(ch: CHAR): BOOLEAN;
BEGIN RETURN f.lig[ORD(ch)] # 1
END Known;

PROCEDURE (f: AfmFont) GetMetrics*(ch: CHAR; VAR m: Metrics);
BEGIN m := f.metrics[ORD(ch)]
END GetMetrics;

PROCEDURE (f: AfmFont) Borrow*(ch, from: CHAR);
BEGIN
  f.metrics[ORD(ch)] := f.metrics[ORD(from)]; f.lig[ORD(ch)] := 0
END Borrow;

(* lig[a], 0 past its end *)
PROCEDURE Lig(f: AfmFont; a: LONGINT): INTEGER;
BEGIN
  IF a < LEN(f.lig^) THEN RETURN f.lig[a] ELSE RETURN 0 END
END Lig;

(* ch as a ligature list holds it: for a font file, the first code
   with ch's glyph, since several codes may share one *)
PROCEDURE Listed(f: AfmFont; ch: CHAR): INTEGER;
BEGIN
  IF (f.open # NIL) & (f.open.first[ORD(ch)] > 0) THEN
    RETURN f.open.first[ORD(ch)]
  END;
  RETURN ORD(ch)
END Listed;

PROCEDURE (f: AfmFont) Ligature*(VAR s: ARRAY OF CHAR; p: LONGINT;
                                 VAR next: LONGINT; VAR code: CHAR): BOOLEAN;
  VAR a, b: LONGINT; c: INTEGER;
BEGIN
  c := ORD(s[p]);
  IF f.lig[c] <= 1 THEN RETURN FALSE END;
  a := f.lig[c] + maxChars;
  WHILE Lig(f, a) = c DO
    INC(a); b := p + 1;
    WHILE (Lig(f, a) = Listed(f, s[b])) & (Lig(f, a + 1) # 0) & (s[b] # 0X) DO
      INC(a); INC(b)
    END;
    IF Lig(f, a + 1) = 0 THEN
      code := CHR(Lig(f, a)); next := b; RETURN TRUE
    END;
    REPEAT INC(a) UNTIL Lig(f, a) = 0;
    INC(a)
  END;
  RETURN FALSE
END Ligature;

PROCEDURE (f: AfmFont) Kern*(ch1, ch2: CHAR; VAR k: INTEGER): BOOLEAN;
  VAR i, j: INTEGER;
BEGIN
  i := f.kerns.kt[ORD(ch1)];
  IF i > 0 THEN
    j := i;
    WHILE f.kerns.kc[j] > ORD(ch2) DO INC(j) END;
    IF f.kerns.kc[j] = ORD(ch2) THEN
      k := f.ks[f.kerns.kv[j]]; RETURN TRUE
    END
  END;
  RETURN FALSE
END Kern;

PROCEDURE (f: AfmFont) Composite*(ch: CHAR): INTEGER;
BEGIN RETURN f.composite[ORD(ch)]
END Composite;

PROCEDURE (f: AfmFont) Piece*(i: INTEGER; VAR code: CHAR; VAR x, y: INTEGER);
BEGIN code := f.cmp[i].code; x := f.cmp[i].x; y := f.cmp[i].y
END Piece;

(* FontChange's copy and scaling of the tables for a new size: lig is
   copied, as sharing it was a bug (the C, 25/06/13), composite and the
   kerning tables are shared *)
PROCEDURE ScaleInto(f, r: AfmFont; new, old: INTEGER);
  VAR i, klen: INTEGER; j: LONGINT; m: Metrics;
BEGIN
  NEW(r.lig, LEN(f.lig^));
  FOR j := 0 TO LEN(f.lig^) - 1 DO r.lig[j] := f.lig[j] END;
  r.ligTop := f.ligTop;
  NEW(r.metrics);
  FOR i := 0 TO maxChars - 1 DO
    IF r.lig[i] # 1 THEN
      m := f.metrics[i];
      r.metrics[i].left := Scale(m.left, new, old);
      r.metrics[i].right := Scale(m.right, new, old);
      r.metrics[i].down := Scale(m.down, new, old);
      r.metrics[i].up := Scale(m.up, new, old);
      r.metrics[i].lastAdjust := Scale(m.lastAdjust, new, old)
    ELSE
      r.metrics[i].left := 0; r.metrics[i].right := 0;
      r.metrics[i].down := 0; r.metrics[i].up := 0;
      r.metrics[i].lastAdjust := 0
    END
  END;
  r.composite := f.composite; r.cmpTop := f.cmpTop;
  NEW(r.cmp);
  FOR i := 0 TO maxChars - 1 DO
    r.cmp[i].code := 0X; r.cmp[i].x := 0; r.cmp[i].y := 0
  END;
  FOR i := 1 TO f.cmpTop - 1 DO  (* position 0 is unused *)
    r.cmp[i].code := f.cmp[i].code;
    IF r.cmp[i].code # 0X THEN
      r.cmp[i].x := Scale(f.cmp[i].x, new, old);
      r.cmp[i].y := Scale(f.cmp[i].y, new, old)
    END
  END;
  r.kerns := f.kerns; r.desc := f.desc; r.open := f.open;
  IF f.ks # NIL THEN
    klen := f.ks[0];
    IF klen < 1 THEN NEW(r.ks, 1) ELSE NEW(r.ks, klen) END;
    r.ks[0] := klen;
    FOR i := 1 TO klen - 1 DO r.ks[i] := Scale(f.ks[i], new, old) END
  ELSE r.ks := NIL
  END;
  r.extra := f.extra
END ScaleInto;

PROCEDURE (f: AfmFont) Scaled(new, old: INTEGER): Font;
  VAR r: AfmFont;
BEGIN NEW(r); ScaleInto(f, r, new, old); RETURN r
END Scaled;

(* PageFont *)

PROCEDURE (f: PageFont) Scaled(new, old: INTEGER): Font;
  VAR r: PageFont;
BEGIN NEW(r); ScaleInto(f, r, new, old); r.page := f.page; RETURN r
END Scaled;

(* The code of glyph g in page pg, 0X if it has none *)
PROCEDURE CodeOf(pg: Page; g: LONGINT): CHAR;
  VAR c: INTEGER;
BEGIN
  FOR c := 1 TO maxChars - 1 DO
    IF pg.glyph[c] = g THEN RETURN CHR(c) END
  END;
  RETURN 0X
END CodeOf;

(* The font's ligatures, as the glyphs': one whose glyph has no code in
   the page is not made *)
PROCEDURE (f: PageFont) Ligature*(VAR s: ARRAY OF CHAR; p: LONGINT;
                                  VAR next: LONGINT; VAR code: CHAR): BOOLEAN;
  VAR l: G.Ligature; g: LONGINT; i: INTEGER; c, d: CHAR; ok: BOOLEAN;
BEGIN
  IF (C.backEnd = C.plain) OR (f.extra.src = NIL) THEN RETURN FALSE END;
  g := f.page.glyph[ORD(s[p])];
  IF g = G.none THEN RETURN FALSE END;
  l := f.extra.src.Ligatures(g);
  WHILE l # NIL DO
    c := CodeOf(f.page, l.lig);
    IF c # 0X THEN
      ok := TRUE; i := 1;
      WHILE ok & (i < l.n) DO
        d := s[p + i];
        ok := (d # 0X) & (f.page.glyph[ORD(d)] = l.c[i]);
        INC(i)
      END;
      IF ok THEN code := c; next := p + l.n; RETURN TRUE END
    END;
    l := l.next
  END;
  RETURN FALSE
END Ligature;

(* The font's kerns, as the glyphs', in thousandths at the first size *)
PROCEDURE (f: PageFont) Kern*(ch1, ch2: CHAR; VAR k: INTEGER): BOOLEAN;
  VAR g1, g2: LONGINT; v: INTEGER;
BEGIN
  IF ~C.kern OR (C.backEnd = C.plain) OR (f.extra.src = NIL) THEN
    RETURN FALSE
  END;
  g1 := f.page.glyph[ORD(ch1)]; g2 := f.page.glyph[ORD(ch2)];
  IF (g1 = G.none) OR (g2 = G.none) THEN RETURN FALSE END;
  v := f.extra.src.Kern(g1, g2);
  IF v = 0 THEN RETURN FALSE END;
  k := Scale(v, f.table.fontSize, szDft);
  RETURN TRUE
END Kern;

(* a[i] := v, a grown as needed *)
PROCEDURE Put(VAR a: IntArray; i, v: INTEGER);
  VAR b: IntArray; j, n: LONGINT;
BEGIN
  IF a = NIL THEN
    n := 16; WHILE n <= i DO n := 2 * n END;
    NEW(a, n); FOR j := 0 TO n - 1 DO a[j] := 0 END
  ELSIF i >= LEN(a^) THEN
    n := LEN(a^); WHILE n <= i DO n := 2 * n END;
    NEW(b, n);
    FOR j := 0 TO LEN(a^) - 1 DO b[j] := a[j] END;
    FOR j := LEN(a^) TO n - 1 DO b[j] := 0 END;
    a := b
  END;
  a[i] := v
END Put;

PROCEDURE AppendLig(f: AfmFont; v: INTEGER);
BEGIN Put(f.lig, f.ligTop, v); INC(f.ligTop)
END AppendLig;

(* The font table *)

(* finfo[fnum]: the font numbered fnum, 1 to the number of fonts *)
PROCEDURE Get*(fnum: INTEGER): Font;
BEGIN
  ASSERT((fnum >= 1) & (fnum <= count), broken);
  RETURN fonts[fnum]
END Get;

PROCEDURE Add(f: Font);
  VAR new: FontArray; i: LONGINT;
BEGIN
  IF count >= LEN(fonts^) THEN
    NEW(new, 2 * LEN(fonts^));
    FOR i := 0 TO LEN(fonts^) - 1 DO new[i] := fonts[i] END;
    FOR i := LEN(fonts^) TO LEN(new^) - 1 DO new[i] := NIL END;
    fonts := new
  END;
  fonts[count] := f
END Add;

(* Reading AFM files: the C's sscanf *)

PROCEDURE IsSpace(c: CHAR): BOOLEAN;
BEGIN RETURN (c = " ") OR (c >= 9X) & (c <= 0DX)
END IsSpace;

(* sscanf's %s at s[i]: white space is skipped, and the characters up
   to the next put in t; i is moved past them. If there are none, t is
   not changed, as the C's buffer is not. *)
PROCEDURE Token(VAR s: ARRAY OF CHAR; VAR i: LONGINT; VAR t: LS.Buffer): BOOLEAN;
BEGIN
  WHILE IsSpace(s[i]) DO INC(i) END;
  IF s[i] = 0X THEN RETURN FALSE END;
  LS.Clear(t);
  WHILE (s[i] # 0X) & ~IsSpace(s[i]) DO LS.Char(t, s[i]); INC(i) END;
  RETURN TRUE
END Token;

(* The literal part of a sscanf format at s[i]: each character must be
   there, but a space matches any white space, or none; i is moved past *)
PROCEDURE Literal(VAR s: ARRAY OF CHAR; VAR i: LONGINT;
                  lit: ARRAY OF CHAR): BOOLEAN;
  VAR j: LONGINT;
BEGIN
  j := 0;
  WHILE lit[j] # 0X DO
    IF lit[j] = " " THEN
      WHILE IsSpace(s[i]) DO INC(i) END
    ELSIF s[i] = lit[j] THEN INC(i)
    ELSE RETURN FALSE
    END;
    INC(j)
  END;
  RETURN TRUE
END Literal;

(* sscanf's %f, r not changed if there is no number *)
PROCEDURE Real(VAR s: ARRAY OF CHAR; VAR i: LONGINT; VAR r: REAL): BOOLEAN;
  VAR t: REAL;
BEGIN
  IF Libc.ScanRealAt(s, i, t) THEN r := t; RETURN TRUE
  ELSE RETURN FALSE
  END
END Real;

(* sscanf's %d, v not changed if there is no number *)
PROCEDURE Int(VAR s: ARRAY OF CHAR; VAR i: LONGINT; VAR v: INTEGER): BOOLEAN;
  VAR t: INTEGER;
BEGIN
  IF Libc.ScanIntAt(s, i, t) THEN v := t; RETURN TRUE
  ELSE RETURN FALSE
  END
END Int;

(* A message about line lnum of file fnum: "... %s (line %d)" *)
PROCEDURE LineError(num: INTEGER; fmt: ARRAY OF CHAR; kind: INTEGER;
                    pos: D.Pos; fnum, lnum: INTEGER);
  VAR name: LS.String;
BEGIN
  name := F.FileName(fnum);
  D.Begin(37, num, fmt, kind, pos); D.S(name^); D.I(lnum); D.End
END LineError;

(* A message about file fnum: "... %s" *)
PROCEDURE FileError(num: INTEGER; fmt: ARRAY OF CHAR; pos: D.Pos;
                    fnum: INTEGER);
  VAR name: LS.String;
BEGIN
  name := F.FileName(fnum);
  D.Begin(37, num, fmt, D.fatal, pos); D.S(name^); D.End
END FileError;

(* The text of word x, or an empty string if x is not a word, where the
   C printed whatever was there *)
PROCEDURE Text(x: Node): LS.String;
BEGIN
  IF N.IsWord(x.kind) THEN RETURN x(N.Word).text ELSE RETURN empty END
END Text;

(* Whether Text(x) is s *)
PROCEDURE TextIs(x: Node; s: ARRAY OF CHAR): BOOLEAN;
  VAR t: LS.String;
BEGIN t := Text(x); RETURN LS.Equal(t^, s)
END TextIs;

(* The first child of x, from link start on, a word whose text is s;
   NIL if none *)
PROCEDURE FindWord(x, start: Node; s: ARRAY OF CHAR): N.Word;
  VAR link, y: Node;
BEGIN
  link := start;
  WHILE link # x DO
    y := L.Child(link);
    IF TextIs(y, s) THEN RETURN y(N.Word) END;
    link := L.NextDown(link)
  END;
  RETURN NIL
END FindWord;

(* ReadCharMetrics: the metrics and ligatures of the characters of
   face's font f, from fp, file fnum, up to its EndCharMetrics or
   EndExtraCharMetrics; afmPos is where the AFM file was named *)
PROCEDURE ReadCharMetrics(f: AfmFont; face: N.Word; fixedPitch: BOOLEAN;
    xh2: INTEGER; fnum: INTEGER; VAR lnum: INTEGER; fp: LoutIO.File;
    afmPos: D.Pos);
  VAR b, command: LS.Buffer; line, name: LS.String; i, at: LONGINT;
    ch, ligchar: CHAR; prevLigtop, prevLig, wx, llx, lly, urx, ury, k: INTEGER;
    flWx, t: REAL; fl: ARRAY 4 OF REAL; wxFound, bFound, metrics: BOOLEAN;
    m: Metrics;
BEGIN
  metrics := C.backEnd # C.plain;
  wx := 0; llx := 0; lly := 0; urx := 0; ury := 0;
  flWx := 0; FOR k := 0 TO 3 DO fl[k] := 0 END;
  LS.Clear(command);
  WHILE LoutIO.ReadLine(fp, b) & ~LS.BeginsWith(b.s^, "EndCharMetrics")
      & ~LS.BeginsWith(b.s^, "EndExtraCharMetrics") DO
    (* one line, the metrics of one character *)
    line := b.s;
    INC(lnum); ch := 0X; wxFound := FALSE; bFound := FALSE;
    i := 0; WHILE line[i] = " " DO INC(i) END;
    WHILE line[i] # 0X DO
      at := i; IF Token(line^, at, command) THEN END;
      IF LS.Equal(command.s^, "N") THEN
        at := i;
        IF Literal(line^, at, "N ") & Token(line^, at, command) THEN END;
        ch := Maps.CharEncoding(command.s^, face.fontMapping)
      ELSIF LS.Equal(command.s^, "WX") THEN
        at := i;
        IF Literal(line^, at, "WX ") & Real(line^, at, flWx) THEN END;
        wx := Libc.Int(flWx); wxFound := TRUE
      ELSIF LS.Equal(command.s^, "B") THEN
        at := i;
        IF Literal(line^, at, "B ") THEN
          k := 0;
          WHILE (k < 4) & Real(line^, at, t) DO fl[k] := t; INC(k) END
        END;
        llx := Libc.Int(fl[0]); lly := Libc.Int(fl[1]);
        urx := Libc.Int(fl[2]); ury := Libc.Int(fl[3]);
        bFound := TRUE
      ELSIF LS.Equal(command.s^, "L") & metrics & (ch # 0X) THEN
        prevLigtop := f.ligTop; prevLig := f.lig[ORD(ch)];
        IF f.lig[ORD(ch)] = 1 THEN f.lig[ORD(ch)] := f.ligTop - maxChars END;
        AppendLig(f, ORD(ch));
        INC(i);  (* past the L *)
        WHILE line[i] = " " DO INC(i) END;
        WHILE (line[i] # ";") & (line[i] # 0X) DO
          at := i; IF Token(line^, at, command) THEN END;
          ligchar := Maps.CharEncoding(command.s^, face.fontMapping);
          IF ligchar # 0X THEN AppendLig(f, ORD(ligchar))
          ELSE
            name := F.FileName(fnum);
            D.Begin(37, 1,
              "ignoring unencoded ligature character %s in font file %s (line %d)",
              D.warn, afmPos);
            D.S(command.s^); D.S(name^); D.I(lnum); D.End;
            f.lig[ORD(ch)] := prevLig; f.ligTop := prevLigtop
          END;
          WHILE (line[i] # " ") & (line[i] # ";") & (line[i] # 0X) DO
            INC(i)
          END;
          WHILE line[i] = " " DO INC(i) END
        END;
        IF f.ligTop # prevLigtop THEN AppendLig(f, 0) END
      END;
      WHILE (line[i] # ";") & (line[i] # 0X) DO INC(i) END;
      IF line[i] = ";" THEN
        INC(i); WHILE line[i] = " " DO INC(i) END
      END
    END;
    IF ch > 0X THEN
      IF ~wxFound THEN
        LineError(3, "WX missing in font file %s (line %d)", D.fatal,
          afmPos, fnum, lnum)
      END;
      IF ~bFound THEN
        LineError(4, "B missing in font file %s (line %d)", D.fatal,
          afmPos, fnum, lnum)
      END;
      IF f.lig[ORD(ch)] = 1 THEN f.lig[ORD(ch)] := 0  (* now known *)
      ELSIF f.lig[ORD(ch)] > 1 THEN AppendLig(f, 0)  (* ends its lists *)
      END;
      IF metrics THEN
        m.left := llx; m.down := lly - xh2; m.right := wx; m.up := ury - xh2;
        IF (urx = 0) OR (wx = 0) OR fixedPitch THEN m.lastAdjust := 0
        ELSE m.lastAdjust := urx - wx
        END
      ELSE
        m.left := 0; m.down := -Quot(C.plainCharHeight, 2);
        m.right := C.plainCharWidth; m.up := Quot(C.plainCharHeight, 2);
        m.lastAdjust := 0
      END;
      f.metrics[ORD(ch)] := m
    END
  END
END ReadCharMetrics;

(* ReadCompositeMetrics: the composite characters of f, from extra AFM
   file fp, file fnum, up to its EndBuildComposites; extraPos is where
   it was named *)
PROCEDURE ReadCompositeMetrics(f: AfmFont; face: N.Word; extraPos: D.Pos;
    fnum: INTEGER; VAR lnum: INTEGER; fp: LoutIO.File);
  VAR b, name: LS.Buffer; line, fname: LS.String; i, at: LONGINT;
    num, n, x, y: INTEGER; code: CHAR; more: BOOLEAN;
BEGIN
  LS.Clear(name);
  LOOP
    more := LoutIO.ReadLine(fp, b);
    IF ~more OR ~LS.BeginsWith(b.s^, "CC") THEN EXIT END;
    INC(lnum); line := b.s;

    (* CC <name> <number of pieces> ; and i moved past it *)
    at := 0;
    IF ~(Literal(line^, at, "CC ") & Token(line^, at, name)
        & Int(line^, at, num)) THEN
      LineError(5, "syntax error in extra font file %s (line %d)", D.fatal,
        extraPos, fnum, lnum)
    END;
    i := 0; WHILE (line[i] # ";") & (line[i] # 0X) DO INC(i) END;
    IF line[i] # ";" THEN
      LineError(5, "syntax error in extra font file %s (line %d)", D.fatal,
        extraPos, fnum, lnum)
    END;
    INC(i);

    code := Maps.CharEncoding(name.s^, face.fontMapping);
    IF code = 0X THEN
      fname := F.FileName(fnum);
      D.Begin(37, 6, "unknown character name %s in font file %s (line %d)",
        D.fatal, extraPos);
      D.S(name.s^); D.S(fname^); D.I(lnum); D.End
    END;
    f.composite[ORD(code)] := f.cmpTop;

    FOR n := 1 TO num DO
      (* PCC <name> <x offset> <y offset> ; and i moved past it *)
      at := i;
      IF ~(Literal(line^, at, " PCC ") & Token(line^, at, name)
          & Int(line^, at, x) & Int(line^, at, y)) THEN
        LineError(5, "syntax error in extra font file %s (line %d)", D.fatal,
          extraPos, fnum, lnum)
      END;
      WHILE (line[i] # ";") & (line[i] # 0X) DO INC(i) END;
      IF line[i] # ";" THEN
        LineError(5, "syntax error in extra font file %s (line %d)", D.fatal,
          extraPos, fnum, lnum)
      END;
      INC(i);
      IF f.cmpTop >= maxChars THEN
        LineError(7, "too many composites in file %s (at line %d)", D.fatal,
          extraPos, fnum, lnum)
      END;
      f.cmp[f.cmpTop].code := Maps.CharEncoding(name.s^, face.fontMapping);
      f.cmp[f.cmpTop].x := x; f.cmp[f.cmpTop].y := y;
      INC(f.cmpTop)
    END;

    (* the piece that ends them *)
    IF f.cmpTop >= maxChars THEN
      LineError(8, "too many composites in file %s (at line %d)", D.fatal,
        extraPos, fnum, lnum)
    END;
    f.cmp[f.cmpTop].code := 0X; INC(f.cmpTop)
  END;
  IF ~more OR ~LS.BeginsWith(b.s^, "EndBuildComposites") THEN
    LineError(9, "missing EndBuildComposites in extra font file %s (line %d)",
      D.fatal, extraPos, fnum, lnum)
  END
END ReadCompositeMetrics;

(* StartKernPairs: the kern pairs of f, the font of face, from fp,
   whose line is in line *)
PROCEDURE ReadKernPairs(f: AfmFont; face: N.Word; VAR line: ARRAY OF CHAR;
    fnum: INTEGER; VAR lnum: INTEGER; fp: LoutIO.File; afmPos: D.Pos);
  VAR b, name1, name2: LS.Buffer; s, fname: LS.String; at: LONGINT;
    numPairs, kcTop, ksTop, pos, ksize, i: INTEGER; t: REAL;
    ch1, ch2, lastCh1: CHAR; ok: BOOLEAN;
BEGIN
  at := 0;
  IF ~(Literal(line, at, "StartKernPairs ") & Int(line, at, numPairs)) THEN
    LineError(33, "syntax error on StartKernPairs line in font file %s (line %d)",
      D.fatal, afmPos, fnum, lnum)
  END;
  kcTop := 1; ksTop := 1;
  f.kerns.kc := NIL; f.kerns.kv := NIL; f.ks := NIL;
  Put(f.kerns.kc, 0, 0); Put(f.kerns.kv, 0, 0); Put(f.ks, 0, 0);
  lastCh1 := 0X; t := 0;
  LS.Clear(name1); LS.Clear(name2);
  WHILE LoutIO.ReadLine(fp, b) & ~LS.BeginsWith(b.s^, "EndKernPairs") DO
    INC(lnum); s := b.s;
    IF LS.BeginsWith(s^, "KPX") THEN
      (* the two characters' names and the kern *)
      at := 0;
      IF ~(Literal(s^, at, "KPX ") & Token(s^, at, name1)
          & Token(s^, at, name2) & Real(s^, at, t)) THEN
        fname := F.FileName(fnum);
        D.Begin(37, 34, "syntax error in font file %s (line %d): %s", D.fatal,
          afmPos);
        D.S(fname^); D.I(lnum); D.S(s^); D.End
      END;

      (* kerns of 0 are ignored, and pairs not both encoded *)
      ksize := Libc.Int(t);
      ok := ksize # 0;
      IF ok THEN
        ch1 := Maps.CharEncoding(name1.s^, face.fontMapping);
        ok := ch1 # 0X
      END;
      IF ok THEN
        ch2 := Maps.CharEncoding(name2.s^, face.fontMapping);
        ok := ch2 # 0X
      END;

      (* a first character's pairs must be together *)
      IF ok & (ch1 # lastCh1) & (f.kerns.kt[ORD(ch1)] # 0) THEN
        fname := F.FileName(fnum);
        D.Begin(37, 35,
          "ignoring out-of-order kerning pair %s %s in font file %s (line %d)",
          D.warn, afmPos);
        D.S(name1.s^); D.S(name2.s^); D.S(fname^); D.I(lnum); D.End;
        ok := FALSE
      END;

      IF ok THEN
        lastCh1 := ch1;

        (* a first character not seen before gets its list *)
        IF f.kerns.kt[ORD(ch1)] = 0 THEN
          f.kerns.kt[ORD(ch1)] := kcTop;
          Put(f.kerns.kc, kcTop, 0); Put(f.kerns.kv, kcTop, 0);
          INC(kcTop)
        END;

        (* the kern's size, found in ks or added to it *)
        pos := 1;
        WHILE (pos < ksTop) & (f.ks[pos] # ksize) DO INC(pos) END;
        IF pos = ksTop THEN
          IF ksTop = numPairs THEN
            LineError(36, "too many kerning pairs in font file %s (line %d)",
              D.fatal, afmPos, fnum, lnum)
          END;
          Put(f.ks, pos, ksize); INC(ksTop)
        END;

        (* ch2 put in ch1's list, which is in decreasing order *)
        Put(f.kerns.kc, kcTop, 0); Put(f.kerns.kv, kcTop, 0);
        i := kcTop - 1;
        WHILE (i >= f.kerns.kt[ORD(ch1)]) & (f.kerns.kc[i] < ORD(ch2)) DO
          f.kerns.kc[i + 1] := f.kerns.kc[i];
          f.kerns.kv[i + 1] := f.kerns.kv[i];
          DEC(i)
        END;
        IF (i >= f.kerns.kt[ORD(ch1)]) & (f.kerns.kc[i] = ORD(ch2)) THEN
          fname := F.FileName(fnum);
          D.Begin(37, 37,
            "kerning pair %s %s appears twice in font file %s (line %d)",
            D.fatal, afmPos);
          D.S(name1.s^); D.S(name2.s^); D.S(fname^); D.I(lnum); D.End
        END;
        f.kerns.kc[i + 1] := ORD(ch2); f.kerns.kv[i + 1] := pos;
        INC(kcTop)
      END
    END
  END;
  f.ks[0] := ksTop
END ReadKernPairs;

(* f, a new AFM font, given nothing *)
PROCEDURE InitAfm(f: AfmFont);
  VAR i: INTEGER;
BEGIN
  NEW(f.metrics);
  FOR i := 0 TO maxChars - 1 DO
    f.metrics[i].up := 0; f.metrics[i].down := 0; f.metrics[i].left := 0;
    f.metrics[i].right := 0; f.metrics[i].lastAdjust := 0
  END;
  NEW(f.lig, 2 * maxChars);
  FOR i := 0 TO maxChars - 1 DO f.lig[i] := 1 END;  (* not known *)
  FOR i := maxChars TO 2 * maxChars - 1 DO f.lig[i] := 0 END;
  f.ligTop := maxChars + 2;  (* so that ligTop - maxChars is not 0 or 1 *)
  NEW(f.composite);
  FOR i := 0 TO maxChars - 1 DO f.composite[i] := 0 END;
  NEW(f.cmp);
  FOR i := 0 TO maxChars - 1 DO
    f.cmp[i].code := 0X; f.cmp[i].x := 0; f.cmp[i].y := 0
  END;
  f.cmpTop := 1;  (* so that no composite is at 0 *)
  NEW(f.kerns);
  FOR i := 0 TO maxChars - 1 DO f.kerns.kt[i] := 0 END;
  f.kerns.kc := NIL; f.kerns.kv := NIL;
  f.ks := NIL;
  f.open := NIL;
  f.extra := NIL
END InitAfm;

(* A new AFM font, with nothing in it *)
PROCEDURE NewAfmFont(): AfmFont;
  VAR f: AfmFont;
BEGIN NEW(f); InitAfm(f); RETURN f
END NewAfmFont;

(* Whether file name s is an OpenType or TrueType font's (decision 24) *)
PROCEDURE IsOpenType(VAR s: ARRAY OF CHAR): BOOLEAN;
  VAR n: LONGINT; e: ARRAY 5 OF CHAR; i: INTEGER;
BEGIN
  n := LS.Length(s);
  IF n < 5 THEN RETURN FALSE END;
  FOR i := 0 TO 3 DO e[i] := CAP(s[n - 4 + i]) END;
  e[4] := 0X;
  RETURN (e = ".OTF") OR (e = ".TTF")
END IsOpenType;

(* ReadOpenType: f, the font of face, from the OpenType or TrueType
   font file fp, file fnum, named at pos, as ReadCharMetrics and
   ReadKernPairs would read an AFM file that fontforge writes from it
   (PLAN.md, Phase 14.3.2 and 14.3.4, which give the rules); and the
   header values that FontRead reads from an AFM file *)
PROCEDURE ReadOpenType(f: AfmFont; face: N.Word; fontName: Node;
    fp: LoutIO.File; fnum: INTEGER; pos: D.Pos; VAR xh2, underPos,
    underThick: INTEGER; VAR bbox: ARRAY OF INTEGER;
    VAR fixedPitch: BOOLEAN);
  VAR d, e: OT.Bytes; len, n, g, k, i: LONGINT; ot: OT.Font; o: OpenFont;
    why: ARRAY 128 OF CHAR; name, psName: LS.String; c, c2: INTEGER;
    x0, y0, x1, y1: LONGREAL; m: Metrics; wx, llx, ury, urx, xh: INTEGER;
    metrics, warned, ok: BOOLEAN;
    l: OT.Ligature; kcTop, ksTop, pos2: INTEGER;
    ch: ARRAY maxChars OF LONGINT;

  (* the code of glyph g, -1 if none *)
  PROCEDURE Code(g: LONGINT): INTEGER;
    VAR c: INTEGER;
  BEGIN
    IF g <= 0 THEN RETURN -1 END;
    FOR c := 1 TO maxChars - 1 DO
      IF o.gid[c] = g THEN RETURN c END
    END;
    RETURN -1
  END Code;

  (* v font units in thousandths of an em, the nearest *)
  PROCEDURE Th(v: LONGREAL): INTEGER;
  BEGIN RETURN SHORT(OT.ThousandthsReal(ot, v, 0))
  END Th;

  (* the top of the glyph that cmap gives Unicode u, in thousandths,
     or -1 if none *)
  PROCEDURE Top(u: LONGINT): INTEGER;
    VAR g: LONGINT;
  BEGIN
    g := OT.Lookup(ot, u);
    IF (g > 0) & OT.Box(ot, g, x0, y0, x1, y1) THEN RETURN Th(y1) END;
    RETURN -1
  END Top;

  (* ksize the kern of c then c2, as ReadKernPairs enters a pair, the
     first characters' pairs together *)
  PROCEDURE AddKern(c, c2, ksize: INTEGER);
    VAR j: INTEGER;
  BEGIN
    IF f.kerns.kt[c] = 0 THEN
      f.kerns.kt[c] := kcTop;
      Put(f.kerns.kc, kcTop, 0); Put(f.kerns.kv, kcTop, 0);
      INC(kcTop)
    END;
    pos2 := 1;
    WHILE (pos2 < ksTop) & (f.ks[pos2] # ksize) DO INC(pos2) END;
    IF pos2 = ksTop THEN Put(f.ks, pos2, ksize); INC(ksTop) END;
    Put(f.kerns.kc, kcTop, 0); Put(f.kerns.kv, kcTop, 0);
    j := kcTop - 1;
    WHILE (j >= f.kerns.kt[c]) & (f.kerns.kc[j] < c2) DO
      f.kerns.kc[j + 1] := f.kerns.kc[j];
      f.kerns.kv[j + 1] := f.kerns.kv[j];
      DEC(j)
    END;
    f.kerns.kc[j + 1] := c2; f.kerns.kv[j + 1] := pos2;
    INC(kcTop)
  END AddKern;

BEGIN
  (* the whole file, which the back ends embed from later *)
  NEW(d, 65536); len := 0;
  LOOP
    IF len + 65536 > LEN(d^) THEN
      NEW(e, 2 * LEN(d^));
      FOR i := 0 TO len - 1 DO e[i] := d[i] END;
      d := e
    END;
    n := LoutIO.Read(fp, d^, len, 65536);
    IF n <= 0 THEN EXIT END;
    INC(len, n)
  END;
  IF LoutIO.Close(fp) THEN END;
  IF ~OT.Open(d, len, ot, why) THEN
    name := F.FileName(fnum);
    D.Begin(37, 71, "cannot read font file %s: %s", D.fatal, pos);
    D.S(name^); D.S(why); D.End
  END;

  (* the name, as FontName's *)
  psName := Text(fontName);
  IF (ot.psName # "") & ~LS.Equal(ot.psName, psName^) THEN
    D.Begin(37, 31, "FontName in font file (%s) and %s (%s) disagree",
      D.warn, pos);
    D.S(ot.psName); D.S(K.fontdef); D.S(psName^); D.End
  END;

  (* the header: post's underline is its top, an AFM file's its middle;
     the x-height and cap height are OS/2's, else the tops of x and H *)
  underPos := Th(ot.underlinePosition - ot.underlineThickness / 2);
  underThick := Th(ot.underlineThickness);
  IF ot.xHeight > 0 THEN xh := Th(ot.xHeight) ELSE xh := Top(78H) END;
  IF xh < 0 THEN xh := defaultXHeight END;
  xh2 := Quot(xh, 2);
  bbox[0] := SHORT(OT.Thousandths(ot, ot.xMin, -1));
  bbox[1] := SHORT(OT.Thousandths(ot, ot.yMin, -1));
  bbox[2] := SHORT(OT.Thousandths(ot, ot.xMax, 1));
  bbox[3] := SHORT(OT.Thousandths(ot, ot.yMax, 1));
  fixedPitch := ot.isFixedPitch # 0;
  f.desc.italicAngle := ot.italicAngle;
  f.desc.ascent := Th(ot.ascender); f.desc.descent := Th(ot.descender);
  IF ot.capHeight > 0 THEN f.desc.capHeight := Th(ot.capHeight)
  ELSE f.desc.capHeight := Top(48H)
  END;
  IF f.desc.capHeight < 0 THEN f.desc.capHeight := f.desc.ascent END;
  IF ot.weightClass >= 600 THEN f.desc.stemV := 140
  ELSE f.desc.stemV := 80
  END;
  f.desc.symbolic := FALSE;

  (* each code's glyph: by the code's name, if the code is the first
     with that name, as CharEncoding gives it. Codes of different names
     may share a glyph (a font's cmap may give A and a one glyph), each
     having it, where an AFM file names each glyph once; ligatures and
     kerns hold the first code with the glyph (first) *)
  NEW(o); o.font := ot; o.gid[0] := 0; o.first[0] := 0;
  FOR c := 1 TO maxChars - 1 DO
    o.gid[c] := 0; o.first[c] := 0;
    IF face.fontMapping # 0 THEN
      name := Maps.CharName(face.fontMapping, CHR(c));
      IF ~LS.Equal(name^, ".notdef")
          & (Maps.CharEncoding(name^, face.fontMapping) = CHR(c)) THEN
        g := OT.GlyphByName(ot, name^);
        IF g > 0 THEN
          o.first[c] := Code(g); IF o.first[c] < 0 THEN o.first[c] := c END;
          o.gid[c] := g
        END
      END
    END
  END;
  f.open := o;

  (* the metrics, as ReadCharMetrics finds them *)
  metrics := C.backEnd # C.plain; warned := FALSE;
  FOR c := 1 TO maxChars - 1 DO
    g := o.gid[c];
    IF g > 0 THEN
      f.lig[c] := 0;
      IF metrics THEN
        wx := SHORT(OT.Thousandths(ot, OT.Advance(ot, g), 0));
        IF OT.Box(ot, g, x0, y0, x1, y1) THEN
          llx := SHORT(OT.ThousandthsReal(ot, x0, -1));
          m.down := SHORT(OT.ThousandthsReal(ot, y0, -1)) - xh2;
          urx := SHORT(OT.ThousandthsReal(ot, x1, 1));
          ury := SHORT(OT.ThousandthsReal(ot, y1, 1))
        ELSE
          IF ~warned THEN
            name := F.FileName(fnum); OT.GlyphName(ot, g, why);
            D.Begin(37, 72,
              "glyph %s in font file %s cannot be read, so has no ink",
              D.warn, pos);
            D.S(why); D.S(name^); D.End;
            warned := TRUE
          END;
          llx := 0; m.down := -xh2; urx := 0; ury := 0
        END;
        m.left := llx; m.right := wx; m.up := ury - xh2;
        IF (urx = 0) OR (wx = 0) OR fixedPitch THEN m.lastAdjust := 0
        ELSE m.lastAdjust := urx - wx
        END
      ELSE
        m.left := 0; m.down := -Quot(C.plainCharHeight, 2);
        m.right := C.plainCharWidth; m.up := Quot(C.plainCharHeight, 2);
        m.lastAdjust := 0
      END;
      f.metrics[c] := m
    END
  END;
  IF ~metrics THEN RETURN END;

  (* liga's ligatures whose glyphs all have codes, each code's lists
     together, as ReadCharMetrics enters an AFM line's L entries *)
  FOR c := 1 TO maxChars - 1 DO
    IF o.gid[c] > 0 THEN
      l := OT.Ligatures(ot);
      WHILE l # NIL DO
        IF (l.c[0] = o.gid[c]) & (Code(l.lig) > 0) THEN
          ok := TRUE;
          FOR k := 1 TO l.n - 1 DO
            ch[k] := Code(l.c[k]); ok := ok & (ch[k] > 0)
          END;
          IF ok THEN
            IF f.lig[c] = 0 THEN f.lig[c] := f.ligTop - maxChars END;
            AppendLig(f, c);
            FOR k := 1 TO l.n - 1 DO AppendLig(f, SHORT(ch[k])) END;
            AppendLig(f, Code(l.lig)); AppendLig(f, 0)
          END
        END;
        l := l.next
      END;
      IF f.lig[c] > 1 THEN AppendLig(f, 0) END  (* ends its lists *)
    END
  END;

  (* the kern pairs of glyphs with codes, if kerning *)
  IF C.kern THEN
    kcTop := 1; ksTop := 1;
    f.kerns.kc := NIL; f.kerns.kv := NIL; f.ks := NIL;
    Put(f.kerns.kc, 0, 0); Put(f.kerns.kv, 0, 0); Put(f.ks, 0, 0);
    FOR c := 1 TO maxChars - 1 DO
      IF o.gid[c] > 0 THEN
        FOR c2 := 1 TO maxChars - 1 DO
          IF o.gid[c2] > 0 THEN
            k := OT.Thousandths(ot, OT.Kern(ot, o.gid[c], o.gid[c2]), 0);
            IF k # 0 THEN AddKern(c, c2, SHORT(k)) END
          END
        END
      END
    END;
    f.ks[0] := ksTop
  END
END ReadOpenType;

(* FontRead(family_name, face_name, err): the face named by familyName
   and faceName, read from the font databases with its first size; NIL
   if no database has it, or its @FontDef lacks something it must have
   (a warning has been given). err is the object whose position goes
   with a message that there are too many fonts. *)
PROCEDURE FontRead(familyName, faceName: ARRAY OF CHAR; err: Node): N.Word;
  VAR cs, link, db, fd, y, a: Node; b, tagb, command: LS.Buffer;
    tag, seqStr, fname, psName, fa, fc, t: LS.String;
    dfnum, dlnum: INTEGER; dfpos, cont: LONGINT;
    family, face, fontName, afm, extra, lcm, recode: Node;
    fw, facew, firstSize: N.Word; p, afmPos, extraPos: D.Pos;
    found, fontNameFound, bboxFound, upFound, utFound, xhFound,
    fixedPitch, ended, metrics: BOOLEAN;
    fnum, efnum, lnum, xh2, underPos, underThick, n: INTEGER;
    bbox: ARRAY 4 OF INTEGER; v: INTEGER;
    flXh, flUnderPos, flUnderThick, rv: REAL;
    ascFound, descFound, capFound, stemFound, bold: BOOLEAN;
    fp: LoutIO.File; line: LS.String; at: LONGINT; ch: CHAR;
    f: AfmFont; m: Metrics; e: Extra;
BEGIN
  (* the @FontDef with tag family-face, from the databases *)
  cs := P.fontDefSym.crossSym;
  IF cs = NIL THEN
    D.Begin(37, 10, "unable to set font %s %s (no font databases loaded)",
      D.fatal, D.none);
    D.S(familyName); D.S(faceName); D.End
  END;
  LS.Clear(tagb); LS.Append(tagb, familyName); LS.Char(tagb, "-");
  LS.Append(tagb, faceName); tag := LS.Result(tagb);
  link := L.NextUp(L.Up(cs)); found := FALSE;
  WHILE ~found & (link # cs) DO
    db := L.Parent(link);
    IF H.DbRetrieve(db, FALSE, P.fontDefSym, tag^, seqStr, dfnum, dfpos,
        dlnum, cont) THEN
      found := TRUE
    ELSE link := L.NextUp(link)
    END
  END;
  IF ~found THEN RETURN NIL END;
  S.SwitchScope(NIL);
  fd := ObjectIO.ReadFromFile(dfnum, dfpos, dlnum);
  S.UnSwitchScope(NIL);
  IF fd = NIL THEN
    D.Begin(37, 11, "cannot read %s for %s", D.intern, D.none);
    D.S(K.fontdef); D.S(tag^); D.End
  END;

  (* its parameters, checked *)
  family := NIL; face := NIL; fontName := NIL; afm := NIL;
  extra := NIL; lcm := NIL; recode := NIL;
  N.GetPos(fd, p);
  link := L.Down(fd);
  WHILE link # fd DO
    y := L.Child(link);
    IF y.kind = N.par THEN
      a := y(N.Object).actual;
      IF a = P.fdTag THEN (* nothing to do *)
      ELSIF a = P.fdFamily THEN
        family := L.Child(L.Down(y));
        IF ~N.IsWord(family.kind) OR ~TextIs(family, familyName) THEN
          fname := Text(family);
          D.Begin(37, 12, "font family name %s incompatible with %s value %s",
            D.fatal, p);
          D.S(fname^); D.S(K.tag); D.S(tag^); D.End
        END
      ELSIF a = P.fdFace THEN
        face := L.Child(L.Down(y));
        IF ~N.IsWord(face.kind) OR ~TextIs(face, faceName) THEN
          fname := Text(face);
          D.Begin(37, 13, "font face name %s incompatible with %s value %s",
            D.fatal, p);
          D.S(fname^); D.S(K.tag); D.S(tag^); D.End
        END
      ELSIF a = P.fdName THEN
        fontName := Tidy.ReplaceWithTidy(L.Child(L.Down(y)), Tidy.wordTidy);
        IF ~N.IsWord(fontName.kind) THEN
          N.GetPos(fontName, p);
          D.Error(37, 14, "illegal font name (quotes needed?)", D.fatal, p)
        END
      ELSIF a = P.fdMetrics THEN
        afm := Tidy.ReplaceWithTidy(L.Child(L.Down(y)), Tidy.wordTidy);
        IF ~N.IsWord(afm.kind) THEN
          N.GetPos(afm, p);
          D.Error(37, 15, "illegal font metrics file name (quotes needed?)",
            D.fatal, p)
        END
      ELSIF a = P.fdExtraMetrics THEN
        extra := Tidy.ReplaceWithTidy(L.Child(L.Down(y)), Tidy.wordTidy);
        IF ~N.IsWord(extra.kind) THEN
          N.GetPos(extra, p);
          D.Error(37, 16,
            "illegal font extra metrics file name (quotes needed?)",
            D.fatal, p)
        END
      ELSIF a = P.fdMapping THEN
        lcm := Tidy.ReplaceWithTidy(L.Child(L.Down(y)), Tidy.wordTidy);
        IF ~N.IsWord(lcm.kind) THEN
          N.GetPos(lcm, p);
          D.Error(37, 17, "illegal mapping file name (quotes needed?)",
            D.fatal, p)
        END
      ELSIF a = P.fdRecode THEN
        recode := Tidy.ReplaceWithTidy(L.Child(L.Down(y)), Tidy.wordTidy);
        IF ~N.IsWord(recode.kind) THEN
          N.GetPos(recode, p); fname := S.SymName(P.fdRecode);
          D.Begin(37, 18, "illegal value of %s", D.fatal, p);
          D.S(fname^); D.End
        END
      ELSE HALT(broken)  (* not a parameter of @FontDef *)
      END
    END;
    link := L.NextDown(link)
  END;

  (* those it must have; a warning was given for each that is missing *)
  IF (family = NIL) OR (face = NIL) OR (fontName = NIL) OR (afm = NIL)
      OR (lcm = NIL) THEN
    RETURN NIL
  END;

  (* the family put in the font tree, if it is not there already *)
  fa := Text(family); fc := Text(face);
  fw := FindWord(fontRoot, L.Down(fontRoot), fa^);
  IF fw # NIL THEN family := fw
  ELSE L.MoveLink(L.Up(family), fontRoot, N.parent)
  END;

  (* the face put in the family, unless it is there already *)
  fw := FindWord(family, L.Down(family), fc^);
  IF fw # NIL THEN
    LS.Clear(b); F.FilePos(b, fw.pos); N.GetPos(face, p);
    D.Begin(37, 19, "font %s %s already defined, at%s", D.warn, p);
    D.S(fa^); D.S(fc^); D.S(b.s^); D.End;
    L.DisposeObject(fd);
    RETURN fw
  END;
  L.MoveLink(L.Up(face), family, N.parent);
  facew := face(N.Word);

  (* its PostScript name and AFM file name are its first two children,
     and the extra AFM file name, if any, the AFM file name's child *)
  L.Link(face, fontName);
  L.Link(face, afm);
  IF extra # NIL THEN L.Link(afm, extra) END;

  (* its character mapping *)
  N.GetPos(lcm, p); t := Text(lcm);
  IF (recode # NIL) & TextIs(recode, "No") THEN
    facew.fontRecoded := FALSE;
    facew.fontMapping := Maps.Load(t^, p, FALSE)
  ELSIF (recode = NIL) OR TextIs(recode, "Yes") THEN
    facew.fontRecoded := TRUE;
    facew.fontMapping := Maps.Load(t^, p, TRUE)
  ELSE
    N.GetPos(recode, p);
    D.Error(37, 20, "expecting either Yes or No here", D.fatal, p)
  END;
  (* @Mapping { - }, no mapping, has no encoding vector to recode to *)
  IF facew.fontMapping = 0 THEN facew.fontRecoded := FALSE END;

  facew.fontPage := 0;  (* not used on any page yet *)

  (* a number for its first size *)
  INC(count);
  IF count > maxFont THEN
    N.GetPos(err, p);
    D.Begin(37, 21, "too many different fonts and sizes (maximum is %d)",
      D.fatal, p);
    D.I(maxFont); D.End
  END;

  (* the first size's record, finished below *)
  metrics := C.backEnd # C.plain;
  INC(seq); LS.Clear(b); LS.Int(b, seq); seqStr := LS.Result(b);
  firstSize := L.MakeWordTwo(N.word, "fnt", seqStr^, D.none);
  L.Link(face, firstSize);
  firstSize.fontNum := count;
  IF metrics THEN firstSize.fontSize := szDft
  ELSE firstSize.fontSize := C.plainCharHeight
  END;
  firstSize.fontRecoded := facew.fontRecoded;
  firstSize.fontMapping := facew.fontMapping;
  facew.fontNum := firstSize.fontNum;  (* Uwe's suggestion, helps PDF *)

  (* the AFM file *)
  afmPos := afm(N.Word).pos;
  t := Text(afm);
  fnum := F.DefineFile(t^, "", afmPos, F.fontFile, F.fontPath);
  fp := F.OpenFile(fnum, FALSE, FALSE);
  IF fp = NIL THEN FileError(23, "cannot open font file %s", afmPos, fnum) END;
  IF IsOpenType(t^) THEN
    IF extra # NIL THEN
      N.GetPos(extra, p);
      D.Begin(37, 74, "%s cannot be given with font file %s", D.fatal, p);
      D.S("@ExtraMetrics"); D.S(t^); D.End
    END;
    f := NewAfmFont();
    ReadOpenType(f, facew, fontName, fp, fnum, afmPos, xh2, underPos,
      underThick, bbox, fixedPitch)
  ELSE
    LS.Clear(command);
    at := 0;
    IF ~LoutIO.ReadLine(fp, b) OR ~Token(b.s^, at, command)
        OR ~LS.Equal(command.s^, "StartFontMetrics") THEN
      FileError(24, "font file %s does not begin with StartFontMetrics",
        afmPos, fnum)
    END;

    f := NewAfmFont();
    xhFound := FALSE; upFound := FALSE; utFound := FALSE;
    xh2 := 0; underThick := 0; underPos := 0;
    flXh := 0; flUnderPos := 0; flUnderThick := 0;
    fontNameFound := FALSE; bboxFound := FALSE; fixedPitch := FALSE;
    lnum := 1;
    FOR n := 0 TO 3 DO bbox[n] := 0 END;
    ended := FALSE;
    f.desc.italicAngle := 0; f.desc.symbolic := FALSE;
    ascFound := FALSE; descFound := FALSE; capFound := FALSE;
    stemFound := FALSE; bold := FALSE;
    LOOP
      IF ~LoutIO.ReadLine(fp, b) THEN EXIT END;
      line := b.s;
      IF (line[0] = "E") & LS.Equal(line^, "EndFontMetrics") THEN
        ended := TRUE; EXIT
      END;
      INC(lnum);
      at := 0;
      IF Token(line^, at, command) THEN
        IF LS.Equal(command.s^, "UnderlinePosition") THEN
          IF upFound THEN
            D.Begin(37, 26, "UnderlinePosition found twice in font file (line %d)",
              D.fatal, afmPos);
            D.I(lnum); D.End
          END;
          at := 0;
          IF Literal(line^, at, "UnderlinePosition ")
            & Real(line^, at, flUnderPos) THEN END;
          underPos := Libc.Int(flUnderPos);
          upFound := TRUE
        ELSIF LS.Equal(command.s^, "UnderlineThickness") THEN
          IF utFound THEN
            D.Begin(37, 27, "UnderlineThickness found twice in font file (line %d)",
              D.fatal, afmPos);
            D.I(lnum); D.End
          END;
          at := 0;
          IF Literal(line^, at, "UnderlineThickness ")
            & Real(line^, at, flUnderThick) THEN END;
          underThick := Libc.Int(flUnderThick);
          utFound := TRUE
        ELSIF LS.Equal(command.s^, "XHeight") THEN
          IF xhFound THEN
            D.Begin(37, 28, "XHeight found twice in font file (line %d)",
              D.fatal, afmPos);
            D.I(lnum); D.End
          END;
          at := 0;
          IF Literal(line^, at, "XHeight ") & Real(line^, at, flXh) THEN END;
          xh2 := Libc.Int(flXh / 2);
          xhFound := TRUE
        ELSIF LS.Equal(command.s^, "FontName") THEN
          IF fontNameFound THEN
            LineError(29, "FontName found twice in font file %s (line %d)",
              D.fatal, afmPos, fnum, lnum)
          END;
          at := 0;
          IF Literal(line^, at, "FontName ") & Token(line^, at, command) THEN END;
          IF command.s[0] = 0X THEN
            LineError(30, "FontName empty in font file %s (line %d)",
              D.fatal, afmPos, fnum, lnum)
          END;
          psName := Text(fontName);
          IF ~LS.Equal(command.s^, psName^) THEN
            D.Begin(37, 31, "FontName in font file (%s) and %s (%s) disagree",
              D.warn, afmPos);
            D.S(command.s^); D.S(K.fontdef); D.S(psName^); D.End
          END;
          fontNameFound := TRUE
        ELSIF LS.Equal(command.s^, "FontBBox") THEN
          IF bboxFound THEN
            LineError(69, "FontBBox found twice in font file %s (line %d)",
              D.fatal, afmPos, fnum, lnum)
          END;
          at := 0; n := 0;
          IF Literal(line^, at, "FontBBox ") THEN
            WHILE (n < 4) & Int(line^, at, v) DO bbox[n] := v; INC(n) END
          END;
          IF n # 4 THEN
            LineError(70, "FontBBox format error in font file %s (line %d)",
              D.fatal, afmPos, fnum, lnum)
          END;
          bboxFound := TRUE
        ELSIF LS.Equal(command.s^, "IsFixedPitch") THEN
          at := 0;
          IF Literal(line^, at, "IsFixedPitch ") & Token(line^, at, command) THEN
          END;
          IF LS.Equal(command.s^, "true") THEN fixedPitch := TRUE END
        (* the descriptor's values, which the C does not read: bad ones
           are ignored, as a missing one is *)
        ELSIF LS.Equal(command.s^, "ItalicAngle") THEN
          at := 0;
          IF Literal(line^, at, "ItalicAngle ") & Real(line^, at, rv) THEN
            f.desc.italicAngle := rv
          END
        ELSIF LS.Equal(command.s^, "Ascender") THEN
          at := 0;
          IF Literal(line^, at, "Ascender ") & Real(line^, at, rv) THEN
            f.desc.ascent := Libc.Int(rv); ascFound := TRUE
          END
        ELSIF LS.Equal(command.s^, "Descender") THEN
          at := 0;
          IF Literal(line^, at, "Descender ") & Real(line^, at, rv) THEN
            f.desc.descent := Libc.Int(rv); descFound := TRUE
          END
        ELSIF LS.Equal(command.s^, "CapHeight") THEN
          at := 0;
          IF Literal(line^, at, "CapHeight ") & Real(line^, at, rv) THEN
            f.desc.capHeight := Libc.Int(rv); capFound := TRUE
          END
        ELSIF LS.Equal(command.s^, "StdVW") THEN
          at := 0;
          IF Literal(line^, at, "StdVW ") & Real(line^, at, rv) THEN
            f.desc.stemV := Libc.Int(rv); stemFound := TRUE
          END
        ELSIF LS.Equal(command.s^, "Weight") THEN
          at := 0;
          IF Literal(line^, at, "Weight ") & Token(line^, at, command) THEN
            bold := LS.Equal(command.s^, "Bold") OR LS.Equal(command.s^, "Black")
              OR LS.Equal(command.s^, "Heavy") OR LS.Equal(command.s^, "Demi")
              OR LS.Equal(command.s^, "Semibold") OR LS.Equal(command.s^, "SemiBold")
              OR LS.Equal(command.s^, "Demibold") OR LS.Equal(command.s^, "DemiBold")
              OR LS.Equal(command.s^, "Ultra")
          END
        ELSIF LS.Equal(command.s^, "EncodingScheme") THEN
          (* a font with its own glyphs, such as Symbol, is symbolic *)
          at := 0;
          IF Literal(line^, at, "EncodingScheme ") & Token(line^, at, command) THEN
            f.desc.symbolic := LS.Equal(command.s^, "FontSpecific")
          END
        ELSIF LS.Equal(command.s^, "StartCharMetrics") THEN
          IF ~fontNameFound THEN
            FileError(32, "FontName missing in file %s", afmPos, fnum)
          END;
          IF ~xhFound THEN xh2 := defaultXHeight DIV 2 END;
          ReadCharMetrics(f, facew, fixedPitch, xh2, fnum, lnum, fp, afmPos)
        ELSIF metrics & C.kern & LS.Equal(command.s^, "StartKernPairs") THEN
          ReadKernPairs(f, facew, line^, fnum, lnum, fp, afmPos)
        END
      END
    END;
    IF ~ended THEN
      FileError(38, "EndFontMetrics missing from font file %s", afmPos, fnum)
    END;
    IF LoutIO.Close(fp) THEN END;

    (* the descriptor, finished: a missing ascender, descender or cap
       height from the bounding box, and a missing StdVW, which half the
       AFM files lack, guessed from the weight as other PDF writers do *)
    IF ~ascFound THEN f.desc.ascent := bbox[3] END;
    IF ~descFound THEN f.desc.descent := bbox[1] END;
    IF ~capFound THEN f.desc.capHeight := f.desc.ascent END;
    IF ~stemFound THEN
      IF bold THEN f.desc.stemV := 140 ELSE f.desc.stemV := 80 END
    END
  END;
  FOR n := 0 TO 3 DO f.desc.bbox[n] := bbox[n] END;
  f.desc.fixedPitch := fixedPitch;

  (* the first size, finished *)
  IF metrics THEN
    firstSize.fontXheight2 := xh2;
    firstSize.fontBboxLly := bbox[1] - xh2;
    firstSize.fontBboxUry := bbox[3] - xh2
  ELSE
    firstSize.fontXheight2 := Quot(C.plainCharHeight, 4);
    firstSize.fontBboxLly := -Quot(C.plainCharHeight, 2);
    firstSize.fontBboxUry := Quot(C.plainCharHeight, 2)
  END;
  ch := Maps.CharEncoding("space", firstSize.fontMapping);
  IF ch = 0X THEN firstSize.fontSpacewidth := 0
  ELSE f.GetMetrics(ch, m); firstSize.fontSpacewidth := m.right
  END;

  (* the extra AFM file, if any *)
  IF extra # NIL THEN
    extraPos := extra(N.Word).pos;
    t := Text(extra);
    efnum := F.DefineFile(t^, "", extraPos, F.fontFile, F.fontPath);
    fp := F.OpenFile(efnum, FALSE, FALSE);
    IF fp = NIL THEN
      FileError(39, "cannot open extra font file %s", extraPos, efnum)
    END;
    lnum := 0;
    WHILE LoutIO.ReadLine(fp, b) DO
      INC(lnum); line := b.s; at := 0;
      IF Token(line^, at, command) & (command.s[0] = "S") THEN
        IF LS.Equal(command.s^, "StartExtraCharMetrics") THEN
          ReadCharMetrics(f, facew, fixedPitch, xh2, efnum, lnum, fp, afmPos)
        ELSIF LS.Equal(command.s^, "StartBuildComposites") THEN
          ReadCompositeMetrics(f, facew, extraPos, efnum, lnum, fp)
        END
      END
    END;
    IF LoutIO.Close(fp) THEN END
  END;

  f.table := firstSize; f.face := facew;
  f.underlinePos := xh2 - underPos; f.underlineThick := underThick;

  (* under -8, a face that is recoded may have pages (Phase 14.5): a
     face not recoded is set by its font's own encoding, which polout
     cannot extend *)
  IF Ch.utf8 & facew.fontRecoded THEN
    NEW(e); e.src := NIL; e.tried := FALSE;
    e.xh2 := xh2; e.fixedPitch := fixedPitch; e.base := facew;
    e.pages := NIL; e.last := NIL;
    IF f.open # NIL THEN e.afm := 0; e.open := f.open.font
    ELSE e.afm := fnum; e.open := NIL
    END;
    f.extra := e
  END;
  Add(f);
  RETURN facew
END FontRead;

(* FontChange's @Font options that are single words: whether s is one,
   and if so, its change made to style *)
PROCEDURE Option(VAR style: N.Style; s: ARRAY OF CHAR): BOOLEAN;
BEGIN
  IF LS.Equal(s, "smallcaps") THEN style.smallCaps := N.smallCapsOn
  ELSIF LS.Equal(s, "nosmallcaps") THEN style.smallCaps := N.smallCapsOff
  ELSIF LS.Equal(s, "baselinemark") THEN style.baselinemark := TRUE
  ELSIF LS.Equal(s, "xheight2mark") THEN style.baselinemark := FALSE
  ELSIF LS.Equal(s, "nostrut") THEN style.strut := FALSE
  ELSIF LS.Equal(s, "strut") THEN style.strut := TRUE
  ELSIF LS.Equal(s, "lig") THEN style.ligatures := TRUE
  ELSIF LS.Equal(s, "nolig") THEN style.ligatures := FALSE
  ELSE RETURN FALSE
  END;
  RETURN TRUE
END Option;

(* FontChange's end: face's size flen, the size it has, or else a new
   one, scaled from its first; pos is where a message that there are
   too many fonts goes *)
PROCEDURE SizeOf(face: N.Word; flen: INTEGER; pos: D.Pos): N.Word;
  VAR link, y: Node; fsize, old, new: N.Word; cur, nf: Font;
BEGIN
  link := L.NextDown(L.NextDown(L.Down(face)));
  WHILE link # face DO
    y := L.Child(link); fsize := y(N.Word);
    IF fsize.fontSize = flen THEN RETURN fsize END;
    link := L.NextDown(link)
  END;

  INC(count);
  IF count > maxFont THEN
    D.Begin(37, 51, "too many different fonts and sizes (max is %d)",
      D.fatal, pos);
    D.I(maxFont); D.End
  END;
  y := L.Child(L.NextDown(L.NextDown(L.Down(face)))); old := y(N.Word);
  new := L.MakeWord(N.word, old.text^, D.none);
  L.Link(face, new);
  new.fontNum := count;
  IF C.backEnd # C.plain THEN new.fontSize := flen
  ELSE new.fontSize := old.fontSize
  END;
  new.fontXheight2 := Scale(old.fontXheight2, new.fontSize, old.fontSize);
  new.fontBboxLly := Scale(old.fontBboxLly, new.fontSize, old.fontSize);
  new.fontBboxUry := Scale(old.fontBboxUry, new.fontSize, old.fontSize);
  new.fontRecoded := old.fontRecoded;
  new.fontMapping := old.fontMapping;
  new.fontSpacewidth := Scale(old.fontSpacewidth, new.fontSize, old.fontSize);
  cur := fonts[old.fontNum];
  nf := cur.Scaled(new.fontSize, old.fontSize);
  nf.table := new; nf.face := face;
  nf.underlinePos := Scale(cur.underlinePos, new.fontSize, old.fontSize);
  nf.underlineThick := Scale(cur.underlineThick, new.fontSize, old.fontSize);
  Add(nf);
  RETURN new
END SizeOf;

(* FontChange(style, x): style's font changed as @Font's left parameter
   x asks, e.g. from Times Base 12p to Times Base 9p by -3p, and its
   other options. Empty words and null objects in x do nothing. *)
PROCEDURE Change*(VAR style: N.Style; x: Node);
  VAR par: ARRAY 3 OF N.Word; num, i, flen, inc: INTEGER; c: CHAR;
    link, y: Node; w, requestedFamily, requestedFace, requestedSize,
    family, face, fsize: N.Word; tmpf: REAL; p: D.Pos;
    gp: N.Gap; cur, nf: Font; s: LS.String;
BEGIN
  ASSERT(style.font <= count, broken);
  N.GetPos(x, p);

  (* the options done, and the other words of x put in par[0 .. num-1] *)
  num := 0;
  IF x.kind = N.nullClos THEN (* nothing to do *)
  ELSIF N.IsWord(x.kind) THEN
    w := x(N.Word);
    IF Option(style, w.text^) THEN
    ELSIF LS.Equal(w.text^, "setsmallcaps") THEN
      D.Begin(37, 65, "%s in left parameter of %s must be followed by a value",
        D.warn, p);
      D.S("setsmallcaps"); D.S(K.font); D.End
    ELSIF w.text[0] # 0X THEN par[num] := w; INC(num)
    END
  ELSIF x.kind = N.acat THEN
    link := L.Down(x);
    WHILE link # x DO
      y := L.Child(link);
      IF (y.kind = N.gapObj) OR (y.kind = N.nullClos) THEN (* skipped *)
      ELSIF N.IsWord(y.kind) THEN
        w := y(N.Word);
        IF Option(style, w.text^) THEN
        ELSIF LS.Equal(w.text^, "setsmallcaps") THEN
          IF (L.NextDown(link) = x) OR (L.NextDown(L.NextDown(link)) = x) THEN
            D.Begin(37, 65, "%s in %s must be followed by a value", D.warn, p);
            D.S("setsmallcaps"); D.S(K.font); D.End
          ELSE
            y := L.Child(L.NextDown(L.NextDown(link)));
            IF ~N.IsWord(y.kind) THEN
              D.Begin(37, 66, "%s in %s must be followed by a word", D.warn, p);
              D.S("setsmallcaps"); D.S(K.font); D.End
            ELSE
              s := y(N.Word).text;
              IF ~Libc.ScanReal(s^, 0, tmpf) THEN
                D.Begin(37, 67, '%s in %s followed by "%s" (should be number)',
                  D.warn, p);
                D.S("setsmallcaps"); D.S(K.font); D.S(s^); D.End
              ELSIF (tmpf <= 0) OR (tmpf >= 10) THEN
                D.Begin(37, 68, '%s in %s followed by unreasonable number "%s"',
                  D.warn, p);
                D.S("setsmallcaps"); D.S(K.font); D.S(s^); D.End
              ELSE style.smallcapsLen := Libc.FloatInt(tmpf * N.fr)
              END
            END;
            link := L.NextDown(L.NextDown(link))
          END
        ELSIF w.text[0] # 0X THEN
          IF num >= 3 THEN
            D.Begin(37, 40, "error in left parameter of %s", D.warn, p);
            D.S(K.font); D.End;
            RETURN
          END;
          par[num] := w; INC(num)
        END
      ELSE
        D.Begin(37, 41, "error in left parameter of %s", D.warn, p);
        D.S(K.font); D.End;
        RETURN
      END;
      link := L.NextDown(link)
    END
  ELSE
    D.Begin(37, 42, "error in left parameter of %s", D.warn, p);
    D.S(K.font); D.End;
    RETURN
  END;
  IF num = 0 THEN RETURN END;

  (* the size, if any: the first word beginning with +, - or a digit *)
  requestedSize := NIL;
  i := 0;
  WHILE i < num DO
    c := par[i].text[0];
    IF (c = "+") OR (c = "-") OR (c >= "0") & (c <= "9") THEN
      requestedSize := par[i];
      FOR i := i + 1 TO num - 1 DO par[i - 1] := par[i] END;
      DEC(num); i := num
    END;
    INC(i)
  END;

  (* the rest are the family and face *)
  CASE num OF
  | 0: requestedFamily := NIL; requestedFace := NIL
  | 1: requestedFamily := NIL; requestedFace := par[0]
  | 2: requestedFamily := par[0]; requestedFace := par[1]
  ELSE
    D.Begin(37, 43, "error in left parameter of %s", D.warn, p);
    D.S(K.font); D.End;
    RETURN
  END;

  (* the first font must have all three *)
  IF (style.font = 0) & ((requestedSize = NIL) OR (requestedFamily = NIL)
      OR (requestedFace = NIL)) THEN
    D.Error(37, 44, "initial font must have family, face and size",
      D.fatal, p)
  END;
  IF style.font # 0 THEN cur := fonts[style.font] ELSE cur := NIL END;

  (* the family, found or the current one *)
  family := NIL;
  IF requestedFamily # NIL THEN
    family := FindWord(fontRoot, L.Down(fontRoot), requestedFamily.text^)
  ELSE
    ASSERT(L.Up(cur.table) # cur.table, broken);
    y := L.Parent(L.Up(cur.table));
    y := L.Parent(L.Up(y));
    family := y(N.Word)
  END;

  (* the face, found in the family or the current one *)
  face := NIL;
  IF family # NIL THEN
    IF requestedFace # NIL THEN
      face := FindWord(family, L.Down(family), requestedFace.text^)
    ELSE
      y := L.Parent(L.Up(cur.table)); face := y(N.Word)
    END
  END;

  (* or else read from the font databases *)
  IF face = NIL THEN
    ASSERT((family # NIL) OR (requestedFamily # NIL), broken);
    ASSERT(requestedFace # NIL, broken);
    IF family # NIL THEN requestedFamily := family END;
    face := FontRead(requestedFamily.text^, requestedFace.text^, x);
    IF face = NIL THEN
      (* a family given where a face should be? *)
      N.GetPos(requestedFace, p);
      IF FindWord(fontRoot, L.Down(fontRoot), requestedFace.text^) # NIL THEN
        D.Begin(37, 45, "font family name %s must be followed by a face name",
          D.warn, p);
        D.S(requestedFace.text^); D.End
      ELSE
        D.Begin(37, 46,
          "no database contains a font with family name %s and face name %s",
          D.warn, p);
        D.S(requestedFamily.text^); D.S(requestedFace.text^); D.End
      END;
      RETURN
    END
  END;
  ASSERT((L.Down(face) # face) & (L.NextDown(L.Down(face)) # face)
    & (L.NextDown(L.NextDown(L.Down(face))) # face), broken);

  (* the size, flen *)
  IF requestedSize = NIL THEN flen := cur.table.fontSize
  ELSE
    Gaps.GetGap(requestedSize, style, gp, inc);
    N.GetPos(requestedSize, p);
    IF (gp.mode # N.edgeMode) OR (gp.units # N.fixedUnit) THEN
      IF style.font = 0 THEN  (* no size to fall back on *)
        D.Begin(37, 48, "no current font on which to base size change %s",
          D.fatal, p);
        D.S(requestedSize.text^); D.End
      END;
      D.Begin(37, 47, "syntax error in font size %s; ignoring it", D.warn, p);
      D.S(requestedSize.text^); D.End;
      flen := cur.table.fontSize
    ELSIF inc = N.gapAbs THEN flen := gp.width
    ELSIF style.font = 0 THEN
      D.Begin(37, 48, "no current font on which to base size change %s",
        D.fatal, p);
      D.S(requestedSize.text^); D.End
    ELSIF inc = N.gapInc THEN flen := cur.table.fontSize + gp.width
    ELSIF inc = N.gapDec THEN flen := cur.table.fontSize - gp.width
    ELSE
      N.GetPos(x, p);
      D.Begin(37, 49, "FontChange: %d", D.intern, p); D.I(inc); D.End
    END
  END;
  IF flen <= 0 THEN
    N.GetPos(requestedSize, p);
    D.Begin(37, 50, "%s %s ignored (result is not positive)", D.warn, p);
    D.S(requestedSize.text^); D.S(K.font); D.End;
    RETURN
  END;

  (* the face's size flen, made if it has not got it; a page's face
     is never current, but its base face would be *)
  IF C.backEnd = C.plain THEN flen := C.plainCharHeight END;
  nf := fonts[face.fontNum];
  IF nf IS PageFont THEN face := nf(PageFont).extra.base END;
  N.GetPos(x, p);
  fsize := SizeOf(face, flen, p);
  style.font := fsize.fontNum;
  N.SetGap(style.spaceGap, style.spaceGap.nobreak, FALSE, TRUE,
    N.fixedUnit, N.edgeMode, fsize.fontSpacewidth)
END Change;

(* FontKernLength(fnum, unacc_map, ch1, ch2): the kern between ch1 and
   ch2 in font f, whose mapping is m; or if they have none, between
   their unaccented forms; or 0 *)
PROCEDURE KernLength*(f: Font; m: INTEGER; ch1, ch2: CHAR): INTEGER;
  VAR k: INTEGER; u1, u2: CHAR;
BEGIN
  IF f.Kern(ch1, ch2, k) THEN RETURN k END;
  u1 := Maps.Map(m, Maps.unaccented, ch1);
  u2 := Maps.Map(m, Maps.unaccented, ch2);
  IF ((u1 # ch1) OR (u2 # ch2)) & f.Kern(u1, u2, k) THEN RETURN k END;
  RETURN 0
END KernLength;

(* FontFamilyAndFace(fnum): "family face" *)
PROCEDURE FamilyAndFace*(fnum: INTEGER): LS.String;
  VAR face, family: Node; b: LS.Buffer; fa, fc: LS.String;
BEGIN
  ASSERT(fnum <= count, broken);
  face := L.Parent(L.Up(fonts[fnum].table)); family := L.Parent(L.Up(face));
  fa := Text(family); fc := Text(face);
  IF LS.Length(fa^) + LS.Length(fc^) + 1 > maxFamilyAndFace THEN
    D.Begin(37, 63, "family and face names %s %s are too long", D.fatal,
      D.none);
    D.S(fa^); D.S(fc^); D.End
  END;
  LS.Clear(b); LS.Append(b, fa^); LS.Char(b, " "); LS.Append(b, fc^);
  RETURN LS.Result(b)
END FamilyAndFace;

(* UTF-8 input (Phase 14.4) *)

(* t := r as Unicode writes it, with at least four hex digits and after
   prefix: "U+0119", "uni0119" *)
PROCEDURE Hex(r: LONGINT; prefix: ARRAY OF CHAR; VAR t: LS.Buffer);
  CONST digits = "0123456789ABCDEF";
  VAR h: ARRAY 12 OF CHAR; n: INTEGER;
BEGIN
  n := 0;
  REPEAT h[n] := digits[r MOD 16]; r := r DIV 16; INC(n)
  UNTIL (r = 0) & (n >= 4);
  LS.Clear(t); LS.Append(t, prefix);
  WHILE n > 0 DO DEC(n); LS.Char(t, h[n]) END
END Hex;

(* t := character r as a message gives it: U+0119, or a glyph rune's
   name (decision 42) *)
PROCEDURE Character(r: LONGINT; VAR t: LS.Buffer);
  VAR name: LS.String;
BEGIN
  IF r >= Maps.glyphRunes THEN
    name := Maps.GlyphName(r); LS.Clear(t); LS.Append(t, name^)
  ELSE Hex(r, "U+", t)
  END
END Character;

(* Warning 37.80: Unicode r has no code in font fnum *)
PROCEDURE NoCode(r: LONGINT; fnum: INTEGER; pos: D.Pos);
  VAR t: LS.Buffer; ff: LS.String;
BEGIN
  Character(r, t);
  ff := FamilyAndFace(fnum);
  D.Begin(37, 80, "character %s replaced by space (no code for it in font %s)",
    D.warn, pos);
  D.S(t.s^); D.S(ff^); D.End
END NoCode;

(* Warning 37.81: Unicode r has no room in font fnum: a word has more
   characters beyond ASCII than a page can hold (Phase 14.5) *)
PROCEDURE NoRoom(r: LONGINT; fnum: INTEGER; pos: D.Pos);
  VAR t: LS.Buffer; ff: LS.String;
BEGIN
  Character(r, t);
  ff := FamilyAndFace(fnum);
  D.Begin(37, 81,
    "character %s replaced by space (too many different characters in one word for font %s)",
    D.warn, pos);
  D.S(t.s^); D.S(ff^); D.End
END NoRoom;

(* Any glyph (Phase 14.5) *)

(* ReadGlyphs: every glyph of the AFM file of e, numbered fnum, as
   ReadCharMetrics and ReadKernPairs read them but by name, the glyphs
   the mapping has no code for among them; NIL if it cannot be opened
   again. Its errors were reported when the face was read. *)
PROCEDURE ReadGlyphs(e: Extra): G.Source;
  CONST maxL = 16;
  VAR fp: LoutIO.File; b, command, name, t1, t2: LS.Buffer; line: LS.String;
    src: G.Source; i, at: LONGINT; box: G.Box; r: REAL; fl: ARRAY 4 OF REAL;
    k, nl: INTEGER; inMetrics, inKerns, named, wxFound: BOOLEAN;
    names: ARRAY 3 OF LS.String; succ, lig: ARRAY maxL OF LS.String;

  (* t without the ";" that may end it *)
  PROCEDURE Bare(VAR t: LS.Buffer): LS.String;
    VAR n: LONGINT; s: LS.String;
  BEGIN
    s := LS.New(t.s^); n := LS.Length(s^);
    IF (n > 0) & (s[n - 1] = ";") THEN s[n - 1] := 0X END;
    RETURN s
  END Bare;

BEGIN
  fp := F.OpenFile(e.afm, FALSE, FALSE);
  IF fp = NIL THEN RETURN NIL END;
  src := G.NewAfm(); inMetrics := FALSE; inKerns := FALSE;
  LS.Clear(command); LS.Clear(name); LS.Clear(t1); LS.Clear(t2);
  WHILE LoutIO.ReadLine(fp, b) DO
    line := b.s; at := 0; LS.Clear(command);
    IF Token(line^, at, command) THEN END;
    IF inMetrics THEN
      IF LS.Equal(command.s^, "EndCharMetrics") THEN inMetrics := FALSE
      ELSE
        (* one glyph: its fields, each ended by ";" *)
        named := FALSE; wxFound := FALSE; nl := 0;
        box.wx := 0; box.llx := 0; box.lly := 0; box.urx := 0; box.ury := 0;
        i := 0;
        WHILE line[i] # 0X DO
          at := i; LS.Clear(command);
          IF Token(line^, at, command) THEN END;
          IF LS.Equal(command.s^, "N") THEN
            LS.Clear(name);
            IF Token(line^, at, name) THEN
              names[0] := Bare(name); named := names[0][0] # 0X
            END
          ELSIF LS.Equal(command.s^, "WX") THEN
            IF Real(line^, at, r) THEN box.wx := Libc.Int(r); wxFound := TRUE END
          ELSIF LS.Equal(command.s^, "B") THEN
            k := 0;
            WHILE (k < 4) & Real(line^, at, r) DO fl[k] := r; INC(k) END;
            IF k = 4 THEN
              box.llx := Libc.Int(fl[0]); box.lly := Libc.Int(fl[1]);
              box.urx := Libc.Int(fl[2]); box.ury := Libc.Int(fl[3])
            END
          ELSIF LS.Equal(command.s^, "L") & (nl < maxL) THEN
            LS.Clear(t1); LS.Clear(t2);
            IF Token(line^, at, t1) & Token(line^, at, t2) THEN
              succ[nl] := Bare(t1); lig[nl] := Bare(t2); INC(nl)
            END
          END;
          WHILE (line[i] # ";") & (line[i] # 0X) DO INC(i) END;
          IF line[i] = ";" THEN INC(i) END;
          WHILE IsSpace(line[i]) DO INC(i) END
        END;
        IF named & wxFound THEN
          box.ink := (box.llx # 0) OR (box.lly # 0) OR (box.urx # 0)
            OR (box.ury # 0);
          G.AddGlyph(src, names[0]^, box);
          FOR k := 0 TO nl - 1 DO
            names[1] := succ[k]; names[2] := lig[k];
            G.AddLigature(src, names, 3)
          END
        END
      END
    ELSIF inKerns THEN
      IF LS.Equal(command.s^, "EndKernPairs") THEN inKerns := FALSE
      ELSE
        at := 0; LS.Clear(t1); LS.Clear(t2);
        IF Literal(line^, at, "KPX ") & Token(line^, at, t1)
            & Token(line^, at, t2) & Real(line^, at, r) THEN
          k := Libc.Int(r);
          IF k # 0 THEN G.AddKern(src, t1.s^, t2.s^, k) END
        END
      END
    ELSIF LS.Equal(command.s^, "StartCharMetrics") THEN inMetrics := TRUE
    ELSIF LS.Equal(command.s^, "StartKernPairs") & C.kern
        & (C.backEnd # C.plain) THEN
      inKerns := TRUE
    END
  END;
  IF LoutIO.Close(fp) THEN END;
  G.Finish(src);
  RETURN src
END ReadGlyphs;

(* e's glyphs, read the first time they are needed; NIL if they cannot
   be *)
PROCEDURE SourceOf(e: Extra): G.Source;
BEGIN
  IF ~e.tried THEN
    e.tried := TRUE;
    IF e.open # NIL THEN e.src := G.NewOpen(e.open)
    ELSE e.src := ReadGlyphs(e)
    END
  END;
  RETURN e.src
END SourceOf;

(* The metrics of a glyph whose box is box at the face's first size, as
   ReadCharMetrics makes them *)
PROCEDURE BoxMetrics(e: Extra; VAR box: G.Box; VAR m: Metrics);
BEGIN
  IF C.backEnd = C.plain THEN
    m.left := 0; m.down := -Quot(C.plainCharHeight, 2);
    m.right := C.plainCharWidth; m.up := Quot(C.plainCharHeight, 2);
    m.lastAdjust := 0
  ELSE
    m.left := box.llx; m.down := box.lly - e.xh2;
    m.right := box.wx; m.up := box.ury - e.xh2;
    IF (box.urx = 0) OR (box.wx = 0) OR e.fixedPitch THEN m.lastAdjust := 0
    ELSE m.lastAdjust := box.urx - box.wx
    END
  END
END BoxMetrics;

(* The glyph of Unicode r in e's font, G.none if none: the glyph the
   font maps r to, or else that of r's code in the face's mapping m;
   a glyph rune's, the glyph of its name (decision 42) *)
PROCEDURE GlyphOf(e: Extra; m: INTEGER; r: LONGINT): LONGINT;
  VAR g: LONGINT; c: CHAR; name: LS.String;
BEGIN
  IF r >= Maps.glyphRunes THEN
    name := Maps.GlyphName(r); RETURN e.src.ByName(name^)
  END;
  g := e.src.Find(r);
  IF g = G.none THEN
    c := Maps.Code(m, r);
    IF c # 0X THEN name := Maps.CharName(m, c); g := e.src.ByName(name^) END
  END;
  RETURN g
END GlyphOf;

(* Whether name is an ASCII letter's and one accent's: "eogonek" *)
PROCEDURE Accented(VAR name: ARRAY OF CHAR): BOOLEAN;
  VAR i: INTEGER; a: ARRAY 16 OF CHAR;
BEGIN
  IF ~((CAP(name[0]) >= "A") & (CAP(name[0]) <= "Z")) THEN RETURN FALSE END;
  i := 1;
  WHILE (name[i] # 0X) & (i < 15) DO a[i - 1] := name[i]; INC(i) END;
  IF name[i] # 0X THEN RETURN FALSE END;
  a[i - 1] := 0X;
  RETURN (a = "acute") OR (a = "grave") OR (a = "circumflex")
    OR (a = "dieresis") OR (a = "tilde") OR (a = "ring") OR (a = "cedilla")
    OR (a = "caron") OR (a = "breve") OR (a = "macron") OR (a = "ogonek")
    OR (a = "dotaccent") OR (a = "hungarumlaut") OR (a = "commaaccent")
END Accented;

(* Unicode r, whose glyph is g, given page pg's next code, which is
   returned; 0X if pg is full. Its metrics are put in each of the
   page's sizes; its unaccented form is the ASCII letter its glyph's
   name begins with, if the name is a letter's and an accent's; its
   upper and lower cases are its Unicode partners, if they have codes,
   and it theirs, for small capitals (decision 38). *)
PROCEDURE AddCode(e: Extra; pg: Page; r, g: LONGINT): CHAR;
  VAR b: LS.Buffer; c, pc: CHAR; box: G.Box; m0, m: Metrics; link, y: Node;
    first, sz: N.Word; f: AfmFont; ru, up, lo: Utf8.Rune;
BEGIN
  e.src.Name(g, b);
  IF b.s[0] = 0X THEN
    IF r >= 10000H THEN Hex(r, "u", b)
    ELSIF r > 0 THEN Hex(r, "uni", b)
    ELSE LS.Clear(b); LS.Append(b, "glyph"); LS.Int(b, g)
    END
  END;
  c := Maps.AddChar(pg.map, b.s^, r);
  IF c = 0X THEN RETURN 0X END;
  pg.glyph[ORD(c)] := g;
  IF pg.open # NIL THEN pg.open.gid[ORD(c)] := g END;

  (* its metrics in each size, scaled from the first *)
  e.src.GetBox(g, box); BoxMetrics(e, box, m0);
  link := L.NextDown(L.NextDown(L.Down(pg.face)));
  y := L.Child(link); first := y(N.Word);
  WHILE link # pg.face DO
    y := L.Child(link); sz := y(N.Word);
    f := fonts[sz.fontNum](AfmFont);
    m.left := Scale(m0.left, sz.fontSize, first.fontSize);
    m.right := Scale(m0.right, sz.fontSize, first.fontSize);
    m.down := Scale(m0.down, sz.fontSize, first.fontSize);
    m.up := Scale(m0.up, sz.fontSize, first.fontSize);
    m.lastAdjust := Scale(m0.lastAdjust, sz.fontSize, first.fontSize);
    f.metrics[ORD(c)] := m; f.lig[ORD(c)] := 0;
    link := L.NextDown(link)
  END;

  IF Accented(b.s^) THEN Maps.SetMap(pg.map, Maps.unaccented, c, b.s[0]) END;

  IF (r > 0) & (r <= 10FFFFH) THEN
    ru := SHORT(r);
    up := U.ToUpper(ru);
    IF up # ru THEN
      pc := Maps.Code(pg.map, up);
      IF pc # 0X THEN
        Maps.SetMap(pg.map, Maps.upper, c, pc);
        IF (pc >= 80X) & (U.ToLower(up) = ru) THEN
          Maps.SetMap(pg.map, Maps.lower, pc, c)
        END
      END
    END;
    lo := U.ToLower(ru);
    IF lo # ru THEN
      pc := Maps.Code(pg.map, lo);
      IF pc # 0X THEN
        Maps.SetMap(pg.map, Maps.lower, c, pc);
        IF (pc >= 80X) & (U.ToUpper(lo) = ru) THEN
          Maps.SetMap(pg.map, Maps.upper, pc, c)
        END
      END
    END
  END;
  RETURN c
END AddCode;

(* The glyphs of the ligatures of face bf, a face of e, whose
   characters are all below 128 but the ligature's own: gs[0 .. n-1],
   each once, with us[k] the Unicode of gs[k]'s code in bf. A new page
   gives each a code, so that a word set in the page has the ligatures
   it would have in the face. Each list of bf.lig is: c, the characters
   following, the ligature, 0; and a 0 after the last. *)
PROCEDURE Ligatures(e: Extra; bf: AfmFont; VAR gs, us: Longs;
                    VAR n: INTEGER);
  VAR c, a, z, k, lc, g: LONGINT; name: LS.String; ok, dup: BOOLEAN;
    i: INTEGER;
BEGIN
  NEW(gs, maxChars); NEW(us, maxChars); n := 0;
  FOR c := 1 TO 127 DO
    IF bf.lig[c] > 1 THEN
      a := bf.lig[c] + maxChars;
      WHILE Lig(bf, a) = c DO
        z := a + 1; WHILE Lig(bf, z) # 0 DO INC(z) END;
        lc := Lig(bf, z - 1);  (* the ligature *)
        ok := lc >= 128;
        FOR k := a + 1 TO z - 2 DO ok := ok & (Lig(bf, k) < 128) END;
        IF ok THEN
          IF bf.open # NIL THEN g := bf.open.gid[lc]
          ELSE
            name := Maps.CharName(e.base.fontMapping, CHR(lc));
            g := e.src.ByName(name^)
          END;
          dup := FALSE; i := 0;
          WHILE ~dup & (i < n) DO dup := gs[i] = g; INC(i) END;
          IF (g > 0) & ~dup & (n < maxChars) THEN
            gs[n] := g;
            us[n] := Maps.Unicode(e.base.fontMapping, CHR(lc));
            INC(n)
          END
        END;
        a := z + 1
      END
    END
  END
END Ligatures;

(* The codes a new page of face f, of e, has free for a word, at
   least: a ligature's glyph that is also one of a code below 128 is
   not given another code *)
PROCEDURE NewRoom(e: Extra; f: AfmFont): INTEGER;
  VAR gs, us: Longs; n: INTEGER;
BEGIN
  n := 0;
  IF C.backEnd # C.plain THEN Ligatures(e, f, gs, us, n) END;
  RETURN maxChars - 128 - n
END NewRoom;

(* A new page of e's face: a face polout makes, after the family's
   others, whose mapping's codes below 128 are the face's, and whose
   first size is the face's first's; pos is where a message that there
   are too many fonts goes *)
PROCEDURE NewPage(e: Extra; pos: D.Pos): Page;
  VAR pg: Page; face, ps, mw, first, size: N.Word; y, family: Node;
    bf: AfmFont; f: PageFont; o: OpenFont; c, k: LONGINT;
    t, name: LS.String; b: LS.Buffer; gs, us: Longs; n: INTEGER;
BEGIN
  family := L.Parent(L.Up(e.base));
  face := L.MakeWord(N.word, e.base.text^, e.base.pos);
  face.fontRecoded := TRUE;
  face.fontMapping := Maps.NewPage(e.base.fontMapping);
  face.fontPage := 0;
  L.Link(family, face);

  (* its PostScript name and metrics file's, the face's *)
  y := L.Child(L.Down(e.base)); t := Text(y);
  ps := L.MakeWord(N.word, t^, D.none); L.Link(face, ps);
  y := L.Child(L.NextDown(L.Down(e.base))); t := Text(y);
  mw := L.MakeWord(N.word, t^, D.none); L.Link(face, mw);

  (* its first size, the face's first's *)
  INC(count);
  IF count > maxFont THEN
    D.Begin(37, 21, "too many different fonts and sizes (maximum is %d)",
      D.fatal, pos);
    D.I(maxFont); D.End
  END;
  y := L.Child(L.NextDown(L.NextDown(L.Down(e.base)))); first := y(N.Word);
  INC(seq); LS.Clear(b); LS.Int(b, seq); t := LS.Result(b);
  size := L.MakeWordTwo(N.word, "fnt", t^, D.none);
  L.Link(face, size);
  size.fontNum := count;
  size.fontSize := first.fontSize;
  size.fontXheight2 := first.fontXheight2;
  size.fontBboxLly := first.fontBboxLly;
  size.fontBboxUry := first.fontBboxUry;
  size.fontSpacewidth := first.fontSpacewidth;
  size.fontRecoded := TRUE;
  size.fontMapping := face.fontMapping;
  face.fontNum := count;

  (* the font: the face's characters below 128 *)
  bf := fonts[first.fontNum](AfmFont);
  NEW(pg); pg.face := face; pg.map := face.fontMapping; pg.next := NIL;
  FOR c := 0 TO maxChars - 1 DO pg.glyph[c] := G.none END;
  NEW(f); InitAfm(f); f.extra := e; f.page := pg;
  FOR c := 1 TO 127 DO
    IF bf.lig[c] # 1 THEN f.lig[c] := 0; f.metrics[c] := bf.metrics[c] END
  END;
  f.desc := bf.desc;
  f.underlinePos := bf.underlinePos; f.underlineThick := bf.underlineThick;
  f.table := size; f.face := face;
  IF bf.open # NIL THEN
    NEW(o); o.font := e.open;
    FOR c := 0 TO maxChars - 1 DO o.gid[c] := 0; o.first[c] := 0 END;
    FOR c := 1 TO 127 DO
      o.gid[c] := bf.open.gid[c];
      IF o.gid[c] > 0 THEN pg.glyph[c] := o.gid[c] END
    END;
    pg.open := o; f.open := o
  ELSE
    pg.open := NIL;
    FOR c := 1 TO 127 DO
      IF bf.lig[c] # 1 THEN
        name := Maps.CharName(e.base.fontMapping, CHR(c));
        pg.glyph[c] := e.src.ByName(name^)
      END
    END
  END;
  Add(f);
  IF e.last = NIL THEN e.pages := pg ELSE e.last.next := pg END;
  e.last := pg;

  (* the glyphs of the face's ligatures of characters below 128, so
     that a word set in the page has the ligatures it would have in the
     face *)
  IF C.backEnd # C.plain THEN
    Ligatures(e, bf, gs, us, n);
    FOR k := 0 TO n - 1 DO
      IF CodeOf(pg, gs[k]) = 0X THEN
        IF AddCode(e, pg, us[k], gs[k]) = 0X THEN END
      END
    END
  END;
  RETURN pg
END NewPage;

(* The characters of word w: runes[0 .. n-1], each its Unicode, or
   -1 - a byte left as it is, and starts[k] the offset in w.text where
   runes[k] begins, starts[n] its end *)
PROCEDURE Runes(w: N.Word; VAR runes, starts: Longs; VAR n: INTEGER);
  VAR i, j, u: LONGINT; r: Utf8.Rune; c: CHAR;
BEGIN
  NEW(runes, LS.Length(w.text^) + 1); NEW(starts, LEN(runes^));
  n := 0; i := 0;
  WHILE w.text[i] # 0X DO
    c := w.text[i]; starts[n] := i;
    IF c < 80X THEN runes[n] := ORD(c); INC(i)
    ELSIF w.textMap = N.utf8Text THEN
      j := i;
      IF Utf8.Decode(w.text^, i, r) THEN runes[n] := r
      ELSE
        (* not UTF-8 (the reader replaced what it read that was not):
           a code put in by a join with a word that was codes *)
        runes[n] := -1 - ORD(c); i := j + 1
      END
    ELSE
      u := Maps.Unicode(w.textMap, c); INC(i);
      IF u >= 0 THEN runes[n] := u ELSE runes[n] := -1 - ORD(c) END
    END;
    INC(n)
  END;
  starts[n] := i
END Runes;

(* Word x's text made codes of its font's mapping, under -8, when
   it is to be set: when it is sized, or made small capitals
   (decision 30); not when Manifest gives it its font, since a word
   given a font is not always set: a file name, a tag, a link's
   target, which must stay as typed. From UTF-8, or from the
   codes of the mapping of a font it had before. A character below 128
   is its own code; one with no code becomes a space (decision 33). A
   word from a library file is codes already, and is left (decision
   32), as is one in a font with no mapping. The text only gets
   shorter, so it is rewritten in place.

   A word with a character the mapping has no code for, but the font
   has a glyph for, is set in a page of its face (decision 35): the
   first that has all its characters beyond ASCII, else the first with
   room for those it lacks, else a new one. If caps, as for small
   capitals, their capitals are counted among them, so that a page
   has a capital for each; else they are added while there is room. *)
PROCEDURE TurnCaps(x: Node; caps: BOOLEAN);
  VAR w, sz: N.Word; m, n, k, nd, missing: INTEGER; j, u: LONGINT;
    r: Utf8.Rune; c: CHAR; f: Font; e: Extra; pg, fit: Page;
    runes, ds, starts: Longs; need, found: BOOLEAN;
    up, lo: Utf8.Rune; g: LONGINT; own: INTEGER;

  (* whether u is one of ds[0 .. nd-1] *)
  PROCEDURE In(u: LONGINT): BOOLEAN;
    VAR j: INTEGER;
  BEGIN
    j := 0; WHILE (j < nd) & (ds[j] # u) DO INC(j) END;
    RETURN j < nd
  END In;

BEGIN
  w := x(N.Word);
  IF ~Ch.utf8 OR (w.textMap = N.rawText) OR (w.wordFont <= 0)
     OR (w.wordFont > count) THEN RETURN
  END;
  f := fonts[w.wordFont];
  m := f.table.fontMapping;
  IF (m = 0) OR (w.textMap = m) THEN RETURN END;

  (* a word in a page's font, whose text is not that page's codes, is
     set again from its base face's size *)
  IF f IS PageFont THEN
    e := f(PageFont).extra;
    sz := SizeOf(e.base, f.table.fontSize, w.pos);
    w.wordFont := sz.fontNum;
    f := fonts[w.wordFont]; m := f.table.fontMapping;
    IF w.textMap = m THEN RETURN END
  END;
  e := NIL;
  IF (f IS AfmFont) & (f(AfmFont).extra # NIL) THEN
    e := f(AfmFont).extra;
    IF SourceOf(e) = NIL THEN e := NIL END
  END;

  Runes(w, runes, starts, n);

  (* whether it needs a page *)
  need := FALSE;
  IF e # NIL THEN
    k := 0;
    WHILE ~need & (k < n) DO
      u := runes[k];
      need := (u >= 128) & (Maps.Code(m, u) = 0X)
        & (GlyphOf(e, m, u) # G.none);
      INC(k)
    END
  END;

  IF ~need THEN
    L.Own(w);  (* a copy may share its text *)
    j := 0;
    FOR k := 0 TO n - 1 DO
      u := runes[k];
      IF u < 0 THEN c := CHR(-1 - u)
      ELSE
        c := Maps.Code(m, u);
        IF c = 0X THEN NoCode(u, w.wordFont, w.pos); c := " " END
      END;
      w.text[j] := c; INC(j)
    END;
    w.text[j] := 0X;
    w.textMap := m;
    RETURN
  END;

  (* its characters beyond ASCII, those with no glyph made spaces, and
     a byte left as it was made Unicode by the face's mapping *)
  NEW(ds, 2 * n); nd := 0;
  FOR k := 0 TO n - 1 DO
    u := runes[k];
    IF u < 0 THEN
      u := Maps.Unicode(m, CHR(-1 - u));
      IF u < 0 THEN u := ORD(" ") END
    END;
    IF (u >= 128) & (GlyphOf(e, m, u) = G.none) THEN
      NoCode(u, w.wordFont, w.pos); u := ORD(" ")
    END;
    runes[k] := u;
    IF (u >= 128) & ~In(u) THEN ds[nd] := u; INC(nd) END
  END;
  own := nd;
  IF caps THEN
    FOR k := 0 TO own - 1 DO
      IF ds[k] <= 10FFFFH THEN
        up := U.ToUpper(SHORT(ds[k]));
        IF (up # ds[k]) & (up >= 128) & ~In(up)
           & (GlyphOf(e, m, up) # G.none) THEN
          ds[nd] := up; INC(nd)
        END
      END
    END
  END;

  (* the page *)
  pg := e.pages; fit := NIL; found := FALSE;
  WHILE ~found & (pg # NIL) DO
    missing := 0;
    FOR k := 0 TO nd - 1 DO
      IF Maps.Code(pg.map, ds[k]) = 0X THEN INC(missing) END
    END;
    IF missing = 0 THEN found := TRUE
    ELSE
      IF (fit = NIL) & (Maps.Room(pg.map) >= missing) THEN fit := pg END;
      pg := pg.next
    END
  END;
  IF ~found THEN
    IF fit # NIL THEN pg := fit ELSE pg := NewPage(e, w.pos) END;
    FOR k := 0 TO nd - 1 DO
      IF Maps.Code(pg.map, ds[k]) = 0X THEN
        IF (AddCode(e, pg, ds[k], GlyphOf(e, m, ds[k])) = 0X)
           & (k < own) THEN
          NoRoom(ds[k], w.wordFont, w.pos)
        END
      END
    END;
    (* their other cases, while there is room, for small capitals *)
    k := 0;
    WHILE (k < nd) & (Maps.Room(pg.map) > 0) DO
      IF (ds[k] <= 10FFFFH) THEN
        r := SHORT(ds[k]); up := U.ToUpper(r); lo := U.ToLower(r);
        IF (up # r) & (up >= 128) & (Maps.Code(pg.map, up) = 0X) THEN
          g := GlyphOf(e, m, up);
          IF g # G.none THEN
            IF AddCode(e, pg, up, g) = 0X THEN END
          END
        END;
        IF (lo # r) & (lo >= 128) & (Maps.Code(pg.map, lo) = 0X)
            & (Maps.Room(pg.map) > 0) THEN
          g := GlyphOf(e, m, lo);
          IF g # G.none THEN
            IF AddCode(e, pg, lo, g) = 0X THEN END
          END
        END
      END;
      INC(k)
    END
  END;

  (* its codes in the page *)
  L.Own(w);
  j := 0;
  FOR k := 0 TO n - 1 DO
    u := runes[k];
    IF u < 128 THEN c := CHR(u)
    ELSE
      c := Maps.Code(pg.map, u);
      IF c = 0X THEN c := " " END  (* no room, reported *)
    END;
    w.text[j] := c; INC(j)
  END;
  w.text[j] := 0X;
  w.textMap := pg.map;
  sz := SizeOf(pg.face, f.table.fontSize, w.pos);
  w.wordFont := sz.fontNum
END TurnCaps;

PROCEDURE Turn*(x: Node);
BEGIN TurnCaps(x, FALSE)
END Turn;

(* H.FontGlyphChar (decision 42): under -8, @Char's character named
   name, which font fnum's mapping has no code for, from the glyph of
   that name in the font, in a page of its face: the first that has
   it, else the first with room, else a new one. It stands in the page
   for its name's Unicode, if that is 128 or over, else for its glyph
   rune, so that TurnCaps can set it again in another face by its
   name. 0X if the font has no such glyph, or no source of glyphs. *)
PROCEDURE GlyphChar(fnum: INTEGER; name: ARRAY OF CHAR; pos: D.Pos;
                    VAR map: INTEGER): CHAR;
  VAR f: Font; e: Extra; g, r: LONGINT; pg, fit: Page; c: CHAR;
BEGIN
  IF ~Ch.utf8 OR (fnum <= 0) OR (fnum > count) THEN RETURN 0X END;
  f := fonts[fnum];
  IF ~(f IS AfmFont) OR (f(AfmFont).extra = NIL) THEN RETURN 0X END;
  e := f(AfmFont).extra;
  IF SourceOf(e) = NIL THEN RETURN 0X END;
  g := e.src.ByName(name);
  IF g = G.none THEN RETURN 0X END;
  r := OT.NameUnicode(name);
  IF r < 128 THEN r := Maps.GlyphRune(name) END;
  pg := e.pages; fit := NIL; c := 0X;
  WHILE (c = 0X) & (pg # NIL) DO
    c := Maps.Code(pg.map, r);
    IF c = 0X THEN
      IF (fit = NIL) & (Maps.Room(pg.map) > 0) THEN fit := pg END;
      pg := pg.next
    END
  END;
  IF c = 0X THEN
    IF fit # NIL THEN pg := fit ELSE pg := NewPage(e, pos) END;
    c := AddCode(e, pg, r, g);
    ASSERT(c # 0X, broken)  (* a page with room, or a new one *)
  END;
  map := pg.map;
  RETURN c
END GlyphChar;

(* FontWordSize(x): the size of word x, with its ligatures, which are
   not put in, and kerning. A character the font does not have is
   given its unaccented form's metrics if the font has that form, and
   otherwise replaced by a space. *)
PROCEDURE WordSize*(x: Node);
  VAR w: N.Word; s, ff: LS.String; buff: POINTER TO ARRAY OF CHAR;
    p, q, next, i: LONGINT; c, ua, code: CHAR; f: Font; m, u, d, r: INTEGER;
    mt: Metrics; pos: D.Pos;
BEGIN
  Turn(x); w := x(N.Word); s := w.text; pos := w.pos;
  IF s[0] # 0X THEN
    IF (w.wordFont < 1) OR (w.wordFont > count) THEN
      D.Begin(37, 56, "no current font at word %s", D.fatal, pos);
      D.S(s^); D.End
    END;
    IF (w.wordColour = 0) & (C.backEnd # C.plain) THEN
      D.Begin(37, 57, "no current colour at word %s", D.fatal, pos);
      D.S(s^); D.End
    END;
    IF w.wordLanguage = 0 THEN
      D.Begin(37, 58, "no current language at word %s", D.fatal, pos);
      D.S(s^); D.End
    END;
    f := fonts[w.wordFont];
    m := f.table.fontMapping;
    NEW(buff, LS.Length(s^) + 1);
    d := 0; u := 0; r := 0; p := 0; q := 0;
    REPEAT
      c := s[p]; INC(p); buff[q] := c;
      IF ~f.Known(c) THEN
        (* a missing glyph *)
        ua := Maps.Map(m, Maps.unaccented, c);
        (* the C borrows from ua though the font has no ua either, and
           c is then drawn as the font draws a glyph it lacks
           (upstream bug 87) *)
        IF (ua # c) & f.Known(ua) THEN f.Borrow(c, ua)
        ELSE
          ff := FamilyAndFace(w.wordFont);
          D.Begin(37, 60,
            "character %s replaced by space (it has no glyph in font %s)",
            D.warn, pos);
          Txt.SayCode(m, c); D.S(ff^); D.End;
          L.Own(w); s := w.text;  (* a copy may share it *)
          s[p - 1] := " "; buff[q] := " "
        END
      ELSIF w.wordLigatures & f.Ligature(s^, p - 1, next, code) THEN
        buff[q] := code; p := next
      END;

      (* the size of buff[q] *)
      f.GetMetrics(buff[q], mt);
      IF mt.up > u THEN u := mt.up END;
      IF mt.down < d THEN d := mt.down END;
      r := r + mt.right;
      INC(q)
    UNTIL s[p] = 0X;
    buff[q] := 0X;

    (* the last character's overhang *)
    f.GetMetrics(buff[q - 1], mt); r := r + mt.lastAdjust;

    (* the kerns *)
    i := 0;
    WHILE buff[i + 1] # 0X DO
      r := r + KernLength(f, m, buff[i], buff[i + 1]); INC(i)
    END;

    w.back[N.colm] := 0; w.fwd[N.colm] := r;
    IF w.wordStrut THEN
      IF f.table.fontBboxUry > u THEN u := f.table.fontBboxUry END;
      IF f.table.fontBboxLly < d THEN d := f.table.fontBboxLly END
    END;
    IF w.wordBaselinemark THEN
      w.back[N.rowm] := u + f.table.fontXheight2;
      w.fwd[N.rowm] := -d - f.table.fontXheight2
    ELSE
      w.back[N.rowm] := u; w.fwd[N.rowm] := -d
    END
  ELSE
    w.back[N.colm] := 0; w.fwd[N.colm] := 0;
    w.back[N.rowm] := 0; w.fwd[N.rowm] := 0
  END
END WordSize;

(* How much further than its size word x, sized, reaches when it is
   drawn: its characters' widths at its size are each truncated (lout's
   FontChange), but PostScript and PDF draw its glyphs at their full
   widths, and PDF its kerns at theirs too, from the original face, as
   PrintWord does. Between words a space hides the difference; the
   pieces of a word MapPages splits have no space between them, and
   this, as the gap after each, keeps the next from being drawn over
   its end (docs/developer/POLOUT-BUGS.md, 2). In units of x's size,
   rounded; less x's last character's overhang, which WordSize adds. *)
PROCEDURE Shortfall*(x: Node): INTEGER;
  VAR w: N.Word; s: LS.String; buff: POINTER TO ARRAY OF CHAR;
    f, bf: Font; m, size, base, ks, i: INTEGER; p, q, next: LONGINT;
    a: LONGINT; c, code: CHAR; mt: Metrics;

  (* c's width in the original face, as WordSize gives it at its size *)
  PROCEDURE Width(c: CHAR): LONGINT;
    VAR ua: CHAR;
  BEGIN
    IF ~bf.Known(c) THEN
      ua := Maps.Map(m, Maps.unaccented, c);
      IF (ua # c) & bf.Known(ua) THEN c := ua ELSE c := " " END
    END;
    bf.GetMetrics(c, mt); RETURN mt.right
  END Width;

BEGIN
  w := x(N.Word); s := w.text;
  IF (s[0] = 0X) OR (C.backEnd = C.plain) OR (w.wordFont < 1)
     OR (w.wordFont > count) THEN
    RETURN 0
  END;
  f := fonts[w.wordFont]; bf := fonts[f.face.fontNum];
  m := f.table.fontMapping;
  size := f.table.fontSize; base := bf.table.fontSize;

  (* its characters, ligatures made, as PrintWord makes them *)
  NEW(buff, LS.Length(s^) + 1);
  p := 0; q := 0;
  REPEAT
    c := s[p]; INC(p); buff[q] := c;
    IF w.wordLigatures & f.Ligature(s^, p - 1, next, code) THEN
      buff[q] := code; p := next
    END;
    INC(q)
  UNTIL s[p] = 0X;
  buff[q] := 0X;

  (* its widths, and PDF's kerns, in the original face's units; and
     PostScript's kerns, at x's size *)
  a := 0; ks := 0;
  FOR i := 0 TO SHORT(q) - 1 DO a := a + Width(buff[i]) END;
  FOR i := 0 TO SHORT(q) - 2 DO
    IF C.backEnd = C.pdf THEN
      a := a + KernLength(bf, m, buff[i], buff[i + 1])
    ELSE ks := ks + KernLength(f, m, buff[i], buff[i + 1])
    END
  END;

  (* at x's size, rounded to the nearest unit *)
  a := a * size;
  IF a >= 0 THEN a := (2 * a + base) DIV (2 * base)
  ELSE a := -((-2 * a + base) DIV (2 * base))
  END;
  RETURN SHORT(a) + ks - w.fwd[N.colm]
END Shortfall;

(* FontSize(fnum, x): the size of font fnum; x is where a message that
   there is no font goes, and may be NIL if fnum is surely a font *)
PROCEDURE Size*(fnum: INTEGER; x: Node): INTEGER;
  VAR p: D.Pos;
BEGIN
  ASSERT(fnum <= count, broken);
  IF fnum <= 0 THEN
    N.GetPos(x, p);
    D.Error(37, 61, "no current font at this point", D.fatal, p)
  END;
  RETURN fonts[fnum].table.fontSize
END Size;

(* FontHalfXHeight(fnum) *)
PROCEDURE HalfXHeight*(fnum: INTEGER): INTEGER;
BEGIN
  ASSERT(fnum <= count, broken);
  RETURN fonts[fnum].table.fontXheight2
END HalfXHeight;

(* FontMapping(fnum, xfpos): the character mapping of font fnum; pos is
   where a message that there is no font goes *)
PROCEDURE Mapping*(fnum: INTEGER; pos: D.Pos): INTEGER;
BEGIN
  ASSERT(fnum <= count, broken);
  IF fnum <= 0 THEN
    D.Error(37, 62, "no current font at this point", D.fatal, pos)
  END;
  RETURN fonts[fnum].table.fontMapping
END Mapping;

(* FontName(fnum): its name in PostScript, e.g. fnt3 *)
PROCEDURE Name*(fnum: INTEGER): LS.String;
BEGIN
  ASSERT(fnum <= count, broken);
  RETURN fonts[fnum].table.text
END Name;

(* FontFamily(fnum) *)
PROCEDURE Family*(fnum: INTEGER): LS.String;
  VAR face, family: Node;
BEGIN
  ASSERT(fnum <= count, broken);
  face := L.Parent(L.Up(fonts[fnum].table)); family := L.Parent(L.Up(face));
  RETURN Text(family)
END Family;

(* FontFace(fnum) *)
PROCEDURE Face*(fnum: INTEGER): LS.String;
  VAR face: Node;
BEGIN
  ASSERT(fnum <= count, broken);
  face := L.Parent(L.Up(fonts[fnum].table));
  RETURN Text(face)
END Face;

(* A face's PostScript name and first size, its first and third
   children *)
PROCEDURE FaceNames(face: Node; VAR psName, firstSize: N.Word);
  VAR y: Node;
BEGIN
  ASSERT((L.Down(face) # face) & (L.NextDown(L.Down(face)) # face)
    & (L.NextDown(L.NextDown(L.Down(face))) # face), broken);
  y := L.Child(L.Down(face)); psName := y(N.Word);
  y := L.Child(L.NextDown(L.NextDown(L.Down(face)))); firstSize := y(N.Word)
END FaceNames;

(* The first size loaded of a font whose PostScript name is psName,
   fonts[fnum], and its face; FALSE if none is *)
PROCEDURE FirstLoaded(psName: ARRAY OF CHAR; VAR fnum: INTEGER; VAR face: Node): BOOLEAN;
  VAR name, firstSize: N.Word;
BEGIN
  fnum := 1;
  LOOP
    IF fnum > count THEN RETURN FALSE END;
    face := L.Parent(L.Up(fonts[fnum].table));
    FaceNames(face, name, firstSize);
    IF LS.Equal(name.text^, psName) THEN RETURN TRUE END;
    INC(fnum)
  END
END FirstLoaded;

(* InkBox(psName, s, size, llx, lly, urx, ury, adv): the box of the ink
   of s shown from the origin in the font whose PostScript name is
   psName, at size, from the metrics of the first of its sizes loaded,
   and the width s advances by; FALSE if no size of it is loaded. For
   the string texture in PDF (LoutPDFDevice), where PostScript has
   charpath and pathbbox *)
PROCEDURE InkBox*(psName, s: ARRAY OF CHAR; size: INTEGER;
    VAR llx, lly, urx, ury, adv: INTEGER): BOOLEAN;
  VAR fnum, i, x, xh2, from: INTEGER; face: Node;
    f: Font; m: Metrics; first: BOOLEAN;
BEGIN
  IF ~FirstLoaded(psName, fnum, face) THEN RETURN FALSE END;
  f := fonts[fnum]; from := f.table.fontSize; xh2 := f.table.fontXheight2;
  x := 0; first := TRUE; llx := 0; lly := 0; urx := 0; ury := 0;
  i := 0;
  WHILE s[i] # 0X DO
    IF f.Known(s[i]) THEN
      f.GetMetrics(s[i], m);
      IF first OR (x + m.left < llx) THEN llx := x + m.left END;
      IF first OR (m.down + xh2 < lly) THEN lly := m.down + xh2 END;
      IF first OR (x + m.right + m.lastAdjust > urx) THEN
        urx := x + m.right + m.lastAdjust
      END;
      IF first OR (m.up + xh2 > ury) THEN ury := m.up + xh2 END;
      first := FALSE;
      INC(x, m.right)
    END;
    INC(i)
  END;
  llx := Scale(llx, size, from); lly := Scale(lly, size, from);
  urx := Scale(urx, size, from); ury := Scale(ury, size, from);
  adv := Scale(x, size, from);
  RETURN TRUE
END InkBox;

(* GlyphCode(psName, glyph): the code that the mapping of the font
   whose PostScript name is psName (its first size loaded, as InkBox
   takes) gives the glyph named glyph, if the font has it; 0X if none.
   For glyphshow in PDF (LoutPDFDevice), which shows a glyph by its
   name where PDF shows codes *)
PROCEDURE GlyphCode*(psName, glyph: ARRAY OF CHAR): CHAR;
  VAR fnum: INTEGER; face: Node; ch: CHAR;
BEGIN
  IF ~FirstLoaded(psName, fnum, face) THEN RETURN 0X END;
  ch := Maps.CharEncoding(glyph, face(N.Word).fontMapping);
  IF (ch # 0X) & fonts[fnum].Known(ch) THEN RETURN ch ELSE RETURN 0X END
END GlyphCode;

(* FontPrintAll(fp): the PostScript defining each font *)
PROCEDURE PrintAll*(fp: LoutIO.File);
  VAR link, flink, family, face: Node; ps, fs: N.Word; enc: LS.String;
BEGIN
  link := L.Down(fontRoot);
  WHILE link # fontRoot DO
    family := L.Child(link);
    flink := L.Down(family);
    WHILE flink # family DO
      face := L.Child(flink);
      FaceNames(face, ps, fs);
      IF face(N.Word).fontRecoded THEN
        enc := Maps.EncodingName(face(N.Word).fontMapping);
        LoutIO.String(fp, "/"); LoutIO.String(fp, ps.text^);
        LoutIO.String(fp, fs.text^); LoutIO.String(fp, " ");
        LoutIO.String(fp, enc^); LoutIO.String(fp, " /");
        LoutIO.String(fp, ps.text^); LoutIO.String(fp, " LoutRecode");
        LoutIO.Ln(fp);
        LoutIO.String(fp, "/"); LoutIO.String(fp, fs.text^);
        LoutIO.String(fp, " { /"); LoutIO.String(fp, ps.text^);
        LoutIO.String(fp, fs.text^); LoutIO.String(fp, " LoutFont } def");
        LoutIO.Ln(fp)
      ELSE
        LoutIO.String(fp, "/"); LoutIO.String(fp, fs.text^);
        LoutIO.String(fp, " { /"); LoutIO.String(fp, ps.text^);
        LoutIO.String(fp, " LoutFont } def"); LoutIO.Ln(fp)
      END;
      flink := L.NextDown(flink)
    END;
    link := L.NextDown(link)
  END;
  LoutIO.Ln(fp)
END PrintAll;

(* FontPrintPageSetup: each font used on this page given to setup *)
PROCEDURE PageSetup*(setup: PageSetupProc);
  VAR link, face: Node; ps, fs: N.Word;
BEGIN
  link := L.Down(fontUsed);
  WHILE link # fontUsed DO
    face := L.Child(link);
    FaceNames(face, ps, fs);
    setup(face(N.Word), currPage, ps.text^, fs.text^);
    link := L.NextDown(link)
  END
END PageSetup;

(* FontPrintPageResources: each PostScript font used on this page given
   to resource once, though two faces may be the same font *)
PROCEDURE PageResources*(resource: PageResourceProc);
  VAR link, plink, face, pface, y: Node; first, seen: BOOLEAN;
    ps: LS.String;
BEGIN
  first := TRUE;
  link := L.Down(fontUsed);
  WHILE link # fontUsed DO
    face := L.Child(link);
    ASSERT(L.Down(face) # face, broken);
    y := L.Child(L.Down(face)); ps := Text(y);
    plink := L.Down(fontUsed); seen := FALSE;
    WHILE ~seen & (plink # link) DO
      pface := L.Child(plink); y := L.Child(L.Down(pface));
      seen := TextIs(y, ps^);
      plink := L.NextDown(plink)
    END;
    IF ~seen THEN resource(ps^, first); first := FALSE END;
    link := L.NextDown(link)
  END
END PageResources;

(* FontAdvanceCurrentPage *)
PROCEDURE AdvanceCurrentPage*;
BEGIN
  WHILE L.Down(fontUsed) # fontUsed DO L.DeleteLink(L.Down(fontUsed)) END;
  INC(currPage)
END AdvanceCurrentPage;

(* FontPageUsed(face): face used on this page *)
PROCEDURE PageUsed*(face: Node);
  VAR w: N.Word;
BEGIN
  w := face(N.Word);
  ASSERT(w.fontPage < currPage, broken);
  L.Link(fontUsed, face);
  w.fontPage := currPage
END PageUsed;

(* FontNeeded(fp): the DSC comment of the fonts the document needs,
   but those supplied says the back end supplies (PLAN.md, Phase
   14.3.7), if it is not NIL; TRUE if there are none *)
PROCEDURE Needed*(fp: LoutIO.File; supplied: SuppliedProc): BOOLEAN;
  VAR firstNeed: BOOLEAN; link, flink, family, face, y: Node; t: LS.String;
BEGIN
  firstNeed := TRUE;
  link := L.Down(fontRoot);
  WHILE link # fontRoot DO
    family := L.Child(link);
    flink := L.Down(family);
    WHILE flink # family DO
      face := L.Child(flink); y := L.Child(L.Down(face)); t := Text(y);
      IF Maps.IsPage(face(N.Word).fontMapping) THEN
        (* a page (Phase 14.5): its font is its base face's *)
      ELSIF (supplied = NIL) OR ~supplied(t^) THEN
        IF firstNeed THEN LoutIO.String(fp, "%%DocumentNeededResources:")
        ELSE LoutIO.String(fp, "%%+")
        END;
        LoutIO.String(fp, " font "); LoutIO.String(fp, t^); LoutIO.Ln(fp);
        firstNeed := FALSE
      END;
      flink := L.NextDown(flink)
    END;
    link := L.NextDown(link)
  END;
  RETURN firstNeed
END Needed;

(* Each face of every family loaded, in Needed's order, given to p *)
PROCEDURE EachFace*(p: FaceProc);
  VAR link, flink, family, face, y, z: Node; t, m: LS.String;
BEGIN
  link := L.Down(fontRoot);
  WHILE link # fontRoot DO
    family := L.Child(link);
    flink := L.Down(family);
    WHILE flink # family DO
      face := L.Child(flink);
      y := L.Child(L.Down(face)); t := Text(y);
      z := L.Child(L.NextDown(L.Down(face))); m := Text(z);
      p(face(N.Word), t^, m^, fonts[face(N.Word).fontNum]);
      flink := L.NextDown(flink)
    END;
    link := L.NextDown(link)
  END
END EachFace;

(* FontGlyphHeight(fnum, chr) *)
PROCEDURE GlyphHeight*(fnum: INTEGER; ch: CHAR): INTEGER;
  VAR m: Metrics; f: Font;
BEGIN
  f := Get(fnum); f.GetMetrics(ch, m); RETURN m.up - m.down
END GlyphHeight;

(* FontGlyphWidth(fnum, chr) *)
PROCEDURE GlyphWidth*(fnum: INTEGER; ch: CHAR): INTEGER;
  VAR m: Metrics; f: Font;
BEGIN
  f := Get(fnum); f.GetMetrics(ch, m); RETURN m.right - m.left
END GlyphWidth;

(* Small capitals (z38) *)

(* DoWord(buff, q, x, fnum): a word like x, of the characters in buff,
   in font fnum, not underlined *)
PROCEDURE DoWord(VAR buff: LS.Buffer; x: N.Word; fnum: INTEGER): N.Word;
  VAR res: N.Word;
BEGIN
  res := L.MakeWord(x.kind, buff.s^, x.pos);
  res.wordFont := fnum; res.textMap := x.textMap;
  res.wordColour := x.wordColour;
  res.wordUnderlineColour := x.wordUnderlineColour;
  res.wordTexture := x.wordTexture;
  res.wordOutline := x.wordOutline;
  res.wordLanguage := x.wordLanguage;
  res.wordBaselinemark := x.wordBaselinemark;
  res.wordStrut := x.wordStrut;
  res.wordLigatures := x.wordLigatures;
  res.wordHyph := x.wordHyph;
  res.underline := N.underOff;
  RETURN res
END DoWord;

(* DoVShift(x, vshift, chld): chld shifted down by vshift *)
PROCEDURE DoVShift(x: N.Word; vshift: INTEGER; chld: Node): N.Object;
  VAR res: N.Object;
BEGIN
  res := L.NewObject(N.vshift);
  res.pos := x.pos;
  res.shiftType := N.gapDec;
  res.shiftGap.units := N.fixedUnit;
  res.shiftGap.mode := N.edgeMode;
  res.shiftGap.width := vshift;
  res.underline := N.underOff;
  L.Link(res, chld);
  RETURN res
END DoVShift;

(* DoAddGap(new_acat): a gap of 0i added to acat; join for one between
   pieces of a word split by MapPages, which takes its width from the
   piece before it (Shortfall) *)
PROCEDURE DoAddGap(acat: N.Object; join: BOOLEAN);
  VAR g: N.GapObj;
BEGIN
  g := L.NewGapObj(); g.pageJoin := join;
  g.pos := acat.pos;
  g.hspace := 0; g.vspace := 0;
  N.SetGap(g.gap, TRUE, FALSE, TRUE, N.fixedUnit, N.edgeMode, 0);
  g.underline := N.underOff;
  L.Link(acat, g)
END DoAddGap;

(* A new ONE_COL holding an ACAT, first, a gap, for MapSmallCaps and
   MapPages (join, as DoAddGap's) *)
PROCEDURE Skeleton(x: N.Word; first: Node; join: BOOLEAN;
                   VAR newX, newAcat: N.Object);
BEGIN
  newX := L.NewObject(N.oneCol); newX.pos := x.pos;
  newAcat := L.NewObject(N.acat); newAcat.pos := x.pos;
  L.Link(newX, newAcat);
  L.Link(newAcat, first);
  DoAddGap(newAcat, join)
END Skeleton;

(* MapSmallCaps(x, style): word x in small capitals: its characters that
   have upper cases in its font's mapping are made upper case, in a
   font smaller by style's small caps size, and shifted to stand on the
   baseline. In plain text they are only made upper case. *)
PROCEDURE MapSmallCaps*(x: Node; VAR style: N.Style): Node;
  VAR w: N.Word; m, state, small, vshift, i: INTEGER; uc, c: CHAR;
    s: LS.String; buff, fb: LS.Buffer; newX, newAcat: N.Object;
    newY: Node; newStyle: N.Style; r: REAL; pos: D.Pos;
BEGIN
  TurnCaps(x, TRUE); w := x(N.Word); s := w.text;

  (* nothing to do if the font has no mapping *)
  m := Mapping(w.wordFont, w.pos);
  IF m = 0 THEN RETURN x END;

  (* in plain text, the mapping only *)
  IF C.backEnd = C.plain THEN
    L.Own(w); s := w.text; i := 0;
    WHILE s[i] # 0X DO
      uc := Maps.Map(m, Maps.upper, s[i]);
      IF uc # 0X THEN s[i] := uc END;
      INC(i)
    END;
    RETURN x
  END;

  IF style.smallcapsLen <= 0 THEN
    D.Error(38, 12, "small caps size is zero or negative", D.fatal, w.pos)
  END;

  (* the @Font word that makes the smaller font, if not made already *)
  IF fcLength # style.smallcapsLen THEN
    fcLength := style.smallcapsLen;
    r := fcLength; r := r / N.fr;
    LS.Clear(fb); LS.Fixed(fb, Libc.Float(r), 2); LS.Char(fb, "f");
    fcWord := L.MakeWord(N.word, fb.s^, D.none)
  END;

  state := init; LS.Clear(buff); small := 0; vshift := 0;
  newX := NIL; newAcat := NIL;
  i := 0;
  WHILE s[i] # 0X DO
    c := s[i]; uc := Maps.Map(m, Maps.upper, c);
    IF (uc # 0X) & ((state = init) OR (state = allNon)) THEN
      (* the smaller font and its shift *)
      newStyle := style;
      Change(newStyle, fcWord);
      small := newStyle.font;
      IF w.wordBaselinemark THEN vshift := 0
      ELSE vshift := HalfXHeight(w.wordFont) - HalfXHeight(small)
      END
    END;
    CASE state OF
    | init:  (* at the first character *)
      IF uc # 0X THEN LS.Char(buff, uc); state := allTrans
      ELSE LS.Char(buff, c); state := allNon
      END
    | allNon:  (* none so far transformable *)
      IF uc # 0X THEN
        newY := DoWord(buff, w, w.wordFont);
        Skeleton(w, newY, FALSE, newX, newAcat);
        LS.Clear(buff); LS.Char(buff, uc); state := mixedTrans
      ELSE LS.Char(buff, c)
      END
    | allTrans:  (* all so far transformable *)
      IF uc # 0X THEN LS.Char(buff, uc)
      ELSE
        newY := DoVShift(w, vshift, DoWord(buff, w, small));
        Skeleton(w, newY, FALSE, newX, newAcat);
        LS.Clear(buff); LS.Char(buff, c); state := mixedNon
      END
    | mixedNon:  (* the last not transformable, some before it were *)
      IF uc # 0X THEN
        L.Link(newAcat, DoWord(buff, w, w.wordFont)); DoAddGap(newAcat, FALSE);
        LS.Clear(buff); LS.Char(buff, uc); state := mixedTrans
      ELSE LS.Char(buff, c)
      END
    | mixedTrans:  (* the last transformable, some before it were not *)
      IF uc # 0X THEN LS.Char(buff, uc)
      ELSE
        L.Link(newAcat, DoVShift(w, vshift, DoWord(buff, w, small)));
        DoAddGap(newAcat, FALSE);
        LS.Clear(buff); LS.Char(buff, c); state := mixedNon
      END
    END;
    INC(i)
  END;

  (* the structure finished *)
  CASE state OF
  | init, allNon:  (* x as it is: empty or none transformable *)
  | allTrans:
    newX := DoVShift(w, vshift, DoWord(buff, w, small));
    L.ReplaceNode(newX, x); L.Dispose(x); x := newX
  | mixedNon:
    L.Link(newAcat, DoWord(buff, w, w.wordFont));
    L.ReplaceNode(newX, x); L.Dispose(x); x := newX
  | mixedTrans:
    L.Link(newAcat, DoVShift(w, vshift, DoWord(buff, w, small)));
    L.ReplaceNode(newX, x); L.Dispose(x); x := newX
  END;
  RETURN x
END MapSmallCaps;

(* Under -8, word x, of a paragraph to be set, split into pieces when
   its characters beyond ASCII that its face has glyphs for are more
   than one page holds (decision 35; the split chosen by the user,
   2026-12-04): each piece as many of the word's characters as bring
   no more of them than a page holds, joined as MapSmallCaps joins its
   pieces, with no gap and no break, and each made small capitals if
   style asks. Turn then sets each piece on a page of its own. x
   itself if it need not be split. Kerning and ligatures stop at the
   joins, and the word is not hyphenated. *)
PROCEDURE MapPages*(x: Node; VAR style: N.Style): Node;
  VAR w: N.Word; f: Font; e: Extra; m, n, k, nd, i, room: INTEGER;
    u: LONGINT;
    runes, starts, ds: Longs; buff: LS.Buffer; newX, newAcat: N.Object;
    y, z: Node; first: BOOLEAN; up: LONGINT;

  (* whether u is one of the piece's characters so far *)
  PROCEDURE In(u: LONGINT): BOOLEAN;
    VAR j: INTEGER;
  BEGIN
    j := 0; WHILE (j < nd) & (ds[j] # u) DO INC(j) END;
    RETURN j < nd
  END In;

  (* the piece runes[i .. k-1] *)
  PROCEDURE Piece(i, k: INTEGER);
    VAR p: N.Word; j: LONGINT;
  BEGIN
    LS.Clear(buff);
    FOR j := starts[i] TO starts[k] - 1 DO LS.Char(buff, w.text[j]) END;
    p := DoWord(buff, w, w.wordFont);
    IF first THEN Skeleton(w, p, TRUE, newX, newAcat); first := FALSE
    ELSE
      IF k < n THEN L.Link(newAcat, p); DoAddGap(newAcat, TRUE)
      ELSE L.Link(newAcat, p)
      END
    END
  END Piece;

BEGIN
  w := x(N.Word);
  IF ~Ch.utf8 OR (w.textMap = N.rawText) OR (w.wordFont <= 0)
     OR (w.wordFont > count) THEN RETURN x
  END;
  f := fonts[w.wordFont];
  m := f.table.fontMapping;
  IF (m = 0) OR (w.textMap = m) OR ~(f IS AfmFont)
     OR (f(AfmFont).extra = NIL) THEN RETURN x
  END;
  e := f(AfmFont).extra;
  IF SourceOf(e) = NIL THEN RETURN x END;
  room := NewRoom(e, f(AfmFont));
  IF LS.Length(w.text^) <= room THEN RETURN x END;  (* too short *)

  (* its characters that would be on its page, as Turn finds them *)
  Runes(w, runes, starts, n);
  FOR k := 0 TO n - 1 DO
    u := runes[k];
    IF u < 0 THEN u := Maps.Unicode(m, CHR(-1 - u)) END;
    IF (u >= 128) & (GlyphOf(e, m, u) = G.none) THEN u := ORD(" ") END;
    runes[k] := u
  END;

  (* the pieces: each ends before the character that would make its
     characters more than a page holds; in small capitals, counting
     their capitals, as TurnCaps does *)
  NEW(ds, room + 2); nd := 0; i := 0; first := TRUE;
  FOR k := 0 TO n - 1 DO
    u := runes[k]; up := -1;
    IF (u >= 128) & (style.smallCaps # N.smallCapsOff) & (u <= 10FFFFH)
    THEN
      up := U.ToUpper(SHORT(u));
      IF (up = u) OR (up < 128) OR (GlyphOf(e, m, up) = G.none) THEN
        up := -1
      END
    END;
    IF (u >= 128) & ~In(u) THEN
      IF (nd + 1 > room) OR (up >= 0) & ~In(up) & (nd + 2 > room) THEN
        Piece(i, k); i := k; nd := 0
      END;
      ds[nd] := u; INC(nd)
    END;
    IF (up >= 0) & ~In(up) THEN ds[nd] := up; INC(nd) END
  END;
  IF first THEN RETURN x END;  (* it fits one page *)
  Piece(i, n);

  IF style.smallCaps # N.smallCapsOff THEN
    y := L.Down(newAcat);
    WHILE y # newAcat DO
      z := L.Child(y);
      IF N.IsWord(z.kind) THEN z := MapSmallCaps(z, style) END;
      y := L.NextDown(y)
    END
  END;
  L.ReplaceNode(newX, x); L.Dispose(x);
  RETURN newX
END MapPages;

(* The hooks' forms *)

PROCEDURE SizeHook(fnum: INTEGER; x: Node): INTEGER;
BEGIN RETURN Size(fnum, x)
END SizeHook;

(* FontInit *)
PROCEDURE Init*;
  VAR i: INTEGER;
BEGIN
  currPage := 1; count := 0; seq := 0;
  fontRoot := L.New(N.acat); fontUsed := L.New(N.acat);
  NEW(fonts, initFonts);
  FOR i := 0 TO initFonts - 1 DO fonts[i] := NIL END;
  empty := LS.New("");
  fcWord := NIL; fcLength := 0;
  H.FontSize := SizeHook; H.FontChange := Change; H.FontMapping := Mapping;
  H.FontFamilyAndFace := FamilyAndFace; H.FontFamily := Family;
  H.FontFace := Face;
  H.FontGlyphChar := GlyphChar;
  H.MapCharEncoding := Maps.CharEncoding; H.MapSmallCaps := MapSmallCaps;
  H.MapPages := MapPages;
END Init;

END LoutFonts.
