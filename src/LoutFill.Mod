MODULE LoutFill;
(* LoutFill: filling paragraphs, with optimal breakpoints.

   FillObject breaks an ACAT too wide for its constraint into lines,
   choosing the breakpoints by the badness of the lines they make, as
   z14.c does: an interval of the paragraph's objects, from one
   possible breakpoint to another, is moved along it, and each gap
   remembers the least badness of the paragraph up to it
   (GapObj.saveBadness) and where the line ending there began
   (GapObj.savePrev). The C's interval macros are nested procedures
   here, sharing FillObject's variables as the macros did.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z14.c
   (SetIntervalBadness, MoveRightToGap, IntervalInit,
   IntervalShiftRightEnd, IntervalShiftLeftEnd, SmallGlyphHeight,
   KernWordLeftMargin, KernWordRightMargin, FillObject; IntervalPrint
   is for the C's debugging output only, and is left out).

   Where polout differs from the C, fixing its bugs (PLAN.md, Phase 6):
   - a word made by margin kerning takes word_hyph from the word it is
     cut from, where the C read the save_style of a word, which words
     do not have (bug 42);
   - a word's last character, looked at before a hyphenation gap, is
     taken as no character when the word is empty, and the kern before
     a margin-kerned word's last characters is 0 when they are the
     whole word, where the C read the byte before the word's text;
   - at most 20 characters are kerned into the margin, and the C's
     buffer of 20 that held them had no room for the 0X after them;
   - the last interval of a paragraph, after which there is no gap,
     is not looked at as ending in a tab gap, which the C did through
     a null pointer when the interval was tight (it never is).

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
  G := LoutGaps, H := LoutHooks, F := LoutFonts, Hyph := LoutHyph;

CONST
  broken = 105;  (* halt: as LoutList's *)
  max = N.maxFullLength;
  colm = N.colm;

  tooTightBad = 1048576;  (* 2^21: badness of a too tight line *)
  hyphBad = 128;          (* 2^7: threshold for calling hyphenation *)
  hyphBadIncr = 16;       (* 2^4: the badness of one hyphen *)
  widowBadIncr = 128;     (* 2^7: the badness of one widow word *)
  sqrtTooLoose = 512;     (* 2^9 *)
  sqrtTightBad = 128;     (* 2^7 *)
  sqrtLooseBad = 128;     (* 2^7 *)
  maxExpand = 1;
  maxShrink = 4;

  (* badness classes *)
  tooLoose = 0;          (* interval is too loose *)
  loose = 1;             (* loose but not too loose *)
  tight = 2;             (* tight but not too tight *)
  tooTight = 3;          (* too tight *)
  tabOverlap = 4;        (* has a tab and its left part overlaps it *)
  atEnd = 5;             (* ends at the right end of the paragraph *)
  unbreakableLeft = 6;   (* has an unbreakable gap at its left *)
  unbreakableRight = 7;  (* has an unbreakable gap at its right *)
  emptyInterval = 8;     (* is empty *)

  maxKerned = 20;  (* the most characters kerned into a margin *)

TYPE
  Node = N.Node;

  (* INTERVAL *)
  Interval = RECORD
    llink: Node;      (* link to the gap before its left end *)
    rlink: Node;      (* link to the gap after its right end *)
    cwid: Node;       (* the current line's width, in the multi case *)
    natWidth: INTEGER;    (* natural width *)
    spaceWidth: INTEGER;  (* natural width of its spaces *)
    badness: INTEGER;
    class: INTEGER;       (* badness class *)
    tabCount: INTEGER;    (* number of tab gaps; unsigned char *)
    tabPos: INTEGER;      (* if tabCount > 0, where the object after
                             the rightmost tab gap begins *)
    widthToTab: INTEGER   (* if tabCount > 0, its width up to but not
                             including the rightmost tab *)
  END;

VAR
  hyphWord: N.Word;  (* the hyphen whose width is added at a break; the
                        C's static hyph_word, kept from fill to fill *)

PROCEDURE Min(a, b: INTEGER): INTEGER;
BEGIN IF a < b THEN RETURN a ELSE RETURN b END
END Min;

(* the C's division of ints, which truncates where DIV floors; b > 0 *)
PROCEDURE Quot(a, b: INTEGER): INTEGER;
BEGIN
  IF (a < 0) # (b < 0) THEN RETURN -((-a) DIV b) ELSE RETURN a DIV b END
END Quot;

(* word_font to word_ligatures of x, from those of y *)
PROCEDURE CopyAttrs(x: N.Item; y: N.Item);
BEGIN
  x.wordFont := y.wordFont;
  IF (x IS N.Word) & (y IS N.Word) THEN
    x(N.Word).textMap := y(N.Word).textMap
  END;
  x.wordColour := y.wordColour;
  x.wordUnderlineColour := y.wordUnderlineColour;
  x.wordTexture := y.wordTexture;
  x.wordOutline := y.wordOutline;
  x.wordLanguage := y.wordLanguage;
  x.wordBaselinemark := y.wordBaselinemark;
  x.wordStrut := y.wordStrut;
  x.wordLigatures := y.wordLigatures
END CopyAttrs;

(* word_colour to word_hyph of x, from style *)
PROCEDURE StyleAttrs(x: N.Item; VAR style: N.Style);
BEGIN
  x.wordColour := style.colour;
  x.wordUnderlineColour := style.underlineColour;
  x.wordTexture := style.texture;
  x.wordOutline := style.outline;
  x.wordLanguage := style.language;
  x.wordBaselinemark := style.baselinemark;
  x.wordStrut := style.strut;
  x.wordLigatures := style.ligatures;
  x.wordHyph := style.hyphStyle = N.hyphOn
END StyleAttrs;

(* an empty word of no size, in no font, as FillObject puts after the
   paragraph's last &1rt and before an outdented line *)
PROCEDURE EmptyWord(pos: D.Pos): N.Word;
  VAR w: N.Word;
BEGIN
  w := L.MakeWord(N.word, "", pos);
  N.SetSize(w, colm, 0, 0); N.SetSize(w, N.rowm, 0, 0);
  w.wordFont := 0;
  w.wordColour := 0;
  w.wordUnderlineColour := 0;
  w.wordTexture := 1;
  w.wordOutline := FALSE;
  w.wordLanguage := 0;
  w.wordBaselinemark := FALSE;
  w.wordStrut := FALSE;
  w.wordLigatures := TRUE;
  w.wordHyph := FALSE;
  w.underline := N.underOff;
  RETURN w
END EmptyWord;

(* a zero-width gap object, &0ie, or of mode m *)
PROCEDURE ZeroGap(hspace, m: INTEGER): N.GapObj;
  VAR g: N.GapObj;
BEGIN
  g := L.NewGapObj(); g.hspace := hspace; g.vspace := 0;
  N.SetGap(g.gap, TRUE, FALSE, TRUE, N.fixedUnit, m, 0);
  RETURN g
END ZeroGap;

(* a word of s's characters from the one at from on *)
PROCEDURE Tail(s: LS.String; from: LONGINT; pos: D.Pos): N.Word;
  VAR t: LS.String; i, n: LONGINT;
BEGIN
  n := LS.Length(s^) - from; NEW(t, n + 1);
  FOR i := 0 TO n - 1 DO t[i] := s[from + i] END;
  t[n] := 0X;
  RETURN L.MakeWord(N.word, t^, pos)
END Tail;

(* Margin kerning, contributed to the C by Ludovic Courtes *)

(* SmallGlyphHeight(fnum, chr): whether ch's glyph is no higher than
   three quarters of x's, so that it may stand out into a margin *)
PROCEDURE SmallGlyphHeight(fnum: INTEGER; ch: CHAR): BOOLEAN;
BEGIN
  RETURN F.GlyphHeight(fnum, ch) <= 3 * ASH(F.GlyphHeight(fnum, "x"), -2)
END SmallGlyphHeight;

(* KernWordLeftMargin(first, parent): first, the first word of a line,
   whose link is parent, loses its first characters if they are small
   enough to stand out into the left margin; they become a word of
   their own before it, of no width, with a gap of their kern *)
PROCEDURE KernWordLeftMargin(first: N.Word; parent: Node);
  VAR font, width, xWidth, gw: INTEGER; count, len, i: LONGINT;
    s: LS.String; kerned: ARRAY maxKerned + 1 OF CHAR; z: N.Word; g: N.GapObj;
BEGIN
  font := first.wordFont; s := first.text; len := LS.Length(s^);
  count := 0; width := 0;
  IF font >= 1 THEN
    xWidth := F.GlyphWidth(font, "x");
    LOOP
      IF (s[count] = 0X) OR ~SmallGlyphHeight(font, s[count]) THEN EXIT END;
      gw := F.GlyphWidth(font, s[count]);
      IF (width + gw > xWidth) OR (count >= maxKerned) THEN EXIT END;
      INC(width, gw); kerned[count] := s[count]; INC(count)
    END;
    kerned[count] := 0X
  END;
  IF count > 0 THEN
    z := L.MakeWord(N.word, kerned, first.pos);
    CopyAttrs(z, first);
    z.wordHyph := first.wordHyph;
    z.underline := first.underline;
    F.WordSize(z);
    (* of no width, though it is printed to the left of its mark *)
    gw := N.Size(z, colm);
    N.SetSize(z, colm, -gw, gw);
    L.Link(parent, z);
    IF s[count] # 0X THEN
      g := ZeroGap(F.KernLength(F.Get(font), F.Mapping(font, first.pos),
        s[count - 1], s[count]) MOD 256, N.edgeMode)
    ELSE g := ZeroGap(0, N.edgeMode)
    END;
    g.underline := first.underline;
    L.Link(parent, g);
    L.Own(first); s := first.text;  (* a copy may share it *)
    FOR i := 0 TO len - count DO s[i] := s[i + count] END;
    F.WordSize(first)
  END
END KernWordLeftMargin;

(* KernWordRightMargin(last, parent): last, the last word of a line
   that is parent, loses its last characters if they are small enough
   to stand out into the right margin; they become a word of their own
   after it, of no width, after a gap of their kern *)
PROCEDURE KernWordRightMargin(last: N.Word; parent: Node);
  VAR font, width, xWidth, gw: INTEGER; count, len: LONGINT;
    s: LS.String; z: N.Word; g: N.GapObj;
BEGIN
  font := last.wordFont; s := last.text; len := LS.Length(s^);
  count := 0; width := 0;
  IF font >= 1 THEN
    xWidth := F.GlyphWidth(font, "x");
    LOOP
      IF (count >= len) OR ~SmallGlyphHeight(font, s[len - 1 - count]) THEN
        EXIT
      END;
      gw := F.GlyphWidth(font, s[len - 1 - count]);
      IF (width + gw > xWidth) OR (count >= maxKerned) THEN EXIT END;
      INC(width, gw); INC(count)
    END
  END;
  IF count > 0 THEN
    IF (len > 1) & (count < len) THEN
      g := ZeroGap(F.KernLength(F.Get(font), F.Mapping(font, last.pos),
        s[len - count - 1], s[len - count]) MOD 256, N.edgeMode)
    ELSE g := ZeroGap(0, N.edgeMode)
    END;
    g.underline := last.underline;
    L.Link(parent, g);
    z := Tail(s, len - count, last.pos);
    CopyAttrs(z, last);
    z.wordHyph := last.wordHyph;
    z.underline := last.underline;
    F.WordSize(z);
    N.SetSize(z, colm, 0, 0);
    L.Own(last); s := last.text;  (* a copy may share it *)
    s[len - count] := 0X;
    F.WordSize(last);
    L.Link(parent, z)
  END
END KernWordRightMargin;

(* FillObject(x, c, multi, canHyphenate, allowShrink,
   extendUnbreakable, hyphUsed): ACAT x broken into lines at the best
   breakpoints, as a VCAT of them, or x alone if it makes one line;
   hyphUsed is whether words were hyphenated.
     multi              if not NIL, c is not used, and the constraints
                        of multi's children are those of the lines;
     canHyphenate       whether words may be hyphenated;
     allowShrink        whether gaps may shrink as well as grow;
     extendUnbreakable  whether gaps in the shadow of overstruck
                        objects are to be made unbreakable. *)
PROCEDURE FillObject*(x: Node; VAR c: N.Constraint; multi: Node;
    canHyphenate, allowShrink, extendUnbreakable: BOOLEAN;
    VAR hyphUsed: BOOLEAN): Node;
  VAR I, bestI: Interval; xo, y, t2, res: N.Object; gp, z: N.GapObj;
    w, tmp: N.Word; link, ylink, llink, prev, next, yy, g, t: Node;
    maxWidth, etcWidth, outdentMargin, f, maxF, kind: INTEGER;
    jn, hyphAllowed: BOOLEAN; pos: D.Pos; b: LS.Buffer;

  (* the width of the column of interval I *)
  PROCEDURE Column(VAR I: Interval; width: INTEGER): INTEGER;
  BEGIN
    IF I.cwid # NIL THEN RETURN I.cwid(N.Object).constraint.bfc
    ELSE RETURN width
    END
  END Column;

  (* SetIntervalBadness(I): the badness and class of non-empty
     interval I, not counting an unbreakable gap at either end *)
  PROCEDURE SetIntervalBadness(VAR I: Interval);
    VAR g: Node; badness, colWidth: INTEGER;
  BEGIN
    (* start from the saved badness of the interval to its left, if
       any, and find the column's width *)
    IF I.llink = x THEN
      colWidth := Column(I, maxWidth); I.badness := 0
    ELSE
      colWidth := Column(I, etcWidth);
      g := L.Child(I.llink); I.badness := g(N.GapObj).saveBadness
    END;

    (* penalize widow lines, of the form [ <object> &1rt ... ] *)
    IF I.tabCount > 0 THEN
      g := L.NextDown(L.NextDown(I.llink));
      ASSERT(g.kind = N.link, broken);
      g := L.Child(g);
      IF (g.kind = N.gapObj) & (g(N.GapObj).gap.mode = N.tabMode)
        & (g(N.GapObj).gap.units = N.availUnit)
        & (g(N.GapObj).gap.width = 1 * N.fr) THEN
        INC(I.badness, widowBadIncr)
      END
    END;

    IF colWidth <= 0 THEN
      IF I.natWidth = 0 THEN I.class := tooLoose
      ELSE I.class := tight; INC(I.badness, tooTightBad)
      END
    ELSIF (I.tabCount > 0) & (I.widthToTab > I.tabPos) THEN
      I.class := tabOverlap; INC(I.badness, tooTightBad)
    ELSIF maxExpand * (colWidth - I.natWidth) > 2 * I.spaceWidth THEN
      IF I.tabCount > 0 THEN I.class := loose ELSE I.class := tooLoose END;
      badness := Quot(sqrtTooLoose * (colWidth - I.natWidth), colWidth);
      INC(I.badness, badness * badness)
    ELSIF I.natWidth <= colWidth THEN
      I.class := loose;
      badness := Quot(sqrtLooseBad * (colWidth - I.natWidth), colWidth);
      INC(I.badness, badness * badness)
    ELSIF H.fractionalSpacing & allowShrink
      & (maxShrink * (I.natWidth - colWidth) <= I.spaceWidth) THEN
      I.class := tight;
      badness := Quot(sqrtTightBad * (colWidth - I.natWidth), colWidth);
      INC(I.badness, badness * badness)
    ELSE
      I.class := tooTight; INC(I.badness, tooTightBad)
    END;
    ASSERT(I.badness >= 0, broken)
  END SetIntervalBadness;

  (* MoveRightToGap(I, rlink, right): I's right end moved on from
     right, at rlink, to the next true breakpoint; that gap's
     saveSpace is set, and its hyphen counted *)
  PROCEDURE MoveRightToGap(VAR I: Interval; rlink, right: Node);
    VAR newg, foll: Node; ng: N.GapObj; ch: CHAR; jn, unbreakable: BOOLEAN;
      s: LS.String; len: LONGINT; pos: D.Pos;
  BEGIN
    foll := NIL; unbreakable := FALSE;
    L.NextDefiniteWithGap(x, rlink, foll, newg, jn);
    IF rlink # x THEN
      ASSERT(L.Up(newg) = L.LastUp(newg), broken);
      ng := newg(N.GapObj);
      (* set saveSpace now, so that right may be forgotten *)
      IF I.cwid # NIL THEN etcWidth := I.cwid(N.Object).constraint.bfc END;
      IF ng.gap.mode = N.tabMode THEN
        ng.saveSpace := G.ActualGap(0, N.Back(foll, colm), N.Fwd(foll, colm),
          ng.gap, etcWidth, 0) - N.Back(foll, colm)
      ELSE
        ng.saveSpace := G.ActualGap(N.Fwd(right, colm), N.Back(foll, colm),
          N.Fwd(foll, colm), ng.gap, etcWidth,
          I.natWidth - N.Fwd(right, colm))
          - N.Back(foll, colm) - N.Fwd(right, colm)
      END;

      (* ending with a hyphen, or unbreakable; ADD_HYPH is possible
         after a restart *)
      IF (ng.gap.mode = N.hyphMode) OR (ng.gap.mode = N.addHyph) THEN
        IF hyphAllowed THEN
          (* hyphenation is allowed, so add hyphWord to natWidth *)
          IF N.IsWord(right.kind) THEN
            s := right(N.Word).text; len := LS.Length(s^);
            IF len > 0 THEN ch := s[len - 1] ELSE ch := 0X END;
            IF (ch # "-") & (ch # "/") THEN
              (* hyphWord must exist and be in right's font *)
              N.GetPos(x, pos);
              IF hyphWord = NIL THEN
                hyphWord := L.MakeWord(N.word, "-", pos);
                hyphWord.wordFont := 0;
                StyleAttrs(hyphWord, xo.saveStyle)
              END;
              IF hyphWord.wordFont # right(N.Item).wordFont THEN
                hyphWord.wordFont := right(N.Item).wordFont;
                hyphWord.pos := pos;
                F.WordSize(hyphWord)
              END;
              ng.gap.mode := N.addHyph;
              IF ~xo.saveStyle.marginkerning THEN
                INC(I.natWidth, N.Size(hyphWord, colm))
              END
            END
          END
        ELSE
          (* hyphenation is not allowed, so the gap is unbreakable *)
          unbreakable := TRUE
        END
      ELSIF ng.gap.nobreak THEN unbreakable := TRUE
      END;
      I.rlink := L.Up(newg)
    ELSE I.rlink := x
    END;
    SetIntervalBadness(I);
    IF unbreakable THEN I.class := unbreakableRight
    ELSIF (I.class = tight) & (newg # NIL)
      & (newg(N.GapObj).gap.mode = N.tabMode) THEN
      I.class := tooTight; I.badness := tooTightBad
    END
  END MoveRightToGap;

  (* IntervalInit(I): I, x's first interval *)
  PROCEDURE IntervalInit(VAR I: Interval);
    VAR rlink, right: Node; jn: BOOLEAN;
  BEGIN
    right := NIL; I.badness := 0; I.llink := x;
    L.FirstDefinite(x, rlink, right, jn);
    IF rlink = x THEN I.class := atEnd; I.rlink := x
    ELSE
      IF multi # NIL THEN I.cwid := L.Child(L.Down(multi))
      ELSE I.cwid := NIL
      END;
      I.natWidth := N.Size(right, colm);
      I.spaceWidth := 0;
      I.tabCount := 0;
      I.widthToTab := 0;
      I.tabPos := 0;
      MoveRightToGap(I, rlink, right)
    END
  END IntervalInit;

  (* IntervalShiftRightEnd(I): I's right end moved one place right *)
  PROCEDURE IntervalShiftRightEnd(VAR I: Interval);
    VAR rlink, right: Node; g: N.GapObj;
  BEGIN
    ASSERT(I.class # atEnd, broken);
    rlink := I.rlink;
    IF rlink = x THEN I.class := atEnd
    ELSE
      (* I is optimal here, so save its badness and left end *)
      t := L.Child(rlink);
      ASSERT(t.kind = N.gapObj, broken);
      g := t(N.GapObj);
      g.saveBadness := I.badness;
      g.savePrev := I.llink;
      g.saveCwid := I.cwid;

      (* at a hyphen, take away hyphWord's width, and discourage
         breaking here *)
      IF g.gap.mode = N.addHyph THEN
        IF ~xo.saveStyle.marginkerning & (hyphWord # NIL) THEN
          DEC(I.natWidth, N.Size(hyphWord, colm))
        END;
        INC(g.saveBadness, hyphBadIncr)
      END;

      (* the definite object just to the right of g *)
      L.NextDefinite(x, rlink, right);
      ASSERT(rlink # x, broken);

      (* add g and right to I *)
      IF g.gap.mode = N.tabMode THEN
        I.tabCount := (I.tabCount + 1) MOD 256;
        I.tabPos := g.saveSpace;
        I.widthToTab := I.natWidth;
        I.natWidth := g.saveSpace + N.Size(right, colm);
        I.spaceWidth := 0
      ELSE
        INC(I.natWidth, g.saveSpace + N.Size(right, colm));
        INC(I.spaceWidth, g.saveSpace)
      END;
      MoveRightToGap(I, rlink, right)
    END
  END IntervalShiftRightEnd;

  (* IntervalShiftLeftEnd(I): I's left end moved one place right *)
  PROCEDURE IntervalShiftLeftEnd(VAR I: Interval);
    VAR llink, left, y, lgap, tlink: Node; lg: N.GapObj; jn: BOOLEAN;
  BEGIN
    ASSERT(I.class # atEnd, broken);

    (* left, I's leftmost definite object *)
    llink := I.llink; left := NIL;
    L.NextDefinite(x, llink, left);
    ASSERT(llink # x, broken);

    (* lgap, the first true breakpoint after left *)
    L.NextDefiniteWithGap(x, llink, y, lgap, jn);
    ASSERT(llink # x, broken);
    lg := lgap(N.GapObj);

    (* the width of I without left and lgap *)
    IF lg.gap.mode = N.tabMode THEN
      ASSERT((I.tabCount > 0) OR (L.Up(lgap) = I.rlink), broken);
      I.tabCount := (I.tabCount - 1) MOD 256;
      IF I.tabCount = 0 THEN DEC(I.natWidth, lg.saveSpace) END
    ELSIF I.tabCount = 0 THEN
      DEC(I.natWidth, lg.saveSpace + N.Size(left, colm));
      DEC(I.spaceWidth, lg.saveSpace)
    ELSIF I.tabCount = 1 THEN
      DEC(I.widthToTab, lg.saveSpace + N.Size(left, colm))
    (* else no change, since tabs hide it *)
    END;
    I.llink := L.Up(lgap);
    IF I.llink = I.rlink THEN
      I.class := emptyInterval; I.badness := tooTightBad + 1
    ELSE
      IF lg.saveCwid # NIL THEN
        tlink := L.NextDown(L.Up(lg.saveCwid));
        IF tlink.kind = N.acat THEN I.cwid := lg.saveCwid
        ELSE I.cwid := L.Child(tlink)
        END
      END;
      SetIntervalBadness(I);
      IF lg.gap.nobreak OR ~hyphAllowed & ((lg.gap.mode = N.hyphMode)
        OR (lg.gap.mode = N.addHyph)) THEN
        I.class := unbreakableLeft
      END
    END
  END IntervalShiftLeftEnd;

  (* whether words x and y look alike, but for their text *)
  PROCEDURE Alike(x, y: N.Item): BOOLEAN;
  BEGIN
    RETURN (x.wordFont = y.wordFont)
      & (x.wordColour = y.wordColour)
      & (x.wordUnderlineColour = y.wordUnderlineColour)
      & (x.wordTexture = y.wordTexture)
      & (x.wordOutline = y.wordOutline)
      & (x.wordLanguage = y.wordLanguage)
      & (x.wordBaselinemark = y.wordBaselinemark)
      & (x.wordStrut = y.wordStrut)
      & (x.wordLigatures = y.wordLigatures)
      & (x.underline = y.underline)
  END Alike;

  (* whether line style s is adjusted *)
  PROCEDURE Adjusted(VAR s: N.Style): BOOLEAN;
  BEGIN
    RETURN (s.displayStyle = N.displayAdjust)
      OR (s.displayStyle = N.displayOutdent)
  END Adjusted;

BEGIN
  ASSERT(x.kind = N.acat, broken);
  xo := x(N.Object); N.GetPos(x, pos);
  hyphUsed := FALSE; outdentMargin := 0;

  IF multi = NIL THEN
    (* maxWidth, the first line's width, and etcWidth, the others' *)
    maxWidth := Min(c.fc, c.bfc);
    IF (xo.saveStyle.displayStyle = N.displayOutdent)
      OR (xo.saveStyle.displayStyle = N.displayORagged) THEN
      outdentMargin := xo.saveStyle.outdentLen;
      etcWidth := maxWidth - outdentMargin
    ELSE etcWidth := maxWidth
    END;
    ASSERT(N.Size(x, colm) > maxWidth, broken);

    (* if the column is ridiculously narrow, give up *)
    IF maxWidth <= 2 * F.Size(xo.saveStyle.font, x) THEN
      D.Begin(14, 6, "paragraph deleted (assigned width %s is too narrow)",
        D.warn, pos);
      LS.Clear(b); G.EchoLength(b, maxWidth); D.S(b.s^); D.End;
      w := L.MakeWord(N.word, "", pos);
      w.wordFont := xo.saveStyle.font;
      StyleAttrs(w, xo.saveStyle);
      N.SetSize(w, colm, 0, 0);
      L.ReplaceNode(w, x);
      L.DisposeObject(x);
      RETURN w
    END
  ELSE maxWidth := 0; etcWidth := 0  (* not used *)
  END;

  (* add &1rt {} to the end of the paragraph *)
  gp := L.NewGapObj(); gp.hspace := 1; gp.vspace := 0;
  N.SetGap(gp.gap, FALSE, FALSE, TRUE, N.availUnit, N.tabMode, 1 * N.fr);
  tmp := L.MakeWord(N.word, "1rt", pos);
  L.Link(gp, tmp); L.Link(x, gp);
  L.Link(x, EmptyWord(pos));

  (* make each gap in the shadow of one before it unbreakable *)
  IF extendUnbreakable THEN
    L.FirstDefinite(x, link, yy, jn);
    ASSERT(link # x, broken);
    f := N.Size(yy, colm); maxF := f; prev := yy;
    L.NextDefiniteWithGap(x, link, yy, g, jn);
    WHILE link # x DO
      gp := g(N.GapObj);
      f := f + G.MinGap(N.Fwd(prev, colm), N.Back(yy, colm), N.Fwd(yy, colm),
        gp.gap) - N.Fwd(prev, colm) + N.Back(yy, colm);
      IF f < maxF THEN
        IF gp.gap.units = N.fixedUnit THEN gp.gap.nobreak := TRUE END
      ELSE maxF := f
      END;
      prev := yy;
      L.NextDefiniteWithGap(x, link, yy, g, jn)
    END
  END;

  (* hyphenate, if hyphenation is on, but not on the first pass *)
  IF xo.saveStyle.hyphStyle = N.hyphUndef THEN
    D.Error(14, 7, "hyphen or nohyphen option missing", D.fatal, pos)
  END;
  hyphAllowed := FALSE;

  (* I from the first interval on, bestI the best ending where I ends *)
  LOOP
    IntervalInit(I); bestI := I;
    WHILE I.class # atEnd DO
      CASE I.class OF
      | tooLoose, emptyInterval, unbreakableRight:
        (* too loose, so save the best and shift the right end *)
        IF (I.class = emptyInterval)
          OR (I.class = tooLoose) & (bestI.badness <= I.badness) THEN
          I := bestI
        END;
        IntervalShiftRightEnd(I);
        bestI := I
      | loose, tight, tooTight, unbreakableLeft, tabOverlap:
        (* reasonable, so check the best, then shift the left end *)
        IF (I.class <= tooTight) & (I.badness < bestI.badness) THEN
          bestI := I
        END;
        IntervalShiftLeftEnd(I)
      END
    END;
    IF canHyphenate & (bestI.badness > hyphBad) THEN
      (* bad enough to be worth a second try, hyphenating *)
      x := Hyph.Hyphenate(x); xo := x(N.Object);
      canHyphenate := FALSE;
      hyphAllowed := TRUE;
      hyphUsed := TRUE
    ELSE EXIT
    END
  END;

  IF I.llink = x THEN
    (* one line: as it did not fit to begin with, a large word was
       discarded, or the line was only slightly tight *)
    IF multi = NIL THEN
      res := xo; N.SetSize(res, colm, 0, maxWidth)
    ELSE
      res := L.NewObject(N.vcat); res.adjustCat := FALSE;
      L.ReplaceNode(res, x);
      L.Link(res, x)
    END
  ELSE
    res := L.NewObject(N.vcat); res.adjustCat := FALSE;
    N.SetSize(res, colm, 0, maxWidth);
    L.ReplaceNode(res, x);
    llink := I.llink;

    (* break off x's lines, from the last *)
    WHILE llink # x DO
      y := L.NewObject(N.acat);
      y.adjustCat := xo.adjustCat;
      y.pos := xo.pos;
      y.saveStyle := xo.saveStyle;
      IF (L.Down(res) # res) & Adjusted(y.saveStyle) THEN
        y.saveStyle.displayStyle := N.displayDoAdjust
      END;
      N.SetSize(y, colm, 0, maxWidth);

      IF xo.saveStyle.marginkerning THEN
        (* the line's first object, if a word, may stand out *)
        t := L.NextDown(llink); yy := L.Child(t);
        IF N.IsWord(yy.kind) THEN KernWordLeftMargin(yy(N.Word), t) END
      END;

      (* outdented: put 2.0f @Wide & before the line *)
      IF (xo.saveStyle.displayStyle = N.displayOutdent)
        OR (xo.saveStyle.displayStyle = N.displayORagged) THEN
        t2 := L.NewObject(N.wide);
        N.SetConstraint(t2.constraint, max, outdentMargin, max);
        N.SetSize(t2, colm, 0, outdentMargin);
        t2.underline := N.underOff;
        L.Link(t2, EmptyWord(pos));
        L.Link(y, t2);
        L.Link(y, ZeroGap(0, N.edgeMode))
      END;

      (* the line goes under y *)
      L.TransferLinks(L.NextDown(llink), x, y);

      (* a hyphen at the end of the line before, if lgap is ADD_HYPH *)
      t := L.Child(llink); gp := t(N.GapObj);
      IF gp.gap.mode = N.addHyph THEN
        (* the word the hyphen goes with, for its underline and font:
           x's last is lgap, so the one before *)
        t := L.Child(L.PrevDown(L.LastDown(x)));
        ASSERT(N.IsWord(t.kind), broken);
        z := ZeroGap(0, N.addHyph);
        z.underline := t(N.Item).underline;
        L.Link(x, z);
        N.GetPos(y, pos);
        w := L.MakeWord(N.word, "-", pos);
        CopyAttrs(w, t(N.Item));
        w.wordHyph := xo.saveStyle.hyphStyle = N.hyphOn;
        w.underline := t(N.Item).underline;
        F.WordSize(w);
        IF xo.saveStyle.marginkerning THEN
          N.SetSize(w, colm, 0, 0)  (* the hyphen stands out *)
        END;
        L.Link(x, w)
      ELSIF xo.saveStyle.marginkerning THEN
        (* the line's last object, if a word, may stand out *)
        t := L.Child(L.PrevDown(L.LastDown(x)));
        IF N.IsWord(t.kind) THEN KernWordRightMargin(t(N.Word), x) END
      END;

      (* y goes first in res; lgap becomes the gap between lines *)
      L.Link(L.NextDown(res), y);
      L.MoveLink(llink, L.NextDown(res), N.parent);
      gp.hspace := 0; gp.vspace := 1;
      gp.gap := xo.saveStyle.lineGap;
      IF L.Down(gp) # gp THEN L.DisposeChild(L.Down(gp)) END;

      llink := gp.savePrev
    END;

    (* the first line, x *)
    L.Link(L.NextDown(res), x);
    N.SetSize(x, colm, 0, maxWidth);
    IF Adjusted(xo.saveStyle) THEN
      xo.saveStyle.displayStyle := N.displayDoAdjust
    END;

    (* a last line of only the {} of the final &1rt {} goes, with the
       gap before it; otherwise the &1rt {} goes, to help clines *)
    yy := L.Child(L.LastDown(res));
    IF L.Down(yy) = L.LastDown(yy) THEN
      L.DisposeChild(L.LastDown(res));
      ASSERT(L.Down(res) # L.LastDown(res), broken);
      L.DisposeChild(L.LastDown(res))
    ELSE
      t := L.Child(L.LastDown(yy));
      ASSERT((t.kind = N.word) & (t(N.Word).text[0] = 0X), broken);
      L.DisposeChild(L.LastDown(yy));
      t := L.Child(L.LastDown(yy));
      ASSERT(t.kind = N.gapObj, broken);
      L.DisposeChild(L.LastDown(yy))
    END;

    (* the first and last gaps between lines may be unbreakable *)
    IF xo.saveStyle.nobreakfirst & (L.Down(res) # L.LastDown(res)) THEN
      t := L.Child(L.NextDown(L.Down(res)));
      ASSERT(t.kind = N.gapObj, broken);
      t(N.GapObj).gap.nobreak := TRUE
    END;
    IF xo.saveStyle.nobreaklast & (L.Down(res) # L.LastDown(res)) THEN
      t := L.Child(L.PrevDown(L.LastDown(res)));
      ASSERT(t.kind = N.gapObj, broken);
      t(N.GapObj).gap.nobreak := TRUE
    END;

    (* the last line's width again, as it may now be less *)
    ASSERT(L.LastDown(res) # res, broken);
    yy := L.Child(L.LastDown(res));
    L.FirstDefinite(yy, link, t, jn);
    ASSERT(link # yy, broken);
    f := N.Back(t, colm); prev := t;
    L.NextDefiniteWithGap(yy, link, t, g, jn);
    WHILE link # yy DO
      f := f + G.MinGap(N.Fwd(prev, colm), N.Back(t, colm), N.Fwd(t, colm),
        g(N.GapObj).gap);
      prev := t;
      L.NextDefiniteWithGap(yy, link, t, g, jn)
    END;
    yy(N.Sized).fwd[colm] := Min(max, f + N.Fwd(prev, colm));

    (* an oversize last line is adjusted *)
    IF N.Size(yy, colm) > maxWidth THEN
      yy(N.Object).saveStyle.displayStyle := N.displayDoAdjust
    END
  END;

  (* join the hyphenated words not broken, so that they kern *)
  IF hyphUsed & (res.kind = N.vcat) THEN
    link := L.Down(res);
    WHILE link # res DO
      yy := L.Child(link);
      IF yy.kind = N.acat THEN
        ylink := L.Down(yy);
        WHILE ylink # yy DO
          t := L.Child(ylink);
          IF (t.kind = N.gapObj) & (t(N.GapObj).gap.width = 0)
            & (t(N.GapObj).gap.mode = N.addHyph) THEN
            prev := L.Child(L.PrevDown(ylink));
            next := L.Child(L.NextDown(ylink));
            IF N.IsWord(prev.kind) & N.IsWord(next.kind)
              & Alike(prev(N.Item), next(N.Item)) THEN
              IF (prev.kind = N.qword) OR (next.kind = N.qword) THEN
                kind := N.qword
              ELSE kind := N.word
              END;
              tmp := L.MakeWordTwo(kind, prev(N.Word).text^,
                next(N.Word).text^, prev(N.Item).pos);
              CopyAttrs(tmp, prev(N.Item));
              tmp.wordHyph := prev(N.Item).wordHyph;
              F.WordSize(tmp);
              tmp.underline := prev(N.Item).underline;
              L.MoveLink(ylink, tmp, N.child);
              L.DisposeChild(L.Up(prev));
              L.DisposeChild(L.Up(next))
            END
          END;
          ylink := L.NextDown(ylink)
        END
      END;
      link := L.NextDown(link)
    END
  END;

  RETURN res
END FillObject;

BEGIN
  hyphWord := NIL
END LoutFill.
