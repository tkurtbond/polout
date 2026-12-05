MODULE LoutParser;
(* LoutParser: the parser. It reads tokens from LoutLex and builds
   objects by operator precedence, with a stack of objects and a stack
   of tokens; definitions are read by LoutDefs. Missing catenation
   operators (white space, or none) are inserted as TSPACE and TJUXTA
   tokens, which become GAP_OBJs when reduced.

   The C's Shift, ShiftObj and InsertSpace are macros that may return
   from Parse; here they are procedures nested in Parse, and Shift
   says by its result that Parse must return, having set token.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z06.c
   (OptimizeCase, check_yield, HuntCommandOptions, the stacks, Reduce,
   SetScope, InitParser, ParseEnvClosure, Parse; DebugStacks is the
   C's debugging only). Two bugs in the C are fixed here:

   - check_yield compared the whole choice with "else" where it meant
     the word being looked at, so a choice "else" among other words
     in a @Yield's left parameter was never taken as such.
   - is_cat_op(x) was written with "(x) <= TJUXTA" for "(x) == TJUXTA",
     which is true of nearly every kind; it is used only to look past
     catenation operators to the brace below a galley to be transferred.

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
  L := LoutList, F := LoutFiles, S := LoutSymbols, T := LoutTokens,
  Lex := LoutLex, C := LoutCommand, E := LoutEnv, H := LoutHooks,
  D := LoutDefs;

CONST
  broken = 105;  (* halt: as LoutList's *)
  maxStack = 250;
  (* what was shifted last *)
  prevOp = 0;    (* an operator *)
  prevObj = 1;   (* an object not ending in a right brace *)
  prevRbr = 2;   (* an object ending in a right brace *)
  leftAssoc = 0; rightAssoc = 1;

TYPE
  Node = N.Node;

VAR
  choice: LS.String;   (* OptimizeCase's back end name being looked for *)
  elseToo: BOOLEAN;    (* whether "else" is a choice too *)
  crossName: N.Word;  (* the name of the cross reference database *)
  objStack, tokStack: ARRAY maxStack OF Node;
  otop, ttop: INTEGER;
  unknownCount: INTEGER;

PROCEDURE Pos(x: Node; VAR p: LoutDiag.Pos);
  VAR i: N.Item;
BEGIN i := x(N.Item); p := i.pos
END Pos;

PROCEDURE Prec(x: Node): INTEGER;
  VAR i: N.Item;
BEGIN i := x(N.Item); RETURN i.precedence
END Prec;

PROCEDURE SetActual(x, a: Node);
  VAR o: N.Object;
BEGIN o := x(N.Object); o.actual := a
END SetActual;

PROCEDURE Sym(x: Node): N.Symbol;
BEGIN RETURN x(N.Symbol)
END Sym;

PROCEDURE Text(x: Node): LS.String;
  VAR w: N.Word;
BEGIN w := x(N.Word); RETURN w.text
END Text;

(* t is a word beginning with @, as an unknown symbol does *)
PROCEDURE IsSymWord(t: Node): BOOLEAN;
  VAR s: LS.String;
BEGIN s := Text(t); RETURN s[0] = "@"
END IsSymWord;

(* t is a CLOSURE token of a named parameter of xsym *)
PROCEDURE IsNparOf(t, xsym: Node): BOOLEAN;
  VAR a: Node; s: N.Symbol;
BEGIN
  IF t.kind # N.closure THEN RETURN FALSE END;
  a := T.Actual(t); s := Sym(a);
  RETURN (s.enclosing = xsym) & (a.kind = N.npar)
END IsNparOf;

(* y is a PAR of the parameter par *)
PROCEDURE IsParOf(y, par: Node): BOOLEAN;
BEGIN RETURN (y.kind = N.par) & (T.Actual(y) = par)
END IsParOf;

(* y is a PAR of a parameter of the kind *)
PROCEDURE IsParKind(y: Node; kind: INTEGER): BOOLEAN;
  VAR a: Node;
BEGIN
  IF y.kind # N.par THEN RETURN FALSE END;
  a := T.Actual(y); RETURN a.kind = kind
END IsParKind;

(* the uses count of the right parameter of xsym *)
PROCEDURE RparUses(xsym: Node): INTEGER;
  VAR r: N.Symbol;
BEGIN r := S.ChildSym(xsym, N.rpar); RETURN r.usesCount
END RparUses;

PROCEDURE IsCatOp(k: INTEGER): BOOLEAN;
BEGIN
  RETURN (k >= N.acat) & (k <= N.vcat) OR (k = N.tspace) OR (k = N.tjuxta)
END IsCatOp;

(* The name of x's actual, for messages *)
PROCEDURE ActualName(x: Node): LS.String;
BEGIN RETURN S.SymName(T.Actual(x))
END ActualName;

(* OptimizeCase(x): x is "@BackEnd @Case ..."; if its choices are all
   literal words or "else", the choice for this back end, else x *)

PROCEDURE IsChoice(z: Node): BOOLEAN;
  VAR s: LS.String;
BEGIN
  s := Text(z);
  RETURN LS.Equal(s^, choice^) OR elseToo & LS.Equal(s^, "else")
END IsChoice;

PROCEDURE CheckYield(y: Node; VAR resYield: Node; VAR allLiterals: BOOLEAN);
  VAR s1, link, z: Node;
BEGIN
  s1 := L.Child(L.Down(y));
  IF N.IsWord(s1.kind) THEN
    IF IsChoice(s1) & (resYield = NIL) THEN resYield := y END
  ELSIF s1.kind = N.acat THEN
    link := L.Down(s1);
    WHILE link # s1 DO
      z := L.Child(link);
      IF z.kind = N.gapObj THEN link := L.NextDown(link)
      ELSIF N.IsWord(z.kind) THEN
        (* the C compared s1 with "else" here *)
        IF IsChoice(z) & (resYield = NIL) THEN resYield := y END;
        link := L.NextDown(link)
      ELSE
        allLiterals := FALSE; resYield := NIL; link := s1
      END
    END
  ELSE allLiterals := FALSE; resYield := NIL
  END
END CheckYield;

(* the yield of x chosen by choice and elseToo, or NIL if there is
   none or its choices are not all literal words *)
PROCEDURE ChosenYield(x: Node): Node;
  VAR link, s2, y, resYield: Node; allLiterals: BOOLEAN;
BEGIN
  s2 := L.Child(L.LastDown(x));
  allLiterals := TRUE; resYield := NIL;
  IF s2.kind = N.yield THEN CheckYield(s2, resYield, allLiterals)
  ELSIF s2.kind = N.acat THEN
    link := L.Down(s2);
    WHILE (link # s2) & allLiterals DO
      y := L.Child(link);
      IF y.kind = N.gapObj THEN (* skip *)
      ELSIF y.kind = N.yield THEN CheckYield(y, resYield, allLiterals)
      ELSE allLiterals := FALSE; resYield := NIL
      END;
      link := L.NextDown(link)
    END
  ELSE allLiterals := FALSE; resYield := NIL
  END;
  IF ~allLiterals THEN resYield := NIL END;
  RETURN resYield
END ChosenYield;

(* Under PDF a PostScript choice is preferred where there is one
   (decision 22): the packages' PostScript graphics are run by LoutPS,
   and so draw everything their PostScript does, where their PDF
   branches leave much out. *)
PROCEDURE OptimizeCase*(x: Node): Node;
  VAR resYield, res: Node;
BEGIN
  ASSERT(x.kind = N.case, broken);
  resYield := NIL;
  IF C.backEnd = C.pdf THEN
    choice := LS.New("PostScript"); elseToo := FALSE;
    resYield := ChosenYield(x)
  END;
  IF resYield = NIL THEN
    choice := C.BackEndName(); elseToo := TRUE;
    resYield := ChosenYield(x)
  END;
  IF resYield # NIL THEN
    res := L.Child(L.LastDown(resYield));
    L.DeleteLink(L.Up(res));
    L.DisposeObject(x)
  ELSE res := x
  END;
  RETURN res
END OptimizeCase;

(* HuntCommandOptions(x): the options given on the command line
   (--name{value}) that are named parameters of closure x, set in x,
   replacing any values x has *)
PROCEDURE HuntCommandOptions(x: Node);
  VAR colink, coname, coval, opt, y, link, sym: Node; found: BOOLEAN;
    name, coText: LS.String;
BEGIN
  sym := T.Actual(x); opt := NIL; y := NIL;
  IF C.options = NIL THEN RETURN END;
  colink := L.Down(C.options);
  WHILE colink # C.options DO
    coname := L.Child(colink); coText := Text(coname);
    coval := L.Child(L.NextDown(colink));
    found := FALSE;
    link := L.Down(sym);
    WHILE ~found & (link # sym) DO
      opt := L.Child(link);
      IF opt.kind = N.npar THEN
        name := S.SymName(opt);
        found := LS.Equal(name^, coText^)
      END;
      link := L.NextDown(link)
    END;
    IF found THEN
      found := FALSE;
      link := L.Down(x);
      WHILE ~found & (link # x) DO
        y := L.Child(link);
        found := (y.kind = N.par) & (T.Actual(y) = opt);
        link := L.NextDown(link)
      END;
      IF found THEN
        L.DisposeChild(L.Down(y));
        L.Link(y, coval)
      ELSE
        y := L.New(N.par); L.Link(x, y); SetActual(y, opt);
        L.Link(y, coval)
      END
    END;
    colink := L.NextDown(L.NextDown(colink))
  END
END HuntCommandOptions;

(* The stacks *)

PROCEDURE PushObj(x: Node);
  VAR p: LoutDiag.Pos;
BEGIN
  INC(otop);
  IF otop < maxStack THEN objStack[otop] := x
  ELSE
    Pos(objStack[otop - 1], p);
    LoutDiag.Error(6, 1, "expression is too deeply nested",
      LoutDiag.fatal, p)
  END
END PushObj;

PROCEDURE PushToken(t: Node);
  VAR p: LoutDiag.Pos;
BEGIN
  INC(ttop);
  IF ttop < maxStack THEN tokStack[ttop] := t
  ELSE
    Pos(tokStack[ttop - 1], p);
    LoutDiag.Error(6, 2, "expression is too deeply nested",
      LoutDiag.fatal, p)
  END
END PushToken;

PROCEDURE PopObj(): Node;
  VAR x: Node;
BEGIN x := objStack[otop]; objStack[otop] := NIL; DEC(otop); RETURN x
END PopObj;

PROCEDURE PopToken(): Node;
  VAR x: Node;
BEGIN x := tokStack[ttop]; tokStack[ttop] := NIL; DEC(ttop); RETURN x
END PopToken;

(* Reduce: one reduction of the stacks; what is now previous *)
PROCEDURE Reduce(): INTEGER;
  VAR p1, p2, p3, s1, s2, tmp, op, top: Node; objPrev: INTEGER;
    p, tp: LoutDiag.Pos; b: LS.Buffer; name, name2: LS.String;
    sym: N.Symbol; o: N.Object;
BEGIN
  op := PopToken();
  objPrev := prevObj;
  CASE op.kind OF
  | N.gstubInt, N.gstubExt:
      (* the null closure takes the stub's position, its galley's: the
         C's had none (upstream bug 57) *)
      H.TransferEnd(PopObj());
      p1 := L.New(N.nullClos); Pos(op, p); p1(N.Item).pos := p; PushObj(p1);
      L.Dispose(op)
  | N.gstubNone:
      p1 := L.New(N.nullClos); Pos(op, p); p1(N.Item).pos := p; PushObj(p1);
      L.Dispose(op)
  | N.nullClos, N.pageLabel, N.beginHeader .. N.background, N.yield,
    N.backend, N.xchar .. N.minus, N.tagged .. N.linkUrl, N.bookmark, N.open,
    N.rawVerbatim, N.verbatim:
      sym := Sym(T.Actual(op));
      IF sym.hasRpar THEN s2 := PopObj(); L.Link(op, s2) END;
      IF sym.hasLpar THEN s1 := PopObj(); L.Link(L.Down(op), s1) END;
      PushObj(op)
  | N.case:
      sym := Sym(T.Actual(op));
      IF sym.hasRpar THEN s2 := PopObj(); L.Link(op, s2) END;
      IF sym.hasLpar THEN
        s1 := PopObj(); L.Link(L.Down(op), s1);
        IF s1.kind = N.backend THEN op := OptimizeCase(op) END
      END;
      PushObj(op)
  | N.cross, N.forceCross:
      s2 := PopObj(); L.Link(op, s2);
      s1 := PopObj(); L.Link(L.Down(op), s1);
      IF s1.kind # N.closure THEN
        Pos(s1, p);
        LoutDiag.Begin(6, 3,
          "left parameter of %s is not a symbol (or not visible)",
          LoutDiag.warn, p);
        name := N.Image(op.kind); LoutDiag.S(name^); LoutDiag.End
      END;
      PushObj(op)
  | N.closure:
      sym := Sym(T.Actual(op));
      IF sym.hasRpar THEN
        o := L.NewObject(N.par); s2 := o;
        tmp := PopObj(); L.Link(s2, tmp);
        Pos(tmp, o.pos); o.actual := S.ChildSym(sym, N.rpar);
        L.Link(op, s2)
      END;
      IF sym.hasLpar THEN
        o := L.NewObject(N.par); s1 := o;
        tmp := PopObj(); L.Link(s1, tmp);
        Pos(tmp, o.pos); o.actual := S.ChildSym(sym, N.lpar);
        L.Link(L.Down(op), s1)
      END;
      PushObj(op)
  | N.lbr:
      Pos(op, p);
      LoutDiag.Begin(6, 4, "unmatched %s (inserted %s)", LoutDiag.warn, p);
      LoutDiag.S(K.lbr); LoutDiag.S(K.rbr); LoutDiag.End;
      L.Dispose(op);
      objPrev := prevRbr
  | N.begin:
      HALT(broken)  (* Reduce: unmatched @Begin *)
  | N.rbr:
      top := tokStack[ttop];
      IF top.kind = N.lbr THEN L.Dispose(PopToken())
      ELSIF top.kind = N.begin THEN
        Pos(op, p); Pos(top, tp);
        IF tp.file > 0 THEN
          F.FilePos(b, tp);
          LoutDiag.Begin(6, 5, "unmatched %s; inserted %s at%s (after %s)",
            LoutDiag.warn, p);
          LoutDiag.S(K.rbr); LoutDiag.S(K.lbr); LoutDiag.S(b.s^);
          LoutDiag.S(K.begin); LoutDiag.End
        ELSE
          LoutDiag.Begin(6, 6, "unmatched %s not enclosed in anything",
            LoutDiag.fatal, p);
          LoutDiag.S(K.rbr); LoutDiag.End
        END
      ELSE HALT(broken)  (* Reduce: unmatched } *)
      END;
      L.Dispose(op);
      objPrev := prevRbr
  | N.end:
      top := tokStack[ttop];
      IF top.kind # N.begin THEN HALT(broken)  (* Reduce: unmatched @End *)
      ELSE
        IF T.Actual(op) # T.Actual(top) THEN
          Pos(op, p); Pos(top, tp); F.FilePos(b, tp);
          IF T.Actual(op) = S.startSym THEN
            LoutDiag.Begin(6, 7,
              "%s %s appended at end of file to match %s at%s",
              LoutDiag.warn, p);
            name := ActualName(top);
            LoutDiag.S(K.end); LoutDiag.S(name^); LoutDiag.S(K.begin);
            LoutDiag.S(b.s^); LoutDiag.End
          ELSIF T.Actual(op) = NIL THEN
            LoutDiag.Begin(6, 8, "%s replaced by %s %s to match %s at%s",
              LoutDiag.warn, p);
            IF T.Actual(top) = NIL THEN name := LS.New("??")
            ELSE name := ActualName(top)
            END;
            LoutDiag.S(K.end); LoutDiag.S(K.end); LoutDiag.S(name^);
            LoutDiag.S(K.begin); LoutDiag.S(b.s^); LoutDiag.End
          ELSE
            LoutDiag.Begin(6, 9, "%s %s replaced by %s %s to match %s at%s",
              LoutDiag.warn, p);
            name := ActualName(op); name2 := ActualName(top);
            LoutDiag.S(K.end); LoutDiag.S(name^); LoutDiag.S(K.end);
            LoutDiag.S(name2^); LoutDiag.S(K.begin); LoutDiag.S(b.s^);
            LoutDiag.End
          END
        END;
        L.Dispose(PopToken())
      END;
      L.Dispose(op);
      objPrev := prevRbr
  | N.gapObj:
      p1 := PopObj(); L.Link(op, p1); PushObj(op);
      objPrev := prevOp
  | N.vcat, N.hcat, N.acat:
      p3 := PopObj(); p2 := PopObj(); p1 := PopObj();
      IF p1.kind = op.kind THEN L.Dispose(op)
      ELSE L.Link(op, p1); p1 := op
      END;
      L.Link(p1, p2); L.Link(p1, p3);
      PushObj(p1)
  | N.tspace, N.tjuxta:
      p2 := PopObj(); p1 := PopObj();
      IF p1.kind # N.acat THEN
        o := L.NewObject(N.acat); tmp := o;
        L.Link(tmp, p1); Pos(p1, o.pos);
        p1 := tmp
      END;
      op.kind := N.gapObj;  (* the same layout *)
      L.Link(p1, op); L.Link(p1, p2);
      PushObj(p1)
  ELSE HALT(broken)  (* Reduce: a kind it has no case for *)
  END;
  RETURN objPrev
END Reduce;

(* SetScope(env, count, visOnly): the scopes pushed for parsing an
   object whose environment is env, count increased by their number;
   if visOnly, only the visible symbols of env's top element *)
PROCEDURE SetScope*(env: Node; VAR count: INTEGER; visOnly: BOOLEAN);
  VAR link, y, yenv: Node; ys: N.Symbol;
BEGIN
  ASSERT((env # NIL) & (env.kind = N.env), broken);
  IF L.Down(env) # env THEN
    y := L.Child(L.Down(env));
    ASSERT(L.LastDown(y) # y, broken);
    IF L.LastDown(env) # L.Down(env) THEN link := L.LastDown(env)
    ELSE link := L.LastDown(y)
    END;
    yenv := L.Child(link);
    ASSERT(yenv.kind = N.env, broken);
    SetScope(yenv, count, FALSE);
    ys := Sym(T.Actual(y));
    (* a symbol of a @Use clause shows only its visible symbols *)
    S.PushScope(ys, FALSE, visOnly OR (ys.useInvocation # NIL));
    INC(count)
  END
END SetScope;

(* InitParser(crossDb): the parser holding only a GSTUB_EXT; crossDb
   is the name of the cross reference database *)
PROCEDURE InitParser*(crossDb: ARRAY OF CHAR);
BEGIN
  otop := -1; ttop := -1; unknownCount := 0;
  Lex.inDefinitions := TRUE;
  IF LS.Length(crossDb) >= N.maxWord THEN
    LoutDiag.Begin(6, 10, "cross reference database file name %s is too long",
      LoutDiag.fatal, LoutDiag.none);
    LoutDiag.S(crossDb); LoutDiag.End
  END;
  crossName := L.MakeWord(N.word, crossDb, LoutDiag.none);
  PushToken(T.NewToken(N.gstubExt, LoutDiag.none, 0, 0, N.defaultPrec,
    S.startSym))
END InitParser;

PROCEDURE ^ Parse*(VAR token: Node; encl: Node;
                   defsAllowed, transferAllowed: BOOLEAN): Node;

(* ParseEnvClosure(t, encl): a closure with its environment, from a
   cross reference database, through the closing @LClos *)
PROCEDURE ParseEnvClosure(t, encl: Node): Node;
  VAR env, res, y: Node; count, i: INTEGER; p: LoutDiag.Pos;
BEGIN
  ASSERT(t.kind = N.env, broken);
  env := t; t := Lex.GetToken();
  WHILE t.kind # N.clos DO
    CASE t.kind OF
    | N.lbr:
        count := 0;
        SetScope(env, count, FALSE);
        y := Parse(t, encl, FALSE, FALSE);
        IF y.kind # N.closure THEN
          Pos(y, p);
          LoutDiag.Error(6, 11, "syntax error in cross reference database",
            LoutDiag.fatal, p)
        END;
        FOR i := 1 TO count DO S.PopScope END;
        E.AttachEnv(env, y);
        env := E.SetEnv(y, NIL);
        t := Lex.GetToken()
    | N.env:
        y := ParseEnvClosure(t, encl);
        env := E.SetEnv(y, env);
        t := Lex.GetToken()
    ELSE
      Pos(t, p);
      LoutDiag.Error(6, 12, "error in cross reference database",
        LoutDiag.fatal, p)
    END
  END;
  L.Dispose(t);
  IF (L.Down(env) = env) OR (L.Down(env) # L.LastDown(env)) THEN
    Pos(env, p);
    LoutDiag.Error(6, 13, "error in cross reference database",
      LoutDiag.fatal, p)
  END;
  res := L.Child(L.Down(env));
  L.DeleteNode(env);
  ASSERT(res.kind = N.closure, broken);
  RETURN res
END ParseEnvClosure;

(* "%d %d" as sscanf reads it: the two numbers at the start of s *)
PROCEDURE TwoNumbers(s-: ARRAY OF CHAR; VAR a, b: LONGINT): BOOLEAN;
  VAR i: LONGINT;

  PROCEDURE Number(VAR n: LONGINT): BOOLEAN;
    VAR neg: BOOLEAN; digits: INTEGER;
  BEGIN
    WHILE (s[i] = " ") OR (s[i] = 9X) OR (s[i] = 0AX) OR (s[i] = 0DX)
       OR (s[i] = 0BX) OR (s[i] = 0CX) DO INC(i) END;
    neg := FALSE;
    IF (s[i] = "-") OR (s[i] = "+") THEN neg := s[i] = "-"; INC(i) END;
    n := 0; digits := 0;
    WHILE (s[i] >= "0") & (s[i] <= "9") DO
      IF n < 100000000000000 THEN n := n * 10 + (ORD(s[i]) - ORD("0")) END;
      INC(digits); INC(i)
    END;
    IF neg THEN n := -n END;
    RETURN digits > 0
  END Number;

BEGIN
  i := 0;
  RETURN Number(a) & Number(b)
END TwoNumbers;

(* Parse(token, encl, defsAllowed, transferAllowed): the object that
   begins with token, a { or @Begin, read through its closing } or
   @End sym; token is then NIL, or the token after it if that was read
   in looking ahead. encl is the enclosing definition, and the scope is
   set for it. defsAllowed: the object may begin with local definitions
   (and encl is then their enclosing definition). transferAllowed: the
   parser may hand components to the galley handler as they are read.
   At the end of the input LoutLex gives "@End \Input", so the end needs
   no case of its own. *)
PROCEDURE Parse*(VAR token: Node; encl: Node;
                 defsAllowed, transferAllowed: BOOLEAN): Node;
  VAR t, x, tmp, xsym, env, y, link, res, imps, xlink, newPar, retTok,
      crs, resEnv, z: Node;
    i, initialTtop, objPrev, scopeCount, compulsoryCount, assoc: INTEGER;
    offset, lnum: LONGINT;
    revealed: BOOLEAN;
    style: N.Style;
    p: LoutDiag.Pos; s, name: LS.String;
    sym, ps, tmps: N.Symbol; ti, xi: N.Item; g: N.GapObj;

  (* InsertSpace(t): any catenation operator missing before t *)
  PROCEDURE InsertSpace(t: Node);
    VAR typ, prec: INTEGER; ti: N.Item; g: N.GapObj;
  BEGIN
    IF objPrev # prevOp THEN
      ti := t(N.Item);
      IF ti.hspace + ti.vspace > 0 THEN typ := N.tspace; prec := N.acatPrec
      ELSIF (t.kind = N.lbr) OR (objPrev = prevRbr) THEN
        typ := N.tjuxta; prec := N.acatPrec
      ELSE typ := N.tjuxta; prec := N.juxtaPrec
      END;
      WHILE (objPrev # prevOp) & (Prec(tokStack[ttop]) >= prec) DO
        objPrev := Reduce()
      END;
      IF objPrev # prevOp THEN
        g := L.NewGapObj(); g.kind := typ;
        g.precedence := prec;
        g.vspace := ti.vspace; g.hspace := ti.hspace;
        N.SetGap(g.gap, TRUE, FALSE, TRUE, N.fixedUnit, N.edgeMode, 0);
        g.pos := ti.pos;
        PushToken(g)
      END
    END
  END InsertSpace;

  (* Shift(t, prec, rassoc, leftpar, rightpar): token t, with these
     attributes, shifted; TRUE if Parse must now return its object,
     with retTok for token *)
  PROCEDURE Shift(t: Node; prec, rassoc: INTEGER;
                  leftpar, rightpar: BOOLEAN): BOOLEAN;
    VAR p: LoutDiag.Pos;
  BEGIN
    IF leftpar THEN
      LOOP
        IF objPrev = prevOp THEN
          Pos(t, p);
          PushObj(L.MakeWord(N.word, "", p));
          objPrev := prevObj
        ELSIF Prec(tokStack[ttop]) >= prec + rassoc THEN
          objPrev := Reduce();
          IF ttop = initialTtop THEN retTok := t; RETURN TRUE END
        ELSE EXIT
        END
      END
    ELSE InsertSpace(t)
    END;
    PushToken(t);
    IF rightpar THEN objPrev := prevOp
    ELSE
      objPrev := Reduce();
      IF ttop = initialTtop THEN retTok := NIL; RETURN TRUE END
    END;
    RETURN FALSE
  END Shift;

  PROCEDURE ShiftObj(t: Node; newObjPrev: INTEGER);
  BEGIN
    InsertSpace(t);
    PushObj(t);
    objPrev := newObjPrev
  END ShiftObj;

  PROCEDURE IsDefWord(t: Node): BOOLEAN;
    VAR s: LS.String;
  BEGIN
    IF t.kind # N.word THEN RETURN FALSE END;
    s := Text(t);
    RETURN LS.Equal(s^, K.def) OR LS.Equal(s^, K.langdef)
      OR LS.Equal(s^, K.macro) OR LS.Equal(s^, K.import)
      OR LS.Equal(s^, K.extend) OR LS.Equal(s^, K.export)
  END IsDefWord;

BEGIN
  initialTtop := ttop;
  ASSERT((token.kind = N.lbr) OR (token.kind = N.begin), broken);
  objPrev := prevOp;
  IF Shift(token, Prec(token), 0, FALSE, TRUE) THEN
    token := retTok; RETURN PopObj()
  END;
  t := Lex.GetToken();
  IF defsAllowed THEN
    D.ReadDefinitions(t, encl, N.local);
    IF LoutDiag.Seen() THEN
      Pos(t, p);
      LoutDiag.Error(6, 14, "exiting now (error in definitions)",
        LoutDiag.fatal, p)
    END;
    IF encl = S.startSym THEN
      (* @Use, @Database and @Prepend clauses and definitions, making
         the environment *)
      env := L.New(N.env);
      LOOP
        IF IsDefWord(t) THEN
          D.ReadDefinitions(t, encl, N.local);
          IF LoutDiag.Seen() THEN
            Pos(t, p);
            LoutDiag.Error(6, 39, "exiting now (error in definitions)",
              LoutDiag.fatal, p)
          END
        ELSIF t.kind = N.use THEN
          L.Dispose(t); t := Lex.GetToken();
          IF t.kind # N.lbr THEN
            Pos(t, p);
            LoutDiag.Begin(6, 15, "%s expected after %s", LoutDiag.fatal, p);
            LoutDiag.S(K.lbr); LoutDiag.S(K.use); LoutDiag.End
          END;
          y := Parse(t, encl, FALSE, FALSE);
          IF N.IsCross(y.kind) THEN
            z := L.Child(L.Down(y));
            IF z.kind = N.closure THEN
              crs := NIL;
              y := H.CrossExpand(y, env, style, crs, resEnv);
              IF crs # NIL THEN
                Pos(y, p);
                LoutDiag.Begin(6, 16, "%s or %s tag not allowed here",
                  LoutDiag.fatal, p);
                LoutDiag.S(K.preceding); LoutDiag.S(K.following);
                LoutDiag.End
              END;
              HuntCommandOptions(y);
              E.AttachEnv(resEnv, y);
              env := E.SetEnv(y, env)
            ELSE
              Pos(y, p);
              LoutDiag.Begin(6, 17, "invalid parameter of %s",
                LoutDiag.fatal, p);
              LoutDiag.S(K.use); LoutDiag.End
            END
          ELSIF y.kind = N.closure THEN
            sym := Sym(T.Actual(y));
            IF sym.useInvocation # NIL THEN
              Pos(y, p);
              LoutDiag.Begin(6, 18, "symbol %s occurs in two %s clauses",
                LoutDiag.fatal, p);
              name := S.SymName(sym);
              LoutDiag.S(name^); LoutDiag.S(K.use); LoutDiag.End
            END;
            sym.useInvocation := y;
            HuntCommandOptions(y);
            E.AttachEnv(env, y);
            env := E.SetEnv(y, NIL)
          ELSE
            Pos(y, p);
            LoutDiag.Begin(6, 19, "invalid parameter of %s",
              LoutDiag.fatal, p);
            LoutDiag.S(K.use); LoutDiag.End
          END;
          S.PushScope(T.Actual(y), FALSE, TRUE);
          t := Lex.GetToken()
        ELSIF (t.kind = N.prepend) OR (t.kind = N.sysPrepend) THEN
          D.ReadPrependDef(t.kind, encl);
          L.Dispose(t); t := Lex.GetToken()
        ELSIF (t.kind = N.incgRepeated) OR (t.kind = N.sincgRepeated) THEN
          D.ReadIncGRepeatedDef(t.kind, encl);
          L.Dispose(t); t := Lex.GetToken()
        ELSIF (t.kind = N.database) OR (t.kind = N.sysDatabase) THEN
          D.ReadDatabaseDef(t.kind, encl);
          L.Dispose(t); t := Lex.GetToken()
        ELSE EXIT
        END
      END;

      (* from definitions to content *)
      Lex.inDefinitions := FALSE;
      IF C.allowCrossDb THEN
        H.newCrossDb := H.DbCreate(L.MakeWord(N.word, crossName.text^,
          LoutDiag.none));
        H.oldCrossDb := H.DbLoad(crossName, F.sourcePath, FALSE, NIL,
          C.inMemoryDbIndexes)
      ELSE H.oldCrossDb := NIL; H.newCrossDb := NIL
      END;
      S.FlattenUses;
      H.TransferInit(env)
    END
  END;

  LOOP
    CASE t.kind OF
    | N.word:
        s := Text(t); ti := t(N.Item);
        IF (s[0] = "@")
           & ((objPrev # prevObj) OR (ti.vspace + ti.hspace > 0)) THEN
          LoutDiag.Begin(6, 20, "symbol %s unknown or misspelt",
            LoutDiag.warn, ti.pos);
          LoutDiag.S(s^); LoutDiag.End;
          INC(unknownCount);
          IF unknownCount > 25 THEN
            LoutDiag.Begin(6, 21,
              "too many errors (%s lines missing or out of order?)",
              LoutDiag.fatal, ti.pos);
            LoutDiag.S(K.sysinclude); LoutDiag.End
          END
        END;
        ShiftObj(t, prevObj);
        t := Lex.GetToken()
    | N.qword:
        ShiftObj(t, prevObj);
        t := Lex.GetToken()
    | N.vcat, N.hcat, N.acat:
        (* clean up the left context *)
        IF Shift(t, Prec(t), leftAssoc, TRUE, TRUE) THEN
          token := retTok; RETURN PopObj()
        END;
        sym := Sym(T.Actual(t));
        (* hand the component to the galley handler, if it may be *)
        IF transferAllowed & (t.kind = N.vcat) & ~sym.hasJoin
           & (tokStack[ttop - 2].kind = N.gstubExt) THEN
          H.TransferComponent(PopObj());
          tmp := L.New(N.nullClos); Pos(t, p);
          xi := tmp(N.Item); xi.pos := p;
          PushObj(tmp)
        END;
        (* a GAP_OBJ token, for the operator's three parameters *)
        g := L.NewGapObj(); x := g;
        ti := t(N.Item);
        g.gap.mark := sym.hasMark; g.gap.join := sym.hasJoin;
        g.hspace := ti.hspace; g.vspace := ti.vspace;
        g.precedence := N.gapPrec; g.pos := ti.pos;
        IF Shift(x, N.gapPrec, leftAssoc, FALSE, TRUE) THEN
          token := retTok; RETURN PopObj()
        END;
        (* an operator followed by space has {} after it *)
        t := Lex.GetToken(); ti := t(N.Item);
        IF ti.hspace + ti.vspace > 0 THEN
          ShiftObj(L.MakeWord(N.word, "", g.pos), prevObj)
        END
    | N.cross, N.forceCross, N.nullClos, N.pageLabel,
      N.beginHeader .. N.background, N.case, N.yield, N.backend,
      N.xchar .. N.next, N.tagged .. N.linkUrl, N.bookmark:
        (* these are all right associative *)
        sym := Sym(T.Actual(t));
        IF Shift(t, Prec(t), rightAssoc, sym.hasLpar, sym.hasRpar) THEN
          token := retTok; RETURN PopObj()
        END;
        t := Lex.GetToken()
    | N.verbatim, N.rawVerbatim:
        x := t; sym := Sym(T.Actual(t));
        IF Shift(t, Prec(t), rightAssoc, sym.hasLpar, sym.hasRpar) THEN
          token := retTok; RETURN PopObj()
        END;
        (* a { or @Begin must follow; shift it *)
        t := Lex.GetToken();
        IF (t.kind # N.begin) & (t.kind # N.lbr) THEN
          Pos(x, p);
          LoutDiag.Begin(6, 40,
            "right parameter of %s or %s must be enclosed in braces",
            LoutDiag.fatal, p);
          LoutDiag.S(K.verbatim); LoutDiag.S(K.rawverbatim); LoutDiag.End
        END;
        IF x.kind = N.verbatim THEN SetActual(t, S.verbatimSym)
        ELSE SetActual(t, S.rawVerbatimSym)
        END;
        IF Shift(t, N.lbrPrec, 0, FALSE, TRUE) THEN
          token := retTok; RETURN PopObj()
        END;
        (* the right parameter, as it is *)
        Pos(t, p);
        y := Lex.ScanVerbatim(NIL, t.kind = N.begin, p,
          x.kind = N.rawVerbatim);
        ShiftObj(y, prevObj);
        (* on, to the matching } or @End @Verbatim *)
        t := Lex.GetToken()
    | N.plus, N.minus:
        (* these are left associative *)
        sym := Sym(T.Actual(t));
        IF Shift(t, Prec(t), leftAssoc, sym.hasLpar, sym.hasRpar) THEN
          token := retTok; RETURN PopObj()
        END;
        t := Lex.GetToken()
    | N.unexpectedEof:
        Pos(t, p);
        LoutDiag.Error(6, 22, "unexpected end of input", LoutDiag.fatal, p)
    | N.begin, N.lbr:
        IF (t.kind = N.begin) & (T.Actual(t) = NIL) THEN
          Pos(t, p);
          LoutDiag.Begin(6, 23, "%s replaced by %s", LoutDiag.warn, p);
          LoutDiag.S(K.begin); LoutDiag.S(K.lbr); LoutDiag.End;
          t.kind := N.lbr
        END;
        IF Shift(t, N.lbrPrec, 0, FALSE, TRUE) THEN
          token := retTok; RETURN PopObj()
        END;
        t := Lex.GetToken()
    | N.end:
        IF T.Actual(t) = NIL THEN
          (* the symbol after it is not yet read *)
          x := Lex.GetToken();
          IF x.kind = N.closure THEN
            SetActual(t, T.Actual(x)); L.Dispose(x); x := NIL
          ELSIF x.kind = N.verbatim THEN
            SetActual(t, S.verbatimSym); L.Dispose(x); x := NIL
          ELSIF x.kind = N.rawVerbatim THEN
            SetActual(t, S.rawVerbatimSym); L.Dispose(x); x := NIL
          ELSIF (x.kind = N.word) & IsSymWord(x) THEN
            Pos(x, p); s := Text(x);
            LoutDiag.Begin(6, 24, "unknown or misspelt symbol %s after %s deleted",
              LoutDiag.warn, p);
            LoutDiag.S(s^); LoutDiag.S(K.end); LoutDiag.End;
            SetActual(t, NIL); L.Dispose(x); x := NIL
          ELSE
            Pos(x, p);
            LoutDiag.Begin(6, 25, "symbol expected after %s",
              LoutDiag.warn, p);
            LoutDiag.S(K.end); LoutDiag.End;
            SetActual(t, NIL)
          END
        ELSE x := NIL
        END;
        IF Shift(t, Prec(t), 0, TRUE, FALSE) THEN
          token := retTok; RETURN PopObj()
        END;
        IF x # NIL THEN t := x ELSE t := Lex.GetToken() END
    | N.rbr:
        IF Shift(t, Prec(t), 0, TRUE, FALSE) THEN
          token := retTok; RETURN PopObj()
        END;
        t := Lex.GetToken()
    | N.use, N.notRevealed, N.prepend, N.sysPrepend, N.incgRepeated,
      N.sincgRepeated, N.database, N.sysDatabase:
        Pos(t, p);
        LoutDiag.Begin(6, 26, "%s symbol out of place", LoutDiag.intern, p);
        name := ActualName(t); LoutDiag.S(name^); LoutDiag.End
    | N.env:
        (* only in cross reference databases *)
        res := ParseEnvClosure(t, encl);
        ShiftObj(res, prevObj);
        t := Lex.GetToken()
    | N.enva:
        (* only in cross reference databases *)
        offset := Lex.NextTokenPos() - LS.Length(K.enva) - LS.Length(K.lbr) - 1;
        L.Dispose(t); t := Lex.GetToken();
        tmp := Parse(t, encl, FALSE, FALSE);
        env := E.SetEnv(tmp, NIL);
        ShiftObj(env, prevObj);
        t := Lex.GetToken(); Pos(t, p);
        E.EnvReadInsert(p.file, offset, env)
    | N.envb:
        (* only in cross reference databases *)
        offset := Lex.NextTokenPos() - LS.Length(K.envb) - LS.Length(K.lbr) - 1;
        L.Dispose(t); t := Lex.GetToken();
        env := Parse(t, encl, FALSE, FALSE);
        t := Lex.GetToken();
        res := Parse(t, encl, FALSE, FALSE);
        (* the C's "yukky patch": env may not be an ENV *)
        IF env.kind # N.env THEN env := NIL END;
        env := E.SetEnv(res, env);
        ShiftObj(env, prevObj);
        t := Lex.GetToken(); Pos(t, p);
        E.EnvReadInsert(p.file, offset, env)
    | N.envc:
        (* only in cross reference databases *)
        L.Dispose(t); t := Lex.GetToken();
        res := L.New(N.env);
        ShiftObj(res, prevObj)
    | N.envd:
        (* only in cross reference databases *)
        L.Dispose(t); t := Lex.GetToken(); Pos(t, p);
        IF t.kind = N.qword THEN s := Text(t) END;
        IF (t.kind # N.qword) OR ~TwoNumbers(s^, offset, lnum) THEN
          LoutDiag.Error(6, 37, "error in cross reference database",
            LoutDiag.fatal, p)
        END;
        IF ~E.EnvReadRetrieve(p.file, offset, env) THEN
          Lex.Push(p.file, offset, F.databaseFile, lnum, TRUE);
          L.Dispose(t); t := Lex.GetToken();
          env := Parse(t, encl, FALSE, FALSE);
          Lex.Pop
        ELSE L.Dispose(t)
        END;
        ShiftObj(env, prevObj);
        t := Lex.GetToken()
    | N.cenv:
        (* only in cross reference databases *)
        L.Dispose(t); t := Lex.GetToken();
        env := Parse(t, encl, FALSE, FALSE);
        scopeCount := 0;
        SetScope(env, scopeCount, FALSE);
        t := Lex.GetToken();
        res := Parse(t, encl, FALSE, FALSE);
        FOR i := 1 TO scopeCount DO S.PopScope END;
        E.AttachEnv(env, res);
        ShiftObj(res, prevObj);
        t := Lex.GetToken()
    | N.luse:
        (* only in cross reference databases: the invocation is copied
           from the @Use clause's, not read *)
        L.Dispose(t); t := Lex.GetToken();
        IF t.kind # N.closure THEN
          Pos(t, p);
          LoutDiag.Begin(6, 27, "symbol expected following %s",
            LoutDiag.fatal, p);
          LoutDiag.S(K.luse); LoutDiag.End
        END;
        sym := Sym(T.Actual(t));
        IF sym.useInvocation = NIL THEN
          Pos(t, p);
          LoutDiag.Begin(6, 28, "%s clause(s) changed from previous run",
            LoutDiag.fatal, p);
          LoutDiag.S(K.use); LoutDiag.End
        END;
        x := L.CopyObject(sym.useInvocation, LoutDiag.none, TRUE);
        link := L.LastDown(x);
        WHILE link # x DO
          y := L.Child(link);
          IF y.kind = N.env THEN L.DeleteLink(link); link := x
          ELSE link := L.PrevDown(link)
          END
        END;
        ShiftObj(x, prevObj);
        t := Lex.GetToken()
    | N.lvis, N.closure:
        IF t.kind = N.lvis THEN
          (* only in cross reference databases *)
          S.SuppressVisible;
          L.Dispose(t); t := Lex.GetToken();
          S.UnSuppressVisible;
          IF t.kind # N.closure THEN
            Pos(t, p);
            LoutDiag.Begin(6, 29, "symbol expected following %s",
              LoutDiag.fatal, p);
            LoutDiag.S(K.lvis); LoutDiag.End
          END
        END;
        x := t; xsym := T.Actual(x); sym := Sym(xsym);

        (* look ahead one token, which may be a named parameter or
           @NotRevealed *)
        S.PushScope(xsym, TRUE, FALSE);
        t := Lex.GetToken();
        IF t.kind = N.notRevealed THEN
          L.Dispose(t); t := Lex.GetToken();
          revealed := FALSE
        ELSE revealed := TRUE
        END;
        S.PopScope;

        IF N.IsCross(t.kind) THEN
          (* x begins a cross reference; it stays a CLOSURE *)
          ShiftObj(x, prevObj)
        ELSE
          (* clean up the left context of x *)
          IF sym.rightAssoc THEN assoc := rightAssoc ELSE assoc := leftAssoc END;
          IF Shift(x, Prec(x), assoc, sym.hasLpar,
                   sym.hasRpar) THEN
            token := retTok; RETURN PopObj()
          END;

          (* the uses relation *)
          IF (encl # S.startSym) & (encl # NIL) THEN
            ps := Sym(encl);
            IF sym.hasTarget THEN
              ps.usesGalley := TRUE;
              ps.dirty := ps.dirty OR sym.dirty
            ELSIF revealed THEN S.InsertUses(encl, xsym)
            END
          END;

          (* the named parameters *)
          compulsoryCount := 0;
          LOOP
            IF IsNparOf(t, xsym) THEN
              newPar := t;
              t := Lex.GetToken();
              IF t.kind # N.lbr THEN
                Pos(newPar, p);
                LoutDiag.Begin(6, 30, "%s must follow named parameter %s",
                  LoutDiag.warn, p);
                name := ActualName(newPar);
                LoutDiag.S(K.lbr); LoutDiag.S(name^); LoutDiag.End;
                L.Dispose(newPar);
                EXIT
              END
            ELSIF (t.kind = N.lbr) & (Prec(t) # N.lbrPrec) THEN
              (* the compressed form, from a database *)
              ti := t(N.Item);
              newPar := T.NewToken(N.closure, ti.pos, ti.vspace, ti.hspace,
                N.noPrec, S.ChildSymWithCode(x, CHR(ti.precedence)));
              ti.precedence := N.lbrPrec
            ELSE EXIT
            END;

            (* the named parameter's imports go into the scope *)
            scopeCount := 0;
            ps := Sym(T.Actual(newPar)); imps := ps.imports;
            IF imps # NIL THEN
              link := L.Down(imps);
              WHILE link # imps DO
                y := L.Child(link);
                S.PushScope(T.Actual(y), FALSE, TRUE);
                INC(scopeCount);
                link := L.NextDown(link)
              END
            END;

            (* its body *)
            S.PushScope(T.Actual(newPar), FALSE, FALSE);
            tmp := Parse(t, encl, FALSE, FALSE);
            S.PopScope;
            newPar.kind := N.par;
            L.Link(newPar, tmp);

            FOR i := 1 TO scopeCount DO S.PopScope END;

            (* a named parameter may be given once *)
            link := L.Down(x);
            WHILE link # x DO
              y := L.Child(link);
              ASSERT(y.kind = N.par, broken);
              IF T.Actual(newPar) = T.Actual(y) THEN
                Pos(newPar, p);
                LoutDiag.Begin(6, 31, "named parameter %s of %s appears twice",
                  LoutDiag.warn, p);
                name := ActualName(newPar); LoutDiag.S(name^);
                name := ActualName(x); LoutDiag.S(name^); LoutDiag.End;
                L.DisposeObject(newPar);
                newPar := NIL;
                link := x
              ELSE link := L.NextDown(link)
              END
            END;
            IF newPar # NIL THEN
              ps := Sym(T.Actual(newPar));
              IF ps.isCompulsory THEN
                INC(compulsoryCount)
              END;
              L.Link(x, newPar)
            END;

            (* the next token, perhaps another named parameter *)
            S.PushScope(xsym, TRUE, FALSE);  (* named parameters only *)
            IF t = NIL THEN t := Lex.GetToken() END;
            S.PopScope
          END;

          (* the compulsory named parameters missing *)
          IF compulsoryCount < sym.hasCompulsory THEN
            xlink := L.Down(xsym);
            WHILE xlink # xsym DO
              tmp := L.Child(xlink);
              tmps := Sym(tmp);
              IF (tmp.kind = N.npar) & tmps.isCompulsory THEN
                link := L.Down(x);
                WHILE (link # x) & ~IsParOf(L.Child(link), tmp) DO
                  link := L.NextDown(link)
                END;
                IF link = x THEN
                  Pos(x, p);
                  LoutDiag.Begin(6, 38, "compulsory option %s missing from %s",
                    LoutDiag.warn, p);
                  name := S.SymName(tmp); LoutDiag.S(name^);
                  name := S.SymName(xsym); LoutDiag.S(name^); LoutDiag.End
                END
              END;
              xlink := L.NextDown(xlink)
            END
          END;

          (* a @Begin after it records the symbol's name *)
          IF t.kind = N.begin THEN
            IF ~sym.hasRpar THEN
              Pos(x, p);
              LoutDiag.Begin(6, 32,
                "%s out of place here (%s has no right parameter)",
                LoutDiag.warn, p);
              name := S.SymName(xsym);
              LoutDiag.S(K.begin); LoutDiag.S(name^); LoutDiag.End
            ELSE SetActual(t, xsym)
            END
          END;

          (* x is handed to the galley handler, if it can be *)
          IF transferAllowed & sym.hasTarget & ~sym.hasKey
             & (sym.filter = NIL)
             & (~sym.hasRpar OR (RparUses(xsym) <= 1)) THEN
            IF sym.hasRpar THEN i := ttop - 1 ELSE i := ttop END;
            WHILE IsCatOp(tokStack[i].kind) DO DEC(i) END;
            IF ((tokStack[i].kind = N.lbr) OR (tokStack[i].kind = N.begin))
               & (tokStack[i - 1].kind = N.gstubExt) THEN
              (* x is likely to be transferable *)
              IF sym.hasRpar THEN
                tmp := L.New(N.closure); SetActual(tmp, S.inputSym);
                Pos(t, p); xi := tmp(N.Item); xi.pos := p;
                ShiftObj(tmp, prevObj);
                objPrev := Reduce()
              END;
              x := PopObj();
              x := H.TransferBegin(x);
              IF x.kind = N.closure THEN
                (* it failed: undo the reductions *)
                IF sym.hasRpar THEN
                  tmp := L.Child(L.LastDown(x));
                  ASSERT(IsParKind(tmp, N.rpar), broken);
                  L.DisposeChild(L.LastDown(x));
                  IF sym.hasLpar THEN
                    tmp := L.Child(L.Down(x));
                    ASSERT(IsParKind(tmp, N.lpar), broken);
                    tmp := L.Child(L.Down(tmp));
                    PushObj(tmp);
                    L.DeleteLink(L.Up(tmp));
                    L.DisposeChild(L.Down(x))
                  END;
                  PushToken(x); objPrev := prevOp
                ELSE
                  PushObj(x); objPrev := prevObj
                END
              ELSE
                (* it succeeded *)
                objPrev := prevOp;
                IF Shift(x, N.noPrec, 0, FALSE, sym.hasRpar) THEN
                  token := retTok; RETURN PopObj()
                END
              END
            END
          END;

          IF sym.filter # NIL THEN
            IF (t.kind = N.begin) OR (t.kind = N.lbr) THEN
              (* the filter object, with the parameter copied into a
                 file *)
              Pos(t, p);
              tmp := H.FilterCreate(t.kind = N.begin, xsym, p);
              IF Shift(t, Prec(t), 0, FALSE, TRUE) THEN
                token := retTok; RETURN PopObj()
              END;
              ShiftObj(tmp, prevObj);
              t := Lex.GetToken()
            ELSE
              Pos(x, p);
              LoutDiag.Begin(6, 33,
                "right parameter of %s must be enclosed in braces",
                LoutDiag.fatal, p);
              name := S.SymName(xsym); LoutDiag.S(name^); LoutDiag.End
            END
          ELSIF sym.hasBody THEN
            IF (t.kind = N.begin) OR (t.kind = N.lbr) THEN
              S.PushScope(xsym, FALSE, TRUE);
              S.PushScope(S.ChildSym(xsym, N.rpar), FALSE, FALSE);
              PushObj(Parse(t, encl, FALSE, TRUE));
              objPrev := Reduce();
              S.PopScope;
              S.PopScope;
              IF t = NIL THEN t := Lex.GetToken() END
            ELSE
              Pos(t, p);
              LoutDiag.Begin(6, 34,
                "body parameter of %s must be enclosed in braces",
                LoutDiag.warn, p);
              name := S.SymName(xsym); LoutDiag.S(name^); LoutDiag.End
            END
          END
        END
    | N.open:
        x := t; xsym := NIL;
        IF Shift(t, Prec(t), rightAssoc, TRUE, TRUE) THEN
          token := retTok; RETURN PopObj()
        END;
        y := objStack[otop];
        IF y.kind = N.closure THEN xsym := T.Actual(y)
        ELSIF N.IsCross(y.kind) & (L.Down(y) # y) THEN
          tmp := L.Child(L.Down(y));
          IF tmp.kind = N.closure THEN xsym := T.Actual(tmp) END
        END;
        t := Lex.GetToken();
        IF xsym = NIL THEN
          Pos(x, p);
          LoutDiag.Begin(6, 35, "invalid left parameter of %s",
            LoutDiag.warn, p);
          LoutDiag.S(K.open); LoutDiag.End
        ELSIF (t.kind # N.begin) & (t.kind # N.lbr) THEN
          Pos(t, p);
          LoutDiag.Begin(6, 36, "right parameter of %s must be enclosed in braces",
            LoutDiag.warn, p);
          LoutDiag.S(K.open); LoutDiag.End
        ELSE
          S.PushScope(xsym, FALSE, TRUE);
          tmp := Parse(t, encl, FALSE, FALSE);
          ShiftObj(tmp, prevRbr);
          S.PopScope;
          IF t = NIL THEN t := Lex.GetToken() END;
          objPrev := Reduce()
        END
    ELSE HALT(broken)  (* Parse: a kind it has no case for *)
    END
  END
END Parse;

BEGIN
  H.parse := Parse
END LoutParser.
