MODULE LoutListTest;
(* Tests of LoutList: the lists of the object graph, and z07.c's
   operations on objects. *)

IMPORT Out, LoutDiag, LS := LoutStrings, N := LoutNodes, L := LoutList;

VAR failures: INTEGER; style: N.Style;

PROCEDURE Report(ok: BOOLEAN; name: ARRAY OF CHAR);
BEGIN
  IF ok THEN Out.String("ok   - ") ELSE Out.String("FAIL - "); INC(failures) END;
  Out.String(name); Out.Ln
END Report;

PROCEDURE Word(s: ARRAY OF CHAR): N.Node;
BEGIN RETURN L.MakeWord(N.word, s, LoutDiag.none)
END Word;

PROCEDURE Gap(width: INTEGER): N.Node;
  VAR g: N.GapObj;
BEGIN
  g := L.NewGapObj();
  N.SetGap(g.gap, FALSE, FALSE, TRUE, N.fixedUnit, N.edgeMode, width);
  RETURN g
END Gap;

(* An ACAT of the words of s, separated by gaps of width 1 *)
PROCEDURE Para(s: ARRAY OF CHAR): N.Node;
  VAR x: N.Node; w: ARRAY 32 OF CHAR; i, j: INTEGER;
BEGIN
  x := L.New(N.acat); i := 0;
  WHILE s[i] # 0X DO
    j := 0;
    WHILE (s[i] # 0X) & (s[i] # " ") DO w[j] := s[i]; INC(i); INC(j) END;
    w[j] := 0X;
    IF L.Down(x) # x THEN L.Link(x, Gap(1)) END;
    L.Link(x, Word(w));
    IF s[i] = " " THEN INC(i) END
  END;
  RETURN x
END Para;

(* The children of x, words as their text and gaps as "_" *)
PROCEDURE Flat(x: N.Node; VAR b: LS.Buffer);
  VAR link, y: N.Node;
BEGIN
  LS.Clear(b);
  link := L.Down(x);
  WHILE link # x DO
    y := L.Child(link);
    IF N.IsWord(y.kind) THEN LS.Append(b, y(N.Word).text^)
    ELSIF y.kind = N.gapObj THEN LS.Char(b, "_")
    ELSE LS.Char(b, "?")
    END;
    link := L.NextDown(link)
  END
END Flat;

PROCEDURE Is(x: N.Node; want, name: ARRAY OF CHAR);
  VAR b: LS.Buffer;
BEGIN
  Flat(x, b);
  Report(LS.Equal(b.s^, want), name);
  IF ~LS.Equal(b.s^, want) THEN Out.String("  got: "); Out.String(b.s^); Out.Ln END
END Is;

PROCEDURE Lists;
  VAR p, q, a, b, c, link, t: N.Node; i: INTEGER;
BEGIN
  p := L.New(N.vcat);
  Report((L.Down(p) = p) & (L.Up(p) = p) & (L.LastDown(p) = p), "New is alone");
  a := Word("a"); b := Word("b"); c := Word("c");
  L.Link(p, a); L.Link(p, b); L.Link(p, c);
  Is(p, "abc", "Link puts children last");
  Report((L.Child(L.Down(p)) = a) & (L.Child(L.LastDown(p)) = c)
    & (L.Parent(L.Up(b)) = p), "Child and Parent");
  q := L.New(N.hcat); L.Link(q, b);
  t := L.CountChild(L.LastUp(b), i);
  Report((t = b) & (i = 2) & (L.Parent(L.LastUp(b)) = q), "CountChild");
  Report((L.UpDim(b, N.colm) = L.Up(b)) & (L.UpDim(b, N.rowm) = L.LastUp(b)),
    "UpDim");
  L.Link(L.Down(p), Word("z"));
  Is(p, "zabc", "Link to a link goes before it");
  L.DeleteLink(L.Down(p));
  Is(p, "abc", "DeleteLink");
  link := L.NextDown(L.Down(p));
  L.DisposeChild(link);
  Is(p, "ac", "DisposeChild");
  Report(b.kind # N.disposed, "DisposeChild keeps a child with a parent");
  L.DisposeChild(L.Down(q));
  Report((b.kind = N.disposed) & (L.Down(q) = q), "DisposeChild disposes an orphan");
  L.MoveLink(L.Down(p), q, N.parent);
  Is(p, "c", "MoveLink, from");
  Is(q, "a", "MoveLink, to");
  q := Para("x y z");
  L.TransferLinks(L.Down(q), L.LastDown(q), L.Down(p));
  Is(q, "z", "TransferLinks, from");
  Is(p, "x_y_c", "TransferLinks, to");
  q := Para("m n");
  L.MergeNode(p, q);
  Is(p, "x_y_cm_n", "MergeNode");
  Report(q.kind = N.disposed, "MergeNode disposes");
  t := Para("u v");
  L.Link(L.New(N.vcat), t);
  L.DeleteNode(t);
  Report((t.kind = N.disposed) & (L.Up(t) = t) & (L.Down(t) = t), "DeleteNode");
  L.DisposeObject(p);
  Report(p.kind = N.disposed, "DisposeObject")
END Lists;

PROCEDURE Definites;
  VAR x, link, y, g: N.Node; jn: BOOLEAN;
BEGIN
  x := Para("a b c");
  L.FirstDefinite(x, link, y, jn);
  Report((y(N.Word).text^ = "a") & jn, "FirstDefinite");
  L.NextDefiniteWithGap(x, link, y, g, jn);
  Report((y(N.Word).text^ = "b") & (g.kind = N.gapObj) & jn, "NextDefiniteWithGap");
  L.NextDefinite(x, link, y);
  Report(y(N.Word).text^ = "c", "NextDefinite");
  L.NextDefinite(x, link, y);
  Report(link = x, "NextDefinite at the end");
  L.LastDefinite(x, link, y);
  L.PrevDefinite(x, link, y);
  Report(y(N.Word).text^ = "b", "LastDefinite and PrevDefinite")
END Definites;

PROCEDURE Words;
  VAR w: N.Word; p: LoutDiag.Pos;
BEGIN
  LoutDiag.SetPos(p, 1, 2, 3);
  w := L.MakeWord(N.qword, "abc", p);
  Report((w.kind = N.qword) & (w.text^ = "abc") & (w.pos.line = 2), "MakeWord");
  w := L.MakeWordTwo(N.word, "ab", "cd", p);
  Report(w.text^ = "abcd", "MakeWordTwo");
  w := L.MakeWordThree("a", "", "bc");
  Report((w.text^ = "abc") & (w.kind = N.word), "MakeWordThree")
END Words;

PROCEDURE Copying;
  VAR x, y, e, c: N.Node; p, q: LoutDiag.Pos;
BEGIN
  LoutDiag.SetPos(p, 1, 2, 3); LoutDiag.SetPos(q, 1, 7, 8);
  x := Para("a b");
  x(N.Item).pos := p;
  y := L.CopyObject(x, LoutDiag.none, TRUE);
  Is(y, "a_b", "CopyObject");
  Report((y # x) & (L.Child(L.Down(y)) # L.Child(L.Down(x)))
    & (y(N.Item).pos.line = 2), "CopyObject copies, keeping the position");
  y := L.CopyObject(x, q, FALSE);
  c := L.Child(L.Down(y));
  Report((y(N.Item).pos.line = 7) & (c(N.Item).pos.line = 7),
    "CopyObject at a position");
  Report(L.EqualManifested(x, y), "EqualManifested of a copy");
  e := L.New(N.env);
  y := L.CopyObject(e, q, FALSE);
  Report((y = e) & (e(N.Item).pos.line = 7), "CopyObject of ENV")
END Copying;

PROCEDURE Inserting;
  VAR p, x, ins, r: N.Node;
BEGIN
  p := L.New(N.vcat); x := Word("hello"); L.Link(p, x);
  ins := Word("pre");
  style.padjust := TRUE;
  r := L.InsertObject(x, ins, style);
  Report((r.kind = N.acat) & (ins = NIL) & (L.Child(L.Down(p)) = r)
    & r(N.Object).adjustCat, "InsertObject into a word");
  Is(r, "pre_hello", "InsertObject puts it first");
  ins := Word("x"); L.Link(p, L.New(N.hcat));
  r := L.InsertObject(p, ins, style);
  Is(L.Child(L.Down(p)), "x_pre_hello", "InsertObject takes the first paragraph")
END Inserting;

PROCEDURE Melding;
  VAR x, y, r: N.Node;
BEGIN
  r := L.Meld(Para("a b c"), Para("a d c"));
  Is(r, "a_b_d_c", "Meld");
  r := L.Meld(Para("a b"), Para("c"));
  Is(r, "a_b_c", "Meld, nothing in common");
  x := Para("a"); y := Para("a");
  Report(L.EqualManifested(x, y), "EqualManifested");
  L.Link(y, Gap(1)); L.Link(y, Word("b"));
  Report(~L.EqualManifested(x, y), "EqualManifested, more children");
  Report(L.EqualManifested(Word("a"), L.MakeWord(N.qword, "a", LoutDiag.none)),
    "EqualManifested of WORD and QWORD");
  Report(~L.EqualManifested(Gap(1), Gap(2)), "EqualManifested of gaps")
END Melding;

(* A word's copy shares its text until either is given its own *)
PROCEDURE Sharing;
  VAR x, y, z: N.Node; w: N.Word;
BEGIN
  x := Word("hello");
  y := L.CopyObject(x, LoutDiag.none, TRUE);
  z := L.CopyObject(y, LoutDiag.none, TRUE);
  Report(y(N.Word).text = x(N.Word).text, "CopyObject shares a word's text");
  w := y(N.Word); L.Own(w); w.text[1] := 0X;
  Report(w.text^ = "h", "Own, and a change");
  Report((x(N.Word).text^ = "hello") & (z(N.Word).text^ = "hello"),
    "the words that shared the text keep it")
END Sharing;

(* poc's heap keeps free blocks by exact size up to 512 bytes, with a
   header of up to 16: the nodes made most must fit *)
PROCEDURE Sizes;
BEGIN
  Report((SIZE(N.ObjectDesc) <= 496) & (SIZE(N.WordDesc) <= 496)
    & (SIZE(N.GapObjDesc) <= 496), "nodes fit the heap's exact sizes")
END Sizes;

PROCEDURE Images;
  VAR s: LS.String;
BEGIN
  s := N.Image(N.acat); Report(s^ = "acat", "Image of ACAT");
  s := N.Image(N.closure); Report(s^ = "closure", "Image of CLOSURE");
  s := N.Image(-1); Report(s^ = "?? (-1)", "Image out of range")
END Images;

BEGIN
  failures := 0;
  Lists; Definites; Words; Copying; Inserting; Melding; Images; Sharing; Sizes;
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END LoutListTest.
