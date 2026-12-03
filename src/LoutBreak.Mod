MODULE LoutBreak;
(* LoutBreak: breaking objects to fit their constraints across.

   BreakObject(x, c) makes x, already sized across, fit the constraint
   c across: it fills paragraphs (LoutFill), breaks the columns of
   tables and the groups of vertical catenations, and scales, or else
   deletes, what cannot be broken. Each object's size across is set
   again as it is broken.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z13.c
   (BreakJoinedGroup, BreakVcat, BreakTable, BreakObject).

   As in the C, BreakTable keeps its flag for a component that has
   been broken in the component's back(y, ROWM), which is unused
   before the sizes down are found.

   Where polout differs from the C, fixing its bugs (PLAN.md, Phase 6):
   - @HShift's child, broken, is the object BreakObject returns, where
     the C kept the old one, which breaking may have disposed of
     (bug 43);
   - the ACAT made for a word with hyphenation has the style's fields
     the C does not set (outdent, nobreakfirst, nobreaklast, margin
     kerning and the rest) as zero and FALSE, where the C left them as
     whatever memory held, and so does the empty word that replaces
     what is deleted (bug 44).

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
  C := LoutConstraints, Fill := LoutFill, LoutLibc;

CONST
  broken = 105;  (* halt: as LoutList's *)
  max = N.maxFullLength;
  colm = N.colm; rowm = N.rowm;

TYPE Node = N.Node;

PROCEDURE ^ BreakObject*(x: Node; VAR c: N.Constraint): Node;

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

(* BreakTable's broken(y): only sized objects get the flag; the others
   are indefinite, which are taken as broken from the start *)
PROCEDURE IsBroken(y: Node): BOOLEAN;
BEGIN RETURN ~(y IS N.Sized) OR (y(N.Sized).back[rowm] # 0)
END IsBroken;

PROCEDURE SetBroken(y: Node; b: BOOLEAN);
  VAR s: N.Sized;
BEGIN
  IF y IS N.Sized THEN
    s := y(N.Sized);
    IF b THEN s.back[rowm] := 1 ELSE s.back[rowm] := 0 END
  END
END SetBroken;

(* Len(len): a length as an argument of the message being built *)
PROCEDURE Len(len: INTEGER);
  VAR b: LS.Buffer;
BEGIN LS.Clear(b); G.EchoLength(b, len); D.S(b.s^)
END Len;

(* x replaced by an empty word of size 0 across, which is returned *)
PROCEDURE Empty(x: Node): Node;
  VAR y: N.Word; p: D.Pos;
BEGIN
  N.GetPos(x, p);
  y := L.MakeWord(N.word, "", p);
  N.SetSize(y, colm, 0, 0);
  L.ReplaceNode(y, x);
  L.DisposeObject(x);
  RETURN y
END Empty;

(* BreakJoinedGroup(start, stop, m, c, resBack, resFwd): breaks the
   group of components of a VCAT from Child(start) to Child(stop),
   both included, m, the widest, first *)
PROCEDURE BreakJoinedGroup(start, stop, m: Node; VAR c: N.Constraint;
                           VAR resBack, resFwd: INTEGER);
  VAR y, link: Node; b, f, sb, sf: INTEGER; yc: N.Constraint; p: D.Pos;
BEGIN
  (* a constraint that suits each component *)
  y := NIL; sb := 0; sf := 0;
  link := start;
  WHILE link # L.NextDown(stop) DO
    y := L.Child(link);
    IF N.IsDefinite(y.kind) THEN
      sb := Max(sb, N.Back(y, colm)); sf := Max(sf, N.Fwd(y, colm))
    END;
    link := L.NextDown(link)
  END;
  (* one that will take objects of size (sb, 0), unless sb is too wide
     anyway *)
  IF sb <= c.bc THEN b := sb ELSE b := 0 END;
  f := 0;
  N.SetConstraint(yc, Min(c.bc, c.bfc - f), c.bfc, Min(c.fc, c.bfc - b));

  (* applied to each component in turn, m first, narrowed by each *)
  IF m # NIL THEN
    m := BreakObject(m, yc);
    b := N.Back(m, colm); f := N.Fwd(m, colm);
    N.SetConstraint(yc, Min(yc.bc, yc.bfc - f), yc.bfc, Min(yc.fc, yc.bfc - b))
  ELSE b := 0; f := 0
  END;
  link := start;
  WHILE link # L.NextDown(stop) DO
    y := L.Child(link);
    IF N.IsDefinite(y.kind) & (y # m) THEN
      y := BreakObject(y, yc);
      b := Max(b, N.Back(y, colm)); f := Max(f, N.Fwd(y, colm));
      N.SetConstraint(yc, Min(yc.bc, yc.bfc - f), yc.bfc,
        Min(yc.fc, yc.bfc - b))
    END;
    link := L.NextDown(link)
  END;
  IF ~N.FitsConstraint(b, f, c) THEN
    IF m # NIL THEN N.GetPos(m, p)
    ELSIF y # NIL THEN N.GetPos(y, p)
    ELSE p := D.none
    END;
    D.Error(13, 1, "failed to break column to fit into its available space",
      D.warn, p)
  END;
  resBack := b; resFwd := f
END BreakJoinedGroup;

(* BreakVcat(x, c): breaks VCAT x to fit c, each group of components
   between unjoined gaps (//) on its own *)
PROCEDURE BreakVcat(x: Node; VAR c: N.Constraint): Node;
  VAR y, link, startGroup, m: Node; gp: N.GapObj; b, f, dbleFwd: INTEGER;
    tc: N.Constraint; dbleFound: BOOLEAN;
BEGIN
  ASSERT(L.Down(x) # x, broken);
  N.SetConstraint(tc, max, Min(c.bfc, c.fc), max);
  dbleFound := FALSE; dbleFwd := 0; startGroup := NIL; m := NIL;
  b := 0; f := 0;
  link := L.Down(x);
  WHILE link # x DO
    y := L.Child(link);
    IF N.IsIndex(y.kind) THEN (* skipped *)
    ELSIF y.kind = N.gapObj THEN
      ASSERT(startGroup # NIL, broken);
      gp := Gap(y);
      IF ~gp.gap.join THEN
        (* the end of a group: break it *)
        IF ~N.FitsConstraint(b, f, tc) THEN
          BreakJoinedGroup(startGroup, link, m, tc, b, f)
        END;
        dbleFound := TRUE;
        dbleFwd := Max(dbleFwd, b + f);
        startGroup := NIL
      END
    ELSIF startGroup = NIL THEN
      (* the start of a group *)
      b := N.Back(y, colm); f := N.Fwd(y, colm);
      startGroup := link; m := y
    ELSE
      b := Max(b, N.Back(y, colm)); f := Max(f, N.Fwd(y, colm));
      IF N.Fwd(y, colm) > N.Fwd(m, colm) THEN m := y END
    END;
    link := L.NextDown(link)
  END;
  ASSERT(startGroup # NIL, broken);

  IF dbleFound THEN
    (* the last group, of several *)
    IF ~N.FitsConstraint(b, f, tc) THEN
      BreakJoinedGroup(startGroup, L.LastDown(x), m, tc, b, f)
    END;
    dbleFwd := Max(dbleFwd, b + f);
    N.SetSize(x, colm, 0, Min(max, dbleFwd))
  ELSE
    (* the only group *)
    BreakJoinedGroup(startGroup, L.LastDown(x), m, c, b, f);
    N.SetSize(x, colm, b, f)
  END;
  RETURN x
END BreakVcat;

(* BreakTable(x, c): breaks HCAT x to fit c, its narrowest unbroken
   column first, each column given the constraint that will, if it
   can, leave narrow columns unbroken, break the others to the same
   width, and use all the space there is.

   bcount and fcount are the numbers of unbroken components before the
   mark and on or after it, bwidth and fwidth what back(x) and fwd(x)
   would be were every unbroken component of size (0, 0). *)
PROCEDURE BreakTable(x: Node; VAR c: N.Constraint): Node;
  VAR bwidth, fwidth, bcount, fcount: INTEGER;
    mlink, my: Node;    (* the narrowest unbroken component *)
    ratm: BOOLEAN;      (* TRUE when a mark follows my *)
    mside: INTEGER;     (* the side of the mark my is on *)
    msize: INTEGER;
    mc: N.Constraint;   (* the constraint for my *)
    pg, precDef, sg, succDef: Node;  (* my's neighbours and their gaps *)
    pdExtra, sdExtra: INTEGER;  (* the space free on each side of my *)
    avColsize: INTEGER; (* the width of each unbroken component, were
                           they all equal *)
    fwdMax, backMax: INTEGER;
    colSize, prevColSize: INTEGER;
    beffect, feffect: INTEGER;  (* how bwidth and fwidth grow as my is
                                   broken *)
    link, y, prev, g: Node; gp: N.GapObj; tmp, tmp2: INTEGER;
BEGIN
  bcount := 0; fcount := 0; bwidth := 0; fwidth := 0; prev := NIL;
  prevColSize := 0; colSize := 0; mlink := NIL; ratm := FALSE;
  y := L.Child(L.Down(x));
  ASSERT((y.kind # N.gapObj) & ~N.IsIndex(y.kind), broken);
  SetBroken(y, N.IsIndefinite(y.kind));
  IF ~IsBroken(y) THEN prev := y; fcount := 1 END;

  link := L.NextDown(L.Down(x));
  WHILE link # x DO
    (* the next gap g and the child y after it *)
    g := L.Child(link);
    ASSERT(g.kind = N.gapObj, broken);
    ASSERT(L.NextDown(link) # x, broken);
    y := L.Child(L.NextDown(link));
    ASSERT((y.kind # N.gapObj) & ~N.IsIndex(y.kind), broken);
    SetBroken(y, N.IsIndefinite(y.kind));
    IF ~IsBroken(y) THEN
      gp := Gap(g);
      IF prev = NIL THEN fcount := 1
      ELSIF gp.gap.mark THEN
        INC(bcount, fcount);
        INC(bwidth, fwidth + G.MinGap(0, 0, 0, gp.gap));
        fcount := 1; fwidth := 0
      ELSE
        INC(fwidth, G.MinGap(0, 0, 0, gp.gap));
        INC(fcount)
      END;
      prev := y
    END;
    link := L.NextDown(L.NextDown(link))
  END;

  (* if the gaps alone are too wide, they all go *)
  IF ~N.FitsConstraint(bwidth, fwidth, c) THEN
    D.Error(13, 2, "reducing column gaps to 0i (object is too wide)",
      D.warn, x(N.Item).pos);
    link := L.Down(x);
    WHILE link # x DO
      g := L.Child(link);
      IF g.kind = N.gapObj THEN
        gp := Gap(g);
        N.SetGap(gp.gap, gp.gap.nobreak, gp.gap.mark, gp.gap.join,
          N.fixedUnit, N.edgeMode, 0)
      END;
      link := L.NextDown(link)
    END;
    bwidth := 0; fwidth := 0
  END;

  (* each column, narrowest first *)
  WHILE (bcount + fcount > 0) & N.FitsConstraint(bwidth, fwidth, c) DO
    (* the narrowest unbroken component; size(x) is above them all *)
    my := NIL; msize := N.Size(x, colm);
    link := L.Down(x);
    LOOP
      y := L.Child(link);
      ASSERT(y.kind # N.gapObj, broken);
      IF ~IsBroken(y) & ((N.Size(y, colm) < msize) OR (my = NIL)) THEN
        msize := N.Size(y, colm);
        my := y; mlink := link;
        ratm := FALSE
      END;
      link := L.NextDown(link);
      IF link = x THEN EXIT END;
      g := L.Child(link);
      ASSERT(g.kind = N.gapObj, broken);
      gp := Gap(g);
      IF gp.gap.mark THEN ratm := TRUE END;
      link := L.NextDown(link)
    END;

    (* its neighbours, and the space free beside it *)
    C.SetNeighbours(mlink, ratm, pg, precDef, sg, succDef, mside);
    IF pg = NIL THEN pdExtra := 0
    ELSE
      IF IsBroken(precDef) THEN tmp := N.Fwd(precDef, colm) ELSE tmp := 0 END;
      gp := Gap(pg);
      pdExtra := G.ExtraGap(tmp, 0, gp.gap, G.back)
    END;
    IF sg = NIL THEN sdExtra := 0
    ELSE
      IF IsBroken(succDef) THEN tmp := N.Back(succDef, colm) ELSE tmp := 0 END;
      gp := Gap(sg);
      sdExtra := G.ExtraGap(0, tmp, gp.gap, G.fwd)
    END;

    (* the constraint for my; a column a little wider than the last,
       by less than a point, is made as wide as the last *)
    avColsize := Quot(c.bfc - bwidth - fwidth, bcount + fcount);
    CASE mside OF
    | N.back:
      backMax := Min(c.bc, bwidth + avColsize * bcount);
      colSize := Quot(backMax - bwidth, bcount);
      IF (colSize > prevColSize) & (colSize - prevColSize < N.pt) THEN
        colSize := prevColSize
      END;
      N.SetConstraint(mc, Min(max, colSize + pdExtra),
        Min(max, colSize + pdExtra + sdExtra), Min(max, colSize + sdExtra))
    | N.on:
      fwdMax := Min(c.fc, fwidth + avColsize * fcount);
      colSize := Quot(fwdMax - fwidth, fcount);
      IF (colSize > prevColSize) & (colSize - prevColSize < N.pt) THEN
        colSize := prevColSize
      END;
      N.SetConstraint(mc, Min(max, pdExtra + N.Back(my, colm)),
        Min(max, pdExtra + N.Back(my, colm) + colSize + sdExtra),
        Min(max, colSize + sdExtra))
    | N.fwd:
      fwdMax := Min(c.fc, fwidth + avColsize * fcount);
      colSize := Quot(fwdMax - fwidth, fcount);
      IF (colSize > prevColSize) & (colSize - prevColSize < N.pt) THEN
        colSize := prevColSize
      END;
      N.SetConstraint(mc, Min(max, colSize + pdExtra),
        Min(max, colSize + pdExtra + sdExtra), Min(max, colSize + sdExtra))
    END;
    prevColSize := colSize;

    (* break my, and take it *)
    my := BreakObject(my, mc); SetBroken(my, TRUE);

    (* how that widens bwidth and fwidth *)
    IF pg # NIL THEN
      gp := Gap(pg);
      IF IsBroken(precDef) THEN tmp := N.Fwd(precDef, colm) ELSE tmp := 0 END;
      beffect := G.MinGap(tmp, N.Back(my, colm), N.Fwd(my, colm), gp.gap)
        - G.MinGap(tmp, 0, 0, gp.gap)
    ELSE beffect := N.Back(my, colm)
    END;
    IF sg # NIL THEN
      gp := Gap(sg);
      IF IsBroken(succDef) THEN
        tmp := N.Back(succDef, colm); tmp2 := N.Fwd(succDef, colm)
      ELSE tmp := 0; tmp2 := 0
      END;
      feffect := G.MinGap(N.Fwd(my, colm), tmp, tmp2, gp.gap)
        - G.MinGap(0, tmp, tmp2, gp.gap)
    ELSE feffect := N.Fwd(my, colm)
    END;

    CASE mside OF
    | N.back: INC(bwidth, beffect + feffect); DEC(bcount)
    | N.on: INC(bwidth, beffect); INC(fwidth, feffect); DEC(fcount)
    | N.fwd: INC(fwidth, beffect + feffect); DEC(fcount)
    END
  END;

  N.SetSize(x, colm, bwidth, fwidth);
  RETURN x
END BreakTable;

(* Scaled(x, c): whether x, too wide for c, has been put in a @Scale
   that shrinks it to fit; the back end must be able to scale *)
PROCEDURE Scaled(x: Node; VAR c: N.Constraint): BOOLEAN;
BEGIN RETURN H.scaleAvail & C.InsertScale(x, c)
END Scaled;

(* the factor of the @Scale InsertScale has put above x *)
PROCEDURE Factor(x: Node);
  VAR p: Node;
BEGIN
  p := L.Parent(L.Up(x));
  D.R(p(N.Object).constraint.bc / N.sf)
END Factor;

(* the ACAT that a word with hyphenation, too wide, is put in to be
   filled; its style has to make up a line gap *)
PROCEDURE HyphAcat(x: Node): Node;
  VAR w: N.Word; y: N.Object;
BEGIN
  w := x(N.Word);
  y := L.NewObject(N.acat);
  y.pos := w.pos;
  y.back := w.back; y.fwd := w.fwd;
  N.SetGap(y.saveStyle.lineGap, FALSE, FALSE, FALSE, N.fixedUnit,
    N.markMode, LoutLibc.Int(1.1D0 * F.Size(w.wordFont, w)));
  N.SetGap(y.saveStyle.spaceGap, FALSE, FALSE, TRUE, N.fixedUnit,
    N.edgeMode, 0);
  y.saveStyle.hyphStyle := N.hyphOn;
  y.saveStyle.fillStyle := N.fillOn;
  y.saveStyle.displayStyle := N.displayLeft;
  y.saveStyle.smallCaps := N.smallCapsOff;
  y.saveStyle.font := w.wordFont;
  y.saveStyle.colour := w.wordColour;
  y.saveStyle.underlineColour := w.wordUnderlineColour;
  y.saveStyle.texture := w.wordTexture;
  y.saveStyle.outline := w.wordOutline;
  y.saveStyle.language := w.wordLanguage;
  y.saveStyle.baselinemark := w.wordBaselinemark;
  y.saveStyle.strut := w.wordStrut;
  y.saveStyle.ligatures := w.wordLigatures;
  L.ReplaceNode(y, x);
  L.Link(y, x);
  RETURN y
END HyphAcat;

(* BreakObject(x, c): x, broken so that it fits c across; what is
   returned replaces x, and may be x *)
PROCEDURE BreakObject*(x: Node; VAR c: N.Constraint): Node;
  VAR link, y, rpos: Node; yc: N.Constraint; f, sz: INTEGER;
    junk, done: BOOLEAN; gp: N.GapObj; o: N.Object; p: D.Pos;
BEGIN
  (* a negative constraint (never, really) gets an empty object *)
  IF ~((c.bc >= 0) & (c.bfc >= 0) & (c.fc >= 0)) THEN
    D.Begin(13, 11,
      "replacing with empty object: negative size constraint %s,%s,%s",
      D.warn, x(N.Item).pos);
    Len(c.bc); Len(c.bfc); Len(c.fc); D.End;
    RETURN Empty(x)
  END;

  (* nothing to do if it fits *)
  IF N.FitsConstraint(N.Back(x, colm), N.Fwd(x, colm), c) THEN RETURN x END;

  CASE x.kind OF
  | N.rotate:
    IF Scaled(x, c) THEN
      D.Begin(13, 3, "%s object scaled horizontally by factor %.2f (too wide)",
        D.warn, x(N.Item).pos);
      D.S(K.rotate); Factor(x); D.End;
      x := L.Parent(L.Up(x))
    ELSE
      D.Begin(13, 4, "%s deleted (too wide; cannot break %s)",
        D.warn, x(N.Item).pos);
      D.S(K.rotate); D.S(K.rotate); D.End;
      x := Empty(x)
    END

  | N.scale:
    o := x(N.Object);
    C.InvScaleConstraint(yc, o.constraint.bc, c);
    y := BreakObject(L.Child(L.Down(x)), yc);
    N.SetSize(x, colm, Quot(N.Back(y, colm) * o.constraint.bc, N.sf),
      Quot(N.Fwd(y, colm) * o.constraint.bc, N.sf))

  | N.kernShrink:
    (* not really accurate, the C says, but there you go *)
    y := BreakObject(L.Child(L.LastDown(x)), c);
    N.SetSize(x, colm, N.Back(y, colm), N.Fwd(y, colm))

  | N.word, N.qword:
    IF x(N.Word).wordHyph THEN
      (* fill it, in an ACAT of its size *)
      x := BreakObject(HyphAcat(x), c)
    ELSIF Scaled(x, c) THEN
      D.Begin(13, 5, "word %s scaled horizontally by factor %.2f (too wide)",
        D.warn, x(N.Item).pos);
      D.S(x(N.Word).text^); Factor(x); D.End;
      x := L.Parent(L.Up(x))
    ELSE
      D.Begin(13, 6, "word %s deleted (too wide)", D.warn, x(N.Item).pos);
      D.S(x(N.Word).text^); D.End;
      x := Empty(x)
    END

  | N.wide:
    o := x(N.Object);
    C.MinConstraint(o.constraint, c);
    y := BreakObject(L.Child(L.Down(x)), o.constraint);
    o.back[colm] := N.Back(y, colm); o.fwd[colm] := N.Fwd(y, colm);
    C.EnlargeToConstraint(o.back[colm], o.fwd[colm], o.constraint)

  | N.incgraphic, N.sincgraphic:
    IF Scaled(x, c) THEN
      D.Begin(13, 7, "%s scaled horizontally by factor %.2f (too wide)",
        D.warn, x(N.Item).pos);
      IF x.kind = N.incgraphic THEN D.S(K.incgraphic)
      ELSE D.S(K.sincgraphic)
      END;
      Factor(x); D.End;
      x := L.Parent(L.Up(x))
    ELSE
      D.Begin(13, 8, "%s deleted (too wide)", D.warn, x(N.Item).pos);
      IF x.kind = N.incgraphic THEN D.S(K.incgraphic)
      ELSE D.S(K.sincgraphic)
      END;
      D.End;
      x := Empty(x)
    END

  | N.hmirror:
    N.SetConstraint(yc, c.fc, c.bfc, c.bc);
    y := BreakObject(L.Child(L.Down(x)), yc);
    N.SetSize(x, colm, N.Fwd(y, colm), N.Back(y, colm))

  | N.high, N.vmirror, N.vscale, N.vcover, N.vshift, N.hcontract,
    N.vcontract, N.hlimited, N.vlimited, N.hexpand, N.vexpand,
    N.oneCol, N.oneRow, N.hspanner:
    ASSERT(L.Down(x) = L.LastDown(x), broken);
    y := BreakObject(L.Child(L.Down(x)), c);
    N.SetSize(x, colm, N.Back(y, colm), N.Fwd(y, colm))

  | N.background:
    y := BreakObject(L.Child(L.Down(x)), c);
    y := BreakObject(L.Child(L.LastDown(x)), c);
    N.SetSize(x, colm, N.Back(y, colm), N.Fwd(y, colm))

  | N.startHvspan, N.startHspan, N.startVspan, N.hspan, N.vspan:
    (* all of size zero but the last, so this is the last column: a
       spanner claims all there is, its real breaking left for the
       first touch down, when every column it spans has been broken;
       anything else is @OneCol, and is broken *)
    y := L.Child(L.Down(x));
    IF y.kind # N.hspanner THEN
      y := BreakObject(y, c);
      N.SetSize(x, colm, N.Back(y, colm), N.Fwd(y, colm))
    ELSE N.SetSize(x, colm, 0, Min(c.bfc, c.fc))
    END

  | N.hshift:
    y := L.Child(L.Down(x));
    f := C.FindShift(x, y, colm);
    N.SetConstraint(yc, Min(c.bc, c.bfc) - f, c.bfc, Min(c.fc, c.bfc) + f);
    y := BreakObject(y, yc);  (* the C kept the old y (bug 43) *)
    f := C.FindShift(x, y, colm);
    N.SetSize(x, colm, Min(max, Max(0, N.Back(y, colm) + f)),
      Min(max, Max(0, N.Fwd(y, colm) - f)))

  | N.endHeader, N.clearHeader:
    (* of size zero, so not likely to be here *)

  | N.beginHeader, N.setHeader:
    (* there are several copies *)
    link := L.NextDown(L.Down(x));
    WHILE link # x DO
      y := BreakObject(L.Child(link), c);
      N.SetSize(x, colm, N.Back(y, colm), N.Fwd(y, colm));
      link := L.NextDown(link)
    END

  | N.plainGraphic, N.graphic, N.linkSource, N.linkDest, N.linkDestNull,
    N.linkUrl:
    y := BreakObject(L.Child(L.LastDown(x)), c);
    N.SetSize(x, colm, N.Back(y, colm), N.Fwd(y, colm))

  | N.split:
    y := BreakObject(L.Child(L.DownDim(x, colm)), c);
    N.SetSize(x, colm, N.Back(y, colm), N.Fwd(y, colm))

  | N.acat:
    done := FALSE;
    IF N.Back(x, colm) > 0 THEN
      (* the column mark goes to the left edge *)
      sz := N.Size(x, colm);
      N.SetSize(x, colm, 0, Min(max, sz));
      rpos := x;
      link := L.Down(x);
      WHILE link # x DO
        y := L.Child(link);
        IF y.kind = N.gapObj THEN
          gp := Gap(y);
          IF gp.gap.mark THEN gp.gap.mark := FALSE; rpos := y END
        END;
        link := L.NextDown(link)
      END;
      N.GetPos(rpos, p);
      IF N.FitsConstraint(N.Back(x, colm), N.Fwd(x, colm), c) THEN
        D.Error(13, 9, "column mark of unbroken paragraph moved left",
          D.warn, p);
        done := TRUE
      ELSE
        D.Error(13, 10, "column mark of paragraph moved left before breaking",
          D.warn, p)
      END
    END;
    IF ~done THEN
      x := Fill.FillObject(x, c, NIL, TRUE, TRUE, FALSE, junk)
    END

  | N.hcat:
    x := BreakTable(x, c)

  | N.colThr:
    BreakJoinedGroup(L.Down(x), L.LastDown(x), NIL, c, sz, f);
    N.SetSize(x, colm, sz, f)

  | N.vcat:
    x := BreakVcat(x, c)

  ELSE HALT(broken)
  END;
  ASSERT(N.Back(x, colm) >= 0, broken);
  ASSERT(N.Fwd(x, colm) >= 0, broken);
  RETURN x
END BreakObject;

END LoutBreak.
