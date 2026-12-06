MODULE LoutPrint;
(* LoutPrint: the galley printer, FixAndPrintObject, which fixes where
   each part of a page goes, across (COLM) and then down (ROWM), and in
   the second pass has the back end print it.

   The C's FixAndPrintObject returns the object it was given (the code
   that once replaced threads with fixed threads is commented out in
   3.41), so here it is a proper procedure.

   z24's print service is only EightBitToPrintForm, which is
   LoutBackEnd's PrintForm.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z23.c
   (ScaleFactor, FindAdjustIncrement, FixAndPrintObject):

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
  G := LoutGaps, C := LoutConstraints, B := LoutBackEnd, F := LoutFonts,
  LoutLibc;

CONST
  broken = 105;  (* halt: as LoutList's *)
  max = N.maxFullLength;
  colm = N.colm; rowm = N.rowm;
  noSuppress = FALSE; suppressed = TRUE;

TYPE Node = N.Node;

PROCEDURE ^ FixAndPrintObject*(x: Node; xmk, xb, xf, dim: INTEGER;
  suppress: BOOLEAN; pg, count: INTEGER; VAR actualBack, actualFwd: INTEGER);

PROCEDURE Min(a, b: INTEGER): INTEGER;
BEGIN IF a < b THEN RETURN a ELSE RETURN b END
END Min;

PROCEDURE Max(a, b: INTEGER): INTEGER;
BEGIN IF a > b THEN RETURN a ELSE RETURN b END
END Max;

(* the C's division of ints, which truncates where DIV floors; b # 0 *)
PROCEDURE Quot(a, b: INTEGER): INTEGER;
BEGIN
  IF b < 0 THEN a := -a; b := -b END;
  IF a < 0 THEN RETURN -((-a) DIV b) ELSE RETURN a DIV b END
END Quot;

PROCEDURE Obj(x: Node): N.Object;
BEGIN RETURN x(N.Object)
END Obj;

PROCEDURE GapOf(g: Node): N.GapObj;
BEGIN RETURN g(N.GapObj)
END GapOf;

PROCEDURE Back(x: Node; dim: INTEGER): INTEGER;
BEGIN RETURN N.Back(x, dim)
END Back;

PROCEDURE Fwd(x: Node; dim: INTEGER): INTEGER;
BEGIN RETURN N.Fwd(x, dim)
END Fwd;

PROCEDURE Definite(y: Node): BOOLEAN;
BEGIN
  IF y.kind = N.split THEN RETURN L.SplitIsDefinite(y)
  ELSE RETURN N.IsDefinite(y.kind)
  END
END Definite;

(* the face of font fnum, noted as used on this page if it is the
   first use there *)
PROCEDURE NoteFont(fnum: INTEGER);
  VAR f: F.Font;
BEGIN
  f := F.Get(fnum);
  IF f.face.fontPage < F.currPage THEN F.PageUsed(f.face) END
END NoteFont;

(* an argument of a message: a length as EchoLength gives it *)
PROCEDURE Len(len: INTEGER);
  VAR b: LS.Buffer;
BEGIN LS.Clear(b); G.EchoLength(b, len); D.S(b.s^)
END Len;

(* y's LINK_DEST_NULL in direction dim, if it is one or a split
   whose child in dim is one, else NIL: the C looks for LINK_DEST_NULL
   only as itself, but Manifest puts a split above each child of a |
   or / with threads, and in its own direction the split's child is
   the object itself (upstream bug 83, with FixCatAcross) *)
PROCEDURE LDN(y: Node; dim: INTEGER): Node;
  VAR z: Node;
BEGIN
  IF y.kind = N.linkDestNull THEN RETURN y
  ELSIF y.kind = N.split THEN
    z := L.Child(L.DownDim(y, dim));
    IF z.kind = N.linkDestNull THEN RETURN z END
  END;
  RETURN NIL
END LDN;

(* FirstDefiniteLDN and NextDefiniteWithGapLDN: FirstDefinite and
   NextDefiniteWithGap, but each LINK_DEST_NULL passed on the way is
   fixed at ymk *)
PROCEDURE FirstDefiniteLDN(x: Node; VAR link, y: Node; VAR jn: BOOLEAN;
                           ymk, dim: INTEGER; sp: BOOLEAN; pg: INTEGER);
  VAR ab, af: INTEGER;
BEGIN
  jn := TRUE; link := L.Down(x);
  WHILE link # x DO
    y := L.Child(link);
    IF y.kind = N.gapObj THEN jn := jn & y(N.GapObj).gap.join
    ELSIF Definite(y) THEN RETURN
    ELSIF LDN(y, dim) # NIL THEN
      FixAndPrintObject(LDN(y, dim), ymk, 0, 0, dim, sp, pg, 0, ab, af)
    END;
    link := L.NextDown(link)
  END
END FirstDefiniteLDN;

PROCEDURE NextDefiniteWithGapLDN(x: Node; VAR link, y, g: Node;
    VAR jn: BOOLEAN; ymk, dim: INTEGER; sp: BOOLEAN; pg: INTEGER);
  VAR ab, af: INTEGER;
BEGIN
  g := NIL; jn := TRUE; link := L.NextDown(link);
  WHILE link # x DO
    y := L.Child(link);
    IF y.kind = N.gapObj THEN g := y; jn := jn & y(N.GapObj).gap.join
    ELSIF Definite(y) THEN ASSERT(g # NIL, broken); RETURN
    ELSIF LDN(y, dim) # NIL THEN
      FixAndPrintObject(LDN(y, dim), ymk, 0, 0, dim, sp, pg, 0, ab, af)
    END;
    link := L.NextDown(link)
  END
END NextDefiniteWithGapLDN;

(* ScaleFactor(avail, inner): the factor for this scaling, a float, or
   0 if it is impossible *)
PROCEDURE ScaleFactor(avail, inner: INTEGER): REAL;
  VAR r: REAL;
BEGIN
  IF (avail <= 0) OR (inner <= 0) THEN RETURN 0
  ELSE r := avail; r := r / inner; RETURN LoutLibc.Float(r)
  END
END ScaleFactor;

(* FindAdjustIncrement(x, frameSize, dim): how much to widen each
   child of catenation x so that it fills frameSize *)
PROCEDURE FindAdjustIncrement(x: Node; frameSize, dim: INTEGER): INTEGER;
  VAR y, link, prev, g: Node; gaps, inc, mk: INTEGER; jn: BOOLEAN;
    gp: N.GapObj;
BEGIN
  L.FirstDefinite(x, link, prev, jn);
  IF link # x THEN
    gaps := 0;
    mk := Back(prev, dim);
    L.NextDefiniteWithGap(x, link, y, g, jn);
    WHILE link # x DO
      gp := GapOf(g);
      IF (gp.gap.mode = N.tabMode) OR (gp.gap.units = N.availUnit)
         OR (gp.gap.units = N.frameUnit) THEN
        RETURN 0
      END;
      INC(mk, G.ActualGap(Fwd(prev, dim), Back(y, dim), Fwd(y, dim), gp.gap,
        frameSize, mk));
      prev := y; INC(gaps);
      L.NextDefiniteWithGap(x, link, y, g, jn)
    END;
    IF gaps = 0 THEN inc := 0
    ELSE inc := Quot(frameSize - (mk + Fwd(prev, dim)), gaps)
    END
  ELSE inc := 0
  END;
  RETURN inc
END FindAdjustIncrement;

(* the HSPANNER or VSPANNER y's object, fixed once the last of the
   columns or rows it spans has been *)
PROCEDURE FixSpanner(y: Node; xmk, xf, dim, pg: INTEGER);
  VAR z: Node; o: N.Object; yf, ab, af: INTEGER;
BEGIN
  o := Obj(y); INC(o.spannerFixed);
  IF o.spannerFixed = o.spannerCount THEN
    z := L.Child(L.Down(y));
    yf := Max(xmk + xf - o.saveMark, Fwd(z, dim));
    yf := Max(yf, o.constraint.bfc - Back(z, dim));
    FixAndPrintObject(z, o.saveMark, Back(z, dim), yf, dim, FALSE, pg, 1,
      ab, af);
    o.spannerFixed := 0  (* restart, for if it is printed again *)
  END
END FixSpanner;

(* An UNDER_REC: underlining from xstart to xstop in font, colour and
   texture of prev (a word) or of the style of ACAT x, put after prev *)
PROCEDURE UnderRec(x, prev: Node; xstart, xstop: INTEGER;
                   fnt, col, tex: INTEGER);
  VAR u: N.Object;
BEGIN
  u := L.NewObject(N.underRec);
  u.back[colm] := xstart; u.fwd[colm] := xstop;
  u.wordFont := fnt; u.wordUnderlineColour := col; u.wordTexture := tex;
  L.Link(L.NextDown(L.Up(prev)), u)
END UnderRec;

(* The ACAT x across: the line, adjusted, centred or right justified,
   or scaled or deleted when too wide *)
PROCEDURE FixAcatCol(x: Node; xmk, xb, xf, pg, count: INTEGER;
                     VAR actualBack, actualFwd: INTEGER);
  VAR y, link, prev, g, lastBadGap, prnt: Node; jn, willAdjust, adjusting,
    underlining: BOOLEAN; actualSize, adjustIndent, frameSize, backEdge,
    adjustInc, inc, adjustSofar, gaps, gapsSofar, mk, tmp, ab, af: INTEGER;
    uxstart, ufont, ucolour, utexture: INTEGER;
    o: N.Object; gp: N.GapObj; c: N.Constraint; p: D.Pos; r: REAL;

  PROCEDURE StartUnderline;
    VAR w: N.Item;
  BEGIN
    underlining := TRUE;
    IF N.IsWord(prev.kind) THEN
      w := prev(N.Item);
      ufont := w.wordFont; ucolour := w.wordUnderlineColour;
      utexture := w.wordTexture
    ELSE
      ufont := o.saveStyle.font; ucolour := o.saveStyle.underlineColour;
      utexture := o.saveStyle.texture
    END;
    uxstart := mk - Back(prev, colm)
  END StartUnderline;

BEGIN
  o := Obj(x); inc := 0; adjustSofar := 0; gapsSofar := 0;
  ufont := 0; ucolour := 0; utexture := 0; uxstart := 0; adjustInc := 0;

  (* the first pass: the rightmost tab gap, lastBadGap; the number of
     gaps after it of more than zero width, which may be adjusted; and
     the line's size unadjusted, actualSize *)
  L.FirstDefinite(x, link, y, jn);
  IF link = x THEN
    actualBack := Back(x, colm); actualFwd := Fwd(x, colm);
    FirstDefiniteLDN(x, link, y, jn, xmk, colm, noSuppress, pg);
    RETURN  (* no definite children, nothing to print *)
  END;
  lastBadGap := NIL; gaps := 0;
  backEdge := xmk - xb;
  mk := backEdge + Back(y, colm);
  frameSize := xb + xf;
  prev := y;
  L.NextDefiniteWithGap(x, link, y, g, jn);
  WHILE link # x DO
    gp := GapOf(g);
    gp.saveActualGap := G.ActualGap(Fwd(prev, colm), Back(y, colm),
      Fwd(y, colm), gp.gap, frameSize, mk - backEdge);
    INC(mk, gp.saveActualGap);
    IF (gp.gap.mode = N.tabMode) OR (gp.gap.units = N.availUnit)
       OR (gp.gap.units = N.frameUnit) THEN
      lastBadGap := g; gaps := 0
    ELSIF gp.gap.width > 0 THEN INC(gaps)
    END;
    prev := y;
    L.NextDefiniteWithGap(x, link, y, g, jn)
  END;
  actualSize := mk + Fwd(prev, colm) - backEdge;

  IF (actualSize > frameSize) & (gaps = 0) THEN
    (* the paragraph breaker made an overfull line that adjusting cannot
       fix: scale it if possible, else do not print it *)
    N.SetConstraint(c, 0, frameSize, frameSize);
    o.fwd[colm] := actualSize;
    IF B.current.scaleAvail & C.InsertScale(x, c) THEN
      prnt := L.Parent(L.Up(x));
      y := L.Child(L.Down(x));
      IF actualSize - frameSize < 1 * N.pt THEN
        (* probably round-off, and too small to mention *)
      ELSIF (L.Down(x) = L.LastDown(x)) & N.IsWord(y.kind) THEN
        N.GetPos(y, p);
        D.Begin(23, 3, "word %s horizontally scaled by factor %.2f (too wide for %s paragraph)",
          D.warn, p);
        D.S(y(N.Word).text^);
        r := prnt(N.Object).constraint.bc; r := r / N.sf;
        D.R(LoutLibc.Float(r)); Len(frameSize); D.End
      ELSE
        D.Begin(23, 4, "%s object horizontally scaled by factor %.2f (too wide for %s paragraph)",
          D.warn, o.pos);
        Len(N.Size(x, colm));
        r := prnt(N.Object).constraint.bc; r := r / N.sf;
        D.R(LoutLibc.Float(r)); Len(frameSize); D.End
      END;
      FixAndPrintObject(prnt, xmk, Back(prnt, colm), Fwd(prnt, colm), colm,
        noSuppress, pg, count, ab, af)
    ELSE
      IF N.Size(x, colm) <= 0 THEN
        D.Error(23, 5, "oversize object has size 0 or less", D.intern, o.pos)
      END;
      y := L.Child(L.Down(x));
      IF (L.Down(x) = L.LastDown(x)) & N.IsWord(y.kind) THEN
        N.GetPos(y, p);
        D.Begin(23, 6, "word %s deleted (too wide for %s paragraph)",
          D.warn, p);
        D.S(y(N.Word).text^); Len(frameSize); D.End
      ELSE
        D.Begin(23, 7, "%s object deleted (too wide for %s paragraph)",
          D.warn, o.pos);
        Len(N.Size(x, colm)); Len(frameSize); D.End
      END;
      WHILE L.Down(x) # x DO L.DisposeChild(L.Down(x)) END;
      y := L.MakeWord(N.word, "", o.pos);
      L.Link(x, y);
      N.SetSize(y, colm, 0, 0); N.SetSize(y, rowm, 0, 0)
    END
  ELSE
    (* the second pass: centred, right justified, adjusted or left
       justified. An overfull line is adjusted (with negative
       increments: the optimal breaker may shrink gaps); otherwise its
       display style decides; and as in the C, adjustCat is set here. *)
    IF actualSize > frameSize THEN
      ASSERT(gaps > 0, broken);
      o.adjustCat := TRUE; adjustIndent := 0
    ELSE
      CASE o.saveStyle.displayStyle OF
      | N.displayDoAdjust: o.adjustCat := TRUE; adjustIndent := 0
      | N.displayCentre:
        o.adjustCat := FALSE; adjustIndent := Quot(frameSize - actualSize, 2)
      | N.displayRight:
        o.adjustCat := FALSE; adjustIndent := frameSize - actualSize
      ELSE adjustIndent := 0
      END
    END;
    IF o.adjustCat & (gaps > 0) THEN
      willAdjust := TRUE;
      adjustInc := Quot(frameSize - actualSize, gaps);
      inc := Max(adjustInc, 0);
      gapsSofar := 0; adjustSofar := 0
    ELSE willAdjust := FALSE
    END;

    (* the third pass: fix each child *)
    underlining := FALSE;
    adjusting := willAdjust & (lastBadGap = NIL);
    FirstDefiniteLDN(x, link, y, jn, xmk, colm, noSuppress, pg);
    prev := y;
    mk := xmk - o.back[colm] + Back(y, colm) + adjustIndent;
    NextDefiniteWithGapLDN(x, link, y, g, jn, mk, colm, noSuppress, pg);
    WHILE link # x DO
      gp := GapOf(g);
      IF prev(N.Item).underline = N.underOn THEN
        IF ~underlining THEN StartUnderline END;
        IF gp.underline = N.underOff THEN
          UnderRec(x, prev, uxstart, mk + Fwd(prev, colm), ufont, ucolour,
            utexture);
          underlining := FALSE
        END
      END;

      (* prev is not the last, so it can be fixed now *)
      IF adjusting & (gp.gap.width > 0) THEN
        FixAndPrintObject(prev, mk, Back(prev, colm), Fwd(prev, colm) + inc,
          colm, noSuppress, pg, count, ab, af);
        INC(gapsSofar);
        tmp := Quot((frameSize - actualSize) * gapsSofar, gaps);
        INC(mk, gp.saveActualGap + (tmp - adjustSofar));
        adjustSofar := tmp
      ELSE
        FixAndPrintObject(prev, mk, Back(prev, colm), Fwd(prev, colm),
          colm, noSuppress, pg, count, ab, af);
        INC(mk, gp.saveActualGap)
      END;
      prev := y;
      IF ~adjusting & willAdjust & (g = lastBadGap) THEN adjusting := TRUE END;
      NextDefiniteWithGapLDN(x, link, y, g, jn, mk, colm, noSuppress, pg)
    END;

    ASSERT((prev(N.Item).underline = N.underOff)
      OR (prev(N.Item).underline = N.underOn), broken);
    IF prev(N.Item).underline = N.underOn THEN
      IF ~underlining THEN StartUnderline END;
      UnderRec(x, prev, uxstart, mk + Fwd(prev, colm), ufont, ucolour,
        utexture);
      underlining := FALSE
    END;

    (* the last definite child, which must exist *)
    FixAndPrintObject(prev, mk, Back(prev, colm),
      frameSize - (mk - xmk) - o.back[colm], colm, noSuppress, pg, count,
      ab, af)
  END;
  actualBack := xb; actualFwd := xf
END FixAcatCol;

(* The ACAT x down: each child, and the underlining recorded across *)
PROCEDURE FixAcatRow(x: Node; xmk, xb, xf, pg, count: INTEGER);
  VAR link, t, y: Node; u: N.Object; ab, af: INTEGER;
BEGIN
  link := L.Down(x);
  WHILE link # x DO
    y := L.Child(link);
    IF ~N.IsDefinite(y.kind) & (y.kind # N.linkDestNull) THEN
      IF y.kind = N.underRec THEN
        u := Obj(y);
        B.current.PrintUnderline(u.wordFont, u.wordUnderlineColour,
          u.wordTexture, u.back[colm], u.fwd[colm], pg - xmk);
        (* remove it, in case this is printed again *)
        t := link; link := L.PrevDown(link); L.DisposeChild(t)
      END
    ELSE
      FixAndPrintObject(y, xmk, xb, xf, rowm, noSuppress, pg, count, ab, af)
    END;
    link := L.NextDown(link)
  END
END FixAcatRow;

(* A VCAT or HCAT x in its own direction *)
PROCEDURE FixCatAlong(x: Node; xmk, xb, xf, dim: INTEGER; suppress: BOOLEAN;
                      pg, count: INTEGER; VAR actualBack, actualFwd: INTEGER);
  VAR link, prev, y, g: Node; jn: BOOLEAN; gp: N.GapObj; s: N.Sized;
    frameSize, backEdge, inc, mk, ab, af: INTEGER;
BEGIN
  s := x(N.Sized);
  FirstDefiniteLDN(x, link, prev, jn, xmk, dim, noSuppress, pg);
  IF link # x THEN
    (* a 0rt gap first (left justify) becomes 0ie, prev taking up the
       space before it *)
    L.NextDefiniteWithGap(x, link, y, g, jn);  (* not LDN: done again *)
    IF link # x THEN
      gp := GapOf(g);
      IF (gp.gap.mode = N.tabMode) & (gp.gap.units = N.availUnit)
         & (gp.gap.width = 0) THEN
        prev(N.Sized).fwd[dim] := prev(N.Sized).fwd[dim] + xb - s.back[dim];
        s.back[dim] := xb;
        gp.gap.mode := N.edgeMode; gp.gap.units := N.fixedUnit
      END
    END;
    L.FirstDefinite(x, link, prev, jn);  (* not LDN: already done *)

    (* frameSize, the size there is; backEdge, where the first child
       begins; inc, the adjustment; mk, where prev's mark goes *)
    frameSize := s.back[dim] + xf;
    backEdge := xmk - s.back[dim];
    IF x(N.Item).adjustCat & ~suppress THEN
      inc := FindAdjustIncrement(x, frameSize, dim)
    ELSE inc := 0
    END;
    mk := backEdge + Back(prev, dim);

    NextDefiniteWithGapLDN(x, link, y, g, jn, mk, dim, noSuppress, pg);
    WHILE link # x DO
      gp := GapOf(g);
      IF (gp.gap.mode = N.tabMode) & (gp.gap.units = N.availUnit)
         & (gp.gap.width = N.fr) THEN
        (* followed by 1rt: it may print in all the space there is *)
        FixAndPrintObject(prev, mk, Back(prev, dim),
          Max(Fwd(prev, dim), xmk + xf - mk - N.Size(y, dim)), dim,
          noSuppress, pg, count, ab, af)
      ELSE
        FixAndPrintObject(prev, mk, Back(prev, dim), Fwd(prev, dim) + inc,
          dim, noSuppress, pg, count, ab, af)
      END;
      INC(mk, G.ActualGap(af, Back(y, dim), Fwd(y, dim), gp.gap, frameSize,
        mk - backEdge));
      prev := y;
      NextDefiniteWithGapLDN(x, link, y, g, jn, mk, dim, noSuppress, pg)
    END;

    (* the last child, as suppress says *)
    IF suppress THEN
      FixAndPrintObject(prev, mk, Back(prev, dim), Fwd(prev, dim), dim,
        noSuppress, pg, count, ab, af)
    ELSE
      FixAndPrintObject(prev, mk, Back(prev, dim),
        Max(Fwd(prev, dim), xmk + xf - mk), dim, noSuppress, pg, count, ab, af)
    END;
    actualBack := Max(s.back[dim], xb);
    actualFwd := mk + Fwd(prev, dim) - backEdge - actualBack
  ELSE actualBack := xb; actualFwd := xf
  END
END FixCatAlong;

(* A VCAT or HCAT x across its direction: the children in groups,
   each group those joined by gaps that join; each group's widest child
   is fixed first, and the others to match it *)
PROCEDURE FixCatAcross(x: Node; xmk, xb, xf, dim: INTEGER; pg, count: INTEGER;
                       VAR actualBack, actualFwd: INTEGER);
  VAR link, y, g, startGroup, zlink, m, z: Node; jn, dbleFound: BOOLEAN;
    b, f, dlen, ab, af, cnt: INTEGER;

  (* fix the group from startGroup to stop, m its widest *)
  PROCEDURE Group(stop: Node);
  BEGIN
    FixAndPrintObject(m, xmk + b, b, xf - b, dim, noSuppress, pg, count, ab, af);
    b := Back(m, dim); f := Fwd(m, dim);
    zlink := startGroup;
    WHILE zlink # stop DO
      z := L.CountChild(zlink, cnt);
      IF N.IsDefinite(z.kind) & (z # m) THEN
        FixAndPrintObject(z, xmk + b, b, xf - b, dim, suppressed, pg, cnt,
          ab, af);
        b := Max(b, Back(z, dim)); f := Max(f, Fwd(z, dim))
      END;
      zlink := L.NextDown(zlink)
    END;
    dlen := Max(dlen, b + f)
  END Group;

BEGIN
  startGroup := NIL; dbleFound := FALSE; dlen := 0;
  FirstDefiniteLDN(x, link, y, jn, xmk, dim, noSuppress, pg);
  IF link # x THEN
    (* the first group, from the first child: a split before the first
       definite one, of a LINK_DEST_NULL, is printed through its thread
       as those after it are; the C began the group at the first
       definite child, so that @LinkDest @Null first in a | or / was
       never printed in this direction (upstream bug 83) *)
    b := Back(y, dim); f := Fwd(y, dim); m := y;
    startGroup := L.Down(x);
    dbleFound := ~jn;
    NextDefiniteWithGapLDN(x, link, y, g, jn, xmk, dim, noSuppress, pg);
    WHILE link # x DO
      IF ~jn THEN
        (* the group ends before g *)
        Group(link);
        dbleFound := TRUE;
        b := Back(y, dim); f := Fwd(y, dim); m := y;
        startGroup := link
      ELSE
        b := Max(b, Back(y, dim)); f := Max(f, Fwd(y, dim));
        IF Fwd(y, dim) > Fwd(m, dim) THEN m := y END
      END;
      NextDefiniteWithGapLDN(x, link, y, g, jn, xmk, dim, noSuppress, pg)
    END;
    ASSERT(startGroup # NIL, broken);

    IF dbleFound OR ~jn THEN
      Group(x);
      actualBack := 0; actualFwd := dlen
    ELSE
      (* the last and only group *)
      FixAndPrintObject(m, xmk, xb, xf, dim, noSuppress, pg, count, b, f);
      zlink := startGroup;
      WHILE zlink # x DO
        z := L.CountChild(zlink, cnt);
        IF N.IsDefinite(z.kind) & (z # m) THEN
          FixAndPrintObject(z, xmk, xb, xf, dim, suppressed, pg, cnt, ab, af);
          b := Max(b, ab); f := Max(f, af)
        END;
        zlink := L.NextDown(zlink)
      END;
      actualBack := b; actualFwd := f
    END
  END
  (* as in the C, actualBack and actualFwd are not set when x has no
     definite child *)
END FixCatAcross;

(* The plain graphic or graphic x's left parameter: its first and last
   parts if it is a VCAT, else itself and NIL *)
PROCEDURE PrePost(x: Node; VAR pre, post: Node);
  VAR tmp: Node;
BEGIN
  tmp := L.Child(L.Down(x));
  IF tmp.kind = N.vcat THEN
    pre := L.Child(L.Down(tmp)); post := L.Child(L.LastDown(tmp))
  ELSE pre := tmp; post := NIL
  END
END PrePost;

(* FixAndPrintObject(x, xmk, xb, xf, dim, suppress, pg, count,
   actualBack, actualFwd): fixes x in dim so that its mark is at xmk
   and its size is (xb, xf), which is usually at least its own. A
   thread leading out of x may change that, so actualBack and actualFwd
   are set to the size it takes. suppress is TRUE when a neighbouring
   adjustment has been done (@HAdjust and @VAdjust). Across, positions
   are only recorded; down, x is printed. pg is the page's height, for
   the back end's origin, which is at the bottom left where Lout's is
   at the top left. x is child count of its parent (for the threads). *)
PROCEDURE FixAndPrintObject*(x: Node; xmk, xb, xf, dim: INTEGER;
  suppress: BOOLEAN; pg, count: INTEGER; VAR actualBack, actualFwd: INTEGER);
  VAR y, z, thr, link, uplink, pre, post: Node; o: N.Object; w: N.Word;
    s: N.Sized; ymk, yb, yf, f, ab, af, i: INTEGER; sf, sf2: REAL;
    colc, rowc, yc: N.Constraint; be: B.BackEnd; p: D.Pos; t: LS.String;
BEGIN
  be := B.current;
  CASE x.kind OF
  | N.closure, N.nullClos, N.pageLabel, N.cross, N.forceCross:
    actualBack := xb; actualFwd := xf

  | N.startHvspan, N.startHspan, N.startVspan:
    y := L.CountChild(L.DownDim(x, dim), count);
    IF (y.kind = N.hspanner) OR (y.kind = N.vspanner) THEN
      z := L.Child(L.Down(y));
      thr := L.Parent(L.UpDim(x, dim));
      y(N.Object).saveMark := xmk - Back(thr, dim) + Back(z, dim);
      (* fixed now if the first column is also the last *)
      FixSpanner(y, xmk, xf, dim, pg);
      actualBack := Back(x, dim); actualFwd := Fwd(x, dim)
    ELSE
      FixAndPrintObject(y, xmk, xb, xf, dim, suppress, pg, count,
        actualBack, actualFwd)
    END

  | N.hspan, N.vspan:
    (* fixed with the last *)
    IF (dim = colm) = (x.kind = N.hspan) THEN
      y := L.CountChild(L.DownDim(x, dim), count);
      IF (x.kind = N.hspan) & (y.kind # N.hspanner)
          OR (x.kind = N.vspan) & (y.kind # N.vspanner) THEN
        (* out of place, an empty object since MinSize (12.15): the C
           asserts here, ending the run (upstream bug 84) *)
        actualBack := Back(x, dim); actualFwd := Fwd(x, dim)
      ELSE
        IF y(N.Object).spannerFixed + 1 = y(N.Object).spannerCount THEN
          actualBack := Back(x, dim); actualFwd := Fwd(x, dim)
        END;
        FixSpanner(y, xmk, xf, dim, pg)
      END
    END

  | N.word, N.qword:
    w := x(N.Word);
    IF dim = colm THEN
      w.saveMark := xmk;  (* for PrintWord, down *)
      IF w.text[0] # 0X THEN NoteFont(w.wordFont) END
    ELSIF w.text[0] # 0X THEN
      (* if underlined, it is already in an ACAT that underlines it *)
      be.PrintWord(w, w.saveMark, pg - xmk)
    END;
    actualBack := xb; actualFwd := xf

  | N.wide, N.high:
    y := L.CountChild(L.Down(x), count);
    IF (dim = colm) = (x.kind = N.wide) THEN
      yf := x(N.Object).constraint.bfc - Back(y, dim);
      FixAndPrintObject(y, xmk, Back(y, dim), yf, dim, noSuppress, pg, count,
        ab, af);
      actualBack := xb; actualFwd := xf
    ELSE
      FixAndPrintObject(y, xmk, xb, xf, dim, suppress, pg, count,
        actualBack, actualFwd)
    END

  | N.hshift, N.vshift:
    y := L.CountChild(L.Down(x), count);
    IF (dim = colm) = (x.kind = N.hshift) THEN
      f := C.FindShift(x, y, dim);
      ymk := xmk - f;
      yb := Max(0, xb - f);
      yf := Max(0, xf + f);
      FixAndPrintObject(y, ymk, yb, yf, dim, suppress, pg, count, ab, af);
      (* x's size again, as MinSize finds it *)
      f := C.FindShift(x, y, dim);
      actualBack := Min(max, Max(0, ab + f));
      actualFwd := Min(max, Max(0, af - f))
    ELSE
      FixAndPrintObject(y, xmk, xb, xf, dim, suppress, pg, count,
        actualBack, actualFwd)
    END

  | N.hcontract, N.vcontract:
    y := L.CountChild(L.Down(x), count);
    IF (dim = colm) = (x.kind = N.hcontract) THEN
      FixAndPrintObject(y, xmk, Back(y, dim), Fwd(y, dim), dim, noSuppress,
        pg, count, ab, af);
      actualBack := xb; actualFwd := xf
    ELSE
      FixAndPrintObject(y, xmk, xb, xf, dim, suppress, pg, count,
        actualBack, actualFwd)
    END

  | N.oneCol, N.oneRow, N.hlimited, N.vlimited, N.hexpand, N.vexpand:
    y := L.CountChild(L.Down(x), count);
    IF (dim = colm) = ((x.kind = N.oneCol) OR (x.kind = N.hexpand)) THEN
      FixAndPrintObject(y, xmk, xb, xf, dim, noSuppress, pg, count, ab, af);
      actualBack := xb; actualFwd := xf
    ELSE
      FixAndPrintObject(y, xmk, xb, xf, dim, suppress, pg, count,
        actualBack, actualFwd)
    END

  | N.hmirror:
    IF be.mirrorAvail THEN
      y := L.CountChild(L.Down(x), count);
      IF dim = colm THEN
        x(N.Object).saveMark := xmk;
        FixAndPrintObject(y, 0, Back(y, colm), Fwd(y, colm), dim, noSuppress,
          pg, count, ab, af)
      ELSE
        be.SaveGraphicState(y);
        be.CoordTranslate(x(N.Object).saveMark, pg - xmk);
        be.CoordHMirror;
        FixAndPrintObject(y, 0, Back(y, rowm), Fwd(y, rowm), dim, noSuppress,
          0, count, ab, af);
        be.RestoreGraphicState
      END
    END;
    actualBack := xb; actualFwd := xf

  | N.vmirror:
    IF be.mirrorAvail THEN
      y := L.CountChild(L.Down(x), count);
      IF dim = colm THEN
        FixAndPrintObject(y, xmk, xb, xf, dim, noSuppress, pg, count, ab, af)
      ELSE
        be.SaveGraphicState(y);
        be.CoordTranslate(0, pg - xmk);
        be.CoordVMirror;
        FixAndPrintObject(y, 0, Back(y, rowm), Fwd(y, rowm), dim, noSuppress,
          0, count, ab, af);
        be.RestoreGraphicState
      END
    END;
    actualBack := xb; actualFwd := xf

  | N.vscale:
    y := L.CountChild(L.Down(x), count);
    IF be.scaleAvail THEN
      IF dim = colm THEN
        FixAndPrintObject(y, xmk, xb, xf, dim, noSuppress, pg, count, ab, af)
      ELSE
        sf := ScaleFactor(xb + xf, N.Size(y, rowm));
        IF sf > 0 THEN
          be.SaveGraphicState(y);
          be.CoordTranslate(0,
            pg - (xmk - xb + LoutLibc.FloatInt(Back(y, rowm) * sf)));
          be.CoordScale(1.0, sf);
          FixAndPrintObject(y, 0, Back(y, rowm), Fwd(y, rowm), dim,
            noSuppress, 0, count, ab, af);
          be.RestoreGraphicState
        ELSIF ~N.IsWord(y.kind) OR (y(N.Word).text[0] # 0X) THEN
          D.Error(23, 1, "object deleted (it cannot be scaled vertically)",
            D.warn, x(N.Object).pos)
        END
      END
    END;
    actualBack := xb; actualFwd := xf

  | N.hscale:
    y := L.CountChild(L.Down(x), count);
    o := Obj(x);
    IF be.scaleAvail THEN
      IF dim = colm THEN
        o.saveMark := xmk;
        o.constraint.bc := xb; o.constraint.fc := xf;
        sf := ScaleFactor(xb + xf, N.Size(y, colm));
        IF sf > 0 THEN
          FixAndPrintObject(y, 0, Back(y, colm), Fwd(y, colm), dim,
            noSuppress, pg, count, ab, af)
        ELSIF ~N.IsWord(y.kind) OR (y(N.Word).text[0] # 0X) THEN
          N.GetPos(y, p);
          D.Error(23, 2, "object deleted (it cannot be scaled horizontally)",
            D.warn, p)
        END
      ELSE
        sf := ScaleFactor(o.constraint.bc + o.constraint.fc, N.Size(y, colm));
        IF sf > 0 THEN
          be.SaveGraphicState(y);
          be.CoordTranslate(o.saveMark - o.constraint.bc
            + LoutLibc.FloatInt(Back(y, colm) * sf), 0);
          be.CoordScale(sf, 1.0);
          FixAndPrintObject(y, xmk, xb, xf, dim, noSuppress, pg, count,
            ab, af);
          be.RestoreGraphicState
        END
      END
    END;
    actualBack := xb; actualFwd := xf

  | N.scale:
    y := L.CountChild(L.Down(x), count);
    o := Obj(x);
    IF be.scaleAvail THEN
      IF dim = colm THEN
        ASSERT(o.constraint.bc > 0, broken);
        o.saveMark := xmk;
        yb := Quot(xb * N.sf, o.constraint.bc);
        yf := Quot(xf * N.sf, o.constraint.bc);
        FixAndPrintObject(y, 0, yb, yf, dim, noSuppress, pg, count, ab, af)
      ELSE
        ASSERT(o.constraint.fc > 0, broken);
        yb := Quot(xb * N.sf, o.constraint.fc);
        yf := Quot(xf * N.sf, o.constraint.fc);
        be.SaveGraphicState(y);
        be.CoordTranslate(o.saveMark, pg - xmk);
        sf := o.constraint.bc; sf := sf / N.sf;
        sf2 := o.constraint.fc; sf2 := sf2 / N.sf;
        be.CoordScale(LoutLibc.Float(sf), LoutLibc.Float(sf2));
        FixAndPrintObject(y, 0, yb, yf, dim, noSuppress, 0, count, ab, af);
        be.RestoreGraphicState
      END
    ELSIF (o.constraint.bc = N.sf) & (o.constraint.fc = N.sf) THEN
      FixAndPrintObject(y, xmk, xb, xf, dim, suppress, pg, count, ab, af)
    END;
    actualBack := xb; actualFwd := xf

  | N.kernShrink:
    y := L.CountChild(L.LastDown(x), count);
    IF dim = colm THEN
      FixAndPrintObject(y, xmk, Back(y, dim), Fwd(y, dim), dim, noSuppress,
        pg, count, ab, af);
      actualBack := Back(x, dim); actualFwd := Fwd(x, dim)
    ELSE
      FixAndPrintObject(y, xmk, xb, xf, dim, suppress, pg, count,
        actualBack, actualFwd)
    END

  | N.background:
    (* the size of its second child, but the first is printed too, in
       the same space *)
    y := L.CountChild(L.Down(x), count);
    FixAndPrintObject(y, xmk, xb, xf, dim, suppress, pg, count, ab, af);
    y := L.CountChild(L.LastDown(x), count);
    FixAndPrintObject(y, xmk, xb, xf, dim, suppress, pg, count, ab, af);
    actualBack := Back(x, dim); actualFwd := Fwd(x, dim)

  | N.rotate:
    y := L.CountChild(L.Down(x), count);
    o := Obj(x);
    IF be.rotateAvail THEN
      IF dim = colm THEN
        o.saveMark := xmk;
        N.SetConstraint(colc, o.back[colm], max, o.fwd[colm]);
        N.SetConstraint(rowc, o.back[rowm], max, o.fwd[rowm]);
        C.RotateConstraint(yc, y, o.constraint.sparec, colc, rowc, colm);
        FixAndPrintObject(y, 0, yc.bc, yc.fc, colm, noSuppress, pg, count,
          ab, af)
      ELSE
        be.SaveGraphicState(y);
        be.CoordTranslate(o.saveMark, pg - xmk);
        be.CoordRotate(o.constraint.sparec);
        N.SetConstraint(colc, o.back[colm], max, o.fwd[colm]);
        N.SetConstraint(rowc, o.back[rowm], max, o.fwd[rowm]);
        C.RotateConstraint(yc, y, o.constraint.sparec, colc, rowc, rowm);
        FixAndPrintObject(y, 0, yc.bc, yc.fc, rowm, noSuppress, 0, count,
          ab, af);
        be.RestoreGraphicState
      END
    ELSIF o.constraint.sparec = 0 THEN
      FixAndPrintObject(y, xmk, xb, xf, dim, suppress, pg, count, ab, af)
    END;
    actualBack := xb; actualFwd := xf

  | N.plainGraphic:
    y := L.CountChild(L.LastDown(x), count);
    o := Obj(x);
    IF be.plainGraphicAvail THEN
      IF dim = colm THEN
        o.back[dim] := xb; o.fwd[dim] := xf;  (* NB a change of state *)
        o.saveMark := xmk - o.back[dim];
        FixAndPrintObject(y, xmk, xb, xf, dim, suppress, pg, count, ab, af)
      ELSE
        PrePost(x, pre, post);
        o.back[dim] := xb; o.fwd[dim] := xf;
        be.PrintPlainGraphic(pre, o.saveMark, pg - (xmk - o.back[dim]), x);
        FixAndPrintObject(y, xmk, xb, xf, dim, suppress, pg, count, ab, af);
        IF post # NIL THEN
          be.PrintPlainGraphic(post, o.saveMark, pg - (xmk - o.back[dim]), x)
        END
      END
    ELSE
      FixAndPrintObject(y, xmk, xb, xf, dim, suppress, pg, count, ab, af)
    END;
    actualBack := xb; actualFwd := xf

  | N.graphic:
    y := L.CountChild(L.LastDown(x), count);
    o := Obj(x);
    IF be.graphicAvail THEN
      IF dim = colm THEN
        IF o.saveStyle.font > 0 THEN NoteFont(o.saveStyle.font) END;
        o.back[dim] := xb; o.fwd[dim] := xf;  (* NB a change of state *)
        o.saveMark := xmk - o.back[colm];
        FixAndPrintObject(y, xb, xb, xf, dim, noSuppress, pg, count, ab, af)
      ELSE
        PrePost(x, pre, post);
        o.back[dim] := xb; o.fwd[dim] := xf;
        be.SaveTranslateDefineSave(x, o.saveMark, pg - (xmk + o.fwd[rowm]));
        be.PrintGraphicObject(pre);
        be.RestoreGraphicState;
        FixAndPrintObject(y, xb, xb, xf, dim, noSuppress, xb + xf, count,
          ab, af);
        IF post # NIL THEN be.PrintGraphicObject(post) END;
        be.RestoreGraphicState
      END
    ELSE
      FixAndPrintObject(y, xmk, xb, xf, dim, suppress, pg, count, ab, af)
    END;
    actualBack := xb; actualFwd := xf

  | N.linkSource, N.linkDest, N.linkDestNull, N.linkUrl:
    y := L.CountChild(L.LastDown(x), count);
    o := Obj(x);
    IF dim = colm THEN o.saveMark := xmk
    ELSE
      z := L.Child(L.Down(x));
      CASE x.kind OF
      | N.linkSource:
        be.LinkSource(z, o.saveMark - o.back[colm], (pg - xmk) - xf,
          o.saveMark + o.fwd[colm], (pg - xmk) + xb)
      | N.linkDest, N.linkDestNull:
        IF L.NextDown(L.Down(x)) # L.LastDown(x) THEN
          (* three children: a @Bookmark (LoutManifest, decision 39) *)
          be.Bookmark(z, L.Child(L.NextDown(L.Down(x))),
            o.saveMark - o.back[colm], (pg - xmk) - xf,
            o.saveMark + o.fwd[colm], (pg - xmk) + xb)
        ELSE
          be.LinkDest(z, o.saveMark - o.back[colm], (pg - xmk) - xf,
            o.saveMark + o.fwd[colm], (pg - xmk) + xb)
        END
      | N.linkUrl:
        be.LinkURL(z, o.saveMark - o.back[colm], (pg - xmk) - xf,
          o.saveMark + o.fwd[colm], (pg - xmk) + xb)
      END
    END;
    FixAndPrintObject(y, xmk, xb, xf, dim, noSuppress, pg, count, ab, af);
    actualBack := xb; actualFwd := xf

  | N.incgraphic, N.sincgraphic:
    y := L.CountChild(L.Down(x), count);
    o := Obj(x);
    IF be.incGraphicAvail THEN
      IF dim = colm THEN
        o.saveMark := xmk;
        IF o.incgraphicOk THEN NoteFont(o.saveStyle.font) END
      ELSIF o.incgraphicOk THEN
        be.PrintGraphicInclude(x, o.saveMark, pg - xmk)
      END
    END;
    actualBack := xb; actualFwd := xf

  | N.split:
    link := L.DownDim(x, dim); y := L.CountChild(link, count);
    FixAndPrintObject(y, xmk, Max(Back(y, dim), xb), Max(Fwd(y, dim), xf),
      dim, suppress, pg, count, actualBack, actualFwd)

  | N.vcat, N.hcat:
    IF (x.kind = N.vcat) = (dim = rowm) THEN
      FixCatAlong(x, xmk, xb, xf, dim, suppress, pg, count,
        actualBack, actualFwd)
    ELSE
      FixCatAcross(x, xmk, xb, xf, dim, pg, count, actualBack, actualFwd)
    END

  | N.acat:
    IF dim = colm THEN
      FixAcatCol(x, xmk, xb, xf, pg, count, actualBack, actualFwd)
    ELSE
      FixAcatRow(x, xmk, xb, xf, pg, count);
      actualBack := xb; actualFwd := xf
    END

  | N.colThr, N.rowThr:
    ASSERT((x.kind = N.colThr) = (dim = colm), broken);
    link := L.Down(x); uplink := L.Up(x); i := 1;
    WHILE (link # x) & (uplink # x) & (i < count) DO
      link := L.NextDown(link); uplink := L.NextUp(uplink); INC(i)
    END;
    ASSERT((link # x) & (uplink # x), broken);
    y := L.CountChild(link, count);
    ASSERT(y.kind # N.gapObj, broken);
    s := x(N.Sized);
    IF s.thrState # N.finalSize THEN
      s.back[dim] := xb; s.fwd[dim] := xf;
      s.thrState := N.finalSize
    END;
    FixAndPrintObject(y, xmk, s.back[dim], s.fwd[dim], dim, noSuppress, pg,
      count, ab, af);
    actualBack := xb; actualFwd := xf

  | N.beginHeader, N.endHeader, N.setHeader, N.clearHeader:
    IF dim = colm THEN
      D.Begin(23, 8, "%s symbol ignored (out of place)", D.warn, x(N.Object).pos);
      t := N.Image(x.kind); D.S(t^); D.End
    END
  ELSE HALT(broken)
  END
END FixAndPrintObject;

END LoutPrint.
