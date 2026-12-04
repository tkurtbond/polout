MODULE LoutFiles;
(* LoutFiles: the files a run reads and writes, by number and by name;
   the search paths that find them; and file positions as messages
   show them.

   Every file has a number from 1 (0 is LoutDiag.noFile), given when
   it is defined, and is a WORD holding its name as defined, with its
   type, search path and the rest in the word's fields (LoutNodes.Sized:
   fileNumber, typeOfFile, path, updated, lineCount, usedSuffix). The
   word's position is where the file was named (an @Include, say), or
   none for a file named on the command line; a message about a file
   names the files it came from by following these positions. Once a
   file has been found on its search path, its full name is the word's
   one child, and FileName gives that.

   The C keeps the files in a table of its own, by number, and in hash
   buckets by name; here they are an array by number and a hash table
   of names. Each type's files are kept in order of definition, for
   FirstFile and NextFile, on an ACAT as in the C.

   The C's limits that show in a message are kept (PLAN.md, Design):
   65,535 files (3.2), a file name of 2,048 bytes (3.5) or of 512 to
   look it up (3.6), a path name of 512 (3.15), and a file position
   that won't print in 512 (3.9, 3.10). Out of memory (3.1) is the
   collector's halt.

   OpenIncGraphicFile is left for the PostScript back end, which uses
   it (PLAN.md, Phase 2).

   Translated to Oberon-2 for polout from Basser Lout 3.41's z03.c,
   and the constants for files in externs.h:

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

IMPORT LoutLibc, LoutIO, LoutDiag, LS := LoutStrings, N := LoutNodes,
  L := LoutList, UnixErrors, UnixFiles, UnixProcesses;

