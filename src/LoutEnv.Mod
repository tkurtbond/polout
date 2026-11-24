MODULE LoutEnv;
(* LoutEnv: environments. An environment is an ENV node holding a
   closure, the invocation whose parameters are in force, and the ENV
   of the closure's own surroundings (or, when it has one child, the
   environment attached to that closure as its last child).

   Translated to Oberon-2 for polout from Basser Lout 3.41's z09.c
   (SearchEnv, SetEnv, AttachEnv, GetEnv, DetachEnv, ClosureExpand,
   ParameterCheck), and z47.c's cache of environments written to and
   read from databases (EnvInit, EnvWriteRetrieve, EnvWriteInsert,
   EnvReadRetrieve, EnvReadInsert; EnvDebug is for the C's debugging
   output only, and is left out):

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

IMPORT LoutDiag, LS := LoutStrings, N := LoutNodes, L := LoutList,
  T := LoutTokens, S := LoutSymbols, H := LoutHooks;

CONST
  broken = 105;  (* halt: as LoutList's *)
  noCross = "??";  (* STR_NOCROSS *)
  maxCache = 180;  (* MAX_CACHE *)
  buckets = 211;   (* TAB_SIZE *)

TYPE
  Node = N.Node;

  (* An entry of the cache: an ACAT whose only child is the
     environment, with a parent in a bucket of tab and one in cache,
     which lists the entries least recently used first. The C keeps
     the file and line in the entry's fpos, the offset in back(x,
     ROWM) and read in sized(x). *)
  Entry = POINTER TO EntryDesc;
  EntryDesc = RECORD (N.ObjectDesc)
    fnum: INTEGER;
    offset, lnum: LONGINT;
    read: BOOLEAN  (* read rather than written *)
  END;

VAR
  (* The C hashes a written environment by its address; here every
     entry of a file is in one bucket, which holds them in the order
     they were put there, as the C's buckets do, so a search finds the
     same entry. *)
  tab: ARRAY buckets OF Node;
  cache: Node;
  cacheCount: INTEGER;

(* SearchEnv(env, sym): the closure in env whose actual is sym, or NIL *)
PROCEDURE SearchEnv*(env, sym: Node): Node;
  VAR y, link, res: Node; done: BOOLEAN;
