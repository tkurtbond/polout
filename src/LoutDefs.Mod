MODULE LoutDefs;
(* LoutDefs: reading definitions (def, macro, named parameters, import,
   extend and export clauses, langdef) and the @Database,
   @PrependGraphic and @IncludeGraphicRepeated clauses, into the
   symbol table. Bodies are read by the parser, through LoutHooks.parse,
   since the parser calls this module.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z05.c
   (ReadLangDef, ReadPrependDef, ReadIncGRepeatedDef, ReadDatabaseDef,
   ReadTokenList, ReadMacro, ReadDefinitions). Two bugs in the C are
   fixed here:

   - an import or extend list before a macro whose name is missing
     was stored in the imports of the macro that was not made (a NIL
     pointer); it is disposed of instead.
   - the precedence clause's number could overflow; it stops growing
     once it is above the largest precedence, which it then gets, as
     any number above that does.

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
  Tidy := LoutTidy, Lex := LoutLex, C := LoutCommand, H := LoutHooks;

TYPE
  Node = N.Node;

PROCEDURE Pos(x: Node; VAR p: LoutDiag.Pos);
  VAR i: N.Item;
BEGIN i := x(N.Item); p := i.pos
END Pos;

PROCEDURE Text(x: Node): LS.String;
  VAR w: N.Word;
BEGIN w := x(N.Word); RETURN w.text
END Text;

PROCEDURE Sym(x: Node): N.Symbol;
BEGIN RETURN x(N.Symbol)
END Sym;

PROCEDURE SetActual(x, a: Node);
  VAR o: N.Object;
BEGIN o := x(N.Object); o.actual := a
END SetActual;

(* t is the unquoted word str *)
PROCEDURE IsString(t: Node; str: ARRAY OF CHAR): BOOLEAN;
  VAR s: LS.String;
BEGIN
  IF t.kind # N.word THEN RETURN FALSE END;
  s := Text(t); RETURN LS.Equal(s^, str)
END IsString;

(* t is a word beginning with @, as an unknown symbol does *)
PROCEDURE IsSymWord(t: Node): BOOLEAN;
  VAR s: LS.String;
BEGIN
  IF t.kind # N.word THEN RETURN FALSE END;
  s := Text(t); RETURN s[0] = "@"
END IsSymWord;

PROCEDURE Parse(VAR t: Node; encl: Node): Node;
BEGIN RETURN H.parse(t, encl, FALSE, FALSE)
END Parse;

(* A message with one string argument *)
PROCEDURE Msg1(num: INTEGER; fmt: ARRAY OF CHAR; kind: INTEGER;
               t: Node; a: ARRAY OF CHAR);
  VAR p: LoutDiag.Pos;
BEGIN
  Pos(t, p);
  LoutDiag.Begin(5, num, fmt, kind, p); LoutDiag.S(a); LoutDiag.End
END Msg1;

PROCEDURE Msg2(num: INTEGER; fmt: ARRAY OF CHAR; kind: INTEGER;
               t: Node; a, b: ARRAY OF CHAR);
  VAR p: LoutDiag.Pos;
BEGIN
  Pos(t, p);
  LoutDiag.Begin(5, num, fmt, kind, p);
  LoutDiag.S(a); LoutDiag.S(b); LoutDiag.End
END Msg2;

PROCEDURE Msg0(num: INTEGER; fmt: ARRAY OF CHAR; kind: INTEGER; t: Node);
  VAR p: LoutDiag.Pos;
BEGIN Pos(t, p); LoutDiag.Error(5, num, fmt, kind, p)
END Msg0;

(* ReadLangDef(encl): langdef <name> ... <name> { <object> }, handed to
   the language module *)
PROCEDURE ReadLangDef(encl: Node);
  VAR t, names, inside: Node;
BEGIN
  names := L.New(N.acat);
  t := Lex.GetToken();
  WHILE N.IsWord(t.kind) DO L.Link(names, t); t := Lex.GetToken() END;
  IF t.kind # N.lbr THEN
    Msg1(4, "expected opening %s of langdef here", LoutDiag.warn, t, K.lbr);
    L.Dispose(t)
  ELSE
    inside := Parse(t, encl);
    inside := Tidy.ReplaceWithTidy(inside, Tidy.acatTidy);
    H.LanguageDefine(names, inside)
  END
END ReadLangDef;

(* ReadPrependDef(typ, encl): @PrependGraphic { <file> } (or
   @SysPrependGraphic), recorded once however often it is given *)
PROCEDURE ReadPrependDef*(typ: INTEGER; encl: Node);
  VAR t, fname: Node; fnum, path: INTEGER; s: LS.String; p: LoutDiag.Pos;
BEGIN
  t := Lex.GetToken();
  IF t.kind # N.lbr THEN
    Msg1(5, "left brace expected here in %s declaration", LoutDiag.warn, t,
      K.prepend);
    L.Dispose(t)
  ELSE
    fname := Parse(t, encl);
    fname := Tidy.ReplaceWithTidy(fname, Tidy.acatTidy);
    IF ~N.IsWord(fname.kind) THEN
      Msg1(6, "name of %s file expected here", LoutDiag.warn, fname,
        K.prepend);
      L.DisposeObject(fname)
    ELSE
      s := Text(fname);
      fnum := F.FileNum(s^, "");
      IF (fnum = F.noFile) OR (F.FileType(fnum) # F.prependFile) THEN
        IF typ = N.prepend THEN path := F.includePath
        ELSE path := F.sysIncludePath
        END;
        Pos(fname, p);
        fnum := F.DefineFile(s^, "", p, F.prependFile, path)
      END
    END
  END
END ReadPrependDef;

(* ReadIncGRepeatedDef(typ, encl): @IncludeGraphicRepeated { <file> }
   (or @SysIncludeGraphicRepeated), handed to the back end *)
PROCEDURE ReadIncGRepeatedDef*(typ: INTEGER; encl: Node);
  VAR t, fname: Node; fi: N.Item;
BEGIN
  t := Lex.GetToken();
  IF t.kind # N.lbr THEN
    Msg1(5, "left brace expected here in %s declaration", LoutDiag.warn, t,
      K.incgRepeated);
    L.Dispose(t)
  ELSE
    fname := Parse(t, encl);
    fname := Tidy.ReplaceWithTidy(fname, Tidy.acatTidy);
    IF ~N.IsWord(fname.kind) THEN
      Msg1(6, "name of %s file expected here", LoutDiag.warn, fname,
        K.incgRepeated);
      L.DisposeObject(fname)
    ELSE
      fi := fname(N.Item);
      IF typ = N.incgRepeated THEN fi.incgType := N.incgraphic
      ELSE fi.incgType := N.sincgraphic
      END;
      H.IncGRepeated(fname)
    END
  END
END ReadIncGRepeatedDef;

(* ReadDatabaseDef(typ, encl): @Database <sym> ... <sym> { <file> } (or
   @SysDatabase), loaded *)
PROCEDURE ReadDatabaseDef*(typ: INTEGER; encl: Node);
  VAR symbs, t, fname, db: Node; s: LS.String; path: INTEGER;
BEGIN
  symbs := L.New(N.acat);
  t := Lex.GetToken();
  WHILE (t.kind = N.closure) OR IsSymWord(t) DO
    IF t.kind = N.closure THEN L.Link(symbs, t)
    ELSE
      s := Text(t);
      Msg1(7, "unknown or misspelt symbol %s", LoutDiag.warn, t, s^);
      L.Dispose(t)
    END;
    t := Lex.GetToken()
  END;
  IF t.kind # N.lbr THEN
    Msg2(8, "symbol name or %s expected here (%s declaration)",
      LoutDiag.warn, t, K.lbr, K.database);
    L.Dispose(t);
    RETURN
  END;
  IF L.Down(symbs) = symbs THEN
    Msg1(9, "symbol names missing in %s declaration", LoutDiag.warn, t,
      K.database)
  END;
  fname := Parse(t, encl);
  fname := Tidy.ReplaceWithTidy(fname, Tidy.acatTidy);
  IF ~N.IsWord(fname.kind) THEN
    Msg1(10, "name of %s file expected here", LoutDiag.warn, fname,
      K.database);
    L.DisposeObject(fname);
    RETURN
  END;
  s := Text(fname);
  IF LS.EndsWith(s^, F.dataSuffix) THEN
    Msg2(47, "%s suffix should be omitted in %s clause", LoutDiag.warn,
      fname, F.dataSuffix, K.database);
    L.DisposeObject(fname);
    RETURN
  END;
  IF L.Down(symbs) # symbs THEN
    IF typ = N.database THEN path := F.databasePath
    ELSE path := F.sysDatabasePath
    END;
    db := H.DbLoad(fname, path, TRUE, symbs, C.inMemoryDbIndexes)
  END
END ReadDatabaseDef;

(* ReadTokenList(token, res): the tokens after token, a { or @Begin,
   through the matching } or @End sym, appended to res's body *)
PROCEDURE ReadTokenList(token: Node; res: N.Symbol);
  VAR t, xsym, newPar, imps, link, y: Node; scopeCount, i: INTEGER;
    s, name, name2: LS.String; xs, np: N.Symbol; p: LoutDiag.Pos;

  PROCEDURE NextToken;
  BEGIN
    t := Lex.GetToken();
    res.symBody := L.Append(res.symBody, t, N.parent)
  END NextToken;

  (* t is a CLOSURE token of a named parameter of xsym *)
  PROCEDURE IsNpar(): BOOLEAN;
    VAR a: Node; s: N.Symbol;
  BEGIN
    IF t.kind # N.closure THEN RETURN FALSE END;
    a := T.Actual(t); s := Sym(a);
    RETURN (s.enclosing = xsym) & (a.kind = N.npar)
  END IsNpar;

BEGIN
  NextToken;
  LOOP
    CASE t.kind OF
    | N.word:
        IF IsSymWord(t) THEN
          s := Text(t);
          Msg1(11, "symbol %s unknown or misspelt", LoutDiag.warn, t, s^)
        END;
        NextToken
    | N.qword, N.acat .. N.vcat, N.cross, N.forceCross, N.linkDestNull,
      N.nullClos, N.pageLabel, N.beginHeader .. N.backend,
      N.xchar .. N.minus, N.tagged .. N.linkUrl, N.bookmark, N.notRevealed:
        NextToken
    | N.luse, N.lvis, N.env, N.use, N.database, N.sysDatabase, N.prepend,
      N.sysPrepend, N.incgRepeated, N.sincgRepeated, N.open:
        name := S.SymName(T.Actual(t));
        Msg1(12, "symbol %s not allowed in macro", LoutDiag.warn, t, name^);
        NextToken
    | N.lbr:
        ReadTokenList(t, res);
        NextToken
    | N.unexpectedEof:
        Msg0(13, "unexpected end of input", LoutDiag.fatal, t)
    | N.begin:
        name := S.SymName(T.Actual(t));
        Msg1(14, "%s not expected here", LoutDiag.warn, t, name^);
        NextToken
    | N.rbr:
        IF token.kind # N.lbr THEN
          Msg1(15, "unmatched %s in macro", LoutDiag.warn, t, K.rbr)
        END;
        RETURN
    | N.end:
        IF token.kind # N.begin THEN
          Msg1(16, "unmatched %s in macro", LoutDiag.warn, t, K.end)
        ELSE
          NextToken;
          IF t.kind # N.closure THEN
            IF IsSymWord(t) THEN
              s := Text(t);
              Msg1(17, "symbol %s unknown or misspelt", LoutDiag.warn, t, s^)
            ELSE
              Msg1(18, "symbol name expected after %s", LoutDiag.warn, t,
                K.end)
            END
          ELSIF T.Actual(token) # T.Actual(t) THEN
            name := S.SymName(T.Actual(token)); name2 := S.SymName(T.Actual(t));
            Pos(t, p);
            LoutDiag.Begin(5, 19, "%s %s does not match %s %s", LoutDiag.warn, p);
            LoutDiag.S(name^); LoutDiag.S(K.begin);
            LoutDiag.S(name2^); LoutDiag.S(K.end);
            LoutDiag.End
          END
        END;
        RETURN
    | N.closure:
        xsym := T.Actual(t); xs := Sym(xsym);
        S.PushScope(xsym, TRUE, FALSE);
        NextToken;
        S.PopScope;
        IF N.IsCross(t.kind) THEN NextToken
        ELSE
          (* the named parameters *)
          LOOP
            IF ~IsNpar() THEN EXIT END;
            newPar := t;
            NextToken;
            IF t.kind # N.lbr THEN
              IF t.kind = N.rbr THEN
                IF token.kind # N.lbr THEN
                  Msg1(20, "unmatched %s in macro", LoutDiag.warn, t, K.rbr)
                END;
                RETURN
              END;
              name := S.SymName(T.Actual(newPar));
              Msg2(21, "%s must follow named parameter %s", LoutDiag.warn,
                newPar, K.lbr, name^);
              EXIT
            END;

            (* the named parameter's imports go into the scope *)
            scopeCount := 0;
            np := Sym(T.Actual(newPar)); imps := np.imports;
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
            ReadTokenList(t, res);
            S.PopScope;

            FOR i := 1 TO scopeCount DO S.PopScope END;

            (* the next token, perhaps another named parameter *)
            S.PushScope(xsym, TRUE, FALSE);
            NextToken;
            S.PopScope
          END;

          (* the body parameter, if any *)
          IF xs.hasBody THEN
            IF (t.kind = N.lbr) OR (t.kind = N.begin) THEN
              S.PushScope(xsym, FALSE, TRUE);
              S.PushScope(S.ChildSym(xsym, N.rpar), FALSE, FALSE);
              IF t.kind = N.begin THEN SetActual(t, xsym) END;
              ReadTokenList(t, res);
              S.PopScope;
              S.PopScope;
              NextToken
            ELSIF (t.kind # N.rbr) & (t.kind # N.end) THEN
              name := S.SymName(xsym);
              Msg2(22, "right parameter of %s must begin with %s",
                LoutDiag.warn, t, name^, K.lbr)
            END
          END
        END
    ELSE
      name := N.Image(t.kind);
      Msg1(23, "ReadTokenList: %s", LoutDiag.intern, t, name^)
    END
  END
END ReadTokenList;

(* ReadMacro(token, currEncl, encl): token is the word macro; the
   macro's name, its other names and its body, through the closing
   brace, are read and the macro is put into the symbol table, which is
   returned with token NIL. On an error the token reached is left in
   token and NIL is returned. The scope for reading the body is open on
   entry and on exit. *)
PROCEDURE ReadMacro(VAR token: Node; currEncl, encl: Node): N.Symbol;
  VAR t: Node; res: N.Symbol; s: LS.String; p: LoutDiag.Pos;
BEGIN
  (* the name, into the symbol table *)
  S.SuppressScope;
  L.Dispose(token); t := Lex.GetToken();
  IF ~N.IsWord(t.kind) THEN
    Msg1(24, "%s ignored (name is missing)", LoutDiag.warn, t, K.macro);
    S.UnSuppressScope;
    token := t;
    RETURN NIL
  END;
  s := Text(t); Pos(t, p);
  res := S.InsertSym(s^, N.macro, p, 0, FALSE, TRUE, 0, currEncl, NIL);
  IF currEncl # encl THEN res.visible := TRUE END;
  S.UnSuppressScope;

  (* its other names *)
  L.Dispose(t); t := Lex.GetToken();
  WHILE N.IsWord(t.kind) DO
    s := Text(t); Pos(t, p);
    S.InsertAlternativeName(s^, res, p);
    L.Dispose(t); t := Lex.GetToken()
  END;

  (* the opening brace *)
  IF t.kind # N.lbr THEN
    Msg2(25, "%s ignored (opening %s is missing)", LoutDiag.warn, t,
      K.macro, K.lbr);
    token := t;
    RETURN NIL
  END;

  (* the body *)
  ReadTokenList(t, res);
  L.Dispose(t);

  (* the closing brace is not part of it *)
  t := res.symBody.pred[N.parent];
  res.symBody := L.Delete(t, N.parent);
  L.Dispose(t);
  res.recursive := FALSE;
  token := NIL;
  RETURN res
END ReadMacro;

(* ReadDefinitions(token, encl, resType): a sequence of local
   definitions (resType is LOCAL) or of named parameters (NPAR), the
   first being token, into the symbol table. A scope for reading their
   bodies is open; the definition they belong to is encl. The token
   after them is left in token. *)
PROCEDURE ReadDefinitions*(VAR token: Node; encl: Node; resType: INTEGER);
  VAR t, resTarget, exportList, importList, link, y, z: Node;
    currEncl: Node; res, zs, es, ys: N.Symbol;
    compulsoryPar, hasImportEncl: BOOLEAN;
    prec: INTEGER; s, name: LS.String; c: CHAR; p: LoutDiag.Pos;

  PROCEDURE Next;
  BEGIN L.Dispose(t); t := Lex.GetToken()
  END Next;

  (* a word not in the list of keywords that end alternative names *)
  PROCEDURE IsAltName(): BOOLEAN;
  BEGIN
    RETURN N.IsWord(t.kind) & ~IsString(t, K.named) &
      ~IsString(t, K.import) & ~IsString(t, K.force) &
      ~IsString(t, K.into) & ~IsString(t, K.horiz) &
      ~IsString(t, K.precedence) & ~IsString(t, K.assoc) &
      ~IsString(t, K.left) & ~IsString(t, K.right) &
      ~IsString(t, K.body) & ~IsString(t, K.lbr) &
      ~IsString(t, K.begin)
  END IsAltName;

BEGIN
  t := token;
  LOOP
    IF ~((resType = N.local) OR IsString(t, K.named) OR
         IsString(t, K.import)) THEN EXIT
    END;
    currEncl := encl;

    IF IsString(t, K.langdef) THEN
      ReadLangDef(encl);
      t := Lex.GetToken()
    ELSIF (t.kind = N.prepend) OR (t.kind = N.sysPrepend) THEN
      ReadPrependDef(t.kind, encl);
      Next
    ELSIF (t.kind = N.incgRepeated) OR (t.kind = N.sincgRepeated) THEN
      ReadIncGRepeatedDef(t.kind, encl);
      Next
    ELSIF (t.kind = N.database) OR (t.kind = N.sysDatabase) THEN
      ReadDatabaseDef(t.kind, encl);
      Next
    ELSE
      IF ~IsString(t, K.def) & ~IsString(t, K.macro) &
         ~IsString(t, K.named) & ~IsString(t, K.import) &
         ~IsString(t, K.extend) & ~IsString(t, K.export) THEN EXIT
      END;

      (* the import or extend list, with the scope changed to suit *)
      S.BodyParNotAllowed;
      importList := L.New(N.acat);
      hasImportEncl := FALSE;
      IF IsString(t, K.import) THEN
        Next;
        WHILE (t.kind = N.closure) OR
              (t.kind = N.word) & ~IsString(t, K.export) &
              ~IsString(t, K.def) & ~IsString(t, K.macro) &
              ~IsString(t, K.named) DO
          IF t.kind = N.closure THEN
            y := T.Actual(t);
            IF y.kind = N.local THEN
              S.PushScope(y, FALSE, TRUE);
              IF y = encl THEN hasImportEncl := TRUE END;
              L.Link(importList, t)
            ELSE
              Msg0(26, "import name expected here", LoutDiag.warn, t);
              L.Dispose(t)
            END
          ELSE
            s := Text(t);
            Msg1(27, "import %s not in scope", LoutDiag.warn, t, s^);
            L.Dispose(t)
          END;
          t := Lex.GetToken()
        END
      ELSIF IsString(t, K.extend) THEN
        Next;
        WHILE (t.kind = N.closure) OR
              (t.kind = N.word) & ~IsString(t, K.export) &
              ~IsString(t, K.def) & ~IsString(t, K.macro) DO
          IF t.kind = N.closure THEN
            y := T.Actual(t);
            ys := Sym(y);
            IF ys.imports # NIL THEN
              name := S.SymName(y);
              Msg2(48, "%s has %s clause, so cannot be extended",
                LoutDiag.warn, t, name^, K.import)
            ELSIF y.kind = N.local THEN
              S.PushScope(y, FALSE, FALSE);
              currEncl := y;
              L.Link(importList, t)
            ELSE
              Msg1(28, "%s symbol name expected here", LoutDiag.warn, t,
                K.extend);
              L.Dispose(t)
            END
          ELSE
            s := Text(t);
            Msg1(29, "extend symbol %s not in scope", LoutDiag.warn, t, s^);
            L.Dispose(t)
          END;
          t := Lex.GetToken()
        END
      END;

      (* the export list, kept for setting the visible flags below *)
      exportList := L.New(N.acat);
      IF IsString(t, K.export) THEN
        L.Dispose(t);
        S.SuppressScope;
        t := Lex.GetToken();
        WHILE N.IsWord(t.kind) & ~IsString(t, K.def) &
              ~IsString(t, K.import) & ~IsString(t, K.macro) &
              ~IsString(t, K.extend) DO
          L.Link(exportList, t);
          t := Lex.GetToken()
        END;
        S.UnSuppressScope
      END;

      IF (resType = N.local) & ~IsString(t, K.def) &
         ~IsString(t, K.macro) THEN
        Msg2(30, "keyword %s or %s expected here", LoutDiag.warn, t,
          K.def, K.macro);
        EXIT
      END;
      IF (resType = N.npar) & ~IsString(t, K.named) THEN
        Msg1(31, "keyword %s expected here", LoutDiag.warn, t, K.named);
        EXIT
      END;

      IF IsString(t, K.macro) THEN
        IF L.Down(exportList) # exportList THEN
          Msg0(32, "ignoring export list of macro", LoutDiag.warn, t)
        END;
        res := ReadMacro(t, currEncl, encl)
      ELSE
        S.SuppressScope; Next;

        (* compulsory *)
        IF (resType = N.npar) & IsString(t, K.compulsory) THEN
          compulsoryPar := TRUE;
          Next
        ELSE compulsoryPar := FALSE
        END;

        (* the symbol's name, into the symbol table *)
        IF ~N.IsWord(t.kind) THEN
          Msg0(33, "symbol name expected here", LoutDiag.warn, t);
          S.UnSuppressScope;
          token := t;
          RETURN
        END;
        s := Text(t); Pos(t, p);
        res := S.InsertSym(s^, resType, p, N.defaultPrec, FALSE, FALSE, 0,
          currEncl, NIL);
        IF currEncl # encl THEN res.visible := TRUE END;
        IF hasImportEncl THEN res.importsEncl := TRUE END;
        IF compulsoryPar THEN
          es := Sym(encl); INC(es.hasCompulsory);
          res.isCompulsory := TRUE
        END;
        Next;

        (* its other names *)
        WHILE IsAltName() DO
          s := Text(t); Pos(t, p);
          S.InsertAlternativeName(s^, res, p);
          Next
        END;

        (* force *)
        IF IsString(t, K.force) THEN
          res.forceTarget := TRUE;
          Next;
          IF ~IsString(t, K.into) & ~IsString(t, K.horiz) THEN
            Msg1(34, "%s expected here", LoutDiag.warn, t, K.into)
          END
        END;

        (* horizontally *)
        IF IsString(t, K.horiz) THEN
          res.horizGalley := N.colm;
          Next
        END;

        (* into *)
        resTarget := NIL;
        IF IsString(t, K.into) THEN
          S.UnSuppressScope;
          Next;
          IF t.kind # N.lbr THEN
            Msg1(36, "%s expected here", LoutDiag.warn, t, K.lbr);
            S.UnSuppressScope;
            token := t;
            RETURN
          END;
          resTarget := Parse(t, currEncl);
          S.SuppressScope;
          IF t = NIL THEN t := Lex.GetToken() END
        END;

        (* precedence; the number stops growing once it is too high,
           where the C's would overflow *)
        IF IsString(t, K.precedence) THEN
          prec := 0;
          S.UnSuppressScope;
          Next;
          LOOP
            IF t.kind # N.word THEN EXIT END;
            s := Text(t); c := s[0];
            IF (c < "0") OR (c > "9") THEN EXIT END;
            IF prec <= N.maxPrec THEN prec := prec*10 + (ORD(c) - ORD("0")) END;
            Next
          END;
          S.SuppressScope;
          IF prec < N.minPrec THEN
            Pos(t, p);
            LoutDiag.Begin(5, 37, "precedence is too low (%d substituted)",
              LoutDiag.warn, p);
            LoutDiag.I(N.minPrec); LoutDiag.End;
            prec := N.minPrec
          ELSIF prec > N.maxPrec THEN
            Pos(t, p);
            LoutDiag.Begin(5, 38, "precedence is too high (%d substituted)",
              LoutDiag.warn, p);
            LoutDiag.I(N.maxPrec); LoutDiag.End;
            prec := N.maxPrec
          END;
          res.precedence := prec
        END;

        (* associativity *)
        IF IsString(t, K.assoc) THEN
          S.UnSuppressScope;
          Next;
          IF IsString(t, K.left) THEN res.rightAssoc := FALSE
          ELSIF ~IsString(t, K.right) THEN
            Msg1(39, "associativity altered to %s", LoutDiag.warn, t, K.right)
          END;
          S.SuppressScope;
          Next
        END;

        (* the left parameter *)
        IF IsString(t, K.left) THEN
          Next;
          IF t.kind # N.word THEN
            Msg1(40, "cannot find %s parameter name", LoutDiag.warn, t,
              K.left);
            S.UnSuppressScope;
            token := t;
            RETURN
          END;
          s := Text(t); Pos(t, p);
          zs := S.InsertSym(s^, N.lpar, p, N.defaultPrec, FALSE, FALSE, 0,
            res, NIL);
          Next
        END;

        (* the named parameters *)
        S.UnSuppressScope;
        ReadDefinitions(t, res, N.npar);

        (* the right or body parameter *)
        IF IsString(t, K.right) OR IsString(t, K.body) THEN
          res.hasBody := IsString(t, K.body);
          S.SuppressScope;
          Next;
          IF t.kind # N.word THEN
            Msg1(41, "cannot find %s parameter name", LoutDiag.warn, t,
              K.right);
            S.UnSuppressScope;
            token := t;
            RETURN
          END;
          s := Text(t); Pos(t, p);
          zs := S.InsertSym(s^, N.rpar, p, N.defaultPrec, FALSE, FALSE, 0,
            res, NIL);
          S.UnSuppressScope;
          Next
        END;

        (* the local definitions and the body *)
        IF resTarget # NIL THEN
          Pos(resTarget, p);
          zs := S.InsertSym(K.target, N.local, p, N.defaultPrec, FALSE, FALSE,
            0, res, resTarget)
        END;
        IF IsString(t, K.lbr) THEN
          Pos(t, p);
          z := T.NewToken(N.lbr, p, 0, 0, N.lbrPrec, S.startSym);
          L.Dispose(t);
          t := z
        ELSIF IsString(t, K.begin) THEN
          Pos(t, p);
          z := T.NewToken(N.begin, p, 0, 0, N.beginPrec, S.startSym);
          L.Dispose(t);
          t := z
        ELSIF (t.kind # N.lbr) & (t.kind # N.begin) THEN
          name := S.SymName(res);
          Msg1(42, "opening left brace or @Begin of %s expected",
            LoutDiag.fatal, t, name^)
        END;
        IF t.kind = N.begin THEN SetActual(t, res) END;
        S.PushScope(res, FALSE, FALSE);
        S.BodyParAllowed;
        res.symBody := H.parse(t, res, TRUE, FALSE);

        (* the exported symbols are visible *)
        link := L.Down(exportList);
        WHILE link # exportList DO
          y := L.Child(link);
          s := Text(y);
          zs := S.SearchSym(s^, 0, LS.Length(s^));
          name := S.SymName(res);
          IF (zs = NIL) OR (zs.enclosing # res) THEN
            Msg2(43, "exported symbol %s is not defined in %s",
              LoutDiag.warn, y, s^, name^)
          ELSIF res.hasBody & (zs.kind = N.rpar) THEN
            Msg1(44, "body parameter %s may not be exported", LoutDiag.warn,
              y, s^)
          ELSIF zs.visible THEN
            Msg1(45, "symbol %s exported twice", LoutDiag.warn, y, s^)
          ELSE zs.visible := TRUE
          END;
          link := L.NextDown(link)
        END;
        L.DisposeObject(exportList);

        S.PopScope
      END;

      (* the import scopes are popped, and the imports kept in the
         symbol table; when a macro's name was missing there is no
         symbol to keep them in, and the C wrote through a null
         pointer *)
      link := L.Down(importList);
      WHILE link # importList DO
        S.PopScope;
        link := L.NextDown(link)
      END;
      IF (L.Down(importList) = importList) OR (currEncl # encl) OR
         (res = NIL) THEN
        L.DisposeObject(importList)
      ELSE
        res.imports := importList
      END;

      S.BodyParAllowed;
      IF t = NIL THEN t := Lex.GetToken() END
    END
  END;
  token := t
END ReadDefinitions;

END LoutDefs.
