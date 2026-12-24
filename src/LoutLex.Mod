MODULE LoutLex;
(* LoutLex: the lexical analyser. It reads the source, include,
   database and filter files a block at a time and makes tokens of
   them, looking each name up in the symbol table, expanding macros
   and opening @Include files as it meets them.

   The files being read are a stack: an @Include, a database read or a
   filter's output is pushed over the file that asked for it, and
   popped at its end (an @Include's) or by its reader. Each has its own
   buffer. The C keeps the one being read in static variables and
   copies them to and from its stack; here they are a record, and cur
   is the one being read. A file is read a block of bufferSize
   characters at a time, into the buffer from buf on; the part of a
   line cut off at a block's end is copied to before buf first, so a
   line is always whole in the buffer. Positions in the buffer are
   indices, where the C has pointers.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z02.c
   (LexInit, LexPush, LexPop, LexNextTokenPos, srcnext, LexGetToken,
   LexScanVerbatim and BuildLines; LexLegalName and the character
   table are in LoutChars):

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

IMPORT LoutDiag, LoutIO, LS := LoutStrings, K := LoutKeywords,
  N := LoutNodes, L := LoutList, Ch := LoutChars, F := LoutFiles,
  S := LoutSymbols, T := LoutTokens, Tidy := LoutTidy, H := LoutHooks,
  Utf8;

CONST
  bufferSize = 8192;   (* a block read *)
  maxLexStack = 20;    (* files open at once *)
  (* Room before buf for the part of a line cut off at a block's end.
     The C leaves MAX_LINE (2,048) there, and a longer part runs off
     the front of its buffer; such a part is shorter than a block,
     since the block holds the newline before it (PLAN.md, upstream
     bugs). *)
  room = bufferSize;
  lf = 0AX; cr = 0DX;
  broken = 105;  (* halt: as LoutList's *)

TYPE
  Node = N.Node;
  Text = POINTER TO ARRAY OF CHAR;

  (* A file being read: the C's static variables and lex_stack's
     entry *)
  State = POINTER TO StateDesc;
  StateDesc = RECORD
    mem: Text;           (* mem_block *)
    buf: LONGINT;        (* where a block is read to *)
    chpt: LONGINT;       (* the next character *)
    frst: LONGINT;       (* the first character in the buffer *)
    limit: LONGINT;      (* just past the last *)
    startline: LONGINT;  (* just before the line's first character *)
    blksize: LONGINT;    (* of the last block read; 0 once its partial
                            last line is moved *)
    lastChar: CHAR;      (* the last character read from the file *)
    thisFile: INTEGER;
    fp: LoutIO.File;     (* NIL where the C's is null *)
    ftype: INTEGER;
    nextToken: Node;     (* the rest of a macro's body *)
    offset: LONGINT;     (* where to begin reading the file *)
    firstLineNum: LONGINT;
    sameFile: BOOLEAN;   (* the same file as the one below *)
    pos: LoutDiag.Pos;   (* file_pos *)
    saveFtell: LONGINT;  (* where the file was when one over it is the
                            same file *)
    latin1: BOOLEAN      (* under -8, a file of lout's library, read
                            byte by byte as Latin-1 (decision 32) *)
  END;

VAR
  (* InDefinitions, z05's: set while the definitions are read, when
     an @Include of a file already included is skipped *)
  inDefinitions*: BOOLEAN;

  cur: State;
  qb: LS.Buffer;  (* a quoted string's text *)
  stack: ARRAY maxLexStack OF State;
  stackFree: INTEGER;  (* -1 before the first push *)

(* LexInit: before each run *)
PROCEDURE Init*;
  VAR i: INTEGER;
BEGIN
  FOR i := 0 TO maxLexStack - 1 DO stack[i] := NIL END;
  stackFree := -1;
  NEW(cur); cur.pos := LoutDiag.none
END Init;

(* The position of the token being read *)
PROCEDURE Pos*(VAR pos: LoutDiag.Pos);
BEGIN pos := cur.pos
END Pos;

(* LexPush(x, offs, ftyp, lnum, same): reads next from the sequence of
   files that begins with file x, x itself from offs, whose line there
   is lnum. When it ends: a source or database file gives @End \Input
   (to the parser, "@End" with StartSym) and then an unexpected end of
   file; a filter file gives @End @FilterOut; an include file is
   popped and reading goes on below it. same says that x is the file
   being read now, which needs only a seek. *)
PROCEDURE Push*(x: INTEGER; offs: LONGINT; ftyp: INTEGER; lnum: LONGINT;
                same: BOOLEAN);
  VAR i: INTEGER; s: State; pos: LoutDiag.Pos; b: LS.Buffer; name: LS.String;
BEGIN
  IF stackFree >= maxLexStack - 1 THEN
    F.PosOfFile(x, pos);
    IF ftyp = F.includeFile THEN
      LoutDiag.Begin(2, 1,
        "too many open files when opening include file %s; open files are:",
        LoutDiag.warn, pos);
      LS.Clear(b); F.FullFileName(b, x); LoutDiag.S(b.s^); LoutDiag.End
    ELSE
      LoutDiag.Begin(2, 2,
        "too many open files when opening database file %s; open files are:",
        LoutDiag.warn, pos);
      name := F.FileName(x); LoutDiag.S(name^); LoutDiag.End
    END;
    FOR i := stackFree - 1 TO 0 BY -1 DO
      LoutDiag.Begin(2, 23, "  %s", LoutDiag.warn, LoutDiag.none);
      LS.Clear(b); F.FileSource(b, stack[i].thisFile);
      LoutDiag.S(b.s^); LoutDiag.End
    END;
    LoutDiag.Error(2, 24, "exiting now", LoutDiag.fatal, LoutDiag.none)
  END;
  IF stackFree >= 0 THEN stack[stackFree] := cur END;
  INC(stackFree);
  NEW(s);
  NEW(s.mem, room + bufferSize + 3);
  s.buf := room; s.chpt := s.buf; s.frst := s.buf; s.limit := s.buf;
  s.startline := s.buf - 1; s.blksize := 0;
  s.lastChar := cr;
  s.thisFile := x; s.offset := offs;
  s.firstLineNum := lnum; s.sameFile := same;
  s.ftype := ftyp; s.nextToken := NIL; s.latin1 := same & cur.latin1;
  s.mem[s.chpt] := 0X;
  s.pos := cur.pos;  (* the C's file_pos is kept until the file opens *)
  IF same THEN
    s.fp := cur.fp; cur.saveFtell := LoutIO.Tell(cur.fp)
  ELSE s.fp := NIL
  END;
  cur := s
END Push;

(* LexPop: back to the file below *)
(* CloseFile(fp): fp closed, unless it is standard input. The C closes
   standard input at its end like any file, and a later run of -r reads
   it again, closed, which glibc happened to take as end of file; here
   it stays open, at its end (PLAN.md, upstream bugs). *)
PROCEDURE CloseFile(fp: LoutIO.File);
  VAR ok: BOOLEAN;
BEGIN
  IF fp # LoutIO.stdin THEN ok := LoutIO.Close(fp) END
END CloseFile;

PROCEDURE Pop*;
  VAR ok: BOOLEAN;
BEGIN
  ASSERT(stackFree > 0, broken);
  DEC(stackFree);
  IF cur.sameFile THEN
    ok := LoutIO.Seek(cur.fp, stack[stackFree].saveFtell, LoutIO.fromStart)
  ELSIF cur.fp # NIL THEN CloseFile(cur.fp)
  END;
  cur := stack[stackFree]; stack[stackFree] := NIL
END Pop;

(* LexNextTokenPos: where in the file the next token begins, as ftell
   would give it if the file were not read a block at a time *)
PROCEDURE NextTokenPos*(): LONGINT;
  VAR t: N.Item;
BEGIN
  IF cur.nextToken # NIL THEN
    t := cur.nextToken(N.Item);
    LoutDiag.Error(2, 4, "illegal macro invocation in database",
      LoutDiag.fatal, t.pos)
  END;
  RETURN LoutIO.Tell(cur.fp) - (cur.limit - cur.chpt) - (cur.buf - cur.frst)
END NextTokenPos;

(* Whether the file being read is read as UTF-8 *)
PROCEDURE U(): BOOLEAN;
BEGIN RETURN Ch.utf8 & ~cur.latin1
END U;

(* A word of kind whose text is s[start] to s[start + len - 1], turned
   into UTF-8 if it comes from the library under -8 *)
PROCEDURE SetText(kind: INTEGER; VAR s: ARRAY OF CHAR; start, len: LONGINT): N.Word;
  VAR w: N.Word; i: LONGINT;
BEGIN
  w := L.NewWord(kind, len); w.pos := cur.pos;
  FOR i := 0 TO len - 1 DO w.text[i] := s[start + i] END;
  w.text[len] := 0X;
  (* under -8 a library file's bytes are codes, never translated
     (decision 32) *)
  IF cur.latin1 THEN w.textMap := N.rawText END;
  RETURN w
END SetText;

(* setword: a word of kind made of len characters from start *)
PROCEDURE SetWord(kind: INTEGER; start, len: LONGINT): N.Word;
BEGIN RETURN SetText(kind, cur.mem^, start, len)
END SetWord;

(* The column of the character at p, counting from 1: under -8 in
   characters, not bytes *)
PROCEDURE Col(p: LONGINT): LONGINT;
BEGIN RETURN Ch.CountIn(U(), cur.mem^, cur.startline + 1, p) + 1
END Col;

(* srcnext: on to the next line, reading the next block if this one
   is done. The newline just read was before chpt. *)
PROCEDURE SrcNext;
  VAR s: State; col: LONGINT;
BEGIN
  s := cur;
  (* the first newline after a block is read: move the block's partial
     last line to before buf, and end the block at the newline before
     it *)
  IF (s.blksize # 0) & (s.chpt < s.limit) THEN
    col := s.buf;
    REPEAT
      DEC(col); DEC(s.limit); s.mem[col] := s.mem[s.limit]
    UNTIL Ch.Class(s.mem[col]) = Ch.newline;
    s.frst := col + 1; INC(s.limit); s.blksize := 0
  END;

  (* the buffer is done: read the next block after the partial line *)
  IF s.chpt >= s.limit THEN
    IF (s.chpt > s.limit + 1)
       OR (s.chpt = s.limit + 1) & (Ch.Class(s.mem[s.limit]) # Ch.newline)
    THEN
      s.pos.col := 1;
      LoutDiag.Error(2, 5, "line is too long (or final newline missing)",
        LoutDiag.fatal, s.pos)
    END;
    s.chpt := s.frst;
    s.blksize := LoutIO.Read(s.fp, s.mem^, s.buf, bufferSize);
    IF s.blksize < 0 THEN s.blksize := 0 END;
    IF s.blksize > 0 THEN s.lastChar := s.mem[s.buf + s.blksize - 1] END;
    IF (s.blksize < bufferSize) & (Ch.Class(s.lastChar) # Ch.newline) THEN
      (* at the end of the file, which has no final newline: add one *)
      INC(s.blksize);
      s.lastChar := lf; s.mem[s.buf + s.blksize - 1] := lf;
      (* which LexNextTokenPos can't allow for *)
      IF s.ftype = F.databaseFile THEN
        s.pos.line := 0; s.pos.col := 0;
        LoutDiag.Error(2, 25,
          "a database file must end with a newline; this one doesn't",
          LoutDiag.fatal, s.pos)
      END
    END;
    s.frst := s.buf; s.limit := s.buf + s.blksize;
    s.mem[s.limit] := lf; s.mem[s.limit + 1] := cr
  END;

  (* nothing more to read *)
  IF s.chpt >= s.limit THEN
    s.chpt := s.buf; s.limit := s.buf; s.mem[s.limit] := 0X
  END
END SrcNext;

(* Under -8 (PLAN.md, decision 29): the line at p, just read, checked
   to be UTF-8, after a byte order mark at the file's start (atStart),
   which is skipped. Each byte of a sequence that is not UTF-8 is
   replaced by "?", with warning 2.50; one byte for one keeps the
   positions in the file that LexNextTokenPos gives. *)
PROCEDURE CheckLine(VAR p: LONGINT; atStart: BOOLEAN);
  VAR i, j, k: LONGINT; r: Utf8.Rune; c: CHAR; pos: LoutDiag.Pos;
    b: ARRAY 64 OF CHAR;
BEGIN
  IF ~U() THEN RETURN END;
  IF atStart & (cur.mem[p] = 0EFX) & (cur.mem[p + 1] = 0BBX)
     & (cur.mem[p + 2] = 0BFX) THEN
    INC(p, 3)
  END;
  i := p;
  LOOP
    c := cur.mem[i];
    IF (c = 0X) OR (c = lf) OR (c = cr) THEN EXIT END;
    IF c < 80X THEN INC(i)
    ELSE
      j := i;
      IF ~Utf8.Decode(cur.mem^, j, r) THEN
        IF j <= i THEN j := i + 1 END;
        pos := cur.pos; pos.col := Ch.Count(cur.mem^, p, i) + 1;
        k := 0;
        WHILE (i < j) & (k < LEN(b) - 5) DO
          b[k] := "\"; b[k + 1] := CHR(ORD("0") + ORD(cur.mem[i]) DIV 64);
          b[k + 2] := CHR(ORD("0") + ORD(cur.mem[i]) DIV 8 MOD 8);
          b[k + 3] := CHR(ORD("0") + ORD(cur.mem[i]) MOD 8);
          INC(k, 4); cur.mem[i] := "?"; INC(i)
        END;
        b[k] := 0X;
        WHILE i < j DO cur.mem[i] := "?"; INC(i) END;
        LoutDiag.Begin(2, 50, "invalid UTF-8 sequence %s (replaced by ?)",
          LoutDiag.warn, pos);
        LoutDiag.S(b); LoutDiag.End
      END;
      i := j
    END
  END
END CheckLine;

(* After a newline at p - 1: p past the other character of a CR LF or
   LF CR pair, and on to the next line *)
PROCEDURE NewLine(VAR p: LONGINT);
BEGIN
  IF cur.mem[p - 1] = lf THEN
    IF cur.mem[p] = cr THEN INC(p) END
  ELSIF cur.mem[p] = lf THEN INC(p)
  END;
  cur.chpt := p; SrcNext;
  INC(cur.pos.line); cur.pos.col := 0;
  p := cur.chpt; CheckLine(p, FALSE); cur.startline := p - 1
END NewLine;

PROCEDURE IsOctal(c: CHAR): BOOLEAN;
BEGIN RETURN (c >= "0") & (c <= "7")
END IsOctal;

(* StringBeginsWith: whether the buffer at p begins with pat, the
   comparison stopping at a 0X *)
PROCEDURE At(p: LONGINT; pat: ARRAY OF CHAR): BOOLEAN;
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE (cur.mem[p + i] # 0X) & (pat[i] # 0X) DO
    IF cur.mem[p + i] # pat[i] THEN RETURN FALSE END;
    INC(i)
  END;
  RETURN pat[i] = 0X
END At;

(* StringBeginsWithWord: as At, and no letter follows; z39's letter is
   ASCII only, not LoutChars' *)
PROCEDURE AtWord(p: LONGINT; pat: ARRAY OF CHAR): BOOLEAN;
  VAR c: CHAR;
BEGIN
  IF ~At(p, pat) THEN RETURN FALSE END;
  c := cur.mem[p + LS.Length(pat)];
  RETURN ~((c >= "a") & (c <= "z") OR (c >= "A") & (c <= "Z"))
END AtWord;

PROCEDURE ^ GetToken*(): Node;

(* An @Include or @SysInclude at p, whose symbol is sym: reads the
   file's name and, if it is to be read, pushes it and gives its first
   token; or NIL. vcount and hcount are the space before the token. *)
PROCEDURE Include(sym: N.Symbol; VAR p: LONGINT;
                  VAR vcount, hcount: INTEGER): Node;
  VAR t, fname, res: Node; ti, fi: N.Item; tw, fw: N.Word;
    suppressed: BOOLEAN; len: LONGINT; fnum, path: INTEGER;
    name: LS.String;
BEGIN
  cur.chpt := p;
  t := GetToken(); ti := t(N.Item);
  suppressed := FALSE;
  IF t.kind = N.word THEN tw := t(N.Word); suppressed := LS.Equal(tw.text^, K.lbr)
  END;
  IF (t.kind # N.lbr) & ~suppressed THEN
    LoutDiag.Begin(2, 9, "%s expected (after %s)", LoutDiag.warn, ti.pos);
    LoutDiag.S(K.lbr); name := S.SymName(sym); LoutDiag.S(name^);
    LoutDiag.End;
    (* The C disposes of t and reads on from just after the @Include,
       so reading t again: the newlines before it are counted twice,
       a macro is expanded twice, and the buffer may have been read
       over. Here t itself is the token, after the space before the
       @Include and its own (PLAN.md, upstream bugs). *)
    p := cur.chpt;
    IF ti.vspace > 0 THEN INC(vcount, ti.vspace); hcount := ti.hspace
    ELSE INC(hcount, ti.hspace)
    END;
    RETURN t
  END;
  IF suppressed THEN
    S.UnSuppressScope();
    (* the C's new LBR has no position; it takes the word's *)
    L.Dispose(t); t := L.New(N.lbr); fi := t(N.Item); fi.pos := ti.pos
  END;
  fname := H.parse(t, NIL, FALSE, FALSE);
  fname := Tidy.ReplaceWithTidy(fname, Tidy.acatTidy);
  IF suppressed THEN S.SuppressScope() END;
  fi := fname(N.Item);
  IF ~N.IsWord(fname.kind) THEN
    LoutDiag.Error(2, 10, "name of include file expected here",
      LoutDiag.warn, fi.pos);
    L.DisposeObject(fname);
    (* The C reads on from just after the @Include, reading the name's
       object again as text (PLAN.md, upstream bugs) *)
    p := cur.chpt;
    RETURN NIL
  END;
  fw := fname(N.Word);
  len := LS.Length(fw.text^) - LS.Length(F.sourceSuffix);
  IF (len >= 0) & LS.EndsWith(fw.text^, F.sourceSuffix) THEN
    L.Own(fw); fw.text[len] := 0X
  END;
  IF ~inDefinitions
     OR (F.FileNum(fw.text^, "") = F.noFile)
        & (F.FileNum(fw.text^, F.sourceSuffix) = F.noFile) THEN
    (* the file is to be defined and read *)
    IF sym.predefined = N.include THEN path := F.includePath
    ELSE path := F.sysIncludePath
    END;
    fnum := F.DefineFile(fw.text^, "", fw.pos, F.includeFile, path);
    L.DisposeObject(fname);
    Push(fnum, 0, F.includeFile, 1, FALSE);
    res := GetToken();
    INC(vcount);  (* the C's "TEST ADDITION!" *)
    p := cur.chpt
  ELSE
    res := NIL; p := cur.chpt;
    L.DisposeObject(fname)
  END;
  RETURN res
END Include;

(* LexGetToken: the next token *)
PROCEDURE GetToken*(): Node;
  VAR p, q, startpos, n: LONGINT; res, sym: Node; rs: N.Symbol;
    ri: N.Item; c: CHAR; vcount, hcount, count, och: INTEGER;
    fullName: LS.Buffer; ok, done, atStart, qraw, qutf: BOOLEAN; cls: INTEGER;

  (* the quoted word read: under -8, if it has an escape of 128 or over,
     a code of its font (decision 34), so codes, never translated *)
  PROCEDURE Quoted(): Node;
    VAR w: N.Word;
  BEGIN
    w := SetText(N.qword, qb.s^, 0, qb.len);
    IF qraw THEN
      w.textMap := N.rawText;
      IF qutf THEN
        LoutDiag.Error(2, 51,
          "string has both UTF-8 characters and codes over 127 (UTF-8 kept as bytes)",
          LoutDiag.warn, cur.pos)
      END
    END;
    RETURN w
  END Quoted;

BEGIN
  IF cur.nextToken # NIL THEN
    res := cur.nextToken; cur.nextToken := L.Delete(res, N.parent);
    RETURN res
  END;

  res := NIL; p := cur.chpt; startpos := p;
  vcount := 0; hcount := 0;
  REPEAT
    c := cur.mem[p]; INC(p);
    CASE Ch.Class(c) OF
    | Ch.escape:
        IF (cur.ftype = F.databaseFile)
           & (cur.mem[p] >= "a") & (cur.mem[p] <= "z")
           & (cur.mem[p + 1] = "{") THEN
          (* a database's \x{: a brace whose precedence is the letter *)
          res := T.NewToken(N.lbr, cur.pos, 0, 0, ORD(cur.mem[p]), S.startSym);
          INC(p, 2)
        ELSE
          startpos := p - 1; cur.pos.col := Col(startpos);
          LoutDiag.Begin(2, 6, "character %c outside quoted string",
            LoutDiag.warn, cur.pos);
          LoutDiag.C(cur.mem[startpos]); LoutDiag.End
        END

    | Ch.comment:
        REPEAT c := cur.mem[p]; INC(p)
        UNTIL (Ch.Class(c) = Ch.newline) OR (c = 0X);
        IF Ch.Class(c) = Ch.newline THEN
          (* the newline, keeping the space before the comment and not
             counting the line *)
          NewLine(p)
        ELSE DEC(p)
        END

    | Ch.space, Ch.formfeed: INC(hcount)

    | Ch.tab: INC(hcount, 8)

    | Ch.newline:
        NewLine(p); INC(vcount); hcount := 0

    | Ch.endfile:
        IF ~cur.sameFile THEN
          (* close this file and open the next *)
          IF cur.fp # NIL THEN
            CloseFile(cur.fp); cur.fp := NIL;
            IF cur.ftype = F.sourceFile THEN
              cur.thisFile := F.NextFile(cur.thisFile)
            ELSE cur.thisFile := F.noFile
            END
          END;
          done := FALSE;
          WHILE ~done & (cur.thisFile # F.noFile) DO
            cur.pos.file := cur.thisFile; cur.pos.line := 1; cur.pos.col := 0;
            cur.fp := F.OpenFile(cur.thisFile, FALSE, TRUE);
            IF cur.fp # NIL THEN done := TRUE
            ELSE
              LoutDiag.Begin(2, 7, "cannot open file %s", LoutDiag.warn,
                cur.pos);
              LS.Clear(fullName); F.FullFileName(fullName, cur.thisFile);
              LoutDiag.S(fullName.s^); LoutDiag.End;
              IF cur.ftype = F.sourceFile THEN
                cur.thisFile := F.NextFile(cur.thisFile)
              ELSE cur.thisFile := F.noFile
              END
            END
          END
        END;

        IF cur.fp # NIL THEN
          atStart := cur.offset = 0;
          cur.latin1 := Ch.utf8 & F.InLibrary(cur.thisFile);
          IF cur.offset # 0 THEN
            ok := LoutIO.Seek(cur.fp, cur.offset, LoutIO.fromStart);
            cur.offset := 0;
            cur.pos.line := cur.firstLineNum
          END;
          cur.frst := cur.buf; cur.limit := cur.buf; cur.chpt := cur.buf;
          cur.blksize := 0; cur.lastChar := lf;
          SrcNext;
          p := cur.chpt; CheckLine(p, atStart); cur.startline := p - 1;
          hcount := 0
        ELSE
          (* no next file: what follows depends on the file's type *)
          CASE cur.ftype OF
          | F.sourceFile, F.databaseFile:
              res := T.NewToken(N.end, cur.pos, 0, 0, N.endPrec, S.startSym);
              cur.nextToken := T.NewToken(N.unexpectedEof, cur.pos, 0, 0,
                N.noPrec, NIL);
              DEC(p); cur.startline := p
          | F.filterFile:
              res := T.NewToken(N.end, cur.pos, 0, 0, N.endPrec,
                S.filterOutSym);
              DEC(p); cur.startline := p
          | F.includeFile:
              Pop; p := cur.chpt; hcount := 0
          ELSE HALT(broken)
          END
        END

    | Ch.other, Ch.letter:
        startpos := p - 1; cur.pos.col := Col(startpos);
        cls := Ch.ClassIn(U(), cur.mem^, startpos, n);
        IF U() & (cls = Ch.other) THEN
          (* as below, but the run is cut only between characters *)
          p := startpos + n; q := p;
          WHILE Ch.ClassIn(TRUE, cur.mem^, q, n) = Ch.other DO INC(q, n) END;
          LOOP
            sym := S.SearchSym(cur.mem^, startpos, q - startpos);
            IF (sym # NIL) OR (q <= p) THEN EXIT END;
            REPEAT DEC(q) UNTIL (cur.mem[q] < 80X) OR (cur.mem[q] > 0BFX)
          END;
          p := q
        ELSIF cls = Ch.other THEN
          (* the longest run of others that names a symbol, or one *)
          WHILE Ch.Class(cur.mem[p]) = Ch.other DO INC(p) END;
          INC(p);
          n := p - startpos - 1;
          REPEAT
            sym := S.SearchSym(cur.mem^, startpos, n); DEC(n); DEC(p)
          UNTIL (n <= 0) OR (sym # NIL)
        ELSE
          p := startpos + n;
          WHILE Ch.ClassIn(U(), cur.mem^, p, n) = Ch.letter DO INC(p, n) END;
          sym := S.SearchSym(cur.mem^, startpos, p - startpos)
        END;

        IF sym = NIL THEN res := SetWord(N.word, startpos, p - startpos)
        ELSE
          rs := sym(N.Symbol);
          IF rs.kind = N.macro THEN
            IF rs.recursive THEN
              LoutDiag.Error(2, 8, "recursion in macro", LoutDiag.warn,
                cur.pos);
              res := SetWord(N.word, startpos, p - startpos)
            ELSE
              res := T.CopyTokenList(rs.symBody, cur.pos);
              IF res # NIL THEN cur.nextToken := L.Delete(res, N.parent)
              ELSE hcount := 0
              END
            END
          ELSIF rs.predefined = 0 THEN
            res := T.NewToken(N.closure, cur.pos, 0, 0, rs.precedence, rs)
          ELSIF (rs.predefined = N.include)
                OR (rs.predefined = N.sysInclude) THEN
            res := Include(rs, p, vcount, hcount)
          ELSIF rs.predefined = N.end THEN
            res := T.NewToken(rs.predefined, cur.pos, 0, 0, rs.precedence, NIL)
          ELSE
            res := T.NewToken(rs.predefined, cur.pos, 0, 0, rs.precedence, rs)
          END
        END

    | Ch.quote:
        (* the C copies the string down over its escapes in the buffer;
           here it goes to qb, leaving the line as it was read for the
           columns of what follows (Col) *)
        startpos := p; LS.Clear(qb); qraw := FALSE; qutf := FALSE;
        cur.pos.col := Col(startpos - 1);
        REPEAT
          c := cur.mem[p]; INC(p);
          CASE Ch.Class(c) OF
          | Ch.other, Ch.letter, Ch.comment, Ch.space, Ch.formfeed, Ch.tab:
              LS.Char(qb, c);
              IF c >= 80X THEN qutf := TRUE END
          | Ch.newline, Ch.endfile:
              DEC(p);
              LoutDiag.Error(2, 11, "unterminated string", LoutDiag.warn,
                cur.pos);
              res := Quoted()
          | Ch.quote:
              res := Quoted()
          | Ch.escape:
              c := cur.mem[p];
              IF (Ch.Class(c) = Ch.newline) OR (Ch.Class(c) = Ch.endfile) THEN
                LoutDiag.Error(2, 12, "unterminated string", LoutDiag.warn,
                  cur.pos);
                res := Quoted()
              ELSIF IsOctal(c) THEN
                count := 0; och := 0;
                REPEAT
                  och := och * 8 + ORD(cur.mem[p]) - ORD("0"); INC(p);
                  INC(count)
                UNTIL ~IsOctal(cur.mem[p]) OR (count >= 3);
                IF och = 0 THEN
                  LoutDiag.Error(2, 13, "skipping null character in string",
                    LoutDiag.warn, cur.pos)
                ELSE
                  (* \400 and up are cut to a byte, as the C's are;
                     under -8 one of 128 or over is a code of the font
                     (decision 34) *)
                  LS.Char(qb, CHR(och MOD 256));
                  IF U() & (och MOD 256 >= 128) THEN qraw := TRUE END
                END
              ELSE
                LS.Char(qb, c); INC(p)
              END
          END
        UNTIL res # NIL
    END
  UNTIL res # NIL;

  IF p - cur.startline >= N.maxLine THEN
    cur.pos.col := 1;
    LoutDiag.Error(2, 15, "line is too long (or final newline missing)",
      LoutDiag.fatal, cur.pos)
  END;

  cur.chpt := p;
  ri := res(N.Item); ri.vspace := vcount; ri.hspace := hcount;
  RETURN res
END GetToken;

(* LexScanVerbatim(fp, endStop, errPos, lessSkip): reads the text of a
   @Verbatim, @RawVerbatim or filter parameter, to its closing brace,
   or, if endStop, to the next @End. It is written to fp, or if fp is
   NIL made into words, one a line: one WORD, or a VCAT of them with
   gaps of 1vx, which is the result. @Include and @SysInclude in the
   text include their file's text.

   Space at the start is skipped (up to the first newline only, if
   lessSkip), and space at the end is dropped: space is held until
   something follows it.

   The C keeps a line in 512 characters and drops the rest without a
   word, and then every newline, so that the lines after one longer
   than that are lost; here a line has no limit (PLAN.md, upstream
   bugs). *)
PROCEDURE ScanVerbatim*(fp: LoutIO.File; endStop: BOOLEAN;
                        errPos: LoutDiag.Pos; lessSkip: BOOLEAN): Node;
  VAR p: LONGINT; depth, hsTop, overshoot, ch: INTEGER;
    finished, skipping, sysinc, ok: BOOLEAN;
    hsBuff: ARRAY N.maxBuff OF CHAR; buff: LS.Buffer; res, t, fname: Node;
    ti, fi: N.Item; fw: N.Word; fnum: INTEGER; inclFp: LoutIO.File;
    pos: LoutDiag.Pos; b: LS.Buffer;

  (* BuildLines: the line in buff added to res, at its line less
     ladj, the newlines held *)
  PROCEDURE BuildLines(ladj: INTEGER);
    VAR xpos: LoutDiag.Pos; wd, r, gp, gpword: Node; ri, ci: N.Item;
      g: N.GapObj;
  BEGIN
    xpos.file := cur.pos.file; xpos.line := cur.pos.line - ladj;
    xpos.col := 1;
    wd := L.MakeWord(N.word, buff.s^, xpos);
    IF cur.latin1 THEN wd(N.Word).textMap := N.rawText END;
    LS.Clear(buff);
    IF res = NIL THEN res := wd
    ELSE
      IF res.kind = N.word THEN
        r := L.New(N.vcat); ri := r(N.Item); ci := res(N.Item);
        ri.pos := ci.pos;
        L.Link(r, res)
      ELSE r := res
      END;
      g := L.NewGapObj();
      g.gap.mark := FALSE; g.gap.join := FALSE; g.pos := xpos;
      gp := g;
      gpword := L.MakeWord(N.word, "1vx", xpos);
      L.Link(gp, gpword); L.Link(r, gp); L.Link(r, wd);
      res := r
    END
  END BuildLines;

  PROCEDURE Print(c: CHAR);
  BEGIN
    IF fp = NIL THEN
      IF Ch.Class(c) = Ch.newline THEN BuildLines(overshoot)
      ELSE LS.Char(buff, c)
      END
    ELSIF Ch.Class(c) # Ch.newline THEN LoutIO.Char(fp, c)
    ELSE LoutIO.Char(fp, lf)
    END
  END Print;

  (* All the characters held are to be printed *)
  PROCEDURE Clear;
    VAR i: INTEGER;
  BEGIN
    FOR i := 0 TO hsTop - 1 DO
      Print(hsBuff[i]);
      IF Ch.Class(hsBuff[i]) = Ch.newline THEN DEC(overshoot) END
    END;
    hsTop := 0;
    ASSERT(overshoot = 0, broken)
  END Clear;

  (* c may be printed, if something follows it *)
  PROCEDURE Hold(c: CHAR);
  BEGIN
    IF hsTop = N.maxBuff THEN Clear END;
    hsBuff[hsTop] := c; INC(hsTop);
    IF Ch.Class(c) = Ch.newline THEN INC(overshoot) END
  END Hold;

BEGIN
  IF cur.nextToken # NIL THEN
    LoutDiag.Error(2, 16, "filter parameter in macro", LoutDiag.fatal, errPos)
  END;

  p := cur.chpt; depth := 0;
  finished := FALSE; skipping := TRUE;
  hsTop := 0; overshoot := 0; LS.Clear(buff); res := NIL;
  WHILE ~finished DO
    INC(p);
    CASE Ch.Class(cur.mem[p - 1]) OF
    | Ch.escape, Ch.comment, Ch.quote:
        skipping := FALSE; Clear; Print(cur.mem[p - 1])

    | Ch.space, Ch.tab, Ch.formfeed:
        IF ~skipping THEN Hold(cur.mem[p - 1]) END

    | Ch.newline:
        IF cur.mem[p - 1] = lf THEN
          IF cur.mem[p] = cr THEN INC(p) END
        ELSIF cur.mem[p] = lf THEN INC(p)
        END;
        IF ~skipping THEN Hold(cur.mem[p - 1]) END;
        IF lessSkip THEN skipping := FALSE END;
        cur.chpt := p; SrcNext;
        INC(cur.pos.line); cur.pos.col := 0;
        p := cur.chpt; CheckLine(p, FALSE); cur.startline := p - 1

    | Ch.endfile:
        IF fp = NIL THEN
          LoutDiag.Begin(2, 22, "end of file reached while reading %s",
            LoutDiag.fatal, errPos);
          IF lessSkip THEN LoutDiag.S(K.rawverbatim)
          ELSE LoutDiag.S(K.verbatim)
          END;
          LoutDiag.End
        ELSE
          LoutDiag.Error(2, 17,
            "end of file reached while reading filter parameter",
            LoutDiag.fatal, errPos)
        END

    | Ch.other:
        skipping := FALSE;
        IF cur.mem[p - 1] = "{" THEN
          Clear; Print(cur.mem[p - 1]); INC(depth)
        ELSIF cur.mem[p - 1] = "}" THEN
          IF ~endStop & (depth = 0) THEN DEC(p); finished := TRUE
          ELSE Clear; Print(cur.mem[p - 1]); DEC(depth)
          END
        ELSE Clear; Print(cur.mem[p - 1])
        END

    | Ch.letter:
        skipping := FALSE;
        IF cur.mem[p - 1] = "@" THEN
          DEC(p);
          IF endStop & At(p, K.end) THEN finished := TRUE
          ELSIF AtWord(p, K.include) OR AtWord(p, K.sysinclude) THEN
            sysinc := At(p, K.sysinclude);
            Clear;
            IF sysinc THEN INC(p, LS.Length(K.sysinclude))
            ELSE INC(p, LS.Length(K.include))
            END;
            cur.chpt := p;
            t := GetToken(); ti := t(N.Item);
            IF t.kind # N.lbr THEN
              LoutDiag.Begin(2, 18, "expected %s here (after %s)",
                LoutDiag.fatal, ti.pos);
              LoutDiag.S(K.lbr);
              IF sysinc THEN LoutDiag.S(K.sysinclude)
              ELSE LoutDiag.S(K.include)
              END;
              LoutDiag.End
            END;
            fname := H.parse(t, NIL, FALSE, FALSE);
            p := cur.chpt;
            fname := Tidy.ReplaceWithTidy(fname, Tidy.acatTidy);
            fi := fname(N.Item);
            IF ~N.IsWord(fname.kind) THEN
              LoutDiag.Error(2, 19, "expected file name here",
                LoutDiag.fatal, fi.pos)
            END;
            fw := fname(N.Word);
            IF sysinc THEN
              fnum := F.DefineFile(fw.text^, "", fw.pos, F.includeFile,
                F.sysIncludePath)
            ELSE
              fnum := F.DefineFile(fw.text^, "", fw.pos, F.includeFile,
                F.includePath)
            END;
            L.DisposeObject(fname);
            inclFp := F.OpenFile(fnum, FALSE, TRUE);
            IF inclFp = NIL THEN
              F.PosOfFile(fnum, pos);
              LoutDiag.Begin(2, 20, "cannot open include file %s",
                LoutDiag.fatal, pos);
              LS.Clear(b); F.FullFileName(b, fnum); LoutDiag.S(b.s^);
              LoutDiag.End
            END;
            ch := LoutIO.Get(inclFp);
            WHILE ch # LoutIO.eof DO
              Print(CHR(ch)); ch := LoutIO.Get(inclFp)
            END;
            ok := LoutIO.Close(inclFp)
          ELSE
            Clear; Print(cur.mem[p]); INC(p)
          END
        ELSE
          Clear; Print(cur.mem[p - 1])
        END
    END
  END;
  Print(lf);

  IF p - cur.startline >= N.maxLine THEN
    cur.pos.col := 1;
    LoutDiag.Error(2, 21, "line is too long (or final newline missing)",
      LoutDiag.fatal, cur.pos)
  END;

  cur.chpt := p;
  IF (fp = NIL) & (res = NIL) THEN res := L.MakeWord(N.word, "", cur.pos) END;
  RETURN res
END ScanVerbatim;

BEGIN
  inDefinitions := FALSE;
  NEW(cur); cur.pos := LoutDiag.none; stackFree := -1
END LoutLex.
