MODULE LoutObjectIO;
(* LoutObjectIO: objects written to database files and read back. A
   cross reference's value, an external galley or a font definition
   is written as Lout source, with its environments, to a file's .ld
   database, and later read from where it was written by the parser.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z41.c
   (ReadFromFileInit, ReadFromFile, Optimize, OptimizeParameterList,
   need_lvis, WriteClosure, WriteObject, AppendToFile, CloseFiles).

   The C's OptimizeParameterList, looking through the closures of an
   ACAT parameter, took each child of the link after the one it was
   on, so it never looked at the first; it looks at each here
   (PLAN.md, upstream bugs). Nor did it count the line that @Begin
   of a @Verbatim ends, so the lines given for what followed in the
   file were one too few.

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

IMPORT LoutDiag, LoutIO, LoutLibc, LS := LoutStrings, K := LoutKeywords,
  N := LoutNodes, L := LoutList, F := LoutFiles, S := LoutSymbols,
  T := LoutTokens, Lex := LoutLex, P := LoutParser, E := LoutEnv,
  H := LoutHooks, Text := LoutText;

CONST
  broken = 105;  (* halt: as LoutList's *)
  maxBuff = 512;  (* MAX_BUFF *)

TYPE
  Node = N.Node;

VAR
  lastFnum: INTEGER;  (* the file out is open on, or F.noFile *)
  out: LoutIO.File;

(* ReadFromFileInit: no file is open for writing *)
PROCEDURE Init*;
BEGIN lastFnum := F.noFile; out := NIL
END Init;

(* ReadFromFile(fnum, pos, lnum): the closure written at offset pos of
   database file fnum, on its line lnum *)
PROCEDURE ReadFromFile*(fnum: INTEGER; pos: LONGINT; lnum: INTEGER): Node;
  VAR t, res: Node; p: LoutDiag.Pos;
BEGIN
  Lex.Push(fnum, pos, F.databaseFile, lnum, FALSE);
  t := Lex.GetToken();
  IF t.kind # N.lbr THEN
    N.GetPos(t, p);
    LoutDiag.Error(41, 1, "database index file seems to be out of date",
      LoutDiag.fatal, p)
  END;
  res := P.Parse(t, S.startSym, FALSE, FALSE);
  IF (t # NIL) OR (res.kind # N.closure) THEN
    N.GetPos(res, p);
    LoutDiag.Error(41, 2, "syntax error in database file", LoutDiag.fatal, p)
  END;
  Lex.Pop;
  RETURN res
END ReadFromFile;

(* Writing *)

PROCEDURE Put(s: ARRAY OF CHAR);
BEGIN LoutIO.String(out, s)
END Put;

PROCEDURE PutLn(VAR linecount: INTEGER);
BEGIN LoutIO.Char(out, 0AX); INC(linecount)
END PutLn;

PROCEDURE PutName(sym: Node);
  VAR s: LS.String;
BEGIN s := S.SymName(sym); Put(s^)
END PutName;

PROCEDURE Sym(x: Node): N.Symbol;
BEGIN RETURN x(N.Symbol)
END Sym;

PROCEDURE ^ OptimizeParameterList(x, env: Node);

(* Optimize(x, env): closure x replaced by its value if ParameterCheck
   finds that in env *)
PROCEDURE Optimize(x, env: Node);
  VAR tmp: Node;
BEGIN
  IF L.Down(x) # x THEN OptimizeParameterList(x, env) END;
  tmp := E.ParameterCheck(x, env);
  IF tmp # NIL THEN L.ReplaceNode(tmp, x); L.DisposeObject(x) END
END Optimize;

(* OptimizeParameterList(x, env): the closures that are, or are in an
   ACAT that is, a parameter of closure x optimized *)
PROCEDURE OptimizeParameterList(x, env: Node);
  VAR y, z, link, t, tlink: Node;
BEGIN
  ASSERT(x.kind = N.closure, broken);
  IF env # NIL THEN
    link := L.Down(x);
    WHILE link # x DO
      y := L.Child(link);
      IF y.kind = N.par THEN
        z := L.Child(L.Down(y));
        IF z.kind = N.closure THEN Optimize(z, env)
        ELSIF z.kind = N.acat THEN
          tlink := L.Down(z);
          WHILE tlink # z DO
            t := L.Child(tlink);  (* the C's Child(t, Down(tlink)) *)
            IF t.kind = N.closure THEN Optimize(t, env) END;
            tlink := L.NextDown(tlink)
          END
        END
      END;
      link := L.NextDown(link)
    END
  END
END OptimizeParameterList;

(* need_lvis: whether @LVis must come before sym's name *)
PROCEDURE NeedLvis(sym: N.Symbol): BOOLEAN;
  VAR e: Node;
BEGIN
  e := sym.enclosing;
  RETURN ~sym.visible & (e # S.startSym) & (e.kind = N.local)
END NeedLvis;

PROCEDURE PutSymName(sym: N.Symbol);
BEGIN
  IF NeedLvis(sym) THEN Put(K.lvis); Put(" ") END;
  PutName(sym)
END PutSymName;

PROCEDURE ^ WriteObject(x: Node; outerPrec: INTEGER; VAR linecount: INTEGER;
                        fnum: INTEGER);

(* WriteClosure(x, linecount, fnum, env): closure x, without its
   environment env *)
PROCEDURE WriteClosure(x: Node; VAR linecount: INTEGER; fnum: INTEGER;
                       env: Node);
  VAR y, z, link, a: Node; sym, par: N.Symbol;
    nparWritten, namePrinted: BOOLEAN;
BEGIN
  a := T.Actual(x); sym := Sym(a);
  IF sym.useInvocation # NIL THEN
    Put(K.luse); Put(" "); PutName(sym)
  ELSE
    nparWritten := FALSE; namePrinted := FALSE;
    OptimizeParameterList(x, env);
    link := L.Down(x);
    WHILE link # x DO
      y := L.Child(link);
      IF y.kind = N.par THEN
        a := T.Actual(y); par := Sym(a);
        ASSERT(L.Down(y) # y, broken);
        z := L.Child(L.Down(y));
        CASE par.kind OF
        | N.lpar:
            WriteObject(z, sym.precedence, linecount, fnum); Put(" ")
        | N.npar:
            IF ~namePrinted THEN PutSymName(sym); namePrinted := TRUE END;
            PutLn(linecount); Put("  ");
            IF par.nparCode # " " THEN
              Put("\"); LoutIO.Char(out, par.nparCode)
            ELSE PutName(par)
            END;
            Put(K.lbr); WriteObject(z, N.noPrec, linecount, fnum);
            Put(K.rbr);
            nparWritten := TRUE
        | N.rpar:
            IF ~namePrinted THEN PutSymName(sym); namePrinted := TRUE END;
            IF nparWritten THEN PutLn(linecount) ELSE Put(" ") END;
            IF (sym.filter # NIL) & (z.kind = N.filtered) THEN
              WriteObject(z, N.noPrec, linecount, fnum)
            ELSIF sym.hasBody THEN
              Put(K.lbr); Put(" "); WriteObject(z, N.noPrec, linecount, fnum);
              Put(" "); Put(K.rbr)
            ELSE WriteObject(z, sym.precedence, linecount, fnum)
            END
        ELSE HALT(broken)
        END
      END;
      link := L.NextDown(link)
    END;
    IF ~namePrinted THEN PutSymName(sym) END
  END
END WriteClosure;

(* The keyword of x, a predefined symbol's object: FALSE if it has none *)
PROCEDURE PutKeyword(kind: INTEGER): BOOLEAN;
  VAR ok: BOOLEAN;
BEGIN
  ok := TRUE;
  CASE kind OF
  | N.nullClos: Put(K.null)
  | N.pageLabel: Put(K.pageLabel)
  | N.beginHeader: Put(K.beginHeader)
  | N.endHeader: Put(K.endHeader)
  | N.setHeader: Put(K.setHeader)
  | N.clearHeader: Put(K.clearHeader)
  | N.oneCol: Put(K.oneCol)
  | N.oneRow: Put(K.oneRow)
  | N.wide: Put(K.wide)
  | N.high: Put(K.high)
  | N.hshift: Put(K.hshift)
  | N.vshift: Put(K.vshift)
  | N.hmirror: Put(K.hmirror)
  | N.vmirror: Put(K.vmirror)
  | N.hscale: Put(K.hscale)
  | N.vscale: Put(K.vscale)
  | N.hcover: Put(K.hcover)
  | N.vcover: Put(K.vcover)
  | N.scale: Put(K.scale)
  | N.kernShrink: Put(K.kernShrink)
  | N.hcontract: Put(K.hcontract)
  | N.vcontract: Put(K.vcontract)
  | N.hlimited: Put(K.hlimited)
  | N.vlimited: Put(K.vlimited)
  | N.hexpand: Put(K.hexpand)
  | N.vexpand: Put(K.vexpand)
  | N.startHvspan: Put(K.starthvspan)
  | N.startHspan: Put(K.starthspan)
  | N.startVspan: Put(K.startvspan)
  | N.hspan: Put(K.hspan)
  | N.vspan: Put(K.vspan)
  | N.padjust: Put(K.padjust)
  | N.hadjust: Put(K.hadjust)
  | N.vadjust: Put(K.vadjust)
  | N.rotate: Put(K.rotate)
  | N.background: Put(K.background)
  | N.case: Put(K.case)
  | N.yield: Put(K.yield)
  | N.backend: Put(K.backend)
  | N.xchar: Put(K.xchar)
  | N.font: Put(K.font)
  | N.space: Put(K.space)
  | N.yunit: Put(K.yunit)
  | N.zunit: Put(K.zunit)
  | N.setContext: Put(K.setContext)
  | N.getContext: Put(K.getContext)
  | N.break: Put(K.break)
  | N.underline: Put(K.underline)
  | N.underlineColour: Put(K.underlineColour)
  | N.colour: Put(K.colour)
  | N.texture: Put(K.texture)
  | N.outline: Put(K.outline)
  | N.language: Put(K.language)
  | N.currLang: Put(K.currLang)
  | N.currFamily: Put(K.currFamily)
  | N.currFace: Put(K.currFace)
  | N.currYunit: Put(K.currYunit)
  | N.currZunit: Put(K.currZunit)
  | N.common: Put(K.common)
  | N.rump: Put(K.rump)
  | N.meld: Put(K.meld)
  | N.insert: Put(K.insert)
  | N.oneOf: Put(K.oneOf)
  | N.next: Put(K.next)
  | N.plus: Put(K.plus)
  | N.minus: Put(K.minus)
  | N.open: Put(K.open)
  | N.tagged: Put(K.tagged)
  | N.incgraphic: Put(K.incgraphic)
  | N.sincgraphic: Put(K.sincgraphic)
  | N.plainGraphic: Put(K.plaingraphic)
  | N.graphic: Put(K.graphic)
  | N.linkSource: Put(K.linkSource)
  | N.linkDest, N.linkDestNull: Put(K.linkDest)
  | N.linkUrl: Put(K.linkUrl)
  | N.bookmark: Put(K.bookmark)
  ELSE ok := FALSE
  END;
  RETURN ok
END PutKeyword;

(* The precedence a gap y gives the objects either side of it in an
   ACAT: juxtaposition if it is no space at all *)
PROCEDURE SpacePrec(y: Node): INTEGER;
  VAR g: N.Item; prec: INTEGER;
BEGIN
  g := y(N.Item);
  IF g.vspace + g.hspace = 0 THEN prec := N.juxtaPrec
  ELSE prec := N.acatPrec
  END;
  RETURN prec
END SpacePrec;

PROCEDURE Max(a, b: INTEGER): INTEGER;
BEGIN IF a > b THEN RETURN a ELSE RETURN b END
END Max;

(* A VCAT, HCAT or ACAT x at precedence prec *)
PROCEDURE WriteCat(x: Node; prec, outerPrec: INTEGER; VAR linecount: INTEGER;
                   fnum: INTEGER);
  VAR link, y, gapObj, next: Node; g: N.GapObj; w: N.Word; s: LS.String;
    i, lastPrec, nextPrec: INTEGER;
BEGIN
  IF prec < outerPrec THEN Put(K.lbr) END;
  lastPrec := prec;
  link := L.Down(x);
  WHILE link # x DO
    y := L.Child(link);
    IF y.kind = N.gapObj THEN
      g := y(N.GapObj);
      IF L.Down(y) = y THEN
        ASSERT(x.kind = N.acat, broken);
        FOR i := 1 TO g.vspace DO PutLn(linecount) END;
        FOR i := 1 TO g.hspace DO Put(" ") END;
        lastPrec := SpacePrec(y)
      ELSE
        gapObj := L.Child(L.Down(y));
        IF x.kind = N.acat THEN Put(" ") ELSE PutLn(linecount) END;
        s := T.EchoCatOp(x.kind, g.gap.mark, g.gap.join); Put(s^);
        IF N.IsWord(gapObj.kind) THEN w := gapObj(N.Word) END;
        IF ~N.IsWord(gapObj.kind) OR (w.text[0] # 0X) THEN
          WriteObject(gapObj, N.forcePrec, linecount, fnum)
        END;
        Put(" ");
        lastPrec := prec
      END
    ELSIF x.kind = N.acat THEN
      IF L.NextDown(link) # x THEN
        next := L.Child(L.NextDown(link));
        ASSERT(next.kind = N.gapObj, broken);
        nextPrec := SpacePrec(next)
      ELSE nextPrec := prec
      END;
      WriteObject(y, Max(lastPrec, nextPrec), linecount, fnum)
    ELSE WriteObject(y, prec, linecount, fnum)
    END;
    link := L.NextDown(link)
  END;
  IF prec < outerPrec THEN Put(K.rbr) END
END WriteCat;

(* An environment x *)
PROCEDURE WriteEnv(x: Node; VAR linecount: INTEGER; fnum: INTEGER);
  VAR y, env: Node; offset, lnum: LONGINT; b: LS.Buffer;
BEGIN
  IF L.Down(x) = x THEN
    (* empty *)
    Put(K.envc); PutLn(linecount)
  ELSIF E.EnvWriteRetrieve(x, fnum, offset, lnum) THEN
    (* written to this file before *)
    Put(K.envd);
    LS.Clear(b); LS.Append(b, ' "'); LS.Int(b, offset); LS.Char(b, " ");
    LS.Int(b, lnum); LS.Char(b, 22X); Put(b.s^);
    PutLn(linecount)
  ELSE
    E.EnvWriteInsert(x, fnum, LoutIO.Tell(out), linecount);
    IF L.Down(x) = L.LastDown(x) THEN
      (* one closure, with its environment *)
      y := L.Child(L.Down(x));
      ASSERT(y.kind = N.closure, broken);
      Put(K.lbr); Put(" "); Put(K.enva); Put(" "); Put(K.lbr); Put(" ");
      WriteObject(y, N.noPrec, linecount, fnum);
      Put(" "); Put(K.rbr); Put(" "); Put(K.rbr); PutLn(linecount)
    ELSE
      (* a closure, with its environment, and an environment *)
      env := L.Child(L.LastDown(x));
      ASSERT(env.kind = N.env, broken);
      Put(K.lbr); Put(" "); Put(K.envb); Put(" "); Put(K.lbr); Put(" ");
      WriteObject(env, N.noPrec, linecount, fnum);
      Put(" "); Put(K.rbr); PutLn(linecount);
      y := L.Child(L.Down(x));
      ASSERT(y.kind = N.closure, broken);
      Put(K.lbr); WriteObject(y, N.noPrec, linecount, fnum); Put(K.rbr);
      Put(" "); Put(K.rbr); PutLn(linecount)
    END
  END
END WriteEnv;

(* A closure x, with its environment if it has one *)
PROCEDURE WriteClosureObject(x: Node; outerPrec: INTEGER;
                             VAR linecount: INTEGER; fnum: INTEGER);
  VAR y, env, a: Node; sym: N.Symbol; bracesNeeded: BOOLEAN;
BEGIN
  a := T.Actual(x); sym := Sym(a); env := NIL;
  IF L.LastDown(x) # x THEN
    y := L.Child(L.LastDown(x));
    IF y.kind = N.env THEN env := y END
  END;
  bracesNeeded := (env # NIL)
    OR (sym.precedence <= outerPrec) & (sym.hasLpar OR sym.hasRpar)
    OR (outerPrec >= N.juxtaPrec);
  IF env # NIL THEN
    Put(K.cenv); Put(" "); Put(K.lbr); PutLn(linecount);
    WriteObject(env, N.noPrec, linecount, fnum);
    Put(K.rbr); PutLn(linecount)
  END;
  IF bracesNeeded THEN Put(K.lbr) END;
  WriteClosure(x, linecount, fnum, env);
  IF bracesNeeded THEN Put(K.rbr) END
END WriteClosureObject;

(* @Verbatim or @RawVerbatim x *)
PROCEDURE WriteVerbatim(x: Node; VAR linecount: INTEGER);
  VAR y, z, link: Node; w: N.Word;
BEGIN
  IF x.kind = N.verbatim THEN Put(K.verbatim) ELSE Put(K.rawverbatim) END;
  (* the C did not count this line (PLAN.md, upstream bugs) *)
  Put(" "); Put(K.begin); PutLn(linecount);
  y := L.Child(L.Down(x));
  IF y.kind = N.word THEN
    w := y(N.Word); Put(w.text^); Put(" ")
  ELSE
    ASSERT(y.kind = N.vcat, broken);
    link := L.Down(y);
    WHILE link # y DO
      z := L.Child(link);
      IF z.kind # N.gapObj THEN
        ASSERT(z.kind = N.word, broken);
        w := z(N.Word); Put(w.text^); PutLn(linecount)
      END;
      link := L.NextDown(link)
    END
  END;
  Put(K.end); Put(" ");
  IF x.kind = N.verbatim THEN Put(K.verbatim) ELSE Put(K.rawverbatim) END
END WriteVerbatim;

(* WriteObject(x, outerPrec, linecount, fnum): x as Lout source, in
   braces if operators of precedence outerPrec enclose it, to database
   file fnum, adding the lines written to linecount *)
PROCEDURE WriteObject(x: Node; outerPrec: INTEGER; VAR linecount: INTEGER;
                      fnum: INTEGER);
  VAR y, a: Node; w: N.Word; b: LS.Buffer;
BEGIN
  CASE x.kind OF
  | N.word:
      w := x(N.Word);
      IF (w.text[0] = 0X) & (outerPrec > N.acatPrec) THEN
        Put(K.lbr); Put(K.rbr)
      ELSE Text.Source(w, FALSE, b); Put(b.s^)
      END
  | N.qword:
      w := x(N.Word);
      Text.Source(w, TRUE, b); Put(b.s^)
  | N.vcat: WriteCat(x, N.vcatPrec, outerPrec, linecount, fnum)
  | N.hcat: WriteCat(x, N.hcatPrec, outerPrec, linecount, fnum)
  | N.acat: WriteCat(x, N.acatPrec, outerPrec, linecount, fnum)
  | N.env: WriteEnv(x, linecount, fnum)
  | N.closure: WriteClosureObject(x, outerPrec, linecount, fnum)
  | N.cross, N.forceCross:
      y := L.Child(L.Down(x));
      ASSERT(y.kind = N.closure, broken);
      IF N.defaultPrec <= outerPrec THEN Put(K.lbr) END;
      a := T.Actual(y); PutSymName(Sym(a));
      IF x.kind = N.cross THEN Put(K.cross) ELSE Put(K.forceCross) END;
      y := L.Child(L.LastDown(x));
      WriteObject(y, N.forcePrec, linecount, fnum);
      IF N.defaultPrec <= outerPrec THEN Put(K.rbr) END
  | N.rawVerbatim, N.verbatim: WriteVerbatim(x, linecount)
  | N.filtered: H.FilterWrite(x, out, linecount)
  ELSE
    IF N.defaultPrec <= outerPrec THEN Put(K.lbr) END;
    (* the left parameter, if there is one *)
    IF L.Down(x) # L.LastDown(x) THEN
      y := L.Child(L.Down(x));
      WriteObject(y, N.defaultPrec, linecount, fnum); Put(" ")
    END;
    IF ~PutKeyword(x.kind) THEN HALT(broken) END;
    (* the right parameter, if there is one *)
    IF L.LastDown(x) # x THEN
      y := L.Child(L.LastDown(x));
      Put(" ");
      IF x.kind = N.open THEN
        Put(K.lbr); WriteObject(y, N.noPrec, linecount, fnum); Put(K.rbr)
      ELSE WriteObject(y, N.defaultPrec, linecount, fnum)
      END
    END;
    IF N.defaultPrec <= outerPrec THEN Put(K.rbr) END
  END
END WriteObject;

(* AppendToFile(x, fnum, pos, lnum): x written at the end of database
   file fnum, at offset pos, beginning on line lnum; the file is
   written as its name with "x" added, which CloseFiles renames *)
PROCEDURE AppendToFile*(x: Node; fnum: INTEGER; VAR pos, lnum: INTEGER);
  VAR str: LS.String; b: LS.Buffer; p: LoutDiag.Pos; linecount: INTEGER;
    ok: BOOLEAN;
BEGIN
  IF lastFnum # fnum THEN
    IF lastFnum # F.noFile THEN ok := LoutIO.Close(out) END;
    str := F.FileName(fnum);
    IF LS.Length(str^) + LS.Length(F.newDataSuffix) >= maxBuff THEN
      F.PosOfFile(fnum, p);
      LoutDiag.Begin(41, 3, "file name %s%s is too long", LoutDiag.fatal, p);
      LoutDiag.S(str^); LoutDiag.S(F.newDataSuffix); LoutDiag.End
    END;
    LS.Clear(b); LS.Append(b, str^); LS.Append(b, F.newDataSuffix);
    IF F.Updated(fnum) THEN out := LoutIO.Open(b.s^, "a")
    ELSE out := LoutIO.Open(b.s^, "w")
    END;
    IF out = NIL THEN
      LoutDiag.Begin(41, 4, "cannot append to database file %s",
        LoutDiag.fatal, LoutDiag.none);
      LoutDiag.S(b.s^); LoutDiag.End
    END;
    lastFnum := fnum;
    ok := LoutIO.Seek(out, 0, LoutIO.fromEnd)
  END;
  pos := SHORT(LoutIO.Tell(out));
  Put(K.lbr);
  linecount := F.LineCount(fnum);
  lnum := linecount + 1;
  WriteObject(x, N.noPrec, linecount, fnum);
  Put(K.rbr); LoutIO.Char(out, 0AX); LoutIO.Char(out, 0AX);
  F.SetUpdated(fnum, linecount + 2)
END AppendToFile;

(* CloseFiles: the last file written closed, the source files' old
   databases removed, and each database written renamed to its own
   name *)
PROCEDURE CloseFiles*;
  VAR f: INTEGER; str: LS.String; old, new: LS.Buffer; fp: LoutIO.File;
    ok: BOOLEAN;
BEGIN
  IF lastFnum # F.noFile THEN ok := LoutIO.Close(out) END;
  f := F.FirstFile(F.sourceFile);
  WHILE f # F.noFile DO
    str := F.FileName(f);
    LS.Clear(old); LS.Append(old, str^); LS.Append(old, F.dataSuffix);
    ok := LoutLibc.Remove(old.s^);
    f := F.NextFile(f)
  END;
  f := F.FirstFile(F.databaseFile);
  WHILE f # F.noFile DO
    IF F.Updated(f) THEN
      str := F.FileName(f);
      LS.Clear(old); LS.Append(old, str^);
      LS.Clear(new); LS.Append(new, str^); LS.Append(new, F.newDataSuffix);
      (* remove the old first, so that the rename need not replace it *)
      fp := LoutIO.Open(old.s^, "r");
      IF fp # NIL THEN ok := LoutIO.Close(fp); ok := LoutLibc.Remove(old.s^) END;
      IF ~LoutLibc.Rename(new.s^, old.s^) THEN
        LoutDiag.Begin(41, 5, "rename(%s, %s) failed", LoutDiag.intern,
          LoutDiag.none);
        LoutDiag.S(new.s^); LoutDiag.S(old.s^); LoutDiag.End
      END
    END;
    f := F.NextFile(f)
  END
END CloseFiles;

BEGIN
  Init
END LoutObjectIO.
