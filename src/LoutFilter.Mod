MODULE LoutFilter;
(* LoutFilter: @Filter. A symbol with a @Filter has its right parameter
   copied into a file, louti<n>, as it is read; when the symbol is
   manifested, its @Filter command is run through the shell, and what
   the command wrote into lout<n> is read back as a Lout object, in the
   scope the parameter had. Each line the command writes into lout.err
   is a warning.

   The command runs as system() runs it, through "sh -c" with every
   stream inherited, and its status is reported as system() reports
   it: the exit code times 256, or the signal that ended it (PLAN.md,
   Phase 1.3, where six filters gave the same messages and output
   through the reference and through pounix). sh is found on PATH,
   where system() runs /bin/sh, so that bash, which names itself by
   argv[0], says "sh:" as it does under system(). A shell that can't be
   started at all is system()'s 127. Unlike system(), it is run with
   polout's standard output flushed (upstream bug 67).

   Under -S nothing is run: warning 40.2, and the result is empty.

   The files are named in the current directory, as the C's are.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z40.c:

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

IMPORT LoutIO, LoutLibc, D := LoutDiag, LS := LoutStrings, K := LoutKeywords,
  N := LoutNodes, L := LoutList, F := LoutFiles, S := LoutSymbols,
  Lex := LoutLex, T := LoutTokens, H := LoutHooks, C := LoutCommand,
  UnixErrors, UnixProcesses;

CONST
  broken = 105;
  filterIn = "louti";     (* FILTER_IN *)
  filterOut = "lout";     (* FILTER_OUT *)
  filterErr = "lout.err"; (* FILTER_ERR *)
  noCross = "??";         (* STR_NOCROSS *)
  eof = -1;

TYPE
  Node = N.Node;

VAR
  count: INTEGER;       (* filter_count *)
  active: Node;         (* filter_active: the louti<n> words *)
  inName, outName: Node; (* @FilterIn's and @FilterOut's first bodies *)

PROCEDURE Body(sym: Node; x: Node);
BEGIN sym(N.Symbol).symBody := x
END Body;

(* FilterInit; once a run, as the C's is *)
PROCEDURE Init*;
BEGIN
  count := 0;
  active := L.New(N.acat);
  inName := L.MakeWord(N.word, filterIn, D.none);
  outName := L.MakeWord(N.word, filterOut, D.none);
  Body(S.filterInSym, inName);
  Body(S.filterOutSym, outName);
  Body(S.filterErrSym, L.MakeWord(N.word, filterErr, D.none))
END Init;

(* FilterCreate(useBegin, act, pos): a new FILTERED object for the
   parameter of act beginning at pos, which is copied into louti<n>:
   its children are the words louti<n> and lout<n> and the scope *)
PROCEDURE Create(useBegin: BOOLEAN; act: Node; pos: D.Pos): Node;
  VAR res, x: Node; w: N.Word; fp: LoutIO.File; b: LS.Buffer; ok: BOOLEAN;
BEGIN
  res := L.New(N.filtered); res(N.Item).pos := pos;
  INC(count);
  LS.Clear(b); LS.Append(b, filterIn); LS.Int(b, count);
  fp := LoutIO.Open(b.s^, "w");
  IF fp = NIL THEN
    D.Begin(40, 1, "cannot open temporary filter file %s", D.fatal, pos);
    D.S(b.s^); D.End
  END;
  w := L.MakeWord(N.word, b.s^, pos);
  w.filterUseBegin := useBegin;
  w.filterActual := act;
  L.Link(res, w);
  L.Link(active, w);
  x := Lex.ScanVerbatim(fp, useBegin, pos, FALSE);
  ok := LoutIO.Close(fp);
  LS.Clear(b); LS.Append(b, filterOut); LS.Int(b, count);
  L.Link(res, L.MakeWord(N.word, b.s^, pos));
  IF act(N.Symbol).hasBody THEN S.PushScope(act, FALSE, TRUE) END;
  x := S.GetScopeSnapshot();
  IF act(N.Symbol).hasBody THEN S.PopScope END;
  L.Link(res, x);
  RETURN res
END Create;

(* FilterSetFileNames(x): @FilterIn and @FilterOut name filter x's
   files, while its command is manifested *)
PROCEDURE SetFileNames(x: Node);
  VAR y: Node;
BEGIN
  ASSERT(x.kind = N.filtered, broken);
  ASSERT(L.Down(x) # x, broken);
  y := L.Child(L.Down(x));
  ASSERT(y.kind = N.word, broken);
  Body(S.filterInSym, y);
  y := L.Child(L.NextDown(L.Down(x)));
  ASSERT(y.kind = N.word, broken);
  Body(S.filterOutSym, y)
END SetFileNames;

(* system(command): its status as system() gives it *)
PROCEDURE System(command: ARRAY OF CHAR): LONGINT;
  VAR cmd: UnixProcesses.Command; p: UnixProcesses.Process;
    err: UnixErrors.Error;
BEGIN
  (* What polout has written so far goes out first, so that what the
     command writes to its standard output, which is polout's, follows
     it. system() flushes nothing, so in lout the command's text lands
     ahead of whatever stdio still holds, at a place that depends on
     the size of its buffer (PLAN.md, upstream bug 67) *)
  LoutIO.Flush(LoutIO.stdout);
  cmd := UnixProcesses.NewCommand("sh");
  UnixProcesses.Add(cmd, "-c"); UnixProcesses.Add(cmd, command);
  IF ~UnixProcesses.Start(cmd, p, err) THEN RETURN 127 * 256 END;
  IF ~UnixProcesses.Wait(p, err) THEN RETURN 127 * 256 END;
  IF p.exited THEN RETURN p.status * 256 ELSE RETURN p.status END
END System;

(* FilterExecute(x, command, env): the result of running command on
   filter x *)
PROCEDURE Execute(x: Node; command: ARRAY OF CHAR; env: Node): Node;
  VAR status: LONGINT; t, res, snapshot: Node; errFp: LoutIO.File;
    line: LS.Buffer; outFile: INTEGER; pos: D.Pos; name: LS.String;
    ok: BOOLEAN;
BEGIN
  ASSERT(x.kind = N.filtered, broken);
  ASSERT(env.kind = N.env, broken);
  pos := x(N.Item).pos;

  (* @FilterIn's manifesting is over *)
  Body(S.filterInSym, inName);

  IF C.safeExecution THEN
    D.Begin(40, 2, "safe execution prohibiting command: %s", D.warn, pos);
    D.S(command); D.End;
    res := L.MakeWord(N.word, "", pos)
  ELSE
    status := System(command);
    errFp := LoutIO.Open(filterErr, "r");
    IF errFp # NIL THEN
      WHILE LoutIO.ReadLine(errFp, line) DO
        D.Begin(40, 3, "%s", D.warn, pos); D.S(line.s^); D.End
      END;
      ok := LoutIO.Close(errFp);
      ok := LoutLibc.Remove(filterErr)
    END;
    IF status = 0 THEN
      (* read the command's output as a Lout object, in the scope of
         the filter's parameter *)
      snapshot := L.Child(L.LastDown(x));
      S.LoadScopeSnapshot(snapshot);
      name := S.filterOutSym(N.Symbol).symBody(N.Word).text;
      outFile := F.DefineFile(name^, "", pos, F.filterFile, F.sourcePath);
      Lex.Push(outFile, 0, F.filterFile, 1, FALSE);
      t := T.NewToken(N.begin, pos, 0, 0, N.beginPrec, S.filterOutSym);
      res := H.parse(t, NIL, FALSE, FALSE);
      Lex.Pop;
      S.ClearScopeSnapshot(snapshot);
      ok := LoutLibc.Remove(name^);
      Body(S.filterOutSym, outName)
    ELSE
      D.Begin(40, 4, "failure (status %d) of filter: %s", D.warn, pos);
      D.I(status); D.S(command); D.End;
      res := L.MakeWord(N.word, noCross, pos)
    END
  END;
  RETURN res
END Execute;

(* FilterWrite(x, fp, linecount): filtered object x written to fp, its
   parameter copied back from louti<n> between braces or @Begin and
   @End; linecount counts the lines written *)
PROCEDURE Write(x: Node; fp: LoutIO.File; VAR linecount: INTEGER);
  VAR in: LoutIO.File; y: N.Word; z: Node; ch: INTEGER; name: LS.String;
    ok: BOOLEAN;
BEGIN
  ASSERT(x.kind = N.filtered, broken);
  z := L.Child(L.Down(x)); y := z(N.Word);
  in := LoutIO.Open(y.text^, "r");
  IF in = NIL THEN
    D.Begin(40, 5, "cannot read filter temporary file %s", D.fatal,
      x(N.Item).pos);
    D.S(y.text^); D.End
  END;
  IF y.filterUseBegin THEN LoutIO.String(fp, K.begin)
  ELSE LoutIO.String(fp, K.lbr)
  END;
  LoutIO.Char(fp, 0AX);
  INC(linecount);
  ch := LoutIO.Get(in);
  WHILE ch # eof DO
    LoutIO.Char(fp, CHR(ch));
    IF ch = 0DH THEN
      ch := LoutIO.Get(in);
      IF ch # 0AH THEN LoutIO.Unget(in, ch) END;
      INC(linecount)
    ELSIF ch = 0AH THEN
      ch := LoutIO.Get(in);
      IF ch # 0DH THEN LoutIO.Unget(in, ch) END;
      INC(linecount)
    END;
    ch := LoutIO.Get(in)
  END;
  IF y.filterUseBegin THEN
    LoutIO.String(fp, K.end); LoutIO.String(fp, " ");
    name := S.SymName(y.filterActual); LoutIO.String(fp, name^)
  ELSE LoutIO.String(fp, K.rbr)
  END;
  ok := LoutIO.Close(in)
END Write;

(* FilterScavenge(all): removes the files louti<n> that no filtered
   object needs any more, or, if all, every one left *)
PROCEDURE Scavenge(all: BOOLEAN);
  VAR y, link, next: Node; ok: BOOLEAN;
BEGIN
  link := L.Down(active);
  WHILE link # active DO
    y := L.Child(link);
    next := L.NextDown(link);
    IF all OR (L.Up(y) = L.LastUp(y)) THEN
      ok := LoutLibc.Remove(y(N.Word).text^);
      L.DisposeChild(link)
    END;
    link := next
  END
END Scavenge;

BEGIN
  H.FilterCreate := Create; H.FilterWrite := Write;
  H.FilterSetFileNames := SetFileNames; H.FilterExecute := Execute;
  H.FilterScavenge := Scavenge
END LoutFilter.
