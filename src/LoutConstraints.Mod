MODULE LoutConstraints;
(* LoutConstraints: size constraints, and the adjustment of sizes.

   A constraint (bc, bfc, fc) bounds the back, the whole and the
   forward size an object may have where it lies. Constrained works
   one out for an object from the objects that enclose it; the rest of
   z15.c combines, scales, reflects and rotates constraints, and
   InsertScale puts a @Scale above an object too wide for its
   constraint. AdjustSize carries a change in one object's size up to
   the objects enclosing it (z16.c); RotateSize gives the size of a
   rotated object (z34.c).

   The C's float and double arithmetic is kept as it is: RotateSize
   is in double (LONGREAL), and z15.c's angles, sines, cosines and
   scale factors are floats (REAL), each result rounded to a float
   through LoutLibc.Float, so that i386's x87 gives what the C does.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z15.c
   (MinConstraint, SetSizeToMaxForwardConstraint, EnlargeToConstraint,
   ReflectConstraint, ScaleToConstraint, InvScaleConstraint,
   SemiRotateConstraint, RotateConstraint, InsertScale, CatConstrained,
   Constrained; EchoConstraint and DebugConstrained are for the C's
   debugging output only, and are left out), z16.c (FindShift,
   SetNeighbours, CatAdjustSize, AdjustSize) and z34.c (RotateSize):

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

IMPORT MathL, D := LoutDiag, LS := LoutStrings, N := LoutNodes,
  L := LoutList, G := LoutGaps, LoutLibc, LoutSymbols;

CONST
  broken = 105;  (* halt: as LoutList's *)
  max = N.maxFullLength;
  pi = 3.14159265358979323846D0;  (* M_PI *)

TYPE
  Node = N.Node;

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

(* a float result, rounded as the C's is *)
PROCEDURE F(r: REAL): REAL;
BEGIN RETURN LoutLibc.Float(r)
END F;

(* a double stored in a float *)
PROCEDURE ToFloat(d: LONGREAL): REAL;
BEGIN RETURN LoutLibc.Float(SHORT(d))
END ToFloat;

(* the C's find_min(MAX_FULL_LENGTH, r) stored in an int *)
PROCEDURE Clip(r: REAL): INTEGER;
BEGIN
  IF max < r THEN RETURN max ELSE RETURN LoutLibc.FloatInt(r) END
END Clip;

PROCEDURE SetMax(VAR c: N.Constraint);
BEGIN N.SetConstraint(c, max, max, max)
END SetMax;

(* a length, as a message's %s argument *)
PROCEDURE Len(len: INTEGER);
  VAR b: LS.Buffer;
BEGIN
  LS.Clear(b); G.EchoLength(b, len); D.S(b.s^)
END Len;

PROCEDURE IsDef(x: Node): BOOLEAN;
BEGIN
  IF x.kind = N.split THEN RETURN L.SplitIsDefinite(x)
  ELSE RETURN N.IsDefinite(x.kind)
  END
END IsDef;

(* Constraints (z15.c) *)

(* MinConstraint(xc, yc): xc becomes the least of xc and yc *)
PROCEDURE MinConstraint*(VAR xc, yc: N.Constraint);
BEGIN
  xc.bc := Min(xc.bc, yc.bc);
  xc.bfc := Min(xc.bfc, yc.bfc);
  xc.fc := Min(xc.fc, yc.fc)
END MinConstraint;

(* SetSizeToMaxForwardConstraint(b, f, c): the largest b, f within c,
   with f as large as it can be *)
PROCEDURE SetSizeToMaxForwardConstraint*(VAR b, f: INTEGER;
                                         VAR c: N.Constraint);
BEGIN
  f := Min(c.bfc, c.fc);
  b := Min(c.bc, c.bfc - f)
END SetSizeToMaxForwardConstraint;

(* EnlargeToConstraint(b, f, c): f as large as c allows *)
PROCEDURE EnlargeToConstraint*(VAR b, f: INTEGER; VAR c: N.Constraint);
BEGIN f := Min(c.bfc - b, c.fc)
END EnlargeToConstraint;

(* ReflectConstraint(xc, yc): yc with back and forward swapped *)
PROCEDURE ReflectConstraint(VAR xc, yc: N.Constraint);
BEGIN N.SetConstraint(xc, yc.fc, yc.bfc, yc.bc)
END ReflectConstraint;

(* ScaleToConstraint(b, f, c): the scale factor (SF is 1) that makes
   an object of size b, f fit c tightly *)
PROCEDURE ScaleToConstraint*(b, f: INTEGER; VAR c: N.Constraint): INTEGER;
  VAR sf, r: REAL;
BEGIN
  sf := 1.0;
  IF b > 0 THEN r := F(c.bc / b); IF r < sf THEN sf := r END END;
  IF b + f > 0 THEN r := F(c.bfc / (b + f)); IF r < sf THEN sf := r END END;
  IF f > 0 THEN r := F(c.fc / f); IF r < sf THEN sf := r END END;
  RETURN LoutLibc.FloatInt(sf * N.sf)
END ScaleToConstraint;

(* InvScaleConstraint(yc, sf, xc): xc scaled by 1/sf *)
PROCEDURE InvScaleConstraint*(VAR yc: N.Constraint; sf: INTEGER;
                              VAR xc: N.Constraint);
  PROCEDURE Inv(c: INTEGER): INTEGER;
  BEGIN
    IF c = max THEN RETURN max ELSE RETURN Min(max, Quot(c * N.sf, sf)) END
  END Inv;
BEGIN
  ASSERT(sf > 0, broken);
  yc.bc := Inv(xc.bc); yc.bfc := Inv(xc.bfc); yc.fc := Inv(xc.fc)
END InvScaleConstraint;

(* SemiRotateConstraint(xc, u, v, angle, yc): one of the two
   constraints RotateConstraint takes the least of *)
PROCEDURE SemiRotateConstraint(VAR xc: N.Constraint; u, v: INTEGER;
                               angle: REAL; VAR yc: N.Constraint);
  VAR cs, sn: REAL;
BEGIN
  cs := ToFloat(MathL.cos(angle)); sn := ToFloat(MathL.sin(angle));
  IF ABS(cs) < 1.0D-6 THEN SetMax(xc)
  ELSE
    N.SetConstraint(xc,
      Clip(F(F(yc.bc - F(u * sn)) / cs)),
      Clip(F(F(F(yc.bfc - F(u * sn)) - F(v * sn)) / cs)),
      Clip(F(F(yc.fc - F(v * sn)) / cs)))
  END
END SemiRotateConstraint;

(* RotateConstraint(c, y, angle, hc, vc, dim): the constraint, in dim,
   on y in angle @Rotate y, where the @Rotate is constrained by hc
   across and vc down; it depends on y's size in the other dimension *)
PROCEDURE RotateConstraint*(VAR c: N.Constraint; y: Node; angle: INTEGER;
                            VAR hc, vc: N.Constraint; dim: INTEGER);
  VAR c1, c2, c3, dc: N.Constraint; theta, psi: REAL;
BEGIN
  (* the angle in radians, from 0 to 2 pi *)
  theta := ToFloat(angle * 2.0D0 * pi / (N.dg * 360.0D0));
  WHILE theta < 0 DO theta := ToFloat(theta + 2 * pi) END;
  WHILE theta >= 2 * pi DO theta := ToFloat(theta - 2 * pi) END;

  (* the quadrant chooses theta, c1 and c2 *)
  IF theta <= pi / 2.0D0 THEN
    N.CopyConstraint(c1, hc); N.CopyConstraint(c2, vc)
  ELSIF theta <= pi THEN
    theta := ToFloat(theta - pi / 2.0D0);
    ReflectConstraint(c1, vc); N.CopyConstraint(c2, hc)
  ELSIF theta <= 3.0D0 * pi / 2.0D0 THEN
    theta := ToFloat(theta - pi);
    ReflectConstraint(c1, hc); ReflectConstraint(c2, vc)
  ELSE
    theta := ToFloat(theta - 3.0D0 * pi / 2.0D0);
    N.CopyConstraint(c1, vc); ReflectConstraint(c2, hc)
  END;
  psi := ToFloat(pi / 2.0D0 - theta);

  (* the least of the two constraints, rotated *)
  IF dim = N.colm THEN
    SemiRotateConstraint(c, N.Back(y, N.rowm), N.Fwd(y, N.rowm), theta, c1);
    ReflectConstraint(c3, c2);
    SemiRotateConstraint(dc, N.Fwd(y, N.rowm), N.Back(y, N.rowm), psi, c3)
  ELSE
    SemiRotateConstraint(c, N.Back(y, N.colm), N.Fwd(y, N.colm), psi, c1);
    SemiRotateConstraint(dc, N.Fwd(y, N.colm), N.Back(y, N.colm), theta, c2)
  END;
  MinConstraint(c, dc)
END RotateConstraint;

(* InsertScale(x, c): puts a @Scale above x that shrinks it across to
   fit c, unless that needs a factor below 0.2, when it is FALSE *)
PROCEDURE InsertScale*(x: Node; VAR c: N.Constraint): BOOLEAN;
  VAR sf: INTEGER; prnt: N.Object;
BEGIN
  sf := ScaleToConstraint(N.Back(x, N.colm), N.Fwd(x, N.colm), c);
  IF 5 * sf >= N.sf THEN  (* scale_factor >= 0.2 * SF *)
    prnt := L.NewObject(N.scale);
    prnt.underline := x(N.Item).underline;
    prnt.pos := x(N.Item).pos;

    (* the size and scale factor across *)
    prnt.constraint.bc := sf;
    prnt.back[N.colm] := Quot(N.Back(x, N.colm) * sf, N.sf);
    (* the C's ( fwd(x, COLM) * scale_factor ) / SF was slightly too
       small, it says *)
    prnt.fwd[N.colm] := Min(c.bfc - prnt.back[N.colm], c.fc);

    (* and down *)
    prnt.constraint.fc := 1 * N.sf;
    prnt.back[N.rowm] := N.Back(x, N.rowm);
    prnt.fwd[N.rowm] := N.Fwd(x, N.rowm);

    L.ReplaceNode(prnt, x);
    L.Link(prnt, x);
    RETURN TRUE
  ELSE RETURN FALSE
  END
END InsertScale;

(* Shifts and neighbours (z16.c) *)

(* FindShift(x, y, dim): in x = @HShift y or @VShift y, the distance
   from y's mark to x's, negative if y's is after x's *)
PROCEDURE FindShift*(x, y: Node; dim: INTEGER): INTEGER;
  VAR o: N.Object; len, res: INTEGER;
BEGIN
  o := x(N.Object);
  CASE o.shiftGap.units OF
  | N.fixedUnit: len := o.shiftGap.width
  | N.nextUnit: len := Quot(N.Size(y, dim) * o.shiftGap.width, N.fr)
  ELSE HALT(broken)
  END;
  CASE o.shiftType OF
  | N.gapAbs: res := len - N.Back(y, dim)
  | N.gapInc: res := len
  | N.gapDec: res := -len
  ELSE HALT(broken)
  END;
  RETURN res
END FindShift;

(* SetNeighbours(link, ratm, pg, pdef, sg, sdef, side): link is the
   link of a component of a VCAT or the like, and ratm is TRUE if a
   marked component follows it. pg becomes the gap between link and
   the nearest definite object before it, pdef, or NIL if there is
   none; sg and sdef the same after it; side is the side of the mark
   link is on: back, on or fwd.

   As in the C, the search for pg moves link back over the indexes
   that lie between pg and it, and the search for sg starts there. *)
PROCEDURE SetNeighbours*(link: Node; ratm: BOOLEAN; VAR pg, pdef, sg,
                         sdef: Node; VAR side: INTEGER);
  VAR plink, slink: Node;
BEGIN
  pg := NIL;
  plink := L.PrevDown(link);
  WHILE plink.kind = N.link DO
    pdef := L.Child(plink);
    IF IsDef(pdef) THEN
      pg := L.Child(L.PrevDown(link));
      WHILE N.IsIndex(pg.kind) DO
        link := L.PrevDown(link);
        pg := L.Child(L.PrevDown(link))
      END;
      ASSERT(pg.kind = N.gapObj, broken);
      plink := pg  (* leaves the loop: pg is no link *)
    ELSE plink := L.PrevDown(plink)
    END
  END;

  sg := NIL;
  slink := L.NextDown(link);
  WHILE slink.kind = N.link DO
    sdef := L.Child(slink);
    IF IsDef(sdef) THEN
      sg := L.Child(L.PrevDown(slink));
      WHILE N.IsIndex(sg.kind) DO
        slink := L.PrevDown(slink);
        sg := L.Child(L.PrevDown(slink))
      END;
      ASSERT(sg.kind = N.gapObj, broken);
      slink := sg
    ELSE slink := L.NextDown(slink)
    END
  END;

  IF ratm THEN side := N.back
  ELSIF (pg = NIL) OR pg(N.GapObj).gap.mark THEN side := N.on
  ELSE side := N.fwd
  END
END SetNeighbours;

(* Constrained (z15.c) *)

PROCEDURE ^ Constrained*(x: Node; VAR xc: N.Constraint; dim: INTEGER;
                         VAR why: Node);

(* CatConstrained(x, xc, ratm, y, dim, why): Constrained, for x in y,
   a VCAT or the like in dim; ratm is TRUE if a ^ follows x.

   be and fe are how far back(x) and fwd(x) can grow from 0 before y
   grows; past that y grows as they do. backy and fwdy are back(y)
   and fwd(y) as they would be were x definite and of size 0, 0. *)
PROCEDURE CatConstrained(x: Node; VAR xc: N.Constraint; ratm: BOOLEAN;
                         y: Node; dim: INTEGER; VAR why: Node);
  VAR side, backy, fwdy, be, fe, beffect, feffect, seffect,
    tb, tbf, tf, tbc, tbfc, tfc, mxy, myz: INTEGER;
    yc: N.Constraint; link, sg, pg, precDef, sd: Node; gp, gs: N.Gap;
BEGIN
  backy := 0; fwdy := 0;
  Constrained(y, yc, dim, why);
  IF N.Constrained(yc) THEN
    link := L.UpDim(x, dim);
    SetNeighbours(link, ratm, pg, precDef, sg, sd, side);
    IF pg # NIL THEN gp := pg(N.GapObj).gap END;
    IF sg # NIL THEN gs := sg(N.GapObj).gap END;

    (* the room at x that leaves y's size as it is *)
    IF pg = NIL THEN be := 0
    ELSE be := G.ExtraGap(N.Fwd(precDef, dim), 0, gp, G.back)
    END;
    IF sg = NIL THEN fe := 0
    ELSE fe := G.ExtraGap(0, N.Back(sd, dim), gs, G.fwd)
    END;

    IF N.IsIndefinite(x.kind) THEN
      (* two lengths are put in and one taken out *)
      IF pg = NIL THEN beffect := 0
      ELSE beffect := G.MinGap(N.Fwd(precDef, dim), 0, 0, gp)
      END;
      IF sg = NIL THEN feffect := 0
      ELSE feffect := G.MinGap(0, N.Back(sd, dim), N.Fwd(sd, dim), gs)
      END;
      IF pg = NIL THEN
        IF sg = NIL THEN seffect := 0 ELSE seffect := N.Back(sd, dim) END
      ELSIF sg = NIL THEN seffect := N.Fwd(precDef, dim)
      ELSE
        seffect := G.MinGap(N.Fwd(precDef, dim), N.Back(sd, dim),
          N.Fwd(sd, dim), gs)
      END;
      CASE side OF
      | N.back:
        backy := N.Back(y, dim) + beffect + feffect - seffect;
        fwdy := N.Fwd(y, dim)
      | N.on:  (* x must be first: the others are not allowed *)
        backy := 0;
        fwdy := N.Fwd(y, dim) + feffect
      | N.fwd:
        backy := N.Back(y, dim);
        fwdy := N.Fwd(y, dim) + beffect + feffect - seffect
      END
    ELSE
      IF pg = NIL THEN beffect := N.Back(x, dim)
      ELSE
        beffect := G.MinGap(N.Fwd(precDef, dim), N.Back(x, dim),
            N.Fwd(x, dim), gp)
          - G.MinGap(N.Fwd(precDef, dim), 0, 0, gp)
      END;
      IF sg = NIL THEN feffect := N.Fwd(x, dim)
      ELSE
        feffect := G.MinGap(N.Fwd(x, dim), N.Back(sd, dim), N.Fwd(sd, dim), gs)
          - G.MinGap(0, N.Back(sd, dim), N.Fwd(sd, dim), gs)
      END;
      CASE side OF
      | N.back:
        backy := N.Back(y, dim) - beffect - feffect;
        fwdy := N.Fwd(y, dim)
      | N.on:
        backy := N.Back(y, dim) - beffect;
        fwdy := N.Fwd(y, dim) - feffect
      | N.fwd:
        backy := N.Back(y, dim);
        fwdy := N.Fwd(y, dim) - beffect - feffect
      END
    END;

    IF ~N.FitsConstraint(backy, fwdy, yc) THEN
      N.SetConstraint(xc, -1, -1, -1)
    ELSE
      IF yc.bc = max THEN tbc := max ELSE tbc := yc.bc - backy END;
      IF yc.bfc = max THEN tbfc := max ELSE tbfc := yc.bfc - backy - fwdy END;
      IF yc.fc = max THEN tfc := max ELSE tfc := yc.fc - fwdy END;
      CASE side OF
      | N.back:
        mxy := Min(tbc, tbfc);
        tb := Min(max, be + mxy);
        tbf := Min(max, be + fe + mxy);
        tf := Min(max, fe + mxy)
      | N.on:
        mxy := Min(tbc, tbfc);
        myz := Min(tfc, tbfc);
        tb := Min(max, be + mxy);
        tbf := Min(max, be + fe + tbfc);
        tf := Min(max, fe + myz)
      | N.fwd:
        mxy := Min(tfc, tbfc);
        tb := Min(max, be + mxy);
        tbf := Min(max, be + fe + mxy);
        tf := Min(max, fe + mxy)
      END;
      N.SetConstraint(xc, tb, tbf, tf)
    END
  ELSE SetMax(xc)
  END
END CatConstrained;

(* Constrained(x, xc, dim, why): x's size constraint in dim. If it is
   a hard one, made by a @High (down) or @Wide (across), why becomes
   that object; otherwise why is left as it is. *)
PROCEDURE Constrained*(x: Node; VAR xc: N.Constraint; dim: INTEGER;
                       VAR why: Node);
  VAR y, link, lp, rp, z, tlink, g: Node; yc, hc, vc: N.Constraint;
    ratm, stillSearching, rest: BOOLEAN;
    xback, xfwd, tb, tf, tbf, tbc, tfc: INTEGER; xi: N.Item;
BEGIN
  ASSERT(L.Up(x) # x, broken);

  (* a CLOSURE that is external_ver is unconstrained down, and one that
     is external_hor in both directions *)
  IF x.kind = N.closure THEN
    xi := x(N.Item);
    IF (dim = N.rowm) & xi.externalVer OR xi.externalHor THEN
      SetMax(xc); RETURN
    END
  END;

  (* y, x's parent *)
  link := L.UpDim(x, dim); ratm := FALSE;
  tlink := L.NextDown(link);
  WHILE tlink.kind = N.link DO
    g := L.Child(tlink);
    IF (g.kind = N.gapObj) & g(N.GapObj).gap.mark THEN ratm := TRUE END;
    tlink := L.NextDown(tlink)
  END;
  y := tlink;

  rest := FALSE;
  CASE y.kind OF
  | N.plainGraphic, N.graphic, N.linkSource, N.linkDest, N.linkDestNull,
    N.linkUrl, N.kernShrink, N.beginHeader, N.setHeader, N.oneCol,
    N.oneRow, N.hcontract, N.vcontract, N.hexpand, N.vexpand,
    N.startHvspan, N.startHspan, N.startVspan, N.split, N.background:
    Constrained(y, xc, dim, why)

  | N.hmirror, N.vmirror:
    IF (dim = N.colm) = (y.kind = N.hmirror) THEN
      Constrained(y, yc, dim, why);
      N.FlipConstraint(xc, yc)
    ELSE Constrained(y, xc, dim, why)
    END

  | N.hscale, N.vscale:
    IF (dim = N.colm) # (y.kind = N.hscale) THEN Constrained(y, xc, dim, why)
    ELSE SetMax(xc)
    END

  | N.hcover, N.vcover:
    (* the C calls this dubious, and unlikely to arise *)
    IF (dim = N.colm) # (y.kind = N.hcover) THEN Constrained(y, xc, dim, why)
    ELSE SetMax(xc)
    END

  | N.scale:
    Constrained(y, yc, dim, why);
    IF (dim = N.colm) & (y(N.Object).constraint.bc = 0) THEN
      (* Lout will choose the factor later, and it could be tiny *)
      SetMax(xc)
    ELSIF dim = N.colm THEN
      InvScaleConstraint(xc, y(N.Object).constraint.bc, yc)
    ELSE
      InvScaleConstraint(xc, y(N.Object).constraint.fc, yc)
    END

  | N.rotate:
    Constrained(y, hc, N.colm, why); Constrained(y, vc, N.rowm, why);
    RotateConstraint(xc, x, y(N.Object).constraint.sparec, hc, vc, dim)

  | N.wide, N.high:
    Constrained(y, xc, dim, why);
    IF (y.kind = N.wide) = (dim = N.colm) THEN
      MinConstraint(xc, y(N.Object).constraint);
      why := y
    END

  | N.hlimited, N.vlimited:
    IF (y.kind = N.hlimited) = (dim = N.colm) THEN
      stillSearching := TRUE;
      z := y;
      N.SetConstraint(xc, N.Back(z, dim), N.Size(z, dim), N.Fwd(z, dim));
      WHILE stillSearching & (L.Up(z) # z) DO
        z := L.Parent(L.UpDim(z, dim));
        CASE z.kind OF
        | N.vlimited, N.hlimited, N.colThr, N.rowThr, N.oneCol, N.oneRow,
          N.hcontract, N.vcontract, N.split, N.startVspan, N.startHspan:
          N.SetConstraint(xc, N.Back(z, dim), N.Size(z, dim), N.Fwd(z, dim))
        | N.hspanner, N.vspanner:
          N.CopyConstraint(xc, z(N.Object).constraint);
          stillSearching := FALSE
        ELSE stillSearching := FALSE
        END
      END;
      why := y
    ELSE Constrained(y, xc, dim, why)
    END

  | N.vspanner, N.hspanner:
    (* a spanner's constraint is fixed, worked out once in its life *)
    N.CopyConstraint(xc, y(N.Object).constraint)

  | N.hshift, N.vshift:
    IF (y.kind = N.hshift) = (dim = N.colm) THEN
      Constrained(y, yc, dim, why);
      tf := FindShift(y, x, dim);
      N.SetConstraint(xc, Min(yc.bc, yc.bfc) - tf, yc.bfc,
        Min(yc.fc, yc.bfc) + tf)
    ELSE Constrained(y, xc, dim, why)
    END

  | N.head:
    IF dim = N.rowm THEN SetMax(xc)
    ELSE N.CopyConstraint(yc, y(N.Object).constraint); rest := TRUE
    END

  | N.colThr, N.rowThr:
    ASSERT((y.kind = N.colThr) = (dim = N.colm), broken);
    Constrained(y, yc, dim, why);
    IF yc.bfc = max THEN tb := max ELSE tb := yc.bfc - N.Fwd(y, dim) END;
    tb := Min(yc.bc, tb);
    IF yc.bfc = max THEN tf := max ELSE tf := yc.bfc - N.Back(y, dim) END;
    tf := Min(yc.fc, tf);
    N.SetConstraint(xc, tb, yc.bfc, tf)

  | N.vcat, N.hcat, N.acat:
    IF (y.kind = N.vcat) = (dim = N.rowm) THEN
      CatConstrained(x, xc, ratm, y, dim, why)
    ELSE
      Constrained(y, yc, dim, why);
      IF ~N.Constrained(yc) THEN SetMax(xc) ELSE rest := TRUE END
    END
  ELSE HALT(broken)
  END;

  IF rest THEN
    (* the C's REST_OF_HEAD: lp and rp are the links of the gaps either
       side of the components joined to x, or y if there are none *)
    lp := L.PrevDown(link);
    LOOP
      IF lp = y THEN EXIT END;
      z := L.Child(lp);
      IF (z.kind = N.gapObj) & ~z(N.GapObj).gap.join THEN EXIT END;
      lp := L.PrevDown(lp)
    END;
    rp := L.NextDown(link);
    LOOP
      IF rp = y THEN EXIT END;
      z := L.Child(rp);
      IF (z.kind = N.gapObj) & ~z(N.GapObj).gap.join THEN EXIT END;
      rp := L.NextDown(rp)
    END;
    IF (lp = y) & (rp = y) & ~((y.kind = N.head) & y(N.Item).seenNojoin) THEN
      (* the whole object is joined *)
      IF yc.bfc = max THEN tb := max ELSE tb := yc.bfc - N.Fwd(y, dim) END;
      tb := Min(yc.bc, tb);
      IF yc.bfc = max THEN tf := max ELSE tf := yc.bfc - N.Back(y, dim) END;
      tf := Min(yc.fc, tf);
      N.SetConstraint(xc, tb, yc.bfc, tf)
    ELSE
      (* a // or || is present *)
      xback := 0; xfwd := 0;
      link := L.NextDown(lp);
      WHILE link # rp DO
        z := L.Child(link);
        IF (z.kind # N.gapObj) & ~N.IsIndex(z.kind) THEN
          xback := Max(xback, N.Back(z, dim));
          xfwd := Max(xfwd, N.Fwd(z, dim))
        END;
        link := L.NextDown(link)
      END;
      tbf := Min(yc.bfc, yc.fc);
      IF tbf = max THEN tbc := max ELSE tbc := tbf - xfwd END;
      IF tbf = max THEN tfc := max ELSE tfc := tbf - xback END;
      N.SetConstraint(xc, tbc, tbf, tfc)
    END
  END
END Constrained;

(* Rotation (z34.c) *)

(* RotateSize(xcb, xcf, xrb, xrf, y, theta): the size of x, which is y
   rotated by theta (in DG units), across (xcb, xcf) and down (xrb,
   xrf). The C works in double, as here; its corners are ints cast to
   float, which an int as large as MAX_FULL_LENGTH survives unchanged. *)
PROCEDURE RotateSize*(VAR xcb, xcf, xrb, xrf: INTEGER; y: Node;
                      theta: INTEGER);
  VAR cx, cy: ARRAY 4 OF LONGREAL; x0, y0, maxx, maxy, minx, miny, ang,
    angle, radius: LONGREAL; i: INTEGER;

  (* Each operation, and each of libm's results, rounded to a double, as
     the C's are on hosts with SSE: on 32-bit x86 the x87 keeps them
     with more precision, and a corner that is 34 in double came out
     33.99... there, truncated to 33 (POLOUT-BUGS.md, bug 3) *)
  PROCEDURE Db(x: LONGREAL): LONGREAL;
  BEGIN RETURN LoutLibc.Double(x)
  END Db;

BEGIN
  ang := Db(Db(Db(theta * 2.0D0) * pi) / Db(N.dg * 360.0D0));

  (* y's four corners *)
  cx[0] := N.Fwd(y, N.colm); cy[0] := N.Back(y, N.rowm);
  cx[1] := -N.Back(y, N.colm); cy[1] := N.Back(y, N.rowm);
  cx[2] := -N.Back(y, N.colm); cy[2] := -N.Fwd(y, N.rowm);
  cx[3] := N.Fwd(y, N.colm); cy[3] := -N.Fwd(y, N.rowm);

  (* each rotated by theta, keeping the extremes *)
  maxx := -max; maxy := -max;
  minx := max; miny := max;
  FOR i := 0 TO 3 DO
    IF (cx[i] = 0) & (cy[i] = 0) THEN
      (* the C does not ask atan2 for the origin's angle *)
      radius := 0; angle := 0
    ELSE
      angle := Db(MathL.arctan2(cy[i], cx[i]));
      radius := Db(MathL.sqrt(Db(Db(cx[i] * cx[i]) + Db(cy[i] * cy[i]))))
    END;
    angle := Db(angle + ang);
    x0 := Db(radius * Db(MathL.cos(angle)));
    y0 := Db(radius * Db(MathL.sin(angle)));
    IF x0 > maxx THEN maxx := x0 END; IF x0 < minx THEN minx := x0 END;
    IF y0 > maxy THEN maxy := y0 END; IF y0 < miny THEN miny := y0 END
  END;

  xcb := -LoutLibc.Int(minx); xcf := LoutLibc.Int(maxx);
  xrb := LoutLibc.Int(maxy); xrf := -LoutLibc.Int(miny)
END RotateSize;

(* Adjusting sizes (z16.c) *)

(* CatAdjustSize(x, b, f, ratm, y, dim): x, in y, a VCAT or the like in
   dim, takes the size b, f; ratm is TRUE if a mark follows x. b and f
   become y's new size. *)
PROCEDURE CatAdjustSize(x: Node; VAR b, f: INTEGER; ratm: BOOLEAN; y: Node;
                        dim: INTEGER);
  VAR link, pg, precDef, sg, sd: Node; gp, gs: N.Gap;
    beffect, feffect, seffect, side, bb, ff: INTEGER;
BEGIN
  (* adjusting changes the size of an ACAT that is to be adjusted *)
  IF (dim = N.colm) & (y.kind = N.acat)
     & (y(N.Object).saveStyle.displayStyle = N.displayDoAdjust) THEN
    N.SetSize(x, dim, b, f);
    b := N.Back(y, dim); f := N.Fwd(y, dim);
    RETURN
  END;

  link := L.UpDim(x, dim);
  SetNeighbours(link, ratm, pg, precDef, sg, sd, side);
  IF pg # NIL THEN gp := pg(N.GapObj).gap END;
  IF sg # NIL THEN gs := sg(N.GapObj).gap END;
  IF N.IsIndefinite(x.kind) THEN
    IF pg = NIL THEN beffect := b
    ELSE beffect := G.MinGap(N.Fwd(precDef, dim), b, f, gp)
    END;
    IF sg = NIL THEN feffect := f
    ELSE feffect := G.MinGap(f, N.Back(sd, dim), N.Fwd(sd, dim), gs)
    END;
    IF pg = NIL THEN
      IF sg = NIL THEN seffect := 0 ELSE seffect := N.Back(sd, dim) END
    ELSIF sg = NIL THEN seffect := N.Fwd(precDef, dim)
    ELSE
      seffect := G.MinGap(N.Fwd(precDef, dim), N.Back(sd, dim),
        N.Fwd(sd, dim), gs)
    END
  ELSE
    IF pg = NIL THEN beffect := b - N.Back(x, dim)
    ELSE
      beffect := G.MinGap(N.Fwd(precDef, dim), b, f, gp)
        - G.MinGap(N.Fwd(precDef, dim), N.Back(x, dim), N.Fwd(x, dim), gp)
    END;
    IF sg = NIL THEN feffect := f - N.Fwd(x, dim)
    ELSE
      feffect := G.MinGap(f, N.Back(sd, dim), N.Fwd(sd, dim), gs)
        - G.MinGap(N.Fwd(x, dim), N.Back(sd, dim), N.Fwd(sd, dim), gs)
    END;
    seffect := 0
  END;

  N.SetSize(x, dim, b, f);
  bb := 0; ff := 0;
  CASE side OF
  | N.back:
    bb := N.Back(y, dim) + beffect + feffect - seffect;
    ff := N.Fwd(y, dim)
  | N.on:
    bb := N.Back(y, dim) + beffect - seffect;
    ff := N.Fwd(y, dim) + feffect
  | N.fwd:
    bb := N.Back(y, dim);
    ff := N.Fwd(y, dim) + beffect + feffect - seffect
  END;
  b := bb; f := ff
END CatAdjustSize;

(* AdjustSize(x, b, f, dim): x's size in dim becomes b, f, and the
   objects enclosing x grow or shrink to suit. If x is a CLOSURE, it
   is becoming a definite object of that size. *)
PROCEDURE AdjustSize*(x: Node; b, f, dim: INTEGER);
  VAR y, link, tlink, lp, rp, z, index, a: Node; ratm, done: BOOLEAN;
    tb, tf, cby, cfy, rby, rfy, sf: INTEGER; pos: D.Pos;

  (* lp and rp: the links of the gaps either side of the components
     joined to x, whose link is link, in y, or y if there are none *)
  PROCEDURE Bracket;
  BEGIN
    lp := L.PrevDown(link);
    LOOP
      IF lp = y THEN EXIT END;
      z := L.Child(lp);
      IF (z.kind = N.gapObj) & ~z(N.GapObj).gap.join THEN EXIT END;
      lp := L.PrevDown(lp)
    END;
    rp := L.NextDown(link);
    LOOP
      IF rp = y THEN EXIT END;
      z := L.Child(rp);
      IF (z.kind = N.gapObj) & ~z(N.GapObj).gap.join THEN EXIT END;
      rp := L.NextDown(rp)
    END
  END Bracket;

  (* with // or || present: tb and tf, the largest back and fwd of the
     components between lp and rp *)
  PROCEDURE Widest;
  BEGIN
    tb := 0; tf := 0;
    link := L.NextDown(lp);
    WHILE link # rp DO
      z := L.Child(link);
      IF (z.kind # N.gapObj) & ~N.IsIndex(z.kind) THEN
        tb := Max(tb, N.Back(z, dim));
        tf := Max(tf, N.Fwd(z, dim))
      END;
      link := L.NextDown(link)
    END
  END Widest;

  PROCEDURE NotImplemented;
    VAR s: LS.String;
  BEGIN
    N.GetPos(y, pos); s := N.Image(y.kind);
    D.Begin(16, 4, "size adjustment of %s not implemented", D.warn, pos);
    D.S(s^); D.End
  END NotImplemented;

BEGIN
  done := FALSE;
  WHILE ~done & ((b # N.Back(x, dim)) OR (f # N.Fwd(x, dim))
                 OR N.IsIndefinite(x.kind)) DO
    ASSERT(L.Up(x) # x, broken);
    IF (b < 0) OR (f < 0) THEN
      N.GetPos(x, pos);
      D.Error(16, 5, "cannot recover from earlier errors", D.fatal, pos)
    END;

    (* COL_THR and ROW_THR have several parents *)
    IF (x.kind = N.colThr) OR (x.kind = N.rowThr) THEN
      ASSERT((x.kind = N.colThr) = (dim = N.colm), broken);
      N.SetSize(x, dim, b, f);
      link := L.Up(x);
      WHILE link # x DO
        y := L.Parent(link);
        ASSERT(y.kind = N.split, broken);
        AdjustSize(y, b, f, dim);
        link := L.NextUp(link)
      END;
      RETURN
    END;

    link := L.UpDim(x, dim); ratm := FALSE;
    tlink := L.NextDown(link);
    WHILE tlink.kind = N.link DO
      y := L.Child(tlink);
      IF (y.kind = N.gapObj) & y(N.GapObj).gap.mark THEN ratm := TRUE END;
      tlink := L.NextDown(tlink)
    END;
    y := tlink;

    CASE y.kind OF
    | N.head:
      IF y(N.Item).gallDir = N.colm THEN
        N.SetSize(x, dim, b, f); RETURN
      ELSIF dim = N.rowm THEN
        N.SetSize(x, dim, b, f); RETURN
      ELSE
        Bracket;
        N.SetSize(x, dim, b, f);
        IF (lp = y) & (rp = y) & ~y(N.Item).seenNojoin THEN
          (* the whole object is joined *)
          b := Max(b, N.Back(y, dim));
          f := Max(f, N.Fwd(y, dim))
        ELSE
          Widest;
          b := 0; f := Max(tb + tf, N.Fwd(y, dim))
        END;
        IF (N.Back(y, dim) = b) & (N.Fwd(y, dim) = f) THEN RETURN END;
        N.SetSize(y, dim, b, f);
        IF L.Up(y) = y THEN RETURN END;
        index := L.Parent(L.Up(y));
        IF index.kind # N.receiving THEN RETURN END;
        a := index(N.Object).actual;
        ASSERT((a # NIL) & (a.kind = N.closure), broken);
        IF (a(N.Object).actual # LoutSymbols.galleySym)
           & (a(N.Object).actual # LoutSymbols.forceGalleySym) THEN
          RETURN  (* not @Galley, so the root *)
        END;
        y := a
      END

    | N.split, N.hcontract, N.vcontract, N.hexpand, N.vexpand,
      N.beginHeader, N.endHeader, N.setHeader, N.clearHeader, N.oneCol,
      N.oneRow, N.plainGraphic, N.graphic, N.linkSource, N.linkDest,
      N.linkDestNull, N.linkUrl, N.kernShrink, N.background:
      N.SetSize(x, dim, b, f)

    | N.hmirror, N.vmirror:
      N.SetSize(x, dim, b, f);
      IF (dim = N.colm) = (y.kind = N.hmirror) THEN
        tb := b; b := f; f := tb
      END

    | N.hscale, N.vscale:
      N.SetSize(x, dim, b, f);
      IF (dim = N.colm) = (y.kind = N.hscale) THEN RETURN END

    | N.hcover, N.vcover:
      (* the C calls this dubious, and unlikely to arise *)
      N.SetSize(x, dim, b, f);
      IF (dim = N.colm) = (y.kind = N.hcover) THEN RETURN END

    | N.scale:
      (* Upstream bug 40: the C's b *= bc(constraint(y)) / SF divides
         first, so that any factor below 1 makes the size 0 and any
         other is rounded down to a whole number. The size is scaled
         as MinSize scales it. *)
      N.SetSize(x, dim, b, f);
      IF dim = N.colm THEN sf := y(N.Object).constraint.bc
      ELSE sf := y(N.Object).constraint.fc
      END;
      b := Quot(b * sf, N.sf);
      f := Quot(f * sf, N.sf)

    | N.rotate:
      N.SetSize(x, dim, b, f);
      RotateSize(cby, cfy, rby, rfy, x, y(N.Object).constraint.sparec);
      IF (cby # N.Back(y, N.colm)) OR (cfy # N.Fwd(y, N.colm)) THEN
        AdjustSize(y, cby, cfy, N.colm)
      END;
      IF (rby # N.Back(y, N.rowm)) OR (rfy # N.Fwd(y, N.rowm)) THEN
        AdjustSize(y, rby, rfy, N.rowm)
      END;
      RETURN

    | N.wide, N.high:
      IF (y.kind = N.wide) = (dim = N.colm) THEN
        IF ~N.FitsConstraint(b, f, y(N.Object).constraint) THEN
          N.GetPos(y, pos);
          D.Begin(16, 2, "size constraint %s,%s,%s broken by %s,%s",
            D.warn, pos);
          Len(y(N.Object).constraint.bc); Len(y(N.Object).constraint.bfc);
          Len(y(N.Object).constraint.fc); Len(b); Len(f);
          D.End;
          N.SetConstraint(y(N.Object).constraint, max, b + f, max)
        END;
        N.SetSize(x, dim, b, f);
        EnlargeToConstraint(b, f, y(N.Object).constraint)
      ELSE N.SetSize(x, dim, b, f)
      END

    | N.hlimited, N.vlimited:
      (* the C's check of the limit here is commented out *)
      N.SetSize(x, dim, b, f)

    | N.hshift, N.vshift:
      N.SetSize(x, dim, b, f);
      IF (y.kind = N.hshift) = (dim = N.colm) THEN
        tf := FindShift(y, x, dim);
        b := Min(max, Max(0, b + tf));
        f := Min(max, Max(0, f - tf))
      END

    | N.colThr, N.rowThr:
      ASSERT((y.kind = N.colThr) = (dim = N.colm), broken);
      N.SetSize(x, dim, b, f);
      b := Max(b, N.Back(y, dim));
      f := Max(f, N.Fwd(y, dim))

    | N.vcat, N.hcat, N.acat:
      IF (y.kind = N.vcat) = (dim = N.rowm) THEN
        CatAdjustSize(x, b, f, ratm, y, dim)
      ELSE
        Bracket;
        N.SetSize(x, dim, b, f);
        IF (lp = y) & (rp = y) THEN
          (* the whole object is joined *)
          b := Max(b, N.Back(y, dim));
          f := Max(f, N.Fwd(y, dim))
        ELSE
          Widest;
          b := 0; f := Max(tb + tf, N.Fwd(y, dim))
        END
      END

    | N.startHvspan:
      NotImplemented

    | N.startVspan, N.vspan:
      IF dim = N.colm THEN N.SetSize(x, dim, b, f) ELSE NotImplemented END

    | N.startHspan, N.hspan:
      IF dim = N.rowm THEN N.SetSize(x, dim, b, f) ELSE NotImplemented END

    | N.hspanner, N.vspanner:
      ASSERT((dim = N.colm) = (y.kind = N.hspanner), broken);
      N.SetSize(x, dim, b, f);
      N.SetSize(y, dim, b, f);
      RETURN
    ELSE HALT(broken)
    END;
    x := y
  END
END AdjustSize;

END LoutConstraints.
