MODULE LoutSize;
(* LoutSize: the size finder.

   MinSize(x, dim, extras) sets the size of x in dim to the least it
   can be, and returns x, or what replaced it. Across (colm) it builds
   the spanners of tables and compresses adjacent words that nothing
   separates; down (rowm) it moves the indexes (galleys, cross
   references, @Scale, @Cover and @Expand waiting for later sizing) to
   extras. A paragraph whose fill style is off becomes a VCAT of its
   lines.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z12.c
   (BuildSpanner, FindSpannerGap, SpannerAvailableSpace, IndexType,
   MinSize).

   The size of an @IncludeGraphic comes from the bounding box in its
   file, which the back end's hook LoutHooks.IncGraphicBBox finds.

   Where polout differs from the C, fixing its bugs (PLAN.md, Phase 6):
   - @KernShrink whose right parameter ends with an empty word takes
     its last character as none, where the C read the byte before the
     word's text (bug 45).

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

IMPORT D := LoutDiag, LS := LoutStrings, N := LoutNodes, L := LoutList,
  G := LoutGaps, H := LoutHooks, K := LoutKeywords, F := LoutFonts,
  C := LoutConstraints, B := LoutBreak, Text := LoutText;

CONST
  broken = 105;  (* halt: as LoutList's *)
  max = N.maxFullLength;
  colm = N.colm; rowm = N.rowm;

TYPE Node = N.Node;

PROCEDURE ^ MinSize*(x: Node; dim: INTEGER; extras: Node): Node;

PROCEDURE Min(a, b: INTEGER): INTEGER;
BEGIN IF a < b THEN RETURN a ELSE RETURN b END
END Min;

PROCEDURE Max(a, b: INTEGER): INTEGER;
BEGIN IF a > b THEN RETURN a ELSE RETURN b END
END Max;

(* the C's division of ints, which truncates where DIV floors; b > 0 *)
PROCEDURE Quot(a, b: INTEGER): INTEGER;
BEGIN
  IF (a < 0) # (b < 0) THEN RETURN -((-a) DIV b) ELSE RETURN a DIV b END
END Quot;

PROCEDURE Gap(g: Node): N.GapObj;
BEGIN RETURN g(N.GapObj)
END Gap;

PROCEDURE Obj(x: Node): N.Object;
BEGIN RETURN x(N.Object)
END Obj;


(* line_breaker(g): whether gap g ends a line *)
PROCEDURE LineBreaker(g: N.GapObj): BOOLEAN;
BEGIN
  RETURN (g.vspace > 0) OR (g.gap.units = N.frameUnit) & (g.gap.width > N.fr)
END LineBreaker;

(* Len(len): a length as an argument of the message being built *)
PROCEDURE Len(len: INTEGER);
  VAR b: LS.Buffer;
BEGIN LS.Clear(b); G.EchoLength(b, len); D.S(b.s^)
END Len;

(* Image(k): the name of kind k as an argument of the message *)
PROCEDURE Image(k: INTEGER);
  VAR s: LS.String;
BEGIN s := N.Image(k); D.S(s^)
END Image;

(* a message about x, whose argument is the name of x's kind *)
PROCEDURE ErrorKind(set, num: INTEGER; fmt: ARRAY OF CHAR; kind: INTEGER;
                    x: Node);
  VAR p: D.Pos;
BEGIN
  N.GetPos(x, p); D.Begin(set, num, fmt, kind, p); Image(x.kind); D.End
END ErrorKind;

PROCEDURE IsSpanStart(k: INTEGER): BOOLEAN;
BEGIN
  RETURN (k = N.startHvspan) OR (k = N.startHspan) OR (k = N.startVspan)
END IsSpanStart;

(* the members of the spanner on x's dim mark after x, up to the last
   of kind span before one of kinds stop1 or stop2 or a span start,
   each replaced by a span of kind span and linked to spanner *)
PROCEDURE GatherSpan(x, spanner: Node; dim, span, stop: INTEGER);
  VAR link, prnt, endLink, y, t: Node; sp: N.Item;
BEGIN
  prnt := L.Parent(L.UpDim(x, dim));
  sp := spanner(N.Item);
  sp.spannerSized := 0; sp.spannerFixed := 0; sp.spannerCount := 1;
  endLink := L.NextDown(L.UpDim(x, dim));
  link := L.NextDown(L.UpDim(x, dim));
  LOOP
    IF link = prnt THEN EXIT END;
    y := L.Child(link);
    IF y.kind = span THEN endLink := L.NextDown(link)
    ELSIF IsSpanStart(y.kind) OR (y.kind = stop) THEN EXIT
    END;
    link := L.NextDown(link)
  END;
  link := L.NextDown(L.UpDim(x, dim));
  WHILE link # endLink DO
    y := L.Child(link);
    t := L.New(span); t(N.Item).pos := y(N.Item).pos;
    L.ReplaceNode(t, y);
    L.DisposeObject(y);
    L.Link(t, spanner);
    INC(sp.spannerCount);
    link := L.NextDown(link)
  END
END GatherSpan;

(* BuildSpanner(x): the spanning structure starting at x; FALSE if x
   is out of place, when x is left with its object unlinked *)
PROCEDURE BuildSpanner(x: Node): BOOLEAN;
  VAR spanobj, prnt, hspanner, vspanner: Node; p: D.Pos;
BEGIN
  ASSERT(IsSpanStart(x.kind), broken);
  spanobj := L.Child(L.Down(x));
  ASSERT(L.Up(spanobj) = L.LastUp(spanobj), broken);
  L.DeleteLink(L.Up(spanobj));
  N.GetPos(x, p);

  IF (x.kind = N.startHvspan) OR (x.kind = N.startHspan) THEN
    (* the column context must be legal *)
    prnt := L.Parent(L.UpDim(x, colm));
    IF prnt.kind # N.colThr THEN
      ErrorKind(12, 10, "%s deleted (not in column)", D.warn, x);
      RETURN FALSE
    END;

    (* an hspanner between x and spanobj *)
    hspanner := L.New(N.hspanner);
    hspanner(N.Item).pos := p;
    hspanner(N.Item).spannerBroken := FALSE;
    L.Link(x, hspanner);
    L.Link(hspanner, spanobj);

    (* the later members on the same row mark: every one across to the
       last @HSpan before a @StartHVSpan, @StartHSpan, @StartVSpan,
       @VSpan or the end of the row *)
    prnt := L.Parent(L.UpDim(x, rowm));
    IF prnt.kind # N.rowThr THEN
      ErrorKind(12, 11, "%s symbol out of place", D.fatal, x)
    END;
    GatherSpan(x, hspanner, rowm, N.hspan, N.vspan)
  ELSE L.Link(x, spanobj)
  END;

  IF (x.kind = N.startHvspan) OR (x.kind = N.startVspan) THEN
    (* the row context must be legal *)
    prnt := L.Parent(L.UpDim(x, rowm));
    IF prnt.kind # N.rowThr THEN
      ErrorKind(12, 12, "%s deleted (not in row)", D.warn, x);
      RETURN FALSE
    END;

    (* a vspanner between x and spanobj *)
    vspanner := L.New(N.vspanner);
    vspanner(N.Item).pos := p;
    vspanner(N.Item).spannerBroken := FALSE;
    L.Link(x, vspanner);
    L.Link(vspanner, spanobj);

    (* the later members on the same column mark: every one down to
       the last @VSpan before a @StartHVSpan, @StartHSpan, @StartVSpan,
       @HSpan or the end of the column *)
    prnt := L.Parent(L.UpDim(x, colm));
    ASSERT(prnt.kind = N.colThr, broken);
    GatherSpan(x, vspanner, colm, N.vspan, N.hspan)
  ELSE L.Link(x, spanobj)
  END;
  RETURN TRUE
END BuildSpanner;

(* whether a gap may come before link: there is a child before it *)
PROCEDURE AfterFirst(link: Node): BOOLEAN;
  VAR t: Node;
BEGIN t := L.PrevDown(link); RETURN t.kind = N.link
END AfterFirst;

(* FindSpannerGap(thr, dim, catOp, res): the gap before thr's component
   of the nearest enclosing catOp of which it is not the first, for the
   spacing of spanners *)
PROCEDURE FindSpannerGap(thr: Node; dim, catOp: INTEGER;
                         VAR res: N.GapObj): BOOLEAN;
  VAR link, x, t: Node;
BEGIN
  link := L.UpDim(thr, dim);
  x := L.Parent(link);
  WHILE ((x.kind # catOp) OR ~AfterFirst(link))
      & (L.Up(x) # x) DO
    link := L.UpDim(x, dim);
    x := L.Parent(link)
  END;

  res := NIL;
  IF (x.kind = catOp) & AfterFirst(link) THEN
    t := L.Child(L.PrevDown(link));
    ASSERT(t.kind = N.gapObj, broken);
    res := Gap(t)
  ELSIF (x.kind = N.head) & (x(N.Item).gallDir = dim)
      & AfterFirst(link) THEN
    t := L.Child(L.PrevDown(link));
    ASSERT(t.kind = N.gapObj, broken);
    res := Gap(t);
    res.gap.nobreak := TRUE
  END;
  RETURN res # NIL
END FindSpannerGap;

(* SpannerAvailableSpace(y, dim, b, f): the space for spanner y, the
   columns (or rows) it spans and the gaps between them, the last one's
   mark between b and f; also y's constraint *)
PROCEDURE SpannerAvailableSpace*(y: Node; dim: INTEGER;
                                 VAR resb, resf: INTEGER);
  VAR slink, s, thr, prevthr: Node; gp: N.GapObj;
    b, f, thrKind, catKind: INTEGER;
BEGIN
  ASSERT((y.kind = N.hspanner) OR (y.kind = N.vspanner), broken);
  IF dim = colm THEN thrKind := N.colThr; catKind := N.hcat
  ELSE thrKind := N.rowThr; catKind := N.vcat
  END;

  (* (b, f) is the size up to and including prevthr *)
  b := 0; f := 0; prevthr := NIL;
  slink := L.Up(y);
  WHILE slink # y DO
    s := L.Parent(slink);
    thr := L.Parent(L.UpDim(s, dim));
    IF thr.kind = thrKind THEN
      ASSERT(thr(N.Item).thrState = N.sized, broken);
      IF prevthr = NIL THEN
        (* the first column spanned *)
        b := N.Back(thr, dim); f := N.Fwd(thr, dim)
      ELSIF FindSpannerGap(thr, dim, catKind, gp) THEN
        (* a later one *)
        INC(b, G.MinGap(N.Fwd(prevthr, dim), N.Back(thr, dim),
          N.Fwd(thr, dim), gp.gap));
        f := N.Fwd(thr, dim)
      ELSE
        ErrorKind(12, 13, "search for gap preceding %s failed, using zero",
          D.warn, s);
        INC(b, N.Fwd(prevthr, dim) + N.Back(thr, dim));
        f := N.Fwd(thr, dim)
      END
    ELSE ErrorKind(12, 14, "%s deleted (out of place)", D.warn, s)
    END;
    prevthr := thr;
    slink := L.NextUp(slink)
  END;

  resb := b; resf := f;
  N.SetConstraint(y(N.Object).constraint, max, b + f, max)
END SpannerAvailableSpace;

(* IndexType(index): what index points at, for users *)
PROCEDURE IndexType(index: Node);
  VAR a: Node;
BEGIN
  CASE index.kind OF
  | N.dead, N.unattached, N.gallPrec, N.gallFoll, N.gallFollOrPrec,
    N.receptive, N.receiving, N.precedes, N.follows, N.gallTarg:
    D.S("galley or galley target")
  | N.recursive:
    D.S("recursive symbol")
  | N.scaleInd, N.coverInd, N.expandInd, N.pageLabelInd:
    a := index(N.Object).actual; Image(a.kind)
  | N.crossTarg, N.crossPrec, N.crossFoll, N.crossFollOrPrec:
    D.S("cross reference or cross reference target")
  ELSE HALT(broken)
  END
END IndexType;

(* an index of kind k for x, linked to extras *)
PROCEDURE Index(k: INTEGER; x, extras: Node): N.Object;
  VAR z: N.Object;
BEGIN
  z := Obj(L.New(k)); z.actual := x; L.Link(extras, z);
  RETURN z
END Index;

(* MinSize's HEAD: down, the galley x is replaced by a NULL_CLOS,
   which is returned, and its index goes to extras *)
PROCEDURE SizeHead(x: Node; dim: INTEGER; extras: Node): Node;
  VAR y, t: Node; h: N.Object; z: N.Object; sym: N.Symbol;
BEGIN
  h := x(N.Object);
  IF dim = rowm THEN
    (* a dummy closure y in place of the galley x *)
    y := L.New(N.nullClos); y(N.Item).pos := h.pos;
    L.ReplaceNode(y, x);
    sym := h.actual(N.Symbol);
    IF sym.hasKey THEN
      (* a sorted galley: an insinuated cross reference *)
      z := Obj(L.New(h.follOrPrec));
      z.pinpoint := y;
      t := L.Child(L.Down(x));
      z.actual := H.CrossMake(h.whereto, t, z.kind);
      L.Link(extras, z);
      L.DisposeObject(x)
    ELSE
      (* a following galley: UNATTACHED *)
      z := Obj(L.New(N.unattached)); L.Link(z, x);
      z.actual := NIL;
      z.nonBlocking := TRUE;
      z.blocked := FALSE;
      z.pinpoint := y;
      L.Link(extras, z)
    END;
    x := y;
    N.SetSize(x, colm, 0, 0)  (* the C's fix of the non-zero @Null *)
  ELSE h.externalVer := FALSE; h.externalHor := FALSE
  END;
  N.SetSize(x, dim, 0, 0);
  RETURN x
END SizeHead;

(* MinSize's spans *)
PROCEDURE SizeSpan(x: Node; dim: INTEGER; extras: Node): Node;
  VAR t, y: Node; b, f: INTEGER; c: N.Constraint; p: D.Pos; sp: N.Item;
BEGIN
  (* the first touch builds the spanner *)
  IF IsSpanStart(x.kind) & (dim = colm) THEN
    IF ~BuildSpanner(x) THEN
      N.GetPos(x, p);
      t := L.MakeWord(N.word, "", p);
      (* not underlined: the C leaves the field as its memory held it,
         and FixAndPrintObject asserts it is on or off (upstream bug 85) *)
      t(N.Item).underline := N.underOff;
      L.ReplaceNode(t, x);
      N.SetSize(t, colm, 0, 0);
      RETURN t
    END
  END;

  (* the first touch down breaks the HSPANNER *)
  IF ((x.kind = N.startHvspan) OR (x.kind = N.startHspan)) & (dim = rowm)
  THEN
    t := L.Child(L.DownDim(x, colm));
    ASSERT(t.kind = N.hspanner, broken);
    SpannerAvailableSpace(t, colm, b, f);
    N.SetConstraint(c, max, b + f, max);
    t := B.BreakObject(t, c);
    t(N.Item).spannerBroken := TRUE
  END;

  (* HSPAN must lead to an HSPANNER and VSPAN to a VSPANNER; found
     after breaking, which may change y *)
  y := L.Child(L.DownDim(x, dim));
  IF (x.kind = N.hspan) & (y.kind # N.hspanner)
      OR (x.kind = N.vspan) & (y.kind # N.vspanner) THEN
    IF dim = colm THEN
      ErrorKind(12, 15, "%s replaced by empty object (out of place)",
        D.warn, x)
    END;
    N.SetSize(x, dim, 0, 0)
  ELSIF (x.kind = N.hspan) & (dim = rowm) OR (x.kind = N.vspan) & (dim = colm)
  THEN
    (* across the span, which the @Span before it covers *)
    N.SetSize(x, dim, 0, 0)
  ELSIF (y.kind # N.hspanner) & (y.kind # N.vspanner) THEN
    (* no spanning in this dimension *)
    y := MinSize(y, dim, extras);
    N.SetSize(x, dim, N.Back(y, dim), N.Fwd(y, dim))
  ELSE
    sp := y(N.Item);
    INC(sp.spannerSized);
    IF sp.spannerSized # sp.spannerCount THEN
      (* not the last column or row *)
      N.SetSize(x, dim, 0, 0)
    ELSE
      (* the last: its natural size less what fits over the columns or
         rows it spans *)
      y := MinSize(y, dim, extras);
      SpannerAvailableSpace(y, dim, b, f);
      N.SetSize(x, dim, 0, Max(N.Size(y, dim) - b, 0))
    END
  END;
  RETURN x
END SizeSpan;

(* MinSize's @KernShrink across: the size of its right parameter, with
   the kern between that parameter's last character and the left
   parameter's first *)
PROCEDURE SizeKernShrink(x: Node);
  VAR y: Node; w: N.Word; chLeft, chRight: CHAR; len: LONGINT;
BEGIN
  chRight := 0X;
  y := L.Child(L.Down(x));
  WHILE y.kind = N.acat DO y := L.Child(L.Down(y)) END;
  IF N.IsWord(y.kind) THEN w := y(N.Word); chRight := w.text[0] END;

  chLeft := 0X;
  y := L.Child(L.LastDown(x));
  WHILE y.kind = N.acat DO y := L.Child(L.LastDown(y)) END;
  IF N.IsWord(y.kind) THEN
    w := y(N.Word); len := LS.Length(w.text^);
    IF len > 0 THEN chLeft := w.text[len - 1] END  (* bug 45 *)
  END;

  IF (chLeft # 0X) & (chRight # 0X) THEN
    N.SetSize(x, colm, N.Back(x, colm), N.Fwd(x, colm)
      + F.KernLength(F.Get(w.wordFont), F.Mapping(w.wordFont, w.pos),
          chLeft, chRight))
  END
END SizeKernShrink;

(* an empty word with the style of paragraph x, at gap g *)
PROCEDURE EmptyWord(x: N.Object; g: N.GapObj): N.Word;
  VAR z: N.Word;
BEGIN
  z := L.MakeWord(N.word, "", g.pos);
  z.wordFont := x.saveStyle.font;
  z.wordColour := x.saveStyle.colour;
  z.wordUnderlineColour := x.saveStyle.underlineColour;
  z.wordTexture := x.saveStyle.texture;
  z.wordOutline := x.saveStyle.outline;
  z.wordLanguage := x.saveStyle.language;
  z.wordBaselinemark := x.saveStyle.baselinemark;
  z.wordStrut := x.saveStyle.strut;
  z.wordLigatures := x.saveStyle.ligatures;
  z.wordHyph := x.saveStyle.hyphStyle = N.hyphOn;
  z.underline := N.underOff;
  N.SetSize(z, colm, 0, 0);
  RETURN z
END EmptyWord;

(* MinSize's ACAT with fill off: if it has more than one line, a VCAT
   of them, which is returned *)
PROCEDURE Unfilled(x: Node): Node;
  VAR link, y, g, res, newLine: Node; z: N.GapObj; o, nl: N.Object;
    gp: N.GapObj; jn: BOOLEAN;
BEGIN
  o := x(N.Object);
  (* first, the ACATs within it opened *)
  link := x;
  WHILE L.NextDown(link) # x DO
    y := L.Child(L.NextDown(link));
    IF y.kind = N.acat THEN
      L.TransferLinks(L.Down(y), y, L.NextDown(link));
      L.DisposeChild(L.Up(y));
      link := L.PrevDown(link)
    END;
    link := L.NextDown(link)
  END;

  (* a line break before each definite subobject *)
  L.FirstDefinite(x, link, y, jn);
  IF link # x THEN
    res := NIL;
    L.NextDefiniteWithGap(x, link, y, g, jn);
    WHILE link # x DO
      gp := Gap(g);
      IF (gp.gap.mode # N.noMode) & LineBreaker(gp) THEN
        IF res = NIL THEN
          res := L.New(N.vcat);
          res(N.Item).adjustCat := FALSE;
          L.ReplaceNode(res, x)
        END;

        (* the line up to g, appended to res, at the paragraph's
           position, as FillObject's lines are. The C's had none, so a
           message about it (23.7, "object deleted") gave whatever
           position recycled memory held (upstream bug 57) *)
        newLine := L.New(N.acat); nl := newLine(N.Object);
        nl.pos := o.pos;
        L.TransferLinks(L.NextDown(x), L.Up(g), newLine);
        nl.saveStyle := o.saveStyle;
        nl.adjustCat := o.saveStyle.padjust;
        L.Link(res, newLine);

        (* space at the start of the rest, if g's line had it *)
        IF (gp.hspace > 0) OR (o.saveStyle.displayStyle = N.displayORagged)
        THEN
          (* an empty word in the first place *)
          L.Link(L.Down(x), EmptyWord(o, gp));

          (* and after it a gap of the right width *)
          z := L.NewGapObj();
          z.hspace := gp.hspace;
          z.vspace := 0;
          z.underline := N.underOff;
          z.gap := o.saveStyle.spaceGap;
          IF o.saveStyle.displayStyle = N.displayORagged THEN
            z.gap.width := o.saveStyle.outdentLen
          ELSE z.gap.width := z.gap.width * z.hspace
          END;
          L.Link(L.NextDown(L.Down(x)), z)
        END;

        (* g, as a line gap, appended to res *)
        L.MoveLink(L.Up(g), res, N.parent);
        gp.gap := o.saveStyle.lineGap;
        IF gp.vspace > 1 THEN
          INC(gp.gap.width, Quot(gp.gap.width * o.saveStyle.blanklinescale
            * (gp.vspace - 1), N.sf))
        END
      END;
      L.NextDefiniteWithGap(x, link, y, g, jn)
    END;

    (* the last line *)
    IF res # NIL THEN L.Link(res, x); x := res END
  END;
  RETURN x
END Unfilled;

(* whether word y may be joined to word prev, before it in ACAT x,
   with gap g between them, link being y's *)
PROCEDURE Compressible(x, prev, y, g, link: Node): BOOLEAN;
  VAR gp: N.GapObj; p, w: N.Word;
BEGIN
  IF (prev = NIL) OR (x.kind # N.acat) OR ~N.IsWord(prev.kind) THEN
    RETURN FALSE
  END;
  gp := Gap(g); p := prev(N.Word); w := y(N.Word);
  (* w on the page of its font it will be set in, as p is, sized
     already (Phase 14.5): else a word on a page could be joined to one
     on its face's own mapping, or to one on another page, as the
     pieces of a word MapPages splits would be *)
  F.Turn(w);
  RETURN (gp.gap.width = 0) & gp.gap.nobreak
    & (gp.vspace + gp.hspace = 0)
    & (gp.gap.units = N.fixedUnit)
    & (gp.gap.mode = N.edgeMode) & ~gp.gap.mark
    & (p.wordFont = w.wordFont)
    & (p.wordColour = w.wordColour)
    & (p.wordUnderlineColour = w.wordUnderlineColour)
    & (p.wordTexture = w.wordTexture)
    & (p.wordOutline = w.wordOutline)
    & (p.wordLanguage = w.wordLanguage)
    & (p.wordBaselinemark = w.wordBaselinemark)
    & (p.wordStrut = w.wordStrut)
    & (p.wordLigatures = w.wordLigatures)
    & (p.underline = w.underline)
    & (L.NextDown(L.NextDown(L.Up(prev))) = link)
END Compressible;

(* words prev and y as one, which is returned *)
PROCEDURE Compress(prev, y: Node): N.Word;
  VAR p, w, r: N.Word; k: INTEGER;
BEGIN
  p := prev(N.Word); w := y(N.Word);
  F.Turn(w);  (* as p, sized already, is (Phase 14.4); done in
                 Compressible too, and it does nothing twice *)
  IF LS.Length(p.text^) + LS.Length(w.text^) >= N.maxBuff THEN
    D.Begin(12, 2, "word %s%s is too long", D.fatal, p.pos);
    Text.Say(p); Text.Say(w); D.End
  END;
  IF (p.kind = N.qword) OR (w.kind = N.qword) THEN k := N.qword
  ELSE k := N.word
  END;
  r := L.MakeWordTwo(k, p.text^, w.text^, p.pos);
  r.wordFont := p.wordFont; r.textMap := p.textMap;
  r.wordColour := p.wordColour;
  r.wordUnderlineColour := p.wordUnderlineColour;
  r.wordTexture := p.wordTexture;
  r.wordOutline := p.wordOutline;
  r.wordLanguage := p.wordLanguage;
  r.wordBaselinemark := p.wordBaselinemark;
  r.wordStrut := p.wordStrut;
  r.wordLigatures := p.wordLigatures;
  r.wordHyph := p.wordHyph;
  r.underline := p.underline;
  F.WordSize(r);
  RETURN r
END Compress;

(* MinSize's ACAT, HCAT and VCAT in the direction they join: the loop
   keeps prev, the last definite child before link's, or NIL if none,
   with (b, f) the size up to prev's mark; g the last gap; willExpand
   whether a gap is likely to grow when ActualGap is called later *)
PROCEDURE SizeCatParallel(x: Node; dim: INTEGER; extras: Node);
  VAR link, y, prev, g, w: Node; gp: N.GapObj; b, f, tmp: INTEGER;
    willExpand: BOOLEAN; p: D.Pos;
BEGIN
  prev := NIL; g := NIL; willExpand := FALSE; x(N.Item).mustExpand := FALSE;
  b := 0; f := 0;
  link := L.Down(x);
  WHILE link # x DO
    y := L.Child(link);
    IF N.IsIndex(y.kind) THEN
      IF dim = rowm THEN
        link := L.PrevDown(link);
        L.MoveLink(L.NextDown(link), extras, N.parent)
      END
    ELSIF y.kind = x.kind THEN
      link := L.PrevDown(link);
      L.TransferLinks(L.Down(y), y, L.NextDown(link));
      L.DisposeChild(L.Up(y))
    ELSIF y.kind = N.gapObj THEN g := y
    ELSIF N.IsWord(y.kind) & (dim = colm) & Compressible(x, prev, y, g, link)
    THEN
      (* adjacent words joined *)
      w := Compress(prev, y);
      L.Link(L.Up(prev), w);
      L.DisposeChild(L.Up(prev));
      L.DisposeChild(L.Up(g));
      L.DisposeChild(link);
      prev := w;
      link := L.Up(prev)
    ELSE
      (* the size of y, added to the total *)
      IF N.IsWord(y.kind) THEN
        IF dim = colm THEN F.WordSize(y) END
      ELSE y := MinSize(y, dim, extras)
      END;

      IF N.IsIndefinite(y.kind) THEN
        IF g # NIL THEN
          gp := Gap(g); N.GetPos(y, p);
          (* the gap before it may not have a mark *)
          IF gp.gap.mark THEN
            D.Error(12, 3, "^ deleted (it may not precede this object)",
              D.warn, p);
            gp.gap.mark := FALSE
          END;
          (* nor the next unit *)
          IF gp.gap.units = N.nextUnit THEN
            D.Begin(12, 4, "gap replaced by 0i (%c unit not allowed here)",
              D.warn, p);
            D.C("w"); D.End;
            gp.gap.units := N.fixedUnit;
            gp.gap.width := 0
          END
        END
      ELSE
        IF prev = NIL THEN b := N.Back(y, dim); f := 0
        ELSE
          ASSERT(g # NIL, broken);
          gp := Gap(g);
          (* between pieces of a split word, what the piece before
             reaches beyond its size when drawn (LoutFonts.Shortfall) *)
          IF gp.pageJoin & (dim = colm) & N.IsWord(prev.kind) THEN
            gp.gap.width := F.Shortfall(prev)
          END;
          tmp := G.MinGap(N.Fwd(prev, dim), N.Back(y, dim), N.Fwd(y, dim),
            gp.gap);
          ASSERT(gp.gap.mode # N.noMode, broken);
          IF (gp.gap.units = N.fixedUnit) & (gp.gap.mode = N.tabMode) THEN
            f := Max(gp.gap.width + N.Back(y, dim), f + tmp)
          ELSE f := f + tmp
          END;
          IF (gp.gap.units = N.frameUnit) & (gp.gap.width > N.fr) THEN
            willExpand := TRUE
          END;
          IF (gp.gap.units = N.availUnit) & gp.gap.mark & (gp.gap.width > 0)
          THEN
            D.Error(12, 9,
              "mark alignment incompatible with centring or right justification",
              D.warn, gp.pos)
          END;
          IF gp.gap.mark THEN b := b + f; f := 0 END
        END;
        prev := y
      END
    END;
    link := L.NextDown(link)
  END;

  IF prev = NIL THEN b := 0; f := 0
  ELSE f := f + N.Fwd(prev, dim)
  END;
  N.SetSize(x, dim, Min(max, b), Min(max, f));
  IF (x.kind = N.acat) & willExpand THEN
    N.SetSize(x, colm, N.Back(x, colm), max)
  END
END SizeCatParallel;

(* MinSize's ACAT, HCAT and VCAT across the direction they join: (b, f)
   is the size of the group since the last // (or the start), up to
   link, when found; dbleFwd the size, from 0, of all before that //
   when dbleFound *)
PROCEDURE SizeCatPerp(x: Node; dim: INTEGER; extras: Node);
  VAR link, y: Node; b, f, dbleFwd: INTEGER; found, dbleFound: BOOLEAN;
BEGIN
  dbleFound := FALSE; found := FALSE; dbleFwd := 0; b := 0; f := 0;
  link := L.Down(x);
  WHILE link # x DO
    y := L.Child(link);
    IF N.IsIndex(y.kind) THEN
      IF dim = rowm THEN
        link := L.PrevDown(link);
        L.MoveLink(L.NextDown(link), extras, N.parent)
      END
    ELSIF y.kind = x.kind THEN
      link := L.PrevDown(link);
      L.TransferLinks(L.Down(y), y, L.NextDown(link));
      L.DisposeChild(L.Up(y))
    ELSIF y.kind = N.gapObj THEN
      ASSERT(found, broken);
      IF ~y(N.GapObj).gap.join THEN
        (* a // or ||, which ends the group *)
        dbleFound := TRUE;
        dbleFwd := Max(dbleFwd, b + f);
        found := FALSE
      END
    ELSE
      IF N.IsWord(y.kind) THEN
        IF dim = colm THEN F.WordSize(y) END
      ELSE y := MinSize(y, dim, extras)
      END;
      IF found THEN
        b := Max(b, N.Back(y, dim)); f := Max(f, N.Fwd(y, dim))
      ELSE
        b := N.Back(y, dim); f := N.Fwd(y, dim); found := TRUE
      END
    END;
    link := L.NextDown(link)
  END;
  ASSERT(found, broken);

  IF dbleFound THEN
    dbleFwd := Max(dbleFwd, b + f);
    N.SetSize(x, dim, 0, Min(max, dbleFwd))
  ELSE N.SetSize(x, dim, b, f)
  END
END SizeCatPerp;

(* MinSize's COL_THR and ROW_THR, the first time: their members that do
   not span first, then those that do, which use the thread's size *)
PROCEDURE SizeThread(x: Node; dim: INTEGER; extras: Node);
  VAR link, y: Node; b, f, start: INTEGER;
  PROCEDURE Spanning(k: INTEGER): BOOLEAN;
  BEGIN
    RETURN (k = start) OR (k = N.startHvspan) OR (k = N.hspan)
      OR (k = N.vspan)
  END Spanning;
BEGIN
  IF dim = colm THEN start := N.startHspan ELSE start := N.startVspan END;
  ASSERT(L.Down(x) # x, broken);
  b := 0; f := 0;
  link := L.Down(x);
  WHILE link # x DO
    y := L.Child(link);
    ASSERT(y.kind # N.gapObj, broken);
    IF ~Spanning(y.kind) THEN
      y := MinSize(y, dim, extras);
      b := Max(b, N.Back(y, dim)); f := Max(f, N.Fwd(y, dim))
    END;
    link := L.NextDown(link)
  END;
  N.SetSize(x, dim, b, f);
  x(N.Item).thrState := N.sized;

  link := L.Down(x);
  WHILE link # x DO
    y := L.Child(link);
    ASSERT(y.kind # N.gapObj, broken);
    IF Spanning(y.kind) THEN
      y := MinSize(y, dim, extras);
      (* the C's COL_THR keeps its own maxima, starting from the
         non-spanning ones', and ROW_THR uses the thread's, which are
         the same *)
      b := Max(b, N.Back(y, dim)); f := Max(f, N.Fwd(y, dim));
      IF dim = rowm THEN N.SetSize(x, dim, b, f) END
    END;
    link := L.NextDown(link)
  END;
  N.SetSize(x, dim, b, f)
END SizeThread;

(* MinSize(x, dim, extras): x sized in dim at its least, and returned,
   or what replaced it; down, the indexes found go to extras *)
PROCEDURE MinSize*(x: Node; dim: INTEGER; extras: Node): Node;
  VAR y, z, link, catchExtras: Node; o: N.Object; b, f: INTEGER;
    xcb, xcf, xrb, xrf: INTEGER; p: D.Pos; ok: BOOLEAN;

  PROCEDURE Same;
  BEGIN N.SetSize(x, dim, N.Back(y, dim), N.Fwd(y, dim))
  END Same;

BEGIN
  CASE x.kind OF
  | N.word, N.qword:
    IF dim = colm THEN F.WordSize(x) END

  | N.cross, N.forceCross:
    (* the cross reference's index *)
    IF dim = rowm THEN
      z := Index(x(N.Item).crossType, x, extras);
      L.Link(z, x)  (* so that x is not disposed of *)
    END;
    N.SetSize(x, dim, 0, 0)

  | N.pageLabel:
    IF dim = rowm THEN
      z := Index(N.pageLabelInd, x, extras); L.Link(z, x)
    END;
    N.SetSize(x, dim, 0, 0)

  | N.nullClos:
    N.SetSize(x, dim, 0, 0)

  | N.head:
    x := SizeHead(x, dim, extras)

  | N.closure:
    o := x(N.Object);
    ASSERT(~o.actual(N.Symbol).hasTarget, broken);
    IF dim = rowm THEN
      IF o.actual(N.Symbol).indefinite THEN
        z := Index(N.receptive, x, extras)
      ELSIF o.actual(N.Symbol).recursive THEN
        z := Index(N.recursive, x, extras)
      ELSE HALT(broken)  (* a definite closure that is not recursive *)
      END
    ELSE
      (* this must be done here *)
      o.externalVer := FALSE; o.externalHor := FALSE
    END;
    N.SetSize(x, dim, 0, 0)

  | N.oneCol, N.oneRow, N.hcontract, N.vcontract, N.hlimited, N.vlimited:
    y := MinSize(L.Child(L.Down(x)), dim, extras); Same

  | N.background:
    y := MinSize(L.Child(L.Down(x)), dim, extras);
    y := MinSize(L.Child(L.LastDown(x)), dim, extras); Same

  | N.startHvspan, N.startHspan, N.startVspan, N.hspan, N.vspan:
    x := SizeSpan(x, dim, extras)

  | N.hspanner, N.vspanner:
    ASSERT((x.kind = N.hspanner) = (dim = colm), broken);
    y := MinSize(L.Child(L.Down(x)), dim, extras); Same

  | N.hexpand, N.vexpand:
    y := MinSize(L.Child(L.Down(x)), dim, extras); Same;
    (* its index, for expanding later; not linked to x, since
       Constrained would find it going up *)
    IF dim = rowm THEN z := Index(N.expandInd, x, extras) END

  | N.endHeader, N.clearHeader:
    (* these have a dummy child for threads to attach to *)
    N.SetSize(x, dim, 0, 0);
    N.SetSize(L.Child(L.Down(x)), dim, 0, 0)

  | N.beginHeader, N.setHeader:
    (* there are several copies of each header *)
    link := L.NextDown(L.Down(x));
    WHILE link # x DO
      catchExtras := L.New(N.acat);
      y := MinSize(L.Child(link), dim, catchExtras);
      IF L.Down(catchExtras) # catchExtras THEN
        (* headers cannot hold what makes extras *)
        z := L.Child(L.Down(catchExtras));
        N.GetPos(x, p);
        D.Begin(12, 16, "%s contains object of illegal type: %s", D.fatal, p);
        Image(x.kind); IndexType(z); D.End
      END;
      L.DisposeObject(catchExtras);
      Same;
      link := L.NextDown(link)
    END

  | N.plainGraphic, N.graphic, N.linkSource, N.linkDest, N.linkDestNull,
    N.linkUrl:
    y := MinSize(L.Child(L.LastDown(x)), dim, extras); Same

  | N.hcover, N.vcover:
    (* 0 in the direction it covers *)
    y := MinSize(L.Child(L.Down(x)), dim, extras);
    IF (dim = colm) = (x.kind = N.hcover) THEN N.SetSize(x, dim, 0, 0)
    ELSE Same
    END;
    (* its index, for its size later; not linked to x, as for @Expand *)
    IF dim = rowm THEN z := Index(N.coverInd, x, extras) END

  | N.hmirror, N.vmirror:
    y := MinSize(L.Child(L.Down(x)), dim, extras);
    IF (dim = colm) = (x.kind = N.hmirror) THEN
      N.SetSize(x, dim, N.Fwd(y, dim), N.Back(y, dim))
    ELSE Same
    END

  | N.hscale, N.vscale:
    y := MinSize(L.Child(L.Down(x)), dim, extras);
    IF (dim = colm) = (x.kind = N.hscale) THEN N.SetSize(x, dim, 0, 0)
    ELSE Same
    END

  | N.rotate:
    o := x(N.Object);
    y := L.Child(L.Down(x));
    IF dim = colm THEN
      y := MinSize(y, colm, extras);
      o.whereto := L.New(N.acat);
      y := MinSize(y, rowm, o.whereto);
      C.RotateSize(xcb, xcf, xrb, xrf, y, o.constraint.sparec);
      N.SetSize(x, colm, xcb, xcf); N.SetSize(x, rowm, xrb, xrf)
    ELSE
      L.TransferLinks(L.Down(o.whereto), o.whereto, extras);
      L.Dispose(o.whereto)
    END

  | N.scale:
    o := x(N.Object);
    y := MinSize(L.Child(L.Down(x)), dim, extras);
    IF dim = colm THEN
      N.SetSize(x, dim, Quot(N.Back(y, dim) * o.constraint.bc, N.sf),
        Quot(N.Fwd(y, dim) * o.constraint.bc, N.sf));
      IF o.constraint.bc = 0 THEN
        (* a factor Lout is to find *)
        z := Index(N.scaleInd, x, extras);
        o.vertSized := FALSE
      END
    ELSE
      N.SetSize(x, dim, Quot(N.Back(y, dim) * o.constraint.fc, N.sf),
        Quot(N.Fwd(y, dim) * o.constraint.fc, N.sf));
      o.vertSized := TRUE
    END

  | N.kernShrink:
    y := MinSize(L.Child(L.LastDown(x)), dim, extras); Same;
    IF dim = colm THEN SizeKernShrink(x) END

  | N.wide:
    o := x(N.Object);
    y := MinSize(L.Child(L.Down(x)), dim, extras);
    IF dim = colm THEN
      y := B.BreakObject(y, o.constraint);
      ASSERT(N.FitsConstraint(N.Back(y, dim), N.Fwd(y, dim), o.constraint),
        broken);
      Same;
      C.EnlargeToConstraint(o.back[dim], o.fwd[dim], o.constraint)
    ELSE Same
    END

  | N.high:
    o := x(N.Object);
    y := MinSize(L.Child(L.Down(x)), dim, extras);
    IF dim = rowm THEN
      IF ~N.FitsConstraint(N.Back(y, dim), N.Fwd(y, dim), o.constraint) THEN
        D.Begin(12, 1, "forced to enlarge %s from %s to %s", D.warn, o.pos);
        D.S(K.high); Len(o.constraint.bfc); Len(N.Size(y, dim)); D.End;
        N.SetConstraint(o.constraint, max, N.Size(y, dim), max)
      END;
      Same;
      C.EnlargeToConstraint(o.back[dim], o.fwd[dim], o.constraint)
    ELSE Same
    END

  | N.hshift, N.vshift:
    y := MinSize(L.Child(L.Down(x)), dim, extras);
    IF (dim = colm) = (x.kind = N.hshift) THEN
      f := C.FindShift(x, y, dim);
      N.SetSize(x, dim, Min(max, Max(0, N.Back(y, dim) + f)),
        Min(max, Max(0, N.Fwd(y, dim) - f)))
    ELSE Same
    END

  | N.split:
    y := MinSize(L.Child(L.DownDim(x, dim)), dim, extras); Same

  | N.acat, N.hcat, N.vcat:
    IF (x.kind = N.acat) & (x(N.Object).saveStyle.fillStyle = N.fillOff) THEN
      x := Unfilled(x)
    END;
    IF (dim = rowm) = (x.kind = N.vcat) THEN SizeCatParallel(x, dim, extras)
    ELSE SizeCatPerp(x, dim, extras)
    END

  | N.colThr:
    ASSERT(dim = colm, broken);
    IF x(N.Item).thrState = N.notSized THEN SizeThread(x, dim, extras) END

  | N.rowThr:
    ASSERT(dim = rowm, broken);
    IF x(N.Item).thrState = N.notSized THEN SizeThread(x, dim, extras) END

  | N.incgraphic, N.sincgraphic:
    (* the size of the bounding box in its file *)
    IF dim = colm THEN
      y := L.Child(L.Down(x));
      ok := H.IncGraphicBBox(x, y);
      x(N.Item).incgraphicOk := ok;
      b := Min(max, Max(0, (N.Fwd(y, colm) - N.Back(y, colm)) * N.pt));
      N.SetSize(x, colm, b DIV 2, b DIV 2);
      b := Min(max, Max(0, (N.Fwd(y, rowm) - N.Back(y, rowm)) * N.pt));
      N.SetSize(x, rowm, b DIV 2, b DIV 2)
    END
  END;

  ASSERT(N.Back(x, dim) >= 0, broken);
  ASSERT(N.Fwd(x, dim) >= 0, broken);
  RETURN x
END MinSize;

END LoutSize.
