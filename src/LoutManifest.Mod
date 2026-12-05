MODULE LoutManifest;
(* LoutManifest: manifesting objects, from z08.c (SetUnderline,
   insert_split and ReplaceWithSplit, ManifestCat, ManifestCase,
   ManifestTg, ManifestCl and Manifest), with z32.c's Next, which only
   Manifest calls. ReplaceWithTidy is LoutTidy's, GetScaleFactor
   LoutStyle's.

   Manifest turns a parse tree of closures into an object ready for
   sizing: closures that can be are expanded, the style is pushed down
   to the words and paragraphs, the gaps are worked out, and the
   threads joining objects on a mark are built, with SPLIT objects
   where they meet. Fonts, languages, filters and galleys are reached
   through LoutHooks until their phases.

   Where this differs from the C (PLAN.md, upstream bugs 22 to 28):
   - @IncludeGraphic with a bad parameter left the depth of expansion
     one too deep, so that each counted towards fatal 8.40;
   - Next looped for ever on an index among a concatenation's children,
     lost a word's @Strut, and overflowed on a number of more than nine
     digits; the number is incremented as a string of digits here;
   - @Plus and @Minus overflowed: their operands are read as sscanf's
     %d would read them, one out of an int's range gives ???, and the
     result is exact;
   - warnings 8.11 and 8.12 printed an object that is not a word as if
     it were one; ??? is printed instead;
   - @SetContext kept a pointer to its caller's style, which the
     context outlives in the styles saved in objects; a copy is kept.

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
  L := LoutList, S := LoutSymbols, T := LoutTokens, C := LoutCommand,
  H := LoutHooks, E := LoutEnv, Tidy := LoutTidy, Gaps := LoutGaps,
  St := LoutStyle, Col := LoutColour, Libc := LoutLibc, Ch := LoutChars,
  LoutText;

CONST
  broken = 105;     (* halt: the object graph is not as Manifest needs *)
  maxDepth = 2000;  (* MAX_DEPTH: of symbol expansion *)

TYPE
  Node = N.Node;
  (* bthr and fthr: the threads to be made upwards and leftwards, and
     downwards and rightwards, indexed by colm and rowm; NIL for none *)
  Threads* = ARRAY 2 OF Node;

VAR
  nbt, nft: Threads;   (* no threads *)
  ntarget, nenclose: Node;  (* no target, nothing to enclose in; NIL *)
  depth: INTEGER;      (* of Manifest's recursion *)

PROCEDURE ^ Manifest*(x, env: Node; VAR style: N.Style; bthr, fthr: Threads;
  VAR target, crs: Node; ok, needExpand: BOOLEAN; VAR enclose: Node;
  fcr: BOOLEAN): Node;

(* Small things *)

PROCEDURE Text(x: Node): LS.String;
  VAR w: N.Word;
BEGIN w := x(N.Word); RETURN w.text
END Text;

PROCEDURE Pos(x: Node; VAR p: D.Pos);
BEGIN N.GetPos(x, p)
END Pos;

PROCEDURE CopyPos(x, from: Node);
  VAR i: N.Item;
BEGIN i := x(N.Item); N.GetPos(from, i.pos)
END CopyPos;

PROCEDURE Sym(x: Node): N.Symbol;
BEGIN RETURN x(N.Symbol)
END Sym;

PROCEDURE Actual(x: Node): N.Symbol;
  VAR a: Node;
BEGIN a := T.Actual(x); RETURN a(N.Symbol)
END Actual;

PROCEDURE IsWordNode(x: Node): BOOLEAN;
BEGIN RETURN N.IsWord(x.kind)
END IsWordNode;

PROCEDURE IsWordText(x: Node; s: ARRAY OF CHAR): BOOLEAN;
  VAR t: LS.String;
BEGIN
  IF N.IsWord(x.kind) THEN t := Text(x); RETURN LS.Equal(t^, s)
  ELSE RETURN FALSE
  END
END IsWordText;

PROCEDURE SetUnderlineFlag(x: Node; u: INTEGER);
  VAR i: N.Item;
BEGIN i := x(N.Item); i.underline := u
END SetUnderlineFlag;

PROCEDURE EmptyWord(x: Node): Node;
  VAR p: D.Pos;
BEGIN Pos(x, p); RETURN L.MakeWord(N.word, "", p)
END EmptyWord;

(* The gap object at link *)
PROCEDURE GapAt(link: Node): N.GapObj;
  VAR g: Node;
BEGIN g := L.Child(link); RETURN g(N.GapObj)
END GapAt;

(* The kind of x's first child *)
PROCEDURE FirstKind(x: Node): INTEGER;
  VAR y: Node;
BEGIN y := L.Child(L.Down(x)); RETURN y.kind
END FirstKind;

(* Whether closure z invokes a parameter *)
PROCEDURE IsParClosure(z: Node): BOOLEAN;
  VAR a: N.Symbol;
BEGIN a := Actual(z); RETURN N.IsPar(a.kind)
END IsParClosure;

(* A message with one string argument *)
PROCEDURE Error1(set, num: INTEGER; fmt: ARRAY OF CHAR; kind: INTEGER;
                 x: Node; a: ARRAY OF CHAR);
  VAR p: D.Pos;
BEGIN Pos(x, p); D.Begin(set, num, fmt, kind, p); D.S(a); D.End
END Error1;

(* The style's font and the rest, given to word y, as Manifest does in
   three places *)
PROCEDURE SetWordStyle(y: Node; VAR style: N.Style);
  VAR w: N.Word;
BEGIN
  w := y(N.Word);
  w.wordFont := style.font;
  w.wordColour := style.colour;
  w.wordUnderlineColour := style.underlineColour;
  w.wordTexture := style.texture;
  w.wordOutline := style.outline;
  w.wordLanguage := style.language;
  w.wordBaselinemark := style.baselinemark;
  w.wordStrut := style.strut;
  w.wordLigatures := style.ligatures;
  w.wordHyph := style.hyphStyle = N.hyphOn
END SetWordStyle;

(* Whether words a and b were given the same style *)
PROCEDURE SameWordStyle(a, b: Node): BOOLEAN;
  VAR p, q: N.Word;
BEGIN
  p := a(N.Word); q := b(N.Word);
  RETURN (p.wordFont = q.wordFont) & (p.wordColour = q.wordColour)
    & (p.wordUnderlineColour = q.wordUnderlineColour)
    & (p.wordTexture = q.wordTexture) & (p.wordOutline = q.wordOutline)
    & (p.wordLanguage = q.wordLanguage)
    & (p.wordBaselinemark = q.wordBaselinemark)
    & (p.wordStrut = q.wordStrut) & (p.wordLigatures = q.wordLigatures)
END SameWordStyle;

(* Word y's style, all of it, from word x; the C's Next copied all but
   word_strut, and the ACAT case all, with word_hyph *)
PROCEDURE CopyWordStyle(y, x: Node);
  VAR p, q: N.Word;
BEGIN
  p := y(N.Word); q := x(N.Word);
  p.wordFont := q.wordFont; p.wordColour := q.wordColour;
  p.wordUnderlineColour := q.wordUnderlineColour;
  p.wordTexture := q.wordTexture; p.wordOutline := q.wordOutline;
  p.wordLanguage := q.wordLanguage;
  p.wordBaselinemark := q.wordBaselinemark; p.wordStrut := q.wordStrut;
  p.wordLigatures := q.wordLigatures; p.wordHyph := q.wordHyph;
  p.textMap := q.textMap
END CopyWordStyle;

(* SetUnderline(x): x, and each object of x if it is a paragraph,
   underlined *)
PROCEDURE SetUnderline(x: Node);
  VAR link: Node;
BEGIN
  IF x.kind = N.acat THEN
    link := L.Down(x);
    WHILE link # x DO SetUnderline(L.Child(link)); link := L.NextDown(link) END
  END;
  SetUnderlineFlag(x, N.underOn)
END SetUnderline;

(* insert_split(x, bthr, fthr): x replaced by a SPLIT, with a thread
   in each direction asked for *)
PROCEDURE InsertSplit(x: Node; VAR bthr, fthr: Threads): Node;
  VAR res, t: Node; o: N.Object; dim: INTEGER;
BEGIN
  ASSERT(x.kind # N.split, broken);
  res := L.New(N.split); CopyPos(res, x);
  L.ReplaceNode(res, x);
  FOR dim := N.colm TO N.rowm DO
    IF (bthr[dim] # NIL) OR (fthr[dim] # NIL) THEN
      IF dim = N.colm THEN t := L.New(N.colThr) ELSE t := L.New(N.rowThr) END;
      o := t(N.Object);
      o.thrState := N.notSized;
      o.fwd[1 - dim] := 0;   (* will hold the largest frame size *)
      o.back[1 - dim] := 0;  (* will hold the largest frame origin *)
      CopyPos(t, x);
      L.Link(res, t); L.Link(t, x);
      IF bthr[dim] # NIL THEN L.Link(bthr[dim], t) END;
      IF fthr[dim] # NIL THEN L.Link(fthr[dim], t) END
    ELSE L.Link(res, x)
    END
  END;
  RETURN res
END InsertSplit;

(* ReplaceWithSplit(x, bthr, fthr): x replaced by a SPLIT, if threads
   are asked for *)
PROCEDURE ReplaceWithSplit(VAR x: Node; bthr, fthr: Threads);
BEGIN
  IF (bthr[N.rowm] # NIL) OR (bthr[N.colm] # NIL)
     OR (fthr[N.rowm] # NIL) OR (fthr[N.colm] # NIL) THEN
    x := InsertSplit(x, bthr, fthr)
  END
END ReplaceWithSplit;

(* The cross references in crs, if any, inserted before link, as
   indexes; crs is then NIL *)
PROCEDURE Insinuate(VAR crs: Node; link: Node);
BEGIN
  L.TransferLinks(L.Down(crs), crs, link);
  L.DisposeObject(crs);
  crs := NIL
END Insinuate;

(* x, a word or object to be manifested as though it were the object
   it replaces, z, which is disposed of *)
PROCEDURE ReplaceBy(y, x: Node): Node;
BEGIN L.ReplaceNode(y, x); L.DisposeObject(x); RETURN y
END ReplaceBy;

(* Next (z32) *)

(* Next(x, done): x with its last number incremented, if it has one,
   and then done; the C's increment, always 1, is not a parameter.
   The digits are incremented as a string, which the C's sscanf and
   int could not hold beyond nine of them. *)
PROCEDURE Next(x: Node; VAR done: BOOLEAN): Node;
  VAR y, link: Node; t: LS.String; b: LS.Buffer; l, r, i, j: LONGINT;
    it: N.Item; p: D.Pos;
  PROCEDURE Digit(c: CHAR): BOOLEAN;
  BEGIN RETURN (c >= "0") & (c <= "9")
  END Digit;
BEGIN
  CASE x.kind OF
  | N.word, N.qword:
    t := Text(x);
    r := LS.Length(t^) - 1;
    WHILE (r >= 0) & ~Digit(t[r]) DO DEC(r) END;
    IF r >= 0 THEN
      l := r - 1;
      WHILE (l >= 0) & Digit(t[l]) DO DEC(l) END;
      (* the number is t[l+1..r]; its leading zeros go, as sscanf's *)
      LS.Clear(b);
      FOR i := 0 TO l DO LS.Char(b, t[i]) END;
      i := l + 1;
      WHILE (i < r) & (t[i] = "0") DO INC(i) END;
      j := r;
      WHILE (j >= i) & (t[j] = "9") DO DEC(j) END;
      (* the digits before j unchanged, j's incremented, the nines after
         it made zeros; if all are nines, a 1 before the zeros *)
      IF j < i THEN LS.Char(b, "1") END;
      FOR l := i TO j - 1 DO LS.Char(b, t[l]) END;
      IF j >= i THEN LS.Char(b, CHR(ORD(t[j]) + 1)) END;
      FOR l := j + 1 TO r DO LS.Char(b, "0") END;
      i := r + 1;
      WHILE t[i] # 0X DO LS.Char(b, t[i]); INC(i) END;
      IF b.len >= N.maxBuff THEN
        Pos(x, p);
        D.Begin(32, 1, "word %s is too long", D.fatal, p); D.S(b.s^); D.End
      END;
      Pos(x, p);
      y := L.MakeWord(x.kind, b.s^, p);
      CopyWordStyle(y, x);
      it := x(N.Item); SetUnderlineFlag(y, it.underline);
      L.MergeNode(y, x); x := y;
      done := TRUE
    END

  | N.incgraphic, N.sincgraphic, N.gapObj, N.closure, N.nullClos,
    N.pageLabel, N.cross, N.forceCross, N.startHvspan, N.startHspan,
    N.startVspan, N.hspan, N.vspan, N.endHeader, N.clearHeader, N.head:
    (* nothing to increment; a galley (head) is not looked into, where
       the C fails its assert (upstream bug 79) *)

  | N.beginHeader, N.setHeader, N.oneCol, N.oneRow, N.wide, N.high,
    N.hshift, N.vshift, N.hcontract, N.vcontract, N.hlimited, N.vlimited,
    N.hexpand, N.vexpand, N.padjust, N.hadjust, N.vadjust, N.hmirror,
    N.vmirror, N.hscale, N.vscale, N.hcover, N.vcover, N.rotate,
    N.background, N.scale, N.kernShrink, N.split, N.plainGraphic,
    N.graphic, N.linkSource, N.linkDest, N.linkDestNull, N.linkUrl,
    N.setContext, N.getContext:
    y := Next(L.Child(L.LastDown(x)), done)

  | N.acat, N.colThr, N.rowThr, N.hcat, N.vcat:
    (* the last child that has a number; the C stayed on an index
       for ever *)
    link := L.LastDown(x);
    WHILE (link # x) & ~done DO
      y := L.Child(link);
      IF ~N.IsIndex(y.kind) THEN y := Next(y, done) END;
      IF ~done THEN link := L.PrevDown(link) END
    END
  ELSE HALT(broken)
  END;
  RETURN x
END Next;

(* The parts of Manifest *)

(* ManifestCat: Manifest of HCAT or VCAT x *)
PROCEDURE ManifestCat(x, env: Node; VAR style: N.Style; bthr, fthr: Threads;
                      VAR target, crs: Node; ok: BOOLEAN; VAR enclose: Node;
                      fcr: BOOLEAN): Node;
  VAR bt, ft: Threads; y, z, link, gaplink, firstBt, lastFt, llink, rlink,
    lthread, rthread: Node;
    g: N.GapObj; o: N.Item; par, perp, resInc: INTEGER;
    stillBacking, goesThrough: BOOLEAN;
    newStyle, gapStyle: N.Style; zo: N.Object;
BEGIN
  newStyle := style; o := x(N.Item);
  IF x.kind = N.hcat THEN
    par := N.rowm; o.adjustCat := style.hadjust; newStyle.hadjust := FALSE
  ELSE
    par := N.colm; o.adjustCat := style.vadjust; newStyle.vadjust := FALSE
  END;
  perp := 1 - par;
  link := L.Down(x);
  gaplink := L.NextDown(link);
  ASSERT((link # x) & (gaplink # x), broken);
  y := L.Child(link); g := GapAt(gaplink);

  (* the threads of y *)
  bt[perp] := bthr[perp];
  ft[perp] := fthr[perp];
  IF bthr[par] # NIL THEN firstBt := L.New(N.thread) ELSE firstBt := NIL END;
  bt[par] := firstBt;
  IF g.gap.join THEN ft[par] := L.New(N.thread) ELSE ft[par] := NIL END;
  stillBacking := firstBt # NIL;

  (* manifest y, and insinuate any cross references *)
  y := Manifest(y, env, newStyle, bt, ft, target, crs, ok, FALSE, enclose, fcr);
  IF (x.kind = N.vcat) & ok & (crs # NIL) THEN Insinuate(crs, link) END;

  (* the rest of the children *)
  WHILE g # NIL DO
    (* manifest the gap object, store it in g's gap, add perp threads *)
    ASSERT(g.kind = N.gapObj, broken);
    ASSERT(L.Down(g) # g, broken);
    z := L.Child(L.Down(g));
    z := Manifest(z, env, newStyle, nbt, nft, ntarget, crs, FALSE, FALSE,
      enclose, fcr);
    IF z.kind = N.acat THEN zo := z(N.Object); gapStyle := zo.saveStyle
    ELSE gapStyle := style
    END;
    z := Tidy.ReplaceWithTidy(z, Tidy.acatTidy);
    Gaps.GetGap(z, gapStyle, g.gap, resInc);
    IF bt[perp] # NIL THEN L.Link(bt[perp], g) END;
    IF ft[perp] # NIL THEN L.Link(ft[perp], g) END;

    (* the next child y, and the gap after it, if any *)
    link := L.NextDown(gaplink);
    ASSERT(link # x, broken);
    y := L.Child(link);
    gaplink := L.NextDown(link);
    IF gaplink = x THEN g := NIL ELSE g := GapAt(gaplink) END;

    (* the threads of y *)
    lastFt := ft[par];
    IF ft[par] # NIL THEN bt[par] := L.New(N.thread) ELSE bt[par] := NIL END;
    IF g # NIL THEN
      IF g.gap.join THEN ft[par] := L.New(N.thread) ELSE ft[par] := NIL END
    ELSIF fthr[par] # NIL THEN ft[par] := L.New(N.thread)
    ELSE ft[par] := NIL
    END;

    (* manifest y, and insinuate any cross references *)
    y := Manifest(y, env, newStyle, bt, ft, target, crs, ok, FALSE, enclose, fcr);
    IF (x.kind = N.vcat) & ok & (crs # NIL) THEN Insinuate(crs, link) END;

    IF bt[par] # NIL THEN  (* the thread lists lastFt and bt[par] merge *)
      ASSERT(L.Down(bt[par]) # bt[par], broken);
      ASSERT((lastFt # NIL) & (L.Down(lastFt) # lastFt), broken);

      (* whether the marks run right through y in direction par *)
      goesThrough := FALSE;
      IF ft[par] # NIL THEN
        ASSERT(L.Down(ft[par]) # ft[par], broken);
        lthread := L.Child(L.LastDown(bt[par]));
        rthread := L.Child(L.LastDown(ft[par]));
        goesThrough := lthread = rthread
      END;

      (* merge the thread lists *)
      llink := L.Down(lastFt); rlink := L.Down(bt[par]);
      WHILE (llink # lastFt) & (rlink # bt[par]) DO
        lthread := L.Child(llink);
        rthread := L.Child(rlink);
        ASSERT(lthread # rthread, broken);
        L.MergeNode(lthread, rthread);
        llink := L.NextDown(llink);
        rlink := L.NextDown(rlink)
      END;

      (* back threads left over go to firstBt, if still backing *)
      IF (rlink # bt[par]) & stillBacking THEN
        L.TransferLinks(rlink, bt[par], firstBt)
      END;
      L.DisposeObject(bt[par]);

      (* forward threads left over go to ft[par], if going through *)
      IF (llink # lastFt) & goesThrough THEN
        L.TransferLinks(llink, lastFt, ft[par])
      END;
      L.DisposeObject(lastFt);

      IF ~goesThrough THEN stillBacking := FALSE END
    ELSE stillBacking := FALSE
    END
  END;

  (* export the par threads *)
  IF fthr[par] # NIL THEN L.MergeNode(fthr[par], ft[par]) END;
  IF bthr[par] # NIL THEN L.MergeNode(bthr[par], firstBt) END;
  RETURN x
END ManifestCat;

(* ManifestCase: Manifest of CASE x *)
PROCEDURE ManifestCase(x, env: Node; VAR style: N.Style; bthr, fthr: Threads;
                       VAR target, crs: Node; ok: BOOLEAN; VAR enclose: Node;
                       fcr: BOOLEAN): Node;
  VAR y, tag, ylink, yield, ytag, zlink, res, z, firsttag, firstres: Node;
    p: D.Pos; tagText, firstText: LS.String; stop, viaBackEnd: BOOLEAN;
    psRes: Node;

  (* whether ytag, a word, chooses its yield *)
  PROCEDURE Chosen(ytag: Node): BOOLEAN;
    VAR s, t: LS.String;
  BEGIN
    s := Text(ytag);
    IF N.IsWord(tag.kind) THEN
      t := Text(tag);
      IF LS.Equal(s^, t^) THEN RETURN TRUE END
    END;
    RETURN LS.Equal(s^, "else")
  END Chosen;

  (* the PostScript branch's result, if ytag names it *)
  PROCEDURE NotePostScript(ytag, yield: Node);
    VAR s: LS.String;
  BEGIN
    s := Text(ytag);
    IF viaBackEnd & (psRes = NIL) & LS.Equal(s^, "PostScript") THEN
      psRes := L.Child(L.LastDown(yield))
    END
  END NotePostScript;

BEGIN
  (* the left parameter, the tag *)
  tag := L.Child(L.Down(x));
  (* Decision 22: under -PDF, @BackEnd @Case takes its PostScript
     branch where it has one, since the PDF back end runs the
     packages' PostScript (PLAN.md, Phase 14.2) *)
  viaBackEnd := (tag.kind = N.backend) & (C.backEnd = C.pdf);
  psRes := NIL;
  tag := Manifest(tag, env, style, nbt, nft, ntarget, crs, FALSE, FALSE,
    nenclose, fcr);
  tag := Tidy.ReplaceWithTidy(tag, Tidy.acatTidy);

  (* the right parameter, as an ACAT *)
  y := L.Child(L.LastDown(x));
  IF y.kind = N.yield THEN
    z := L.New(N.acat);
    L.MoveLink(L.Up(y), z, N.parent);
    L.Link(x, z);
    y := z
  END;
  IF y.kind # N.acat THEN
    Error1(8, 7, "%s deleted (right parameter is malformed)", D.warn, y, K.case);
    y := ReplaceBy(EmptyWord(x), x);
    RETURN Manifest(y, env, style, bthr, fthr, target, crs, ok, FALSE,
      enclose, fcr)
  END;

  (* res, the case chosen *)
  res := NIL; firsttag := NIL; firstres := NIL;
  ylink := L.Down(y); stop := FALSE;
  WHILE (ylink # y) & ((res = NIL) OR viaBackEnd & (psRes = NIL)) & ~stop DO
    yield := L.Child(ylink);
    IF yield.kind = N.gapObj THEN (* skip it *)
    ELSIF yield.kind # N.yield THEN
      Error1(8, 8, "%s expected here", D.warn, yield, K.yield);
      stop := TRUE
    ELSE
      ytag := L.Child(L.Down(yield));
      ytag := Manifest(ytag, env, style, nbt, nft, ntarget, crs, FALSE, FALSE,
        nenclose, fcr);
      ytag := Tidy.ReplaceWithTidy(ytag, Tidy.acatTidy);
      IF N.IsWord(ytag.kind) THEN
        IF firsttag = NIL THEN
          firsttag := ytag; firstres := L.Child(L.LastDown(yield))
        END;
        NotePostScript(ytag, yield);
        IF (res = NIL) & Chosen(ytag) THEN res := L.Child(L.LastDown(yield)) END
      ELSIF ytag.kind = N.acat THEN
        z := ytag; zlink := L.Down(z);
        WHILE zlink # z DO
          ytag := L.Child(zlink);
          IF ytag.kind = N.gapObj THEN zlink := L.NextDown(zlink)
          ELSIF ~N.IsWord(ytag.kind) THEN
            Error1(8, 9, "error in left parameter of %s", D.warn, ytag, K.yield);
            zlink := z
          ELSE
            IF firsttag = NIL THEN
              firsttag := ytag; firstres := L.Child(L.LastDown(yield))
            END;
            NotePostScript(ytag, yield);
            IF (res = NIL) & Chosen(ytag) THEN
              res := L.Child(L.LastDown(yield))
            END;
            IF (res # NIL) & ~(viaBackEnd & (psRes = NIL)) THEN zlink := z
            ELSE zlink := L.NextDown(zlink)
            END
          END
        END
      ELSE
        Error1(8, 10, "error in left parameter of %s", D.warn, ytag, K.yield)
      END
    END;
    ylink := L.NextDown(ylink)
  END;
  IF psRes # NIL THEN res := psRes END;
  IF res = NIL THEN
    (* the C printed tag as a word when it was not one *)
    IF N.IsWord(tag.kind) THEN tagText := Text(tag)
    ELSE tagText := LS.New("???")
    END;
    Pos(tag, p);
    IF firsttag # NIL THEN
      firstText := Text(firsttag);
      D.Begin(8, 11, "replacing unknown %s option %s by %s", D.warn, p);
      D.S(K.case); D.S(tagText^); D.S(firstText^); D.End;
      res := firstres
    ELSE
      D.Begin(8, 12, "%s deleted (choice %s unknown)", D.warn, p);
      D.S(K.case); D.S(tagText^); D.End;
      y := ReplaceBy(EmptyWord(x), x);
      RETURN Manifest(y, env, style, bthr, fthr, target, crs, ok, FALSE,
        enclose, fcr)
    END
  END;

  (* the result, manifested, replaces x *)
  L.DeleteLink(L.Up(res));
  res := ReplaceBy(res, x);
  RETURN Manifest(res, env, style, bthr, fthr, target, crs, ok, FALSE,
    enclose, fcr)
END ManifestCase;

(* ManifestTg: Manifest of TAGGED x *)
PROCEDURE ManifestTg(x, env: Node; VAR style: N.Style; bthr, fthr: Threads;
                     VAR target, crs: Node; ok: BOOLEAN; VAR enclose: Node;
                     fcr: BOOLEAN): Node;
  VAR y, tag, z: Node; ci: N.Item; ay: N.Symbol; p: D.Pos; name: LS.String;

  (* x replaced by an empty word, manifested *)
  PROCEDURE Drop(): Node;
  BEGIN
    y := ReplaceBy(EmptyWord(x), x);
    RETURN Manifest(y, env, style, bthr, fthr, target, crs, ok, FALSE,
      enclose, fcr)
  END Drop;

BEGIN
  (* the first parameter must be a cross reference *)
  ASSERT((L.Down(x) # x) & (L.NextDown(L.Down(x)) # x)
    & (L.NextDown(L.NextDown(L.Down(x))) = x), broken);
  y := L.Child(L.Down(x));
  IF ~N.IsCross(y.kind) THEN
    y := Manifest(y, env, style, nbt, nft, ntarget, crs, FALSE, FALSE,
      nenclose, TRUE);
    IF ~N.IsCross(y.kind) THEN
      Error1(8, 13, "left parameter of %s is not a cross reference", D.warn,
        y, K.tagged);
      RETURN Drop()
    END
  END;

  (* the cross reference's parameters *)
  z := L.Child(L.Down(y));
  IF z.kind # N.closure THEN
    Error1(8, 14, "left parameter of %s must be a symbol", D.warn, y, K.tagged);
    RETURN Drop()
  END;
  ay := Actual(z);
  IF ~ay.hasTag THEN
    name := S.SymName(Actual(z)); Pos(z, p);
    D.Begin(8, 15, "symbol %s not allowed here (it has no %s)", D.warn, p);
    D.S(name^); D.S(K.tag); D.End;
    RETURN Drop()
  END;
  z := L.Child(L.NextDown(L.Down(y)));
  z := Manifest(z, env, style, nbt, nft, ntarget, crs, FALSE, FALSE,
    nenclose, fcr);
  z := Tidy.ReplaceWithTidy(z, Tidy.acatTidy);
  ci := y(N.Item);
  IF IsWordText(z, K.preceding) THEN ci.crossType := N.crossPrec
  ELSIF IsWordText(z, K.following) THEN ci.crossType := N.crossFoll
  ELSIF IsWordText(z, K.follOrPrec) THEN ci.crossType := N.crossFollOrPrec
  ELSE
    Pos(z, p);
    D.Begin(8, 16, "%s, %s or %s expected in left parameter of %s", D.warn, p);
    D.S(K.preceding); D.S(K.following); D.S(K.follOrPrec); D.S(K.tagged);
    D.End;
    RETURN Drop()
  END;

  (* the second parameter, the new key *)
  tag := L.Child(L.LastDown(x));
  tag := Manifest(tag, env, style, nbt, nft, ntarget, crs, FALSE, FALSE,
    nenclose, fcr);
  tag := Tidy.ReplaceWithTidy(tag, Tidy.wordTidy);
  IF ~N.IsWord(tag.kind) THEN
    Error1(8, 17, "right parameter of %s must be a simple word", D.warn, tag,
      K.tagged);
    RETURN Drop()
  END;

  (* the cross reference, with its new key, replaces x *)
  L.ReplaceNode(tag, z);
  L.DisposeObject(z);
  x := ReplaceBy(y, x);
  ReplaceWithSplit(x, bthr, fthr);
  RETURN x
END ManifestTg;

(* ManifestCl: Manifest of CLOSURE x *)
PROCEDURE ManifestCl(x, env: Node; VAR style: N.Style; bthr, fthr: Threads;
                     VAR target, crs: Node; ok, needExpand: BOOLEAN;
                     VAR enclose: Node; fcr: BOOLEAN): Node;
  VAR y, link, resEnv, holdEnv, holdEnv2, z, newz, command, prntEnv, par,
    s: Node;
    sym, ay, encl: N.Symbol; o: N.Object; hd: N.Head; symbolFree, expand: BOOLEAN;
    p: D.Pos; name, text: LS.String;
BEGIN
  sym := Actual(x);
  o := x(N.Object); o.saveStyle := style;

  (* enclose, if asked *)
  IF (enclose # NIL) & ((sym = S.galleySym) OR (sym = S.forceGalleySym)) THEN
    L.ReplaceNode(enclose, x);
    s := L.Child(L.Down(enclose));
    par := L.Child(L.Down(s));
    L.DisposeChild(L.Down(par));
    L.Link(par, x);
    x := enclose;
    enclose := NIL;
    RETURN Manifest(x, env, style, bthr, fthr, target, crs, ok, FALSE,
      enclose, fcr)
  END;

  (* expand the parameters where possible, and see if all are free *)
  symbolFree := TRUE;
  link := L.Down(x);
  WHILE link # x DO
    y := L.Child(link);
    ASSERT(y.kind = N.par, broken);
    ay := Actual(y);
    z := L.Child(L.Down(y));

    (* try to evaluate the actual parameter z *)
    IF ~N.IsWord(z.kind) & ~ay.hasPar THEN
      IF ay.isTag OR ay.isKey THEN
        z := Manifest(z, env, style, nbt, nft, ntarget, crs, FALSE, FALSE,
          nenclose, fcr);
        z := Tidy.ReplaceWithTidy(z, Tidy.wordTidy);
        IF ~N.IsWord(z.kind) THEN
          name := S.SymName(ay);
          Error1(8, 41, "this %s is not a sequence of one or more words",
            D.fatal, y, name^)
        END
      ELSIF z.kind = N.next THEN
        z := Manifest(z, env, style, nbt, nft, ntarget, crs, FALSE, FALSE,
          nenclose, fcr);
        z := Tidy.ReplaceWithTidy(z, Tidy.acatTidy)
      ELSIF (z.kind = N.closure) & IsParClosure(z) THEN
        (* whether z would come to something simple if expanded *)
        newz := E.ParameterCheck(z, env);
        IF newz # NIL THEN z := ReplaceBy(newz, z) END
      END
    END;
    IF ~N.IsWord(z.kind) THEN symbolFree := FALSE END;
    link := L.NextDown(link)
  END;

  (* if all the parameters are free of symbols, a smaller environment *)
  holdEnv2 := NIL;
  IF symbolFree & (sym.imports = NIL) & (sym.enclosing # S.startSym) THEN
    y := E.SearchEnv(env, sym.enclosing);
    IF (y # NIL) & (y.kind = N.closure) THEN
      prntEnv := L.Parent(L.Up(y));
      ASSERT(prntEnv.kind = N.env, broken);
      IF L.Down(prntEnv) = L.LastDown(prntEnv) THEN env := prntEnv
      ELSE env := E.SetEnv(y, NIL)
      END;
      holdEnv2 := L.New(N.acat); L.Link(holdEnv2, env)
    END
    (* the C's warning 8.18, symbol used outside its enclosing symbol,
       is disabled there *)
  END;

  IF sym.hasTarget & ~needExpand THEN
    (* a symbol with a target becomes an unsized galley *)
    y := L.New(N.head); hd := y(N.Head);
    CopyPos(hd, x);
    hd.actual := sym;
    hd.limiter := NIL; hd.optComponents := NIL; hd.optConstraints := NIL;
    hd.gallDir := sym.horizGalley;
    hd.readyGalls := NIL;
    hd.mustExpand := TRUE;
    hd.sized := FALSE;
    hd.seenNojoin := FALSE;
    L.ReplaceNode(hd, x);
    L.Link(hd, x);
    E.AttachEnv(env, x);
    H.SetTarget(hd);
    IF sym.hasEnclose THEN hd.encloseObj := H.BuildEnclose(hd)
    ELSE hd.encloseObj := NIL
    END;
    H.ClearHeaders(hd);
    x := hd;
    hd.threaded := (bthr[N.colm] # NIL) OR (fthr[N.colm] # NIL);
    ReplaceWithSplit(x, bthr, fthr)
  ELSE
    IF target = sym THEN target := NIL; expand := TRUE
    ELSIF needExpand THEN expand := TRUE
    ELSIF sym.usesGalley & ~sym.recursive THEN expand := TRUE
    ELSIF ~sym.indefinite & ~sym.recursive THEN expand := TRUE
    ELSIF sym.indefinite & (target # NIL) THEN expand := S.SearchUses(sym, target)
    ELSE expand := FALSE
    END;
    IF expand THEN
      (* expand the closure and manifest the result; cross references
         are always asked for, as in the C *)
      x := E.ClosureExpand(x, env, TRUE, crs, resEnv);
      holdEnv := L.New(N.acat); L.Link(holdEnv, resEnv);
      IF x.kind = N.filtered THEN
        ASSERT(sym.kind = N.rpar, broken);
        encl := Sym(sym.enclosing);
        ASSERT(encl.filter # NIL, broken);
        command := L.New(N.closure);
        CopyPos(command, x);
        o := command(N.Object); o.actual := encl.filter;
        H.FilterSetFileNames(x);
        command := Manifest(command, env, style, nbt, nft, ntarget, crs, FALSE,
          FALSE, nenclose, fcr);
        command := Tidy.ReplaceWithTidy(command, Tidy.wordTidy);
        IF ~N.IsWord(command.kind) THEN
          name := S.SymName(sym.enclosing); Pos(command, p);
          D.Begin(8, 19, "filter parameter of %s symbol is not simple",
            D.fatal, p);
          D.S(name^); D.End
        END;
        text := Text(command);
        y := H.FilterExecute(x, text^, resEnv);
        L.DisposeObject(command);
        x := ReplaceBy(y, x)
      END;
      x := Manifest(x, resEnv, style, bthr, fthr, target, crs, ok, FALSE,
        enclose, fcr);
      L.DisposeObject(holdEnv)
    ELSE
      E.AttachEnv(env, x);
      o := x(N.Object);
      o.threaded := (bthr[N.colm] # NIL) OR (fthr[N.colm] # NIL);
      ReplaceWithSplit(x, bthr, fthr)
    END
  END;
  IF holdEnv2 # NIL THEN L.DisposeObject(holdEnv2) END;
  RETURN x
END ManifestCl;

(* The last object before a gap, inside paragraphs and the like *)
PROCEDURE LastOf(z: Node): Node;
BEGIN
  WHILE (z.kind = N.acat) OR (z.kind = N.oneCol) OR (z.kind = N.oneRow)
     OR (z.kind = N.hcontract) OR (z.kind = N.vcontract) DO
    z := L.Child(L.LastDown(z))
  END;
  RETURN z
END LastOf;

(* Whether z is a word that ends a sentence, for SPACE_TROFF and
   SPACE_TEX *)
PROCEDURE EndsSentence(z: Node; lcPrec: BOOLEAN): BOOLEAN;
  VAR t: LS.String; n: LONGINT;
BEGIN
  IF N.IsWord(z.kind) THEN
    t := Text(z); n := LS.Length(t^);
    RETURN (n > 0) & H.LanguageSentenceEnds(t[n - 1])
      & H.LanguageWordEndsSentence(z, lcPrec)
  ELSE RETURN FALSE
  END
END EndsSentence;

(* ManifestAcat: Manifest of ACAT x, a paragraph *)
PROCEDURE ManifestAcat(x, env: Node; VAR style: N.Style; bthr, fthr: Threads;
                       VAR target, crs: Node; ok: BOOLEAN; VAR enclose: Node;
                       fcr: BOOLEAN): Node;
  VAR link, gaplink, y, z, prev: Node; o: N.Object; g: N.GapObj;
    newStyle: N.Style; resInc, kind: INTEGER; p: D.Pos; s1, s2: LS.String;
    py, pp: N.Item; joined: BOOLEAN; u: INTEGER;

  (* the next object y, manifested *)
  PROCEDURE Child(y: Node): Node;
  BEGIN
    IF N.IsWord(y.kind) THEN
      SetWordStyle(y, style);
      (* a word with more characters beyond its font's mapping than a
         page holds is split, each piece made small capitals there *)
      IF ok & Ch.utf8 THEN y := H.MapPages(y, style) END;
      IF (style.smallCaps # N.smallCapsOff) & ok & N.IsWord(y.kind) THEN
        y := H.MapSmallCaps(y, style)
      END
    ELSE
      y := Manifest(y, env, newStyle, nbt, nft, target, crs, ok, FALSE,
        enclose, fcr)
    END;
    SetUnderlineFlag(y, N.underOff);
    RETURN y
  END Child;

BEGIN
  o := x(N.Object);
  o.saveStyle := style;
  o.adjustCat := style.padjust;
  newStyle := style;
  newStyle.padjust := FALSE;
  ASSERT(L.Down(x) # x, broken);
  link := L.Down(x); y := L.Child(link);
  ASSERT(y.kind # N.gapObj, broken);

  (* the first child, and any cross references *)
  joined := FALSE;
  y := Child(y);
  IF ok & (crs # NIL) THEN Insinuate(crs, link) END;
  prev := y;

  (* the gaps and children after it *)
  gaplink := L.NextDown(link);
  WHILE gaplink # x DO
    g := GapAt(gaplink);
    g.underline := N.underOff;
    link := L.NextDown(gaplink);
    ASSERT(link # x, broken);
    y := L.Child(link);
    ASSERT(y.kind # N.gapObj, broken);

    y := Child(y);

    (* the gap *)
    IF L.Down(g) # g THEN
      (* an explicit & operator, its value g's child *)
      z := L.Child(L.Down(g));
      z := Manifest(z, env, newStyle, nbt, nft, ntarget, crs, FALSE, FALSE,
        nenclose, fcr);
      z := Tidy.ReplaceWithTidy(z, Tidy.acatTidy);
      Gaps.GetGap(z, style, g.gap, resInc);
      g.vspace := 0; g.hspace := 0
    ELSE
      (* an implicit & operator *)
      g.gap := style.spaceGap;
      CASE style.spaceStyle OF
      | N.spaceLout:  (* as many as the white space characters *)
        g.gap.width := g.gap.width * (g.vspace + g.hspace)
      | N.spaceCompress:  (* none or one *)
        IF g.vspace + g.hspace = 0 THEN g.gap.width := 0 END
      | N.spaceSeparate:  (* always one *)
      | N.spaceTroff:  (* as Lout, and one more at a sentence's end at a line's *)
        g.gap.width := g.gap.width * (g.vspace + g.hspace);
        IF (g.vspace > 0) & EndsSentence(LastOf(prev), FALSE) THEN
          INC(g.gap.width, style.spaceGap.width)
        END
      | N.spaceTex:  (* none, or one, and one more at a sentence's end *)
        IF g.vspace + g.hspace = 0 THEN g.gap.width := 0
        ELSIF EndsSentence(LastOf(prev), TRUE) THEN
          INC(g.gap.width, style.spaceGap.width)
        END
      END;
      g.gap.nobreak := g.gap.width = 0
    END;

    (* adjacent words of the same style with nothing between, joined *)
    IF N.IsWord(y.kind) & (g.gap.width = 0) & g.gap.nobreak
       & (g.vspace + g.hspace = 0) & (g.gap.units = N.fixedUnit)
       & (g.gap.mode = N.edgeMode) & (prev # NIL) & N.IsWord(prev.kind)
       & ~g.gap.mark & SameWordStyle(prev, y) THEN
      pp := prev(N.Item); py := y(N.Item);
      ASSERT(pp.underline = N.underOff, broken);
      ASSERT(py.underline = N.underOff, broken);
      s1 := Text(prev); s2 := Text(y);
      IF LS.Length(s1^) + LS.Length(s2^) >= N.maxWord THEN
        Pos(prev, p);
        D.Begin(8, 24, "word %s%s is too long", D.fatal, p);
        D.S(s1^); D.S(s2^); D.End
      END;
      z := y;
      IF (prev.kind = N.qword) OR (y.kind = N.qword) THEN kind := N.qword
      ELSE kind := N.word
      END;
      Pos(prev, p);
      y := L.MakeWordTwo(kind, s1^, s2^, p);
      CopyWordStyle(y, prev);
      SetUnderlineFlag(y, N.underOff);
      L.MoveLink(link, y, N.child);
      L.DisposeObject(z);
      L.DisposeChild(L.Up(prev));
      L.DisposeChild(gaplink);
      joined := TRUE
    END;
    prev := y;

    (* any cross references *)
    IF ok & (crs # NIL) THEN Insinuate(crs, link) END;
    gaplink := L.NextDown(link)
  END;

  (* Child saw the words joined above one by one, so a joined word with
     more characters beyond its font's mapping than a page holds is
     split now (Phase 14.5): characters the reader makes words of their
     own, as it does emoji, are joined here *)
  IF joined & ok & Ch.utf8 THEN
    link := L.Down(x);
    WHILE link # x DO
      y := L.Child(link);
      IF N.IsWord(y.kind) THEN
        u := y(N.Item).underline;
        y := H.MapPages(y, style); SetUnderlineFlag(y, u)
      END;
      link := L.NextDown(link)
    END
  END;
  ReplaceWithSplit(x, bthr, fthr);
  RETURN x
END ManifestAcat;

(* A unit of the style, as a word: @CurrYUnit and @CurrZUnit *)
PROCEDURE UnitWord(u: INTEGER; x: Node): Node;
  VAR b: LS.Buffer; p: D.Pos;
BEGIN
  (* the C's division truncates *)
  IF u >= 0 THEN u := u DIV N.pt ELSE u := -((-u) DIV N.pt) END;
  LS.Clear(b); LS.Int(b, u); LS.Char(b, "p");
  Pos(x, p);
  RETURN L.MakeWord(N.word, b.s^, p)
END UnitWord;

(* @Plus and @Minus of y and z: as the C, which read each with sscanf's
   %d, but with operands out of an int's range ??? rather than an
   overflow, and the result exact *)
PROCEDURE Arith(x, y, z: Node): Node;
  VAR a, b: LONGINT; s, t: LS.String; buf: LS.Buffer; p: D.Pos;
  PROCEDURE InRange(v: LONGINT): BOOLEAN;
  BEGIN RETURN (v >= MIN(INTEGER)) & (v <= MAX(INTEGER))
  END InRange;
BEGIN
  Pos(x, p);
  IF N.IsWord(y.kind) & N.IsWord(z.kind) THEN
    s := Text(y); t := Text(z);
    IF Libc.ScanLong(s^, 0, a) & Libc.ScanLong(t^, 0, b)
       & InRange(a) & InRange(b) THEN
      IF x.kind = N.plus THEN a := a + b ELSE a := a - b END;
      LS.Clear(buf); LS.Int(buf, a);
      RETURN L.MakeWord(N.word, buf.s^, p)
    END
  END;
  RETURN L.MakeWord(N.word, "???", p)
END Arith;

(* Manifest(x, env, style, bthr, fthr, target, crs, ok, needExpand,
   enclose, fcr): object x, manifested, in environment env and style
   style; the result replaces x.

   Threads are made, as children of bthr[colm] (upwards), fthr[colm]
   (downwards), bthr[rowm] (leftwards) and fthr[rowm] (rightwards),
   for each that is not NIL. If target is not NIL, indefinite closures
   leading to the first @Galley within an object of that symbol are
   expanded, and if enclose is not NIL too, each @Galley or
   @ForceGalley is enclosed in it. ok says x is part of a real object,
   one that gives rise to a rectangle on the page: only those get the
   cross references of crs, line breaking and small capitals. Closure
   x is expanded if needExpand, and with fcr expansion stops at a
   cross reference.

   Every word, and every child of a paragraph, ends with its underline
   flag on or off. An environment is held by a dummy parent, by the
   code that makes or detaches it, while it is needed. *)
PROCEDURE Manifest*(x, env: Node; VAR style: N.Style; bthr, fthr: Threads;
                    VAR target, crs: Node; ok, needExpand: BOOLEAN;
                    VAR enclose: Node; fcr: BOOLEAN): Node;
  VAR bt, ft: Threads; y, link, nextlink, g, z, res, resEnv, resEnv2,
    holdEnv, holdEnv2, link1, link2, x1, x2, y1, y2, vc, valueEnv, key,
    value, targetBefore, nx: Node;
    o: N.Object; w: N.Word; gg: N.GapObj; ctx: N.Context; sp: N.StylePtr;
    i, par, num1, resInc, m: INTEGER; resGap: N.Gap; newStyle: N.Style;
    done, found: BOOLEAN; ch: CHAR; scale: REAL; p: D.Pos;
    s, t: LS.String; b: LS.Buffer;

  (* the kinds that, past their left parameter, are ONE_COL and the
     like: the child manifested with the threads across it, and x
     replaced by a SPLIT for those along it *)
  PROCEDURE Etc;
  BEGIN
    CASE x.kind OF
    | N.oneCol, N.hexpand, N.hcontract, N.hlimited, N.wide, N.hshift:
      par := N.colm
    ELSE par := N.rowm
    END;
    y := L.Child(L.Down(x));
    bt[par] := NIL; ft[par] := NIL;
    bt[1 - par] := bthr[1 - par]; ft[1 - par] := fthr[1 - par];
    y := Manifest(y, env, style, bt, ft, target, crs, ok, FALSE, enclose, fcr);
    bt[par] := bthr[par]; ft[par] := fthr[par];
    bt[1 - par] := NIL; ft[1 - par] := NIL;
    ReplaceWithSplit(x, bt, ft)
  END Etc;

  (* the first child of x, a left parameter, manifested as such *)
  PROCEDURE Left(tidy: INTEGER): Node;
    VAR y: Node;
  BEGIN
    y := L.Child(L.Down(x));
    y := Manifest(y, env, style, nbt, nft, ntarget, crs, FALSE, FALSE,
      nenclose, fcr);
    IF tidy >= 0 THEN y := Tidy.ReplaceWithTidy(y, tidy) END;
    RETURN y
  END Left;

  (* x replaced by res, which is manifested in its place *)
  PROCEDURE Instead(res: Node);
  BEGIN
    x := ReplaceBy(res, x);
    x := Manifest(x, env, style, bthr, fthr, target, crs, ok, FALSE,
      enclose, fcr)
  END Instead;

  (* the C's flattening of the paragraphs among the children of x1 *)
  PROCEDURE Flatten(x1: Node);
    VAR link, z: Node;
  BEGIN
    link := x1;
    WHILE L.NextDown(link) # x1 DO
      z := L.Child(L.NextDown(link));
      IF z.kind = N.acat THEN
        L.TransferLinks(L.Down(z), z, L.NextDown(link));
        L.DisposeChild(L.Up(z))
      ELSE link := L.NextDown(link)
      END
    END
  END Flatten;

  (* the first or second child of x (at link) made a paragraph, if it
     is not one, and manifested; padjust is cleared in the style given,
     not in a copy, as the C does (HUH.md) *)
  PROCEDURE MeldPart(link: Node): Node;
    VAR x1, nx: Node; no: N.Object;
  BEGIN
    x1 := L.Child(link);
    IF x1.kind # N.acat THEN
      nx := L.New(N.acat); no := nx(N.Object);
      no.adjustCat := style.padjust;
      style.padjust := FALSE;
      L.MoveLink(link, nx, N.child);
      L.Link(nx, x1);
      x1 := nx
    END;
    x1 := Manifest(x1, env, style, nbt, nft, target, crs, ok, FALSE,
      enclose, fcr);
    Flatten(x1);
    RETURN x1
  END MeldPart;

BEGIN
  INC(depth);
  IF depth = maxDepth THEN
    Pos(x, p);
    D.Begin(8, 40, "maximum depth of symbol expansion (%d) reached",
      D.fatal, p);
    D.I(maxDepth); D.End
  END;

  CASE x.kind OF
  | N.envObj:
    y := L.Child(L.Down(x));
    resEnv := L.Child(L.NextDown(L.Down(x)));
    ASSERT(resEnv.kind = N.env, broken);
    (* the children of ENV_OBJ are always expanded *)
    y := Manifest(y, resEnv, style, bthr, fthr, target, crs, ok, TRUE,
      enclose, fcr);
    x := ReplaceBy(y, x)

  | N.closure:
    x := ManifestCl(x, env, style, bthr, fthr, target, crs, ok, needExpand,
      enclose, fcr)

  | N.pageLabel:
    y := Left(Tidy.wordTidy);
    ReplaceWithSplit(x, bthr, fthr)

  | N.nullClos:
    o := x(N.Object); o.saveStyle := style;
    ReplaceWithSplit(x, bthr, fthr)

  | N.cross, N.forceCross:
    ASSERT((L.Down(x) # x) & (L.LastDown(x) # L.Down(x)), broken);
    IF ~fcr THEN  (* with fcr, a cross reference was what was wanted *)
      y := L.Child(L.Down(x));
      IF y.kind = N.closure THEN
        x := H.CrossExpand(x, env, style, crs, resEnv);
        ASSERT(x.kind = N.closure, broken);
        holdEnv := L.New(N.acat); L.Link(holdEnv, resEnv);
        (* expanded here: Manifest would make an unwanted cross
           reference *)
        x := E.ClosureExpand(x, resEnv, FALSE, crs, resEnv2);
        holdEnv2 := L.New(N.acat); L.Link(holdEnv2, resEnv2);
        x := Manifest(x, resEnv2, style, bthr, fthr, target, crs, ok, TRUE,
          enclose, fcr);
        L.DisposeObject(holdEnv);
        L.DisposeObject(holdEnv2)
      ELSE Instead(EmptyWord(x))
      END
    END

  | N.word, N.qword:
    (* the C's test was !ok || *crs == nilobj until 2006 *)
    IF ~ok THEN
      SetWordStyle(x, style);
      (* the C's MapSmallCaps here, when ok, cannot be reached *)
      SetUnderlineFlag(x, N.underOff);
      ReplaceWithSplit(x, bthr, fthr)
    ELSE
      (* a word that is real is made a paragraph of one *)
      y := L.New(N.acat); CopyPos(y, x);
      L.ReplaceNode(y, x);
      L.Link(y, x); x := y;
      x := ManifestAcat(x, env, style, bthr, fthr, target, crs, ok, enclose,
        fcr)
    END

  | N.acat:
    x := ManifestAcat(x, env, style, bthr, fthr, target, crs, ok, enclose, fcr)

  | N.hcat, N.vcat:
    x := ManifestCat(x, env, style, bthr, fthr, target, crs, ok, enclose, fcr)

  | N.wide, N.high:
    y := Left(Tidy.acatTidy);
    num1 := Gaps.GetWidth(y, style);
    o := x(N.Object);
    N.SetConstraint(o.constraint, N.maxFullLength, num1, N.maxFullLength);
    L.DisposeChild(L.Down(x));
    Etc

  | N.hshift, N.vshift:
    y := Left(Tidy.acatTidy);
    o := x(N.Object);
    Gaps.GetGap(y, style, o.shiftGap, resInc);
    o.shiftType := resInc;
    IF (o.shiftGap.mode # N.edgeMode)
       OR (o.shiftGap.units # N.fixedUnit) & (o.shiftGap.units # N.nextUnit)
    THEN
      s := N.Image(x.kind);
      Error1(8, 27, "replacing invalid left parameter of %s by +0i", D.warn,
        y, s^);
      o.shiftType := N.gapInc;
      o.shiftGap.units := N.fixedUnit;
      o.shiftGap.width := 0;
      o.shiftGap.mode := N.edgeMode
    END;
    L.DisposeChild(L.Down(x));
    Etc

  | N.hcontract, N.vcontract, N.hlimited, N.vlimited, N.hexpand, N.vexpand,
    N.oneCol, N.oneRow:
    Etc

  | N.beginHeader, N.setHeader:
    (* the gap, the left parameter *)
    y := Left(Tidy.acatTidy);
    o := x(N.Object);
    Gaps.GetGap(y, style, o.saveStyle.lineGap, resInc);

    (* vc, a joined VCAT of maxHCopies copies of the header *)
    y := L.Child(L.LastDown(x));
    L.DeleteLink(L.Up(y));
    vc := L.New(N.vcat);
    L.Link(vc, y);
    Pos(y, p);
    FOR i := 1 TO N.maxHCopies - 1 DO
      gg := L.NewGapObj();
      gg.gap.mark := FALSE;
      gg.gap.join := TRUE;
      gg.pos := p;
      L.Link(gg, L.MakeWord(N.word, "", p));
      L.Link(vc, gg);
      L.Link(vc, L.CopyObject(y, p, FALSE))
    END;
    vc := Manifest(vc, env, style, bthr, fthr, target, crs, ok, needExpand,
      enclose, fcr);

    (* vc's copies made the header's children *)
    ASSERT(vc.kind = N.vcat, broken);
    link := L.Down(vc);
    WHILE link # vc DO
      nextlink := L.NextDown(link);
      z := L.Child(link);
      IF z.kind # N.gapObj THEN L.MoveLink(link, x, N.parent) END;
      link := nextlink
    END

  | N.endHeader, N.clearHeader:
    (* a dummy child, for threads to attach to; not ReplaceWithSplit,
       for there is to be no split above a header *)
    y := EmptyWord(x);
    L.Link(x, y);
    y := Manifest(y, env, style, bthr, fthr, target, crs, ok, needExpand,
      enclose, fcr)

  | N.hspan, N.vspan:
    ReplaceWithSplit(x, bthr, fthr)

  | N.rotate:
    y := Left(Tidy.acatTidy);
    Gaps.GetGap(y, style, resGap, resInc);
    IF (resInc # N.gapAbs) OR (resGap.mode # N.edgeMode)
       OR (resGap.units # N.degUnit) THEN
      s := N.Image(x.kind);
      Error1(8, 28, "replacing invalid left parameter of %s by 0d", D.warn,
        y, s^);
      resGap.units := N.degUnit;
      resGap.width := 0
    END;
    o := x(N.Object);
    o.constraint.sparec := resGap.width;
    L.DisposeChild(L.Down(x));
    y := L.Child(L.Down(x));
    y := Manifest(y, env, style, nbt, nft, target, crs, ok, FALSE, enclose, fcr);
    ReplaceWithSplit(x, bthr, fthr)

  | N.background:
    y := L.Child(L.Down(x));
    y := Manifest(y, env, style, nbt, nft, target, crs, ok, FALSE, enclose, fcr);
    y := L.Child(L.LastDown(x));
    y := Manifest(y, env, style, nbt, nft, target, crs, ok, FALSE, enclose, fcr);
    ReplaceWithSplit(x, bthr, fthr)

  | N.startHvspan, N.startHspan, N.startVspan, N.hmirror, N.vmirror,
    N.hscale, N.vscale, N.hcover, N.vcover:
    y := L.Child(L.Down(x));
    y := Manifest(y, env, style, nbt, nft, target, crs, ok, FALSE, enclose, fcr);
    ReplaceWithSplit(x, bthr, fthr)

  | N.scale:
    y := Left(Tidy.acatTidy);
    o := x(N.Object);
    IF IsWordText(y, "") THEN
      (* no scale factor: it is worked out later *)
      o.constraint.bc := 0; o.constraint.fc := 0; o.constraint.bfc := 0
    ELSIF IsWordText(y, "downifneeded") THEN
      (* worked out later, and only to scale down *)
      o.constraint.bc := 0; o.constraint.fc := 0; o.constraint.bfc := -1
    ELSIF y.kind # N.acat THEN
      (* one word, presumably, for both directions *)
      scale := St.GetScaleFactor(y);
      o.constraint.bc := Libc.FloatInt(scale * N.sf);
      o.constraint.fc := o.constraint.bc
    ELSE
      (* horizontal, then vertical *)
      scale := St.GetScaleFactor(L.Child(L.Down(y)));
      o.constraint.bc := Libc.FloatInt(scale * N.sf);
      scale := St.GetScaleFactor(L.Child(L.LastDown(y)));
      o.constraint.fc := Libc.FloatInt(scale * N.sf)
    END;
    L.DisposeChild(L.Down(x));
    y := L.Child(L.LastDown(x));
    y := Manifest(y, env, style, nbt, nft, target, crs, ok, FALSE, enclose, fcr);
    ReplaceWithSplit(x, bthr, fthr)

  | N.kernShrink:
    y := Left(-1);
    y := L.Child(L.LastDown(x));
    y := Manifest(y, env, style, nbt, nft, target, crs, ok, FALSE, enclose, fcr);
    ReplaceWithSplit(x, bthr, fthr)

  | N.yield:
    Error1(8, 29, "%s not expected here", D.fatal, x, K.yield)

  | N.rawVerbatim, N.verbatim:
    y := L.Child(L.Down(x));
    y := Manifest(y, env, style, bthr, fthr, target, crs, ok, FALSE, enclose, fcr);
    L.DeleteLink(L.Down(x));
    L.MergeNode(y, x); x := y

  | N.case:
    x := ManifestCase(x, env, style, bthr, fthr, target, crs, ok, enclose, fcr)

  | N.backend:
    s := C.BackEndName(); Pos(x, p);
    Instead(L.MakeWord(N.word, s^, p))

  | N.xchar:
    y := Left(Tidy.acatTidy);
    Pos(x, p);
    IF ~N.IsWord(y.kind) THEN
      Error1(8, 30, "%s dropped (parameter is not a simple word)", D.warn, y,
        K.xchar);
      res := L.MakeWord(N.word, "", p)
    ELSE
      w := y(N.Word);
      w.wordFont := style.font;
      IF w.wordFont = 0 THEN
        Error1(8, 31, "%s dropped (no current font at this point)", D.warn, y,
          K.xchar);
        res := L.MakeWord(N.word, "", p)
      ELSE
        m := H.FontMapping(w.wordFont, w.pos);
        ch := H.MapCharEncoding(w.text^, m);
        (* under -8, a glyph of the font the mapping has no code for,
           in a page of its face (decision 42) *)
        IF (ch = 0X) & Ch.utf8 THEN
          ch := H.FontGlyphChar(w.wordFont, w.text^, w.pos, m)
        END;
        IF ch = 0X THEN
          w.kind := N.qword;
          LS.Clear(b); LS.QuotedWord(b, w.text^);
          t := H.FontFamilyAndFace(w.wordFont);
          D.Begin(8, 32, "%s dropped (character %s unknown in font %s)",
            D.warn, w.pos);
          D.S(K.xchar); D.S(b.s^); D.S(t^); D.End;
          res := L.MakeWord(N.word, "", p)
        ELSE
          res := L.MakeWord(N.qword, " ", p);
          w := res(N.Word); w.text[0] := ch;
          (* a code, not UTF-8 (Phase 14.4), of the font's mapping or
             of a page's *)
          w.textMap := m
        END
      END
    END;
    Instead(res)

  | N.currLang:
    Pos(x, p);
    IF style.language = 0 THEN
      Error1(8, 33, "no current language at this point, using %s", D.warn, x,
        "none");
      res := L.MakeWord(N.word, "none", p)
    ELSE
      s := H.LanguageString(style.language);
      res := L.MakeWord(N.word, s^, p)
    END;
    Instead(res)

  | N.currFamily, N.currFace:
    Pos(x, p);
    IF style.font = 0 THEN
      Error1(8, 38, "no current font at this point, using %s", D.warn, x,
        "none");
      res := L.MakeWord(N.word, "none", p)
    ELSE
      IF x.kind = N.currFamily THEN s := H.FontFamily(style.font)
      ELSE s := H.FontFace(style.font)
      END;
      res := L.MakeWord(N.word, s^, p)
    END;
    Instead(res)

  | N.currYunit:
    Instead(UnitWord(style.yunit, x))

  | N.currZunit:
    Instead(UnitWord(style.zunit, x))

  | N.underline:
    (* x becomes an ACAT, the same layout; padjust is cleared in the
       style given, not in a copy, as the C does (HUH.md) *)
    ASSERT((L.Down(x) # x) & (L.NextDown(L.Down(x)) = x), broken);
    x.kind := N.acat;
    o := x(N.Object);
    o.adjustCat := style.padjust;
    style.padjust := FALSE;
    o.saveStyle := style;

    (* its one child manifested, and underlined *)
    y := L.Child(L.Down(x));
    y := Manifest(y, env, style, nbt, nft, target, crs, ok, FALSE, enclose, fcr);
    SetUnderline(x);
    ReplaceWithSplit(x, bthr, fthr)

  | N.font, N.space, N.yunit, N.zunit, N.break, N.colour, N.underlineColour,
    N.texture, N.language:
    ASSERT((L.Down(x) # x) & (L.NextDown(L.Down(x)) # x), broken);
    newStyle := style;
    y := Left(-1);
    CASE x.kind OF
    | N.font:
      y := Tidy.ReplaceWithTidy(y, Tidy.acatTidy); H.FontChange(newStyle, y)
    | N.space:
      y := Tidy.ReplaceWithTidy(y, Tidy.acatTidy); St.SpaceChange(newStyle, y)
    | N.yunit:
      y := Tidy.ReplaceWithTidy(y, Tidy.acatTidy); St.YUnitChange(newStyle, y)
    | N.zunit:
      y := Tidy.ReplaceWithTidy(y, Tidy.acatTidy); St.ZUnitChange(newStyle, y)
    | N.break:
      y := Tidy.ReplaceWithTidy(y, Tidy.acatTidy); St.BreakChange(newStyle, y)
    | N.colour:
      y := Tidy.ReplaceWithTidy(y, Tidy.wordTidy); Col.ColourChange(newStyle, y)
    | N.underlineColour:
      y := Tidy.ReplaceWithTidy(y, Tidy.wordTidy);
      Col.ColourUnderlineChange(newStyle, y)
    | N.texture:
      y := Tidy.ReplaceWithTidy(y, Tidy.paraTidy); Col.TextureChange(newStyle, y)
    | N.language:
      y := Tidy.ReplaceWithTidy(y, Tidy.acatTidy); H.LanguageChange(newStyle, y)
    END;
    L.DisposeChild(L.Down(x));
    y := L.Child(L.Down(x));
    y := Manifest(y, env, newStyle, bthr, fthr, target, crs, ok, FALSE,
      enclose, fcr);
    L.DeleteLink(L.Down(x));
    L.MergeNode(y, x); x := y

  | N.setContext:
    (* the left parameter must be key @Yield value *)
    y := L.Child(L.Down(x));
    IF y.kind # N.yield THEN
      Pos(x, p);
      D.Error(8, 33, "left parameter of @SetContext is not obj @Yield obj",
        D.fatal, p)
    END;
    ASSERT((L.Down(y) # y) & (L.NextDown(L.Down(y)) = L.LastDown(y)), broken);

    (* the key, unlinked and manifested *)
    key := L.Child(L.Down(y));
    L.DeleteLink(L.Down(y));
    key := Manifest(key, env, style, nbt, nft, ntarget, crs, FALSE, FALSE,
      nenclose, fcr);
    key := Tidy.ReplaceWithTidy(key, Tidy.wordTidy);
    IF ~N.IsWord(key.kind) THEN
      Pos(key, p);
      D.Error(8, 33, "@SetContext: key is not a simple word", D.fatal, p)
    END;

    (* the value, unlinked but not manifested *)
    value := L.Child(L.Down(y));
    L.DeleteLink(L.Down(y));

    (* the key, value, style and environment, kept for @GetContext,
       which manifests the value with them; the style is a copy, where
       the C pointed at its caller's *)
    z := L.Child(L.LastDown(x));
    newStyle := style;
    NEW(sp); sp^ := style;
    newStyle.context.key := key;
    newStyle.context.value := value;
    newStyle.context.style := sp;
    newStyle.context.env := env;
    L.ReplaceNode(z, x);
    L.DisposeObject(x);
    x := Manifest(z, env, newStyle, bthr, fthr, target, crs, ok, FALSE,
      enclose, fcr)

  | N.getContext:
    ASSERT(L.Down(x) # x, broken);
    y := L.Child(L.Down(x));
    y := Tidy.ReplaceWithTidy(y, Tidy.wordTidy);
    valueEnv := env;
    Pos(x, p);
    IF N.IsWord(y.kind) THEN
      (* the innermost context with key y *)
      s := Text(y);
      ctx := style.context; found := FALSE;
      LOOP
        IF ctx.key # NIL THEN
          t := Text(ctx.key);
          IF LS.Equal(t^, s^) THEN found := TRUE; EXIT END
        END;
        IF ctx.style = NIL THEN EXIT END;
        ctx := ctx.style.context
      END;
      IF found THEN
        (* the value is manifested in the style and environment of its
           @SetContext *)
        value := ctx.value;
        newStyle := style;
        newStyle.context := ctx.style.context;
        valueEnv := ctx.env;
        Pos(value, p); res := L.CopyObject(value, p, FALSE)
      ELSE
        Error1(8, 33, "no value for context variable `%s', using the empty string",
          D.warn, x, s^);
        res := L.MakeWord(N.word, "", p);
        newStyle := style
      END
    ELSE
      Error1(8, 33, "%s dropped (right parameter is not a simple word)",
        D.warn, x, K.getContext);
      res := L.MakeWord(N.word, "", p);
      newStyle := style
    END;
    x := ReplaceBy(res, x);
    x := Manifest(x, valueEnv, newStyle, bthr, fthr, target, crs, ok, FALSE,
      enclose, fcr)

  | N.outline, N.padjust, N.hadjust, N.vadjust:
    newStyle := style;
    CASE x.kind OF
    | N.outline: newStyle.outline := TRUE
    | N.vadjust: newStyle.vadjust := TRUE
    | N.hadjust: newStyle.hadjust := TRUE
    | N.padjust: newStyle.padjust := TRUE
    END;
    y := L.Child(L.Down(x));
    y := Manifest(y, env, newStyle, bthr, fthr, target, crs, ok, FALSE,
      enclose, fcr);
    L.DeleteLink(L.Down(x));
    L.MergeNode(y, x); x := y

  | N.meld, N.common, N.rump:
    ASSERT((L.Down(x) # x) & (L.NextDown(L.Down(x)) # x), broken);
    x1 := MeldPart(L.Down(x));
    x2 := MeldPart(L.NextDown(L.Down(x)));
    IF x.kind = N.meld THEN res := L.Meld(x1, x2)
    ELSE
      (* where x1 and x2 begin to differ *)
      link1 := L.Down(x1); link2 := L.Down(x2);
      WHILE (link1 # x1) & (link2 # x2)
         & L.EqualManifested(L.Child(link1), L.Child(link2)) DO
        link1 := L.NextDown(link1); link2 := L.NextDown(link2)
      END;
      IF x.kind = N.common THEN
        (* x1 or x2 if either ran out, else x2 up to link2 and the gap
           before it *)
        IF link2 = x2 THEN res := x2
        ELSIF link1 = x1 THEN res := x1
        ELSIF link2 = L.Down(x2) THEN Pos(x2, p); res := L.MakeWord(N.word, "", p)
        ELSE L.TransferLinks(L.PrevDown(link2), x2, x1); res := x2
        END
      ELSE
        (* RUMP: x2 from link2, or from after it *)
        IF link2 = x2 THEN Pos(x2, p); res := L.MakeWord(N.word, "", p)
        ELSIF link1 = x1 THEN
          L.TransferLinks(L.Down(x2), L.NextDown(link2), x1); res := x2
        ELSE L.TransferLinks(L.Down(x2), link2, x1); res := x2
        END
      END
    END;
    x := ReplaceBy(res, x);
    ReplaceWithSplit(x, bthr, fthr)

  | N.insert:
    (* the left parameter, manifested and detached *)
    z := Left(-1);
    L.DeleteLink(L.Down(x));

    (* the right parameter, manifested, is the result *)
    y := L.Child(L.LastDown(x));
    y := Manifest(y, env, style, bthr, fthr, target, crs, ok, FALSE, enclose, fcr);
    L.DeleteLink(L.LastDown(x));
    L.MergeNode(y, x); x := y;

    (* z inserted inside it *)
    x := L.InsertObject(x, z, style);
    IF z # NIL THEN
      Error1(8, 34, "object dropped by %s: no suitable insert point", D.warn,
        x, K.insert);
      L.DisposeObject(z)
    END

  | N.oneOf:
    y := L.Child(L.Down(x));
    IF y.kind # N.acat THEN
      (* not a sequence of choices, so ignored *)
      Error1(8, 39, "%s ignored: no choices in right parameter", D.warn, x,
        K.oneOf);
      y := Manifest(y, env, style, bthr, fthr, target, crs, ok, FALSE,
        enclose, fcr);
      L.DeleteLink(L.Down(x));
      L.MergeNode(y, x); x := y
    ELSE
      (* the first choice to find target *)
      link := L.Down(y);
      LOOP
        z := L.Child(link);
        IF z.kind # N.gapObj THEN
          targetBefore := target;
          z := Manifest(z, env, style, bthr, fthr, target, crs, ok, FALSE,
            enclose, fcr);
          IF target # targetBefore THEN EXIT END
        END;
        link := L.NextDown(link);
        IF link = y THEN EXIT END
      END;
      L.DeleteLink(L.Up(z));
      x := ReplaceBy(z, x)
    END

  | N.next:
    ASSERT(L.Down(x) # x, broken);
    y := L.Child(L.Down(x));
    y := Manifest(y, env, style, bthr, fthr, target, crs, FALSE, FALSE,
      enclose, fcr);
    done := FALSE;
    y := Next(y, done);
    L.DeleteLink(L.Down(x));
    L.MergeNode(y, x); x := y

  | N.plus, N.minus:
    y := Left(Tidy.acatTidy);
    z := L.Child(L.NextDown(L.Down(x)));
    z := Manifest(z, env, style, nbt, nft, ntarget, crs, FALSE, FALSE,
      nenclose, fcr);
    z := Tidy.ReplaceWithTidy(z, Tidy.acatTidy);
    res := Arith(x, y, z);
    res := Manifest(res, env, style, bthr, fthr, target, crs, FALSE, FALSE,
      enclose, fcr);
    x := ReplaceBy(res, x)

  | N.open:
    y := L.Child(L.Down(x));
    L.DeleteLink(L.Down(x));
    res := L.Child(L.LastDown(x));
    holdEnv := NIL;
    IF y.kind = N.closure THEN
      E.AttachEnv(env, y);
      o := y(N.Object); o.saveStyle := style;
      resEnv := E.SetEnv(y, NIL);
      holdEnv := L.New(N.acat); L.Link(holdEnv, resEnv);
      res := Manifest(res, resEnv, style, bthr, fthr, target, crs, ok, FALSE,
        enclose, fcr)
    ELSIF N.IsCross(y.kind) & (FirstKind(y) = N.closure) THEN
      y := H.CrossExpand(y, env, style, crs, resEnv);
      E.AttachEnv(resEnv, y);
      resEnv := E.SetEnv(y, env);
      holdEnv := L.New(N.acat); L.Link(holdEnv, resEnv);
      res := Manifest(res, resEnv, style, bthr, fthr, target, crs, ok, FALSE,
        enclose, fcr)
    ELSE
      IF N.IsCross(y.kind) THEN
        Error1(8, 35, "invalid left parameter of %s", D.warn, y, K.open)
      ELSE
        Error1(8, 36, "invalid left parameter of %s", D.warn, y, K.open)
      END;
      res := Manifest(res, env, style, bthr, fthr, target, crs, ok, FALSE,
        enclose, fcr)
    END;
    x := ReplaceBy(res, x);
    IF holdEnv # NIL THEN L.DisposeObject(holdEnv) END

  | N.tagged:
    x := ManifestTg(x, env, style, bthr, fthr, target, crs, ok, enclose, fcr)

  | N.plainGraphic, N.graphic:
    y := L.Child(L.LastDown(x));
    y := Manifest(y, env, style, nbt, nft, target, crs, ok, FALSE, enclose, fcr);
    o := x(N.Object); o.saveStyle := style;
    y := Left(-1);
    ReplaceWithSplit(x, bthr, fthr)

  | N.linkSource, N.linkDest, N.linkUrl:
    y := L.Child(L.LastDown(x));
    y := Manifest(y, env, style, nbt, nft, target, crs, ok, FALSE, enclose, fcr);
    o := x(N.Object); o.saveStyle := style;
    (* the same layout *)
    IF (x.kind = N.linkDest) & N.IsIndefinite(y.kind) THEN
      x.kind := N.linkDestNull
    END;
    y := Left(Tidy.wordTidy);
    ReplaceWithSplit(x, bthr, fthr)

  | N.bookmark:
    (* polout's own (decision 39): x made a LINK_DEST_NULL of three
       children, its level, its title as one word of plain text, and
       an empty body, so that it is placed as @LinkDest @Null is,
       changing no layout, and LoutPrint, finding three children,
       prints it as a bookmark. The title is manifested only to be
       read: what it would send or cross reference is the heading's
       own copy's to do, so its cross references are dropped, and so
       are its messages, which that copy gives too (an unresolved cross
       reference in a heading's number, under -s, would be told twice):
       dropped, not held in an error block, which has room for only
       twenty (POLOUT-BUGS.md, bug 4) *)
    o := x(N.Object); o.saveStyle := style;
    y := L.Child(L.LastDown(x));
    z := NIL;
    D.Silence;
    y := Manifest(y, env, style, nbt, nft, ntarget, z, FALSE, FALSE,
      nenclose, fcr);
    D.Unsilence;
    IF z # NIL THEN L.DisposeObject(z) END;
    LoutText.Bookmark(y, b);
    L.DisposeChild(L.LastDown(x));
    y := Left(Tidy.wordTidy);
    IF ~N.IsWord(y.kind) THEN y := ReplaceBy(EmptyWord(y), y) END;
    Pos(x, p);
    L.Link(x, L.MakeWord(N.word, b.s^, p));
    z := L.New(N.nullClos); z(N.Item).pos := p;
    z(N.Object).saveStyle := style;
    L.Link(x, z);
    x.kind := N.linkDestNull;
    ReplaceWithSplit(x, bthr, fthr)

  | N.incgraphic, N.sincgraphic:
    o := x(N.Object); o.saveStyle := style;
    y := Left(Tidy.wordTidy);
    IF ~N.IsWord(y.kind) THEN
      IF x.kind = N.incgraphic THEN s := LS.New(K.incgraphic)
      ELSE s := LS.New(K.sincgraphic)
      END;
      Error1(8, 37, "%s deleted (invalid right parameter)", D.warn, y, s^);
      (* the C returned here, leaving depth one too deep *)
      Instead(EmptyWord(x))
    ELSE ReplaceWithSplit(x, bthr, fthr)
    END
  ELSE HALT(broken)
  END;
  DEC(depth);
  RETURN x
END Manifest;

(* Init: before each run's manifesting *)
PROCEDURE Init*;
BEGIN
  nbt[0] := NIL; nbt[1] := NIL; nft[0] := NIL; nft[1] := NIL;
  ntarget := NIL; nenclose := NIL; depth := 0
END Init;

BEGIN
  Init
END LoutManifest.