CONST
  noFile* = LoutDiag.noFile;

  (* file types *)
  sourceFile* = 0;      (* named on the command line *)
  includeFile* = 1;     (* @Include, @SysInclude *)
  databaseFile* = 2;
  indexFile* = 3;       (* a database's index *)
  fontFile* = 4;
  prependFile* = 5;     (* PostScript prologue *)
  hyphFile* = 6;
  hyphPackedFile* = 7;
  mappingFile* = 8;
  filterFile* = 9;      (* a filter's output *)
  maxTypes = 10;

  (* search paths *)
  sourcePath* = 0;
  includePath* = 1;     (* @Include *)
  sysIncludePath* = 2;  (* @SysInclude *)
  databasePath* = 3;
  sysDatabasePath* = 4;
  fontPath* = 5;
  hyphPath* = 6;
  mappingPath* = 7;
  maxPaths = 8;

  (* suffixes *)
  sourceSuffix* = ".lt";     (* added to a source file if need be *)
  indexSuffix* = ".li";
  newIndexSuffix* = ".lix";
  dataSuffix* = ".ld";
  newDataSuffix* = "x";      (* added to a data file's name *)

  stdinName* = "-";          (* STR_STDIN *)
  dirSep* = "/";             (* STR_DIR *)

  maxFiles = 65535;          (* MAX_FILES *)
  maxBuff = 512;             (* MAX_BUFF *)
  maxWord = 2048;            (* MAX_WORD *)

  broken = 105;              (* halt: the C's assert *)

TYPE
  File = N.Word;

  Entry = POINTER TO EntryDesc;  (* a name's place in the hash table *)
  EntryDesc = RECORD
    file: File;
    next: Entry
  END;

  Files = POINTER TO ARRAY OF File;
  Buckets = POINTER TO ARRAY OF Entry;

VAR
  byNumber: Files;      (* byNumber[1..count] *)
  count: INTEGER;
  byName: Buckets;
  types: ARRAY maxTypes OF N.Node;   (* file_type: ACATs of files *)
  paths: ARRAY maxPaths OF N.Node;   (* file_path: ACATs of directories *)
  emptyPath: N.Node;                 (* a path of one empty directory *)
  library: LS.String;                (* lout's library's directory *)

(* The table *)

PROCEDURE Hash(s: ARRAY OF CHAR; size: LONGINT): LONGINT;
  VAR h, i: LONGINT;
BEGIN
  h := 0; i := 0;
  WHILE (i < LEN(s)) & (s[i] # 0X) DO h := h + ORD(s[i]); INC(i) END;
  RETURN h MOD size
END Hash;

(* x goes last in its bucket, so that of files with the same name,
   Retrieve finds the first defined, as the C does *)
PROCEDURE Enter(x: File);
  VAR e, p: Entry; h: LONGINT;
BEGIN
  NEW(e); e.file := x; e.next := NIL;
  h := Hash(x.text^, LEN(byName^));
  IF byName[h] = NIL THEN byName[h] := e
  ELSE
    p := byName[h];
    WHILE p.next # NIL DO p := p.next END;
    p.next := e
  END
END Enter;

PROCEDURE Grow;
  VAR old: Files; i: LONGINT;
BEGIN
  old := byNumber;
  NEW(byNumber, 2 * LEN(old^));
  FOR i := 0 TO LEN(old^) - 1 DO byNumber[i] := old[i] END;
  FOR i := LEN(old^) TO LEN(byNumber^) - 1 DO byNumber[i] := NIL END;
  NEW(byName, LEN(byNumber^));
  FOR i := 1 TO count DO Enter(byNumber[i]) END
END Grow;

(* ftab_insert: x gets the next number *)
PROCEDURE Insert(x: File);
BEGIN
  IF count + 1 >= LEN(byNumber^) THEN Grow END;
  INC(count);
  IF count > maxFiles THEN
    LoutDiag.Begin(3, 2, "too many files (maximum is %d)", LoutDiag.fatal,
      x.pos);
    LoutDiag.I(maxFiles); LoutDiag.End
  END;
  x.fileNumber := count;
  byNumber[count] := x;
  Enter(x)
END Insert;

PROCEDURE Retrieve(s: ARRAY OF CHAR): File;
  VAR e: Entry;
BEGIN
  e := byName[Hash(s, LEN(byName^))];
  WHILE (e # NIL) & ~LS.Equal(e.file.text^, s) DO e := e.next END;
  IF e = NIL THEN RETURN NIL ELSE RETURN e.file END
END Retrieve;

PROCEDURE Get(f: INTEGER): File;
BEGIN
  ASSERT((f > 0) & (f <= count), broken);
  RETURN byNumber[f]
END Get;

(* The word holding f's name: its full name once found, else as defined *)
PROCEDURE NameWord(f: INTEGER): N.Word;
  VAR x: N.Node;
BEGIN
  x := Get(f);
  IF L.Down(x) # x THEN x := L.Child(L.Down(x)) END;
  RETURN x(N.Word)
END NameWord;

(* Defining files and paths *)

(* AddToPath(fpath, dirname): dir goes last on search path fpath *)
PROCEDURE AddToPath*(fpath: INTEGER; dir: N.Word);
BEGIN L.Link(paths[fpath], dir)
END AddToPath;

(* DefineFile(str, suffix, pos, type, path): file str plus suffix, of
   type type, found on search path path, named at pos; its number *)
PROCEDURE DefineFile*(str, suffix: ARRAY OF CHAR; pos: LoutDiag.Pos;
                      type, path: INTEGER): INTEGER;
  VAR x: File;
BEGIN
  ASSERT((type >= 0) & (type < maxTypes), broken);
  IF (type = sourceFile) & (LS.Length(str) >= 3) THEN
    (* a database file where a source file is expected *)
    IF LS.EndsWith(str, dataSuffix) THEN
      LoutDiag.Begin(3, 3, "database file %s where source file expected",
        LoutDiag.fatal, pos);
      LoutDiag.S(str); LoutDiag.End
    END;
    IF LS.EndsWith(str, indexSuffix) THEN
      LoutDiag.Begin(3, 4, "database index file %s where source file expected",
        LoutDiag.fatal, pos);
      LoutDiag.S(str); LoutDiag.End
    END
  END;
  IF LS.Length(str) + LS.Length(suffix) >= maxWord THEN
    LoutDiag.Begin(3, 5, "file name %s%s is too long", LoutDiag.fatal,
      LoutDiag.none);
    LoutDiag.S(str); LoutDiag.S(suffix); LoutDiag.End
  END;
  x := L.MakeWordTwo(N.word, str, suffix, pos);
  L.Link(types[type], x);
  x.path := path;
  x.updated := FALSE;
  x.lineCount := 0;
  x.typeOfFile := type;
  x.usedSuffix := FALSE;
  Insert(x);
  RETURN x.fileNumber
END DefineFile;

(* Finding files *)

(* The file after link on its type's list, or noFile *)
PROCEDURE FileAt(link: N.Node): INTEGER;
  VAR y: N.Node;
BEGIN
  IF link.kind = N.acat THEN RETURN noFile
  ELSE y := L.Child(link); RETURN y(File).fileNumber
  END
END FileAt;

(* FirstFile(type): the first file of type type, or noFile *)
PROCEDURE FirstFile*(type: INTEGER): INTEGER;
BEGIN RETURN FileAt(L.Down(types[type]))
END FirstFile;

(* NextFile(f): the file of f's type defined after f, or noFile *)
PROCEDURE NextFile*(f: INTEGER): INTEGER;
BEGIN RETURN FileAt(L.NextDown(L.Up(Get(f))))
END NextFile;

(* FileNum(str, suffix): the number of file str plus suffix, or noFile *)
PROCEDURE FileNum*(str, suffix: ARRAY OF CHAR): INTEGER;
  VAR b: LS.Buffer; x: File;
BEGIN
  IF LS.Length(str) + LS.Length(suffix) >= maxBuff THEN
    LoutDiag.Begin(3, 6, "file name %s%s is too long", LoutDiag.fatal,
      LoutDiag.none);
    LoutDiag.S(str); LoutDiag.S(suffix); LoutDiag.End
  END;
  LS.Clear(b); LS.Append(b, str); LS.Append(b, suffix);
  x := Retrieve(b.s^);
  IF x = NIL THEN RETURN noFile ELSE RETURN x.fileNumber END
END FileNum;

(* FileName(f): f's name, its full name once it has been opened *)
PROCEDURE FileName*(f: INTEGER): LS.String;
  VAR w: N.Word;
BEGIN
  w := NameWord(f); RETURN w.text
END FileName;

(* FullFileName(f): FileName, with ".lt" if that had to be added to
   open it; appended to b *)
PROCEDURE FullFileName*(VAR b: LS.Buffer; f: INTEGER);
  VAR w: N.Word; x: File;
BEGIN
  w := NameWord(f); x := Get(f);
  LS.Append(b, w.text^);
  IF x.usedSuffix THEN LS.Append(b, sourceSuffix) END
END FullFileName;

(* SetLibrary(dir): dir is lout's library, for InLibrary *)
PROCEDURE SetLibrary*(dir: ARRAY OF CHAR);
BEGIN library := LS.New(dir)
END SetLibrary;

(* Whether file f, opened, was found in lout's library, whose files
   stay Latin-1 under -8 (PLAN.md, decision 32): by where it was found,
   since -I and -D put other directories on the system paths *)
PROCEDURE InLibrary*(f: INTEGER): BOOLEAN;
  VAR b: LS.Buffer; n: LONGINT;
BEGIN
  IF (library = NIL) OR (library[0] = 0X) THEN RETURN FALSE END;
  LS.Clear(b); FullFileName(b, f); n := LS.Length(library^);
  RETURN LS.BeginsWith(b.s^, library^) & (b.len > n) & (b.s[n] = dirSep)
END InLibrary;

PROCEDURE FileType*(f: INTEGER): INTEGER;
  VAR x: File;
BEGIN x := Get(f); RETURN x.typeOfFile
END FileType;

(* PosOfFile(f): where f was named *)
PROCEDURE PosOfFile*(f: INTEGER; VAR pos: LoutDiag.Pos);
  VAR x: File;
BEGIN x := Get(f); pos := x.pos
END PosOfFile;

(* DatabaseFileNum(pos): the database file to write to for something at
   pos: a source or include file's own .ld (defined if need be), or for
   a database or filter file, that of the file it came from *)
PROCEDURE DatabaseFileNum*(pos: LoutDiag.Pos): INTEGER;
  VAR x: File; f: INTEGER; str: LS.String;
BEGIN
  x := Get(pos.file);
  CASE x.typeOfFile OF
  | sourceFile, includeFile:
    str := FileName(pos.file);
    f := FileNum(str^, dataSuffix);
    IF f = noFile THEN
      f := DefineFile(str^, dataSuffix, pos, databaseFile, sourcePath)
    END
  | databaseFile:
    IF x.pos.file = noFile THEN
      f := pos.file  (* a cross reference database: itself *)
    ELSE
      f := DatabaseFileNum(x.pos)  (* a user's database: its source's *)
    END
  | filterFile:
    IF x.pos.file = noFile THEN
      LoutDiag.Error(3, 7, "DatabaseFileNum: filter file position unknown",
        LoutDiag.intern, LoutDiag.none)
    END;
    f := DatabaseFileNum(x.pos)
  ELSE
    LoutDiag.Error(3, 8, "DatabaseFileNum: unexpected file type",
      LoutDiag.intern, LoutDiag.none);
    f := noFile
  END;
  RETURN f
END DatabaseFileNum;

(* Positions in messages *)

PROCEDURE AppendPos(VAR b: LS.Buffer; pos: LoutDiag.Pos);
  VAR x: File;
BEGIN
  x := Get(pos.file);
  IF x.pos.file > 0 THEN
    AppendPos(b, x.pos);
    IF b.len + 2 >= maxBuff THEN
      LoutDiag.Begin(3, 9, "file position %s... is too long to print",
        LoutDiag.fatal, LoutDiag.none);
      LoutDiag.S(b.s^); LoutDiag.End
    END;
    LS.Char(b, " "); LS.Append(b, dirSep)
  END;
  IF b.len + LS.Length(x.text^) + 13 >= maxBuff THEN
    LoutDiag.Begin(3, 10, "file position %s... is too long to print",
      LoutDiag.fatal, LoutDiag.none);
    LoutDiag.S(b.s^); LoutDiag.End
  END;
  LS.Append(b, ' "'); LS.Append(b, x.text^); LS.Char(b, '"');
  IF pos.line # 0 THEN
    LS.Char(b, " "); LS.Int(b, pos.line); LS.Char(b, ","); LS.Int(b, pos.col)
  END
END AppendPos;

(* EchoFilePos(pos): ' "file" line,col', after the files it came from,
   each followed by " /"; nothing for no file. It is written into b,
   which is cleared first; the limits apply to all of b. Since it may
   give a fatal message, call it before LoutDiag.Begin. *)
PROCEDURE FilePos*(VAR b: LS.Buffer; pos: LoutDiag.Pos);
BEGIN
  LS.Clear(b);
  IF pos.file > 0 THEN AppendPos(b, pos) END
END FilePos;

(* EchoFileSource(f): ' file "name" (from "a" line 3, from "b" line 9)',
   appended to b; the files f came from are named as defined *)
PROCEDURE FileSource*(VAR b: LS.Buffer; f: INTEGER);
  VAR x, next: File;
BEGIN
  IF f > 0 THEN
    LS.Char(b, " ");
    x := Get(f);
    IF x.typeOfFile = filterFile THEN LS.Append(b, "filter ") END;
    LS.Append(b, 'file "'); FullFileName(b, f); LS.Char(b, '"');
    IF x.pos.file > 0 THEN
      LS.Append(b, " (");
      LOOP
        next := Get(x.pos.file);
        LS.Append(b, 'from "'); LS.Append(b, next.text^);
        LS.Append(b, '" line '); LS.Int(b, x.pos.line);
        IF next.pos.file = 0 THEN EXIT END;
        LS.Append(b, ", ");
        x := next
      END;
      LS.Char(b, ")")
    END
  END
END FileSource;

(* Opening *)

PROCEDURE Opened(VAR b: LS.Buffer): LoutIO.File;
BEGIN RETURN LoutIO.Open(b.s^, "r")
END Opened;

(* SearchPath(str, fpath, checkLd, checkLt, fullName, pos, usedSuffix):
   file str opened, looked for in each directory of search path fpath
   in turn (or as it is, if it begins with "/"), or NIL if it isn't
   found; "-" is standard input. fullName is the name it was opened by,
   or NIL if that is str.

   With checkLd, str is a database index (.li): the search stops,
   finding nothing, at a directory that has the database (.ld) but not
   the index; and an index older than its database is removed, and
   not found. With checkLt, str is a source file, which may also be
   found with ".lt" added: usedSuffix says whether it was; both is a
   fatal error. *)
PROCEDURE SearchPath(str: ARRAY OF CHAR; fpath: N.Node; checkLd, checkLt: BOOLEAN;
                     VAR fullName: N.Word; pos: LoutDiag.Pos;
                     VAR usedSuffix: BOOLEAN): LoutIO.File;
  VAR b, b2: LS.Buffer; link, cpath, n: N.Node; y: N.Word; fp, fp2: LoutIO.File;
    ok: BOOLEAN; tIndex, tData: LONGINT;

  (* b2: b with its index suffix changed to the data suffix *)
  PROCEDURE DataName;
  BEGIN
    LS.Clear(b2); LS.Append(b2, b.s^);
    LS.Truncate(b2, b2.len - LS.Length(indexSuffix));
    LS.Append(b2, dataSuffix)
  END DataName;

BEGIN
  usedSuffix := FALSE;
  fullName := NIL;
  IF LS.Equal(str, stdinName) THEN RETURN LoutIO.stdin END;

  IF LS.BeginsWith(str, dirSep) THEN cpath := emptyPath ELSE cpath := fpath END;

  fp := NIL; y := NIL;
  link := L.Down(cpath);
  WHILE (fp = NIL) & (link # cpath) DO
    n := L.Child(link); y := n(N.Word);
    LS.Clear(b);
    IF y.text[0] = 0X THEN LS.Append(b, str)
    ELSE
      IF LS.Length(y.text^) + LS.Length(dirSep) + LS.Length(str) >= maxBuff THEN
        LoutDiag.Begin(3, 15, "file path name %s%s%s is too long",
          LoutDiag.fatal, y.pos);
        LoutDiag.S(y.text^); LoutDiag.S(dirSep); LoutDiag.S(str); LoutDiag.End
      END;
      LS.Append(b, y.text^); LS.Append(b, dirSep); LS.Append(b, str)
    END;

    fp := Opened(b);

    (* no index here: stop if its database is here *)
    IF checkLd & (fp = NIL) THEN
      DataName;
      fp2 := Opened(b2);
      IF fp2 # NIL THEN
        ok := LoutIO.Close(fp2);
        RETURN NIL
      END
    END;

    (* an index older than its database is removed (USE_STAT) *)
    IF checkLd & (fp # NIL) THEN
      DataName;
      IF LoutLibc.ModTime(b.s^, tIndex) & LoutLibc.ModTime(b2.s^, tData)
        & (tData > tIndex) THEN
        ok := LoutIO.Close(fp);
        ok := LoutLibc.Remove(b.s^);
        RETURN NIL
      END
    END;

    (* a source file may be named without its ".lt" *)
    IF checkLt THEN
      LS.Clear(b2); LS.Append(b2, b.s^); LS.Append(b2, sourceSuffix);
      fp2 := Opened(b2);
      IF fp2 # NIL THEN
        IF fp # NIL THEN
          LoutDiag.Begin(3, 16, "files %s and %s both exist", LoutDiag.fatal, pos);
          LoutDiag.S(b.s^); LoutDiag.S(b2.s^); LoutDiag.End
        END;
        fp := fp2;
        usedSuffix := TRUE
      END
    END;

    link := L.NextDown(link)
  END;

  IF (fp # NIL) & (y.text[0] # 0X) THEN
    fullName := L.MakeWord(N.word, b.s^, pos)
  END;
  RETURN fp
END SearchPath;

(* OpenFile(f, checkLd, checkLt): file f opened for reading, or NIL.
   The first time, it is looked for on its search path (SearchPath says
   what checkLd and checkLt do), and its full name kept; after that it
   is opened by its full name. *)
PROCEDURE OpenFile*(f: INTEGER; checkLd, checkLt: BOOLEAN): LoutIO.File;
  VAR x: File; b: LS.Buffer; fp: LoutIO.File; fullName: N.Word; used: BOOLEAN;
BEGIN
  x := Get(f);
  IF L.Down(x) # x THEN
    (* the C reopens it without the ".lt" it was found with; no file
       found that way is opened twice, but the name is right this way *)
    LS.Clear(b); FullFileName(b, f);
    fp := LoutIO.Open(b.s^, "r")
  ELSE
    fp := SearchPath(x.text^, paths[x.path], checkLd, checkLt, fullName,
      x.pos, used);
    IF fullName # NIL THEN L.Link(x, fullName) END;
    x.usedSuffix := used
  END;
  RETURN fp
END OpenFile;

(* Gunzip(name, out): whether "gunzip -c name" was run, with its output
   written to file out. The C gives "gunzip -c %s > %s" to system(), so
   a name with a space or a shell character breaks the command or runs
   what it says (upstream bug 6); polout runs gunzip itself, with the
   name as one argument and no shell. As the shell's redirection does,
   out is made (empty) even if gunzip fails or can't be run; gunzip's
   own messages go to standard error. *)
PROCEDURE Gunzip(name, out: ARRAY OF CHAR): BOOLEAN;
  CONST bufLen = 8192;
  VAR cmd: UnixProcesses.Command; p: UnixProcesses.Process;
    err: UnixErrors.Error; fp: LoutIO.File; buf: ARRAY bufLen OF CHAR;
    n: LONGINT; ok, started: BOOLEAN;
BEGIN
  fp := LoutIO.Open(out, "wb");
  IF fp = NIL THEN RETURN FALSE END;
  cmd := UnixProcesses.NewCommand("gunzip");
  UnixProcesses.Add(cmd, "-c"); UnixProcesses.Add(cmd, name);
  UnixProcesses.SetOutput(cmd, UnixProcesses.pipe);
  started := UnixProcesses.Start(cmd, p, err);
  IF started THEN
    WHILE UnixFiles.Read(p.out, buf, 0, bufLen, n, err) & (n > 0) DO
      LoutIO.Bytes(fp, buf, 0, n)
    END;
    UnixProcesses.Close(p);
    ok := UnixProcesses.Wait(p, err)
  END;
  ok := LoutIO.Close(fp);
  RETURN started
END Gunzip;

(* OpenIncGraphicFile(str, sys, safe, fullName, pos, compressed): the
   @IncludeGraphic (or, with sys, @SysIncludeGraphic) file str opened
   for reading, or NIL; pos is where its name is. fullName is the name
   it was found by. A compressed file (by its suffix) is uncompressed
   into lout.eps, which is opened instead, and compressed set; under
   -S (safe) that is refused, with warning 3.17, and NIL returned. *)
PROCEDURE OpenIncGraphicFile*(str: ARRAY OF CHAR; sys, safe: BOOLEAN;
    VAR fullName: N.Word; pos: LoutDiag.Pos;
    VAR compressed: BOOLEAN): LoutIO.File;
  CONST louteps = "lout.eps";
  VAR fp: LoutIO.File; p: INTEGER; used, ok: BOOLEAN; b: LS.Buffer;

  PROCEDURE IsCompressed(name: ARRAY OF CHAR): BOOLEAN;
  BEGIN
    RETURN LS.EndsWith(name, ".gz") OR LS.EndsWith(name, "-gz")
      OR LS.EndsWith(name, ".z") OR LS.EndsWith(name, "-z")
      OR LS.EndsWith(name, "_z") OR LS.EndsWith(name, ".Z")
  END IsCompressed;

BEGIN
  IF sys THEN p := sysIncludePath ELSE p := includePath END;
  fp := SearchPath(str, paths[p], FALSE, FALSE, fullName, pos, used);
  IF fullName = NIL THEN fullName := L.MakeWord(N.word, str, pos) END;
  compressed := FALSE;
  IF (fp # NIL) & IsCompressed(fullName.text^) THEN
    ok := LoutIO.Close(fp); fp := NIL;
    IF safe THEN
      LS.Clear(b); LS.Append(b, "gunzip -c "); LS.Append(b, fullName.text^);
      LS.Append(b, " > "); LS.Append(b, louteps);
      LoutDiag.Begin(3, 17, "safe execution prohibiting command: %s",
        LoutDiag.warn, pos);
      LoutDiag.S(b.s^); LoutDiag.End
    ELSIF Gunzip(fullName.text^, louteps) THEN
      fp := LoutIO.Open(louteps, "r");
      compressed := TRUE
    END
  END;
  RETURN fp
END OpenIncGraphicFile;

(* Files written *)

(* FileSetUpdated(f, lines): f has been written, and has lines lines *)
PROCEDURE SetUpdated*(f: INTEGER; lines: INTEGER);
  VAR x: File;
BEGIN
  x := Get(f); x.updated := TRUE; x.lineCount := lines
END SetUpdated;

(* FileGetLineCount *)
PROCEDURE LineCount*(f: INTEGER): INTEGER;
  VAR x: File;
BEGIN x := Get(f); RETURN x.lineCount
END LineCount;

(* FileTestUpdated *)
PROCEDURE Updated*(f: INTEGER): BOOLEAN;
  VAR x: File;
BEGIN x := Get(f); RETURN x.updated
END Updated;

(* InitFiles: no files and empty paths. Each run begins with it, as
   each of the C's runs does; the module's body calls it too. *)
PROCEDURE Init*;
  VAR i: INTEGER;
BEGIN
  FOR i := 0 TO maxTypes - 1 DO types[i] := L.New(N.acat) END;
  FOR i := 0 TO maxPaths - 1 DO paths[i] := L.New(N.acat) END;
  NEW(byNumber, 4); count := 0;
  FOR i := 0 TO 3 DO byNumber[i] := NIL END;
  NEW(byName, 4);
  emptyPath := L.New(N.acat);
  L.Link(emptyPath, L.MakeWord(N.word, "", LoutDiag.none));
  LoutDiag.FileName := FullFileName;
  LoutDiag.FileSource := FileSource
END Init;

BEGIN
  Init
END LoutFiles.
