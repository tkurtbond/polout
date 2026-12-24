MODULE LoutList;
(* LoutList: making nodes, and the operations on the lists that join
   them into Lout's object graph.

   Every node is on two circular doubly linked lists: its children's
   links (child) and its parents' links (parent). A Link node joins a
   parent to a child, and sits on the parent's child list and on the
   child's parent list. A node with no children and no parents is
   alone on both. Down(x) is x's first child link, Child(y) the child
   it leads to; a loop over the children runs from Down(x) by NextDown
   until it is back at x.

   The C's macros become procedures here, with the same names and
   meanings: New, NewWord, Dispose, Append, Delete, Down and its
   kin, Child, CountChild, Parent, UpDim, DownDim, Link, DeleteLink,
   DisposeChild, MoveLink, TransferLinks, DeleteNode, MergeNode,
   ReplaceNode, and FirstDefinite and its kin. None of the C's
   callers use the macros' temporaries (xx_link, zz_res), so each is
   a plain procedure.

   New and Dispose keep the C's memory protocol, with free lists, one
   for each record layout (decision 16): Dispose marks the node
   disposed, as the C does when debugging, and keeps it, and New takes
   a kept node of the layout before asking the collector for one.
   Measured on the Expert's Guide (PLAN.md, Phase 8), allocation and
   collection were half of polout's time without them. A node New
   gives has zeroed fields, reused or not, where the C's has what the
   record last held. A reused word does not get its old text back,
   since other modules keep a word's text by pointer.

   A word and CopyObject's copies of it share one text, since most
   words are copied and few are changed: a text of its own for each
   copy was over 40% of polout's allocations. So a module that changes the
   text of a word it did not just make calls Own first.

   Free lists bring back the C's hazard, a node used after its Dispose
   and meanwhile reused. With POLOUT_NO_FREE_LISTS set in the
   environment (to anything), Dispose only marks the node and the
   collector alone frees memory, so a run whose output changes with
   it set uses a disposed node.

   The C's assertions are compiled out of the reference, and are
   programmer errors here: they halt with code 105.

   From externs.h's macros, child.h, count_child.h and parent.h, and
   from z07.c: SplitIsDefinite, DisposeSplitObject, DisposeObject,
   MakeWord, MakeWordTwo, MakeWordThree, CopyObject, InsertObject,
   Meld, EqualChildren and EqualManifested.

   Translated to Oberon-2 for polout from Basser Lout 3.41's externs.h
   and z07.c:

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

IMPORT LoutDiag, LoutLibc, LS := LoutStrings, K := LoutKeywords,
  N := LoutNodes;

CONST
  broken = 105;  (* halt: a C assertion failed *)

  (* Meld's table *)
  maxMeld = 32;  (* MAX_MELD; its limit is in message 7.1 *)
  noDir = 0; xDir = 1; yDir = 2; xyDir = 3;

TYPE
  Node = N.Node;

CONST
  (* the record layouts, each with its free list *)
  linkLayout = 1; gapLayout = 2; symbolLayout = 3; crossLayout = 4;
  extLayout = 5; wordLayout = 6; headLayout = 7; objectLayout = 8;
  layouts = 9;  (* 0 is no layout of New's *)
  noFreeLists = "POLOUT_NO_FREE_LISTS";

VAR
  useFree: BOOLEAN;  (* free lists, unless POLOUT_NO_FREE_LISTS is set *)
  free: ARRAY layouts OF Node;  (* disposed nodes, by pred[N.parent] *)
  (* zeroed records, assigned to a node reused *)
  zLink: N.LinkDesc; zGap: N.GapObjDesc; zSymbol: N.SymbolDesc;
  zCross: N.CrossRefDesc; zExt: N.ExtGalleyDesc; zWord: N.WordDesc;
  zHead: N.HeadDesc; zObject: N.ObjectDesc;

(* Making and disposing of nodes *)

(* Reused(lay): a node of layout lay from its free list, zeroed, or
   NIL if there is none *)
PROCEDURE Reused(lay: INTEGER): Node;
  VAR x: Node;
BEGIN
  x := free[lay];
  IF x # NIL THEN
    free[lay] := x.pred[N.parent];
    CASE lay OF
    | linkLayout: x(N.Link)^ := zLink
    | gapLayout: x(N.GapObj)^ := zGap
    | symbolLayout: x(N.Symbol)^ := zSymbol
    | crossLayout: x(N.CrossRef)^ := zCross
    | extLayout: x(N.ExtGalley)^ := zExt
    | wordLayout: x(N.Word)^ := zWord
    | headLayout: x(N.Head)^ := zHead
    | objectLayout: x(N.Object)^ := zObject
    END
  END;
  RETURN x
END Reused;

(* NewText(kind, len, t): a node of the layout kind has, alone on its
   lists, and if it is a word, with the text t, or if t is NIL, with an
   empty one with room for len characters. The layouts are z31.c's
   MemInit's sizes. *)
PROCEDURE NewText(kind: INTEGER; len: LONGINT; t: LS.String): Node;
  VAR x: Node; l: N.Link; g: N.GapObj; s: N.Symbol; c: N.CrossRef;
    e: N.ExtGalley; w: N.Word; h: N.Head; o: N.Object; lay: INTEGER;
BEGIN
  CASE kind OF
  | N.link: lay := linkLayout
  | N.gapObj, N.tspace, N.tjuxta: lay := gapLayout
  | N.macro, N.local, N.lpar, N.npar, N.rpar: lay := symbolLayout
  | N.crossSym, N.crRoot: lay := crossLayout
  | N.extGall: lay := extLayout
  | N.word, N.qword: lay := wordLayout
  | N.head: lay := headLayout
  ELSE lay := objectLayout
  END;
  x := NIL;
  IF useFree THEN x := Reused(lay) END;
  IF x = NIL THEN
    CASE lay OF
    | linkLayout: NEW(l); x := l
    | gapLayout: NEW(g); x := g
    | symbolLayout: NEW(s); x := s
    | crossLayout: NEW(c); x := c
    | extLayout: NEW(e); x := e
    | wordLayout: NEW(w); x := w
    | headLayout: NEW(h); x := h
    | objectLayout: NEW(o); x := o
    END
  END;
  IF lay = wordLayout THEN
    w := x(N.Word);
    IF t # NIL THEN w.text := t ELSE NEW(w.text, len + 1); w.text[0] := 0X END
  END;
  x.kind := kind; x.layout := SHORT(lay);
  x.pred[N.child] := x; x.succ[N.child] := x;
  x.pred[N.parent] := x; x.succ[N.parent] := x;
  RETURN x
END NewText;

(* Own(w): gives w a text no other word shares, with the same
   characters and room, to be called before changing it in place *)
PROCEDURE Own*(w: N.Word);
  VAR t: LS.String;
BEGIN NEW(t, LEN(w.text^)); COPY(w.text^, t^); w.text := t
END Own;

(* New(x, kind): a node of kind, a word's text with room for none *)
PROCEDURE New*(kind: INTEGER): Node;
BEGIN RETURN NewText(kind, 0, NIL)
END New;

(* NewWord(x, kind, len, pos): a word with room for len characters,
   empty. The C's fatal 1.1, "word is too long", for a word of about
   2,040 characters or more (its allocator's limit, which depends on
   the machine) is not kept: PLAN.md, Phase 2. *)
PROCEDURE NewWord*(kind: INTEGER; len: LONGINT): N.Word;
  VAR x: Node; w: N.Word;
BEGIN
  ASSERT(N.IsWord(kind), broken);
  x := NewText(kind, len, NIL); w := x(N.Word);
  RETURN w
END NewWord;

(* NewGapObj and NewObject: New, typed, for a GAP_OBJ and for a kind
   with the Object layout *)
PROCEDURE NewGapObj*(): N.GapObj;
  VAR x: Node;
BEGIN
  x := New(N.gapObj); RETURN x(N.GapObj)
END NewGapObj;

PROCEDURE NewObject*(kind: INTEGER): N.Object;
  VAR x: Node;
BEGIN
  x := New(kind); RETURN x(N.Object)
END NewObject;

(* Dispose(x): x is no longer used. A node disposed of twice is kept
   once, so that the free list stays a list; one New did not make is
   left to the collector. *)
PROCEDURE Dispose*(x: Node);
BEGIN
  IF useFree & (x.kind # N.disposed) & (x.layout # 0) THEN
    x.pred[N.parent] := free[x.layout]; free[x.layout] := x
  END;
  x.kind := N.disposed
END Dispose;

(* Lists *)

(* Append(x, y, dir): the lists x and y, joined, y after x; either may
   be NIL *)
PROCEDURE Append*(x, y: Node; dir: INTEGER): Node;
  VAR tmp: Node;
BEGIN
  IF y = NIL THEN RETURN x
  ELSIF x = NIL THEN RETURN y
  ELSE
    tmp := y.pred[dir];
    y.pred[dir] := x.pred[dir];
    x.pred[dir].succ[dir] := y;
    x.pred[dir] := tmp;
    tmp.succ[dir] := x;
    RETURN x
  END
END Append;

(* Delete(x, dir): takes x off its list, leaving it alone there, and
   gives what followed it, or NIL if x was alone *)
PROCEDURE Delete*(x: Node; dir: INTEGER): Node;
  VAR res: Node;
BEGIN
  IF x.succ[dir] = x THEN RETURN NIL
  ELSE
    res := x.succ[dir];
    res.pred[dir] := x.pred[dir];
    x.pred[dir].succ[dir] := res;
    x.pred[dir] := x; x.succ[dir] := x;
    RETURN res
  END
END Delete;

PROCEDURE Down*(x: Node): Node;
BEGIN RETURN x.succ[N.child]
END Down;

PROCEDURE NextDown*(x: Node): Node;
BEGIN RETURN x.succ[N.child]
END NextDown;

PROCEDURE LastDown*(x: Node): Node;
BEGIN RETURN x.pred[N.child]
END LastDown;

PROCEDURE PrevDown*(x: Node): Node;
BEGIN RETURN x.pred[N.child]
END PrevDown;

PROCEDURE Up*(x: Node): Node;
BEGIN RETURN x.succ[N.parent]
END Up;

PROCEDURE NextUp*(x: Node): Node;
BEGIN RETURN x.succ[N.parent]
END NextUp;

PROCEDURE LastUp*(x: Node): Node;
BEGIN RETURN x.pred[N.parent]
END LastUp;

PROCEDURE PrevUp*(x: Node): Node;
BEGIN RETURN x.pred[N.parent]
END PrevUp;

(* The first parent (colm) or last parent (rowm), as for a node with
   one parent in each dimension *)
PROCEDURE UpDim*(x: Node; dim: INTEGER): Node;
BEGIN
  IF dim = N.colm THEN RETURN x.succ[N.parent] ELSE RETURN x.pred[N.parent] END
END UpDim;

PROCEDURE DownDim*(x: Node; dim: INTEGER): Node;
BEGIN
  IF dim = N.colm THEN RETURN x.succ[N.child] ELSE RETURN x.pred[N.child] END
END DownDim;

(* Child(y, link): the child that link leads to *)
PROCEDURE Child*(link: Node): Node;
  VAR y: Node;
BEGIN
  y := link.pred[N.parent];
  WHILE y.kind = N.link DO y := y.pred[N.parent] END;
  RETURN y
END Child;

(* CountChild(y, link, i): Child, and i, which of the child's parent
   links link is, from 1 *)
PROCEDURE CountChild*(link: Node; VAR i: INTEGER): Node;
  VAR y: Node;
BEGIN
  y := link.pred[N.parent]; i := 1;
  WHILE y.kind = N.link DO y := y.pred[N.parent]; INC(i) END;
  RETURN y
END CountChild;

(* Parent(y, link): the parent that link leads to *)
PROCEDURE Parent*(link: Node): Node;
  VAR y: Node;
BEGIN
  y := link.pred[N.child];
  WHILE y.kind = N.link DO y := y.pred[N.child] END;
  RETURN y
END Parent;

(* Link(x, y): makes y a child of x. Its link goes last among x's
   children and last among y's parents; or, if x is itself a link,
   just before x among the children of x's parent. This is New and two
   Appends, written out, since half of all nodes are links made here. *)
PROCEDURE Link*(x, y: Node);
  VAR l, p: Node; k: N.Link;
BEGIN
  l := NIL;
  IF useFree THEN l := free[linkLayout] END;
  IF l # NIL THEN
    free[linkLayout] := l.pred[N.parent];
    WITH l: N.Link DO l.number := 0; l.dbTarg := FALSE END
  ELSE NEW(k); l := k
  END;
  l.kind := N.link; l.layout := linkLayout;
  p := x.pred[N.child]; l.pred[N.child] := p; l.succ[N.child] := x;
  p.succ[N.child] := l; x.pred[N.child] := l;
  p := y.pred[N.parent]; l.pred[N.parent] := p; l.succ[N.parent] := y;
  p.succ[N.parent] := l; y.pred[N.parent] := l
END Link;

PROCEDURE DeleteLink*(link: Node);
  VAR t: Node;
BEGIN
  t := Delete(link, N.parent); t := Delete(link, N.child);
  Dispose(link)
END DeleteLink;

PROCEDURE ^ DisposeObject*(x: Node);

(* DisposeChild(link): deletes link, and disposes of its child if that
   leaves it with no parent. The two Deletes are written out, without
   leaving link alone on its lists, since it is disposed of. *)
PROCEDURE DisposeChild*(link: Node);
  VAR y, t: Node;
BEGIN
  y := link.succ[N.parent]; t := link.pred[N.parent];
  y.pred[N.parent] := t; t.succ[N.parent] := y;
  t := link.pred[N.child];
  t.succ[N.child] := link.succ[N.child];
  link.succ[N.child].pred[N.child] := t;
  Dispose(link);
  IF y.succ[N.parent] = y THEN DisposeObject(y) END
END DisposeChild;

(* MoveLink(link, x, dir): moves link to be the last of x's parents
   (dir = child) or children (dir = parent) *)
PROCEDURE MoveLink*(link, x: Node; dir: INTEGER);
  VAR t: Node;
BEGIN
  t := Delete(link, 1 - dir);
  t := Append(link, x, 1 - dir)
END MoveLink;

(* MoveLinkAfter(link, p): moves link, a child link, to just after p in
   p's list: the C's MoveLink(link, NextDown(p), PARENT). That is a
   macro, which reads NextDown(p) only once link is out of its list, so
   when link is already just after p it stays there. MoveLink, whose
   argument is read before, would be given link itself, and would cut
   link out of every list (a galley search then went round it forever) *)
PROCEDURE MoveLinkAfter*(link, p: Node);
BEGIN
  IF NextDown(p) # link THEN MoveLink(link, NextDown(p), N.parent) END
END MoveLinkAfter;

(* TransferLinks(start, stop, dest): moves the links from start up to
   but not including stop to just before dest, all on child lists *)
PROCEDURE TransferLinks*(start, stop, dest: Node);
  VAR t: Node;
BEGIN
  IF start # stop THEN
    ASSERT(start.kind = N.link, broken);
    t := Append(start, stop, N.child);  (* a split *)
    t := Append(start, dest, N.child)
  END
END TransferLinks;

(* DeleteNode(x): deletes all x's links, then x *)
PROCEDURE DeleteNode*(x: Node);
BEGIN
  WHILE Up(x) # x DO DeleteLink(Up(x)) END;
  WHILE Down(x) # x DO DeleteLink(Down(x)) END;
  Dispose(x)
END DeleteNode;

(* MergeNode(x, y): gives y's parents and children to x, after x's
   own, and disposes of y *)
PROCEDURE MergeNode*(x, y: Node);
  VAR t: Node;
BEGIN
  t := Delete(y, N.parent); t := Append(x, t, N.parent);
  t := Delete(y, N.child); t := Append(x, t, N.child);
  Dispose(y)
END MergeNode;

(* ReplaceNode(x, y): gives y's parents to x, after x's own *)
PROCEDURE ReplaceNode*(x, y: Node);
  VAR t: Node;
BEGIN
  t := Delete(y, N.parent); t := Append(x, t, N.parent)
END ReplaceNode;

(* Definite children: those that are not gaps or indefinite *)

(* SplitIsDefinite(x): whether SPLIT x is definite, which is when both
   its children are *)
PROCEDURE SplitIsDefinite*(x: Node): BOOLEAN;
  VAR y1, y2: Node;
BEGIN
  ASSERT(x.kind = N.split, broken);
  y1 := Child(DownDim(x, N.colm));
  y2 := Child(DownDim(x, N.rowm));
  RETURN N.IsDefinite(y1.kind) & N.IsDefinite(y2.kind)
END SplitIsDefinite;

PROCEDURE Definite(y: Node): BOOLEAN;
BEGIN
  IF y.kind = N.split THEN RETURN SplitIsDefinite(y)
  ELSE RETURN N.IsDefinite(y.kind)
  END
END Definite;

(* FirstDefinite(x, link, y, jn): link to x's first definite child y,
   or x if there is none; jn is whether every gap before it has join
   set. As in the C, y is the last child looked at when there is no
   definite one. *)
PROCEDURE FirstDefinite*(x: Node; VAR link, y: Node; VAR jn: BOOLEAN);
BEGIN
  jn := TRUE; link := Down(x);
  WHILE link # x DO
    y := Child(link);
    IF y.kind = N.gapObj THEN jn := jn & y(N.GapObj).gap.join
    ELSIF Definite(y) THEN RETURN
    END;
    link := NextDown(link)
  END
END FirstDefinite;

(* NextDefinite(x, link, y): the next definite child after link *)
PROCEDURE NextDefinite*(x: Node; VAR link, y: Node);
BEGIN
  link := NextDown(link);
  WHILE link # x DO
    y := Child(link);
    IF Definite(y) THEN RETURN END;
    link := NextDown(link)
  END
END NextDefinite;

(* NextDefiniteWithGap(x, link, y, g, jn): NextDefinite, with g the
   last gap passed and jn whether every gap passed has join set *)
PROCEDURE NextDefiniteWithGap*(x: Node; VAR link, y, g: Node;
                               VAR jn: BOOLEAN);
BEGIN
  g := NIL; jn := TRUE; link := NextDown(link);
  WHILE link # x DO
    y := Child(link);
    IF y.kind = N.gapObj THEN g := y; jn := jn & y(N.GapObj).gap.join
    ELSIF Definite(y) THEN ASSERT(g # NIL, broken); RETURN
    END;
    link := NextDown(link)
  END
END NextDefiniteWithGap;

PROCEDURE LastDefinite*(x: Node; VAR link, y: Node);
BEGIN
  link := LastDown(x);
  WHILE link # x DO
    y := Child(link);
    IF Definite(y) THEN RETURN END;
    link := PrevDown(link)
  END
END LastDefinite;

PROCEDURE PrevDefinite*(x: Node; VAR link, y: Node);
BEGIN
  link := PrevDown(link);
  WHILE link # x DO
    y := Child(link);
    IF Definite(y) THEN RETURN END;
    link := PrevDown(link)
  END
END PrevDefinite;

(* Disposing of objects *)

(* The link out of thread y (a COL_THR or ROW_THR) that matches parent
   link number count of y *)
PROCEDURE ThreadLink(y: Node; count: INTEGER): Node;
  VAR link, uplink: Node; i: INTEGER;
BEGIN
  link := Down(y); uplink := Up(y); i := 1;
  WHILE (link # y) & (uplink # y) & (i < count) DO
    link := NextDown(link); uplink := NextUp(uplink); INC(i)
  END;
  ASSERT((link # y) & (uplink # y), broken);
  RETURN link
END ThreadLink;

(* DisposeSplitObject: x is a SPLIT, whose two children may be
   threads, shared with other SPLITs; a thread loses the child that
   goes with x as well *)
PROCEDURE DisposeSplitObject(x: Node);
  VAR y: Node; count: INTEGER;
BEGIN
  ASSERT(x.kind = N.split, broken);
  ASSERT(Down(x) # x, broken);
  ASSERT(LastDown(x) # Down(x), broken);
  ASSERT(LastDown(x) = NextDown(Down(x)), broken);

  y := CountChild(Down(x), count);
  IF y.kind = N.colThr THEN DisposeChild(ThreadLink(y, count)) END;
  DisposeChild(Down(x));

  y := CountChild(LastDown(x), count);
  IF y.kind = N.rowThr THEN DisposeChild(ThreadLink(y, count)) END;
  DisposeChild(LastDown(x))
END DisposeSplitObject;

(* DisposeObject(x): disposes of x, which has no parent, and of each
   child that it leaves without one *)
PROCEDURE DisposeObject*(x: Node);
BEGIN
  ASSERT(Up(x) = x, broken);
  IF x.kind = N.split THEN DisposeSplitObject(x)
  ELSE
    WHILE Down(x) # x DO DisposeChild(Down(x)) END;
    Dispose(x)
  END
END DisposeObject;

(* Words *)

PROCEDURE Put(w: N.Word; VAR at: LONGINT; s: ARRAY OF CHAR);
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE (i < LEN(s)) & (s[i] # 0X) DO w.text[at] := s[i]; INC(at); INC(i) END;
  w.text[at] := 0X
END Put;

(* MakeWord(typ, str, pos) *)
PROCEDURE MakeWord*(kind: INTEGER; s: ARRAY OF CHAR; pos: LoutDiag.Pos): N.Word;
  VAR w: N.Word; at: LONGINT;
BEGIN
  w := NewWord(kind, LS.Length(s)); at := 0; Put(w, at, s);
  w.pos := pos;
  RETURN w
END MakeWord;

PROCEDURE MakeWordTwo*(kind: INTEGER; s1, s2: ARRAY OF CHAR;
                       pos: LoutDiag.Pos): N.Word;
  VAR w: N.Word; at: LONGINT;
BEGIN
  w := NewWord(kind, LS.Length(s1) + LS.Length(s2));
  at := 0; Put(w, at, s1); Put(w, at, s2);
  w.pos := pos;
  RETURN w
END MakeWordTwo;

(* MakeWordThree: a WORD, with no position *)
PROCEDURE MakeWordThree*(s1, s2, s3: ARRAY OF CHAR): N.Word;
  VAR w: N.Word; at: LONGINT;
BEGIN
  w := NewWord(N.word, LS.Length(s1) + LS.Length(s2) + LS.Length(s3));
  at := 0; Put(w, at, s1); Put(w, at, s2); Put(w, at, s3);
  w.pos := LoutDiag.none;
  RETURN w
END MakeWordThree;

(* Copying *)

(* CopyObject(x, pos): a copy of unsized object x, at pos, or at x's
   own position if pos is LoutDiag.none (the C's no_fpos). A word's
   copy has only its text, which the two share (Own); environments are
   not copied, and the children of FILTERED are shared. For an ENV, x
   itself is given, and its position is set to pos, as in the C. *)
PROCEDURE CopyObject*(x: Node; pos: LoutDiag.Pos; noPos: BOOLEAN): Node;
  VAR res, link, y: Node; g: N.GapObj;
BEGIN
  CASE x.kind OF
  | N.word, N.qword:
    res := NewText(x.kind, 0, x(N.Word).text);
    res(N.Word).textMap := x(N.Word).textMap
  | N.gapObj:
    g := NewGapObj();
    g.gap := x(N.GapObj).gap;
    g.hspace := x(N.GapObj).hspace; g.vspace := x(N.GapObj).vspace;
    g.pageJoin := x(N.GapObj).pageJoin;
    IF Down(x) # x THEN
      Link(g, CopyObject(Child(Down(x)), pos, noPos))
    END;
    res := g
  | N.nullClos, N.pageLabel, N.cross, N.forceCross, N.beginHeader,
    N.endHeader, N.setHeader, N.clearHeader, N.oneCol, N.oneRow, N.wide,
    N.high, N.hshift, N.vshift, N.hmirror, N.vmirror, N.hscale, N.vscale,
    N.hcover, N.vcover, N.scale, N.kernShrink, N.hcontract, N.vcontract,
    N.hlimited, N.vlimited, N.hexpand, N.vexpand, N.startHvspan,
    N.startHspan, N.startVspan, N.hspan, N.vspan, N.padjust, N.hadjust,
    N.vadjust, N.rotate, N.background, N.rawVerbatim, N.verbatim, N.case,
    N.yield, N.backend, N.xchar, N.font, N.space, N.yunit, N.zunit,
    N.setContext, N.getContext, N.break, N.underline, N.underlineColour,
    N.colour, N.texture, N.outline, N.language, N.currLang, N.currFamily,
    N.currFace, N.currYunit, N.currZunit, N.common, N.rump, N.meld,
    N.insert, N.oneOf, N.next, N.plus, N.minus, N.open, N.tagged,
    N.incgraphic, N.sincgraphic, N.plainGraphic, N.graphic, N.linkSource,
    N.linkDest, N.linkDestNull, N.linkUrl, N.bookmark, N.vcat, N.hcat, N.acat,
    N.envObj:
    res := New(x.kind);
    link := Down(x);
    WHILE link # x DO
      Link(res, CopyObject(Child(link), pos, noPos));
      link := NextDown(link)
    END
  | N.filtered:
    res := New(x.kind);
    link := Down(x);
    WHILE link # x DO Link(res, Child(link)); link := NextDown(link) END
  | N.env:
    res := x
  | N.par:
    res := New(N.par);
    res(N.Object).actual := x(N.Object).actual;
    ASSERT(Down(x) # x, broken);
    Link(res, CopyObject(Child(Down(x)), pos, noPos))
  | N.closure:
    res := New(N.closure);
    link := Down(x);
    WHILE link # x DO
      y := Child(link);
      ASSERT(y.kind # N.closure, broken);
      Link(res, CopyObject(y, pos, noPos));
      link := NextDown(link)
    END;
    res(N.Object).actual := x(N.Object).actual;
    res(N.Object).saveStyle := x(N.Object).saveStyle
  ELSE HALT(broken)
  END;
  IF noPos THEN res(N.Item).pos := x(N.Item).pos
  ELSE res(N.Item).pos := pos
  END;
  RETURN res
END CopyObject;

(* Inserting *)

(* InsertObject(x, ins, style): puts ins at the start of the first
   paragraph (ACAT) in x that can take it, setting ins to NIL if it
   does; a word becomes an ACAT for this. Gives x, or what replaces
   it. *)
PROCEDURE InsertObject*(x: Node; VAR ins: Node; VAR style: N.Style): Node;
  VAR res, link, y, t: Node; g: N.GapObj; a: N.Object;
BEGIN
  CASE x.kind OF
  | N.word, N.qword:
    a := NewObject(N.acat);
    a.pos := x(N.Item).pos;
    ReplaceNode(a, x);
    Link(a, x);
    a.saveStyle := style;
    a.adjustCat := style.padjust;
    res := InsertObject(a, ins, style)
  | N.nullClos, N.beginHeader, N.endHeader, N.setHeader, N.clearHeader,
    N.head, N.cross, N.forceCross, N.pageLabel, N.closure, N.incgraphic,
    N.sincgraphic, N.hspan, N.vspan:
    res := x
  | N.hcat, N.vcat, N.colThr, N.rowThr, N.split:
    link := Down(x);
    WHILE (link # x) & (ins # NIL) DO
      y := Child(link);
      t := InsertObject(y, ins, style);
      link := NextDown(link)
    END;
    res := x
  | N.oneCol, N.oneRow, N.padjust, N.hadjust, N.vadjust, N.hcontract,
    N.vcontract, N.hlimited, N.vlimited, N.hexpand, N.vexpand, N.hmirror,
    N.vmirror, N.hscale, N.vscale, N.hcover, N.vcover, N.plainGraphic,
    N.graphic, N.linkSource, N.linkDest, N.linkDestNull, N.linkUrl,
    N.rotate, N.background, N.scale, N.kernShrink, N.wide, N.high,
    N.hshift, N.vshift, N.startHvspan, N.startHspan, N.startVspan:
    t := InsertObject(Child(LastDown(x)), ins, style);
    res := x
  | N.acat:
    g := NewGapObj();
    N.SetGap(g.gap, FALSE, FALSE, TRUE, N.fixedUnit, N.edgeMode, 0);
    g.hspace := 0; g.vspace := 0;
    g.underline := N.underOff;
    Link(Down(x), g);
    Link(Down(x), ins);
    ins(N.Item).underline := N.underOff;
    ins := NIL;
    res := x
  ELSE HALT(broken)
  END;
  RETURN res
END InsertObject;

(* Melding *)

PROCEDURE ^ EqualManifested*(x, y: Node): BOOLEAN;

(* The components of ACAT p, for Meld: comp[1..len-1] are its definite
   children, those joined by gaps of width 0 made into one ACAT, and
   gaps[i] the gap before comp[i] *)
PROCEDURE Components(p, style: N.Object; VAR comp, gaps: ARRAY OF Node;
                     VAR len: INTEGER);
  VAR link, z, g: Node; jn: BOOLEAN; a: N.Object;
BEGIN
  len := 0; comp[len] := NIL; INC(len);
  g := NIL;
  FirstDefinite(p, link, z, jn);
  WHILE link # p DO
    IF len >= maxMeld THEN
      LoutDiag.Begin(7, 1, "%s: maximum paragraph length (%d) exceeded",
        LoutDiag.fatal, p.pos);
      LoutDiag.S(K.meld); LoutDiag.I(maxMeld - 1); LoutDiag.End
    END;
    ASSERT(z.kind # N.acat, broken);
    IF (g = NIL) OR (g(N.GapObj).gap.width # 0) THEN
      comp[len] := z; gaps[len] := g; INC(len)
    ELSE
      IF comp[len - 1].kind # N.acat THEN
        a := NewObject(N.acat);
        a.saveStyle := style.saveStyle;
        Link(a, comp[len - 1]);
        comp[len - 1] := a
      END;
      Link(comp[len - 1], g);
      Link(comp[len - 1], z)
    END;
    NextDefiniteWithGap(p, link, z, g, jn)
  END
END Components;

(* Meld(x, y): @Meld of the ACATs x and y: the components of each, in
   order, with those in a longest common subsequence once *)
PROCEDURE Meld*(x, y: Node): Node;
  VAR xp, yp, res: N.Object; g: Node; gap: N.GapObj;
    table, dir: ARRAY maxMeld, maxMeld OF INTEGER;
    xcomp, ycomp, xgaps, ygaps: ARRAY maxMeld OF Node;
    xlen, ylen, xi, yi: INTEGER;

  PROCEDURE Take(c: Node);
  BEGIN
    IF c.kind # N.acat THEN Link(Down(res), c)
    ELSE TransferLinks(Down(c), c, Down(res))
    END
  END Take;

BEGIN
  ASSERT(x.kind = N.acat, broken);
  ASSERT(y.kind = N.acat, broken);
  xp := x(N.Object); yp := y(N.Object);
  (* the C makes y's joined components with x's style too *)
  Components(xp, xp, xcomp, xgaps, xlen);
  Components(yp, xp, ycomp, ygaps, ylen);

  table[0, 0] := 0; dir[0, 0] := noDir;
  FOR xi := 1 TO xlen - 1 DO table[xi, 0] := 0; dir[xi, 0] := xDir END;
  FOR yi := 1 TO ylen - 1 DO table[0, yi] := 0; dir[0, yi] := yDir END;
  FOR xi := 1 TO xlen - 1 DO
    FOR yi := 1 TO ylen - 1 DO
      IF EqualManifested(xcomp[xi], ycomp[yi]) THEN
        table[xi, yi] := 1 + table[xi - 1, yi - 1]; dir[xi, yi] := xyDir
      ELSIF table[xi - 1, yi] > table[xi, yi - 1] THEN
        table[xi, yi] := table[xi - 1, yi]; dir[xi, yi] := xDir
      ELSE
        table[xi, yi] := table[xi, yi - 1]; dir[xi, yi] := yDir
      END
    END
  END;

  (* from [xlen-1, ylen-1] back to [0, 0], each taken goes first *)
  res := NewObject(N.acat);
  res.saveStyle := xp.saveStyle;
  xi := xlen - 1; yi := ylen - 1;
  WHILE dir[xi, yi] # noDir DO
    CASE dir[xi, yi] OF
    | xyDir: Take(xcomp[xi]); g := xgaps[xi]; DEC(xi); DEC(yi)
    | yDir: Take(ycomp[yi]); g := ygaps[yi]; DEC(yi)
    | xDir: Take(xcomp[xi]); g := xgaps[xi]; DEC(xi)
    END;
    (* a gap between, the one taken or one made up *)
    IF dir[xi, yi] # noDir THEN
      IF g = NIL THEN
        gap := NewGapObj();
        gap.hspace := 1; gap.vspace := 0;
        gap.pos := LoutDiag.none;
        N.SetGap(gap.gap, FALSE, FALSE, TRUE, N.fixedUnit, N.edgeMode,
          res.saveStyle.spaceGap.width);
        Link(gap, MakeWord(N.word, "1s", gap.pos));
        Link(Down(res), gap)
      ELSE
        ASSERT(Up(g) = LastUp(g), broken);
        Link(Down(res), g)
      END
    END
  END;
  RETURN res
END Meld;

(* Comparing *)

PROCEDURE EqualChildren(x, y: Node): BOOLEAN;
  VAR xl, yl: Node;
BEGIN
  xl := Down(x); yl := Down(y);
  WHILE (xl # x) & (yl # y) DO
    IF ~EqualManifested(Child(xl), Child(yl)) THEN RETURN FALSE END;
    xl := NextDown(xl); yl := NextDown(yl)
  END;
  RETURN (xl = x) & (yl = y)
END EqualChildren;

(* EqualManifested(x, y): whether manifested objects x and y are the
   same, for Meld *)
PROCEDURE EqualManifested*(x, y: Node): BOOLEAN;
  VAR xo, yo: N.Object; name: LS.String;
BEGIN
  IF N.IsWord(x.kind) & N.IsWord(y.kind) THEN
    RETURN x(N.Word).text^ = y(N.Word).text^
  ELSIF x.kind # y.kind THEN
    RETURN FALSE
  END;
  CASE x.kind OF
  | N.gapObj:
    RETURN N.GapEqual(x(N.GapObj).gap, y(N.GapObj).gap)
  | N.closure:
    RETURN (x(N.Object).actual = y(N.Object).actual) & EqualChildren(x, y)
  | N.pageLabel, N.nullClos, N.cross, N.forceCross, N.head, N.split,
    N.hspanner, N.vspanner, N.colThr, N.rowThr, N.acat, N.hcat, N.vcat,
    N.hmirror, N.vmirror, N.hscale, N.vscale, N.beginHeader, N.setHeader,
    N.endHeader, N.clearHeader, N.oneCol, N.oneRow, N.hcover, N.vcover,
    N.hcontract, N.vcontract, N.hexpand, N.vexpand, N.startHspan,
    N.startVspan, N.startHvspan, N.hspan, N.vspan, N.kernShrink,
    N.background, N.graphic, N.plainGraphic, N.linkDest, N.linkDestNull,
    N.linkUrl, N.incgraphic, N.sincgraphic, N.par:
    RETURN EqualChildren(x, y)
  | N.linkSource:
    RETURN EqualManifested(Child(LastDown(x)), Child(LastDown(y)))
  | N.wide, N.high:
    xo := x(N.Object); yo := y(N.Object);
    RETURN N.EqualConstraint(xo.constraint, yo.constraint)
      & EqualChildren(x, y)
  | N.hshift, N.vshift:
    xo := x(N.Object); yo := y(N.Object);
    RETURN (xo.shiftType = yo.shiftType)
      & N.GapEqual(xo.shiftGap, yo.shiftGap) & EqualChildren(x, y)
  | N.scale:
    xo := x(N.Object); yo := y(N.Object);
    RETURN (xo.constraint.bc = yo.constraint.bc)
      & (xo.constraint.fc = yo.constraint.fc) & EqualChildren(x, y)
  | N.rotate:
    xo := x(N.Object); yo := y(N.Object);
    RETURN (xo.constraint.sparec = yo.constraint.sparec)
      & EqualChildren(x, y)
  ELSE
    LoutDiag.Begin(7, 2, "EqualUnsized: type == %s", LoutDiag.fatal,
      x(N.Item).pos);
    name := N.Image(x.kind); LoutDiag.S(name^); LoutDiag.End;
    RETURN FALSE
  END
END EqualManifested;

BEGIN
  useFree := LoutLibc.EnvLength(noFreeLists) < 0
END LoutList.