BEGIN
  res := NIL; done := FALSE;
  REPEAT
    ASSERT((env # NIL) & (env.kind = N.env), broken);
    IF L.Down(env) = env THEN done := TRUE
    ELSE
      y := L.Child(L.Down(env));
      ASSERT(y.kind = N.closure, broken);
      IF T.Actual(y) = sym THEN res := y; done := TRUE
      ELSE
        ASSERT(L.LastDown(y) # y, broken);
        IF L.LastDown(env) # L.Down(env) THEN link := L.LastDown(env)
        ELSE link := L.LastDown(y)
        END;
        env := L.Child(link)
      END
    END
  UNTIL done;
  RETURN res
END SearchEnv;

(* SetEnv(x, y): a new environment of closure x and, unless NIL, the
   environment y *)
PROCEDURE SetEnv*(x, y: Node): Node;
  VAR res: Node;
BEGIN
  ASSERT((x # NIL) & (x.kind = N.closure), broken);
  ASSERT((y = NIL) OR (y.kind = N.env), broken);
  res := L.New(N.env); L.Link(res, x);
  IF y # NIL THEN L.Link(res, y) END;
  RETURN res
END SetEnv;

(* AttachEnv(env, x): env, attached to closure x as its last child *)
PROCEDURE AttachEnv*(env, x: Node);
BEGIN
  ASSERT((env # NIL) & (env.kind = N.env), broken);
  ASSERT((x.kind = N.closure) OR (x.kind = N.envObj), broken);
  L.Link(x, env)
END AttachEnv;

(* GetEnv(x): the environment attached to closure x *)
PROCEDURE GetEnv*(x: Node): Node;
  VAR env: Node;
BEGIN
  ASSERT(x.kind = N.closure, broken);
  ASSERT(L.LastDown(x) # x, broken);
  env := L.Child(L.LastDown(x));
  ASSERT(env.kind = N.env, broken);
  RETURN env
END GetEnv;

(* DetachEnv(x): the environment attached to closure x, taken off *)
PROCEDURE DetachEnv*(x: Node): Node;
  VAR env: Node;
BEGIN
  ASSERT(x.kind = N.closure, broken);
  ASSERT(L.LastDown(x) # x, broken);
  env := L.Child(L.LastDown(x));
  L.DeleteLink(L.LastDown(x));
  ASSERT(env.kind = N.env, broken);
  RETURN env
END DetachEnv;

(* The symbol that is closure x's actual *)
PROCEDURE Actual(x: Node): N.Symbol;
  VAR a: Node;
BEGIN a := T.Actual(x); RETURN a(N.Symbol)
END Actual;

(* The symbol that encloses symbol a *)
PROCEDURE Enclosing(a: N.Symbol): N.Symbol;
  VAR e: Node;
BEGIN e := a.enclosing; RETURN e(N.Symbol)
END Enclosing;

PROCEDURE PosOf(x: Node; VAR p: LoutDiag.Pos);
BEGIN N.GetPos(x, p)
END PosOf;

(* ClosureExpand(x, env, crsWanted, crs, resEnv): the value of closure
   x, which replaces it, in environment env, with the environment of
   that value in resEnv. If crsWanted and x's symbol has a tag, a
   cross reference to x is added to crs, made if NIL. *)
PROCEDURE ClosureExpand*(x, env: Node; crsWanted: BOOLEAN;
                         VAR crs, resEnv: Node): Node;
  VAR link, y, res, prntEnv, par, prnt, tmp: Node; a: N.Symbol;
    e: N.Symbol; o: N.Object; p: LoutDiag.Pos; name: LS.String;
    done: BOOLEAN;
BEGIN
  ASSERT(x.kind = N.closure, broken);
  a := Actual(x);
  ASSERT(a.predefined = 0, broken);

  (* add a tag to x if it needs one and has none; add the cross
     reference to crs *)
  IF a.hasTag THEN H.CrossAddTag(x) END;
  IF crsWanted & a.hasTag THEN
    tmp := L.CopyObject(x, LoutDiag.none, TRUE); AttachEnv(env, tmp);
    y := H.CrossMake(a, tmp, N.crossTarg);
    tmp := L.New(N.crossTarg); o := tmp(N.Object); o.actual := y;
    L.Link(tmp, y);
    IF crs = NIL THEN crs := L.New(N.crList) END;
    L.Link(crs, tmp)
  END;

  (* x is a parameter *)
  res := NIL; resEnv := NIL;
  IF N.IsPar(a.kind) THEN
    prnt := SearchEnv(env, a.enclosing);
    IF prnt # NIL THEN
      prntEnv := GetEnv(prnt);
      link := L.Down(prnt); done := FALSE;
      WHILE ~done & (link # prnt) DO
        par := L.Child(link);
        IF (par.kind = N.par) & (T.Actual(par) = a) THEN
          ASSERT(L.Down(par) # par, broken);
          res := L.Child(L.Down(par));
          e := Enclosing(a);
          IF e.dirty OR a.isEnclose THEN
            res := L.CopyObject(res, LoutDiag.none, TRUE)
          ELSE
            (* the value is used only here: take it, leaving ?? *)
            L.DeleteLink(L.Down(par));
            PosOf(res, p); y := L.MakeWord(N.word, noCross, p);
            L.Link(par, y)
          END;
          L.ReplaceNode(res, x);
          IF (a.kind = N.rpar) & e.hasBody THEN
            resEnv := SetEnv(prnt, NIL); L.DisposeObject(x)
          ELSIF (a.kind = N.npar) & a.importsEncl THEN
            AttachEnv(env, x); resEnv := SetEnv(x, NIL)
          ELSE
            AttachEnv(env, x); resEnv := SetEnv(x, prntEnv)
          END;
          done := TRUE
        END;
        link := L.NextDown(link)
      END
    ELSIF a.symBody = NIL THEN
      (* it fails only if there is no default value *)
      PosOf(x, p);
      LoutDiag.Begin(9, 2, "no value for parameter %s of symbol %s:",
        LoutDiag.warn, p);
      name := S.SymName(a); LoutDiag.S(name^);
      name := S.SymName(a.enclosing); LoutDiag.S(name^); LoutDiag.End;
      LoutDiag.Error(9, 1, "symbol with import list misused",
        LoutDiag.fatal, p)
    END
  END;

  (* x is a symbol defined by the user, or a parameter with its
     default value *)
  IF res = NIL THEN
    PosOf(x, p);
    IF a.symBody = NIL THEN res := L.MakeWord(N.word, noCross, p)
    ELSE res := L.CopyObject(a.symBody, p, FALSE)
    END;
    L.ReplaceNode(res, x); AttachEnv(env, x);
    resEnv := SetEnv(x, NIL)
  END;

  ASSERT((resEnv # NIL) & (resEnv.kind = N.env), broken);
  RETURN res
END ClosureExpand;

(* ParameterCheck(x, env): if closure x, an actual parameter, has a
   value that is a word, a copy of that word; else NIL *)
PROCEDURE ParameterCheck*(x, env: Node): Node;
  VAR link, y, res, prntEnv, par, prnt, b: Node; a: N.Symbol;
    p: LoutDiag.Pos; done: BOOLEAN;
BEGIN
  ASSERT(x.kind = N.closure, broken);
  a := Actual(x); res := NIL;
  prnt := SearchEnv(env, a.enclosing);
  IF prnt # NIL THEN
    (* x is a parameter *)
    prntEnv := GetEnv(prnt);
    link := L.Down(prnt); done := FALSE;
    WHILE ~done & (link # prnt) DO
      par := L.Child(link);
      IF (par.kind = N.par) & (T.Actual(par) = a) THEN
        ASSERT(L.Down(par) # par, broken);
        y := L.Child(L.Down(par));
        IF N.IsWord(y.kind) THEN res := L.CopyObject(y, LoutDiag.none, TRUE) END;
        done := TRUE
      END;
      link := L.NextDown(link)
    END;
    IF ~done THEN
      (* x is a default parameter *)
      y := a.symBody;
      IF y = NIL THEN (* res is NIL *)
      ELSIF N.IsWord(y.kind) THEN PosOf(y, p); res := L.CopyObject(y, p, FALSE)
      ELSIF y.kind = N.closure THEN
        b := T.Actual(y);
        IF N.IsPar(b.kind) THEN res := ParameterCheck(y, prntEnv) END
      END
    END
  END;
  RETURN res
END ParameterCheck;

(* The cache of environments *)

PROCEDURE Bucket(fnum: INTEGER): INTEGER;
BEGIN RETURN fnum MOD buckets
END Bucket;

(* The entry of file fnum for env if it was written, or for offset
   if read, moved to be the most recently used; or NIL *)
PROCEDURE Find(fnum: INTEGER; env: Node; offset: LONGINT; read: BOOLEAN): Entry;
  VAR link, y: Node; e, res: Entry; b: INTEGER;
BEGIN
  res := NIL; b := Bucket(fnum);
  IF tab[b] # NIL THEN
    link := L.Down(tab[b]);
    WHILE (res = NIL) & (link # tab[b]) DO
      y := L.Child(link); e := y(Entry);
      IF (e.fnum = fnum) & (e.read = read)
          & (read & (e.offset = offset) OR ~read & (L.Child(L.Down(e)) = env))
      THEN
        L.MoveLink(L.LastUp(e), cache, N.parent); res := e
      END;
      link := L.NextDown(link)
    END
  END;
  RETURN res
END Find;

(* Insert an entry for env, first dropping the least recently used if
   the cache is full *)
PROCEDURE Insert(env: Node; fnum: INTEGER; offset, lnum: LONGINT;
                 read: BOOLEAN);
  VAR loser: Node; e: Entry; b: INTEGER;
BEGIN
  IF cacheCount >= maxCache THEN
    loser := L.Child(L.Down(cache));
    L.DeleteLink(L.Up(loser));
    L.DisposeChild(L.Up(loser));
    DEC(cacheCount)
  END;
  b := Bucket(fnum);
  IF tab[b] = NIL THEN tab[b] := L.New(N.acat) END;
  NEW(e); e.kind := N.acat;
  e.pred[N.child] := e; e.succ[N.child] := e;
  e.pred[N.parent] := e; e.succ[N.parent] := e;
  e.fnum := fnum; e.offset := offset; e.lnum := lnum; e.read := read;
  L.Link(tab[b], e); L.Link(cache, e); L.Link(e, env);
  INC(cacheCount)
END Insert;

(* EnvWriteRetrieve(env, fnum, offset, lnum): TRUE if env has been
   written to file fnum and is still in the cache, with the offset
   and line where it was written *)
PROCEDURE EnvWriteRetrieve*(env: Node; fnum: INTEGER;
                            VAR offset, lnum: LONGINT): BOOLEAN;
  VAR e: Entry;
BEGIN
  e := Find(fnum, env, 0, FALSE);
  IF e # NIL THEN offset := e.offset; lnum := e.lnum END;
  RETURN e # NIL
END EnvWriteRetrieve;

(* EnvWriteInsert: env has been written to file fnum at offset and
   line lnum *)
PROCEDURE EnvWriteInsert*(env: Node; fnum: INTEGER; offset, lnum: LONGINT);
BEGIN Insert(env, fnum, offset, lnum, FALSE)
END EnvWriteInsert;

(* EnvReadRetrieve(fnum, offset, env): TRUE if the environment at
   offset in file fnum has been read and is still in the cache *)
PROCEDURE EnvReadRetrieve*(fnum: INTEGER; offset: LONGINT;
                           VAR env: Node): BOOLEAN;
  VAR e: Entry;
BEGIN
  e := Find(fnum, NIL, offset, TRUE);
  IF e # NIL THEN env := L.Child(L.Down(e)) END;
  RETURN e # NIL
END EnvReadRetrieve;

(* EnvReadInsert: env has been read from offset in file fnum *)
PROCEDURE EnvReadInsert*(fnum: INTEGER; offset: LONGINT; env: Node);
BEGIN Insert(env, fnum, offset, 0, TRUE)
END EnvReadInsert;

(* Init: an empty cache, for a run (EnvInit) *)
PROCEDURE Init*;
  VAR i: INTEGER;
BEGIN
  cache := L.New(N.acat); cacheCount := 0;
  FOR i := 0 TO buckets - 1 DO tab[i] := NIL END
END Init;

BEGIN
  Init
END LoutEnv.
