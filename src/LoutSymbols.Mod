MODULE LoutSymbols;
(* LoutSymbols: the symbol table, the scope stack, and the uses
   relation between symbols.

   A symbol is an N.Symbol node. Its name is a WORD in the hash
   table, the symbol's first parent; every symbol of that name is a
   child of the word, in the order they were inserted. A symbol is
   also a child of its enclosing symbol, so a symbol's children
   include its parameters and local definitions.

   The scope stack says which symbols a name can mean: SearchSym
   looks from its top down to StartSym for a symbol of that name
   enclosed by the symbol at each level, subject to the level's
   flags (named parameters only, visible ones only, the body
   parameter allowed) and to the two suppressions. The C's limit of
   300 levels is kept, since error 29.2 shows it.

   The uses relation (z30) records which symbol's body invokes which,
   as circular lists (N.Uses) whose head is the last item, as in the
   C, so that items keep the order they were added in.

   Differences from the C: FullSymName has no limit of 20 levels (the
   C gave the innermost 20 and dropped the rest); PLAN.md, Phase 3.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z29.c and
   z30.c:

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

IMPORT LoutDiag, LS := LoutStrings, K := LoutKeywords, N := LoutNodes,
  L := LoutList, LoutChars, F := LoutFiles;

CONST
  broken = 105;    (* halt: the scope stack used as it must not be, a C assert *)
  maxStack = 300;  (* MAX_STACK *)
  maxTab = 1783;   (* MAX_TAB *)

TYPE
  Node = N.Node;

VAR
  startSym*: N.Symbol;  (* StartSym, the symbol enclosing all others *)
  (* z01's other symbols, set as the predefined symbols are loaded *)
  galleySym*, forceGalleySym*, inputSym*, printSym*, filterInSym*,
  filterOutSym*, filterErrSym*, verbatimSym*, rawVerbatimSym*,
  optGallSym*: N.Symbol;

  scope: ARRAY maxStack OF Node;
  nparsOnly, visOnly, bodyOk: ARRAY maxStack OF BOOLEAN;
  scopeTop: INTEGER;
  suppressScope, suppressVisible: BOOLEAN;
  table: ARRAY maxTab OF Node;  (* each a list head of name words *)

(* The C's hash: the sum of the characters, mod MAX_TAB *)
PROCEDURE Hash(s-: ARRAY OF CHAR; start, len: LONGINT): INTEGER;
  VAR sum, i: LONGINT;
BEGIN
  sum := 0;
  FOR i := start TO start + len - 1 DO sum := sum + ORD(s[i]) END;
  RETURN SHORT(sum MOD maxTab)
END Hash;

PROCEDURE Sym(x: Node): N.Symbol;
BEGIN RETURN x(N.Symbol)
END Sym;

(* InitSym *)
PROCEDURE Init*;
  VAR i: INTEGER;
BEGIN
  scopeTop := 0; suppressScope := FALSE; suppressVisible := FALSE;
  FOR i := 0 TO maxTab - 1 DO table[i] := L.New(N.acat) END;
  startSym := NIL
END Init;

(* Scopes *)

PROCEDURE PushScope*(x: Node; npars, vis: BOOLEAN);
  VAR s: N.Symbol;
BEGIN
  ASSERT(~suppressScope, broken);
  IF scopeTop >= maxStack THEN
    s := Sym(x);
    LoutDiag.Error(29, 2, "scope depth limit exceeded", LoutDiag.intern, s.pos)
  END;
  scope[scopeTop] := x;
  nparsOnly[scopeTop] := npars;
  visOnly[scopeTop] := vis;
  bodyOk[scopeTop] := FALSE;
  INC(scopeTop)
END PushScope;

PROCEDURE PopScope*;
BEGIN
  ASSERT(scopeTop > 0, broken);
  ASSERT(~suppressScope, broken);
  DEC(scopeTop)
END PopScope;

(* Make every child of a symbol acceptable, not only the exported *)
PROCEDURE SuppressVisible*;
BEGIN suppressVisible := TRUE
END SuppressVisible;

PROCEDURE UnSuppressVisible*;
BEGIN suppressVisible := FALSE
END UnSuppressVisible;

(* Make every search fail, but for @Include and @SysInclude *)
PROCEDURE SuppressScope*;
BEGIN suppressScope := TRUE
END SuppressScope;

PROCEDURE UnSuppressScope*;
BEGIN suppressScope := FALSE
END UnSuppressScope;

(* SwitchScope(sym): push the scopes that enclose sym, outermost first
   (if sym is NIL, StartSym); UnSwitchScope(sym) pops them *)
PROCEDURE SwitchScope*(sym: Node);
  VAR s: N.Symbol; stack: POINTER TO ARRAY OF Node; i, n: INTEGER;
BEGIN
  IF sym = NIL THEN PushScope(startSym, FALSE, FALSE)
  ELSE
    n := 0; s := Sym(sym);
    WHILE s # startSym DO INC(n); s := Sym(s.enclosing) END;
    NEW(stack, n + 1);
    i := 0; s := Sym(sym);
    WHILE s # startSym DO stack[i] := s.enclosing; INC(i); s := Sym(s.enclosing) END;
    WHILE i > 0 DO DEC(i); PushScope(stack[i], FALSE, FALSE) END
  END
END SwitchScope;

PROCEDURE UnSwitchScope*(sym: Node);
  VAR s: N.Symbol;
BEGIN
  IF sym = NIL THEN PopScope
  ELSE
    s := Sym(sym);
    WHILE s # startSym DO PopScope; s := Sym(s.enclosing) END
  END
END UnSwitchScope;

(* Allow, or disallow, the body parameter of the symbol on top *)
PROCEDURE BodyParAllowed*;
BEGIN bodyOk[scopeTop - 1] := TRUE
END BodyParAllowed;

PROCEDURE BodyParNotAllowed*;
BEGIN bodyOk[scopeTop - 1] := FALSE
END BodyParNotAllowed;

(* Snapshots of the scope stack, down to StartSym: GetScopeSnapshot
   takes one, as an ACAT of SCOPE_SNAPSHOT nodes, innermost first;
   LoadScopeSnapshot makes it the scope; ClearScopeSnapshot returns
   to the scope before the Load *)
PROCEDURE GetScopeSnapshot*(): Node;
  VAR ss: N.Object; x: N.Object; i: INTEGER;
BEGIN
  ss := L.NewObject(N.acat);
  i := scopeTop - 1;
  WHILE scope[i] # startSym DO
    x := L.NewObject(N.scopeSnapshot);
    L.Link(ss, x); L.Link(x, scope[i]);
    x.ssNparsOnly := nparsOnly[i];
    x.ssVisOnly := visOnly[i];
    x.ssBodyOk := bodyOk[i];
    DEC(i)
  END;
  ss.ssSuppress := suppressVisible;
  RETURN ss
END GetScopeSnapshot;

PROCEDURE LoadScopeSnapshot*(ss: Node);
  VAR link, x, sym: Node; s: N.Item; xi: N.Item; tmp: BOOLEAN;
BEGIN
  ASSERT(ss.kind = N.acat, broken);
  PushScope(startSym, FALSE, FALSE);
  link := L.LastDown(ss);
  WHILE link # ss DO
    x := L.Child(link);
    ASSERT(x.kind = N.scopeSnapshot, broken);
    xi := x(N.Item);
    sym := L.Child(L.Down(x));
    PushScope(sym, xi.ssNparsOnly, xi.ssVisOnly);
    bodyOk[scopeTop - 1] := xi.ssBodyOk;
    link := L.PrevDown(link)
  END;
  s := ss(N.Item);
  tmp := suppressVisible;
  suppressVisible := s.ssSuppress;
  s.ssSuppress := tmp
END LoadScopeSnapshot;

PROCEDURE ClearScopeSnapshot*(ss: Node);
  VAR s: N.Item;
BEGIN
  WHILE scope[scopeTop - 1] # startSym DO DEC(scopeTop) END;
  DEC(scopeTop);
  s := ss(N.Item);
  suppressVisible := s.ssSuppress
END ClearScopeSnapshot;

(* The name word of s's name in the table, if there is one, else NIL.
   Compares without taking each text's length first, for speed. *)
PROCEDURE FindName(s-: ARRAY OF CHAR; start, len: LONGINT): N.Word;
  VAR entry, plink, p: Node; w: N.Word; i: LONGINT; same: BOOLEAN;
BEGIN
  entry := table[Hash(s, start, len)];
  plink := L.Down(entry);
  WHILE plink # entry DO
    p := L.Child(plink); w := p(N.Word);
    IF len < LEN(w.text^) THEN
      i := 0; same := TRUE;
      WHILE same & (i < len) DO
        same := (w.text[i] = s[start + i]) & (w.text[i] # 0X); INC(i)
      END;
      same := same & (w.text[len] = 0X);
      IF same THEN RETURN w END
    END;
    plink := L.NextDown(plink)
  END;
  RETURN NIL
END FindName;

(* Link s under the name word for str, making the word if need be;
   if a symbol of that name has s's enclosing symbol, give message
   (set, num) *)
PROCEDURE LinkName(str: ARRAY OF CHAR; s: N.Symbol; pos: LoutDiag.Pos;
                   num: INTEGER; fmt: ARRAY OF CHAR);
  VAR p: N.Word; len: LONGINT; link, q: Node; qs: N.Symbol; b: LS.Buffer;
    done: BOOLEAN;
BEGIN
  len := LS.Length(str);
  p := FindName(str, 0, len);
  IF p # NIL THEN
    link := L.Down(p); done := FALSE;
    WHILE ~done & (link # p) DO
      q := L.Child(link); qs := Sym(q);
      IF s.enclosing = qs.enclosing THEN
        F.FilePos(b, qs.pos);
        LoutDiag.Begin(29, num, fmt, LoutDiag.warn, s.pos);
        LoutDiag.S(str); LoutDiag.S(b.s^); LoutDiag.End;
        IF (num = 7) & LoutDiag.altFormat THEN
          LoutDiag.Begin(29, 13, "symbol %s previously defined here",
            LoutDiag.warn, qs.pos);
          LoutDiag.S(str); LoutDiag.End
        END;
        done := TRUE
      END;
      link := L.NextDown(link)
    END
  ELSE
    p := L.MakeWord(N.word, str, pos);
    L.Link(table[Hash(str, 0, len)], p)
  END;
  L.Link(p, s)
END LinkName;

(* Mark the targets of the cross reference body, a CLOSURE first *)
PROCEDURE MarkExternTarget(body: Node);
  VAR sym: Node; c: N.Object; a: N.Symbol;
BEGIN
  sym := L.Child(L.Down(body));
  IF sym.kind = N.closure THEN
    c := sym(N.Object); a := Sym(c.actual);
    a.isExternTarget := TRUE; a.usesExternTarget := TRUE
  END
END MarkExternTarget;

(* InsertSym: a new symbol, named str, of the kind (LOCAL, MACRO or a
   parameter), enclosed by enclosing and with body body. An illegal
   name is warned of, but inserted all the same, as in the C. *)
PROCEDURE InsertSym*(str: ARRAY OF CHAR; kind: INTEGER; pos: LoutDiag.Pos;
    prec: INTEGER; indefinite, recursive: BOOLEAN; predefined: INTEGER;
    enclosing, body: Node): N.Symbol;
  VAR x, tmp, link, p: Node; s, e, t, ps: N.Symbol;
BEGIN
  IF ~LoutChars.LegalName(str) THEN
    LoutDiag.Begin(29, 3, "invalid symbol name %s", LoutDiag.warn, pos);
    LoutDiag.S(str); LoutDiag.End
  END;
  x := L.New(kind); s := Sym(x);
  s.pos := pos;
  s.rightAssoc := TRUE;
  s.precedence := prec;
  s.indefinite := indefinite;
  s.recursive := recursive;
  s.predefined := predefined;
  s.enclosing := enclosing;
  s.symBody := body;
  s.horizGalley := N.rowm;
  IF enclosing # NIL THEN e := Sym(enclosing) ELSE e := NIL END;

  IF (e # NIL) & (e.kind = N.npar) THEN s.dirty := TRUE; e.dirty := TRUE END;

  IF N.IsPar(kind) THEN e.hasPar := TRUE END;
  IF kind = N.lpar THEN e.hasLpar := TRUE END;
  IF kind = N.rpar THEN e.hasRpar := TRUE END;

  (* a code letter, from a to z, for each NPAR, used in databases;
     after z, and after a space, it is a space *)
  IF kind = N.npar THEN
    IF L.LastDown(e) # e THEN
      tmp := L.Child(L.LastDown(e));
      IF tmp.kind = N.npar THEN
        t := Sym(tmp);
        IF (t.nparCode = "z") OR (t.nparCode = " ") THEN s.nparCode := " "
        ELSE s.nparCode := CHR(ORD(t.nparCode) + 1)
        END
      ELSE s.nparCode := "a"
      END
    ELSE s.nparCode := "a"
    END
  END;

  IF LS.Equal(str, K.target) THEN
    s.isTarget := TRUE; e.hasTarget := TRUE;
    (* @Target after @Key: note the external target *)
    IF e.hasKey & (body # NIL) & N.IsCross(body.kind) THEN
      IF L.LastDown(body) # L.Down(body) THEN MarkExternTarget(body) END
    END
  END;

  IF (e # NIL) & (e.kind = N.local) THEN
    IF LS.Equal(str, K.tag) THEN
      s.isTag := TRUE; e.hasTag := TRUE; e.dirty := TRUE
    END;
    IF LS.Equal(str, K.optimize) THEN
      s.isOptimize := TRUE; e.hasOptimize := TRUE
    END;
    IF LS.Equal(str, K.key) THEN
      s.isKey := TRUE; e.hasKey := TRUE; e.dirty := TRUE;
      (* @Key after @Target: note the external target *)
      link := L.Down(e);
      WHILE link # e DO
        p := L.Child(link);
        IF p IS N.Symbol THEN
          ps := Sym(p);
          IF ps.isTarget & (ps.symBody # NIL) & N.IsCross(ps.symBody.kind) THEN
            MarkExternTarget(ps.symBody)
          END
        END;
        link := L.NextDown(link)
      END
    END;
    IF LS.Equal(str, K.merge) THEN
      s.isMerge := TRUE; e.hasMerge := TRUE
    END;
    IF LS.Equal(str, K.enclose) THEN
      s.isEnclose := TRUE; e.hasEnclose := TRUE
    END
  END;

  IF LS.Equal(str, K.filter) THEN
    IF (kind # N.local) OR (e = startSym) THEN
      LoutDiag.Begin(29, 4, "%s must be a local definition", LoutDiag.warn,
        s.pos);
      LoutDiag.S(str); LoutDiag.End
    ELSIF ~e.hasRpar THEN
      LoutDiag.Begin(29, 14,
        "%s must lie within a symbol with a right parameter",
        LoutDiag.warn, s.pos);
      LoutDiag.S(K.filter); LoutDiag.End
    ELSE
      e.filter := s; e.precedence := N.filterPrec
    END
  END;

  IF (kind = N.rpar) & e.hasBody & (s.isTag OR s.isKey OR s.isOptimize) THEN
    LoutDiag.Begin(29, 5, "a body parameter may not be named %s",
      LoutDiag.warn, s.pos);
    LoutDiag.S(str); LoutDiag.End
  END;
  IF (kind = N.rpar) & e.hasTarget & (s.isTag OR s.isKey OR s.isOptimize) THEN
    LoutDiag.Begin(29, 6, "the right parameter of a galley may not be called %s",
      LoutDiag.warn, s.pos);
    LoutDiag.S(str); LoutDiag.End
  END;

  LinkName(str, s, pos, 7, "symbol %s previously defined at%s");
  IF e # NIL THEN L.Link(e, s) END;
  RETURN s
END InsertSym;

(* InsertAlternativeName: str as another name of s *)
PROCEDURE InsertAlternativeName*(str: ARRAY OF CHAR; s: N.Symbol;
                                 pos: LoutDiag.Pos);
BEGIN
  LinkName(str, s, pos, 12, "symbol name %s previously defined at%s")
END InsertAlternativeName;

(* SearchSym: the symbol that s[start .. start+len-1] means in the
   current scope, or NIL *)
PROCEDURE SearchSym*(s-: ARRAY OF CHAR; start, len: LONGINT): N.Symbol;
  VAR p: N.Word; link, q: Node; qs, e: N.Symbol; i: INTEGER;
BEGIN
  p := FindName(s, start, len);
  IF p # NIL THEN
    i := scopeTop;
    REPEAT
      DEC(i);
      link := L.Down(p);
      WHILE link # p DO
        q := L.Child(link); qs := Sym(q); e := NIL;
        IF qs.enclosing # NIL THEN e := Sym(qs.enclosing) END;
        IF (qs.enclosing = scope[i])
          & (~nparsOnly[i] OR (qs.kind = N.npar))
          & (~visOnly[i] OR qs.visible OR suppressVisible)
          & (bodyOk[i] OR (qs.kind # N.rpar) OR ~e.hasBody OR suppressVisible)
          & (~suppressScope OR LS.Equal(p.text^, K.include)
             OR LS.Equal(p.text^, K.sysinclude)) THEN
          RETURN qs
        END;
        link := L.NextDown(link)
      END
    UNTIL (i = 0) OR (scope[i] = startSym)
  END;
  RETURN NIL
END SearchSym;

(* The name of symbol s *)
PROCEDURE SymName*(s: Node): LS.String;
  VAR p: Node; w: N.Word;
BEGIN
  IF s = NIL THEN RETURN LS.New("<nilobj>") END;
  p := L.Parent(L.Up(s));
  ASSERT(N.IsWord(p.kind), broken);
  w := p(N.Word);
  RETURN w.text
END SymName;

(* FullSymName: the names of the symbols that enclose x, outermost
   first but for StartSym, and x's own, each separated by sep. As the
   C, it is fatal if they come to MAX_BUFF characters or more. *)
PROCEDURE FullSymName*(x: Node; sep: ARRAY OF CHAR): LS.String;
  VAR s: N.Symbol; n, i: INTEGER; stack: POINTER TO ARRAY OF N.Symbol;
    b: LS.Buffer; name: LS.String;
BEGIN
  IF x = NIL THEN RETURN LS.New("<nilobj>") END;
  s := Sym(x); ASSERT(s.enclosing # NIL, broken);
  n := 0;
  WHILE s.enclosing # NIL DO INC(n); s := Sym(s.enclosing) END;
  NEW(stack, n);
  s := Sym(x); i := 0;
  WHILE s.enclosing # NIL DO stack[i] := s; INC(i); s := Sym(s.enclosing) END;
  (* s is now StartSym, whose position the C's message gives *)
  LS.Clear(b);
  i := n - 1;
  WHILE i > 0 DO
    name := SymName(stack[i]);
    IF LS.Length(name^) + LS.Length(sep) + LS.Length(b.s^) >= N.maxBuff THEN
      LoutDiag.Error(29, 8, "full name of symbol is too long", LoutDiag.fatal,
        s.pos)
    END;
    LS.Append(b, name^); LS.Append(b, sep);
    DEC(i)
  END;
  name := SymName(stack[0]);
  IF LS.Length(name^) + LS.Length(b.s^) >= N.maxBuff THEN
    LoutDiag.Error(29, 9, "full name of symbol is too long", LoutDiag.fatal,
      s.pos)
  END;
  LS.Append(b, name^);
  RETURN LS.Result(b)
END FullSymName;

(* ChildSym(s, kind): s's own parameter of the kind, LPAR or RPAR *)
PROCEDURE ChildSym*(s: Node; kind: INTEGER): N.Symbol;
  VAR link, y: Node; ys, ss: N.Symbol; name, kn: LS.String;
BEGIN
  link := L.Down(s);
  WHILE link # s DO
    y := L.Child(link);
    IF y.kind = kind THEN
      ys := Sym(y);
      IF ys.enclosing = s THEN RETURN ys END
    END;
    link := L.NextDown(link)
  END;
  ss := Sym(s);
  LoutDiag.Begin(29, 10, "symbol %s has missing %s", LoutDiag.fatal, ss.pos);
  name := SymName(s); kn := N.Image(kind);
  LoutDiag.S(name^); LoutDiag.S(kn^); LoutDiag.End;
  RETURN NIL
END ChildSym;

(* ChildSymWithCode(s, code): the named parameter with the code of
   the symbol s (a token) invokes *)
PROCEDURE ChildSymWithCode*(s: Node; code: CHAR): N.Symbol;
  VAR link, y, a: Node; ys: N.Symbol; o: N.Object; name: LS.String;
BEGIN
  o := s(N.Object); a := o.actual;
  link := L.Down(a);
  WHILE link # a DO
    y := L.Child(link);
    IF y.kind = N.npar THEN
      ys := Sym(y);
      IF (ys.enclosing = a) & (ys.nparCode = code) THEN RETURN ys END
    END;
    link := L.NextDown(link)
  END;
  LoutDiag.Begin(29, 11,
    "symbol %s has erroneous code %c (database out of date?)",
    LoutDiag.fatal, o.pos);
  name := SymName(a);
  LoutDiag.S(name^); LoutDiag.C(code); LoutDiag.End;
  RETURN NIL
END ChildSymWithCode;

(* Uses (z30) *)

(* Add y to the list whose last item is last *)
PROCEDURE AddUse(VAR last: N.Uses; y: Node);
  VAR tmp: N.Uses;
BEGIN
  NEW(tmp); tmp.item := y;
  IF last = NIL THEN tmp.next := tmp
  ELSE tmp.next := last.next; last.next := tmp
  END;
  last := tmp
END AddUse;

(* InsertUses(x, y): symbol x uses symbol y. Counts the uses of a
   parameter. *)
PROCEDURE InsertUses*(x, y: Node);
  VAR xs, ys, e: N.Symbol;
BEGIN
  xs := Sym(x); ys := Sym(y);
  IF (xs.kind = N.local) & (ys.kind = N.local) & (ys.predefined = 0) THEN
    AddUse(xs.baseUses, y)
  END;
  IF N.IsPar(ys.kind) THEN
    e := Sym(ys.enclosing);
    IF e = xs THEN INC(ys.usesCount) ELSE INC(ys.usesCount, 2) END;
    IF ys.dirty OR (ys.usesCount > 1) THEN e.dirty := TRUE END
  ELSIF (ys.symBody = NIL) OR ys.dirty THEN xs.dirty := TRUE
  END
END InsertUses;

(* Add the unmarked symbols x uses, directly or not, to sym's uses *)
PROCEDURE GatherUses(x, sym: N.Symbol);
  VAR link: N.Uses; y: N.Symbol;
BEGIN
  IF x.baseUses # NIL THEN
    link := x.baseUses.next;
    REPEAT
      y := Sym(link.item);
      IF y.marker # sym THEN
        IF y # sym THEN
          y.marker := sym;
          AddUse(sym.uses, y);
          IF y.indefinite THEN sym.indefinite := TRUE END;
          IF y.usesExternTarget THEN sym.usesExternTarget := TRUE END;
          GatherUses(y, sym)
        ELSE sym.recursive := TRUE
        END
      END;
      link := link.next
    UNTIL link = x.baseUses.next
  END
END GatherUses;

PROCEDURE GatherAllUses(x: Node);
  VAR link, y: Node;
BEGIN
  link := L.Down(x);
  WHILE link # x DO
    y := L.Child(link);
    IF y.kind = N.local THEN GatherUses(Sym(y), Sym(y)) END;
    GatherAllUses(y);
    link := L.NextDown(link)
  END
END GatherAllUses;

(* FlattenUses: the transitive closure of the uses, into each symbol's
   uses list *)
PROCEDURE FlattenUses*;
BEGIN GatherAllUses(startSym)
END FlattenUses;

(* SearchUses(x, y): whether symbol x uses symbol y *)
PROCEDURE SearchUses*(x, y: Node): BOOLEAN;
  VAR p: N.Uses; xs: N.Symbol;
BEGIN
  IF x = y THEN RETURN TRUE END;
  xs := Sym(x);
  IF xs.uses # NIL THEN
    p := xs.uses.next;
    REPEAT
      IF p.item = y THEN RETURN TRUE END;
      p := p.next
    UNTIL p = xs.uses.next
  END;
  RETURN FALSE
END SearchUses;

(* FirstExternTarget and NextExternTarget: each symbol both used by
   sym and the target of an external galley, then NIL *)
PROCEDURE FirstExternTarget*(sym: Node; VAR cont: N.Uses): Node;
  VAR res: Node; s, it: N.Symbol;
BEGIN
  res := NIL; cont := NIL; s := Sym(sym);
  IF s.isExternTarget THEN res := sym
  ELSIF s.uses # NIL THEN
    cont := s.uses.next;
    REPEAT
      it := Sym(cont.item);
      IF it.isExternTarget THEN res := it
      ELSE cont := cont.next
      END
    UNTIL (res # NIL) OR (cont = s.uses.next)
  END;
  RETURN res
END FirstExternTarget;

PROCEDURE NextExternTarget*(sym: Node; VAR cont: N.Uses): Node;
  VAR res: Node; s, it: N.Symbol;
BEGIN
  res := NIL; s := Sym(sym);
  IF cont # NIL THEN
    cont := cont.next;
    WHILE (res = NIL) & (cont # s.uses.next) DO
      it := Sym(cont.item);
      IF it.isExternTarget THEN res := it ELSE cont := cont.next END
    END
  END;
  RETURN res
END NextExternTarget;

BEGIN
  Init
END LoutSymbols.
