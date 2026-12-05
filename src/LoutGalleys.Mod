MODULE LoutGalleys;
(* LoutGalleys: galleys, from z18.c (galley transfer: TransferInit,
   TransferBegin, TransferComponent, TransferEnd, TransferClose),
   z19.c (galley attaching: DetachGalley, SearchGalley, AttachGalley),
   z20.c (galley flushing: FlushGalley), z21.c (galley maker:
   SizeGalley), z22.c (galley service: Interpose, FlushInners,
   ExpandRecursives, Promote, KillGalley, FreeGalley, SetTarget,
   CheckComponentOrder, the headers) and z44.c (vertical hyphenation
   and enclosing: VerticalHyphenate, ConvertGalleyList, BuildEnclose).

   They are one module because they call each other in a cycle:
   FlushGalley attaches, attaching sizes, sizing expands recursive
   objects, which promotes, which flushes. The C's gotos (z19's REJECT,
   SUSPEND and ACCEPT, z20's RESUME and its component loop's ends)
   become loops with a variable saying how each pass ended.

   The C's debugging code is left out. Where it was all that a test
   governed, so is the test (z22's FlushInners). The C's asserts,
   which are compiled out of lout, halt here with code 105.

   What only a run with cross references does (z10's CrossSequence of
   a galley's index, the database of external galleys, @Optimize) goes
   through LoutHooks, set by the modules of later phases; with -s, as
   with the C, the indexes are only disposed of.

   Part of polout, a translation to Oberon-2 of Basser Lout 3.41:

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

IMPORT D := LoutDiag, LS := LoutStrings, K := LoutKeywords, N := LoutNodes,
  L := LoutList, C := LoutConstraints, M := LoutManifest, Sz := LoutSize,
  Br := LoutBreak, Hy := LoutHyph, G := LoutGaps, E := LoutEnv,
  S := LoutSymbols, OIO := LoutObjectIO, T := LoutTokens,
  Cmd := LoutCommand, P := LoutPrint, B := LoutBackEnd, H := LoutHooks,
  Text := LoutText, Db := LoutDb, Fi := LoutFiles, LoutLibc;

CONST
  broken = 105;  (* halt: one of the C's asserts *)
  maxDepth = 30;  (* MAX_DEPTH: of galleys being read *)
  max = N.maxFullLength;
  noCross = "??";  (* STR_NOCROSS: a cross reference's missing sequence *)

  (* AttachGalley's results *)
  attachKilled = 0; attachInput = 1; attachNoTarget = 2;
  attachSuspend = 3; attachNull = 4; attachAccept = 5;

TYPE
  Node = N.Node;

VAR
  (* z18 *)
  rootGalley: Node;
  targets: ARRAY maxDepth OF Node;          (* the open \Inputs *)
  constraints: ARRAY maxDepth OF N.Constraint;  (* their COLM ones *)
  itop: INTEGER;
  initialConstraint: N.Constraint;
  InitialStyle*: N.Style;
  InitialEnvironment*: Node;

  (* z22 *)
  first: BOOLEAN;                  (* no page printed yet *)
  pageLabel, prevPageLabel: Node;  (* this page's label and the last's *)
  paperHeight: INTEGER;            (* the first page's height, the paper's *)
  overflowed: BOOLEAN;             (* an object has overflowed its page *)
  deadCount: INTEGER;              (* MakeDead's statics *)
  deadStore: Node;

PROCEDURE ^ FlushGalley(hd: Node);
PROCEDURE ^ AttachGalley(hd: Node; VAR inners, suspendPt: Node): INTEGER;
PROCEDURE ^ SizeGalley(hd, env: Node; rows, joined, nonblock, trig: BOOLEAN;
  VAR style: N.Style; VAR c: N.Constraint; target: Node;
  VAR destIndex, recs, inners: Node; enclose: Node);
PROCEDURE ^ DetachGalley(hd: Node);
PROCEDURE ^ SearchGalley(start, sym: Node;
  forwards, subgalleys, closures, input: BOOLEAN): Node;
PROCEDURE ^ KillGalley(hd: Node; optimize: BOOLEAN);
PROCEDURE ^ VerticalHyphenate(y: Node): BOOLEAN;
PROCEDURE ^ ConvertGalleyList(x: Node): Node;
PROCEDURE ^ BuildEnclose*(hd: Node): Node;

(* Small things *)

PROCEDURE Max(a, b: INTEGER): INTEGER;
BEGIN IF a > b THEN RETURN a ELSE RETURN b END
END Max;

(* C's integer division, which truncates toward 0, where DIV floors *)
PROCEDURE Quot(a, b: INTEGER): INTEGER;
BEGIN
  IF b < 0 THEN a := -a; b := -b END;
  IF a < 0 THEN RETURN -((-a) DIV b) ELSE RETURN a DIV b END
END Quot;

(* a message argument, SymName(s) *)
PROCEDURE Sym(s: Node);
  VAR t: LS.String;
BEGIN t := S.SymName(s); D.S(t^)
END Sym;

(* a message argument, a file's name *)
PROCEDURE FName(f: INTEGER);
  VAR s: LS.String;
BEGIN s := Fi.FileName(f); D.S(s^)
END FName;

(* a message argument, Image(kind) *)
PROCEDURE Img(kind: INTEGER);
  VAR s: LS.String;
BEGIN s := N.Image(kind); D.S(s^)
END Img;

(* a message argument, a length as the C's sprintf "%.1fc" of
   (float) len / CM *)
PROCEDURE Cm(len: INTEGER);
  VAR b: LS.Buffer; r: REAL;
BEGIN
  LS.Clear(b); r := len; r := r / N.cm;
  LS.Fixed(b, LoutLibc.Float(r), 1); LS.Char(b, "c"); D.S(b.s^)
END Cm;


PROCEDURE Actual(x: Node): Node;
BEGIN RETURN x(N.Object).actual
END Actual;

(* whether a galley headed hd may be flushed now: not if its target is
   an external one, found only in the database (the C's &&&) *)
PROCEDURE MayFlush(hd: Node): BOOLEAN;
  VAR w: Node;
BEGIN
  w := hd(N.Object).whereto;
  RETURN (w = NIL) OR ~w(N.Symbol).usesExternTarget
END MayFlush;

(* a new HEAD for a galley of sym, its fields as most of the C's
   callers set them *)
PROCEDURE NewHead(sym: Node; pos: D.Pos): N.Head;
  VAR x: Node; h: N.Head; i: INTEGER;
BEGIN
  x := L.New(N.head); h := x(N.Head);
  h.pos := pos; h.actual := sym; h.forceGall := FALSE;
  h.encloseObj := NIL; h.limiter := NIL;
  h.optComponents := NIL; h.optConstraints := NIL; h.optCounts := NIL;
  h.gallDir := N.rowm; h.whereto := NIL; h.readyGalls := NIL;
  h.follOrPrec := N.gallFoll;
  h.mustExpand := FALSE; h.sized := FALSE; h.seenNojoin := FALSE;
  FOR i := 0 TO N.maxHCopies - 1 DO h.headers[i] := NIL END;
  h.headNext := 0;
  RETURN h
END NewHead;

(* an UNATTACHED index, for a galley not yet attached *)
PROCEDURE NewUnattached(): Node;
  VAR o: N.Object;
BEGIN
  o := L.NewObject(N.unattached);
  o.actual := NIL; o.nonBlocking := TRUE; o.blocked := FALSE;
  o.pinpoint := NIL;
  RETURN o
END NewUnattached;

(* z10's CrossSequence(x), of a galley's or cross reference's index
   x; with -s it only disposes of x, as the C's does then *)
PROCEDURE CrossSequence(x: Node);
BEGIN
  IF Cmd.allowCrossDb THEN H.CrossSequence(x)
  ELSIF L.Up(x) = x THEN L.DisposeObject(x)
  END
END CrossSequence;

(* sscanf(s, "%d", &n) = 1 *)
PROCEDURE ScanInt(s: ARRAY OF CHAR; VAR n: INTEGER): BOOLEAN;
  VAR i: LONGINT; neg: BOOLEAN; v: LONGINT;
BEGIN
  i := 0;
  WHILE (s[i] = " ") OR (s[i] = 9X) OR (s[i] = 0AX) OR (s[i] = 0BX)
     OR (s[i] = 0CX) OR (s[i] = 0DX) DO INC(i) END;
  neg := FALSE;
  IF s[i] = "-" THEN neg := TRUE; INC(i) ELSIF s[i] = "+" THEN INC(i) END;
  IF (s[i] < "0") OR (s[i] > "9") THEN RETURN FALSE END;
  v := 0;
  WHILE (s[i] >= "0") & (s[i] <= "9") DO
    v := v * 10 + (ORD(s[i]) - ORD("0"));
    IF v > MAX(INTEGER) THEN v := MAX(INTEGER) END;
    INC(i)
  END;
  IF neg THEN v := -v END;
  n := SHORT(v);
  RETURN TRUE
END ScanInt;

(* z22: galley service *)

PROCEDURE PromoteInit*;
BEGIN first := TRUE; pageLabel := NIL; prevPageLabel := NIL;
  overflowed := FALSE
END PromoteInit;

(* Interpose(z, typ, x, y): a new object of kind typ above z, as wide
   as x and as high as y *)
PROCEDURE Interpose(z: Node; typ: INTEGER; x, y: Node);
  VAR encl: N.Object;
BEGIN
  encl := L.NewObject(typ); encl.pos := y(N.Item).pos;
  L.ReplaceNode(encl, z); L.Link(encl, z);
  N.SetSize(encl, N.colm, N.Back(x, N.colm), N.Fwd(x, N.colm));
  N.SetSize(encl, N.rowm, N.Back(y, N.rowm), N.Fwd(y, N.rowm));
  encl.underline := z(N.Item).underline
END Interpose;

(* FlushInners(inners, hd): flush the galleys listed in inners, an
   ACAT of their indexes, then dispose of it; none if hd is attached
   to the root's target, where they will be printed in turn *)
PROCEDURE FlushInners(inners, hd: Node);
  VAR y, z, tmp, destIndex: Node;
BEGIN
  IF hd # NIL THEN
    ASSERT(L.Up(hd) # hd, broken);
    destIndex := L.Parent(L.Up(hd));
    IF destIndex(N.Object).actual(N.Object).actual = S.printSym THEN
      L.DisposeObject(inners); RETURN
    END
  END;
  WHILE L.Down(inners) # inners DO
    y := L.Child(L.Down(inners)); L.DeleteLink(L.Down(inners));
    CASE y.kind OF
    | N.dead, N.gallPrec:
    | N.receiving, N.unattached:
      (* upstream: "bug fix (was assert before)" *)
      IF L.Down(y) # y THEN
        z := L.Child(L.Down(y));
        IF MayFlush(z) THEN FlushGalley(z) END
      END
    | N.precedes:
      tmp := L.Child(L.Down(y));
      IF L.Up(tmp) # L.LastUp(tmp) THEN
        tmp := L.Parent(L.LastUp(tmp));
        ASSERT(tmp.kind = N.follows, broken);
        IF tmp(N.Item).blocked THEN
          tmp(N.Item).blocked := FALSE;
          z := L.Parent(L.Up(tmp));
          IF MayFlush(z) THEN FlushGalley(z) END
        END
      END
    ELSE HALT(broken)
    END
  END;
  L.Dispose(inners)
END FlushInners;

PROCEDURE ^ Promote(hd, stopLink, destIndex: Node; joinAfter: BOOLEAN);

(* ExpandRecursives(recs): expand the RECURSIVE indexes listed in
   recs, each once, if the result fits *)
PROCEDURE ExpandRecursives(recs: Node);
  VAR nonC, hc, vc: N.Constraint; targetIndex, target, z, n1, inners,
    newrecs, tmp, env, why: Node; t: N.Object; hd: N.Head;
    joined, ok: BOOLEAN;
BEGIN
  N.SetConstraint(nonC, max, max, max);
  n1 := NIL;
  ASSERT(recs # NIL, broken);
  WHILE L.Down(recs) # recs DO
    targetIndex := L.Child(L.Down(recs)); L.DeleteLink(L.Down(recs));
    ASSERT(targetIndex.kind = N.recursive, broken);
    target := Actual(targetIndex); t := target(N.Object);
    (* the C leaves fpos(hd) as New found it *)
    hd := NewHead(t.actual, D.none);
    hd.mustExpand := TRUE;
    hd.gallDir := t.actual(N.Symbol).horizGalley;
    tmp := L.CopyObject(target, t.pos, FALSE); env := E.DetachEnv(tmp);
    L.Link(hd, tmp); L.Link(targetIndex, hd);
    joined := (hd.gallDir = N.rowm) & t.threaded;
    SizeGalley(hd, env, t.externalVer, joined, FALSE, FALSE,
      t.saveStyle, nonC, NIL, n1, newrecs, inners, NIL);
    C.Constrained(target, hc, N.colm, why);
    ok := N.FitsConstraint(N.Back(hd, N.colm), N.Fwd(hd, N.colm), hc);
    IF ok & ~t.externalVer THEN
      C.Constrained(target, vc, N.rowm, why);
      z := L.Child(L.LastDown(hd));
      ok := N.FitsConstraint(N.Back(z, N.rowm), N.Fwd(z, N.rowm), vc)
    END;
    IF ~ok THEN
      L.DisposeChild(L.Up(hd));
      IF inners # NIL THEN L.DisposeObject(inners) END;
      IF newrecs # NIL THEN L.DisposeObject(newrecs) END;
      L.DeleteNode(targetIndex)
    ELSE
      C.AdjustSize(target, N.Back(hd, N.colm), N.Fwd(hd, N.colm), N.colm);
      IF ~t.externalVer THEN
        C.AdjustSize(target, N.Back(z, N.rowm), N.Fwd(z, N.rowm), N.rowm);
        Interpose(target, N.vcat, z, z)
      END;
      Promote(hd, hd, targetIndex, TRUE); L.DeleteNode(hd);
      L.DeleteNode(targetIndex);
      IF inners # NIL THEN FlushInners(inners, NIL) END;
      IF newrecs # NIL THEN L.MergeNode(recs, newrecs) END
    END
  END;
  L.Dispose(recs)
END ExpandRecursives;

(* FindSplitInGalley(hd): the SPLIT in the first definite component of
   hd, which is a threaded galley's *)
PROCEDURE FindSplitInGalley(hd: Node): Node;
  VAR link, y: Node; t: LS.String;
BEGIN
  y := NIL; link := L.Down(hd);
  WHILE (link # hd) & (y = NIL) DO
    y := L.Child(link);
    IF ~N.IsDefinite(y.kind) THEN y := NIL; link := L.NextDown(link) END
  END;
  IF link = hd THEN
    D.Error(22, 1, "FindSplit: missing galley component", D.intern, hd(N.Item).pos)
  END;
  WHILE y.kind # N.split DO
    CASE y.kind OF
    | N.vcat, N.oneRow, N.wide, N.high, N.hshift, N.vshift, N.vcontract,
      N.vlimited, N.vexpand:
      y := L.Child(L.Down(y))
    | N.beginHeader, N.setHeader:
      y := L.Child(L.LastDown(y))
    | N.closure, N.nullClos, N.endHeader, N.clearHeader, N.pageLabel,
      N.hcat, N.word, N.qword, N.acat, N.rowThr, N.colThr, N.oneCol,
      N.scale, N.kernShrink, N.hmirror, N.vmirror, N.hscale, N.vscale,
      N.hcover, N.vcover, N.hcontract, N.hlimited, N.hexpand,
      N.startHvspan, N.startHspan, N.startVspan, N.hspan, N.vspan,
      N.rotate, N.background, N.incgraphic, N.sincgraphic,
      N.plainGraphic, N.graphic, N.linkSource, N.linkDest,
      N.linkDestNull, N.linkUrl:
      (* the C's format has no %s for its argument *)
      t := N.Image(y.kind);
      D.Begin(22, 2, "FindSplitInGalley failed", D.intern, y(N.Item).pos);
      D.End
    ELSE HALT(broken)
    END
  END;
  RETURN y
END FindSplitInGalley;

PROCEDURE ClearHeaders*(hd: Node);
  VAR h: N.Head; i: INTEGER;
BEGIN
  h := hd(N.Head);
  FOR i := 0 TO N.maxHCopies - 1 DO h.headers[i] := NIL END;
  h.headNext := 0
END ClearHeaders;

PROCEDURE DisposeHeaders(hd: Node);
  VAR h: N.Head; i: INTEGER;
BEGIN
  h := hd(N.Head);
  FOR i := 0 TO N.maxHCopies - 1 DO
    IF h.headers[i] # NIL THEN
      ASSERT((h.headers[i].kind = N.acat) OR (h.headers[i].kind = N.vcat),
        broken);
      WHILE L.Down(h.headers[i]) # h.headers[i] DO
        L.DisposeChild(L.Down(h.headers[i]))
      END;
      h.headers[i] := NIL
    END
  END
END DisposeHeaders;

(* HandleHeader(hd, header): carry out header, a component of hd that
   is one of the header symbols, then delete it and the gap after it *)
PROCEDURE HandleHeader(hd, header: Node);
  VAR g: N.GapObj; gaplink, gapObj, x: Node; h: N.Head; i: INTEGER;
BEGIN
  ASSERT(N.IsHeader(header.kind), broken);
  ASSERT((L.Up(header) = L.LastUp(header)) & (L.Up(header) # header), broken);
  h := hd(N.Head);
  CASE header.kind OF
  | N.clearHeader:
    DisposeHeaders(hd)
  | N.setHeader, N.beginHeader:
    IF header.kind = N.setHeader THEN DisposeHeaders(hd) END;
    gapObj := L.Child(L.Down(header));
    FOR i := 0 TO N.maxHCopies - 1 DO
      IF h.headers[i] = NIL THEN
        IF h.gallDir = N.rowm THEN h.headers[i] := L.New(N.vcat)
        ELSE h.headers[i] := L.New(N.acat)
        END
      END;
      g := L.NewGapObj(); g.underline := N.underUndef;  (* FALSE *)
      L.Link(g, L.CopyObject(gapObj, gapObj(N.Item).pos, FALSE));
      g.gap := header(N.Object).saveStyle.lineGap;
      g.gap.mark := FALSE; g.gap.join := FALSE;
      L.MoveLink(L.NextDown(L.Down(header)), h.headers[i], N.parent);
      L.Link(h.headers[i], g)
    END
  | N.endHeader:
    FOR i := 0 TO N.maxHCopies - 1 DO
      IF h.headers[i] = NIL THEN
        D.Begin(22, 11, "no header for %s to remove", D.warn, hd(N.Item).pos);
        D.S(K.endHeader); D.End
      ELSE
        ASSERT(L.LastDown(h.headers[i]) # h.headers[i], broken);
        x := L.Child(L.LastDown(h.headers[i]));
        ASSERT(x.kind = N.gapObj, broken);
        L.DisposeChild(L.LastDown(h.headers[i]));
        ASSERT(L.LastDown(h.headers[i]) # h.headers[i], broken);
        L.DisposeChild(L.LastDown(h.headers[i]));
        IF L.Down(h.headers[i]) = h.headers[i] THEN
          L.DisposeObject(h.headers[i]); h.headers[i] := NIL
        END
      END
    END
  END;
  gaplink := L.NextDown(L.Up(header));
  ASSERT(gaplink.kind = N.link, broken);
  IF (header.kind = N.clearHeader) OR (header.kind = N.endHeader) THEN
    ASSERT((L.Down(header) # header) & (L.Down(header) = L.LastDown(header)),
      broken);
    L.DisposeChild(L.Down(header))
  END;
  L.DisposeChild(L.Up(header));
  L.DisposeChild(gaplink)
END HandleHeader;

(* the label of the page being printed: the C's label_string *)
PROCEDURE PageLabelString(VAR b: LS.Buffer);
  VAR n: INTEGER;
BEGIN
  LS.Clear(b);
  IF (pageLabel # NIL) & N.IsWord(pageLabel.kind) THEN
    LS.Append(b, pageLabel(N.Word).text^)
  ELSIF (prevPageLabel # NIL) & N.IsWord(prevPageLabel.kind)
      & ScanInt(prevPageLabel(N.Word).text^, n) THEN
    LS.Int(b, n + 1)
  ELSE LS.Char(b, "?")
  END
END PageLabelString;

(* Promote's work when hd's target is the root's, @PrintSym: print the
   components of hd before stopLink, page by page, and dispose of
   them *)
PROCEDURE PrintComponents(hd, stopLink: Node);
  VAR link, y, z, tt, why: Node; o: N.Object; c: N.Constraint;
    b: LS.Buffer; dim, bb, ff, aback, afwd, top: INTEGER;
BEGIN
  link := hd;
  WHILE L.NextDown(link) # stopLink DO
    y := L.Child(L.NextDown(link));
    IF y.kind = N.split THEN y := L.Child(L.DownDim(y, N.rowm)) END;
    CASE y.kind OF
    | N.scaleInd, N.coverInd, N.precedes:
      L.DisposeChild(L.NextDown(link))
    | N.unattached:
      ASSERT(L.Down(y) # y, broken);
      z := L.Child(L.Down(y));
      ASSERT(z.kind = N.head, broken);
      IF z(N.Item).sized THEN
        link := L.NextDown(link)
      ELSIF (z(N.Item).follOrPrec = N.gallPrec)
          OR (z(N.Item).follOrPrec = N.gallFollOrPrec) THEN
        o := y(N.Object);
        o.kind := z(N.Item).follOrPrec;
        o.pinpoint := NIL;
        tt := L.Child(L.Down(z));
        o.actual := H.CrossMake(z(N.Object).whereto, tt, o.kind);
        L.DisposeChild(L.Down(y));
        CrossSequence(o.actual);
        L.DisposeChild(L.NextDown(link))
      ELSE
        D.Begin(22, 4, "galley %s deleted (never attached)", D.warn, z(N.Item).pos);
        Sym(Actual(z)); D.End;
        KillGalley(z, FALSE)
      END
    | N.expandInd:
      o := y(N.Object).actual(N.Object);
      IF o.kind = N.hexpand THEN dim := N.colm ELSE dim := N.rowm END;
      C.Constrained(o, c, dim, why);
      IF N.Constrained(c) THEN
        bb := N.Back(o, dim); ff := N.Fwd(o, dim);
        C.EnlargeToConstraint(bb, ff, c);
        C.AdjustSize(o, bb, ff, dim)
      END;
      L.DisposeChild(L.NextDown(link))
    | N.pageLabelInd:
      IF pageLabel # NIL THEN L.DisposeObject(pageLabel); pageLabel := NIL END;
      z := L.Child(L.Down(y));
      ASSERT(z.kind = N.pageLabel, broken);
      ASSERT(L.Down(z) # z, broken);
      pageLabel := L.Child(L.Down(z));
      L.DeleteLink(L.Up(pageLabel));
      L.DisposeChild(L.NextDown(link))
    | N.crossPrec, N.crossFoll, N.crossFollOrPrec, N.crossTarg,
      N.gallPrec, N.gallFoll, N.gallFollOrPrec, N.gallTarg:
      CrossSequence(Actual(y));
      L.DisposeChild(L.NextDown(link))
    | N.beginHeader, N.endHeader, N.setHeader, N.clearHeader:
      D.Begin(22, 10, "%s symbol ignored (out of place)", D.warn, y(N.Item).pos);
      Img(y.kind); D.End;
      L.DisposeChild(L.NextDown(link))
    | N.word, N.qword, N.oneCol, N.oneRow, N.wide, N.high, N.hshift,
      N.vshift, N.hmirror, N.vmirror, N.hscale, N.vscale, N.hcover,
      N.vcover, N.hcontract, N.vcontract, N.hlimited, N.vlimited,
      N.hexpand, N.vexpand, N.startHvspan, N.startHspan, N.startVspan,
      N.hspan, N.vspan, N.rotate, N.background, N.scale, N.kernShrink,
      N.incgraphic, N.sincgraphic, N.plainGraphic, N.graphic,
      N.linkSource, N.linkDest, N.linkUrl, N.acat, N.hcat, N.rowThr,
      N.closure, N.nullClos, N.linkDestNull, N.pageLabel, N.cross,
      N.forceCross:
      IF ~N.IsIndefinite(y.kind) & (N.Size(y, N.rowm) # 0) THEN
        P.FixAndPrintObject(y, N.Back(y, N.colm), N.Back(y, N.colm),
          N.Fwd(y, N.colm), N.colm, FALSE, 0, 0, aback, afwd);
        PageLabelString(b);
        top := N.Size(y, N.rowm);
        IF first THEN
          B.current.PrintBeforeFirstPage(N.Size(hd, N.colm),
            N.Size(y, N.rowm), b.s^);
          paperHeight := N.Size(y, N.rowm);
          first := FALSE
        ELSE
          B.current.PrintBetweenPages(N.Size(hd, N.colm),
            N.Size(y, N.rowm), b.s^)
        END;
        IF prevPageLabel # NIL THEN L.DisposeObject(prevPageLabel) END;
        prevPageLabel := pageLabel; pageLabel := NIL;
        IF overflowed & (top > paperHeight) THEN
          (* a page that an object has overflowed (Overflow) is printed
             with its top at the paper's, the first page's height, which
             is the media's, so that it runs off the bottom of the paper
             rather than the top *)
          top := paperHeight
        END;
        P.FixAndPrintObject(y, N.Back(y, N.rowm), N.Back(y, N.rowm),
          N.Fwd(y, N.rowm), N.rowm, FALSE, top, 0, aback, afwd)
      END;
      L.DisposeChild(L.NextDown(link));
      H.FilterScavenge(FALSE)
    | N.gapObj:
      L.DisposeChild(L.NextDown(link))
    ELSE HALT(broken)
    END
  END
END PrintComponents;

(* Promote(hd, stopLink, destIndex, joinAfter): move the components of
   hd before stopLink to just before destIndex, which becomes
   RECEIVING; joinAfter is the join of the gap after them, if a new one
   is needed *)
PROCEDURE Promote(hd, stopLink, destIndex: Node; joinAfter: BOOLEAN);
  VAR dest, link, y, z, tmp1, tmp2, topY, last, tmp, prnt: Node;
    h: N.Head; d: N.Object; g, lg: N.GapObj; w: N.Word; yw: N.Word;
    nl: N.Object; dim, bb, ff: INTEGER; p: D.Pos;
BEGIN
  ASSERT(hd.kind = N.head, broken);
  ASSERT((stopLink.kind = N.link) OR (stopLink = hd), broken);
  ASSERT(stopLink # L.Down(hd), broken);
  h := hd(N.Head);
  destIndex.kind := N.receiving;
  dest := Actual(destIndex); d := dest(N.Object);

  IF stopLink # hd THEN
    y := L.Child(stopLink);
    ASSERT(y.kind = N.gapObj, broken);
    stopLink := L.NextDown(stopLink)
  ELSE
    g := L.NewGapObj(); y := g;
    g.pos := h.pos; g.hspace := 0; g.vspace := 1;
    N.SetGap(g.gap, FALSE, FALSE, joinAfter, N.fixedUnit, N.noMode, 0);
    L.Link(stopLink, y)
  END;

  (* the components, as words and gaps, for @Optimize *)
  IF h.optComponents # NIL THEN
    IF (L.LastDown(h.optComponents) # h.optComponents) & ~h.optGazumped THEN
      last := L.Child(L.LastDown(h.optComponents))
    ELSE last := NIL
    END;
    link := L.Down(hd);
    WHILE link # stopLink DO
      y := L.Child(link);
      IF y.kind = N.gapObj THEN
        IF last = NIL THEN
          (* the C keeps no gap before the first component *)
        ELSIF last.kind = N.gapObj THEN
          lg := last(N.GapObj);
          lg.pos := y(N.Item).pos; lg.gap := y(N.GapObj).gap;
          IF L.Down(last) # last THEN L.DisposeChild(L.Down(last)) END;
          IF L.Down(y) # y THEN
            tmp := L.Child(L.Down(y));
            tmp := L.CopyObject(tmp, D.none, TRUE);
            L.Link(last, tmp)
          END;
          lg.gap.join := TRUE
        ELSE
          h.optGazumped := FALSE;
          lg := L.NewGapObj(); last := lg;
          lg.pos := y(N.Item).pos; lg.gap := y(N.GapObj).gap;
          lg.gap.join := TRUE;
          lg.hspace := 1; lg.vspace := 0;
          L.Link(h.optComponents, last)
        END
      ELSIF N.IsWord(y.kind) THEN
        h.optGazumped := FALSE;
        yw := y(N.Word);
        w := L.MakeWord(y.kind, yw.text^, yw.pos); last := w;
        w.back[N.colm] := N.Back(y, h.gallDir);
        w.fwd[N.colm] := N.Fwd(y, h.gallDir);
        w.wordFont := yw.wordFont; w.wordColour := yw.wordColour;
        w.textMap := yw.textMap;
        w.wordUnderlineColour := yw.wordUnderlineColour;
        w.wordTexture := yw.wordTexture; w.wordOutline := yw.wordOutline;
        w.wordLanguage := yw.wordLanguage;
        w.wordBaselinemark := yw.wordBaselinemark;
        w.wordStrut := yw.wordStrut; w.wordLigatures := yw.wordLigatures;
        w.wordHyph := yw.wordHyph;
        L.Link(h.optComponents, last)
      ELSIF N.IsIndefinite(y.kind) THEN
      ELSIF N.IsDefinite(y.kind) THEN
        h.optGazumped := FALSE;
        w := L.MakeWord(N.qword, "w", y(N.Item).pos); last := w;
        w.back[N.colm] := N.Back(y, h.gallDir);
        w.fwd[N.colm] := N.Fwd(y, h.gallDir);
        L.Link(h.optComponents, last)
      END;
      link := L.NextDown(link)
    END
  END;

  (* y is the gap after the components *)
  IF h.seenNojoin & (h.gallDir = N.rowm) & d.threaded THEN
    D.Begin(22, 3, "galley %s must have a single column mark", D.fatal,
      h.pos);
    Sym(h.actual); D.End
  END;

  IF (h.gallDir = N.rowm) & ~d.externalVer & h.seenNojoin
      & y(N.GapObj).gap.join THEN
    prnt := L.Parent(L.Up(dest));  (* can't be threaded *)
    ASSERT(prnt.kind = N.vcat, broken);
    nl := L.NewObject(N.nullClos);
    N.SetSize(nl, N.colm, 0, 0); N.SetSize(nl, N.rowm, 0, 0);
    g := L.NewGapObj();
    g.hspace := 0; g.vspace := 0;
    N.SetGap(g.gap, FALSE, FALSE, FALSE, N.fixedUnit, N.edgeMode, 0);
    L.Link(L.Down(prnt), g);
    L.Link(L.Down(prnt), nl)
  END;

  IF d.actual = S.printSym THEN
    PrintComponents(hd, stopLink);
    RETURN
  END;

  IF d.externalVer & (h.gallDir = N.rowm) THEN
    IF d.threaded THEN
      tmp1 := L.Parent(L.UpDim(dest, N.colm));
      ASSERT(tmp1.kind = N.colThr, broken);
      y := FindSplitInGalley(hd);
      ASSERT(y.kind = N.split, broken);
      tmp2 := L.Child(L.DownDim(y, N.colm));
      ASSERT(tmp2.kind = N.colThr, broken);
      IF tmp1 # tmp2 THEN
        bb := Max(N.Back(tmp1, N.colm), N.Back(tmp2, N.colm));
        ff := Max(N.Fwd(tmp1, N.colm), N.Fwd(tmp2, N.colm));
        C.AdjustSize(tmp1, bb, ff, N.colm);
        C.AdjustSize(tmp2, bb, ff, N.colm);
        L.MergeNode(tmp1, tmp2)
      END
    END;
    link := L.Up(destIndex)
  ELSIF d.externalHor & (h.gallDir = N.colm) THEN
    link := L.Up(destIndex)
  ELSE
    dim := h.gallDir;
    link := hd;
    WHILE L.NextDown(link) # stopLink DO
      y := L.Child(L.NextDown(link));
      topY := y;
      IF y.kind = N.split THEN y := L.Child(L.DownDim(y, dim)) END;
      IF N.IsHeader(y.kind) THEN
        ASSERT(topY = y, broken);
        HandleHeader(hd, y)
      ELSIF N.IsIndex(y.kind) THEN
        L.MoveLink(L.NextDown(link), L.Up(destIndex), N.parent)
      ELSE link := L.NextDown(link)
      END
    END;
    ASSERT(L.Down(hd) # stopLink, broken);
    ASSERT(L.UpDim(dest, N.rowm) = L.UpDim(dest, N.colm), broken);
    link := L.Up(dest)
  END;
  L.TransferLinks(L.Down(hd), stopLink, link)
END Promote;

(* MakeDead(y): y, an index, becomes DEAD and is kept, so that the
   lists of inners that hold it stay sound; the oldest of 150 go *)
PROCEDURE MakeDead(y: Node);
BEGIN
  IF deadStore = NIL THEN deadStore := L.New(N.acat) END;
  y.kind := N.dead;
  L.MoveLink(L.Up(y), deadStore, N.parent);
  IF deadCount >= 150 THEN L.DisposeChild(L.Down(deadStore))
  ELSE INC(deadCount)
  END
END MakeDead;

(* KillGalley(hd, optimize): discard galley hd, which is unattached,
   and the galleys attached within it *)
PROCEDURE KillGalley(hd: Node; optimize: BOOLEAN);
  VAR prnt, link, y, z: Node; h: N.Head;
BEGIN
  ASSERT((hd.kind = N.head) & (L.Up(hd) # hd), broken);
  h := hd(N.Head);
  prnt := L.Parent(L.Up(hd));
  ASSERT(prnt.kind = N.unattached, broken);
  ASSERT(L.Up(prnt) # prnt, broken);
  IF h.readyGalls # NIL THEN
    L.DisposeObject(h.readyGalls); h.readyGalls := NIL
  END;
  link := hd;
  WHILE L.NextDown(link) # hd DO
    y := L.Child(L.NextDown(link));
    CASE y.kind OF
    | N.receiving:
      WHILE L.Down(y) # y DO
        z := L.Child(L.Down(y)); DetachGalley(z)
      END;
      L.DeleteNode(y)
    | N.receptive:
      ASSERT(L.Down(y) = y, broken);
      L.DeleteNode(y)
    | N.unattached:
      ASSERT(L.Down(y) # y, broken);
      z := L.Child(L.Down(y)); KillGalley(z, FALSE)
    | N.head:
      HALT(broken)
    ELSE L.DisposeChild(L.NextDown(link))
    END
  END;
  IF optimize & (h.optComponents # NIL) THEN H.CalculateOptimize(hd) END;
  MakeDead(prnt)
END KillGalley;

(* FreeGalley(hd, stopLink, inners, relocateLink, sym): free the
   receptive and receiving indexes of hd before stopLink, so that they
   no longer block it, adding the galleys they hold to inners; those
   with a target after relocateLink, other than sym, move to it *)
PROCEDURE FreeGalley(hd, stopLink: Node; VAR inners: Node;
                     relocateLink, sym: Node);
  VAR link, y, z, zlink, srch, index: Node; p: D.Pos;
BEGIN
  ASSERT((hd.kind = N.head) & hd(N.Item).sized, broken);
  ASSERT(L.Up(hd) # hd, broken);
  ASSERT((inners = NIL) OR (inners.kind = N.acat), broken);
  link := L.Down(hd);
  WHILE link # stopLink DO
    y := L.Child(link);
    IF (y.kind = N.receiving)
        & (y(N.Object).actual(N.Object).actual = S.inputSym) THEN
      D.Error(22, 5, "forcing galley after input point", D.warn,
        y(N.Object).actual(N.Item).pos)
    ELSIF y.kind = N.receiving THEN
      zlink := L.Down(y);
      WHILE zlink # y DO
        z := L.Child(zlink);
        zlink := L.NextDown(zlink);
        ASSERT(z.kind = N.head, broken);
        srch := NIL;
        IF (relocateLink # NIL) & (z(N.Object).whereto # sym) THEN
          srch := SearchGalley(relocateLink, z(N.Object).whereto, TRUE,
            FALSE, TRUE, FALSE)
        END;
        IF srch # NIL THEN
          IF z(N.Head).optComponents # NIL THEN
            H.GazumpOptimize(z, Actual(y))
          END;
          DetachGalley(z);
          index := L.Parent(L.Up(z));
          L.MoveLink(L.Up(index), L.Up(srch), N.parent)  (* just before *)
        ELSE
          FreeGalley(z, z, inners, NIL, sym);
          IF inners = NIL THEN inners := L.New(N.acat) END;
          L.Link(inners, y)
        END
      END;
      y(N.Item).nonBlocking := TRUE
    ELSIF y.kind = N.receptive THEN
      y(N.Item).nonBlocking := TRUE
    END;
    link := L.NextDown(link)
  END
END FreeGalley;

(* SetTarget(hd): whereto(hd), foll_or_prec(hd) and force_gall(hd),
   from the @Target of the galley's symbol *)
PROCEDURE SetTarget*(hd: Node);
  VAR x, y, link, cr, lpar, rpar, env, ntarget, ncrs, nenclose: Node;
    nbt, nft: M.Threads; h: N.Head; copied: BOOLEAN; s: LS.String;
BEGIN
  ASSERT(hd.kind = N.head, broken);
  h := hd(N.Head);
  x := L.Child(L.Down(hd));
  ASSERT(x.kind = N.closure, broken);
  ASSERT(x(N.Object).actual(N.Symbol).hasTarget, broken);
  cr := NIL;
  link := L.Down(x);
  WHILE (link # x) & (cr = NIL) DO
    y := L.Child(link);
    IF (y.kind = N.par) & y(N.Object).actual(N.Symbol).isTarget THEN
      ASSERT(L.Down(y) # y, broken);
      cr := L.Child(L.Down(y))
    END;
    link := L.NextDown(link)
  END;
  IF cr = NIL THEN
    link := L.Down(Actual(x));
    WHILE (link # Actual(x)) & (cr = NIL) DO
      y := L.Child(link);
      IF (y IS N.Symbol) & y(N.Symbol).isTarget THEN cr := y(N.Symbol).symBody END;
      link := L.NextDown(link)
    END
  END;
  ASSERT(cr # NIL, broken);

  copied := FALSE;
  IF ~N.IsCross(cr.kind) THEN
    nbt[N.colm] := NIL; nft[N.colm] := NIL;
    nbt[N.rowm] := NIL; nft[N.rowm] := NIL;
    ntarget := NIL; ncrs := NIL; nenclose := NIL;
    cr := L.CopyObject(cr, x(N.Item).pos, FALSE);
    copied := TRUE;
    env := E.GetEnv(x);
    cr := M.Manifest(cr, env, InitialStyle, nbt, nft, ntarget, ncrs,
      FALSE, FALSE, nenclose, TRUE)
  END;
  IF ~N.IsCross(cr.kind) THEN
    D.Begin(22, 6, "target of %s is not a cross reference", D.fatal, cr(N.Item).pos);
    Sym(Actual(x)); D.End
  END;

  lpar := L.Child(L.Down(cr));
  IF lpar.kind # N.closure THEN
    D.Begin(22, 7, "left parameter of %s is not a symbol", D.fatal,
      lpar(N.Item).pos);
    D.S(K.cross); D.End
  END;
  h.whereto := Actual(lpar);

  rpar := L.Child(L.NextDown(L.Down(cr)));
  IF ~N.IsWord(rpar.kind) THEN
    D.Begin(22, 8, "replacing %s%s? by %s%s%s", D.warn, rpar(N.Item).pos);
    Sym(Actual(lpar)); D.S(K.cross);
    Sym(Actual(lpar)); D.S(K.cross); D.S(K.following); D.End;
    h.follOrPrec := N.gallFoll
  ELSE
    s := rpar(N.Word).text;
    IF LS.Equal(s^, K.preceding) THEN h.follOrPrec := N.gallPrec
    ELSIF LS.Equal(s^, K.following) THEN h.follOrPrec := N.gallFoll
    ELSIF LS.Equal(s^, K.follOrPrec) THEN h.follOrPrec := N.gallFollOrPrec
    ELSE
      D.Begin(22, 9, "replacing %s%s%s by %s%s%s", D.warn, rpar(N.Item).pos);
      Sym(Actual(lpar)); D.S(K.cross); D.S(s^);
      Sym(Actual(lpar)); D.S(K.cross); D.S(K.following); D.End;
      h.follOrPrec := N.gallFoll
    END
  END;
  h.forceGall := h.actual(N.Symbol).forceTarget OR (cr.kind = N.forceCross);
  IF copied THEN L.DisposeObject(cr) END
END SetTarget;

(* CheckComponentOrder(preceder, follower): what the order of the two
   requires, of the galley holding follower: CLOSE, CLEAR, PROMOTE or
   BLOCK *)
PROCEDURE CheckComponentOrder(preceder, follower: Node): INTEGER;
  VAR precGalley, follGalley, z: Node; res: INTEGER;
BEGIN
  precGalley := L.Parent(L.Up(preceder));
  follGalley := L.Parent(L.Up(follower));
  IF precGalley = follGalley THEN
    res := N.close;
    z := L.Up(follower);
    WHILE (z # follGalley) & (res = N.close) DO
      IF z = L.Up(preceder) THEN res := N.clear END;
      z := L.PrevDown(z)
    END
  ELSE
    res := N.promote;
    WHILE (L.Up(precGalley) # precGalley) & (res = N.promote) DO
      z := L.Parent(L.Up(precGalley));      (* index of galley *)
      precGalley := L.Parent(L.Up(z));      (* enclosing galley *)
      IF precGalley = follGalley THEN res := N.block END
    END
  END;
  RETURN res
END CheckComponentOrder;

(* z19: galley attaching *)

(* InterposeScale(y, sf, dim): a @Scale by sf in dim above y *)
PROCEDURE InterposeScale(y: Node; sf, dim: INTEGER): Node;
  VAR res: N.Object;
BEGIN
  res := L.NewObject(N.scale); res.pos := y(N.Item).pos;
  IF dim = N.colm THEN res.constraint.bc := sf; res.constraint.fc := N.sf
  ELSE res.constraint.bc := N.sf; res.constraint.fc := sf
  END;
  N.SetSize(res, dim, Quot(N.Back(y, dim) * sf, N.sf),
    Quot(N.Fwd(y, dim) * sf, N.sf));
  N.SetSize(res, 1 - dim, N.Back(y, 1 - dim), N.Fwd(y, 1 - dim));
  L.ReplaceNode(res, y); L.Link(res, y);
  RETURN res
END InterposeScale;

(* InterposeWideOrHigh(y, dim): a @Wide or @High above y, of y's size,
   so that y can grow no more *)
PROCEDURE InterposeWideOrHigh(y: Node; dim: INTEGER): Node;
  VAR res: N.Object;
BEGIN
  IF dim = N.colm THEN res := L.NewObject(N.wide)
  ELSE res := L.NewObject(N.high)
  END;
  res.pos := y(N.Item).pos;
  N.SetSize(res, dim, N.Back(y, dim), N.Fwd(y, dim));
  N.SetSize(res, 1 - dim, N.Back(y, 1 - dim), N.Fwd(y, 1 - dim));
  N.SetConstraint(res.constraint, max, N.Size(res, dim), max);
  L.ReplaceNode(res, y); L.Link(res, y);
  RETURN res
END InterposeWideOrHigh;

(* DetachGalley(hd): detach hd from its target; it waits, unattached,
   just after it *)
PROCEDURE DetachGalley(hd: Node);
  VAR prnt, index: Node;
BEGIN
  ASSERT((hd.kind = N.head) & (L.Up(hd) # hd), broken);
  prnt := L.Parent(L.Up(hd));
  ASSERT(L.Up(prnt) # prnt, broken);
  index := NewUnattached();
  L.MoveLink(L.Up(hd), index, N.parent);
  L.Link(L.NextDown(L.Up(prnt)), index)
END DetachGalley;

(* SearchGalley(start, sym, forwards, subgalleys, closures, input): a
   target in the galley of start, after it or before it, that uses sym;
   in its sub-galleys too if subgalleys; a closure only if closures;
   the \Input only if input *)
PROCEDURE SearchGalley(start, sym: Node;
  forwards, subgalleys, closures, input: BOOLEAN): Node;
  VAR y, res, z, zlink, link, a: Node;
BEGIN
  ASSERT((start.kind = N.link) OR (start.kind = N.head), broken);
  IF forwards THEN link := L.NextDown(start) ELSE link := L.PrevDown(start) END;
  res := NIL;
  WHILE (res = NIL) & (link.kind # N.head) DO
    y := L.Child(link);
    CASE y.kind OF
    | N.unattached, N.receiving:
      IF subgalleys THEN
        zlink := L.Down(y);
        WHILE (zlink # y) & (res = NIL) DO
          z := L.Child(zlink);
          res := SearchGalley(z, sym, TRUE, TRUE, TRUE, input);
          zlink := L.NextDown(zlink)
        END
      END;
      IF (res = NIL) & input & (y.kind = N.receiving)
          & (Actual(Actual(y)) = S.inputSym) THEN
        res := y
      END
    | N.receptive:
      a := Actual(y);
      IF closures & (a.kind = N.closure) & S.SearchUses(Actual(a), sym) THEN
        res := y
      ELSIF input & (Actual(a) = S.inputSym) THEN res := y
      END
    ELSE
    END;
    IF forwards THEN link := L.NextDown(link) ELSE link := L.PrevDown(link) END
  END;
  RETURN res
END SearchGalley;

(* a message that an object is too high or too wide for its space:
   19.4 to 19.15 *)
PROCEDURE TooBig(num, dim, size, bfc: INTEGER; inserted: BOOLEAN; y: Node);
BEGIN
  IF inserted THEN
    IF dim = N.rowm THEN
      D.Begin(19, num, "%s object too high for %s space; %s inserted",
        D.warn, y(N.Item).pos)
    ELSE
      D.Begin(19, num, "%s object too wide for %s space; %s inserted",
        D.warn, y(N.Item).pos)
    END
  ELSIF dim = N.rowm THEN
    D.Begin(19, num, "%s object too high for %s space; will try elsewhere",
      D.warn, y(N.Item).pos)
  ELSE
    D.Begin(19, num, "%s object too wide for %s space; will try elsewhere",
      D.warn, y(N.Item).pos)
  END;
  Cm(size); Cm(bfc);
  IF inserted THEN D.S(K.scale) END;
  D.End
END TooBig;

(* Overflow(num, size, bfc, y): warning 19.num (16 or 17) that an object
   of height size is placed in bfc's space although it is too high,
   with the size and the space in centimetres. polout's own, the
   message being the GitHub fork's (c8caec6), which does this in plain
   text only *)
PROCEDURE Overflow(num, size, bfc: INTEGER; y: Node);
BEGIN
  overflowed := TRUE;
  D.Begin(19, num, "%s object too high for %s space; page will overflow",
    D.warn, y(N.Item).pos);
  Cm(size); Cm(bfc);
  D.End
END Overflow;

(* AttachGalley(hd, inners, suspendPt): attach hd, which may be
   unsized, to a target, searching from where it is, and promote its
   first definite component. What happened is the result, one of
   attachKilled to attachAccept; inners are galleys to be flushed (NIL
   if none), suspendPt the component it suspended at *)
PROCEDURE AttachGalley(hd: Node; VAR inners, suspendPt: Node): INTEGER;
  CONST
    undecided = -1; goNull = 0; goReject = 1; goSuspend = 2; goAccept = 3;
  VAR hdIndex, hdInners, dest, destIndex, target, targetIndex,
    tgInners, recs, link, y, env, n1, tmp, zlink, z, sym, why, junk,
    encl, index1, index2: Node;
    h: N.Head; tg: N.Head; t, ti, d: N.Object; jo: N.Object;
    c: N.Constraint; needPrecedes, wasSized, scaled, jd: BOOLEAN;
    dim, perpBack, perpFwd, sf, out: INTEGER;
BEGIN
  ASSERT(L.Up(hd) # hd, broken);
  h := hd(N.Head);
  hdIndex := L.Parent(L.Up(hd));
  ASSERT(hdIndex.kind = N.unattached, broken);
  hdInners := NIL; tgInners := NIL;
  needPrecedes := FALSE; y := NIL;
  wasSized := h.sized;
  dim := h.gallDir;
  LOOP
    (* a target: if hd is sized, only a receptive object after it in
       this galley; else an inner galley's before it, or one after it *)
    sym := h.whereto;
    IF h.sized THEN
      targetIndex := SearchGalley(L.Up(hdIndex), sym, TRUE, FALSE, TRUE, TRUE);
      IF targetIndex = NIL THEN
        link := L.Down(hd);
        LOOP
          IF link = hd THEN EXIT END;
          y := L.Child(link);
          IF y.kind = N.split THEN y := L.Child(L.DownDim(y, dim)) END;
          IF N.IsDefinite(y.kind) THEN EXIT END;
          link := L.NextDown(link)
        END;
        IF link # hd THEN
          D.Begin(19, 1, "galley %s deleted from here (no target)", D.warn,
            y(N.Item).pos);
          Sym(h.actual); D.End
        END;
        IF hdInners # NIL THEN L.DisposeObject(hdInners); hdInners := NIL END;
        IF tgInners # NIL THEN L.DisposeObject(tgInners); tgInners := NIL END;
        KillGalley(hd, FALSE);
        inners := NIL;
        RETURN attachKilled
      ELSIF Actual(Actual(targetIndex)) = S.inputSym THEN
        L.DeleteNode(hdIndex);
        L.Link(targetIndex, hd);
        inners := NIL;
        RETURN attachInput
      END
    ELSE
      IF h.follOrPrec = N.gallPrec THEN
        targetIndex := SearchGalley(L.Up(hdIndex), sym, FALSE, TRUE, TRUE,
          FALSE);
        needPrecedes := FALSE
      ELSE
        targetIndex := SearchGalley(L.Up(hdIndex), sym, FALSE, TRUE, FALSE,
          FALSE);
        needPrecedes := targetIndex # NIL;
        IF targetIndex = NIL THEN
          targetIndex := SearchGalley(L.Up(hdIndex), sym, TRUE, TRUE, TRUE,
            FALSE)
        END
      END;
      IF targetIndex = NIL THEN inners := NIL; RETURN attachNoTarget END
    END;
    ASSERT(targetIndex.kind = N.receptive, broken);
    ti := targetIndex(N.Object);
    target := ti.actual; t := target(N.Object);
    ASSERT(target.kind = N.closure, broken);

    (* tg, the target_galley: the expanded value of target *)
    D.EnterErrorBlock(FALSE);
    tg := NewHead(t.actual, t.pos);
    IF t.externalHor THEN tg.gallDir := N.colm ELSE tg.gallDir := N.rowm END;

    out := undecided;
    (* the perpendicular constraint, none in a horizontal galley *)
    IF dim = N.rowm THEN
      C.Constrained(target, c, 1 - dim, junk);
      IF ~N.Constrained(c) THEN
        D.Begin(19, 2, "receptive symbol %s has unconstrained width", D.fatal,
          t.pos);
        Sym(t.actual); D.End
      END;
      IF ~N.FitsConstraint(0, 0, c) THEN y := NIL; out := goReject END
    ELSE N.SetConstraint(c, max, max, max)  (* unused *)
    END;
    IF out = undecided THEN
      tmp := L.CopyObject(target, D.none, TRUE);
      L.Link(tg, tmp);
      env := E.DetachEnv(tmp);
      IF h.encloseObj # NIL THEN encl := L.CopyObject(h.encloseObj, D.none, TRUE)
      ELSE encl := NIL
      END;
      SizeGalley(tg, env, t.externalVer OR t.externalHor, t.threaded,
        ti.nonBlocking, ti.triggerExternals, t.saveStyle, c, h.whereto,
        destIndex, recs, tgInners, encl);
      IF recs # NIL THEN ExpandRecursives(recs) END;
      dest := Actual(destIndex); d := dest(N.Object);
      IF d.underline = N.underUndef THEN d.underline := N.underOff END;
      (* hd must fit any horizontal constraint on dest *)
      IF dim = N.rowm THEN
        C.Constrained(dest, c, 1 - dim, junk);
        ASSERT(N.Constrained(c), broken);
        IF ~N.FitsConstraint(0, 0, c) THEN y := NIL; out := goReject END
      END
    END;

    (* manifest and size hd, if not done yet *)
    IF (out = undecided) & ~h.sized THEN
      D.EnterErrorBlock(TRUE);
      n1 := NIL;
      y := L.Child(L.Down(hd));
      env := E.DetachEnv(y);
      (* threaded is only defined in the ROWM case *)
      jd := (dim = N.rowm) & d.threaded;
      SizeGalley(hd, env, TRUE, jd, ti.nonBlocking, TRUE, d.saveStyle, c, NIL,
        n1, recs, hdInners, NIL);
      IF recs # NIL THEN ExpandRecursives(recs) END;
      IF needPrecedes THEN  (* an ordering constraint *)
        index1 := L.New(N.precedes);
        index2 := L.New(N.follows);
        index2(N.Item).blocked := FALSE;
        tmp := L.MakeWord(N.word, "", D.none);
        L.Link(index1, tmp); L.Link(index2, tmp);
        L.Link(L.Up(hdIndex), index1);
        L.Link(L.Down(hd), index2)
      END;
      D.LeaveErrorBlock(TRUE)
    END;
    IF (out = undecided) & (dim = N.rowm)
        & ~N.FitsConstraint(N.Back(hd, 1 - dim), N.Fwd(hd, 1 - dim), c) THEN
      D.Begin(19, 3, "too little horizontal space for galley %s at %s", D.warn,
        h.pos);
      Sym(h.actual); Sym(d.actual); D.End;
      out := goReject
    END;

    (* the first component of hd *)
    IF out = undecided THEN
      link := L.Down(hd);
      WHILE (out = undecided) & (link # hd) DO
        y := L.Child(link);
        IF y.kind = N.split THEN y := L.Child(L.DownDim(y, dim)) END;
        CASE y.kind OF
        | N.expandInd, N.scaleInd, N.coverInd, N.gallPrec, N.gallFoll,
          N.gallFollOrPrec, N.gallTarg, N.crossPrec, N.crossFoll,
          N.crossFollOrPrec, N.crossTarg, N.pageLabelInd:
        | N.precedes, N.unattached:
          IF wasSized THEN  (* SizeGalley did not set hdInners *)
            IF hdInners = NIL THEN hdInners := L.New(N.acat) END;
            L.Link(hdInners, y)
          END
        | N.receptive, N.receiving:
          out := goSuspend
        | N.follows:
          tmp := L.Child(L.Down(y));
          IF L.Up(tmp) = L.LastUp(tmp) THEN
            link := L.PrevDown(link);
            L.DisposeChild(L.NextDown(link))
          ELSE
            tmp := L.Parent(L.Up(tmp));
            ASSERT(tmp.kind = N.precedes, broken);
            CASE CheckComponentOrder(tmp, targetIndex) OF
            | N.clear:
              L.DeleteNode(tmp);
              link := L.PrevDown(link);
              L.DisposeChild(L.NextDown(link))
            | N.promote:
            | N.block: out := goSuspend
            | N.close: out := goReject
            END
          END
        | N.gapObj:
          y(N.Item).underline := d.underline;
          IF ~y(N.GapObj).gap.join THEN h.seenNojoin := TRUE END
        | N.beginHeader, N.endHeader, N.setHeader, N.clearHeader:
          (* nothing until promoted out of here *)
          y(N.Item).underline := d.underline
        | N.closure, N.cross, N.forceCross, N.nullClos, N.pageLabel:
          y(N.Item).underline := d.underline
        | N.word, N.qword, N.oneCol, N.oneRow, N.wide, N.high, N.hshift,
          N.vshift, N.hmirror, N.vmirror, N.hscale, N.vscale, N.hcover,
          N.vcover, N.hcontract, N.vcontract, N.hlimited, N.vlimited,
          N.hexpand, N.vexpand, N.startHvspan, N.startHspan, N.startVspan,
          N.hspan, N.vspan, N.rotate, N.background, N.scale, N.kernShrink,
          N.incgraphic, N.sincgraphic, N.plainGraphic, N.graphic,
          N.linkSource, N.linkDest, N.linkDestNull, N.linkUrl, N.acat,
          N.hcat, N.vcat, N.rowThr, N.colThr:
          y(N.Item).underline := d.underline;
          IF dim = N.rowm THEN
            (* y must not be joined to a target below *)
            zlink := L.NextDown(link);
            WHILE (out = undecided) & (zlink # hd) DO
              z := L.Child(zlink);
              CASE z.kind OF
              | N.receptive:
                IF z(N.Item).nonBlocking THEN
                  zlink := L.PrevDown(zlink); L.DeleteNode(z)
                ELSE y := z; out := goSuspend
                END
              | N.receiving:
                IF z(N.Item).nonBlocking THEN
                  zlink := L.PrevDown(zlink);
                  WHILE L.Down(z) # z DO
                    (* the C has Child(tmp, Down(y)), the component, which
                       is not a galley: bug 54 *)
                    tmp := L.Child(L.Down(z));
                    IF tmp(N.Head).optComponents # NIL THEN
                      L.DisposeObject(tmp(N.Head).optComponents);
                      tmp(N.Head).optComponents := NIL
                    END;
                    DetachGalley(tmp);
                    KillGalley(tmp, FALSE)
                  END;
                  L.DeleteNode(z)
                ELSE y := z; out := goSuspend
                END
              | N.gapObj:
                IF ~z(N.GapObj).gap.join THEN zlink := L.PrevDown(hd) END
              ELSE
              END;
              IF out = undecided THEN zlink := L.NextDown(zlink) END
            END;
            (* vertical hyphenation, in vertical galleys only *)
            IF (out = undecided) & (y.kind = N.hcat) THEN
              scaled := VerticalHyphenate(y)
            END
          END;

          (* parallel space for the first component *)
          IF out = undecided THEN
            why := NIL;
            C.Constrained(dest, c, dim, why);
            IF ~N.FitsConstraint(N.Back(y, dim), N.Fwd(y, dim), c) THEN
              scaled := FALSE;
              IF h.forceGall & (N.Size(y, dim) > 0) THEN
                sf := C.ScaleToConstraint(N.Back(y, dim), N.Fwd(y, dim), c);
                IF sf > N.sf DIV 2 THEN
                  IF dim = N.rowm THEN TooBig(4, dim, N.Size(y, dim), c.bfc, TRUE, y)
                  ELSE TooBig(5, dim, N.Size(y, dim), c.bfc, TRUE, y)
                  END;
                  y := InterposeScale(y, sf, dim);
                  scaled := TRUE
                END
              END;
              IF ~scaled & h.forceGall & (N.Size(y, dim) > 0) & (dim = N.rowm) THEN
                (* too high for its target even at half its size: the C
                   rejects it, and since no target is higher, the galley
                   stops here and the rest of the document is lost, with
                   exit status 0. polout lets it overflow (PLAN.md, Lout
                   after 3.41) *)
                Overflow(16, N.Size(y, dim), c.bfc, y)
              ELSIF ~scaled THEN
                IF N.Size(y, dim) > 0 THEN
                  IF dim = N.rowm THEN TooBig(12, dim, N.Size(y, dim), c.bfc, FALSE, y)
                  ELSE TooBig(13, dim, N.Size(y, dim), c.bfc, FALSE, y)
                  END
                END;
                out := goReject
              END
            END
          END;

          (* perpendicular space for the first component *)
          IF out = undecided THEN
            IF dim = N.rowm THEN
              perpBack := N.Back(hd, 1 - dim); perpFwd := N.Fwd(hd, 1 - dim)
            ELSE
              perpBack := N.Back(y, 1 - dim); perpFwd := N.Fwd(y, 1 - dim)
            END;
            C.Constrained(dest, c, 1 - dim, junk);
            IF ~N.FitsConstraint(perpBack, perpFwd, c) THEN
              scaled := FALSE;
              IF h.forceGall & (perpBack + perpFwd > 0) THEN
                sf := C.ScaleToConstraint(perpBack, perpFwd, c);
                IF sf > N.sf DIV 2 THEN
                  IF 1 - dim = N.rowm THEN
                    TooBig(6, 1 - dim, perpBack + perpFwd, c.bfc, TRUE, y)
                  ELSE TooBig(7, 1 - dim, perpBack + perpFwd, c.bfc, TRUE, y)
                  END;
                  y := InterposeScale(y, sf, 1 - dim);
                  scaled := TRUE
                END
              END;
              IF ~scaled THEN out := goReject END
            END
          END;

          IF out = undecided THEN
            (* dest will do: adjust its size *)
            C.AdjustSize(dest, N.Back(y, dim), N.Fwd(y, dim), dim);
            C.AdjustSize(dest, perpBack, perpFwd, 1 - dim);

            (* parallel space for tg in target *)
            C.Constrained(target, c, dim, why);
            z := L.Child(L.LastDown(tg));
            ASSERT(~N.IsIndex(z.kind), broken);
            ASSERT((N.Back(z, dim) >= 0) & (N.Fwd(z, dim) >= 0), broken);
            IF ~N.FitsConstraint(N.Back(z, dim), N.Fwd(z, dim), c) THEN
              scaled := FALSE;
              IF h.forceGall & (N.Size(z, dim) > 0) & (h.limiter # why) THEN
                sf := C.ScaleToConstraint(N.Back(z, dim), N.Fwd(z, dim), c);
                IF sf > N.sf DIV 2 THEN
                  IF dim = N.rowm THEN TooBig(8, dim, N.Size(z, dim), c.bfc, TRUE, y)
                  ELSE TooBig(9, dim, N.Size(z, dim), c.bfc, TRUE, y)
                  END;
                  z := InterposeWideOrHigh(z, dim);
                  z := InterposeScale(z, sf, dim);
                  scaled := TRUE
                END
              END;
              IF ~scaled & h.forceGall & (N.Size(z, dim) > 0) & (h.limiter # why)
                  & (dim = N.rowm) THEN
                (* as for the first component above *)
                Overflow(17, N.Size(z, dim), c.bfc, y)
              ELSIF ~scaled THEN
                h.limiter := why;
                IF N.Size(z, dim) > 0 THEN
                  IF dim = N.rowm THEN TooBig(14, dim, N.Size(z, dim), c.bfc, FALSE, y)
                  ELSE TooBig(15, dim, N.Size(z, dim), c.bfc, FALSE, y)
                  END
                END;
                out := goReject
              END
            END
          END;

          IF out = undecided THEN
            h.limiter := why;
            (* perpendicular space for tg in target *)
            C.Constrained(target, c, 1 - dim, junk);
            z := L.Child(L.LastDown(tg));
            ASSERT(~N.IsIndex(z.kind), broken);
            ASSERT((N.Back(z, 1 - dim) >= 0) & (N.Fwd(z, 1 - dim) >= 0), broken);
            IF ~N.FitsConstraint(N.Back(z, 1 - dim), N.Fwd(z, 1 - dim), c) THEN
              scaled := FALSE;
              IF h.forceGall & (N.Size(z, 1 - dim) > 0) THEN
                sf := C.ScaleToConstraint(N.Back(z, 1 - dim), N.Fwd(z, 1 - dim), c);
                IF sf > N.sf DIV 2 THEN
                  IF 1 - dim = N.rowm THEN
                    TooBig(10, 1 - dim, N.Size(z, 1 - dim), c.bfc, TRUE, y)
                  ELSE TooBig(11, 1 - dim, N.Size(z, 1 - dim), c.bfc, TRUE, y)
                  END;
                  z := InterposeWideOrHigh(z, 1 - dim);
                  z := InterposeScale(z, sf, 1 - dim);
                  scaled := TRUE
                END
              END;
              IF ~scaled THEN out := goReject END
            END
          END;

          IF out = undecided THEN
            (* target will do: adjust its sizes, and accept *)
            IF t.externalHor THEN  (* none to adjust *)
            ELSIF t.externalVer THEN  (* the perpendicular one, to tg's *)
              C.AdjustSize(target, N.Back(tg, 1 - dim), N.Fwd(tg, 1 - dim),
                1 - dim)
            ELSE  (* both, to z's, the last component's *)
              z := L.Child(L.LastDown(tg));
              C.AdjustSize(target, N.Back(z, dim), N.Fwd(z, dim), dim);
              C.AdjustSize(target, N.Back(z, 1 - dim), N.Fwd(z, 1 - dim),
                1 - dim)
            END;
            out := goAccept
          END
        ELSE HALT(broken)
        END;
        IF out = undecided THEN link := L.NextDown(link) END
      END;
      IF out = undecided THEN out := goNull END
    END;

    CASE out OF
    | goNull:
      (* a null galley: promote all of it, without expanding the target *)
      IF tgInners # NIL THEN L.DisposeObject(tgInners); tgInners := NIL END;
      L.DisposeObject(tg);
      D.LeaveErrorBlock(FALSE);
      (* the null objects in it go, and the rest moves; not by Promote,
         which would do more *)
      link := L.Down(hd);
      WHILE link # hd DO
        y := L.Child(link);
        CASE y.kind OF
        | N.gapObj, N.closure, N.cross, N.forceCross, N.nullClos, N.pageLabel:
          link := L.PrevDown(link);
          L.DisposeChild(L.NextDown(link))
        ELSE
        END;
        link := L.NextDown(link)
      END;
      L.TransferLinks(L.Down(hd), hd, L.Up(targetIndex));
      (* hd waits on targetIndex *)
      L.MoveLink(L.Up(hd), targetIndex, N.parent);
      ASSERT(hdIndex.kind = N.unattached, broken);
      L.DeleteNode(hdIndex);
      inners := hdInners;
      RETURN attachNull
    | goReject:
      D.LeaveErrorBlock(TRUE);
      IF tgInners # NIL THEN L.DisposeObject(tgInners); tgInners := NIL END;
      L.DisposeObject(tg);
      IF (h.follOrPrec = N.gallPrec) & ~h.sized THEN
        (* to just before the target that failed *)
        L.MoveLink(L.Up(hdIndex), L.Up(targetIndex), N.parent)
      ELSE  (* to just after it *)
        L.MoveLinkAfter(L.Up(hdIndex), L.Up(targetIndex))
      END
    | goSuspend:
      y(N.Item).blocked := TRUE;
      D.LeaveErrorBlock(FALSE);
      IF tgInners # NIL THEN L.DisposeObject(tgInners); tgInners := NIL END;
      L.DisposeObject(tg);
      L.MoveLink(L.Up(hdIndex), L.Up(targetIndex), N.parent);
      IF wasSized THEN  (* nothing new to flush *)
        IF hdInners # NIL THEN L.DisposeObject(hdInners); hdInners := NIL END;
        inners := NIL
      ELSE inners := hdInners  (* those found in sizing it *)
      END;
      suspendPt := y;
      RETURN attachSuspend
    | goAccept:
      (* committed to the attach *)
      D.LeaveErrorBlock(TRUE);
      L.MoveLink(L.Up(hd), destIndex, N.parent);
      ASSERT(hdIndex.kind = N.unattached, broken);
      L.DeleteNode(hdIndex);
      (* the first component into dest; Interpose after every
         AdjustSize *)
      IF (dim = N.rowm) & ~d.externalVer THEN
        Interpose(dest, N.vcat, hd, y)
      ELSIF (dim = N.colm) & ~d.externalHor THEN
        Interpose(dest, N.acat, y, y);
        junk := L.Parent(L.Up(dest));
        ASSERT(junk.kind = N.acat, broken);
        jo := junk(N.Object);
        jo.saveStyle := d.saveStyle;
        jo.adjustCat := jo.saveStyle.padjust
      END;
      IF link = hd THEN Promote(hd, hd, destIndex, TRUE)
      ELSE Promote(hd, L.NextDown(link), destIndex, TRUE)
      END;
      (* tg into target *)
      IF ~(t.externalVer OR t.externalHor) THEN
        z := L.Child(L.LastDown(tg));
        Interpose(target, N.vcat, z, z)
      END;
      Promote(tg, tg, targetIndex, TRUE);
      L.DeleteNode(tg);
      ASSERT(L.Down(targetIndex) = targetIndex, broken);
      IF ti.blocked THEN destIndex(N.Item).blocked := TRUE END;
      L.DeleteNode(targetIndex);
      (* both sets of inners are to be flushed: hdInners holds those of
         the first component if hd was sized, else those of all *)
      IF tgInners = NIL THEN inners := hdInners
      ELSIF hdInners = NIL THEN inners := tgInners
      ELSE
        L.TransferLinks(L.Down(hdInners), hdInners, tgInners);
        L.DeleteNode(hdInners);
        inners := tgInners
      END;
      RETURN attachAccept
    END
  END
END AttachGalley;

(* z20: galley flushing *)

(* ParentFlush(prntFlush, destIndex, kill): flush the galley that is
   destIndex's parent, if prntFlush; delete destIndex if kill *)
PROCEDURE ParentFlush(prntFlush: BOOLEAN; destIndex: Node; kill: BOOLEAN);
  VAR prnt: Node;
BEGIN
  IF prntFlush THEN
    prnt := L.Parent(L.Up(destIndex));
    IF kill THEN L.DeleteNode(destIndex) END;
    FlushGalley(prnt)
  ELSIF kill THEN L.DeleteNode(destIndex)
  END
END ParentFlush;

(* FlushGalley(hd): flush hd, which may be the root galley, as far as
   it will go. The C's labels RESUME, REJECT, SUSPEND and EMPTY become
   the values of act, in a loop that starts again on resume *)
PROCEDURE FlushGalley(hd: Node);
  CONST
    maxFiles = 65535;  (* MAX_FILES, a large number of components *)
    goOn = -1; goResume = 0; goReject = 1; goSuspend = 2; goEmpty = 3;
  VAR dest, destIndex, inners, link, y, destEncl, precGap, precDef,
    succGap, succDef, stopLink, zlink, z, tmp, prnt, why, tgp,
    topZ, eg, val, index2, hd2, tag, seq, newsym, sym, cr, ins: Node;
    h, h2: N.Head; d, di: N.Object; e: N.ExtGalley; gp: N.GapObj;
    parC, perpC: N.Constraint; cnt: N.Uses; key: LS.Buffer;
    dim, pb, pf, f, destSide, destBack, destFwd, frameSize, stopBack,
    stopFwd, stopPerpBack, stopPerpFwd, perpBack, perpFwd, status, act,
    i, count, tfnum, tlnum: INTEGER;
    tfpos, tcont: LONGINT;
    needAdjust, prntFlush, internal, headersSeen, removeTarget,
    promotable, found, gall, junk: BOOLEAN;
    newtag, newseq: LS.String;
BEGIN
  h := hd(N.Head);
  prntFlush := FALSE;
  dim := h.gallDir;
  needAdjust := FALSE; destBack := 0; destFwd := 0; frameSize := 0;
  stopBack := 0; stopFwd := 0; stopPerpBack := 0; stopPerpFwd := 0;
  perpBack := 0; perpFwd := 0; destEncl := NIL;
  precGap := NIL; precDef := NIL;
  LOOP  (* RESUME *)
    ASSERT(hd.kind = N.head, broken);
    ASSERT(L.Up(hd) # hd, broken);

    (* the first step: hd's state, from its parent, changed if need be
       to one it can be flushed in; or return *)
    act := goOn;
    destIndex := L.Parent(L.Up(hd));
    CASE destIndex.kind OF
    | N.dead:  (* killed while this was sleeping *)
      RETURN
    | N.unattached:
      status := AttachGalley(hd, inners, y);
      destIndex := L.Parent(L.Up(hd));
      CASE status OF
      | attachKilled:
        ASSERT(inners = NIL, broken);
        RETURN
      | attachInput, attachNoTarget:
        ParentFlush(prntFlush, destIndex, FALSE);
        ASSERT(inners = NIL, broken);
        RETURN
      | attachSuspend:
        (* inners only if they need flushing: hd was unsized before *)
        IF inners # NIL THEN FlushInners(inners, NIL); act := goResume
        ELSE stopLink := NIL; act := goSuspend  (* y is AttachGalley's *)
        END
      | attachNull:
        (* hd is linked to the unexpanded target *)
        removeTarget := Actual(Actual(destIndex)) = h.whereto;
        di := destIndex(N.Object);
        IF h.forceGall THEN  (* a forcing galley: close all before it *)
          prnt := L.Parent(L.Up(destIndex));
          IF ~di.nonBlocking & removeTarget THEN
            prntFlush := TRUE; di.nonBlocking := TRUE
          END;
          FreeGalley(prnt, L.Up(destIndex), inners, L.Up(destIndex),
            h.whereto)
        ELSIF di.blocked & removeTarget THEN prntFlush := TRUE
        END;
        DetachGalley(hd);
        KillGalley(hd, TRUE);
        IF inners # NIL THEN FlushInners(inners, NIL)
        ELSE ParentFlush(prntFlush, destIndex, removeTarget)
        END;
        RETURN
      | attachAccept:
        (* if hd is a forcing galley, or its target @ForceGalley, close
           all before it *)
        di := destIndex(N.Object);
        IF h.forceGall OR (Actual(Actual(destIndex)) = S.forceGalleySym) THEN
          prnt := L.Parent(L.Up(destIndex));
          IF ~di.nonBlocking THEN prntFlush := TRUE END;  (* upstream's fix *)
          FreeGalley(prnt, L.Up(destIndex), inners, L.Up(destIndex),
            h.whereto)
        ELSE prntFlush := prntFlush OR di.blocked
        END;
        IF inners # NIL THEN FlushInners(inners, NIL) END;
        act := goResume
      END
    | N.receiving:
      IF Actual(Actual(destIndex)) = S.inputSym THEN
        ParentFlush(prntFlush, destIndex, FALSE);
        RETURN
      END
    ELSE HALT(broken)
    END;

    IF act = goOn THEN
      dest := Actual(destIndex); d := dest(N.Object);
      IF d.underline = N.underUndef THEN d.underline := N.underOff END;
      internal := (dim = N.rowm) & ~d.externalVer
        OR (dim = N.colm) & ~d.externalHor;
      headersSeen := FALSE;

      (* the second step: the components, one by one, accepted until one
         must be rejected (it does not fit) or suspended at (it is not
         complete). The invariant: those before link are accepted, if
         unbreakable gaps are ignored; stopLink is the last gap at which
         a break may be made, or NIL. Sizes are kept only if the target
         is internal, and then destEncl, once not NIL, is the object
         enclosing dest; destBack, destFwd, perpBack and perpFwd its
         sizes with the components accepted; stopBack and so on its
         sizes with those before stopLink; needAdjust TRUE when
         destEncl's sizes must be changed *)
      stopLink := NIL; destEncl := NIL; inners := NIL;
      needAdjust := FALSE;
      link := L.Down(hd);
      WHILE (act = goOn) & (link # hd) DO
        y := L.Child(link);
        IF y.kind = N.split THEN y := L.Child(L.DownDim(y, dim)) END;
        CASE y.kind OF
        | N.gapObj:
          y(N.Item).underline := d.underline;
          precGap := y;
          IF internal THEN
            (* destEncl may be NIL here, despite an assert the C left out *)
            IF (destEncl # NIL) & ~y(N.GapObj).gap.nobreak THEN
              stopLink := link;
              stopBack := destBack; stopFwd := destFwd;
              stopPerpBack := perpBack; stopPerpFwd := perpFwd
            END
          ELSE stopLink := link
          END;
          IF ~y(N.GapObj).gap.join THEN h.seenNojoin := TRUE END
        | N.scaleInd, N.coverInd, N.expandInd, N.gallPrec, N.gallFoll,
          N.gallFollOrPrec, N.gallTarg, N.crossPrec, N.crossFoll,
          N.crossFollOrPrec, N.crossTarg, N.pageLabelInd:
          y(N.Item).underline := d.underline
        | N.precedes, N.unattached:
          IF inners = NIL THEN inners := L.New(N.acat) END;
          L.Link(inners, y)
        | N.receiving, N.receptive:
          act := goSuspend
        | N.follows:
          tmp := L.Child(L.Down(y));
          IF L.Up(tmp) = L.LastUp(tmp) THEN
            link := L.PrevDown(link);
            L.DisposeChild(L.NextDown(link))
          ELSE
            tmp := L.Parent(L.Up(tmp));
            ASSERT(tmp.kind = N.precedes, broken);
            CASE CheckComponentOrder(tmp, destIndex) OF
            | N.clear:
              L.DeleteNode(tmp);
              link := L.PrevDown(link);
              L.DisposeChild(L.NextDown(link))
            | N.promote:
            | N.block: act := goSuspend
            | N.close:
              IF h.optComponents # NIL THEN
                L.DisposeObject(h.optComponents); h.optComponents := NIL
              END;
              act := goReject
            END
          END
        | N.beginHeader, N.endHeader, N.setHeader, N.clearHeader:
          (* only noted, until promoted out of here *)
          headersSeen := TRUE
        | N.nullClos, N.pageLabel, N.word, N.qword, N.oneCol, N.oneRow,
          N.wide, N.high, N.hshift, N.vshift, N.hmirror, N.vmirror,
          N.hscale, N.vscale, N.hcover, N.vcover, N.hcontract, N.vcontract,
          N.hlimited, N.vlimited, N.hexpand, N.vexpand, N.startHvspan,
          N.startHspan, N.startVspan, N.hspan, N.vspan, N.rotate,
          N.background, N.scale, N.kernShrink, N.incgraphic, N.sincgraphic,
          N.plainGraphic, N.graphic, N.linkSource, N.linkDest,
          N.linkDestNull, N.linkUrl, N.acat, N.hcat, N.vcat, N.rowThr,
          N.closure, N.cross, N.forceCross:
          y(N.Item).underline := d.underline;
          IF dim = N.rowm THEN
            (* y must not be joined to a target below *)
            zlink := L.NextDown(link);
            WHILE (act = goOn) & (zlink # hd) DO
              z := L.Child(zlink);
              CASE z.kind OF
              | N.receptive, N.receiving: y := z; act := goSuspend
              | N.gapObj:
                IF ~z(N.GapObj).gap.join THEN zlink := L.PrevDown(hd) END
              ELSE
              END;
              IF act = goOn THEN zlink := L.NextDown(zlink) END
            END;
            (* vertical hyphenation before anything else *)
            IF (act = goOn) & (y.kind = N.hcat) THEN
              junk := VerticalHyphenate(y)
            END
          END;

          (* the size constraint *)
          IF (act = goOn) & internal THEN
            IF destEncl = NIL THEN  (* not set yet *)
              ASSERT(L.UpDim(dest, 1 - dim) = L.UpDim(dest, dim), broken);
              destEncl := L.Parent(L.Up(dest));
              ASSERT((dim = N.rowm) & (destEncl.kind = N.vcat)
                OR (dim = N.colm) & (destEncl.kind = N.acat), broken);
              C.SetNeighbours(L.Up(dest), FALSE, precGap, precDef, succGap,
                succDef, destSide);
              ASSERT((precGap # NIL) OR N.IsIndefinite(y.kind), broken);
              ASSERT(succGap = NIL, broken);
              ASSERT((destSide = N.fwd) OR N.IsIndefinite(y.kind), broken);
              destBack := N.Back(destEncl, dim);
              destFwd := N.Fwd(destEncl, dim);
              perpBack := N.Back(destEncl, 1 - dim);
              perpFwd := N.Fwd(destEncl, 1 - dim);
              C.Constrained(destEncl, parC, dim, why);
              C.Constrained(destEncl, perpC, 1 - dim, why);
              IF N.Constrained(parC) THEN frameSize := parC.bfc
              ELSE frameSize := 0
              END
            END;
            IF ~N.IsIndefinite(y.kind) THEN
              (* the parallel effect of adding y to dest *)
              gp := precGap(N.GapObj);
              f := destFwd + N.Fwd(y, dim) - N.Fwd(precDef, dim)
                + G.ActualGap(N.Fwd(precDef, dim), N.Back(y, dim),
                    N.Fwd(y, dim), gp.gap, frameSize,
                    destBack + destFwd - N.Fwd(precDef, dim));
              IF (gp.gap.units = N.frameUnit) & (gp.gap.width > N.fr)
                  OR ~N.FitsConstraint(destBack, f, parC)
                  OR (h.optComponents # NIL) & (h.optCompsPermitted <= 0) THEN
                IF h.optComponents # NIL THEN
                  (* the size of the target area just filled, for hd *)
                  z := L.New(N.wide);
                  N.CopyConstraint(z(N.Object).constraint, parC);
                  L.Link(h.optConstraints, z);
                  (* the number of components allowed in the next *)
                  IF (h.optCounts # NIL) & (L.Down(h.optCounts) # h.optCounts)
                  THEN
                    z := L.Child(L.Down(h.optCounts));
                    INC(h.optCompsPermitted, z(N.Sized).compCount - 1);
                    L.DisposeChild(L.Up(z))
                  ELSE h.optCompsPermitted := maxFiles
                  END
                END;
                act := goReject
              END;

              IF act = goOn THEN
                (* the perpendicular effect *)
                IF h.seenNojoin THEN
                  pb := 0; pf := Max(perpFwd, N.Size(y, 1 - dim))
                ELSE
                  pb := Max(perpBack, N.Back(y, 1 - dim));
                  pf := Max(perpFwd, N.Fwd(y, 1 - dim))
                END;
                IF ~N.FitsConstraint(pb, pf, perpC) THEN
                  IF h.optComponents # NIL THEN
                    L.DisposeObject(h.optComponents); h.optComponents := NIL
                  END;
                  IF dim = N.rowm THEN
                    D.Error(20, 3, "component too wide for available space",
                      D.warn, y(N.Item).pos)
                  END;
                  act := goReject
                END
              END;

              IF act = goOn THEN  (* accept the definite component *)
                destFwd := f; precDef := y;
                perpBack := pb; perpFwd := pf;
                needAdjust := TRUE;
                IF h.optComponents # NIL THEN DEC(h.optCompsPermitted) END
              END
            END
            (* an indefinite component is accepted *)
          END;

          IF act = goOn THEN
            (* accepted into dest, subject to the nobreaks after it *)
            prntFlush := prntFlush OR destIndex(N.Item).blocked;
            IF inners # NIL THEN
              (* better to promote now and give the inners a chance; but
                 only if the gap after, if any, is breakable *)
              tgp := L.NextDown(link);
              IF tgp.kind = N.link THEN
                tgp := L.Child(tgp);
                ASSERT(tgp.kind = N.gapObj, broken);
                promotable := ~tgp(N.GapObj).gap.nobreak
              ELSE promotable := TRUE
              END;
              IF promotable THEN
                Promote(hd, L.NextDown(link), destIndex, TRUE);
                IF needAdjust THEN
                  C.AdjustSize(destEncl, destBack, destFwd, dim);
                  C.AdjustSize(destEncl, perpBack, perpFwd, 1 - dim)
                END;
                FlushInners(inners, hd);
                act := goResume
              END
            END
          END
        ELSE HALT(broken)
        END;
        IF act = goOn THEN link := L.NextDown(link) END
      END;
      IF act = goOn THEN act := goEmpty END
    END;

    CASE act OF
    | goResume:
    | goEmpty:
      (* all of the galley is accepted: clean up and leave *)
      IF inners # NIL THEN L.DisposeObject(inners) END;
      IF L.Down(hd) # hd THEN
        Promote(hd, hd, destIndex, TRUE);
        IF needAdjust THEN
          C.AdjustSize(destEncl, destBack, destFwd, dim);
          C.AdjustSize(destEncl, perpBack, perpFwd, 1 - dim)
        END
      END;
      IF h.optComponents # NIL THEN
        z := L.New(N.wide);
        IF destEncl # NIL THEN N.CopyConstraint(z(N.Object).constraint, parC)
        ELSE N.SetConstraint(z(N.Object).constraint, max, max, max)
        END;
        L.Link(h.optConstraints, z)
      END;
      DetachGalley(hd);
      KillGalley(hd, TRUE);
      ParentFlush(prntFlush, destIndex, TRUE);
      RETURN
    | goReject:
      (* reject the component at link, whose child is y or a SPLIT above
         it, and move to a new dest *)
      ASSERT(d.actual # S.printSym, broken);
      IF inners # NIL THEN L.DisposeObject(inners) END;
      IF stopLink # NIL THEN
        Promote(hd, stopLink, destIndex, TRUE);
        IF needAdjust THEN
          C.AdjustSize(destEncl, stopBack, stopFwd, dim);
          C.AdjustSize(destEncl, stopPerpBack, stopPerpFwd, 1 - dim)
        END
      END;
      (* the headers Promote did not handle *)
      IF internal & headersSeen THEN
        zlink := hd;
        WHILE L.NextDown(zlink) # link DO
          z := L.Child(L.NextDown(zlink));
          topZ := z;
          IF z.kind = N.split THEN z := L.Child(L.DownDim(z, dim)) END;
          IF N.IsHeader(z.kind) THEN
            ASSERT(topZ = z, broken);
            HandleHeader(hd, z)
          ELSE zlink := L.NextDown(zlink)
          END
        END
      END;
      (* a new copy of the headers, if any, into the top of the galley *)
      i := h.headNext;
      IF h.headers[i] # NIL THEN
        ASSERT(L.Down(h.headers[i]) # h.headers[i], broken);
        tmp := L.Down(hd);
        ASSERT(tmp # hd, broken);
        count := 0;
        link := L.Down(h.headers[i]);
        WHILE link # h.headers[i] DO
          y := L.Child(link);
          ASSERT((y.kind # N.colThr) & (y.kind # N.rowThr), broken);
          L.Link(tmp, y);
          INC(count);
          link := L.NextDown(link)
        END;
        ASSERT(count MOD 2 = 0, broken);
        (* not to be used again soon *)
        h.headNext := (h.headNext + 1) MOD N.maxHCopies
      END;
      DetachGalley(hd);
      ASSERT(destIndex.kind = N.receiving, broken);
      prntFlush := prntFlush OR destIndex(N.Item).blocked;
      L.DeleteNode(destIndex)
    | goSuspend:
      IF inners # NIL THEN L.DisposeObject(inners) END;
      IF stopLink # NIL THEN
        Promote(hd, stopLink, destIndex, TRUE);
        IF needAdjust THEN
          C.AdjustSize(destEncl, stopBack, stopFwd, dim);
          C.AdjustSize(destEncl, stopPerpBack, stopPerpFwd, 1 - dim)
        END
      END;
      (* external galleys may remove the blockage *)
      act := goSuspend;
      IF (y.kind = N.receptive) & (h.readyGalls # NIL) & Cmd.allowCrossDb THEN
        (* the first ready galley, from the cross reference database *)
        eg := L.Child(L.Down(h.readyGalls)); e := eg(N.ExtGalley);
        S.SwitchScope(NIL);
        val := OIO.ReadFromFile(e.egFnum, e.egFpos, e.egLnum);
        S.UnSwitchScope(NIL);
        IF val = NIL THEN
          D.Begin(20, 1, "error in database file %s", D.fatal, y(N.Item).pos);
          FName(e.egFnum); D.End
        END;
        ASSERT(val.kind = N.closure, broken);
        index2 := NewUnattached();
        h2 := NewHead(Actual(val), val(N.Item).pos);
        h2.gallDir := val(N.Object).actual(N.Symbol).horizGalley;
        h2.mustExpand := TRUE;
        L.Link(index2, h2);
        L.Link(h2, val);
        SetTarget(h2);
        h2.follOrPrec := N.gallFoll;
        IF h2.actual(N.Symbol).hasEnclose THEN h2.encloseObj := BuildEnclose(h2)
        ELSE h2.encloseObj := NIL
        END;
        ClearHeaders(h2);
        L.Link(L.Up(y), index2);
        hd2 := h2;
        (* the next ready galley, for next time; galleys whose seq
           strings are equal are merged *)
        tag := L.Child(L.Down(eg)); seq := L.Child(L.LastDown(eg));
        REPEAT
          found := Db.DbRetrieveNext(H.oldCrossDb, gall, newsym, newtag,
            newseq, e.egFnum, e.egFpos, e.egLnum, e.egCont);
          IF found THEN
            found := gall & (newsym = e.egSymbol)
              & LS.Equal(newtag^, tag(N.Word).text^)
          END;
          IF found & LS.Equal(newseq^, seq(N.Word).text^)
              & ~LS.Equal(newseq^, noCross) THEN
            S.SwitchScope(NIL);
            val := OIO.ReadFromFile(e.egFnum, e.egFpos, e.egLnum);
            S.UnSwitchScope(NIL);
            IF val = NIL THEN
              D.Begin(20, 2, "error in database file %s", D.fatal, y(N.Item).pos);
              FName(e.egFnum); D.End
            END;
            ASSERT(val.kind = N.closure, broken);
            IF ~val(N.Object).actual(N.Symbol).hasMerge THEN L.DisposeObject(val)
            ELSE  (* add val to hd2 *)
              IF hd2.kind # N.acat THEN
                tmp := hd2;
                hd2 := L.New(N.acat);
                L.MoveLink(L.Up(tmp), hd2, N.child);
                L.Link(hd2, tmp)
              END;
              L.Link(hd2, val)
            END
          END
        UNTIL ~(found & LS.Equal(newseq^, seq(N.Word).text^)
          & ~LS.Equal(newseq^, noCross));
        IF found THEN
          L.DisposeChild(L.Up(tag));
          L.DisposeChild(L.Up(seq));
          tag := L.MakeWord(N.word, newtag^, D.none);
          seq := L.MakeWord(N.word, newseq^, D.none);
          L.Link(eg, tag); L.Link(eg, seq)
        ELSE
          L.DisposeChild(L.Up(eg));
          IF L.Down(h.readyGalls) = h.readyGalls THEN
            L.Dispose(h.readyGalls); h.readyGalls := NIL
          END
        END;
        (* flush it, and resume *)
        IF hd2.kind = N.acat THEN hd2 := ConvertGalleyList(hd2) END;
        FlushGalley(hd2);
        act := goResume
      ELSIF (y.kind = N.receptive) & y(N.Item).triggerExternals
          & Cmd.allowCrossDb THEN
        sym := S.FirstExternTarget(Actual(Actual(y)), cnt);
        WHILE sym # NIL DO
          cr := H.GallTargEval(sym, y(N.Object).actual(N.Item).pos);
          ins := L.New(N.gallTarg);
          ins(N.Object).actual := cr;
          L.Link(L.Up(y), ins);
          tag := L.Child(L.LastDown(cr));
          ASSERT(N.IsWord(tag.kind), broken);
          Text.Utf8(tag(N.Word), key);
          found := Db.DbRetrieve(H.oldCrossDb, TRUE, sym, key.s^,
            newseq, tfnum, tfpos, tlnum, tcont);
          IF found THEN
            IF h.readyGalls = NIL THEN h.readyGalls := L.New(N.acat) END;
            eg := L.New(N.extGall); e := eg(N.ExtGalley);
            e.egFnum := tfnum; e.egFpos := tfpos; e.egLnum := tlnum;
            e.egSymbol := sym; e.egCont := tcont;
            tag := L.MakeWord(N.word, tag(N.Word).text^, D.none);
            L.Link(eg, tag);
            seq := L.MakeWord(N.word, newseq^, D.none);
            L.Link(eg, seq);
            L.Link(h.readyGalls, eg)
          END;
          sym := S.NextExternTarget(Actual(Actual(y)), cnt)
        END;
        y(N.Item).triggerExternals := FALSE;
        IF h.readyGalls # NIL THEN act := goResume END
      END;
      IF act = goSuspend THEN
        (* if non-blocking, the index goes, and resume *)
        IF (y.kind = N.receptive) & y(N.Item).nonBlocking THEN
          L.DeleteNode(y);
          act := goResume
        ELSIF (y.kind = N.receiving) & y(N.Item).nonBlocking THEN
          IF L.Down(y) = y THEN L.DeleteNode(y)
          ELSE
            z := L.Child(L.Down(y));
            IF z(N.Head).optComponents # NIL THEN
              H.GazumpOptimize(z, Actual(y))
            END;
            DetachGalley(z)
          END;
          act := goResume
        END
      END;
      IF act = goSuspend THEN
        (* nothing removes the blockage: suspend *)
        y(N.Item).blocked := TRUE;
        ParentFlush(prntFlush, destIndex, FALSE);
        RETURN
      END
    END
  END
END FlushGalley;

(* z21: galley sizing *)

(* a message argument, EchoLength(len) *)
PROCEDURE Len(len: INTEGER);
  VAR b: LS.Buffer;
BEGIN LS.Clear(b); G.EchoLength(b, len); D.S(b.s^)
END Len;

(* SizeGalley's {} @Scale: a scale factor for z, from its width *)
PROCEDURE ScaleExtra(hd, z: Node);
  VAR zc: N.Constraint; t, tmp, why: Node; o: N.Object; w: N.Word;
    b, f: INTEGER; r: REAL;
BEGIN
  o := z(N.Object);
  ASSERT(z.kind = N.scale, broken);
  ASSERT(o.constraint.bc = 0, broken);
  ASSERT(L.Down(z) # z, broken);
  t := L.Child(L.Down(z));
  (* not in a horizontal galley *)
  IF hd(N.Item).gallDir = N.colm THEN
    D.Begin(21, 2, "%s with unspecified scale factor in horizontal galley",
      D.fatal, o.pos);
    D.S(K.scale); D.End
  END;
  C.Constrained(z, zc, N.colm, why);
  IF N.Size(t, N.colm) # 0 THEN
    r := zc.bfc; r := LoutLibc.Float(r / N.Size(t, N.colm))
  END;
  IF ~N.Constrained(zc) THEN
    D.Error(21, 3,
      "replacing infinite scale factor (unconstrained width) by 1.0",
      D.warn, o.pos);
    o.constraint.bc := N.sf; o.constraint.fc := N.sf
  ELSIF N.Size(t, N.colm) = 0 THEN
    D.Error(21, 4,
      "replacing infinite scale factor (zero width object) by 1.0",
      D.warn, o.pos);
    o.constraint.bc := N.sf; o.constraint.fc := N.sf
  ELSIF r > 100.0 THEN
    D.Error(21, 5, "replacing very large scale factor (over 100) by 1.0",
      D.warn, o.pos);
    o.constraint.bc := N.sf; o.constraint.fc := N.sf
  ELSIF r < 0.01 THEN
    IF zc.bfc = 0 THEN
      D.Error(21, 6, "object deleted (scale factor is zero)", D.warn, o.pos)
    ELSE
      D.Error(21, 7, "object deleted (scale factor is smaller than 0.01)",
        D.warn, o.pos)
    END;
    o.constraint.bc := N.sf; o.constraint.fc := N.sf;
    w := L.MakeWord(N.word, "", t(N.Item).pos);
    N.SetSize(w, N.colm, 0, 0); N.SetSize(w, N.rowm, 0, 0);
    w.wordFont := 0; w.wordColour := 0; w.wordLanguage := 0;
    w.wordUnderlineColour := 0;
    w.wordTexture := 1;
    w.wordBaselinemark := FALSE; w.wordStrut := FALSE;
    w.wordLigatures := TRUE; w.wordOutline := FALSE; w.wordHyph := FALSE;
    tmp := w;
    L.ReplaceNode(tmp, t);
    L.DisposeObject(t);
    t := tmp
  ELSIF o.constraint.bfc = -1 THEN  (* down, not up *)
    IF N.Size(t, N.colm) > zc.bfc THEN
      o.constraint.bc := Quot(zc.bfc * N.sf, N.Size(t, N.colm));
      o.constraint.fc := o.constraint.bc
    ELSE o.constraint.bc := N.sf; o.constraint.fc := N.sf
    END
  ELSE
    o.constraint.bc := Quot(zc.bfc * N.sf, N.Size(t, N.colm));
    o.constraint.fc := o.constraint.bc
  END;
  (* the scaled size *)
  b := Quot(N.Back(t, N.colm) * o.constraint.fc, N.sf);
  f := Quot(N.Fwd(t, N.colm) * o.constraint.fc, N.sf);
  C.AdjustSize(z, b, f, N.colm);
  (* already sized vertically, inside @Rotate *)
  IF o.vertSized THEN
    b := Quot(N.Back(t, N.rowm) * o.constraint.fc, N.sf);
    f := Quot(N.Fwd(t, N.rowm) * o.constraint.fc, N.sf);
    C.AdjustSize(z, b, f, N.rowm)
  END
END ScaleExtra;

(* SizeGalley's @HCover or @VCover: a @Scale if it fits its space, else
   an @HScale or @VScale *)
PROCEDURE CoverExtra(cover: Node);
  VAR prnt, chld, why: Node; o: N.Object; c: N.Constraint;
    dirn, thrType, ok1, ok2, sf, subst, esubst, b, f: INTEGER;
    sf1, sf2, r: REAL;
BEGIN
  o := cover(N.Object);
  IF cover.kind = N.hcover THEN
    dirn := N.colm; thrType := N.colThr; ok1 := N.vcat; ok2 := N.vcat;
    subst := N.hscale; esubst := N.oneCol
  ELSE
    dirn := N.rowm; thrType := N.rowThr; ok1 := N.acat; ok2 := N.hcat;
    subst := N.vscale; esubst := N.oneRow
  END;
  prnt := L.Parent(L.UpDim(cover, dirn));
  WHILE (prnt.kind = N.split) OR (prnt.kind = thrType) DO
    prnt := L.Parent(L.UpDim(prnt, dirn))
  END;
  chld := L.Child(L.Down(cover));
  IF (prnt.kind # ok1) & (prnt.kind # ok2) THEN
    D.Begin(21, 8, "%s replaced by %s (mark not shared)", D.warn, o.pos);
    Img(cover.kind); Img(subst); D.End;
    cover.kind := subst
  ELSIF (N.Back(chld, dirn) = 0) & (N.Fwd(chld, dirn) = 0) THEN
    cover.kind := esubst  (* an empty object: a no-op *)
  ELSIF (N.Back(chld, dirn) = 0) OR (N.Fwd(chld, dirn) = 0) THEN
    D.Begin(21, 9, "%s replaced by %s (infinite scale factor)", D.warn,
      o.pos);
    Img(cover.kind); Img(subst); D.End;
    cover.kind := subst
  ELSIF N.Size(prnt, dirn) = 0 THEN
    D.Begin(21, 10, "%s replaced by %s (zero scale factor)", D.warn, o.pos);
    Img(cover.kind); Img(subst); D.End;
    cover.kind := subst
  ELSE  (* a sensible scale factor *)
    r := N.Back(prnt, dirn); sf1 := LoutLibc.Float(r / N.Back(chld, dirn));
    r := N.Fwd(prnt, dirn); sf2 := LoutLibc.Float(r / N.Fwd(chld, dirn));
    IF sf1 < sf2 THEN sf1 := sf2 END;
    sf := LoutLibc.FloatInt(sf1 * N.sf);
    b := Quot(N.Back(chld, dirn) * sf, N.sf);
    f := Quot(N.Fwd(chld, dirn) * sf, N.sf);
    C.Constrained(cover, c, dirn, why);
    IF N.FitsConstraint(b, f, c) THEN  (* a SCALE of this size *)
      cover.kind := N.scale;
      IF dirn = N.colm THEN o.constraint.bc := sf; o.constraint.fc := N.sf
      ELSE o.constraint.bc := N.sf; o.constraint.fc := sf
      END;
      C.AdjustSize(cover, b, f, dirn)
    ELSE
      D.Begin(21, 11, "%s replaced by %s (insufficient space)", D.warn,
        o.pos);
      Img(cover.kind); Img(subst); D.End;
      cover.kind := subst
    END
  END
END CoverExtra;

(* SizeGalley(hd, env, rows, joined, nonblock, trig, style, c, target,
   destIndex, recs, inners, enclose): size hd, which is unsized, in its
   environment env and style, to width constraint c; with more than
   one row only if rows, simply joined if joined. Its RECEPTIVEs are
   non-blocking if nonblock, and its indefinites may trigger external
   galleys if trig. If target is not NIL, indefinites are expanded to
   find a @Galley in it, whose index is destIndex; enclose, if not NIL,
   encloses each @Galley found. recs are the RECURSIVE indexes found,
   inners the UNATTACHED ones before the target or \Input, each NIL if
   none *)
PROCEDURE SizeGalley(hd, env: Node; rows, joined, nonblock, trig: BOOLEAN;
  VAR style: N.Style; VAR c: N.Constraint; target: Node;
  VAR destIndex, recs, inners: Node; enclose: Node);
  VAR y, link, z, crs, t, tlink, zlink, tmp, extras, tmp1, tmp2,
    holdEnv, hor, thor, clink, dlink, a: Node;
    bt, ft: M.Threads; h: N.Head; afterTarget: BOOLEAN; s: N.Symbol;
BEGIN
  ASSERT((hd.kind = N.head) & (L.Down(hd) # hd), broken);
  h := hd(N.Head);
  ASSERT(~h.sized, broken);

  (* manifest hd's child, simply joined if need be *)
  y := L.Child(L.Down(hd));
  tmp1 := target; tmp2 := enclose;
  crs := NIL;
  bt[N.colm] := NIL; ft[N.colm] := NIL; bt[N.rowm] := NIL; ft[N.rowm] := NIL;
  holdEnv := L.New(N.acat); L.Link(holdEnv, env);
  IF Cmd.allowCrossDb & (y.kind = N.closure)
      & y(N.Object).actual(N.Symbol).hasOptimize & H.FindOptimize(y, env) THEN
    H.SetOptimize(hd, style)
  END;
  IF joined THEN
    bt[N.colm] := L.New(N.thread); ft[N.colm] := L.New(N.thread);
    y := M.Manifest(y, env, style, bt, ft, tmp1, crs, TRUE, h.mustExpand,
      tmp2, FALSE);
    ASSERT((L.Down(bt[N.colm]) # bt[N.colm])
      & (L.Down(ft[N.colm]) # ft[N.colm]), broken);
    tmp1 := L.Child(L.Down(bt[N.colm])); tmp2 := L.Child(L.Down(ft[N.colm]));
    IF (L.Down(bt[N.colm]) # L.LastDown(bt[N.colm]))
        OR (L.Down(ft[N.colm]) # L.LastDown(ft[N.colm])) OR (tmp1 # tmp2) THEN
      D.Begin(21, 1, "galley %s must have just one column mark", D.fatal,
        y(N.Item).pos);
      Sym(h.actual); D.End
    END;
    L.DisposeObject(bt[N.colm]); L.DisposeObject(ft[N.colm])
  ELSE
    y := M.Manifest(y, env, style, bt, ft, tmp1, crs, TRUE, h.mustExpand,
      tmp2, FALSE)
  END;
  L.DisposeObject(holdEnv);

  (* hd's width *)
  extras := L.New(N.acat);
  y := Sz.MinSize(y, N.colm, extras);

  IF h.gallDir = N.rowm THEN  (* a vertical galley is broken *)
    N.CopyConstraint(h.constraint, c);
    y := Br.BreakObject(y, c);
    IF ~N.FitsConstraint(N.Back(y, N.colm), N.Fwd(y, N.colm), c) THEN
      D.Begin(21, 13, "%s,%s object too wide for available space", D.fatal,
        y(N.Item).pos);
      Len(N.Back(y, N.colm)); Len(N.Fwd(y, N.colm)); D.End
    END;
    N.SetSize(hd, N.colm, N.Back(y, N.colm), N.Fwd(y, N.colm));
    ASSERT(N.FitsConstraint(N.Back(hd, N.colm), N.Fwd(hd, N.colm), c),
      broken)
  ELSIF (h.optComponents # NIL) & h.optHyph & (y.kind = N.acat) THEN
    (* a horizontal optimal galley that says to hyphenate *)
    y := Hy.Hyphenate(y)
  END;

  (* hd's rows to the top level, if wanted *)
  h.seenNojoin := FALSE;
  IF rows THEN
    link := hd;
    WHILE L.NextDown(link) # hd DO
      y := L.Child(L.NextDown(link));
      CASE y.kind OF
      | N.gapObj:
        IF ~y(N.GapObj).gap.join THEN h.seenNojoin := TRUE END
      | N.vcat:
        IF h.gallDir = N.rowm THEN
          L.TransferLinks(L.Down(y), y, L.Up(y));
          L.DisposeChild(L.Up(y));
          link := L.PrevDown(link)
        END
      | N.acat:
        IF h.gallDir = N.colm THEN
          L.TransferLinks(L.Down(y), y, L.Up(y));
          L.DisposeChild(L.Up(y));
          link := L.PrevDown(link)
        END
      | N.split:
        ASSERT(L.Up(y) = L.LastUp(y), broken);
        z := L.Child(L.DownDim(y, N.rowm));
        IF N.IsIndefinite(z.kind) THEN z(N.Item).externalVer := TRUE
        ELSIF z.kind = N.vcat THEN
          hor := L.Child(L.DownDim(y, N.colm));
          ASSERT(hor.kind = N.colThr, broken);
          thor := L.Parent(L.UpDim(z, N.colm));
          ASSERT(hor = thor, broken);
          clink := L.DownDim(y, N.colm);
          dlink := L.UpDim(z, N.colm);
          tlink := L.LastDown(z);
          WHILE tlink # z DO
            t := L.Child(tlink);
            IF t.kind = N.gapObj THEN L.Link(L.NextDown(link), t)
            ELSE
              tmp := L.New(N.split);
              N.SetSize(tmp, N.colm, N.Back(hor, N.colm), N.Fwd(hor, N.colm));
              L.Link(L.NextDown(link), tmp);
              L.Link(tmp, L.NextUp(clink));
              L.Link(L.NextDown(dlink), t);
              L.Link(tmp, t)
            END;
            tlink := L.PrevDown(tlink)
          END;
          (* DisposeChild deletes dlink *)
          ASSERT(L.Up(y) = L.LastUp(y), broken);
          L.DisposeChild(L.Up(y));
          link := L.PrevDown(link)
        END
      | N.closure, N.head:
        IF h.gallDir = N.colm THEN y(N.Item).externalHor := TRUE
        ELSE y(N.Item).externalVer := TRUE
        END
      ELSE
      END;
      link := L.NextDown(link)
    END
  END;

  (* scale factors for {} @Scale; AdjustSize needs seenNojoin set *)
  link := L.Down(extras);
  WHILE link # extras DO
    y := L.Child(link);
    IF y.kind = N.scaleInd THEN ScaleExtra(hd, Actual(y)) END;
    link := L.NextDown(link)
  END;
  L.DisposeObject(extras);

  (* the rows' sizes, with indexes before them where needed *)
  recs := NIL; inners := NIL; destIndex := NIL;
  afterTarget := FALSE;
  link := L.Down(hd);
  WHILE link # hd DO
    y := L.Child(link);
    IF (y.kind # N.gapObj) & ~N.IsIndex(y.kind) THEN
      extras := L.New(N.acat);
      y := Sz.MinSize(y, N.rowm, extras);
      (* the indexes, in front of y *)
      zlink := L.Down(extras);
      WHILE zlink # extras DO
        z := L.Child(zlink);
        z(N.Item).blocked := FALSE;
        CASE z.kind OF
        | N.receptive:
          a := Actual(Actual(z)); s := a(N.Symbol);
          z(N.Item).triggerExternals := s.usesExternTarget & trig;
          z(N.Item).nonBlocking := nonblock;
          IF (a = S.galleySym) OR (a = S.forceGalleySym) THEN destIndex := z END;
          IF (a = S.galleySym) OR (a = S.forceGalleySym) OR (a = S.inputSym)
          THEN afterTarget := TRUE
          END
        | N.recursive:
          IF recs = NIL THEN recs := L.New(N.acat) END;
          L.Link(recs, z)
        | N.unattached:
          IF ~afterTarget THEN  (* upstream: "new semantics" *)
            IF inners = NIL THEN inners := L.New(N.acat) END;
            L.Link(inners, z)
          END
        | N.scaleInd, N.expandInd, N.gallPrec, N.gallFoll, N.gallFollOrPrec,
          N.gallTarg, N.crossPrec, N.crossFoll, N.crossFollOrPrec,
          N.crossTarg, N.pageLabelInd:
        | N.coverInd:
          CoverExtra(Actual(z))
        ELSE HALT(broken)
        END;
        zlink := L.NextDown(zlink)
      END;
      L.TransferLinks(L.Down(extras), extras, link);
      ASSERT((L.Down(extras) = extras) & (L.Up(extras) = extras), broken);
      L.Dispose(extras)
    END;
    link := L.NextDown(link)
  END;

  (* the cross references go in first *)
  IF crs # NIL THEN
    L.TransferLinks(L.Down(crs), crs, L.Down(hd));
    L.DisposeObject(crs)
  END;

  (* the target's @Galley, if one was wanted *)
  IF (target # NIL) & (destIndex = NIL) THEN
    D.Begin(21, 12, "unexpected absence of %s from the body of %s", D.fatal,
      h.pos);
    Sym(target); Sym(h.actual); D.End
  END;
  h.sized := TRUE
END SizeGalley;

(* z44: vertical hyphenation, @Merge trees and @Enclose *)

(* FirstDefiniteCompressed and NextDefiniteWithGapCompressed: L's
   FirstDefinite and NextDefiniteWithGap for a VCAT x, flattening any
   VCAT found in x as they go *)
PROCEDURE FirstDefiniteCompressed(x: Node; VAR link, y: Node);
  VAR jn: BOOLEAN;
BEGIN
  L.FirstDefinite(x, link, y, jn);
  WHILE (link # x) & (y.kind = N.vcat) DO
    L.TransferLinks(L.Down(y), y, link);
    L.DisposeChild(link);
    L.FirstDefinite(x, link, y, jn)
  END;
  ASSERT((link = x) OR N.IsDefinite(y.kind), broken)
END FirstDefiniteCompressed;

PROCEDURE NextDefiniteWithGapCompressed(x: Node; VAR link, y, g: Node);
  VAR startLink, ylink, yg, z: Node; jn: BOOLEAN;
BEGIN
  startLink := L.PrevDown(link);
  L.NextDefiniteWithGap(x, link, y, g, jn);
  WHILE (link # x) & (y.kind = N.vcat) DO
    L.FirstDefinite(y, ylink, z, jn);
    IF (ylink # y) & (L.PrevDown(ylink) # y) THEN
      (* the gap before y's first component takes the place of g,
         which goes before that component *)
      yg := L.Child(L.PrevDown(ylink));
      ASSERT((yg.kind = N.gapObj) & (yg(N.GapObj).gap.mode # N.noMode),
        broken);
      L.MoveLink(L.PrevDown(ylink), L.Up(g), N.parent);
      L.MoveLink(L.Up(g), ylink, N.parent)
    END;
    L.TransferLinks(L.Down(y), y, link);
    L.DisposeChild(link);
    link := L.NextDown(startLink);
    L.NextDefiniteWithGap(x, link, y, g, jn)
  END;
  ASSERT((link = x) OR N.IsDefinite(y.kind), broken);
  ASSERT((link = x) OR (g(N.GapObj).gap.mode # N.noMode), broken)
END NextDefiniteWithGapCompressed;

(* FindTarget(index): what index points at, or NIL *)
PROCEDURE FindTarget(index: Node): Node;
  VAR res: Node;
BEGIN
  res := NIL;
  CASE index.kind OF
  | N.dead:
  | N.unattached, N.gallPrec, N.gallFoll, N.gallFollOrPrec:
    res := index(N.Object).pinpoint
  | N.receptive, N.receiving, N.recursive, N.scaleInd, N.coverInd,
    N.expandInd:
    res := Actual(index)
  | N.precedes, N.follows, N.crossTarg, N.crossPrec, N.crossFoll,
    N.crossFollOrPrec, N.pageLabelInd, N.gallTarg:
    (* "somewhat doubtful", the C says *)
  ELSE HALT(broken)
  END;
  RETURN res
END FindTarget;

(* WhichComponent(target): the component of the enclosing galley that
   holds target, or NIL *)
PROCEDURE WhichComponent(target: Node): Node;
  VAR prnt: Node;
BEGIN
  WHILE L.Up(target) # target DO
    prnt := L.Parent(L.Up(target));
    IF prnt.kind = N.head THEN RETURN target END;
    target := prnt
  END;
  RETURN NIL
END WhichComponent;

PROCEDURE SetFwd(x: Node; dim, f: INTEGER);
BEGIN N.SetSize(x, dim, N.Back(x, dim), f)
END SetFwd;

(* EncloseInHcat(nxt, y, replace): nxt, enclosed in an HCAT like HCAT
   y, in the column of y's component replace; the others are empty
   objects of their widths. The link to nxt now links the new HCAT. *)
PROCEDURE EncloseInHcat(nxt, y, replace: Node): Node;
  VAR newY, rowThread, newS1, newS2, newSh, s1, s2, sh, link: Node;
    hc: N.Object; ng: N.GapObj; tmp: N.Word; o: N.Object;
BEGIN
  ASSERT(L.Up(nxt) # nxt, broken);
  hc := L.NewObject(N.hcat); newY := hc;
  hc.adjustCat := FALSE;
  L.MoveLink(L.Up(nxt), newY, N.child);
  ASSERT(L.Up(nxt) = nxt, broken);
  hc.pos := y(N.Item).pos;
  N.SetSize(newY, N.colm, N.Back(y, N.colm), N.Fwd(y, N.colm));
  N.SetSize(newY, N.rowm, N.Back(nxt, N.rowm), N.Fwd(nxt, N.rowm));
  rowThread := L.New(N.rowThr);
  N.SetSize(rowThread, N.rowm, N.Back(newY, N.rowm), N.Fwd(newY, N.rowm));
  rowThread(N.Item).thrState := N.sized;
  link := L.Down(y);
  WHILE link # y DO
    s1 := L.Child(link);
    IF s1.kind = N.gapObj THEN
      ng := L.NewGapObj();
      ng.pos := s1(N.Item).pos;
      ng.gap := s1(N.GapObj).gap;
      ng.hspace := s1(N.Item).hspace;
      ng.vspace := s1(N.Item).vspace;
      L.Link(newY, ng)
    ELSE
      IF (s1.kind = N.wide) OR (s1.kind = N.oneCol) THEN
        s2 := L.Child(L.Down(s1))
      ELSE s2 := s1
      END;
      ASSERT(s2.kind = N.split, broken);
      sh := L.Child(L.DownDim(s2, N.colm));
      newS2 := L.New(N.split);
      newS2(N.Item).pos := s2(N.Item).pos;
      IF s2 # s1 THEN
        newS1 := L.New(s1.kind);
        N.SetSize(newS1, N.colm, N.Back(s1, N.colm), N.Fwd(s1, N.colm));
        (* the thread's COLM sizes, as in the C, which never sets them *)
        N.SetSize(newS1, N.rowm, N.Back(rowThread, N.colm),
          N.Fwd(rowThread, N.colm));
        L.Link(newY, newS1);
        L.Link(newS1, newS2)
      ELSE L.Link(newY, newS2)
      END;
      IF sh = replace THEN
        (* sh is replaced by nxt in the copy *)
        newSh := nxt;
        N.SetSize(newSh, N.colm, N.Back(s2, N.colm), N.Fwd(s2, N.colm))
      ELSE
        (* sh is replaced by an empty object of its width *)
        o := L.NewObject(N.wide); newSh := o;
        o.pos := sh(N.Item).pos;
        N.SetConstraint(o.constraint, N.Back(sh, N.colm),
          N.Size(sh, N.colm), N.Fwd(sh, N.colm));
        N.SetSize(newSh, N.colm, N.Back(sh, N.colm), N.Fwd(sh, N.colm));
        N.SetSize(newSh, N.rowm, 0, 0);
        tmp := L.MakeWord(N.word, "", sh(N.Item).pos);
        N.SetSize(tmp, N.colm, 0, 0); N.SetSize(tmp, N.rowm, 0, 0);
        tmp.underline := N.underOff;
        L.Link(newSh, tmp)
      END;
      L.Link(newS2, newSh);
      N.SetSize(newS2, N.colm, N.Back(newSh, N.colm), N.Fwd(newSh, N.colm));
      L.Link(newS2, rowThread);
      N.SetSize(newS2, N.rowm, N.Back(rowThread, N.rowm),
        N.Fwd(rowThread, N.rowm));
      L.Link(rowThread, newSh)
    END;
    link := L.NextDown(link)
  END;
  RETURN newY
END EncloseInHcat;

(* VerticalHyphenate(y): tries to break galley component y, an HCAT,
   into several, one for each component of its one VCAT; whether it
   did *)
PROCEDURE VerticalHyphenate(y: Node): BOOLEAN;
  VAR largeComp, index, z, link, g, largeCompSplit, rowThread, s1, s2,
    sh, sv, shp, prev, nxt: Node;
    rumpFwd: INTEGER;
BEGIN
  largeCompSplit := NIL; prev := NIL; nxt := NIL;
  rowThread := NIL; largeComp := NIL; rumpFwd := 0;
  ASSERT(y.kind = N.hcat, broken);

  (* largeComp, the one VCAT component, or else FALSE *)
  link := L.Down(y);
  WHILE link # y DO
    s1 := L.Child(link);
    IF s1.kind = N.gapObj THEN
      IF ~s1(N.GapObj).gap.join THEN RETURN FALSE END
    ELSE
      (* s2 must be a SPLIT whose children look right *)
      IF (s1.kind = N.wide) OR (s1.kind = N.oneCol) THEN
        s2 := L.Child(L.Down(s1))
      ELSE s2 := s1
      END;
      IF s2.kind # N.split THEN RETURN FALSE END;
      sh := L.Child(L.DownDim(s2, N.colm));
      sv := L.Child(L.DownDim(s2, N.rowm));
      IF sv.kind # N.rowThr THEN RETURN FALSE END;
      IF rowThread = NIL THEN rowThread := sv END;
      IF sv # rowThread THEN RETURN FALSE END;
      shp := L.Parent(L.UpDim(sh, N.rowm));
      IF shp # rowThread THEN RETURN FALSE END;
      (* sh is one of the HCAT's components *)
      IF sh.kind # N.vcat THEN rumpFwd := Max(rumpFwd, N.Fwd(sh, N.rowm))
      ELSIF largeComp # NIL THEN RETURN FALSE
      ELSE largeComp := sh; largeCompSplit := s2
      END
    END;
    link := L.NextDown(link)
  END;
  IF largeComp = NIL THEN RETURN FALSE END;

  (* largeComp must have at least two components *)
  FirstDefiniteCompressed(largeComp, link, prev);
  IF link = largeComp THEN RETURN FALSE END;
  NextDefiniteWithGapCompressed(largeComp, link, nxt, g);
  IF link = largeComp THEN RETURN FALSE END;

  (* the first gap must not change when the components are moved *)
  rumpFwd := Max(rumpFwd, N.Fwd(prev, N.rowm));
  IF G.MinGap(rumpFwd, N.Back(nxt, N.rowm), N.Fwd(nxt, N.rowm),
      g(N.GapObj).gap)
    # G.MinGap(N.Fwd(prev, N.rowm), N.Back(nxt, N.rowm),
      N.Fwd(nxt, N.rowm), g(N.GapObj).gap) THEN
    RETURN FALSE
  END;

  (* largeComp must have no joins *)
  link := L.Down(largeComp);
  WHILE link # largeComp DO
    z := L.Child(link);
    IF (z.kind = N.gapObj) & (z(N.GapObj).gap.mode # N.noMode)
      & z(N.GapObj).gap.join THEN
      RETURN FALSE
    END;
    link := L.NextDown(link)
  END;

  (* each definite component after the first goes into an HCAT *)
  link := L.NextDown(L.Up(prev));
  WHILE link # largeComp DO
    nxt := L.Child(link);
    IF (nxt.kind # N.gapObj) & N.IsDefinite(nxt.kind) THEN
      nxt := EncloseInHcat(nxt, y, largeComp)
    END;
    link := L.NextDown(link)
  END;

  (* and they all go to the top level, after y *)
  L.TransferLinks(L.Up(g), largeComp, L.NextDown(L.Up(y)));

  (* y is now smaller *)
  SetFwd(y, N.rowm, N.Fwd(prev, N.rowm));
  SetFwd(rowThread, N.rowm, N.Fwd(prev, N.rowm));
  SetFwd(largeComp, N.rowm, N.Fwd(prev, N.rowm));
  SetFwd(largeCompSplit, N.rowm, N.Fwd(prev, N.rowm));

  (* link is the first thing before y that is not an index *)
  link := L.PrevDown(L.Up(y));
  LOOP
    IF link.kind # N.link THEN EXIT END;
    index := L.Child(link);
    IF ~N.IsIndex(index.kind) THEN EXIT END;
    link := L.PrevDown(link)
  END;

  (* each index goes to the component its target is now in *)
  WHILE L.NextDown(link) # L.Up(y) DO
    index := L.Child(L.NextDown(link));
    ASSERT(N.IsIndex(index.kind), broken);
    z := FindTarget(index);
    IF z # NIL THEN z := WhichComponent(z) END;
    IF (z # NIL) & (z # y) THEN
      L.MoveLink(L.NextDown(link), L.Up(z), N.parent)
    ELSE link := L.NextDown(link)
    END
  END;
  RETURN TRUE
END VerticalHyphenate;

(* BuildMergeTree(n, x, lenv, lact): a balanced tree of n-1 @Merge
   symbols whose parameters are x's first n children; lenv is the
   environment of the root @Merge, and lact the symbol it is in *)
PROCEDURE BuildMergeTree(n: INTEGER; x: Node; VAR lenv, lact: Node): Node;
  VAR res, link, y, l, r, env, act: Node; merge, leftPar, rightPar: N.Object;
BEGIN
  y := NIL;
  IF n = 1 THEN
    res := L.New(N.envObj);
    y := L.Child(L.Down(x));
    L.MoveLink(L.Down(x), res, N.parent);
    ASSERT((y.kind = N.closure) & y(N.Object).actual(N.Symbol).hasMerge, broken);
    lact := Actual(y);
    lenv := E.DetachEnv(y);
    E.AttachEnv(lenv, res)
  ELSE
    l := BuildMergeTree(n DIV 2, x, lenv, lact);
    r := BuildMergeTree(n - n DIV 2, x, env, act);

    (* merge, a new @Merge closure *)
    link := L.Down(act);
    WHILE link # act DO
      y := L.Child(link);
      IF (y IS N.Symbol) & y(N.Symbol).isMerge THEN link := act
      ELSE link := L.NextDown(link)
      END
    END;
    ASSERT((y # NIL) & (y # act) & y(N.Symbol).isMerge, broken);
    merge := L.NewObject(N.closure);
    merge.actual := y;

    leftPar := L.NewObject(N.par);
    leftPar.actual := S.ChildSym(y, N.lpar);
    L.Link(merge, leftPar);
    L.Link(leftPar, l);

    rightPar := L.NewObject(N.par);
    rightPar.actual := S.ChildSym(y, N.rpar);
    L.Link(merge, rightPar);
    L.Link(rightPar, r);

    res := L.New(N.envObj);
    L.Link(res, merge);
    L.Link(res, env)
  END;
  RETURN res
END BuildMergeTree;

(* ConvertGalleyList(x): the galleys x, made into one galley holding a
   balanced tree of @Merge symbols *)
PROCEDURE ConvertGalleyList(x: Node): Node;
  VAR res, y, link, junk1, junk2, obj: Node; n: INTEGER;
BEGIN
  res := L.Child(L.Down(x));
  y := L.Child(L.Down(res));
  L.MoveLink(L.Down(x), y, N.child);
  L.DeleteLink(L.Down(res));
  L.MoveLink(L.Up(x), res, N.child);
  n := 0; link := L.Down(x);
  WHILE link # x DO INC(n); link := L.NextDown(link) END;
  y := BuildMergeTree(n, x, junk1, junk2);
  ASSERT((L.Down(x) = x) & (L.Up(x) = x), broken);
  L.Dispose(x);
  obj := L.Child(L.Down(y));
  L.MoveLink(L.Down(y), res, N.parent);
  L.MoveLink(L.LastDown(y), obj, N.parent);
  ASSERT((L.Down(y) = y) & (L.Up(y) = y), broken);
  L.Dispose(y);
  RETURN res
END ConvertGalleyList;

(* BuildEnclose(hd): the @Enclose object for galley hd: an ENV_OBJ of
   a closure of @Enclose, its parameter a dummy, and the environment *)
PROCEDURE BuildEnclose*(hd: Node): Node;
  VAR sym, parsym, x, y, link, val, env, res: Node; c, par: N.Object;
    act: Node;
BEGIN
  sym := NIL; act := Actual(hd);
  link := L.Down(act);
  WHILE link # act DO
    sym := L.Child(link);
    IF (sym IS N.Symbol) & sym(N.Symbol).isEnclose THEN link := act
    ELSE link := L.NextDown(link)
    END
  END;
  ASSERT((sym # NIL) & sym(N.Symbol).isEnclose, broken);
  parsym := NIL;
  link := L.Down(sym);
  WHILE link # sym DO
    y := L.Child(link);
    CASE y.kind OF
    | N.lpar, N.npar:
      D.Begin(44, 1, "%s may not have a left or named parameter", D.fatal,
        y(N.Item).pos);
      D.S(K.enclose); D.End
    | N.rpar:
      IF sym(N.Symbol).hasBody THEN
        D.Begin(44, 2, "%s may not have a body parameter", D.fatal, y(N.Item).pos);
        D.S(K.enclose); D.End
      END;
      parsym := y
    ELSE
    END;
    link := L.NextDown(link)
  END;
  IF parsym = NIL THEN
    D.Begin(44, 3, "%s must have a right parameter", D.fatal, sym(N.Item).pos);
    D.S(K.enclose); D.End
  END;

  (* x, a new @Enclose closure with a dummy right parameter *)
  c := L.NewObject(N.closure); x := c;
  c.pos := hd(N.Item).pos; c.actual := sym;
  par := L.NewObject(N.par);
  par.pos := hd(N.Item).pos; par.actual := parsym;
  L.Link(x, par);
  val := L.MakeWord(N.word, "???", hd(N.Item).pos);
  L.Link(par, val);

  (* env, the environment for sym; strictly, the C says, y should not
     be in it if sym is a parameter *)
  y := L.Child(L.Down(hd));
  ASSERT(y.kind = N.closure, broken);
  y := L.CopyObject(y, hd(N.Item).pos, FALSE);
  env := E.SetEnv(y, NIL);

  res := L.New(N.envObj);
  L.Link(res, x);
  L.Link(res, env);
  RETURN res
END BuildEnclose;

(* z18: galley transfer, from the parser to the galleys *)

(* TransferInit(initEnv): the root galley, its \Input, and the
   initial style and environment *)
PROCEDURE TransferInit(initEnv: Node);
  VAR dest, x, y, recs, inners, nothing, why: Node;
    upHd: N.Head; destIndex, d: N.Object;
BEGIN
  N.SetConstraint(initialConstraint, max - 1, max - 1, max - 1);

  InitialEnvironment := initEnv;
  N.SetGap(InitialStyle.lineGap, FALSE, FALSE, FALSE, N.fixedUnit,
    N.markMode, 18 * N.pt);
  InitialStyle.vadjust := FALSE;
  InitialStyle.hadjust := FALSE;
  InitialStyle.padjust := FALSE;
  InitialStyle.spaceStyle := N.spaceLout;
  N.SetGap(InitialStyle.spaceGap, FALSE, FALSE, TRUE, N.fixedUnit,
    N.edgeMode, 1 * N.em);
  InitialStyle.hyphStyle := N.hyphUndef;
  InitialStyle.fillStyle := N.fillUndef;
  InitialStyle.displayStyle := N.displayUndef;
  InitialStyle.smallCaps := N.smallCapsOff;
  InitialStyle.font := 0;             (* undefined *)
  InitialStyle.colour := 0;           (* undefined *)
  InitialStyle.underlineColour := 0;  (* undefined *)
  InitialStyle.texture := 1;          (* "null" *)
  InitialStyle.blanklinescale := N.sf;  (* 1.0 *)
  InitialStyle.outline := FALSE;
  InitialStyle.language := 0;         (* undefined *)
  InitialStyle.yunit := 0;
  InitialStyle.zunit := 0;
  InitialStyle.outdentLen := 0;
  (* the C's 0.7 * FR, 2867.2, truncated *)
  InitialStyle.smallcapsLen := 7 * N.fr DIV 10;
  InitialStyle.nobreakfirst := FALSE;
  InitialStyle.nobreaklast := FALSE;
  InitialStyle.marginkerning := FALSE;
  InitialStyle.baselinemark := FALSE;
  InitialStyle.strut := FALSE;
  InitialStyle.ligatures := TRUE;
  InitialStyle.context.key := NIL; InitialStyle.context.value := NIL;
  InitialStyle.context.env := NIL; InitialStyle.context.style := NIL;

  (* the root galley's destination *)
  upHd := NewHead(NIL, D.none);
  ClearHeaders(upHd);
  destIndex := L.NewObject(N.receiving);
  d := L.NewObject(N.closure); dest := d; d.actual := S.printSym;
  destIndex.actual := dest;
  d.externalVer := TRUE; d.externalHor := FALSE; d.threaded := FALSE;
  destIndex.blocked := FALSE;
  L.Link(upHd, destIndex);

  (* the root galley *)
  rootGalley := NewHead(NIL, D.none);
  ClearHeaders(rootGalley);
  x := L.NewObject(N.closure); x(N.Object).actual := S.inputSym;
  L.Link(rootGalley, x);
  SizeGalley(rootGalley, initEnv, TRUE, FALSE, FALSE, FALSE, InitialStyle,
    initialConstraint, NIL, nothing, recs, inners, NIL);
  ASSERT(recs = NIL, broken);
  ASSERT(inners = NIL, broken);
  L.Link(destIndex, rootGalley);

  (* the target and constraint stacks *)
  y := L.Child(L.Down(rootGalley));
  ASSERT((y.kind = N.receptive) & (y(N.Object).actual.kind = N.closure)
    & (Actual(Actual(y)) = S.inputSym), broken);
  d := y(N.Object).actual(N.Object);
  ASSERT(d.externalVer, broken);
  y(N.Object).blocked := TRUE;
  itop := 0;
  targets[itop] := L.New(N.acat);
  L.Link(targets[itop], y);
  C.Constrained(Actual(y), constraints[itop], N.colm, why)
END TransferInit;

(* TransferBegin(x): begins the transfer of a galley whose header is
   the invocation x; a GSTUB token for the parser, or x itself if the
   galley could not be attached *)
PROCEDURE TransferBegin(x: Node): Node;
  VAR xsym, index, y, link, env, newEnv, holdEnv, res, target, why: Node;
    hd: N.Head; c: N.Constraint; s: N.Symbol; prec: INTEGER;
BEGIN
  res := NIL;
  ASSERT(x.kind = N.closure, broken);

  (* an automatic @Tag parameter, if x needs one *)
  xsym := Actual(x); s := xsym(N.Symbol);
  IF s.hasTag THEN H.CrossAddTag(x) END;

  (* the new, inner, environment chain *)
  IF L.Down(targets[itop]) = targets[itop] THEN
    D.Begin(18, 1, "cannot attach galley %s", D.fatal, x(N.Item).pos);
    Sym(xsym); D.End
  END;
  target := L.Child(L.Down(targets[itop]));
  env := E.GetEnv(Actual(target));
  IF s.hasBody THEN
    (* a copy of x, with its environment, goes in the environment *)
    y := L.CopyObject(x, D.none, TRUE);
    E.AttachEnv(env, y);
    newEnv := E.SetEnv(y, NIL)
  ELSE newEnv := env
  END;
  holdEnv := L.New(N.acat); L.Link(holdEnv, newEnv);

  (* x becomes an unsized galley, hd *)
  index := NewUnattached();
  hd := NewHead(xsym, x(N.Item).pos);
  hd.mustExpand := TRUE;
  L.Link(index, hd);
  L.Link(hd, x);
  E.AttachEnv(env, x);
  SetTarget(hd);
  IF s.hasEnclose THEN hd.encloseObj := BuildEnclose(hd)
  ELSE hd.encloseObj := NIL
  END;
  ClearHeaders(hd);

  (* find hd's destination and release it there *)
  L.Link(L.Up(target), index);
  IF MayFlush(hd) THEN FlushGalley(hd) END;

  (* if it could not be flushed, undo all that *)
  index := L.Parent(L.Up(hd));
  IF (index.kind = N.unattached) & ~hd.sized THEN
    L.DeleteNode(index);
    L.DisposeObject(holdEnv);
    IF L.LastDown(x) # x THEN
      env := L.Child(L.LastDown(x));
      IF env.kind = N.env THEN L.DisposeChild(L.LastDown(x)) END
    END;
    RETURN x
  END;

  prec := s.precedence;
  IF s.hasRpar THEN
    (* the new target is the inner \Input, or NIL if none *)
    INC(itop);
    IF itop >= maxDepth THEN
      D.Begin(18, 2, "galley nested too deeply (max is %d)", D.fatal,
        x(N.Item).pos);
      D.I(maxDepth); D.End
    END;
    targets[itop] := L.New(N.acat); target := NIL;
    link := L.Down(hd);
    WHILE link # hd DO
      y := L.Child(link);
      IF (y.kind = N.receptive) & (Actual(Actual(y)) = S.inputSym) THEN
        C.Constrained(Actual(y), constraints[itop], N.colm, why);
        IF N.FitsConstraint(0, 0, constraints[itop]) THEN
          L.Link(targets[itop], y); target := y;
          env := E.DetachEnv(Actual(y));
          E.AttachEnv(newEnv, Actual(y))
        ELSE
          D.Begin(18, 3, "galley %s deleted (insufficient width at target)",
            D.warn, hd.pos);
          Sym(xsym); D.End
        END;
        link := hd
      ELSE link := L.NextDown(link)
      END
    END;

    (* a token for the new target. The C's has no position, and the
       NULL_CLOS that Reduce makes for it none of its own, so a message
       about the paragraph that begins with it (23.7, "object deleted")
       gave whatever position recycled memory held (upstream bug 57);
       here each has the galley's *)
    IF (target = NIL) OR target(N.Object).actual(N.Object).externalVer THEN
      res := T.NewToken(N.gstubExt, x(N.Item).pos, 0, 0, prec, NIL)
    ELSE
      C.Constrained(Actual(target), c, N.rowm, why);
      IF N.Constrained(c) THEN
        D.Begin(18, 4, "right parameter of %s is vertically constrained",
          D.fatal, target(N.Item).pos);
        Sym(xsym); D.End
      ELSE res := T.NewToken(N.gstubInt, x(N.Item).pos, 0, 0, prec, NIL)
      END
    END
  ELSE
    res := T.NewToken(N.gstubNone, x(N.Item).pos, 0, 0, prec, NIL)
  END;
  L.DisposeObject(holdEnv);
  RETURN res
END TransferBegin;

(* a galley of x, for a component or the end of one being transferred *)
PROCEDURE ComponentHead(x: Node): N.Head;
  VAR hd: N.Head;
BEGIN
  hd := NewHead(NIL, x(N.Item).pos);
  ClearHeaders(hd);
  L.Link(hd, x);
  RETURN hd
END ComponentHead;

(* the galleys left attached to destIndex, the \Input, are flushed
   from just after startSearch *)
PROCEDURE FlushWidowed(destIndex, startSearch: Node);
  VAR tinners, y, index: Node; h: N.Head;
BEGIN
  IF L.Down(destIndex) # destIndex THEN
    tinners := L.New(N.acat);
    WHILE L.Down(destIndex) # destIndex DO
      y := L.Child(L.Down(destIndex));
      ASSERT(y.kind = N.head, broken);
      h := y(N.Head);
      IF h.optComponents # NIL THEN
        L.DisposeObject(h.optComponents); h.optComponents := NIL
      END;
      DetachGalley(y);
      index := L.Parent(L.Up(y));
      L.MoveLinkAfter(L.Up(index), startSearch);
      L.Link(tinners, index)
    END;
    FlushInners(tinners, NIL)
  END
END FlushWidowed;

(* TransferComponent(x): transfers x, a component of a galley *)
PROCEDURE TransferComponent(x: Node);
  VAR y, env, startSearch, recs, inners, nothing, destIndex: Node;
    hd: N.Head; dest: N.Object;
BEGIN
  (* with no destination, x is discarded *)
  IF L.Down(targets[itop]) = targets[itop] THEN
    L.DisposeObject(x); RETURN
  END;
  destIndex := L.Child(L.Down(targets[itop]));
  dest := destIndex(N.Object).actual(N.Object);
  ASSERT(dest.externalVer, broken);

  hd := ComponentHead(x);
  env := E.GetEnv(dest);
  SizeGalley(hd, env, TRUE, dest.threaded, FALSE, TRUE, dest.saveStyle,
    constraints[itop], NIL, nothing, recs, inners, NIL);
  IF recs # NIL THEN ExpandRecursives(recs) END;

  (* promote the components, remembering where they were *)
  startSearch := L.PrevDown(L.Up(destIndex));
  C.AdjustSize(dest, N.Back(hd, N.colm), N.Fwd(hd, N.colm), N.colm);
  Promote(hd, hd, destIndex, FALSE);
  L.DeleteNode(hd);

  FlushWidowed(destIndex, startSearch);
  IF inners # NIL THEN FlushInners(inners, NIL) END;

  (* the parent galley, if it was waiting *)
  IF destIndex(N.Object).blocked THEN
    destIndex(N.Object).blocked := FALSE;
    y := L.Parent(L.Up(destIndex));
    FlushGalley(y)
  END
END TransferComponent;

(* TransferEnd(x): ends the transfer of a galley, whose last part is x *)
PROCEDURE TransferEnd(x: Node);
  VAR recs, inners, nothing, z, env, destIndex, y, startSearch: Node;
    hd: N.Head; dest: N.Object;
BEGIN
  (* with no destination, x is discarded *)
  IF L.Down(targets[itop]) = targets[itop] THEN
    L.DisposeObject(x); L.DisposeObject(targets[itop]); DEC(itop);
    RETURN
  END;
  destIndex := L.Child(L.Down(targets[itop]));

  hd := ComponentHead(x);
  dest := destIndex(N.Object).actual(N.Object); env := E.GetEnv(dest);
  SizeGalley(hd, env, dest.externalVer, dest.threaded, FALSE, TRUE,
    dest.saveStyle, constraints[itop], NIL, nothing, recs, inners, NIL);
  IF recs # NIL THEN ExpandRecursives(recs) END;

  (* promote the components, remembering where they were *)
  startSearch := L.PrevDown(L.Up(destIndex));
  C.AdjustSize(dest, N.Back(hd, N.colm), N.Fwd(hd, N.colm), N.colm);
  IF ~dest.externalVer THEN
    z := L.Child(L.LastDown(hd));
    C.AdjustSize(dest, N.Back(z, N.rowm), N.Fwd(z, N.rowm), N.rowm);
    Interpose(dest, N.vcat, hd, z)
  END;
  Promote(hd, hd, destIndex, TRUE); L.DeleteNode(hd);

  FlushWidowed(destIndex, startSearch);
  IF inners # NIL THEN FlushInners(inners, NIL) END;

  (* close destIndex, and flush the parent galley if it was waiting *)
  IF destIndex(N.Object).blocked THEN
    y := L.Parent(L.Up(destIndex));
    L.DeleteNode(destIndex);
    FlushGalley(y)
  ELSE L.DeleteNode(destIndex)
  END;

  L.DisposeObject(targets[itop]); DEC(itop)
END TransferEnd;

(* TransferClose: the end of the input; what is left of the root galley
   is flushed *)
PROCEDURE TransferClose*;
  VAR inners: Node;
BEGIN
  IF L.LastDown(rootGalley) # rootGalley THEN
    inners := NIL;
    FreeGalley(rootGalley, rootGalley, inners, NIL, NIL);
    IF inners # NIL THEN FlushInners(inners, NIL) END;
    FlushGalley(rootGalley)
  END
END TransferClose;

PROCEDURE SetTargetHook(hd: Node);
BEGIN SetTarget(hd)
END SetTargetHook;

PROCEDURE ClearHeadersHook(hd: Node);
BEGIN ClearHeaders(hd)
END ClearHeadersHook;

BEGIN
  H.TransferInit := TransferInit;
  H.TransferBegin := TransferBegin;
  H.TransferComponent := TransferComponent;
  H.TransferEnd := TransferEnd;
  H.SetTarget := SetTargetHook;
  H.ClearHeaders := ClearHeadersHook;
  H.BuildEnclose := BuildEnclose;
  deadCount := 0; deadStore := NIL;
  PromoteInit
END LoutGalleys.
