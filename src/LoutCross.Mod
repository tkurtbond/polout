MODULE LoutCross;
(* LoutCross: cross references. A cross reference sym&&tag is replaced
   by the invocation of sym whose @Tag is tag, read from a database;
   one whose tag is preceding, following or foll_or_prec is tracked
   through the run, its value read from the previous run's cross
   reference database (lout.li). Galleys sent to a target given by a
   cross reference are written to the database as they are met, and
   CrossClose makes the new database readable for the next run.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z10.c
   (all of it but CrossInit and RootCross, which are in LoutDb, since
   databases need them).

   The C keeps the generated tags' counters in a hash table keyed by
   the symbol's address and the file's number; only the counters'
   values show, so here the table is keyed by the symbol's position
   and the file's number, and its chains compare the symbol itself.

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
  L := LoutList, F := LoutFiles, S := LoutSymbols, E := LoutEnv,
  M := LoutManifest, Tidy := LoutTidy, Db := LoutDb, OIO := LoutObjectIO,
  P := LoutParser, Predef := LoutPredef, Time := LoutTime, H := LoutHooks,
  C := LoutCommand, Text := LoutText;

CONST
  broken = 105;
  maxBuff = 512;       (* MAX_BUFF, for the limits of 10.2, 10.3, 10.7 *)
  noTarget = 0; seenTarget = 1; writtenTarget = 2;
  tableSize = 211;
  notWord = 1; emptyWord = 2;  (* CrossExpand's bad tags *)
  none = "none"; zero = "0"; badKey = "badkey";

TYPE
  Node = N.Node;

  (* a counter of generated tags for one symbol in one file *)
  Counter = POINTER TO CounterDesc;
  CounterDesc = RECORD
    sym: Node;
    fnum: INTEGER;
    value: INTEGER;
    next: Counter
  END;

VAR
  counters: ARRAY tableSize OF Counter;
  kb: LS.Buffer;  (* Key's: a tag as a database key *)

(* Tag word w as a key of the databases, in kb: under -8 its UTF-8,
   whatever font it was set in (LoutText) *)
PROCEDURE Key(w: Node);
BEGIN Text.Utf8(w(N.Word), kb)
END Key;

(* CrossInitModule: no counters yet *)
PROCEDURE Init*;
  VAR i: INTEGER;
BEGIN
  FOR i := 0 TO tableSize - 1 DO counters[i] := NIL END
END Init;

(* crtab_getnext: the next counter for (sym, fnum), from 1 *)
PROCEDURE GetNext(sym: Node; fnum: INTEGER): INTEGER;
  VAR c: Counter; h: LONGINT;
BEGIN
  h := (sym(N.Item).pos.line * 31 + sym(N.Item).pos.col * 7 + fnum)
    MOD tableSize;
  c := counters[h];
  WHILE (c # NIL) & ~((c.sym = sym) & (c.fnum = fnum)) DO c := c.next END;
  IF c = NIL THEN
    NEW(c); c.sym := sym; c.fnum := fnum; c.value := 0;
    c.next := counters[h]; counters[h] := c
  END;
  INC(c.value);
  RETURN c.value
END GetNext;

PROCEDURE CrossOf(sym: Node): N.CrossRef;
  VAR s: N.Symbol;
BEGIN
  s := sym(N.Symbol);
  IF s.crossSym = NIL THEN Db.CrossInit(sym) END;
  RETURN s.crossSym(N.CrossRef)
END CrossOf;

PROCEDURE Actual(x: Node): Node;
BEGIN RETURN x(N.Object).actual
END Actual;

PROCEDURE IsEmptyWord(x: Node): BOOLEAN;
BEGIN RETURN N.IsWord(x.kind) & (x(N.Word).text^ = "")
END IsEmptyWord;

PROCEDURE IsPar(link: Node): BOOLEAN;
  VAR y: Node;
BEGIN y := L.Child(link); RETURN y.kind = N.par
END IsPar;

PROCEDURE SymName(sym: Node);
  VAR s: LS.String;
BEGIN s := S.SymName(sym); D.S(s^)
END SymName;

(* CrossMake: a cross reference sym&&val of type ctype, with no position *)
PROCEDURE CrossMake*(sym, val: Node; ctype: INTEGER): Node;
  VAR res, v1: Node;
BEGIN
  res := L.New(N.cross);
  res(N.Item).crossType := ctype; res(N.Item).threaded := FALSE;
  v1 := L.New(N.closure); v1(N.Object).actual := sym;
  L.Link(res, v1); L.Link(res, val);
  RETURN res
END CrossMake;

(* GallTargEval: a cross reference for a galley's target, tagged with its
   file and a count of the targets in that file *)
PROCEDURE GallTargEval*(sym: Node; pos: D.Pos): Node;
  VAR cs: N.CrossRef; str: LS.String; b: LS.Buffer; w: N.Word;
BEGIN
  cs := CrossOf(sym);
  IF pos.file # cs.gallTfile THEN
    cs.gallTfile := pos.file; cs.gallSeq := 0
  END;
  str := F.FileName(cs.gallTfile);
  INC(cs.gallSeq);
  IF LS.Length(str^) + 6 >= maxBuff THEN
    D.Begin(10, 2, "automatically generated tag %s&%d is too long",
      D.fatal, pos);
    D.S(str^); D.I(cs.gallSeq); D.End
  END;
  LS.Clear(b); LS.Append(b, str^); LS.Char(b, "&"); LS.Int(b, cs.gallSeq);
  w := L.MakeWord(N.word, b.s^, pos);
  RETURN CrossMake(sym, w, N.gallTarg)
END GallTargEval;

(* CrossGenTag: a tag for closure x, made so that later runs are likely
   to make the same one: its symbol's position, its file, and a count *)
PROCEDURE GenTag(x: Node): Node;
  VAR sym: Node; fnum, seq: INTEGER; name: LS.String; b: LS.Buffer;
    sp: D.Pos;
BEGIN
  sym := Actual(x);
  IF sym(N.Symbol).crossSym = NIL THEN Db.CrossInit(sym) END;
  fnum := x(N.Item).pos.file;
  name := F.FileName(fnum);
  seq := GetNext(sym, fnum);
  IF LS.Length(name^) + 20 >= maxBuff THEN
    D.Begin(10, 3, "automatically generated tag is too long (contains %s)",
      D.fatal, x(N.Item).pos);
    D.S(name^); D.End
  END;
  sp := sym(N.Item).pos;
  LS.Clear(b);
  LS.Int(b, sp.file); LS.Char(b, "."); LS.Int(b, sp.line); LS.Char(b, ".");
  LS.Append(b, name^); LS.Char(b, "."); LS.Int(b, seq);
  RETURN L.MakeWord(N.qword, b.s^, x(N.Item).pos)
END GenTag;

(* CrossAddTag: a generated @Tag for closure x, if it has none, or if
   its @Tag is an empty word *)
PROCEDURE CrossAddTag*(x: Node);
  VAR link, par, ppar, y, sym: Node; found: BOOLEAN;
BEGIN
  link := L.Down(x); found := FALSE;
  WHILE ~found & (link # x) DO
    par := L.Child(link);
    IF (par.kind = N.par) & par(N.Object).actual(N.Symbol).isTag THEN
      found := TRUE;
      y := L.Child(L.Down(par));
      IF IsEmptyWord(y) THEN L.DisposeChild(link); link := x END
    ELSE link := L.NextDown(link)
    END
  END;
  IF link = x THEN
    sym := Actual(x);
    ppar := NIL; link := L.Down(sym);
    WHILE (ppar = NIL) & (link # sym) DO
      y := L.Child(link);
      IF N.IsPar(y.kind) & y(N.Symbol).isTag THEN ppar := y END;
      link := L.NextDown(link)
    END;
    IF ppar # NIL THEN  (* it always is *)
      par := L.New(N.par); par(N.Object).actual := ppar;
      L.Link(par, GenTag(x));
      (* the parameters' order: left, named, right *)
      CASE ppar.kind OF
      | N.lpar: link := L.Down(x)
      | N.npar:
        link := L.Down(x);
        IF link # x THEN
          y := L.Child(link);
          IF (y.kind = N.par) & (y(N.Object).actual.kind = N.lpar) THEN
            link := L.NextDown(link)
          END
        END
      | N.rpar:
        link := L.Down(x);
        WHILE (link # x) & IsPar(link) DO link := L.NextDown(link) END
      END;
      L.Link(link, par)
    END
  END
END CrossAddTag;

(* CrossExpand: the value of cross reference x, which replaces it, with
   its environment in resEnv; one whose tag is not literal is tracked
   by an object added to crs *)
PROCEDURE CrossExpand*(x, env: Node; VAR style: N.Style;
                       VAR crs, resEnv: Node): Node;
  VAR sym, res, tag, y, link, db, tmp, index, envt, ntarget, nenclose: Node;
    cs: N.CrossRef; ctype, count, i, dfnum, dlnum, fnum, newSeq: INTEGER;
    tagError: BOOLEAN; cont, dfpos: LONGINT; seq, str: LS.String;
    nbt, nft: M.Threads; b: LS.Buffer; tw: N.Word;
BEGIN
  ASSERT(N.IsCross(x.kind), broken);
  ASSERT(L.NextDown(L.Down(x)) = L.LastDown(x), broken);

  (* the right parameter, manifested and tidied *)
  tag := L.Child(L.LastDown(x));
  ntarget := NIL; nenclose := NIL;
  nbt[N.colm] := NIL; nft[N.colm] := NIL;
  nbt[N.rowm] := NIL; nft[N.rowm] := NIL;
  tag := M.Manifest(tag, env, style, nbt, nft, ntarget, crs, FALSE, FALSE,
    nenclose, FALSE);
  tag := Tidy.ReplaceWithTidy(tag, Tidy.wordTidy);

  y := L.Child(L.Down(x));
  ASSERT(y.kind = N.closure, broken);
  sym := Actual(y);
  IF ~N.IsWord(tag.kind) THEN ctype := notWord
  ELSE
    tw := tag(N.Word);
    IF tw.text^ = "" THEN ctype := emptyWord
    ELSIF tw.text^ = K.preceding THEN ctype := N.crossPrec
    ELSIF tw.text^ = K.follOrPrec THEN ctype := N.crossFollOrPrec
    ELSIF tw.text^ = K.following THEN ctype := N.crossFoll
    ELSE ctype := N.crossLit
    END
  END;
  res := NIL; tagError := FALSE;
  CASE ctype OF
  | notWord:
    D.Begin(10, 4, "value of right parameter of %s is not a simple word",
      D.warn, tag(N.Item).pos);
    D.S(K.cross); D.End
  | emptyWord:
    D.Begin(10, 5, "value of right parameter of %s is an empty word",
      D.warn, tag(N.Item).pos);
    D.S(K.cross); D.End
  | N.crossLit:
    cs := CrossOf(sym);
    IF (sym = Predef.momentSym) & (tw.text^ = K.now) THEN
      res := Time.StartMoment()  (* the time now *)
    ELSE
      IF ~sym(N.Symbol).hasTag THEN
        D.Begin(10, 6, "symbol %s used in cross reference has no %s parameter",
          D.warn, x(N.Item).pos);
        SymName(sym); D.S(K.tag); D.End;
        tagError := TRUE
      END;
      (* the databases holding sym, the first of cs's parents being
         the root of all CROSS_SYMs *)
      link := L.NextUp(L.Up(cs));
      WHILE link # cs DO
        db := L.Parent(link);
        ASSERT(N.IsWord(db.kind), broken);
        Key(tw);
        IF Db.DbRetrieve(db, FALSE, sym, kb.s^, seq, dfnum, dfpos, dlnum,
            cont) THEN
          S.SwitchScope(NIL);
          count := 0;
          IF db # H.oldCrossDb THEN P.SetScope(env, count, FALSE) END;
          res := OIO.ReadFromFile(dfnum, dfpos, dlnum);
          FOR i := 1 TO count DO S.PopScope END;
          S.UnSwitchScope(NIL);
          IF db # H.oldCrossDb THEN E.AttachEnv(env, res) END;
          link := cs
        ELSE link := L.NextUp(link)
        END
      END
    END
  | N.crossPrec, N.crossFoll, N.crossFollOrPrec:
    IF sym(N.Symbol).hasTag THEN
      cs := CrossOf(sym);
      (* a literal tag, file_n, to track this cross reference by *)
      fnum := tag(N.Item).pos.file;
      newSeq := GetNext(sym, fnum);
      str := F.FileName(fnum);
      IF LS.Length(str^) + 5 >= maxBuff THEN
        D.Begin(10, 7, "automatically generated tag %s_%d is too long",
          D.fatal, x(N.Item).pos);
        D.S(str^); D.I(newSeq); D.End
      END;
      LS.Clear(b); LS.Append(b, str^); LS.Char(b, "_"); LS.Int(b, newSeq);

      (* the tracking cross reference and its index, added to crs *)
      tmp := CrossMake(sym, L.MakeWord(N.word, b.s^, tag(N.Item).pos), ctype);
      index := L.New(ctype); index(N.Object).actual := tmp;
      L.Link(index, tmp);
      IF crs = NIL THEN crs := L.New(N.crList) END;
      L.Link(crs, index);

      (* its value from the previous run's database *)
      IF C.allowCrossDb
          & Db.DbRetrieve(H.oldCrossDb, FALSE, sym, b.s^, seq, dfnum, dfpos,
            dlnum, cont) THEN
        S.SwitchScope(NIL);
        res := OIO.ReadFromFile(dfnum, dfpos, dlnum);
        S.UnSwitchScope(NIL)
      END
    ELSE
      D.Begin(10, 8, "symbol %s used in cross reference has no %s parameter",
        D.warn, x(N.Item).pos);
      SymName(sym); D.S(K.tag); D.End;
      tagError := TRUE
    END
  END;

  IF res = NIL THEN
    IF (ctype > emptyWord) & ~tagError THEN
      D.Begin(10, 9, "unresolved cross reference %s%s%s", D.warn,
        x(N.Item).pos);
      SymName(sym); D.S(K.cross); D.S(tw.text^); D.End
    END;
    (* a dummy result, with its environment: the closures of the
       symbols enclosing sym *)
    res := L.New(N.closure); res(N.Object).actual := sym;
    (* the C leaves its position as recycled memory had it, so the tag
       CrossAddTag generates for it names whatever file that was; here
       it is the cross reference's (bug 55) *)
    res(N.Item).pos := x(N.Item).pos;
    y := res;
    WHILE y(N.Object).actual(N.Symbol).enclosing # S.startSym DO
      tmp := L.New(N.closure);
      tmp(N.Object).actual := y(N.Object).actual(N.Symbol).enclosing;
      envt := E.SetEnv(tmp, NIL);
      E.AttachEnv(envt, y);
      y := tmp
    END;
    envt := L.New(N.env); L.Link(y, envt)
  END;

  resEnv := E.DetachEnv(res);
  L.ReplaceNode(res, x);
  L.DisposeObject(x);
  ASSERT(res.kind = N.closure, broken);
  ASSERT(Actual(res) = sym, broken);
  RETURN res
END CrossExpand;

(* a WORD recording a galley or cross reference on cs's list *)
PROCEDURE Record(cs: N.CrossRef; text: ARRAY OF CHAR; pos: D.Pos;
                 ctype, fnum, dfpos, dlnum: INTEGER);
  VAR w: N.Word;
BEGIN
  w := L.MakeWord(N.word, text, pos);
  w.csType := ctype; w.csFnum := fnum; w.csPos := dfpos; w.csLnum := dlnum;
  L.Link(cs, w)
END Record;

(* write cs's seen target to its database file *)
PROCEDURE WriteTarget(cs: N.CrossRef);
BEGIN
  OIO.AppendToFile(cs.targetVal, cs.targetFile, cs.targetPos,
    cs.targetLnum);
  L.DisposeObject(cs.targetVal);
  cs.targetVal := NIL;
  cs.targetState := writtenTarget
END WriteTarget;

(* GALL_FOLL, GALL_FOLL_OR_PREC, GALL_PREC: galley val, sent by a cross
   reference to a target, written to the database; its sequence is its
   @Key, or a count *)
PROCEDURE SequenceGalley(cs: N.CrossRef; sym, val: Node; ctype: INTEGER);
  VAR key, holdKey, link, y, env, holdEnv, crs, ntarget, nenclose: Node;
    nbt, nft: M.Threads; dfnum, dfpos, dlnum: INTEGER; b: LS.Buffer;
    seq: LS.String; vsym: Node;
BEGIN
  key := NIL; holdKey := NIL;
  ASSERT(val.kind = N.closure, broken);
  vsym := Actual(val);
  IF vsym(N.Symbol).hasKey THEN
    link := L.Down(vsym);
    WHILE link # vsym DO
      y := L.Child(link);
      IF y(N.Symbol).isKey THEN
        nbt[N.colm] := NIL; nft[N.colm] := NIL;
        nbt[N.rowm] := NIL; nft[N.rowm] := NIL;
        crs := NIL; ntarget := NIL; nenclose := NIL;
        key := L.New(N.closure); key(N.Object).actual := y;
        holdKey := L.New(N.acat); L.Link(holdKey, key);
        env := L.New(N.env); L.Link(env, val);
        holdEnv := L.New(N.acat); L.Link(holdEnv, env);
        key := M.Manifest(key, env, val(N.Object).saveStyle, nbt, nft,
          ntarget, crs, FALSE, TRUE, nenclose, FALSE);
        key := Tidy.ReplaceWithTidy(key, Tidy.wordTidy);
        L.DeleteLink(L.Down(env));
        L.DisposeObject(holdEnv)
      END;
      link := L.NextDown(link)
    END
  END;

  dfnum := F.DatabaseFileNum(val(N.Item).pos);
  OIO.AppendToFile(val, dfnum, dfpos, dlnum);

  IF key = NIL THEN
    INC(cs.gallSeq);
    LS.Clear(b); LS.FiveInt(b, cs.gallSeq); seq := LS.Result(b)
  ELSIF ~N.IsWord(key.kind) THEN
    D.Begin(10, 10, "%s parameter is not a word", D.warn, key(N.Item).pos);
    D.S(K.key); D.End;
    seq := LS.New(badKey)
  ELSIF key(N.Word).text^ = "" THEN
    D.Begin(10, 11, "%s parameter is an empty word", D.warn,
      key(N.Item).pos);
    D.S(K.key); D.End;
    seq := LS.New(badKey)
  ELSE seq := key(N.Word).text
  END;

  (* a preceding target's index is written now; the others wait for
     the target *)
  IF ctype = N.gallPrec THEN
    IF cs.gallTag = NIL THEN
      D.Begin(10, 12, "no %s galley target precedes this %s%s%s", D.warn,
        val(N.Item).pos);
      SymName(sym); SymName(sym); D.S(K.cross); D.S(K.preceding); D.End;
      cs.gallTag := L.MakeWord(N.word, none, val(N.Item).pos)
    END;
    ASSERT(N.IsWord(cs.gallTag.kind) & ~IsEmptyWord(cs.gallTag), broken);
    Key(cs.gallTag);
    Db.DbInsert(H.newCrossDb, TRUE, sym, kb.s^, D.none, seq^,
      dfnum, dfpos, dlnum, FALSE)
  ELSE
    Record(cs, seq^, val(N.Item).pos, ctype, dfnum, dfpos, dlnum)
  END;
  L.DisposeObject(val);
  IF holdKey # NIL THEN L.DisposeObject(holdKey) END
END SequenceGalley;

(* GALL_TARG: a galley target, whose tag the galleys waiting for it are
   indexed under *)
PROCEDURE SequenceGallTarg(cs: N.CrossRef; sym, tag: Node);
  VAR link, y: Node; w: N.Word;
BEGIN
  IF cs.gallTag # NIL THEN L.DisposeObject(cs.gallTag) END;
  IF ~N.IsWord(tag.kind) OR IsEmptyWord(tag) THEN
    L.DisposeObject(tag);
    cs.gallTag := L.MakeWord(N.word, none, D.none)
  ELSE cs.gallTag := tag
  END;
  link := L.Down(cs);
  WHILE link # cs DO
    y := L.Child(link);
    ASSERT(N.IsWord(y.kind) & ~IsEmptyWord(y), broken);
    w := y(N.Word);
    CASE w.csType OF
    | N.gallPrec, N.gallFoll, N.gallFollOrPrec:
      Key(cs.gallTag);
      Db.DbInsert(H.newCrossDb, TRUE, sym, kb.s^, D.none,
        w.text^, w.csFnum, w.csPos, w.csLnum, FALSE);
      link := L.PrevDown(link);
      L.DisposeChild(L.NextDown(link))
    | N.crossLit, N.crossPrec, N.crossFoll, N.crossFollOrPrec:
    END;
    link := L.NextDown(link)
  END
END SequenceGallTarg;

(* CROSS_TARG: a target of cross references, kept until it is known to
   be needed and then written; oversized right parameters become ??? *)
PROCEDURE SequenceCrossTarg(cs: N.CrossRef; sym, tag: Node);
  VAR link, par, y, tmp: Node; tv: Node; w: N.Word;
BEGIN
  IF cs.targetState = seenTarget THEN L.DisposeObject(cs.targetVal) END;
  cs.targetVal := tag;
  ASSERT(L.Up(tag) = tag, broken);
  cs.targetFile := F.DatabaseFileNum(tag(N.Item).pos);
  cs.targetState := seenTarget;

  tv := cs.targetVal;
  ASSERT(tv.kind = N.closure, broken);
  link := L.Down(tv);
  WHILE link # tv DO
    par := L.Child(link);
    IF par.kind = N.par THEN
      ASSERT(L.Down(par) # par, broken);
      IF par(N.Object).actual(N.Symbol).isTag THEN
        y := L.Child(L.Down(par));
        y := Tidy.ReplaceWithTidy(y, Tidy.wordTidy);
        IF ~N.IsWord(y.kind) THEN
          D.Begin(10, 15, "tag of %s is not a simple word", D.warn,
            y(N.Item).pos);
          SymName(Actual(tv)); D.End
        ELSIF IsEmptyWord(y) THEN
        ELSE
          w := y(N.Word);
          w.csFnum := w.pos.file; w.csType := N.crossLit;
          L.Link(cs, w)
        END
      ELSIF par(N.Object).actual.kind = N.rpar THEN
        y := L.Child(L.Down(par));
        CASE y.kind OF
        | N.word, N.qword, N.acat, N.open, N.next, N.nullClos, N.cross,
          N.forceCross, N.tagged:
        ELSE
          tmp := L.MakeWord(N.word, "???", y(N.Item).pos);
          L.ReplaceNode(tmp, y);
          L.DisposeObject(y)
        END
      END
    END;
    link := L.NextDown(link)
  END;

  (* written now if something already waits for it *)
  IF L.Down(cs) # cs THEN
    WriteTarget(cs);
    link := L.Down(cs);
    WHILE link # cs DO
      y := L.Child(link);
      ASSERT(N.IsWord(y.kind) & ~IsEmptyWord(y), broken);
      w := y(N.Word);
      CASE w.csType OF
      | N.crossLit, N.crossFoll, N.crossFollOrPrec:
        Key(w);
        Db.DbInsert(H.newCrossDb, FALSE, sym, kb.s^, w.pos, zero,
          cs.targetFile, cs.targetPos, cs.targetLnum, TRUE);
        link := L.PrevDown(link);
        L.DisposeChild(L.NextDown(link))
      | N.gallFoll, N.gallPrec, N.gallFollOrPrec:
      END;
      link := L.NextDown(link)
    END;
    cs.targetState := writtenTarget
  END
END SequenceCrossTarg;

(* CrossSequence: x, an insinuated cross reference just popped off the
   root galley, put in sequence with the others *)
PROCEDURE CrossSequence*(x: Node);
  VAR sym, tag, tmp: Node; cs: N.CrossRef; ctype: INTEGER; w: N.Word;
BEGIN
  IF ~C.allowCrossDb THEN
    IF L.Up(x) = x THEN L.DisposeObject(x) END
  ELSE
    ASSERT(N.IsCross(x.kind), broken);
    ctype := x(N.Item).crossType;
    tmp := L.Child(L.Down(x));
    ASSERT(tmp.kind = N.closure, broken);
    sym := Actual(tmp);
    cs := CrossOf(sym);

    tag := L.Child(L.NextDown(L.Down(x)));
    L.DeleteLink(L.NextDown(L.Down(x)));
    IF L.Up(x) = x THEN L.DisposeObject(x) END;

    CASE ctype OF
    | N.gallFoll, N.gallFollOrPrec, N.gallPrec:
      SequenceGalley(cs, sym, tag, ctype)
    | N.gallTarg: SequenceGallTarg(cs, sym, tag)
    | N.crossPrec:
      IF cs.targetState = noTarget THEN
        D.Begin(10, 13, "no %s precedes this %s%s%s", D.warn,
          tag(N.Item).pos);
        SymName(sym); SymName(sym); D.S(K.cross); D.S(K.preceding); D.End
      ELSE
        IF cs.targetState = seenTarget THEN WriteTarget(cs) END;
        IF ~N.IsWord(tag.kind) OR IsEmptyWord(tag) THEN
          L.DisposeObject(tag);
          tag := L.MakeWord(N.word, none, D.none)
        END;
        w := tag(N.Word);
        Key(w);
        Db.DbInsert(H.newCrossDb, FALSE, sym, kb.s^, w.pos, zero,
          cs.targetFile, cs.targetPos, cs.targetLnum, TRUE);
        L.DisposeObject(tag)
      END
    | N.crossFoll, N.crossFollOrPrec:
      IF ~N.IsWord(tag.kind) THEN
        D.Begin(10, 14, "tag of %s is not a simple word", D.warn,
          tag(N.Item).pos);
        SymName(cs.symb); D.End
      ELSIF IsEmptyWord(tag) THEN
      ELSE
        w := tag(N.Word);
        L.Link(cs, w);
        w.csFnum := w.pos.file; w.csType := ctype
      END
    | N.crossTarg: SequenceCrossTarg(cs, sym, tag)
    END
  END
END CrossSequence;

(* "no sym follows this sym&&following", for the first five *)
PROCEDURE NoFollowing(set, num, more: INTEGER; sym: Node; pos: D.Pos;
                      VAR count: INTEGER);
BEGIN
  IF count < 5 THEN
    D.Begin(set, num, "no %s follows this %s%s%s", D.warn, pos);
    SymName(sym); SymName(sym); D.S(K.cross); D.S(K.following); D.End
  ELSIF count = 5 THEN
    D.Begin(set, more, "and more undefined %s%s%s", D.warn, D.none);
    SymName(sym); D.S(K.cross); D.S(K.following); D.End
  END;
  INC(count)
END NoFollowing;

(* CrossClose: warnings for forward references never resolved; the
   entries of the old database for other source files copied to the new
   one, which is then made readable for the next run *)
PROCEDURE CrossClose*;
  VAR link, ylink, y, sym: Node; cs: N.CrossRef; w: N.Word;
    count, dfnum, dlnum: INTEGER; g: BOOLEAN; dfpos, cont, len: LONGINT;
    tag, seq, name: LS.String; b: LS.Buffer; i: LONGINT;
BEGIN
  IF C.allowCrossDb THEN
    IF Db.rootCross # NIL THEN
      link := L.Down(Db.rootCross);
      WHILE link # Db.rootCross DO
        y := L.Child(link); cs := y(N.CrossRef);
        sym := cs.symb;
        count := 0;
        ylink := L.Down(cs);
        WHILE ylink # cs DO
          y := L.Child(ylink);
          ASSERT(N.IsWord(y.kind) & ~IsEmptyWord(y), broken);
          w := y(N.Word);
          CASE w.csType OF
          | N.crossFoll: NoFollowing(10, 16, 17, sym, w.pos, count)
          | N.crossFollOrPrec:
            (* no following target, so the preceding one *)
            IF cs.targetState = noTarget THEN
              D.Begin(10, 18, "no %s follows or precedes this %s%s%s",
                D.warn, w.pos);
              SymName(sym); SymName(sym); D.S(K.cross); D.S(K.follOrPrec);
              D.End
            ELSE
              IF cs.targetState = seenTarget THEN WriteTarget(cs) END;
              Key(w);
              Db.DbInsert(H.newCrossDb, FALSE, sym, kb.s^, w.pos, zero,
                cs.targetFile, cs.targetPos, cs.targetLnum, TRUE)
            END
          | N.gallFoll:
            NoFollowing(10, 19, 20, sym, w.pos, count);
            Db.DbInsert(H.newCrossDb, TRUE, sym, none, D.none, w.text^,
              w.csFnum, w.csPos, w.csLnum, FALSE)
          | N.gallFollOrPrec:
            IF cs.gallTag = NIL THEN
              D.Begin(10, 21, "no %s precedes or follows this %s%s%s",
                D.warn, w.pos);
              SymName(sym); SymName(sym); D.S(K.cross); D.S(K.follOrPrec);
              D.End;
              cs.gallTag := L.MakeWord(N.word, none, D.none)
            END;
            Key(cs.gallTag);
            Db.DbInsert(H.newCrossDb, TRUE, sym, kb.s^, D.none,
              w.text^, w.csFnum, w.csPos, w.csLnum, FALSE)
          END;
          ylink := L.NextDown(ylink)
        END;
        link := L.NextDown(link)
      END
    END;

    (* the old database's entries from other source files, unchecked *)
    cont := 0; len := LS.Length(F.dataSuffix);
    WHILE Db.DbRetrieveNext(H.oldCrossDb, g, sym, tag, seq, dfnum, dfpos,
        dlnum, cont) DO
      IF ~g THEN
        name := F.FileName(dfnum);
        LS.Clear(b);
        FOR i := 0 TO LS.Length(name^) - len - 1 DO LS.Char(b, name[i]) END;
        IF F.FileNum(b.s^, "") = F.noFile THEN
          Db.DbInsert(H.newCrossDb, FALSE, sym, tag^, D.none, seq^, dfnum,
            dfpos, dlnum, FALSE)
        END
      END
    END;

    (* the old index closed, so that the new one can take its name *)
    Db.DbClose(H.oldCrossDb);
    Db.DbConvert(H.newCrossDb, TRUE)
  END
END CrossClose;

BEGIN
  Init;
  H.CrossExpand := CrossExpand; H.CrossAddTag := CrossAddTag;
  H.CrossMake := CrossMake; H.CrossSequence := CrossSequence;
  H.GallTargEval := GallTargEval
END LoutCross.
