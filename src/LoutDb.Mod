MODULE LoutDb;
(* LoutDb: databases. A database is a data file (.ld) of symbol
   invocations, each with a tag, and an index file (.li) of sorted
   lines saying where each one is. Writable databases (the cross
   reference database of a run, and an index being made from its data
   file) are written as a new index (.lix) of unsorted lines, sorted
   into the index when done. Readable ones are searched, either in
   memory or on disk (-M).

   Translated to Oberon-2 for polout from Basser Lout 3.41's z33.c
   (all of it), z45.c (ReadLines, WriteLines, SortLines, SortFile; its
   ReadOneLine is LoutIO.ReadLine) and z10.c (CrossInit and RootCross,
   which DbLoad and DbInsert need, so that the cross reference module
   of a later phase builds on them here).

   A database is a WORD, whose text is its file name without suffix;
   its children are the CROSS_SYMs of the symbols it holds, each link's
   number saying how the index refers to it, and, for a database
   declared by @Database, the ACAT of the symbols it may hold.

   Where the C keeps a field narrower than what it holds, polout does
   not: the number of a symbol (unsigned char, so a database with more
   than 255 symbols gave two of them one number), the position of an
   index's first entry (unsigned short) and the count of an index's
   lines in memory (the same field) (PLAN.md, upstream bugs). The C
   reads an index's lines into buffers of 4096 bytes and stops at a
   longer one (error 45.3); here a line has no limit, so 45.3 is never
   given. The C's ReadLines drops a last line that has no newline;
   here it is kept.

   Where an index file is damaged in ways the C does not check (a
   header line without its number or name, an entry naming a symbol
   number its header did not give), the C reads past its buffers or
   uses an unset value; polout treats such a header line as naming no
   symbol (warning 33.13) and skips such an entry.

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

IMPORT LoutDiag, LoutIO, LoutLibc, K := LoutKeywords, N := LoutNodes,
  L := LoutList, LS := LoutStrings, F := LoutFiles, S := LoutSymbols,
  Lex := LoutLex, Tidy := LoutTidy, H := LoutHooks, C := LoutCommand;

CONST
  broken = 105;
  maxBuff = 512;           (* MAX_BUFF, for 33.2's limit *)
  noTarget = 0;            (* NO_TARGET *)
  initCheckSize = 107;     (* INIT_DBCHECK_NUM *)
  header = "00";           (* the index's header lines begin so *)
  targetPrefix = "00target ";
  symbolPrefix = "00symbol ";
  indexTitle = " database index file";

TYPE
  Node = N.Node;

  (* the dbcheck table's entries: tags already inserted, each a WORD
     whose dbChecksym is its symbol and whose position is the tag's *)
  Entry = POINTER TO EntryDesc;
  EntryDesc = RECORD
    word: N.Word;
    next: Entry
  END;
  Table = POINTER TO ARRAY OF Entry;

VAR
  rootCross*: Node;   (* z10's RootCross: the CR_ROOT of all CROSS_SYMs *)
  checkTable: Table;
  checkCount: LONGINT;
  extraSeq: LONGINT;

(* Initializing *)

(* DbInit and CrossInitModule *)
PROCEDURE Init*;
BEGIN
  checkTable := NIL; checkCount := 0;
  extraSeq := 0;
  rootCross := NIL;
  H.oldCrossDb := NIL; H.newCrossDb := NIL
END Init;

(* CrossInit(sym): sym's CROSS_SYM, made and linked under rootCross *)
PROCEDURE CrossInit*(sym: Node);
  VAR cs: Node; c: N.CrossRef; s: N.Symbol;
BEGIN
  cs := L.New(N.crossSym); c := cs(N.CrossRef);
  c.targetState := noTarget; c.targetSeq := 0;
  c.gallSeq := 0; c.gallTag := NIL;
  c.gallTfile := F.noFile;
  c.symb := sym;
  s := sym(N.Symbol); s.crossSym := cs;
  IF rootCross = NIL THEN rootCross := L.New(N.crRoot) END;
  L.Link(rootCross, cs)
END CrossInit;

(* Small things *)

PROCEDURE Word(x: Node): N.Word;
BEGIN RETURN x(N.Word)
END Word;

PROCEDURE Sym(x: Node): N.Symbol;
BEGIN RETURN x(N.Symbol)
END Sym;

PROCEDURE Actual(x: Node): Node;
BEGIN RETURN x(N.Object).actual
END Actual;

PROCEDURE IsTag(x: Node): BOOLEAN;
BEGIN RETURN x(N.Symbol).isTag
END IsTag;

PROCEDURE Pos(x: Node; VAR p: LoutDiag.Pos);
BEGIN p := x(N.Item).pos
END Pos;

(* whether db holds nothing to read: the C's db_filep, which shares
   its field with db_lines, is NULL *)
PROCEDURE Empty(db: N.Word): BOOLEAN;
BEGIN RETURN (db.dbFile = NIL) & (db.dbLines = NIL)
END Empty;

(* strcmp's sign *)
PROCEDURE Compare(VAR a, b: ARRAY OF CHAR): INTEGER;
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE (a[i] = b[i]) & (a[i] # 0X) DO INC(i) END;
  IF a[i] < b[i] THEN RETURN -1
  ELSIF a[i] > b[i] THEN RETURN 1
  ELSE RETURN 0
  END
END Compare;

(* how index lines are ordered: z45's line comparison, by strcollcmp
   in the locale's collation unless -l (UseCollate), else by strcmp.

   collate: the index is the cross reference database's. The C collates
   every index, but an index is sorted in the locale of the run that
   writes it and searched in the locale of the run that reads it, and
   nothing records the first: under -M, which searches the index on
   disk, a library installed in one locale loses entries in another
   (PLAN.md, upstream bug 1). Only the cross reference database is read
   in its order (sorted galleys: indexes, reference lists), so only its
   order need follow the locale; every other index is sorted and
   searched by strcmp, which is the same in every locale. *)
PROCEDURE CompareLines(VAR a, b: ARRAY OF CHAR; collate: BOOLEAN): INTEGER;
BEGIN
  IF collate & C.useCollate THEN RETURN LoutLibc.CollateLines(a, b)
  ELSE RETURN Compare(a, b)
  END
END CompareLines;

(* TabbedStringLessEqual(a, b) *)
PROCEDURE LessEqual(VAR a, b: ARRAY OF CHAR; collate: BOOLEAN): BOOLEAN;
BEGIN RETURN CompareLines(a, b, collate) <= 0
END LessEqual;

(* whether line's text before its first tab is key: sscanf's "%[^\t]"
   compared with key, which is never empty *)
PROCEDURE KeyIs(VAR line: ARRAY OF CHAR; key: ARRAY OF CHAR): BOOLEAN;
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE (line[i] # 0X) & (line[i] # 09X) & (line[i] = key[i]) DO INC(i) END;
  RETURN (key[i] = 0X) & ((line[i] = 0X) OR (line[i] = 09X))
END KeyIs;

(* Reading an index entry, as the C's sscanf does *)

PROCEDURE IsSpace(c: CHAR): BOOLEAN;
BEGIN RETURN (c = " ") OR (c >= 09X) & (c <= 0DX)
END IsSpace;

(* white space skipped, as a directive "\t" or a conversion does *)
PROCEDURE SkipSpace(VAR s: ARRAY OF CHAR; VAR i: LONGINT);
BEGIN
  WHILE IsSpace(s[i]) DO INC(i) END
END SkipSpace;

(* "%[^\t]" (stops "\t") or "%[^\n\f]" (stops "\n\f"): one or more
   bytes up to a stop, into res (NIL to skip them); FALSE if none *)
PROCEDURE Field(VAR s: ARRAY OF CHAR; VAR i: LONGINT; stops: ARRAY OF CHAR;
                keep: BOOLEAN; VAR res: LS.String): BOOLEAN;
  VAR b: LS.Buffer; j: INTEGER; stop: BOOLEAN; start: LONGINT;
BEGIN
  LS.Clear(b); start := i;
  LOOP
    IF s[i] = 0X THEN EXIT END;
    j := 0; stop := FALSE;
    WHILE stops[j] # 0X DO
      IF s[i] = stops[j] THEN stop := TRUE END;
      INC(j)
    END;
    IF stop THEN EXIT END;
    IF keep THEN LS.Char(b, s[i]) END;
    INC(i)
  END;
  (* a skipped field is not kept, so its length is counted in s *)
  IF keep & (i > start) THEN res := LS.Result(b) END;
  RETURN i > start
END Field;

(* "%ld" or "%d": white space, a sign, decimal digits *)
PROCEDURE Number(VAR s: ARRAY OF CHAR; VAR i: LONGINT; VAR n: LONGINT): BOOLEAN;
  VAR neg: BOOLEAN; any: BOOLEAN;
BEGIN
  SkipSpace(s, i);
  neg := FALSE;
  IF (s[i] = "-") OR (s[i] = "+") THEN neg := s[i] = "-"; INC(i) END;
  n := 0; any := FALSE;
  WHILE (s[i] >= "0") & (s[i] <= "9") DO
    n := n * 10 + (ORD(s[i]) - ORD("0")); INC(i); any := TRUE
  END;
  IF neg THEN n := -n END;
  RETURN any
END Number;

(* "%[^\t]\t%[^\t]\t%*[^\t]\t%ld\t%d\t%[^\n\f]" from s[i]: what follows
   an entry's key: its sequence string, an extra field (the order of
   insertion, which keeps the sort stable), the position and line of
   the object, and its file. Stops where sscanf would, leaving the rest
   as they were *)
PROCEDURE ParseEntry(VAR s: ARRAY OF CHAR; i: LONGINT; VAR seq: LS.String;
                VAR dfpos: LONGINT; VAR dlnum: INTEGER; VAR fname: LS.String);
  VAR skip: LS.String; n: LONGINT; endLine: ARRAY 3 OF CHAR;
BEGIN
  endLine[0] := 0AX; endLine[1] := 0CX; endLine[2] := 0X;
  SkipSpace(s, i);
  IF Field(s, i, 09X, TRUE, seq) THEN
    SkipSpace(s, i);
    IF Field(s, i, 09X, FALSE, skip) THEN
      SkipSpace(s, i);
      IF Number(s, i, dfpos) THEN
        SkipSpace(s, i);
        IF Number(s, i, n) THEN
          dlnum := SHORT(n);
          SkipSpace(s, i);
          IF Field(s, i, endLine, TRUE, fname) THEN END
        END
      END
    END
  END
END ParseEntry;

(* The dbcheck table: (sym, tag) pairs inserted with check *)

PROCEDURE Hash(tag: ARRAY OF CHAR; size: LONGINT): LONGINT;
  VAR i, h: LONGINT;
BEGIN
  h := 0; i := 0;
  WHILE tag[i] # 0X DO h := h + ORD(tag[i]); INC(i) END;
  RETURN h MOD size
END Hash;

PROCEDURE CheckRetrieve(sym: Node; tag: ARRAY OF CHAR): N.Word;
  VAR e: Entry;
BEGIN
  e := checkTable[Hash(tag, LEN(checkTable^))];
  WHILE (e # NIL) & ~((e.word.dbChecksym = sym) & LS.Equal(e.word.text^, tag)) DO
    e := e.next
  END;
  IF e = NIL THEN RETURN NIL ELSE RETURN e.word END
END CheckRetrieve;

PROCEDURE CheckInsert(w: N.Word);
  VAR old: Table; e, next: Entry; i, h: LONGINT;
BEGIN
  IF checkCount = LEN(checkTable^) - 1 THEN
    old := checkTable;
    NEW(checkTable, 2 * LEN(old^));
    FOR i := 0 TO LEN(old^) - 1 DO
      e := old[i];
      WHILE e # NIL DO
        next := e.next;
        h := Hash(e.word.text^, LEN(checkTable^));
        e.next := checkTable[h]; checkTable[h] := e;
        e := next
      END
    END
  END;
  INC(checkCount);
  NEW(e); e.word := w;
  h := Hash(w.text^, LEN(checkTable^));
  e.next := checkTable[h]; checkTable[h] := e
END CheckInsert;

(* Symbols and their numbers *)

(* SymToNum(db, sym, num, gall): the number db's index knows sym by,
   given it if sym is new to db; gall says sym is the target of galleys
   kept in db *)
PROCEDURE SymToNum(db, sym: Node; gall: BOOLEAN): INTEGER;
  VAR link, yy: Node; count: INTEGER; lk: N.Link; s: N.Symbol;
BEGIN
  count := 0;
  link := L.Down(db);
  LOOP
    IF link = db THEN EXIT END;
    yy := L.Child(link);
    ASSERT((yy.kind = N.crossSym) OR (yy.kind = N.acat), broken);
    IF yy.kind = N.crossSym THEN
      IF yy(N.CrossRef).symb = sym THEN EXIT END;
      lk := link(N.Link);
      IF lk.number > count THEN count := lk.number END
    END;
    link := L.NextDown(link)
  END;
  s := Sym(sym);
  IF link = db THEN
    IF s.crossSym = NIL THEN CrossInit(sym) END;
    L.Link(db, s.crossSym);
    link := L.LastDown(db);
    lk := link(N.Link);
    lk.number := count + 1;
    lk.dbTarg := FALSE
  END;
  lk := link(N.Link);
  IF gall THEN
    lk.dbTarg := TRUE; s.isExternTarget := TRUE; s.usesExternTarget := TRUE
  END;
  RETURN lk.number
END SymToNum;

(* NumToSym(db, num): the symbol db's index knows by num, or NIL *)
PROCEDURE NumToSym(db: Node; num: LONGINT): Node;
  VAR link, y: Node;
BEGIN
  link := L.Down(db);
  WHILE link # db DO
    y := L.Child(link);
    IF (y.kind = N.crossSym) & (link(N.Link).number = num) THEN
      RETURN y(N.CrossRef).symb
    END;
    link := L.NextDown(link)
  END;
  RETURN NIL
END NumToSym;

(* Lines (z45) *)

(* ReadLines(fp, first): the lines of fp from where it is, after first
   if that is not NIL, without their ends; n says how many *)
PROCEDURE ReadLines(fp: LoutIO.File; first: LS.String; VAR n: LONGINT): N.Lines;
  VAR lines, old: N.Lines; b: LS.Buffer; i: LONGINT;
BEGIN
  NEW(lines, 2000); n := 0;
  IF first # NIL THEN lines[0] := LS.New(first^); n := 1 END;
  WHILE LoutIO.ReadLine(fp, b) DO
    IF n = LEN(lines^) THEN
      old := lines; NEW(lines, 2 * LEN(old^));
      FOR i := 0 TO n - 1 DO lines[i] := old[i] END
    END;
    lines[n] := LS.Result(b); INC(n)
  END;
  RETURN lines
END ReadLines;

(* WriteLines(fp, lines, n) *)
PROCEDURE WriteLines(fp: LoutIO.File; lines: N.Lines; n: LONGINT);
  VAR i: LONGINT;
BEGIN
  FOR i := 0 TO n - 1 DO LoutIO.String(fp, lines[i]^); LoutIO.Ln(fp) END
END WriteLines;

(* SortLines(lines, n): lines[0..n-1] sorted. The C uses qsort; lines
   that compare equal are equal byte for byte (strcollcmp falls back on
   strcmp), so any sort gives the same result. A merge sort. collate:
   as CompareLines's. *)
PROCEDURE SortLines(lines: N.Lines; n: LONGINT; collate: BOOLEAN);
  VAR tmp: N.Lines;

  PROCEDURE Sort(lo, hi: LONGINT);  (* lines[lo..hi-1] *)
    VAR mid, i, j, k: LONGINT;
  BEGIN
    IF hi - lo > 1 THEN
      mid := (lo + hi) DIV 2;
      Sort(lo, mid); Sort(mid, hi);
      i := lo; j := mid; k := lo;
      WHILE (i < mid) & (j < hi) DO
        IF CompareLines(lines[j]^, lines[i]^, collate) < 0 THEN
          tmp[k] := lines[j]; INC(j)
        ELSE tmp[k] := lines[i]; INC(i)
        END;
        INC(k)
      END;
      WHILE i < mid DO tmp[k] := lines[i]; INC(i); INC(k) END;
      WHILE j < hi DO tmp[k] := lines[j]; INC(j); INC(k) END;
      FOR k := lo TO hi - 1 DO lines[k] := tmp[k] END
    END
  END Sort;

BEGIN
  IF n > 1 THEN NEW(tmp, n); Sort(0, n) END
END SortLines;

(* SortFile(infile, outfile): the lines of infile, sorted, written to
   outfile; collate: as CompareLines's *)
PROCEDURE SortFile(infile, outfile: ARRAY OF CHAR; collate: BOOLEAN);
  VAR in, out: LoutIO.File; lines: N.Lines; n: LONGINT; ok: BOOLEAN;
BEGIN
  in := LoutIO.Open(infile, "r");
  IF in = NIL THEN
    LoutDiag.Begin(45, 5, "cannot open index file %s for reading",
      LoutDiag.fatal, LoutDiag.none);
    LoutDiag.S(outfile); LoutDiag.End
  END;
  out := LoutIO.Open(outfile, "w");
  IF out = NIL THEN
    LoutDiag.Begin(45, 6, "cannot open index file %s for writing",
      LoutDiag.fatal, LoutDiag.none);
    LoutDiag.S(outfile); LoutDiag.End
  END;
  lines := ReadLines(in, NIL, n);
  SortLines(lines, n, collate);
  ok := LoutIO.Close(in);
  WriteLines(out, lines, n);
  ok := LoutIO.Close(out)
END SortFile;

(* Writable databases *)

(* DbCreate(x): a new writable database, x, whose text is its stem *)
PROCEDURE DbCreate*(x: Node): Node;
  VAR db: N.Word;
BEGIN
  ASSERT(N.IsWord(x.kind), broken);
  db := Word(x);
  db.reading := FALSE; db.dbFile := NIL; db.dbLines := NIL;
  RETURN db
END DbCreate;

(* DbInsert(db, gall, sym, tag, tagPos, seq, dfnum, dfpos, dlnum,
   check): an entry of writable database db, whose key is gall (a
   galley's entry), sym and tag (from tagPos), ordered among equal keys
   by seq, saying that the object is in file dfnum (noFile: db's own
   data file) at dfpos, line dlnum. With check, a (sym, tag) inserted
   with check before is warned of. *)
PROCEDURE DbInsert*(dbn: Node; gall: BOOLEAN; sym: Node; tag: ARRAY OF CHAR;
                    tagPos: LoutDiag.Pos; seq: ARRAY OF CHAR; dfnum: INTEGER;
                    dfpos: LONGINT; dlnum: INTEGER; check: BOOLEAN);
  VAR db, chk: N.Word; b: LS.Buffer; fname: LS.String; symnum: INTEGER;
    i: LONGINT;
BEGIN
  ASSERT(N.IsWord(dbn.kind), broken);
  ASSERT(tag[0] # 0X, broken);
  ASSERT(seq[0] # 0X, broken);
  db := Word(dbn);
  ASSERT(~db.reading, broken);

  IF check THEN
    IF checkTable = NIL THEN NEW(checkTable, initCheckSize) END;
    chk := CheckRetrieve(sym, tag);
    IF chk = NIL THEN
      chk := L.MakeWord(N.word, tag, tagPos);
      chk.dbChecksym := sym;
      CheckInsert(chk)
    ELSIF chk.pos.file > 0 THEN
      LoutDiag.Begin(33, 4, "cross reference %s&&%s used previously, at%s",
        LoutDiag.warn, tagPos);
      fname := S.SymName(sym); LoutDiag.S(fname^); LoutDiag.S(tag);
      LS.Clear(b); F.FilePos(b, chk.pos); fname := LS.Result(b);
      LoutDiag.S(fname^); LoutDiag.End
    ELSE
      LoutDiag.Begin(33, 5, "cross reference %s&&%s used previously",
        LoutDiag.warn, tagPos);
      fname := S.SymName(sym); LoutDiag.S(fname^); LoutDiag.S(tag);
      LoutDiag.End
    END
  END;

  IF db.dbFile = NIL THEN
    IF LS.Length(db.text^) + LS.Length(F.newIndexSuffix) >= maxBuff THEN
      LoutDiag.Begin(33, 2, "database file name %s%s is too long",
        LoutDiag.fatal, LoutDiag.none);
      LoutDiag.S(db.text^); LoutDiag.S(F.newIndexSuffix); LoutDiag.End
    END;
    LS.Clear(b); LS.Append(b, db.text^); LS.Append(b, F.newIndexSuffix);
    db.dbFile := LoutIO.Open(b.s^, "w");
    IF db.dbFile = NIL THEN
      LoutDiag.Begin(33, 3, "cannot write to database file %s",
        LoutDiag.fatal, db.pos);
      LoutDiag.S(b.s^); LoutDiag.End
    END
  END;

  (* the data file's name without its suffix, or "." for db's own *)
  LS.Clear(b);
  IF dfnum # F.noFile THEN
    fname := F.FileName(dfnum);
    LS.Append(b, fname^);
    i := b.len - LS.Length(F.dataSuffix);
    IF i < 0 THEN i := 0 END;
    LS.Truncate(b, i)
  ELSE LS.Char(b, ".")
  END;
  fname := LS.Result(b);
  symnum := SymToNum(db, sym, gall);
  LS.Clear(b);
  IF gall THEN LS.Char(b, "0") END;
  LS.Int(b, symnum); LS.Char(b, "&"); LS.Append(b, tag); LS.Char(b, 09X);
  LS.Append(b, seq); LS.Char(b, 09X);
  INC(extraSeq); LS.FiveInt(b, extraSeq); LS.Char(b, 09X);
  LS.Int(b, dfpos); LS.Char(b, 09X);
  LS.Int(b, dlnum); LS.Char(b, 09X);
  LS.Append(b, fname^);
  LoutIO.String(db.dbFile, b.s^); LoutIO.Ln(db.dbFile)
END DbInsert;

(* DbConvert(db, fullName): writable database db made readable, its
   index written and sorted, and db disposed. fullName: the index names
   its symbols by their full path names, as only the cross reference
   database's does, so it is sorted in the locale's collation
   (CompareLines). *)
PROCEDURE DbConvert*(dbn: Node; fullName: BOOLEAN);
  VAR db: N.Word; old, new: LS.Buffer; link, y: Node; lk: N.Link;
    name: LS.String; ok: BOOLEAN;
BEGIN
  db := Word(dbn);
  ASSERT(~db.reading, broken);
  LS.Clear(new); LS.Append(new, db.text^); LS.Append(new, F.indexSuffix);
  LS.Clear(old); LS.Append(old, db.text^); LS.Append(old, F.newIndexSuffix);
  IF db.dbFile # NIL THEN
    (* the version line is polout's own, where the C's names Basser
       Lout's (PLAN.md, decision 6); it sorts first in either *)
    LoutIO.String(db.dbFile, "00 "); LoutIO.String(db.dbFile, C.Version);
    LoutIO.String(db.dbFile, indexTitle); LoutIO.Ln(db.dbFile);
    link := L.Down(db);
    WHILE link # db DO
      y := L.Child(link);
      ASSERT((y.kind = N.crossSym) OR (y.kind = N.acat), broken);
      IF y.kind = N.crossSym THEN
        lk := link(N.Link);
        IF lk.dbTarg THEN LoutIO.String(db.dbFile, targetPrefix)
        ELSE LoutIO.String(db.dbFile, symbolPrefix)
        END;
        IF fullName THEN name := S.FullSymName(y(N.CrossRef).symb, " ")
        ELSE name := S.SymName(y(N.CrossRef).symb)
        END;
        LS.Clear(new); LS.Int(new, lk.number); LS.Char(new, " ");
        LS.Append(new, name^);
        LoutIO.String(db.dbFile, new.s^); LoutIO.Ln(db.dbFile)
      END;
      link := L.NextDown(link)
    END;
    ok := LoutIO.Close(db.dbFile); db.dbFile := NIL;
    LS.Clear(new); LS.Append(new, db.text^); LS.Append(new, F.indexSuffix);
    SortFile(old.s^, new.s^, fullName)
  ELSE ok := LoutLibc.Remove(new.s^)
  END;
  ok := LoutLibc.Remove(old.s^);
  L.DeleteNode(db)
END DbConvert;

(* Readable databases *)

(* DbClose(db): db's index closed, if it is read from its file *)
PROCEDURE DbClose*(dbn: Node);
  VAR db: N.Word; ok: BOOLEAN;
BEGIN
  IF dbn # NIL THEN
    db := Word(dbn);
    IF ~db.inMemory & (db.dbFile # NIL) THEN
      ok := LoutIO.Close(db.dbFile); db.dbFile := NIL
    END
  END
END DbClose;

(* whether line, an index's first, names this version: the C's
   StringBeginsWith(&line[3], LOUT_VERSION) *)
PROCEDURE Current(VAR line: ARRAY OF CHAR): BOOLEAN;
  VAR i: LONGINT;
BEGIN
  IF LS.Length(line) < 3 THEN RETURN FALSE END;
  i := 0;
  WHILE (C.Version[i] # 0X) & (line[i + 3] = C.Version[i]) DO INC(i) END;
  RETURN C.Version[i] = 0X
END Current;

(* name without its last n bytes *)
PROCEDURE Stem(name: ARRAY OF CHAR; n: LONGINT): LS.String;
  VAR b: LS.Buffer; i: LONGINT;
BEGIN
  LS.Clear(b); LS.Append(b, name);
  i := b.len - n;
  ASSERT(i > 0, broken);
  LS.Truncate(b, i);
  RETURN LS.Result(b)
END Stem;

(* the index of database stem made from its data file, as DbLoad does
   when there is no index, or none of this version *)
PROCEDURE MakeIndex(stem: N.Word; fpath: INTEGER; symbs: Node);
  VAR db, t, res, tag, par, y, link: Node; tw: N.Word; dfnum: INTEGER;
    dfpos: LONGINT; dlnum: INTEGER; fname, name: LS.String;
    p: LoutDiag.Pos;
BEGIN
  db := NIL;
  dfnum := F.DefineFile(stem.text^, F.dataSuffix, stem.pos,
    F.databaseFile, fpath);
  dfpos := 0;
  Lex.Push(dfnum, 0, F.databaseFile, 1, FALSE);
  t := Lex.GetToken();
  dlnum := SHORT(t(N.Item).pos.line);
  WHILE t.kind = N.lbr DO
    res := H.parse(t, S.startSym, FALSE, FALSE);
    IF (t # NIL) OR (res.kind # N.closure) THEN
      Pos(res, p);
      LoutDiag.Begin(33, 6, "syntax error in database file %s",
        LoutDiag.fatal, p);
      fname := F.FileName(dfnum); LoutDiag.S(fname^); LoutDiag.End
    END;
    ASSERT(symbs # NIL, broken);
    link := L.Down(symbs);
    LOOP
      IF link = symbs THEN EXIT END;
      y := L.Child(link);
      IF (y.kind = N.closure) & (Actual(y) = Actual(res)) THEN EXIT END;
      link := L.NextDown(link)
    END;
    IF link = symbs THEN
      Pos(res, p);
      LoutDiag.Begin(33, 7, "%s found in database but not declared in %s line",
        LoutDiag.fatal, p);
      name := S.SymName(Actual(res)); LoutDiag.S(name^);
      LoutDiag.S(K.database); LoutDiag.End
    END;
    tag := NIL;
    link := L.Down(res);
    WHILE (tag = NIL) & (link # res) DO
      par := L.Child(link);
      IF (par.kind = N.par) & IsTag(Actual(par)) & (L.Down(par) # par) THEN
        tag := L.Child(L.Down(par))
      END;
      link := L.NextDown(link)
    END;
    Pos(res, p);
    IF tag = NIL THEN
      LoutDiag.Begin(33, 8, "database symbol %s has no tag", LoutDiag.fatal, p);
      name := S.SymName(Actual(res)); LoutDiag.S(name^); LoutDiag.End
    END;
    tag := Tidy.ReplaceWithTidy(tag, Tidy.wordTidy);
    IF ~N.IsWord(tag.kind) THEN
      LoutDiag.Error(33, 9, "database symbol tag is not a simple word",
        LoutDiag.fatal, p)
    END;
    tw := Word(tag);
    IF tw.text[0] = 0X THEN
      LoutDiag.Error(33, 10, "database symbol tag is an empty word",
        LoutDiag.fatal, p)
    END;
    IF db = NIL THEN
      fname := F.FileName(dfnum);
      name := Stem(fname^, LS.Length(F.indexSuffix));
      db := DbCreate(L.MakeWord(N.word, name^, stem.pos))
    END;
    DbInsert(db, FALSE, Actual(res), tw.text^, tw.pos, "0", F.noFile,
      dfpos, dlnum, TRUE);
    L.DisposeObject(res);
    dfpos := Lex.NextTokenPos();
    t := Lex.GetToken();
    dlnum := SHORT(t(N.Item).pos.line)
  END;
  IF t.kind # N.end THEN
    Pos(t, p);
    LoutDiag.Begin(33, 11, "%s or end of file expected here", LoutDiag.fatal, p);
    LoutDiag.S(K.lbr); LoutDiag.End
  END;
  Lex.Pop;
  IF db = NIL THEN
    fname := F.FileName(dfnum);
    name := Stem(fname^, LS.Length(F.indexSuffix));
    db := DbCreate(L.MakeWord(N.word, name^, stem.pos))
  END;
  DbConvert(db, FALSE)
END MakeIndex;

(* DbLoad(stem, fpath, create, symbs, inMem): the database whose index
   is stem's text plus ".li", on search path fpath, opened for reading;
   made from its data file (".ld") first if it is not there and create
   is set. symbs: an ACAT of the CLOSUREs of the symbols it may hold, or
   NIL for any (whose index then names them by their full names). inMem:
   its index is read into memory, rather than searched on disk. *)
PROCEDURE DbLoad*(stemn: Node; fpath: INTEGER; create: BOOLEAN; symbs: Node;
                  inMem: BOOLEAN): Node;
  VAR stem, db: N.Word; fp: LoutIO.File; indexFnum, i, count, k: INTEGER;
    lnum, leftp, num, n: LONGINT; line: LS.Buffer; status, gall, ok: BOOLEAN;
    sym, link, y: Node; fname, name, first: LS.String; symName: LS.Buffer;
    lk: N.Link; s: N.Symbol; b: LS.Buffer;
BEGIN
  stem := Word(stemn);

  (* the index, if it is there and of this version *)
  indexFnum := F.DefineFile(stem.text^, F.indexSuffix, stem.pos,
    F.indexFile, fpath);
  fp := F.OpenFile(indexFnum, create, FALSE);
  IF fp # NIL THEN
    IF ~LoutIO.ReadLine(fp, line) OR ~Current(line.s^) THEN
      (* out of date: as if it were not there. The C leaves it open. *)
      ok := LoutIO.Close(fp); fp := NIL;
      fname := F.FileName(indexFnum); ok := LoutLibc.Remove(fname^)
    END
  END;

  IF (fp = NIL) & create THEN
    MakeIndex(stem, fpath, symbs);
    fp := F.OpenFile(indexFnum, FALSE, FALSE);
    IF (fp = NIL) OR ~LoutIO.ReadLine(fp, line) OR ~Current(line.s^) THEN
      LoutDiag.Begin(33, 12, "cannot open database file %s",
        LoutDiag.fatal, stem.pos);
      fname := F.FileName(indexFnum); LoutDiag.S(fname^); LoutDiag.End
    END
  END;

  (* the database *)
  fname := F.FileName(indexFnum);
  name := Stem(fname^, LS.Length(F.indexSuffix));
  db := L.MakeWord(N.word, name^, stem.pos);
  db.reading := TRUE;
  db.inMemory := inMem;
  (* only the cross reference database is loaded for any symbol, and
     only it is collated (CompareLines) *)
  db.collated := symbs = NIL;
  db.dbFile := NIL; db.dbLines := NIL; db.dbLinesLen := 0;
  IF symbs # NIL THEN
    ASSERT(symbs.kind = N.acat, broken);
    L.Link(db, symbs)
  END;
  IF fp = NIL THEN RETURN db END;

  (* the header lines, which say what symbols it holds *)
  leftp := 0; lnum := 1;
  LOOP
    status := LoutIO.ReadLine(fp, line);
    IF ~status OR (line.len < 2) OR (line.s[0] # "0") OR (line.s[1] # "0") THEN
      EXIT
    END;
    INC(lnum);
    leftp := LoutIO.Tell(fp);
    gall := LS.BeginsWith(line.s^, targetPrefix);
    (* sscanf's "00target %d" or "00symbol %d" *)
    i := 9;
    IF ~(gall OR LS.BeginsWith(line.s^, symbolPrefix)) OR (line.len <= 9) THEN
      sym := NIL                               (* damaged: no number *)
    ELSE
      n := 9;
      IF ~Number(line.s^, n, num) THEN sym := NIL ELSE sym := S.startSym END
    END;
    IF sym # NIL THEN
      WHILE (line.s[i] # " ") & (line.s[i] # 0X) DO INC(i) END;
      IF symbs = NIL THEN
        (* any symbol: its full name, each part looked up in the last *)
        count := 0;
        WHILE (sym # NIL) & (line.s[i] # 0X) DO
          S.PushScope(sym, FALSE, FALSE); INC(count);
          (* sscanf's "%s" from line[i+1] *)
          LS.Clear(symName); INC(i);
          WHILE IsSpace(line.s[i]) DO INC(i) END;
          WHILE (line.s[i] # 0X) & ~IsSpace(line.s[i]) DO
            LS.Char(symName, line.s[i]); INC(i)
          END;
          IF symName.len = 0 THEN sym := NIL
          ELSE sym := S.SearchSym(symName.s^, 0, symName.len)
          END
        END;
        FOR k := 1 TO count DO S.PopScope END
      ELSE
        (* one of symbs: its own name *)
        sym := NIL;
        LS.Clear(symName);
        IF line.s[i] # 0X THEN
          INC(i);
          WHILE IsSpace(line.s[i]) DO INC(i) END;
          WHILE (line.s[i] # 0X) & ~IsSpace(line.s[i]) DO
            LS.Char(symName, line.s[i]); INC(i)
          END
        END;
        link := L.Down(symbs);
        WHILE (sym = NIL) & (link # symbs) DO
          y := L.Child(link);
          ASSERT(y.kind = N.closure, broken);
          name := S.SymName(Actual(y));
          IF LS.Equal(symName.s^, name^) THEN sym := Actual(y) END;
          link := L.NextDown(link)
        END
      END
    END;
    IF (sym # NIL) & (sym # S.startSym) THEN
      s := Sym(sym);
      IF s.crossSym = NIL THEN CrossInit(sym) END;
      L.Link(db, s.crossSym);
      link := L.LastDown(db); lk := link(N.Link);
      lk.number := SHORT(num); lk.dbTarg := gall;
      IF gall THEN s.isExternTarget := TRUE; s.usesExternTarget := TRUE END
    ELSE
      LoutDiag.Begin(33, 13, "undefined symbol in database file %s (line %d)",
        LoutDiag.warn, db.pos);
      LoutDiag.S(fname^); LoutDiag.I(lnum); LoutDiag.End;
      ok := LoutIO.Close(fp);
      db.inMemory := FALSE;
      RETURN db                (* and so empty *)
    END
  END;

  IF db.inMemory THEN
    (* the entries, sorted; the C leaves the file open *)
    IF status THEN
      first := LS.Result(line);
      db.dbLines := ReadLines(fp, first, n);
      db.dbLinesLen := n;
      SortLines(db.dbLines, n, db.collated)
    END;
    ok := LoutIO.Close(fp)
  ELSE
    db.dbFile := fp; db.leftPos := leftp
  END;
  RETURN db
END DbLoad;

(* SearchFile(fp, left, right, key, line): whether the index fp, sorted,
   has between left (the start of a line) and right (the end of one) a
   line whose key is key: the first such, by binary search, in line.
   collate: as CompareLines's, as fp was sorted. *)
PROCEDURE SearchFile(fp: LoutIO.File; left, right: LONGINT;
                     key: ARRAY OF CHAR; collate: BOOLEAN;
                     VAR line: LS.Buffer): BOOLEAN;
  VAR l, r, mid, midEnd: LONGINT; ch: INTEGER; ok: BOOLEAN;
BEGIN
  l := left; r := right;
  WHILE l <= r DO
    (* the first key >= key is in fp[l..r+1]; l is a line's start (or
       0) and fp[r] a line's end *)
    mid := (l + r) DIV 2;
    ok := LoutIO.Seek(fp, mid, LoutIO.fromStart);
    (* to the start of the next line. The C loops for ever at the end of
       a file whose last line has no end *)
    REPEAT INC(mid); ch := LoutIO.Get(fp)
    UNTIL (ch = 0DH) OR (ch = 0AH) OR (ch = LoutIO.eof);
    IF ch = 0DH THEN
      ch := LoutIO.Get(fp);
      IF ch # 0AH THEN LoutIO.Unget(fp, ch) ELSE INC(mid) END
    ELSIF ch = 0AH THEN
      ch := LoutIO.Get(fp);
      IF ch # 0DH THEN LoutIO.Unget(fp, ch) ELSE INC(mid) END
    END;
    IF (mid >= r + 1) OR (ch = LoutIO.eof) THEN
      mid := l; ok := LoutIO.Seek(fp, mid, LoutIO.fromStart)
    END;
    ok := LoutIO.ReadLine(fp, line);
    midEnd := LoutIO.Tell(fp) - 1;
    IF LessEqual(key, line.s^, collate) THEN r := mid - 1
    ELSE l := midEnd + 1
    END
  END;
  IF l < right THEN
    ok := LoutIO.Seek(fp, l, LoutIO.fromStart);
    ok := LoutIO.ReadLine(fp, line);
    RETURN KeyIs(line.s^, key)
  ELSE RETURN FALSE
  END
END SearchFile;

(* SearchLines(lines, left, right, key, lnum): whether lines[left..right],
   sorted, has a line whose key is key: the first such is lines[lnum].
   collate: as CompareLines's, as lines were sorted. *)
PROCEDURE SearchLines(lines: N.Lines; left, right: LONGINT;
                      key: ARRAY OF CHAR; collate: BOOLEAN;
                      VAR lnum: LONGINT): BOOLEAN;
  VAR l, r, mid: LONGINT;
BEGIN
  IF right < left THEN RETURN FALSE END;
  l := left; r := right - 1;
  WHILE l <= r DO
    mid := (l + r) DIV 2;
    IF LessEqual(key, lines[mid]^, collate) THEN r := mid - 1
    ELSE l := mid + 1
    END
  END;
  IF KeyIs(lines[l]^, key) THEN lnum := l; RETURN TRUE
  ELSE RETURN FALSE
  END
END SearchLines;

(* the number of the data file an entry names: "." for db's own,
   defined if no file has defined it (as only the cross reference
   database's can be) *)
PROCEDURE DataFile(db: N.Word; fname: LS.String): INTEGER;
  VAR f: INTEGER;
BEGIN
  IF LS.Equal(fname^, ".") THEN fname := db.text END;
  f := F.FileNum(fname^, F.dataSuffix);
  IF f = F.noFile THEN
    f := F.DefineFile(fname^, F.dataSuffix, db.pos, F.databaseFile,
      F.sourcePath)
  END;
  RETURN f
END DataFile;

(* DbRetrieve(db, gall, sym, tag, seq, dfnum, dfpos, dlnum, cont):
   whether db has an entry for gall, sym and tag; if so the first one's
   sequence string, file, position and line, and in cont where
   DbRetrieveNext goes on from *)
PROCEDURE DbRetrieve*(dbn: Node; gall: BOOLEAN; sym: Node; tag: ARRAY OF CHAR;
                      VAR seq: LS.String; VAR dfnum: INTEGER;
                      VAR dfpos: LONGINT; VAR dlnum: INTEGER;
                      VAR cont: LONGINT): BOOLEAN;
  VAR db: N.Word; key, line: LS.Buffer; lnum: LONGINT; fname: LS.String;
    ok: BOOLEAN;
BEGIN
  db := Word(dbn);
  IF ~db.reading OR Empty(db) THEN RETURN FALSE END;

  LS.Clear(key);
  IF gall THEN LS.Char(key, "0") END;
  LS.Int(key, SymToNum(db, sym, FALSE)); LS.Char(key, "&"); LS.Append(key, tag);
  (* an entry without its file leaves the C's buffer holding the key *)
  fname := LS.New(key.s^);

  IF db.inMemory THEN
    IF ~SearchLines(db.dbLines, 0, db.dbLinesLen - 1, key.s^, db.collated,
        lnum) THEN
      RETURN FALSE
    END;
    ParseEntry(db.dbLines[lnum]^, key.len, seq, dfpos, dlnum, fname);
    cont := lnum + 1
  ELSE
    ok := LoutIO.Seek(db.dbFile, 0, LoutIO.fromEnd);
    IF ~SearchFile(db.dbFile, db.leftPos, LoutIO.Tell(db.dbFile) - 1,
        key.s^, db.collated, line) THEN
      RETURN FALSE
    END;
    ParseEntry(line.s^, key.len, seq, dfpos, dlnum, fname);
    cont := LoutIO.Tell(db.dbFile)
  END;
  dfnum := DataFile(db, fname);
  RETURN TRUE
END DbRetrieve;

(* an entry from its start: sscanf's "%d&%[^\t]" and then ParseEntry's;
   FALSE if it has no number and "&" *)
PROCEDURE ParseNext(VAR s: ARRAY OF CHAR; VAR gall: BOOLEAN;
                    VAR symnum: LONGINT; VAR tag, seq: LS.String;
                    VAR dfpos: LONGINT; VAR dlnum: INTEGER;
                    VAR fname: LS.String): BOOLEAN;
  VAR i: LONGINT; t: LS.String;
BEGIN
  gall := s[0] = "0";
  IF gall THEN i := 1 ELSE i := 0 END;
  IF ~Number(s, i, symnum) OR (s[i] # "&") THEN RETURN FALSE END;
  INC(i);
  IF Field(s, i, 09X, TRUE, t) THEN
    tag := t;
    ParseEntry(s, i, seq, dfpos, dlnum, fname)
  END;
  RETURN TRUE
END ParseNext;

(* DbRetrieveNext(db, gall, sym, tag, seq, dfnum, dfpos, dlnum, cont):
   the entry of db at cont (0: the first), and cont moved past it;
   FALSE if there is none. An entry whose symbol db's index does not
   give, where the C goes wrong, is skipped. *)
PROCEDURE DbRetrieveNext*(dbn: Node; VAR gall: BOOLEAN; VAR sym: Node;
                          VAR tag, seq: LS.String; VAR dfnum: INTEGER;
                          VAR dfpos: LONGINT; VAR dlnum: INTEGER;
                          VAR cont: LONGINT): BOOLEAN;
  VAR db: N.Word; line: LS.Buffer; symnum, pos: LONGINT; fname: LS.String;
    ok: BOOLEAN;
BEGIN
  db := Word(dbn);
  ASSERT(db.reading, broken);
  IF Empty(db) THEN RETURN FALSE END;
  LOOP
    fname := LS.New(".");
    IF db.inMemory THEN
      IF cont >= db.dbLinesLen THEN RETURN FALSE END;
      ok := ParseNext(db.dbLines[cont]^, gall, symnum, tag, seq, dfpos,
        dlnum, fname);
      INC(cont)
    ELSE
      IF cont = 0 THEN pos := db.leftPos ELSE pos := cont END;
      ok := LoutIO.Seek(db.dbFile, pos, LoutIO.fromStart);
      IF ~LoutIO.ReadLine(db.dbFile, line) THEN RETURN FALSE END;
      ok := ParseNext(line.s^, gall, symnum, tag, seq, dfpos, dlnum, fname);
      cont := LoutIO.Tell(db.dbFile)
    END;
    IF ok THEN sym := NumToSym(db, symnum) END;
    IF ok & (sym # NIL) THEN EXIT END
  END;
  dfnum := DataFile(db, fname);
  RETURN TRUE
END DbRetrieveNext;

BEGIN
  H.DbCreate := DbCreate; H.DbLoad := DbLoad; H.DbRetrieve := DbRetrieve
END LoutDb.
