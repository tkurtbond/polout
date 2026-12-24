MODULE LoutPostScript;
(* LoutPostScript: the PostScript back end, an extension of
   LoutBackEnd.BackEnd that overrides each of its procedures. It writes
   DSC 3.0 PostScript, or with -EPS an encapsulated one-page file, with
   lout's prologue, @PrependGraphic files, a form for each
   @IncludeGraphicRepeated file, and each @IncludeGraphic file copied
   in.

   Also z49's global procedures, which the other back ends use too:
   PS_IncGRepeated and PS_FindBoundingBox, given to the layers below as
   LoutHooks.IncGRepeated and, with z12's opening and closing of the
   file, LoutHooks.IncGraphicBBox; and ConvertToPDFName.

   How it differs from the C, besides bugs fixed (PLAN.md, "Upstream
   bugs"): the link destinations are kept in a table of fixed size
   whose buckets are lists, where the C's grows; lines of a prepended
   file and of an EPS file read for its bounding box have no length
   limit (the C split them at 2047 bytes).

   Translated to Oberon-2 for polout from Basser Lout 3.41's z49.c,
   with the INCGRAPHIC case of z12.c's MinSize and z45.c's
   ReadOneBinaryLine:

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
  LS := LoutStrings, L := LoutList, H := LoutHooks, C := LoutCommand,
  F := LoutFiles, B := LoutBackEnd, Fonts := LoutFonts, Maps := LoutMaps,
  Col := LoutColour, Time := LoutTime, PSF := LoutPSFonts,
  Ch := LoutChars, Text := LoutText, Outline := LoutOutline;

CONST
  broken = 105;          (* halt: as LoutList's *)
  startUpResource = "LoutStartUp";
  noFont = 0; noColour = 0; noTexture = 0;
  maxGs = 50;            (* MAX_GS: graphics states' depth *)
  stringSize = 16000;    (* STRING_SIZE, of the forms' strings *)
  maxLine = 2048;        (* MAX_LINE, of a binary line of an EPS file *)
  louteps = "lout.eps";  (* LOUT_EPS, an uncompressed graphic *)
  linkBuckets = 997;     (* the link destinations' table *)
  (* PrintEPSFile's states *)
  skipping = 0; readingDnr = 1; finished = 2;

TYPE
  Node = N.Node;

  BackEnd = POINTER TO RECORD (B.BackEndDesc) END;

  GraphicsState = RECORD
    font, colour, texture: INTEGER;
    baselinemark, cpexists: BOOLEAN;
    currenty, xheight2: INTEGER
  END;

  (* a bucket's entry in the link destinations' table *)
  Dest = POINTER TO RECORD
    name: N.Word;
    next: Dest
  END;

  Line = ARRAY maxLine OF CHAR;

VAR
  out: LoutIO.File;       (* out_fp, or the file that holds it back *)
  (* The output is held back in a temporary file until the last page,
     when the fonts to embed are known (PLAN.md, Phase 14.3.7): they
     are put into the setup, and the header's LanguageLevel made 3 if
     one of them needs it. held: it is so; real: the output; levelAt
     and levelEnd: the LanguageLevel comment's start and end; setupAt:
     where the fonts go, after %%BeginSetup *)
  real: LoutIO.File;
  held: BOOLEAN;
  levelAt, levelEnd, setupAt: LONGINT;
  copyBuf: ARRAY 65536 OF CHAR;
  toText: BOOLEAN;        (* PrintEPSFile writes to epsText, for EPSText *)
  epsText: LS.Buffer;
  encapsulated: BOOLEAN;
  wordcount: INTEGER;     (* atoms printed since the last newline *)
  pagecount: INTEGER;
  prologueDone: BOOLEAN;
  needs, supplied: Node;  (* resources of included EPS files, and ours *)
  incgFiles: Node;        (* @IncludeGraphicRepeated files, or NIL *)

  gsStack: ARRAY maxGs OF GraphicsState;
  gsTop: INTEGER;
  currentfont, currentcolour, currenttexture: INTEGER;
  currentbaselinemark: BOOLEAN;
  currentxheight2: INTEGER;
  cpexists: BOOLEAN;      (* whether a current point exists *)
  currenty: INTEGER;      (* if so, its y coordinate *)

  linkDests: ARRAY linkBuckets OF Dest;
  linkDestNames: Node;  (* parent of each name in linkDests *)
  bookmarks: Outline.Outline;  (* @Bookmark's, decision 39 *)
  linkSources: Node;

(* The word that link links to: poc cannot guard a call's result *)
PROCEDURE WordAt(link: Node): N.Word;
  VAR t: Node;
BEGIN
  t := L.Child(link); RETURN t(N.Word)
END WordAt;

(* Output *)

PROCEDURE Ln;
BEGIN LoutIO.Ln(out)
END Ln;

PROCEDURE S(s: ARRAY OF CHAR);
BEGIN LoutIO.String(out, s)
END S;

(* p0: s and a newline *)
PROCEDURE P(s: ARRAY OF CHAR);
BEGIN LoutIO.String(out, s); LoutIO.Ln(out)
END P;

(* %d, the C's printnum *)
PROCEDURE I(x: LONGINT);
  VAR buf: ARRAY 24 OF CHAR; i: INTEGER; y: LONGINT;
BEGIN
  IF x < 0 THEN LoutIO.Char(out, "-") END;
  i := 0;
  REPEAT
    y := x MOD 10;
    IF x < 0 THEN y := (10 - y) MOD 10 END;
    buf[i] := CHR(ORD("0") + y); INC(i);
    IF x < 0 THEN x := -((-(x + y)) DIV 10) ELSE x := x DIV 10 END
  UNTIL x = 0;
  REPEAT DEC(i); LoutIO.Char(out, buf[i]) UNTIL i = 0
END I;

(* %.4f *)
PROCEDURE R4(r: LONGREAL);
  VAR b: LS.Buffer;
BEGIN LS.Clear(b); LS.Fixed(b, r, 4); S(b.s^)
END R4;

(* "/name { n mul } bind def" *)
PROCEDURE Unit(name: ARRAY OF CHAR; n: INTEGER);
BEGIN S("/"); S(name); S(" { "); I(n); P(" mul } bind def")
END Unit;

(* After an atom: a newline every five, else a space *)
PROCEDURE Atom;
BEGIN
  INC(wordcount);
  IF wordcount >= 5 THEN Ln; wordcount := 0 ELSE LoutIO.Char(out, " ") END
END Atom;

(* Graphics state *)

(* SetBaseLineMarkAndFont(blm, f): these the current baselinemark and
   font, here and in the output. f may be noFont, for
   DefineGraphicNames only. *)
PROCEDURE SetBaseLineMarkAndFont(blm: BOOLEAN; f: INTEGER);
  VAR name: LS.String;
BEGIN
  IF blm # currentbaselinemark THEN
    currentbaselinemark := blm;
    IF currentfont # noFont THEN
      IF currentbaselinemark THEN currentxheight2 := 0
      ELSE currentxheight2 := Fonts.HalfXHeight(currentfont)
      END
    END
  END;
  IF f # currentfont THEN
    currentfont := f;
    IF currentfont # noFont THEN
      IF currentbaselinemark THEN currentxheight2 := 0
      ELSE currentxheight2 := Fonts.HalfXHeight(currentfont)
      END;
      (* %hd: the size is a short *)
      I(Fonts.Size(currentfont, NIL)); S(" ");
      name := Fonts.Name(currentfont); S(name^);
      Atom
    END
  END
END SetBaseLineMarkAndFont;

(* SetColourAndTexture(col, pat): these the current colour and texture,
   here and in the output *)
PROCEDURE SetColourAndTexture(col, pat: INTEGER);
  VAR w: N.Word;
BEGIN
  IF col # currentcolour THEN
    currentcolour := col;
    IF currentcolour > 0 THEN
      w := Col.ColourCommand(currentcolour); S(w.text^); Atom
    END
  END;
  IF pat # currenttexture THEN
    currenttexture := pat;
    IF currenttexture > 0 THEN
      w := Col.TextureCommand(currenttexture); S(w.text^); Atom
    END
  END
END SetColourAndTexture;

(* Push the graphics state; the caller has checked the depth *)
PROCEDURE Push;
BEGIN
  INC(gsTop);
  gsStack[gsTop].font := currentfont;
  gsStack[gsTop].baselinemark := currentbaselinemark;
  gsStack[gsTop].colour := currentcolour;
  gsStack[gsTop].texture := currenttexture;
  gsStack[gsTop].cpexists := cpexists;
  gsStack[gsTop].currenty := currenty;
  gsStack[gsTop].xheight2 := currentxheight2
END Push;

(* Link destinations: ltab_insert and ltab_retrieve *)

PROCEDURE Hash(s: ARRAY OF CHAR): INTEGER;
  VAR h: LONGINT; i: INTEGER;
BEGIN
  h := 0; i := 0;
  WHILE s[i] # 0X DO h := h + ORD(s[i]); INC(i) END;
  RETURN SHORT(h MOD linkBuckets)
END Hash;

PROCEDURE Retrieve(s: ARRAY OF CHAR): N.Word;
  VAR d: Dest;
BEGIN
  d := linkDests[Hash(s)];
  WHILE (d # NIL) & ~LS.Equal(d.name.text^, s) DO d := d.next END;
  IF d = NIL THEN RETURN NIL ELSE RETURN d.name END
END Retrieve;

(* x added; the C warns of each name already there, which LinkDest has
   already ruled out, so that is left out *)
PROCEDURE Insert(x: N.Word);
  VAR d, e: Dest; h: INTEGER;
BEGIN
  NEW(d); d.name := x; d.next := NIL;
  (* the C links x into its table, so that x keeps a parent and is not
     disposed of with the object printed; unlinked, x was disposed and
     its node reused, and LinkCheck missed the name (PLAN.md, Phase 8) *)
  L.Link(linkDestNames, x);
  h := Hash(x.text^);
  IF linkDests[h] = NIL THEN linkDests[h] := d
  ELSE
    e := linkDests[h];
    WHILE e.next # NIL DO e := e.next END;
    e.next := d
  END
END Insert;

(* ConvertToPDFName(name): "LOUT" and name, each character not a letter
   or digit made "_". Under -8 a character is the name's as UTF-8
   (LoutText), not a byte, so that a tag is named as without -8 *)
PROCEDURE ConvertToPDFName*(name: Node; VAR b: LS.Buffer);
  VAR w: N.Word; i: LONGINT; ch: CHAR; t: LS.Buffer; u: BOOLEAN;
BEGIN
  w := name(N.Word);
  Text.Utf8(w, t); u := Ch.utf8 & Text.Plain(w);
  LS.Clear(b); LS.Append(b, "LOUT");
  i := 0;
  WHILE t.s[i] # 0X DO
    IF b.len >= 199 THEN
      LoutDiag.Begin(49, 12, "tag %s is too long", LoutDiag.fatal, w.pos);
      LoutDiag.S(t.s^); LoutDiag.End
    END;
    ch := t.s[i];
    IF (ch >= "a") & (ch <= "z") OR (ch >= "A") & (ch <= "Z")
      OR (ch >= "0") & (ch <= "9") THEN
      LS.Char(b, ch)
    ELSIF u & (ch >= 80X) & (ch < 0C0X) THEN  (* within a character *)
    ELSE LS.Char(b, "_")
    END;
    INC(i)
  END
END ConvertToPDFName;

(* A word of the text of s from s[from], without a line ending: the C
   kept the ending of a line of an EPS file, and printed it in the
   trailer as an empty line (PLAN.md, upstream bug 50) *)
PROCEDURE WordFrom(s: ARRAY OF CHAR; from: LONGINT): N.Word;
  VAR b: LS.Buffer; i: LONGINT;
BEGIN
  LS.Clear(b);
  i := from;
  WHILE s[i] # 0X DO LS.Char(b, s[i]); INC(i) END;
  i := b.len;
  WHILE (i > 0) & ((b.s[i-1] = 0AX) OR (b.s[i-1] = 0DX)) DO DEC(i) END;
  LS.Truncate(b, i);
  RETURN L.MakeWord(N.word, b.s^, LoutDiag.none)
END WordFrom;

(* EPS files *)

(* z45's ReadOneBinaryLine(fp, buf, MAX_LINE, &count, &len): one line of
   fp and its ending (LF, CR, LF CR or CR LF) in buf[0..count-1], and a
   0X after them; reading at most len bytes if len >= 0, and len less
   those read. 0 at the end of the file, 2 if the line was cut short,
   else 1. The C left a cut line without its 0X, so that the tests of
   its beginning read what an earlier line left (bug 52). *)
PROCEDURE ReadBinaryLine(fp: LoutIO.File; VAR buf: Line;
                         VAR count, len: LONGINT): INTEGER;
  VAR c, d: INTEGER;
BEGIN
  count := 0;
  LOOP
    c := LoutIO.Get(fp);
    IF (c = LoutIO.eof) OR (c = 0AH) OR (c = 0DH) THEN EXIT END;
    IF len = 0 THEN c := LoutIO.eof; EXIT END;
    IF len > 0 THEN DEC(len) END;
    buf[count] := CHR(c); INC(count);
    IF count >= maxLine - 3 THEN buf[count] := 0X; RETURN 2 END
  END;
  IF c = LoutIO.eof THEN
    IF count = 0 THEN buf[0] := 0X; RETURN 0 END
  ELSE
    IF len > 0 THEN DEC(len) END;
    buf[count] := CHR(c); INC(count);
    d := LoutIO.Get(fp);
    IF (c = 0AH) & (d = 0DH) OR (c = 0DH) & (d = 0AH) THEN
      IF len > 0 THEN DEC(len) END;
      buf[count] := CHR(d); INC(count)
    ELSIF d # LoutIO.eof THEN LoutIO.Unget(fp, d)
    END
  END;
  buf[count] := 0X;
  RETURN 1
END ReadBinaryLine;

(* PS_BtoI: the little-endian 32-bit int at h[i] *)
PROCEDURE BtoI(VAR h: ARRAY OF CHAR; i: INTEGER): LONGINT;
  VAR v: LONGINT;
BEGIN
  v := ORD(h[i]) + ORD(h[i+1]) * 100H + ORD(h[i+2]) * 10000H
    + ORD(h[i+3]) * 1000000H;
  IF ORD(h[i+3]) >= 128 THEN v := v - 100000000H END;
  RETURN v
END BtoI;

(* PS_FindEPSSegment(fp, &len): if fp is an EPSF with a binary header,
   fp at the start of its PostScript and len its length; otherwise fp
   where it was and len -1 *)
PROCEDURE FindEPSSegment(fp: LoutIO.File; VAR len: LONGINT);
  CONST headerLen = 30;
  VAR h: ARRAY headerLen OF CHAR; orig, start: LONGINT; ok: BOOLEAN;
BEGIN
  len := -1;
  orig := LoutIO.Tell(fp);
  IF orig < 0 THEN orig := 0 END;
  ok := LoutIO.Seek(fp, 0, LoutIO.fromStart);
  ok := (LoutIO.Read(fp, h, 0, headerLen) = headerLen)
    & (h[0] = 0C5X) & (h[1] = 0D0X) & (h[2] = 0D3X) & (h[3] = 0C6X);
  IF ok THEN
    start := BtoI(h, 4);
    IF start > 0 THEN
      len := BtoI(h, 8);
      ok := (len >= 0) & LoutIO.Seek(fp, start, LoutIO.fromStart)
    ELSE ok := FALSE
    END
  END;
  IF ~ok THEN
    len := -1; ok := LoutIO.Seek(fp, orig, LoutIO.fromStart)
  END
END FindEPSSegment;

PROCEDURE StripOut(VAR buf: Line; stripAll: BOOLEAN): BOOLEAN;
BEGIN
  RETURN stripAll & LS.BeginsWith(buf, "%%")
    OR LS.BeginsWith(buf, "%%EOF") OR LS.BeginsWith(buf, "%%Trailer")
END StripOut;

(* PS_PrintEPSFile(fp, pos, strip_all): EPS file fp copied to the
   output, its needed resources kept for the trailer; every line
   beginning %% left out if stripAll, else only the dangerous ones *)
PROCEDURE PrintEPSFile(fp: LoutIO.File; pos: LoutDiag.Pos; stripAll: BOOLEAN);
  VAR state, x: INTEGER; count, len, at: LONGINT; buf: Line; ok: BOOLEAN;

  (* the line, to the output or, for EPSText, to epsText, where a 0X,
     which only binary data has, is a space *)
  PROCEDURE Copy;
    VAR k: LONGINT;
  BEGIN
    IF ~toText THEN LoutIO.Bytes(out, buf, 0, count)
    ELSE
      FOR k := 0 TO count - 1 DO
        IF buf[k] = 0X THEN LS.Char(epsText, " ") ELSE LS.Char(epsText, buf[k]) END
      END
    END
  END Copy;

  PROCEDURE Next(s: INTEGER);
  BEGIN
    IF ReadBinaryLine(fp, buf, count, len) = 0 THEN state := finished
    ELSE state := s
    END
  END Next;

BEGIN
  FindEPSSegment(fp, len);
  Next(skipping);
  WHILE state # finished DO
    IF state = skipping THEN
      IF LS.BeginsWith(buf, "%%DocumentNeededResources:")
        & ~LS.Contains(buf, "(atend)") THEN
        IF ~toText THEN L.Link(needs, WordFrom(buf, 26)) END;
        Next(readingDnr)
      ELSE
        IF LS.BeginsWith(buf, "%%LanguageLevel:") THEN
          at := 16;
          IF ~LoutLibc.ScanIntAt(buf, at, x) OR (x > 2) THEN
            LoutDiag.Error(49, 10, "ignoring LanguageLevel comment in EPS file",
              LoutDiag.warn, pos)
          END
        END;
        IF LS.BeginsWith(buf, "%%Extensions:") THEN
          LoutDiag.Error(49, 11, "ignoring Extensions comment in EPS file",
            LoutDiag.warn, pos)
        END;
        IF ~StripOut(buf, stripAll) THEN Copy END;
        Next(skipping)
      END
    ELSE (* readingDnr *)
      IF LS.BeginsWith(buf, "%%+") THEN
        IF ~toText THEN L.Link(needs, WordFrom(buf, 3)) END;
        Next(readingDnr)
      ELSE
        IF ~StripOut(buf, stripAll) THEN Copy END;
        Next(skipping)
      END
    END
  END;
  (* in case the last line has no line ending *)
  IF toText THEN LS.Char(epsText, 0AX) ELSE Ln END;
  ok := LoutIO.Close(fp)
END PrintEPSFile;

(* EPSText(fp, pos, b): EPS file fp's PostScript in b, as PrintEPSFile
   would print it, for the PDF back end's interpreter (PLAN.md, Phase
   14.2.5); fp closed *)
PROCEDURE EPSText*(fp: LoutIO.File; pos: LoutDiag.Pos; VAR b: LS.Buffer);
BEGIN
  toText := TRUE; LS.Clear(epsText);
  PrintEPSFile(fp, pos, FALSE);
  toText := FALSE;
  LS.Clear(b); LS.Append(b, epsText.s^); LS.Clear(epsText)
END EPSText;

(* PS_FindBoundingBox(fp, pos, &llx, &lly, &urx, &ury): whether EPS file
   fp, if not NIL, has a bounding box, which is then in llx etc., else
   0; pos is for messages *)
PROCEDURE FindBoundingBox(fp: LoutIO.File; pos: LoutDiag.Pos;
                          VAR llx, lly, urx, ury: INTEGER): BOOLEAN;
  VAR b: LS.Buffer; len, at: LONGINT; fllx, flly, furx, fury: REAL;
BEGIN
  llx := 0; lly := 0; urx := 0; ury := 0;
  IF fp = NIL THEN
    LoutDiag.Error(49, 17, "EPS file ignored (cannot open file)",
      LoutDiag.warn, pos);
    RETURN FALSE
  END;
  FindEPSSegment(fp, len);
  IF ~LoutIO.ReadLine(fp, b) THEN
    LoutDiag.Error(49, 23, "EPS file ignored (file is empty)",
      LoutDiag.warn, pos);
    RETURN FALSE
  END;
  IF ~LS.BeginsWith(b.s^, "%!") THEN
    LoutDiag.Error(49, 19, "EPS file ignored (bad first line in file)",
      LoutDiag.warn, pos);
    RETURN FALSE
  END;
  WHILE LoutIO.ReadLine(fp, b) DO
    IF LS.BeginsWith(b.s^, "%%BoundingBox:")
      & ~LS.Contains(b.s^, "(atend)") THEN
      at := 14;
      IF LoutLibc.ScanRealAt(b.s^, at, fllx)
        & LoutLibc.ScanRealAt(b.s^, at, flly)
        & LoutLibc.ScanRealAt(b.s^, at, furx)
        & LoutLibc.ScanRealAt(b.s^, at, fury) THEN
        llx := LoutLibc.FloatInt(fllx); lly := LoutLibc.FloatInt(flly);
        urx := LoutLibc.FloatInt(furx); ury := LoutLibc.FloatInt(fury);
        RETURN TRUE
      ELSE
        LoutDiag.Error(49, 20,
          "EPS given zero size (bad BoundingBox line in file)",
          LoutDiag.warn, pos);
        RETURN FALSE
      END
    END
  END;
  LoutDiag.Error(49, 18, "EPS given zero size (no BoundingBox line in file)",
    LoutDiag.warn, pos);
  RETURN FALSE
END FindBoundingBox;

(* LoutHooks.IncGraphicBBox: z12's MinSize of @IncludeGraphic or
   @SysIncludeGraphic x, whose file is named by word y *)
PROCEDURE IncGraphicBBox(x, y: Node): BOOLEAN;
  VAR w: N.Word; fp: LoutIO.File; full: N.Word; cp, ok, done: BOOLEAN;
    llx, lly, urx, ury: INTEGER;
BEGIN
  w := y(N.Word);
  fp := F.OpenIncGraphicFile(w.text^, x.kind = N.sincgraphic,
    C.safeExecution, full, w.pos, cp);
  ok := FindBoundingBox(fp, w.pos, llx, lly, urx, ury);
  w.back[N.colm] := llx; w.back[N.rowm] := lly;
  w.fwd[N.colm] := urx; w.fwd[N.rowm] := ury;
  IF fp # NIL THEN
    done := LoutIO.Close(fp);
    IF cp THEN done := LoutLibc.Remove(louteps) END
  END;
  RETURN ok
END IncGraphicBBox;

(* LoutHooks.IncGRepeated: PS_IncGRepeated(x), x the file name word of
   an @IncludeGraphicRepeated or @SysIncludeGraphicRepeated *)
PROCEDURE IncGRepeated(x: Node);
BEGIN
  IF incgFiles = NIL THEN incgFiles := L.New(N.acat) END;
  L.Link(incgFiles, x)
END IncGRepeated;

(* PS_FindIncGRepeated(x, typ): the number of @IncludeGraphicRepeated
   file x's text, or 0; warning if its kind contradicts typ *)
PROCEDURE FindIncGRepeated(x: N.Word; typ: INTEGER): INTEGER;
  VAR link: Node; y: N.Word; i: INTEGER; b: LS.Buffer;
BEGIN
  IF incgFiles # NIL THEN
    i := 1; link := L.Down(incgFiles);
    WHILE link # incgFiles DO
      y := WordAt(link);
      IF LS.Equal(x.text^, y.text^) THEN
        IF (typ = N.incgraphic) & (y.incgType = N.sincgraphic) THEN
          F.FilePos(b, y.pos);
          LoutDiag.Begin(49, 15,
            "use of %s rather than %s contradicts prior %s at %s",
            LoutDiag.warn, x.pos);
          LoutDiag.S(K.incgraphic); LoutDiag.S(K.sincgraphic);
          LoutDiag.S(K.sincgRepeated); LoutDiag.S(b.s^); LoutDiag.End
        ELSIF (typ = N.sincgraphic) & (y.incgType = N.incgraphic) THEN
          F.FilePos(b, y.pos);
          LoutDiag.Begin(49, 16,
            "use of %s rather than %s contradicts prior %s at %s",
            LoutDiag.warn, x.pos);
          LoutDiag.S(K.sincgraphic); LoutDiag.S(K.incgraphic);
          LoutDiag.S(K.incgRepeated); LoutDiag.S(b.s^); LoutDiag.End
        ELSE RETURN i
        END
      END;
      INC(i); link := L.NextDown(link)
    END
  END;
  RETURN 0
END FindIncGRepeated;

(* MediaName(h, v): the DSC media name of a page h by v *)
PROCEDURE MediaName(h, v: INTEGER; VAR name: ARRAY OF CHAR);
  PROCEDURE Is(w, d: INTEGER; n: ARRAY OF CHAR): BOOLEAN;
  BEGIN
    IF (h = w * N.pt) & (v = d * N.pt) THEN COPY(n, name); RETURN TRUE END;
    RETURN FALSE
  END Is;
BEGIN
  IF ~(Is(612, 792, "Letter") OR Is(792, 1224, "Tabloid")
    OR Is(1224, 792, "Ledger") OR Is(612, 1008, "Legal")
    OR Is(396, 612, "Statement") OR Is(540, 720, "Executive")
    OR Is(842, 1190, "A3") OR Is(595, 842, "A4") OR Is(420, 595, "A5")
    OR Is(729, 1032, "B4") OR Is(516, 729, "B5") OR Is(612, 936, "Folio")
    OR Is(610, 780, "Quarto") OR Is(720, 1008, "10x14")) THEN
    COPY("Plain", name)
  END
END MediaName;

(* The C's a / b, b > 0, which truncates *)
PROCEDURE Quot(a, b: INTEGER): INTEGER;
BEGIN
  IF a >= 0 THEN RETURN a DIV b ELSE RETURN -((-a) DIV b) END
END Quot;

(* The %%Page comment and the page's setup, as both PrintBeforeFirstPage
   and PrintBetweenPages end *)
PROCEDURE PageHeader(label: ARRAY OF CHAR);
  VAR i: LONGINT;
BEGIN
  S("%%Page: ");
  i := 0;
  WHILE label[i] # 0X DO B.PrintForm(out, label[i]); INC(i) END;
  INC(pagecount); S(" "); I(pagecount); Ln;
  P("%%BeginPageSetup");
  B.FontPageResources;
  P("/pgsave save def");
  B.FontPageSetup;
  Fonts.AdvanceCurrentPage;
  R4(1.0D0 / N.pt); S(" dup scale "); I(N.pt DIV 2); P(" setlinewidth");
  P("%%EndPageSetup")
END PageHeader;

(* The numbers LoutGraphic and LoutGr2 begin with *)
PROCEDURE GraphicNumbers(x: Node; VAR st: N.Style);
BEGIN
  I(N.Size(x, N.colm)); S(" "); I(N.Size(x, N.rowm)); S(" ");
  I(N.Back(x, N.colm)); S(" "); I(N.Fwd(x, N.rowm)); S(" ");
  IF currentfont <= 0 THEN I(12 * N.pt) ELSE I(Fonts.Size(currentfont, x)) END;
  S(" "); I(st.lineGap.width); S(" "); I(st.spaceGap.width)
END GraphicNumbers;

PROCEDURE PrintComposite(f: Fonts.Font; i: INTEGER; outline: BOOLEAN);
  VAR code: CHAR; x, y: INTEGER;
BEGIN
  f.Piece(i, code, x, y);
  WHILE code # 0X DO
    I(x); S(" "); I(y); S(" ("); LoutIO.Char(out, code); S(")");
    IF outline THEN S("co ") ELSE S("c ") END;
    INC(i); f.Piece(i, code, x, y)
  END
END PrintComposite;

(* The output held back *)

(* The held output's bytes from up to to, written out *)
PROCEDURE Copy(from, to: LONGINT);
  VAR n, k: LONGINT;
BEGIN
  IF LoutIO.Seek(out, from, LoutIO.fromStart) THEN
    WHILE from < to DO
      n := to - from; IF n > LEN(copyBuf) THEN n := LEN(copyBuf) END;
      k := LoutIO.Read(out, copyBuf, 0, n);
      IF k <= 0 THEN from := to
      ELSE LoutIO.Bytes(real, copyBuf, 0, k); INC(from, k)
      END
    END
  END
END Copy;

(* The output held back written out, with the fonts embedded if fonts,
   and output written straight from now on *)
PROCEDURE Release(fonts: BOOLEAN);
  VAR end: LONGINT;
BEGIN
  IF held THEN
    held := FALSE; LoutDiag.AtFatal := NIL;
    end := LoutIO.Tell(out);
    IF fonts & PSF.Any() THEN
      Copy(0, levelAt);
      IF PSF.Level3() THEN LoutIO.String(real, "%%LanguageLevel: 3"); LoutIO.Ln(real)
      ELSE Copy(levelAt, levelEnd)
      END;
      Copy(levelEnd, setupAt);
      PSF.Write(real);
      Copy(setupAt, end)
    ELSE Copy(0, end)
    END;
    IF LoutIO.Close(out) THEN END;
    out := real
  END;
  PSF.Clear
END Release;

(* For LoutDiag: a fatal error's output is what was printed, as is *)
PROCEDURE AtFatal;
BEGIN Release(FALSE)
END AtFatal;

(* The back end *)

PROCEDURE (b: BackEnd) PrintInitialize*(fp: LoutIO.File; enc: BOOLEAN);
  VAR i: INTEGER;
BEGIN
  real := fp; out := fp; held := FALSE;
  levelAt := 0; levelEnd := 0; setupAt := 0;
  IF fp # NIL THEN
    out := LoutIO.Temp();
    IF out = NIL THEN out := fp
    ELSE held := TRUE; LoutDiag.AtFatal := AtFatal
    END
  END;
  encapsulated := enc;
  prologueDone := FALSE;
  gsTop := -1;
  currentfont := noFont;
  currentbaselinemark := FALSE;
  currentcolour := noColour;
  currenttexture := noTexture;
  cpexists := FALSE;
  wordcount := 0; pagecount := 0;
  needs := L.New(N.acat);
  supplied := L.New(N.acat);
  incgFiles := NIL;
  FOR i := 0 TO linkBuckets - 1 DO linkDests[i] := NIL END;
  linkDestNames := L.New(N.acat);
  linkSources := L.New(N.acat);
  Outline.Init(bookmarks)
END PrintInitialize;

PROCEDURE (b: BackEnd) PrintLength*(VAR buf: LS.Buffer; length, dim: INTEGER);
BEGIN
  LS.Clear(buf);
  LS.Fixed(buf, LoutLibc.Float(LoutLibc.Float(length) / N.cm), 3);
  LS.Char(buf, "c")
END PrintLength;

PROCEDURE (b: BackEnd) PrintPageSetupForFont*(face: N.Word; page: INTEGER;
    fontName, shortName: ARRAY OF CHAR);
  VAR enc: LS.String;
BEGIN
  S("%%IncludeResource: font "); P(fontName);
  IF face.fontRecoded THEN
    B.MapEnsurePrinted(face.fontMapping, page);
    enc := Maps.EncodingName(face.fontMapping);
    S("/"); S(fontName); S(shortName); S(" "); S(enc^);
    S(" /"); S(fontName); P(" LoutRecode");
    S("/"); S(shortName); S(" { /"); S(fontName); S(shortName);
    P(" LoutFont } def")
  ELSE
    S("/"); S(shortName); S(" { /"); S(fontName); P(" LoutFont } def")
  END
END PrintPageSetupForFont;

PROCEDURE (b: BackEnd) PrintPageResourceForFont*(fontName: ARRAY OF CHAR;
    first: BOOLEAN);
BEGIN
  IF first THEN S("%%PageResources:") ELSE S("%%+") END;
  S(" font "); P(fontName)
END PrintPageResourceForFont;

PROCEDURE (b: BackEnd) PrintMapping*(m: INTEGER);
  VAR name, ch: LS.String; i: INTEGER;
BEGIN
  name := Maps.EncodingName(m);
  S("%%BeginResource: encoding "); P(name^);
  S("/"); S(name^); P(" [");
  FOR i := 0 TO 255 DO
    ch := Maps.CharName(m, CHR(i));
    S("/"); S(ch^);
    IF (i + 1) MOD 8 # 0 THEN S(" ") ELSE Ln END
  END;
  P("] def");
  P("%%EndResource");
  Ln
END PrintMapping;

(* A line of b *)
PROCEDURE BP(VAR b: LS.Buffer; s: ARRAY OF CHAR);
BEGIN LS.Append(b, s); LS.Char(b, 0AX)
END BP;

PROCEDURE BUnit(VAR b: LS.Buffer; name: ARRAY OF CHAR; n: INTEGER);
BEGIN
  LS.Char(b, "/"); LS.Append(b, name); LS.Append(b, " { "); LS.Int(b, n);
  BP(b, " mul } bind def")
END BUnit;

(* StartUp(b): the prologue's procset, LoutStartUp, in b: the
   procedures Lout's PostScript calls. The PDF back end runs it too,
   in LoutPS, before any @Graphic's PostScript (PLAN.md, Phase 14.2). *)
PROCEDURE StartUp*(VAR b: LS.Buffer);
BEGIN
  LS.Clear(b);
  BP(b, "/cp_x 0 def");
  BP(b, "/cp_y 0 def");
  BP(b, "/louts 0 def");
  BP(b, "/loutv 0 def");
  BP(b, "/loutf 0 def");
  BP(b, "/ymark 0 def");
  BP(b, "/xmark 0 def");
  BP(b, "/ysize 0 def");
  BP(b, "/xsize 0 def");
  BP(b, "/save_cp { currentpoint /cp_y exch def /cp_x exch def } bind def");
  BP(b, "/restore_cp { cp_x cp_y moveto } bind def");
  BP(b, "/outline { gsave 1 1 1 setrgbcolor dup show save_cp");
  BP(b, "  grestore true charpath stroke restore_cp } bind def");
  BP(b, "/m  { 3 1 roll moveto show } bind def");
  BP(b, "/mo { 3 1 roll moveto outline } bind def");
  BP(b, "/s  { exch currentpoint exch pop moveto show } bind def");
  BP(b, "/so { exch currentpoint exch pop moveto outline } bind def");
  BP(b, "/k  { exch neg 0 rmoveto show } bind def");
  BP(b, "/ko { exch neg 0 rmoveto outline } bind def");
  BP(b, "/r  { exch 0 rmoveto show } bind def");
  BP(b, "/ro { exch 0 rmoveto outline } bind def");
  BP(b, "/c  { gsave 3 1 roll rmoveto show grestore } bind def");
  BP(b, "/co { gsave 3 1 roll rmoveto outline grestore } bind def");
  BP(b, "/ul { gsave setlinewidth dup 3 1 roll");
  BP(b, "      moveto lineto stroke grestore } bind def");
  BUnit(b, "in", N.in);
  BUnit(b, "cm", N.cm);
  BUnit(b, "pt", N.pt);
  BUnit(b, "em", N.em);
  BP(b, "/sp { louts mul } def");
  BP(b, "/vs { loutv mul } def");
  BP(b, "/ft { loutf mul } def");
  BP(b, "/dg {           } def");
  LS.Char(b, 0AX);
  BP(b, "/LoutGraphic {");
  BP(b, "  /louts exch def");
  BP(b, "  /loutv exch def");
  BP(b, "  /loutf exch def");
  BP(b, "  /ymark exch def");
  BP(b, "  /xmark exch def");
  BP(b, "  /ysize exch def");
  BP(b, "  /xsize exch def");
  BP(b, "} def");
  LS.Char(b, 0AX);
  BP(b, "/LoutGr2 { gsave translate LoutGraphic gsave } def");
  LS.Char(b, 0AX);
  (* print definition used by Lout output to recode fonts *)
  (* adapted from PostScript Language Reference Manual (2nd Ed), p. 275 *)
  (* usage: /<fullname> <encodingvector> /<originalname> LoutRecode - *)
  BP(b, "/LoutFont");
  BP(b, "{ findfont exch scalefont setfont");
  BP(b, "} bind def");
  LS.Char(b, 0AX);
  BP(b, "/LoutRecode {");
  BP(b, "  { findfont dup length dict begin");
  BP(b, "    {1 index /FID ne {def} {pop pop} ifelse} forall");
  BP(b, "    /Encoding exch def");
  BP(b, "    currentdict end definefont pop");
  BP(b, "  }");
  BP(b, "  stopped pop");
  BP(b, "} bind def");
  LS.Char(b, 0AX);
  (* print definitions used by Lout output when including EPSF files *)
  (* copied from PostScript Language Reference Manual (2nd Ed.), p. 726 *)
  (* but then revised to follow Adobe's Technical Note #5144 *)
  BP(b, "/PreEPSF_state 0 def");
  BP(b, "/dict_stack 0 def");
  BP(b, "/ops_count 0 def");
  BP(b, "/LoutStartEPSF { % prepare for EPSF inclusion");
  BP(b, "  /PreEPSF_state save def");
  BP(b, "  /dict_stack countdictstack def");
  BP(b, "  /ops_count count 1 sub def");
  BP(b, "  20 dict begin");
  BP(b, "  /showpage {} def");
  BP(b, "  0 setgray 0 setlinecap");
  BP(b, "  1 setlinewidth 0 setlinejoin");
  BP(b, "  10 setmiterlimit [] 0 setdash newpath");
  BP(b, "  /languagelevel where");
  BP(b, "  { pop languagelevel");
  BP(b, "    1 ne");
  BP(b, "    { false setstrokeadjust false setoverprint");
  BP(b, "    } if");
  BP(b, "  } if");
  BP(b, "} bind def");
  LS.Char(b, 0AX);
  BP(b, "/LoutEPSFCleanUp { % clean up after EPSF inclusion");
  BP(b, "  count ops_count sub { pop } repeat");
  BP(b, "  countdictstack dict_stack sub { end } repeat");
  BP(b, "  PreEPSF_state restore");
  BP(b, "} bind def");
  LS.Char(b, 0AX);
  (* print textures definitions - see Expert's Guide for explanation *)
  BP(b, "% Find current texture (may be null)");
  BP(b, "% - LoutCurrentP p");
  BP(b, "/LoutCurrentP");
  BP(b, "{");
  BP(b, "  currentcolorspace");
  BP(b, "  0 get /Pattern eq");
  BP(b, "  {");
  BP(b, "    [ currentcolor ]");
  BP(b, "    dup length 1 sub get");
  BP(b, "  }");
  BP(b, "  {");
  BP(b, "    null");
  BP(b, "  } ifelse");
  BP(b, "} def");
  LS.Char(b, 0AX);
  BP(b, "% Find current color and color space");
  BP(b, "% - LoutCurrentCCS c cs");
  BP(b, "/LoutCurrentCCS");
  BP(b, "{");
  BP(b, "  LoutCurrentP dup null eq");
  BP(b, "  {");
  BP(b, "    pop [ currentcolor ]");
  BP(b, "    currentcolorspace");
  BP(b, "  }");
  BP(b, "  {");
  BP(b, "    dup");
  BP(b, "    /UnderlyingColor get");
  BP(b, "    exch /UnderlyingColorSpace get");
  BP(b, "  } ifelse");
  BP(b, "} def");
  LS.Char(b, 0AX);
  BP(b, "% Install c, cs, and (a copy of) p into graphics state");
  BP(b, "% c cs p LoutSetCCSP -");
  BP(b, "/LoutSetCCSP");
  BP(b, "{");
  BP(b, "  dup null eq");
  BP(b, "  {");
  BP(b, "    pop setcolorspace");
  BP(b, "    aload pop setcolor");
  BP(b, "  }");
  BP(b, "  {");
  BP(b, "    % copy pattern dictionary");
  BP(b, "    12 dict copy");
  LS.Char(b, 0AX);
  BP(b, "    % record cs and c in p");
  BP(b, "    dup /UnderlyingColorSpace 3 index");
  BP(b, "    put");
  BP(b, "    dup /UnderlyingColor 4 index");
  BP(b, "    put");
  LS.Char(b, 0AX);
  BP(b, "    % do setcolorspace and setcolor");
  BP(b, "    dup /PaintType get 1 eq");
  BP(b, "    {");
  BP(b, "      [ /Pattern ] setcolorspace");
  BP(b, "      setcolor");
  BP(b, "      pop pop");
  BP(b, "    }");
  BP(b, "    {");
  BP(b, "      [ /Pattern");
  BP(b, "      4 -1 roll");
  BP(b, "      ] setcolorspace");
  BP(b, "      exch aload length 1 add");
  BP(b, "      -1 roll");
  BP(b, "      setcolor");
  BP(b, "    } ifelse");
  BP(b, "  } ifelse");
  BP(b, "} bind def");
  LS.Char(b, 0AX);
  BP(b, "% num LoutSetGray -");
  BP(b, "/LoutSetGray");
  BP(b, "{");
  BP(b, "  [ 2 1 roll ]");
  BP(b, "  [ /DeviceGray ]");
  BP(b, "  LoutCurrentP");
  BP(b, "  LoutSetCCSP");
  BP(b, "} bind def");
  LS.Char(b, 0AX);
  BP(b, "% r g b LoutSetRGBColor -");
  BP(b, "/LoutSetRGBColor");
  BP(b, "{");
  BP(b, "  [ 4 1 roll ]");
  BP(b, "  [ /DeviceRGB ]");
  BP(b, "  LoutCurrentP");
  BP(b, "  LoutSetCCSP");
  BP(b, "} bind def");
  LS.Char(b, 0AX);
  BP(b, "% h s b LoutSetHSBColor -");
  BP(b, "/LoutSetHSBColor");
  BP(b, "{");
  BP(b, "  gsave sethsbcolor");
  BP(b, "  currentrgbcolor grestore");
  BP(b, "  LoutSetRGBColor");
  BP(b, "} bind def");
  LS.Char(b, 0AX);
  BP(b, "% c m y k LoutSetRGBColor -");
  BP(b, "/LoutSetCMYKColor");
  BP(b, "{");
  BP(b, "  [ 5 1 roll ]");
  BP(b, "  [ /DeviceCMYK ]");
  BP(b, "  LoutCurrentP");
  BP(b, "  LoutSetCCSP");
  BP(b, "} bind def");
  LS.Char(b, 0AX);
  BP(b, "% p LoutSetTexture -");
  BP(b, "/LoutSetTexture");
  BP(b, "{");
  IF C.useTexture THEN
    BP(b, "  LoutCurrentCCS");
    BP(b, "  3 -1 roll");
    BP(b, "  LoutSetCCSP")
  ELSE
    BP(b, "  pop % textures not used")
  END;
  BP(b, "} bind def");
  LS.Char(b, 0AX);
  BP(b, "% <scale > <scalex> <scaley> <rotate> <hshift> <vshift>");
  BP(b, "% <painttype> <bbox> <xstep> <ystep> <paintproc> LoutMakeTexture p");
  BP(b, "/LoutMakeTexture");
  BP(b, "{");
  BP(b, "  12 dict begin");
  BP(b, "  /PaintProc exch def");
  BP(b, "  /YStep exch def");
  BP(b, "  /XStep exch def");
  BP(b, "  /BBox exch def");
  BP(b, "  /PaintType exch def");
  BP(b, "  /PatternType 1 def");
  BP(b, "  /TilingType 1 def");
  BP(b, "  currentdict end");
  BP(b, "  7 1 roll");
  BP(b, "  matrix translate");
  BP(b, "  5 1 roll");
  BP(b, "  matrix rotate");
  BP(b, "  4 1 roll");
  BP(b, "  matrix scale");
  BP(b, "  exch dup matrix scale");
  BP(b, "  matrix concatmatrix");
  BP(b, "  matrix concatmatrix");
  BP(b, "  matrix concatmatrix");
  BP(b, "  /makepattern where");
  BP(b, "  {");
  BP(b, "    pop makepattern");
  BP(b, "  }");
  BP(b, "  {");
  BP(b, "    pop pop null");
  BP(b, "  } ifelse");
  BP(b, "} bind def");
  LS.Char(b, 0AX);
  BP(b, "/LoutTextureSolid");
  BP(b, "{");
  BP(b, "  null");
  BP(b, "  LoutSetTexture");
  BP(b, "} bind def")
END StartUp;

(* The PostScript prologue, augmented with each @PrependGraphic or
   @SysPrependGraphic file, a form for each @IncludeGraphicRepeated
   file, the encodings, and the first page's setup *)
PROCEDURE (b: BackEnd) PrintBeforeFirstPage*(h, v: INTEGER;
    label: ARRAY OF CHAR);
  VAR media: ARRAY 12 OF CHAR; time, name: LS.String; fnum, n: INTEGER;
    fp: LoutIO.File; line: LS.Buffer; pos: LoutDiag.Pos; ok, cp: BOOLEAN;
    link: Node; x, full: N.Word; llx, lly, urx, ury: INTEGER;
    size: LONGINT; sb: LS.Buffer;
BEGIN
  time := Time.TimeString();

  (* header comments for PostScript DSC 3.0 output *)
  IF encapsulated THEN P("%!PS-Adobe-3.0 EPSF-3.0") ELSE P("%!PS-Adobe-3.0") END;
  S("%%Creator: "); P(C.Version);
  S("%%CreationDate: "); P(time^);
  P("%%DocumentData: Binary");
  P("%%DocumentNeededResources: (atend)");
  P("%%DocumentSuppliedResources: (atend)");
  MediaName(h, v, media);
  S("%%DocumentMedia: "); S(media); S(" "); I(Quot(h, N.pt)); S(" ");
  I(Quot(v, N.pt)); P(" 0 white ()");
  P("%%PageOrder: Ascend");
  levelAt := LoutIO.Tell(out);
  P("%%LanguageLevel: 2");
  levelEnd := LoutIO.Tell(out);
  P("%%Pages: (atend)");
  S("%%BoundingBox: 0 0 "); I(Quot(h, N.pt)); S(" "); I(Quot(v, N.pt)); Ln;
  P("%%EndComments");

  (* procedure definitions *)
  P("%%BeginProlog");
  IF encapsulated THEN
    P("50 dict begin  % EPSF defs in own dict");
    Ln
  END;

  S("%%BeginResource: procset "); P(startUpResource);
  StartUp(sb); LoutIO.String(out, sb.s^);

  (* PostScript forms, if needed *)
  IF incgFiles # NIL THEN
    Ln;
    P("/LoutReadFormEPS {");
    S("  currentfile 0 (Lout_Marker_"); S(time^); P(")");
    P("  /SubFileDecode filter exch 1");
    S("  { 2 copy 4 index "); I(stringSize);
    P(" string readstring 4 1 roll");
    P("    put not { exit } if 1 add");
    P("  } loop");
    P("  1 add 2 copy () put pop currentglobal true setglobal exch");
    P("  0 4 array put setglobal pop");
    P("} bind def")
  END;

  P("%%EndResource");
  Ln;

  (* prepend files, taken to be DSC 3.0 resources; their lines are not
     cut at 2047 bytes as the C's were (bug 51) *)
  fnum := F.FirstFile(F.prependFile);
  WHILE fnum # F.noFile DO
    fp := F.OpenFile(fnum, FALSE, FALSE);
    F.PosOfFile(fnum, pos); name := F.FileName(fnum);
    IF fp = NIL THEN
      LoutDiag.Begin(49, 3, "cannot open %s file %s", LoutDiag.fatal, pos);
      LoutDiag.S(K.prepend); LoutDiag.S(name^); LoutDiag.End
    ELSIF ~LoutIO.ReadLine(fp, line) THEN
      LoutDiag.Begin(49, 4, "%s file %s is empty", LoutDiag.warn, pos);
      LoutDiag.S(K.prepend); LoutDiag.S(name^); LoutDiag.End;
      ok := LoutIO.Close(fp)
    ELSE
      IF LS.BeginsWith(line.s^, "%%BeginResource:") THEN
        L.Link(supplied, WordFrom(line.s^, 16))
      ELSE
        LoutDiag.Begin(49, 5, "%s file %s lacks PostScript BeginResource comment",
          LoutDiag.warn, pos);
        LoutDiag.S(K.prepend); LoutDiag.S(name^); LoutDiag.End
      END;
      P(line.s^);
      S("% "); S(K.prepend); S(" file "); P(name^);
      WHILE LoutIO.ReadLine(fp, line) DO P(line.s^) END;
      Ln;
      ok := LoutIO.Close(fp)
    END;
    fnum := F.NextFile(fnum)
  END;

  P("%%EndProlog");
  Ln;
  P("%%BeginSetup");
  setupAt := LoutIO.Tell(out);

  (* a PostScript form for each @IncludeGraphicRepeated file *)
  IF incgFiles # NIL THEN
    P("<< /MaxFormItem currentsystemparams /MaxFormCache get >> setuserparams");
    Ln;
    n := 1;
    link := L.Down(incgFiles);
    WHILE link # incgFiles DO
      x := WordAt(link);
      fp := F.OpenIncGraphicFile(x.text^, x.incgType = N.sincgraphic,
        C.safeExecution, full, x.pos, cp);
      IF fp = NIL THEN
        LoutDiag.Begin(49, 21, "cannot open %s file %s", LoutDiag.fatal, x.pos);
        LoutDiag.S(K.incgRepeated); LoutDiag.S(x.text^); LoutDiag.End
      END;

      (* its bounding box and size *)
      llx := 0; lly := 0; urx := 0; ury := 0;
      ok := FindBoundingBox(fp, x.pos, llx, lly, urx, ury);
      ok := LoutIO.Seek(fp, 0, LoutIO.fromEnd);
      size := LoutIO.Tell(fp);
      ok := LoutIO.Seek(fp, 0, LoutIO.fromStart);

      (* the form resource; the technical note says size DIV stringSize
         + 2 but means its ceiling + 2, hence + 3 *)
      S("%%BeginResource: form Form"); I(n); Ln;
      S("/Form"); I(n); Ln;
      P("10 dict begin");
      P("  /FormType 1 def");
      S("  /EPSArray "); I(size DIV stringSize + 3); P(" array def");
      P("  /AcquisitionProc {");
      P("    EPSArray dup 0 get dup 0 get");
      P("    dup 3 1 roll 1 add 0 exch put get");
      P("  } bind def");
      Ln;
      P("  /PaintProc {");
      P("    begin");
      P("      EPSArray 0 get 1 save put");
      P("      EPSArray 0 get 2 countdictstack put");
      P("      EPSArray 0 get 3 count 2 sub put");
      P("      20 dict begin");
      P("      /showpage {} def");
      P("      0 setgray 0 setlinecap");
      P("      1 setlinewidth 0 setlinejoin");
      P("      10 setmiterlimit [] 0 setdash newpath");
      P("      /languagelevel where");
      P("      { pop languagelevel 1 ne");
      P("        { false setstrokeadjust false setoverprint } if");
      P("      } if");
      P("      EPSArray 0 get 0 1 put");
      P("      //AcquisitionProc 0 () /SubFileDecode filter");
      P("      cvx exec");
      P("      count EPSArray 0 get 3 get sub { pop } repeat");
      P("      countdictstack EPSArray 0 get 2 get sub { end } repeat");
      P("      EPSArray 0 get 1 get restore");
      P("    end");
      P("  } bind def");
      Ln;
      S("  /BBox [ "); I(llx); S(" "); I(lly); S(" "); I(urx); S(" ");
      I(ury); P(" ] def");
      P("  /Matrix [1 0 0 1 0 0] def");
      S("currentdict end def % Form"); I(n); Ln;
      Ln;
      S("Form"); I(n); P(" /EPSArray get");
      P("LoutReadFormEPS");
      PrintEPSFile(fp, x.pos, TRUE);
      S("Lout_Marker_"); P(time^);
      P("%%EndResource");
      Ln;

      (* remove any unpacked version *)
      IF cp THEN ok := LoutLibc.Remove(louteps) END;
      INC(n);
      link := L.NextDown(link)
    END
  END;

  B.MapPrintEncodings;

  (* pdfmark compatibility code, as in the pdfmark Reference Manual p10 *)
  P("/pdfmark where {pop} {userdict /pdfmark /cleartomark load put} ifelse");

  P("%%EndSetup");
  Ln;
  PageHeader(label);
  Ln;
  prologueDone := TRUE
END PrintBeforeFirstPage;

(* The bookmarks (decision 39) as /OUT pdfmarks, in the order of the
   tree, each with its number of children, which must follow it, and
   going to the /DEST its @Bookmark made; closed, as in PDF *)
PROCEDURE Outlines;
  VAR it: Outline.Item; b: LS.Buffer;
BEGIN
  IF bookmarks.root.first # NIL THEN
    Ln;
    it := bookmarks.root.first;
    WHILE it # NIL DO
      LS.Clear(b); LS.Append(b, "[ /Title ");
      Outline.TextString(b, it.title^);
      IF it.children > 0 THEN
        LS.Append(b, " /Count -"); LS.Int(b, it.children)
      END;
      LS.Append(b, " /Dest /LOUT_bookmark_"); LS.Int(b, it.num);
      LS.Append(b, " /OUT pdfmark"); P(b.s^);
      it := Outline.Next(it)
    END;
    P("[ /PageMode /UseOutlines /DOCVIEW pdfmark")
  END
END Outlines;

PROCEDURE (b: BackEnd) PrintAfterLastPage*;
  VAR link: Node; x: N.Word; firstNeed: BOOLEAN;
BEGIN
  IF prologueDone THEN
    Ln;
    P("pgsave restore");
    P("showpage");
    Outlines;
    IF encapsulated THEN P("end % EPSF defs in own dict") END;
    Ln;
    P("%%Trailer");

    (* the fonts to embed, now that every face is known *)
    PSF.Make;
    IF ~held & PSF.Any() THEN
      LoutDiag.Error(49, 25, "fonts not embedded in PostScript (no temporary file)",
        LoutDiag.warn, LoutDiag.none);
      PSF.Clear
    END;

    (* resources needed (DSC 3.0): fonts, then those of included EPSFs *)
    firstNeed := Fonts.Needed(out, PSF.Supplied);
    link := L.Down(needs);
    WHILE link # needs DO
      x := WordAt(link);
      IF firstNeed THEN S("%%DocumentNeededResources:") ELSE S("%%+") END;
      S(" "); P(x.text^);
      firstNeed := FALSE;
      link := L.NextDown(link)
    END;

    (* resources supplied *)
    S("%%DocumentSuppliedResources: procset "); P(startUpResource);
    link := L.Down(supplied);
    WHILE link # supplied DO
      x := WordAt(link);
      S("%%+ "); P(x.text^);
      link := L.NextDown(link)
    END;
    PSF.ListSupplied(out);
    Maps.PrintPSResources(out);

    S("%%Pages: "); I(pagecount); Ln;
    P("%%EOF")
  END;
  Release(prologueDone)
END PrintAfterLastPage;

(* A new page; the C sets the graphics stack's top to 0 here, not -1,
   so a page after the first can nest one level less, which is kept *)
PROCEDURE (b: BackEnd) PrintBetweenPages*(h, v: INTEGER; label: ARRAY OF CHAR);
BEGIN
  Ln;
  gsTop := 0;
  cpexists := FALSE;
  currentfont := noFont;
  currentbaselinemark := FALSE;
  currentcolour := noColour;
  currenttexture := noTexture;
  IF encapsulated THEN
    b.PrintAfterLastPage;
    LoutDiag.Error(49, 6, "truncating -EPS document at end of first page",
      LoutDiag.fatal, LoutDiag.none)
  END;
  P("pgsave restore");
  P("showpage");
  Ln;
  PageHeader(label);
  wordcount := 0
END PrintBetweenPages;

(* Non-empty word x, its marks crossing at (hpos, vpos); its text is
   changed in place, each ligature's characters to the ligature's, as
   the C's is *)
PROCEDURE (b: BackEnd) PrintWord*(x: N.Word; hpos, vpos: INTEGER);
  VAR f: Fonts.Font; p, q, next: LONGINT; code: CHAR; m: Fonts.Metrics;
    command: ARRAY 3 OF CHAR; ksize, mapping, cmp: INTEGER;
    s: LS.String;

  PROCEDURE Composite(ch: CHAR);
  BEGIN
    S(")"); S(command); S(" ");
    PrintComposite(f, f.Composite(ch), x.wordOutline);
    f.GetMetrics(ch, m); I(m.right);
    S("(");
    IF x.wordOutline THEN command := "ro" ELSE command := "r" END
  END Composite;

BEGIN
  INC(B.totalWordCount);
  SetBaseLineMarkAndFont(x.wordBaselinemark, x.wordFont);
  SetColourAndTexture(x.wordColour, x.wordTexture);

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

  (* move to x's coordinates *)
  vpos := vpos - currentxheight2;
  IF cpexists & (currenty = vpos) THEN
    I(hpos);
    IF x.wordOutline THEN command := "so" ELSE command := "s" END
  ELSE
    currenty := vpos;
    I(hpos); S(" "); I(currenty);
    IF x.wordOutline THEN command := "mo" ELSE command := "m" END;
    cpexists := TRUE
  END;

  (* show its text *)
  S("(");
  IF f.Composite(s[0]) # 0 THEN Composite(s[0]) ELSE B.PrintForm(out, s[0]) END;
  mapping := f.table.fontMapping;
  p := 1;
  WHILE s[p] # 0X DO
    ksize := Fonts.KernLength(f, mapping, s[p-1], s[p]);
    IF ksize # 0 THEN
      S(")"); S(command); S(" "); I(-ksize); S("(");
      INC(wordcount);
      IF x.wordOutline THEN command := "ko" ELSE command := "k" END
    END;
    cmp := f.Composite(s[p]);
    IF cmp # 0 THEN Composite(s[p]) ELSE B.PrintForm(out, s[p]) END;
    INC(p)
  END;
  INC(wordcount);
  IF wordcount >= 5 THEN
    S(")"); P(command); wordcount := 0
  ELSE S(")"); S(command); S(" ")
  END
END PrintWord;

PROCEDURE (b: BackEnd) PrintPlainGraphic*(x: Node; xmk, ymk: INTEGER; z: Node);
BEGIN HALT(broken)  (* only plain text has plain graphics *)
END PrintPlainGraphic;

PROCEDURE (b: BackEnd) PrintUnderline*(fnum, col, pat, xstart, xstop,
    ymk: INTEGER);
  VAR f: Fonts.Font;
BEGIN
  SetColourAndTexture(col, pat);
  f := Fonts.Get(fnum);
  I(xstart); S(" "); I(xstop); S(" "); I(ymk - f.underlinePos); S(" ");
  I(f.underlineThick); P(" ul")
END PrintUnderline;

PROCEDURE (b: BackEnd) CoordTranslate*(xdist, ydist: INTEGER);
BEGIN
  I(xdist); S(" "); I(ydist); P(" translate");
  cpexists := FALSE
END CoordTranslate;

PROCEDURE (b: BackEnd) CoordRotate*(amount: INTEGER);
BEGIN
  R4(LoutLibc.Float(LoutLibc.Float(amount) / N.dg)); P(" rotate");
  cpexists := FALSE
END CoordRotate;

PROCEDURE (b: BackEnd) CoordScale*(hfactor, vfactor: REAL);
BEGIN
  R4(LoutLibc.Float(hfactor)); S(" "); R4(LoutLibc.Float(vfactor));
  P(" scale");
  cpexists := FALSE
END CoordScale;

PROCEDURE (b: BackEnd) CoordHMirror*;
BEGIN
  cpexists := FALSE;
  P("[-1 0 0 1 0 0] concat")
END CoordHMirror;

PROCEDURE (b: BackEnd) CoordVMirror*;
BEGIN
  cpexists := FALSE;
  P("[1 0 0 -1 0 0] concat")
END CoordVMirror;

(* x is only for the message *)
PROCEDURE (b: BackEnd) SaveGraphicState*(x: Node);
  VAR pos: LoutDiag.Pos;
BEGIN
  P("gsave");
  IF gsTop + 1 >= maxGs THEN
    N.GetPos(x, pos);
    LoutDiag.Begin(49, 7, "rotations, graphics etc. too deeply nested (max is %d)",
      LoutDiag.fatal, pos);
    LoutDiag.I(maxGs); LoutDiag.End
  END;
  Push
END SaveGraphicState;

(* A space is printed before, since this may follow PrintGraphicObject,
   which ends without one *)
PROCEDURE (b: BackEnd) RestoreGraphicState*;
BEGIN
  Ln;
  P("grestore");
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
  VAR link, y: Node; w: N.Word; pos: LoutDiag.Pos;
BEGIN
  IF (x.kind = N.word) OR (x.kind = N.qword) THEN
    w := x(N.Word); S(w.text^)
  ELSIF x.kind = N.acat THEN
    link := L.Down(x);
    WHILE link # x DO
      y := L.Child(link);
      IF y.kind = N.gapObj THEN
        IF y(N.Item).vspace > 0 THEN Ln
        ELSIF y(N.Item).hspace > 0 THEN S(" ")
        END
      ELSIF N.IsWord(y.kind) OR (y.kind = N.acat) THEN
        b.PrintGraphicObject(y)
      ELSIF (y.kind = N.wide) OR N.IsIndex(y.kind) THEN
        (* ignored: @Wide, and indexes Manifest sometimes inserts *)
      ELSE
        N.GetPos(x, pos);
        LoutDiag.Begin(49, 8, "error in left parameter of %s", LoutDiag.warn, pos);
        LoutDiag.S(K.graphic); LoutDiag.End
      END;
      link := L.NextDown(link)
    END
  ELSE
    N.GetPos(x, pos);
    LoutDiag.Begin(49, 9, "error in left parameter of %s", LoutDiag.warn, pos);
    LoutDiag.S(K.graphic); LoutDiag.End
  END
END PrintGraphicObject;

(* The PostScript that defines xsize, ysize etc. of @Graphic x *)
PROCEDURE (b: BackEnd) DefineGraphicNames*(x: Node);
  VAR o: N.Object;
BEGIN
  ASSERT(x.kind = N.graphic, broken);
  o := x(N.Object);
  SetBaseLineMarkAndFont(o.saveStyle.baselinemark, o.saveStyle.font);
  SetColourAndTexture(o.saveStyle.colour, o.saveStyle.texture);
  GraphicNumbers(x, o.saveStyle);
  P(" LoutGraphic")
END DefineGraphicNames;

(* SaveGraphicState(x), CoordTranslate(xdist, ydist),
   DefineGraphicNames(x) and SaveGraphicState(x), in less PostScript
   when it can. The C's shorter way pushed twice when the stack had room
   for one more, past its end (bug 53); it is taken here only when
   there is room for both, and otherwise the long way gives error 49.7. *)
PROCEDURE (b: BackEnd) SaveTranslateDefineSave*(x: Node; xdist, ydist: INTEGER);
  VAR o: N.Object;
BEGIN
  o := x(N.Object);
  IF (gsTop >= maxGs - 2) OR (o.saveStyle.font # currentfont)
    OR (o.saveStyle.colour # currentcolour)
    OR (o.saveStyle.texture # currenttexture) THEN
    b.SaveGraphicState(x);
    b.CoordTranslate(xdist, ydist);
    b.DefineGraphicNames(x);
    b.SaveGraphicState(x)
  ELSE
    Push;
    cpexists := FALSE;
    Push;
    GraphicNumbers(x, o.saveStyle);
    S(" "); I(xdist); S(" "); I(ydist); P(" LoutGr2")
  END
END SaveTranslateDefineSave;

(* @IncludeGraphic x, as the PostScript Language Reference Manual, 2nd
   ed., pp. 733-5 says, except that the EPSF is not clipped *)
PROCEDURE (b: BackEnd) PrintGraphicInclude*(x: Node; colmark, rowmark: INTEGER);
  VAR o: N.Object; y, full: N.Word; fp: LoutIO.File; cp, ok: BOOLEAN;
    fnum: INTEGER; link: Node;
BEGIN
  ASSERT((x.kind = N.incgraphic) OR (x.kind = N.sincgraphic), broken);
  o := x(N.Object);
  ASSERT(o.incgraphicOk, broken);
  link := L.Down(x); y := WordAt(link);

  SetBaseLineMarkAndFont(o.saveStyle.baselinemark, o.saveStyle.font);
  SetColourAndTexture(o.saveStyle.colour, o.saveStyle.texture);

  fnum := FindIncGRepeated(y, x.kind);
  IF fnum # 0 THEN
    (* its form *)
    b.SaveGraphicState(x);
    b.CoordTranslate(colmark - N.Back(x, N.colm), rowmark - N.Fwd(x, N.rowm));
    b.CoordScale(N.pt, N.pt);
    b.CoordTranslate(-N.Back(y, N.colm), -N.Back(y, N.rowm));
    S("Form"); I(fnum); P(" execform");
    b.RestoreGraphicState
  ELSE
    fp := F.OpenIncGraphicFile(y.text^, x.kind = N.sincgraphic,
      C.safeExecution, full, y.pos, cp);
    ASSERT(fp # NIL, broken);
    P("LoutStartEPSF");
    b.CoordTranslate(colmark - N.Back(x, N.colm), rowmark - N.Fwd(x, N.rowm));
    b.CoordScale(N.pt, N.pt);
    b.CoordTranslate(-N.Back(y, N.colm), -N.Back(y, N.rowm));
    S("%%BeginDocument: "); P(full.text^);

    (* the file, its resources to needs, some comment lines left out *)
    PrintEPSFile(fp, y.pos, FALSE);
    IF cp THEN ok := LoutLibc.Remove(louteps) END;
    Ln;
    P("%%EndDocument");
    P("LoutEPSFCleanUp")
  END;

  cpexists := FALSE;
  currentfont := noFont;
  wordcount := 0
END PrintGraphicInclude;

PROCEDURE (b: BackEnd) LinkSource*(name: Node; llx, lly, urx, ury: INTEGER);
  VAR pdf: LS.Buffer;
BEGIN
  Ln;
  S("[ /Rect ["); I(llx); S(" "); I(lly); S(" "); I(urx); S(" "); I(ury);
  S("] /Border [0 0 0] /View [ /XYZ null null null ] /Subtype /Link /Dest /");
  ConvertToPDFName(name, pdf); S(pdf.s^); P(" /ANN pdfmark");
  (* to check at the end that it has a destination *)
  L.Link(linkSources, name)
END LinkSource;

(* @Bookmark (decision 39): a named destination at the box's top left,
   for the /OUT pdfmark that Outlines writes at the end. /View's
   coordinates are taken as default user space (gs does not transform
   them, as it does /Rect), so the PostScript turns the current user
   space's into those *)
PROCEDURE (b: BackEnd) Bookmark*(level, title: Node; llx, lly, urx, ury: INTEGER);
  VAR lv, t: N.Word; it: Outline.Item;
BEGIN
  lv := level(N.Word); t := title(N.Word);
  it := Outline.Add(bookmarks, lv.text^, t.text^);
  Ln;
  S("[ /Dest /LOUT_bookmark_"); I(it.num); S(" /View [ /XYZ "); I(llx);
  S(" "); I(ury);
  P(" transform matrix defaultmatrix itransform null ] /DEST pdfmark")
END Bookmark;

(* A destination, unless one of its name is already printed *)
PROCEDURE (b: BackEnd) LinkDest*(name: Node; llx, lly, urx, ury: INTEGER);
  VAR w, prev: N.Word; pdf, at: LS.Buffer;
BEGIN
  w := name(N.Word);
  prev := Retrieve(w.text^);
  IF prev = NIL THEN
    Ln;
    ConvertToPDFName(name, pdf);
    S("[ /Dest /"); S(pdf.s^); P(" /DEST pdfmark");
    Insert(w)
  ELSE
    F.FilePos(at, prev.pos);
    LoutDiag.Begin(49, 13, "link destination %s ignored (there is already one at%s)",
      LoutDiag.warn, w.pos);
    LoutDiag.S(w.text^); LoutDiag.S(at.s^); LoutDiag.End
  END
END LinkDest;

(* The URL is printed as it is, unescaped, as the C prints it *)
PROCEDURE (b: BackEnd) LinkURL*(url: Node; llx, lly, urx, ury: INTEGER);
  VAR w: N.Word; pos: LoutDiag.Pos;
BEGIN
  IF N.IsWord(url.kind) THEN
    w := url(N.Word);
    Ln;
    S("[ /Rect ["); I(llx); S(" "); I(lly); S(" "); I(urx); S(" "); I(ury);
    S("] /Border [0 0 0] /Action << /Subtype /URI /URI ("); S(w.text^);
    P(") >> /Subtype /Link /ANN pdfmark")
  ELSE
    N.GetPos(url, pos);
    LoutDiag.Begin(49, 22, "%s ignored; left parameter not a simple word",
      LoutDiag.warn, pos);
    LoutDiag.S(K.linkUrl); LoutDiag.End
  END
END LinkURL;

(* At the end of the run: a destination for each source *)
PROCEDURE (b: BackEnd) LinkCheck*;
  VAR link: Node; y: N.Word;
BEGIN
  link := L.Down(linkSources);
  WHILE link # linkSources DO
    y := WordAt(link);
    IF Retrieve(y.text^) = NIL THEN
      LoutDiag.Begin(49, 14, "link name %s has no destination point",
        LoutDiag.warn, y.pos);
      LoutDiag.S(y.text^); LoutDiag.End
    END;
    link := L.NextDown(link)
  END
END LinkCheck;

(* The PostScript back end *)
PROCEDURE New*(): B.BackEnd;
  VAR b: BackEnd;
BEGIN
  NEW(b); B.SetFlags(b, C.postScript); RETURN b
END New;

BEGIN
  toText := FALSE;
  H.IncGRepeated := IncGRepeated;
  H.IncGraphicBBox := IncGraphicBBox
END LoutPostScript.
