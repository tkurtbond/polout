MODULE LoutGlyphs;
(* LoutGlyphs: every glyph of a font, not only those its mapping gives
   codes, for the pages that LoutFonts makes under -8 (PLAN.md, Phase
   14.5, decisions 35 and 36): each glyph found by its Unicode or its
   name, with its metrics, its kerns and the ligatures it begins.

   A glyph is a number from 0; -1 is none. An OpenType or TrueType
   font's glyphs are its own, read from the font as they are asked
   for. An AFM file's are its CharMetrics lines, in order, which
   LoutFonts reads (AddGlyph, AddLigature, AddKern) and then Finish
   sorts for finding. An extra AFM file's characters are not glyphs of
   the font: they are composites, or not in it, and a page could not
   print them by name.

   The numbers are as the AFM file or the font gives them, in
   thousandths of an em: LoutFonts makes them a size's metrics as it
   makes the codes' (ReadCharMetrics, ReadOpenType).

   New code for polout, under the GNU General Public License, version 3
   or later (COPYING). *)

IMPORT LS := LoutStrings, OT := LoutOpenType;

CONST
  none* = -1;
  shift = 2097152;  (* 2^21: a kern pair's key is g1 * shift + g2 *)

TYPE
  Ints = POINTER TO ARRAY OF LONGINT;

  (* a glyph's size: its advance and its ink's box, which ink says it
     has; a glyph with no ink, or whose outline cannot be read, has a
     box of 0s *)
  Box* = RECORD
    wx*, llx*, lly*, urx*, ury*: INTEGER;
    ink*: BOOLEAN
  END;

  (* the ligature of c[0 .. n-1] into glyph lig, and the next that
     begins with c[0] *)
  Ligature* = POINTER TO LigatureDesc;
  LigatureDesc* = RECORD
    n-: INTEGER;
    c-: Ints;
    lig-: LONGINT;
    next-: Ligature
  END;

  Source* = POINTER TO SourceDesc;
  SourceDesc* = RECORD END;

  (* an AFM file's: the glyphs, and the ligatures and kerns by name
     until Finish finds their glyphs *)
  Names = POINTER TO ARRAY OF LS.String;
  Glyph = RECORD
    name: LS.String;
    box: Box;
    u: LONGINT;
    ligs: Ligature
  END;
  Glyphs = POINTER TO ARRAY OF Glyph;
  PendingLig = POINTER TO RECORD
    names: Names;
    next: PendingLig
  END;
  AfmSource = POINTER TO AfmSourceDesc;
  AfmSourceDesc = RECORD (SourceDesc)
    g: Glyphs; n: LONGINT;
    byName, byUni: Ints;  (* the glyphs in order of name, of Unicode *)
    nUni: LONGINT;
    ligs, lastLig: PendingLig;
    kn1, kn2: Names; kv: Ints; nk: LONGINT;  (* the kerns, by name *)
    key, val: Ints; nKey: LONGINT  (* and by pair, in order *)
  END;

  (* an OpenType or TrueType font's *)
  OpenSource = POINTER TO OpenSourceDesc;
  OpenSourceDesc = RECORD (SourceDesc)
    font: OT.Font;
    first: Ints;  (* the first glyphs of the ligatures, in order *)
    ligs: POINTER TO ARRAY OF Ligature  (* and theirs *)
  END;

(* Source: abstract *)

(* The glyph of Unicode u, none if the font has none *)
PROCEDURE (s: Source) Find*(u: LONGINT): LONGINT;
BEGIN HALT(107); RETURN none
END Find;

(* The glyph named name, none if none is *)
PROCEDURE (s: Source) ByName*(name: ARRAY OF CHAR): LONGINT;
BEGIN HALT(107); RETURN none
END ByName;

(* Glyph g's name, "" if the font names none *)
PROCEDURE (s: Source) Name*(g: LONGINT; VAR b: LS.Buffer);
BEGIN HALT(107)
END Name;

PROCEDURE (s: Source) GetBox*(g: LONGINT; VAR box: Box);
BEGIN HALT(107)
END GetBox;

(* The kern of g1 then g2, 0 if none *)
PROCEDURE (s: Source) Kern*(g1, g2: LONGINT): INTEGER;
BEGIN HALT(107); RETURN 0
END Kern;

(* The ligatures that begin with g, in the font's order *)
PROCEDURE (s: Source) Ligatures*(g: LONGINT): Ligature;
BEGIN HALT(107); RETURN NIL
END Ligatures;

(* Sorting: a stable merge sort of a[0 .. n-1] by less *)

TYPE Less = PROCEDURE (s: AfmSource; a, b: LONGINT): BOOLEAN;

PROCEDURE Sort(s: AfmSource; a: Ints; n: LONGINT; less: Less);
  VAR t: Ints; w, lo, mid, hi, i, j, k: LONGINT;
BEGIN
  NEW(t, n + 1); w := 1;
  WHILE w < n DO
    lo := 0;
    WHILE lo < n DO
      mid := lo + w; IF mid > n THEN mid := n END;
      hi := lo + 2 * w; IF hi > n THEN hi := n END;
      i := lo; j := mid; k := lo;
      WHILE (i < mid) & (j < hi) DO
        IF less(s, a[j], a[i]) THEN t[k] := a[j]; INC(j)
        ELSE t[k] := a[i]; INC(i)
        END;
        INC(k)
      END;
      WHILE i < mid DO t[k] := a[i]; INC(i); INC(k) END;
      WHILE j < hi DO t[k] := a[j]; INC(j); INC(k) END;
      lo := hi
    END;
    FOR i := 0 TO n - 1 DO a[i] := t[i] END;
    w := 2 * w
  END
END Sort;

PROCEDURE NameLess(s: AfmSource; a, b: LONGINT): BOOLEAN;
BEGIN RETURN s.g[a].name^ < s.g[b].name^
END NameLess;

PROCEDURE UniLess(s: AfmSource; a, b: LONGINT): BOOLEAN;
BEGIN RETURN s.g[a].u < s.g[b].u
END UniLess;

PROCEDURE KeyLess(s: AfmSource; a, b: LONGINT): BOOLEAN;
BEGIN RETURN s.key[a] < s.key[b]
END KeyLess;

PROCEDURE GrowNames(VAR a: Names; n: LONGINT);
  VAR b: Names; i: LONGINT;
BEGIN
  IF a = NIL THEN NEW(a, 64)
  ELSIF n = LEN(a^) THEN
    NEW(b, 2 * n); FOR i := 0 TO n - 1 DO b[i] := a[i] END; a := b
  END
END GrowNames;

PROCEDURE GrowInts(VAR a: Ints; n: LONGINT);
  VAR b: Ints; i: LONGINT;
BEGIN
  IF a = NIL THEN NEW(a, 64)
  ELSIF n = LEN(a^) THEN
    NEW(b, 2 * n); FOR i := 0 TO n - 1 DO b[i] := a[i] END; a := b
  END
END GrowInts;

(* AFM files *)

PROCEDURE NewAfm*(): Source;
  VAR s: AfmSource;
BEGIN
  NEW(s); NEW(s.g, 256); s.n := 0;
  s.byName := NIL; s.byUni := NIL; s.nUni := 0;
  s.ligs := NIL; s.lastLig := NIL;
  s.kn1 := NIL; s.kn2 := NIL; s.kv := NIL; s.nk := 0;
  s.key := NIL; s.val := NIL; s.nKey := 0;
  RETURN s
END NewAfm;

(* The glyph of a CharMetrics line, named name *)
PROCEDURE AddGlyph*(src: Source; name: ARRAY OF CHAR; box: Box);
  VAR s: AfmSource; t: Glyphs; i: LONGINT;
BEGIN
  s := src(AfmSource);
  IF s.n = LEN(s.g^) THEN
    NEW(t, 2 * s.n); FOR i := 0 TO s.n - 1 DO t[i] := s.g[i] END; s.g := t
  END;
  s.g[s.n].name := LS.New(name); s.g[s.n].box := box;
  s.g[s.n].u := OT.NameUnicode(name); s.g[s.n].ligs := NIL;
  INC(s.n)
END AddGlyph;

(* An L entry of a CharMetrics line: names[0], the line's glyph, then
   names[1 .. n-2], the ligature names[n-1] *)
PROCEDURE AddLigature*(src: Source; names: ARRAY OF LS.String; n: INTEGER);
  VAR s: AfmSource; p: PendingLig; i: INTEGER;
BEGIN
  s := src(AfmSource);
  NEW(p); NEW(p.names, n); p.next := NIL;
  FOR i := 0 TO n - 1 DO p.names[i] := names[i] END;
  IF s.ligs = NIL THEN s.ligs := p ELSE s.lastLig.next := p END;
  s.lastLig := p
END AddLigature;

(* A KPX line's kern, not 0 *)
PROCEDURE AddKern*(src: Source; name1, name2: ARRAY OF CHAR; k: INTEGER);
  VAR s: AfmSource;
BEGIN
  s := src(AfmSource);
  GrowNames(s.kn1, s.nk); GrowNames(s.kn2, s.nk); GrowInts(s.kv, s.nk);
  s.kn1[s.nk] := LS.New(name1); s.kn2[s.nk] := LS.New(name2);
  s.kv[s.nk] := k; INC(s.nk)
END AddKern;

PROCEDURE AfmByName(s: AfmSource; VAR name: ARRAY OF CHAR): LONGINT;
  VAR lo, hi, mid: LONGINT;
BEGIN
  (* the first of those named name, in the file's order *)
  lo := 0; hi := s.n;
  WHILE lo < hi DO
    mid := (lo + hi) DIV 2;
    IF s.g[s.byName[mid]].name^ < name THEN lo := mid + 1 ELSE hi := mid END
  END;
  IF (lo < s.n) & LS.Equal(s.g[s.byName[lo]].name^, name) THEN
    RETURN s.byName[lo]
  END;
  RETURN none
END AfmByName;

(* The glyphs sorted, and the ligatures' and kerns' names found: those
   not all glyphs are dropped, and a pair given twice is the first's *)
PROCEDURE Finish*(src: Source);
  VAR s: AfmSource; i, j, g, last: LONGINT; p: PendingLig; l, t: Ligature;
    ok: BOOLEAN; g1, g2: LONGINT;
BEGIN
  s := src(AfmSource);
  NEW(s.byName, s.n + 1);
  FOR i := 0 TO s.n - 1 DO s.byName[i] := i END;
  Sort(s, s.byName, s.n, NameLess);
  NEW(s.byUni, s.n + 1); s.nUni := 0;
  FOR i := 0 TO s.n - 1 DO
    IF s.g[i].u >= 0 THEN s.byUni[s.nUni] := i; INC(s.nUni) END
  END;
  Sort(s, s.byUni, s.nUni, UniLess);

  p := s.ligs;
  WHILE p # NIL DO
    NEW(l); l.n := SHORT(LEN(p.names^)) - 1; NEW(l.c, l.n); l.next := NIL;
    ok := TRUE;
    FOR i := 0 TO l.n - 1 DO
      l.c[i] := AfmByName(s, p.names[i]^); ok := ok & (l.c[i] # none)
    END;
    l.lig := AfmByName(s, p.names[l.n]^); ok := ok & (l.lig # none);
    IF ok THEN
      g := l.c[0];
      IF s.g[g].ligs = NIL THEN s.g[g].ligs := l
      ELSE
        t := s.g[g].ligs; WHILE t.next # NIL DO t := t.next END;
        t.next := l
      END
    END;
    p := p.next
  END;
  s.ligs := NIL; s.lastLig := NIL;

  NEW(s.key, s.nk + 1); NEW(s.val, s.nk + 1); s.nKey := 0;
  FOR i := 0 TO s.nk - 1 DO
    g1 := AfmByName(s, s.kn1[i]^); g2 := AfmByName(s, s.kn2[i]^);
    IF (g1 # none) & (g2 # none) THEN
      s.key[s.nKey] := g1 * shift + g2; s.val[s.nKey] := s.kv[i];
      INC(s.nKey)
    END
  END;
  s.kn1 := NIL; s.kn2 := NIL;
  (* sorted through an index, so that the values follow their keys *)
  NEW(s.kv, s.nKey + 1);
  FOR i := 0 TO s.nKey - 1 DO s.kv[i] := i END;
  Sort(s, s.kv, s.nKey, KeyLess);
  j := 0; last := -1;
  FOR i := 0 TO s.nKey - 1 DO
    IF s.key[s.kv[i]] # last THEN
      last := s.key[s.kv[i]];
      s.kv[j] := s.kv[i]; INC(j)
    END
  END;
  s.nk := j
END Finish;

PROCEDURE (s: AfmSource) Find*(u: LONGINT): LONGINT;
  VAR lo, hi, mid: LONGINT;
BEGIN
  lo := 0; hi := s.nUni;
  WHILE lo < hi DO
    mid := (lo + hi) DIV 2;
    IF s.g[s.byUni[mid]].u < u THEN lo := mid + 1 ELSE hi := mid END
  END;
  IF (lo < s.nUni) & (s.g[s.byUni[lo]].u = u) THEN RETURN s.byUni[lo] END;
  RETURN none
END Find;

PROCEDURE (s: AfmSource) ByName*(name: ARRAY OF CHAR): LONGINT;
BEGIN RETURN AfmByName(s, name)
END ByName;

PROCEDURE (s: AfmSource) Name*(g: LONGINT; VAR b: LS.Buffer);
BEGIN LS.Clear(b); LS.Append(b, s.g[g].name^)
END Name;

PROCEDURE (s: AfmSource) GetBox*(g: LONGINT; VAR box: Box);
BEGIN box := s.g[g].box
END GetBox;

PROCEDURE (s: AfmSource) Kern*(g1, g2: LONGINT): INTEGER;
  VAR lo, hi, mid, k: LONGINT;
BEGIN
  k := g1 * shift + g2; lo := 0; hi := s.nk;
  WHILE lo < hi DO
    mid := (lo + hi) DIV 2;
    IF s.key[s.kv[mid]] < k THEN lo := mid + 1 ELSE hi := mid END
  END;
  IF (lo < s.nk) & (s.key[s.kv[lo]] = k) THEN
    RETURN SHORT(s.val[s.kv[lo]])
  END;
  RETURN 0
END Kern;

PROCEDURE (s: AfmSource) Ligatures*(g: LONGINT): Ligature;
BEGIN RETURN s.g[g].ligs
END Ligatures;

(* OpenType and TrueType fonts *)

PROCEDURE NewOpen*(font: OT.Font): Source;
  VAR s: OpenSource; l: OT.Ligature; n, i, j, k: LONGINT; t: Ligature;
    last: Ligature;
BEGIN
  NEW(s); s.font := font;
  (* liga's ligatures, by their first glyph, in their order *)
  n := 0; l := OT.Ligatures(font);
  WHILE l # NIL DO INC(n); l := l.next END;
  NEW(s.first, n + 1); NEW(s.ligs, n + 1);
  j := 0; l := OT.Ligatures(font);
  WHILE l # NIL DO
    (* the list of l.c[0], found or begun *)
    k := 0; WHILE (k < j) & (s.first[k] # l.c[0]) DO INC(k) END;
    NEW(t); t.n := SHORT(l.n); NEW(t.c, l.n);
    FOR i := 0 TO l.n - 1 DO t.c[i] := l.c[i] END;
    t.lig := l.lig; t.next := NIL;
    IF k = j THEN s.first[j] := l.c[0]; s.ligs[j] := t; INC(j)
    ELSE
      last := s.ligs[k]; WHILE last.next # NIL DO last := last.next END;
      last.next := t
    END;
    l := l.next
  END;
  s.first[j] := -1;
  RETURN s
END NewOpen;

PROCEDURE (s: OpenSource) Find*(u: LONGINT): LONGINT;
  VAR g: LONGINT;
BEGIN
  g := OT.Lookup(s.font, u);
  IF g > 0 THEN RETURN g ELSE RETURN none END
END Find;

PROCEDURE (s: OpenSource) ByName*(name: ARRAY OF CHAR): LONGINT;
  VAR g: LONGINT;
BEGIN
  g := OT.GlyphByName(s.font, name);
  IF g > 0 THEN RETURN g ELSE RETURN none END
END ByName;

PROCEDURE (s: OpenSource) Name*(g: LONGINT; VAR b: LS.Buffer);
  VAR t: ARRAY 256 OF CHAR;
BEGIN
  OT.GlyphName(s.font, g, t); LS.Clear(b); LS.Append(b, t)
END Name;

(* As ReadOpenType finds a code's *)
PROCEDURE (s: OpenSource) GetBox*(g: LONGINT; VAR box: Box);
  VAR x0, y0, x1, y1: LONGREAL;
BEGIN
  box.wx := SHORT(OT.Thousandths(s.font, OT.Advance(s.font, g), 0));
  IF OT.Box(s.font, g, x0, y0, x1, y1) THEN
    box.llx := SHORT(OT.ThousandthsReal(s.font, x0, -1));
    box.lly := SHORT(OT.ThousandthsReal(s.font, y0, -1));
    box.urx := SHORT(OT.ThousandthsReal(s.font, x1, 1));
    box.ury := SHORT(OT.ThousandthsReal(s.font, y1, 1));
    box.ink := TRUE
  ELSE
    box.llx := 0; box.lly := 0; box.urx := 0; box.ury := 0;
    box.ink := FALSE
  END
END GetBox;

PROCEDURE (s: OpenSource) Kern*(g1, g2: LONGINT): INTEGER;
BEGIN RETURN SHORT(OT.Thousandths(s.font, OT.Kern(s.font, g1, g2), 0))
END Kern;

PROCEDURE (s: OpenSource) Ligatures*(g: LONGINT): Ligature;
  VAR k: LONGINT;
BEGIN
  k := 0;
  WHILE (s.first[k] # -1) & (s.first[k] # g) DO INC(k) END;
  RETURN s.ligs[k]  (* NIL at the end *)
END Ligatures;

END LoutGlyphs.
