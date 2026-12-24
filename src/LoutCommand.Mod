MODULE LoutCommand;
(* LoutCommand: polout's command line, as z01.c's run reads it, its
   usage message and -V.

   Each run begins by reading the command line (Parse), as the C's run
   does. The flags set the variables below, which the modules that use
   them read; -c, -C, -D, -F, -H, -i, -I and -h define files and search
   paths in LoutFiles; --option{value} builds options, the C's
   CommandOptions. Then the library's directories go on the search
   paths, standard input is the source if no source file was named, and
   the last run opens the output file. --help and --version are the
   GitHub fork's (dd38944).

   Where polout's differs from the C's (PLAN.md, upstream bugs 7 to 10):

   - the arguments are read as given on every run. The C cut ".lt" off
     a source file's name in argv itself, so on each run of -r it cut
     again ("a.lt.lt", then "a.lt", then "a");
   - "-" alone counts as a source file, so standard input is not
     defined a second time and read again after it was closed;
   - -e is opened once, on the first run (LoutDiag.SetFile);
   - -m with no number says 0, where the C said what its stack held;
     -r with a number too large for an int is invalid (1.33), where
     the C's wrapped; a -p or -P length too large for an int is a
     usage error (1.19), where the C's conversion was undefined.

   No fixed limit: the C read an option's name, its value and each of
   its words into 512 bytes, and overran them.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z01.c
   (PrintUsage, PrintVersion, GetArg, and run up to loading the
   predefined symbols):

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

IMPORT LoutConfig, LoutLibc, LoutIO, LoutDiag, LS := LoutStrings,
  N := LoutNodes, L := LoutList, F := LoutFiles, Ch := LoutChars;

CONST
  Version* = "polout Version 0.5.0 (ported from Basser Lout 3.41)";

  (* the back ends *)
  plain* = 0; postScript* = 1; pdf* = 2;

  (* a character's size in plain text, PLAIN_WIDTH and PLAIN_HEIGHT:
     ten to the inch across and six down, in units of 1/1440 inch *)
  plainWidth = 144; plainHeight = 240;

  (* the units of -p's lengths, CM, IN, PT and EM *)

  crossDb = "lout";        (* CROSS_DB *)
  stdoutName = "-";        (* STR_STDOUT *)
  hyphSuffix* = ".lh";      (* HYPH_SUFFIX *)
  libEnv = "POLOUTLIB";    (* the C's LOUTLIB *)

  (* the library's parts *)
  fontDir = "font"; hyphDir = "hyph"; mapsDir = "maps"; dataDir = "data";
  inclDir = "include";

  maxRuns = 20;

TYPE
  Args = POINTER TO ARRAY OF LS.String;

VAR
  lib-: LS.String;     (* the library: POLOUTLIB, or LoutConfig.LibDir *)

  (* The flags, as each run's reading of the command line leaves them;
     the C's names are in brackets. *)
  backEnd-: INTEGER;              (* plain, postScript or pdf *)
  encapsulated-: BOOLEAN;         (* -EPS *)
  plainCharWidth-, plainCharHeight-: INTEGER;  (* -p, -P [PlainChar...] *)
  plainFormFeed-: BOOLEAN;        (* -P *)
  initializeAll-: BOOLEAN;        (* -x *)
  useCollate-: BOOLEAN;           (* -l, -L *)
  allowCrossDb-: BOOLEAN;         (* -s, -x *)
  inMemoryDbIndexes-: BOOLEAN;    (* -M *)
  kern-: BOOLEAN;                 (* -k *)
  safeExecution-: BOOLEAN;        (* -S, -U *)
  useTexture-: BOOLEAN;           (* -t; z52.c's, never reset by a run *)
  wordCount-: BOOLEAN;            (* -w [seen_wordcount] *)
  compress-: BOOLEAN;             (* not -z, polout's own: PDF compression *)
  crossDbName-: LS.String;        (* -c [cross_db] *)
  outFile-: LS.String;            (* -o [outfile], "-" for stdout *)
  options-: N.Node;               (* --name{value} [CommandOptions] *)

  runs-: INTEGER;      (* -r [runs_to_do], 0 until the first run has read it *)
  out-: LoutIO.File;   (* the output on the last run, else NIL *)

  args: Args;          (* the arguments, args[0] the program's name *)
  argc: INTEGER;

(* Usage and version *)

PROCEDURE Line(f: LoutIO.File; s: ARRAY OF CHAR);
BEGIN LoutIO.String(f, s); LoutIO.Ln(f)
END Line;

(* PrintUsage, naming polout *)
PROCEDURE PrintUsage*(f: LoutIO.File);
BEGIN
  LoutIO.Ln(f);
  Line(f, "usage:  polout options files");
  LoutIO.Ln(f);
  Line(f, "  -8              input is UTF-8 (polout only)");
  Line(f, "  -a              alternative error format:  file:line:col ...");
  Line(f, "  -c file         use file.li instead of lout.li for crossrefs");
  Line(f, "  -C directory    add directory to LCM file search path");
  Line(f, "  -d<various>     debug the Lout run (if enabled in binary)");
  Line(f, "  -D directory    add directory to database file search path");
  Line(f, "  -e file         error messages to file instead of stderr");
  Line(f, "  -EPS            EPS (Encapsulated PostScript) output");
  Line(f, "  -F directory    add directory to font metrics file search path");
  Line(f, "  -h file         use hyphenation file");
  Line(f, "  -H directory    add directory to hyphenation file search path");
  Line(f, "  -i file         like @SysInclude { file }; not recommended");
  Line(f, "  -I directory    add directory to include file search path");
  Line(f, "  -k              suppress all kerning");
  Line(f, "  -l              ASCII collation order when sorting indexes etc.");
  Line(f, "  -L              locale collation order when sorting indexes etc.");
  Line(f, "  -m<addr>        monitor address during Lout run (for debugging)");
  Line(f, "  -M              save memory (don't read in database indexes)");
  Line(f, "  -o file         output to file instead of stdout");
  Line(f, "  -p              plain text output instead of PostScript");
  Line(f, "  -P              like -p but with form-feed char between pages");
  Line(f, "  -PDF or -Z      PDF (Adobe Portable Document Format) output");
  Line(f, "  -r<integer>     run Lout <integer> times; print on last run only");
  Line(f, "  -s              suppress access to cross reference database");
  Line(f, "  -S              safe execution (disable calls to system(3))");
  Line(f, "  -t              ignore texture changes, always use solid colour");
  Line(f, "  -u              print this usage message on stderr and exit");
  Line(f, "  -U              unsafe execution (allow calls to system(3))");
  Line(f, "  -V              print version and configuration information");
  Line(f, "  -w              print total number of words in output");
  Line(f, "  -x              initializing run, not for ordinary use");
  Line(f, "  -z              no PDF compression (polout only)");
  Line(f, "  -Z              PDF (Adobe Portable Document Format) output");
  Line(f, "  --option{value} set option e.g. --'@InitialFont{Times Base 10p}'");
  Line(f, "  --help          show this help");
  Line(f, "  --version       show the version");
  Line(f, "  -               a file name denoting standard input");
  LoutIO.Ln(f)
END PrintUsage;

(* "%-28s %s": label, padded to 28, then value *)
PROCEDURE Field(f: LoutIO.File; label, v1, v2, v3: ARRAY OF CHAR);
  VAR i: LONGINT;
BEGIN
  LoutIO.String(f, label);
  FOR i := LS.Length(label) TO 27 DO LoutIO.Char(f, " ") END;
  LoutIO.Char(f, " ");
  LoutIO.String(f, v1); LoutIO.String(f, v2); LoutIO.String(f, v3);
  LoutIO.Ln(f)
END Field;

(* PrintVersion. Its values are the reference's settings (PLAN.md,
   "Reference material") but for PDF compression, which polout has
   (decision 8); and USE_STAT, COLLATE and SAFE_DFT are polout's
   defaults too. *)
PROCEDURE PrintVersion(f: LoutIO.File);
BEGIN
  Line(f, Version);
  Field(f, "Basser Lout written by:",
    "Jeffrey H. Kingston (jeff@it.usyd.edu.au)", "", "");
  Field(f, "Free source available from:",
    "ftp://ftp.it.usyd.edu.au/jeff/lout", "", "");
  Field(f, "This executable compiled:", LoutConfig.Compiled, "", "");
  Field(f, "System include directory:", lib^, F.dirSep, inclDir);
  Field(f, "System database directory:", lib^, F.dirSep, dataDir);
  Line(f, "Database index files created afresh automatically: yes");
  Line(f, "Safe execution (disabling system()) is default: no");
  Line(f, "strcoll() used for sorting by default: yes");
  Line(f, "PDF compression on: yes");
  Line(f, "Debugging (-d, -dd, -ddd flags) available: no");
  LoutIO.Ln(f);
  Line(f, "polout comes with ABSOLUTELY NO WARRANTY.");
  Line(f, "This is free software, and you are welcome to");
  Line(f, "redistribute it under certain conditions.  For");
  Line(f, "details on both points, consult the GNU General");
  Line(f, "Public License (distributed with this software).")
END PrintVersion;

(* Reading the arguments *)

(* GetArg: a flag's argument, the rest of argument i after the flag's
   letter, else the next argument if it doesn't begin with "-", which i
   is moved on to; NIL if neither *)
PROCEDURE GetArg(VAR i: INTEGER): LS.String;
  VAR a: LS.String; j: LONGINT;
BEGIN
  a := args[i];
  IF a[2] # 0X THEN
    NEW(a, LS.Length(args[i]^) - 1);
    j := 0; WHILE args[i][j + 2] # 0X DO a[j] := args[i][j + 2]; INC(j) END;
    a[j] := 0X;
    RETURN a
  ELSIF (i < argc - 1) & (args[i + 1][0] # "-") THEN
    INC(i); RETURN args[i]
  ELSE RETURN NIL
  END
END GetArg;

PROCEDURE Usage(num: INTEGER; fmt: ARRAY OF CHAR);
BEGIN LoutDiag.Error(1, num, fmt, LoutDiag.fatalWithUsage, LoutDiag.none)
END Usage;

(* a's text from position at *)
PROCEDURE Tail(a: ARRAY OF CHAR; at: LONGINT): LS.String;
  VAR s: LS.String; i: LONGINT;
BEGIN
  NEW(s, LS.Length(a) - at + 1);
  i := 0; WHILE a[at + i] # 0X DO s[i] := a[at + i]; INC(i) END;
  s[i] := 0X;
  RETURN s
END Tail;

(* name without a final ".lt" *)
PROCEDURE StripSuffix(name: ARRAY OF CHAR): LS.String;
  VAR s: LS.String; n: LONGINT;
BEGIN
  s := Tail(name, 0); n := LS.Length(s^) - LS.Length(F.sourceSuffix);
  IF (n >= 0) & LS.EndsWith(s^, F.sourceSuffix) THEN s[n] := 0X END;
  RETURN s
END StripSuffix;

(* The back end's name, as @BackEnd gives it *)
PROCEDURE BackEndName*(): LS.String;
BEGIN
  CASE backEnd OF
  | plain: RETURN LS.New("PlainText")
  | postScript: RETURN LS.New("PostScript")
  | pdf: RETURN LS.New("PDF")
  END
END BackEndName;

PROCEDURE IsSpace(c: CHAR): BOOLEAN;
BEGIN RETURN (c = " ") OR (c >= 9X) & (c <= 0DX)
END IsSpace;

(* -m: the C watched a memory location with it in its debugging build,
   and says which, as polout does *)
PROCEDURE MemCheck(a: ARRAY OF CHAR);
  VAR v: LONGINT; b: LS.Buffer; f: LoutIO.File;
BEGIN
  IF ~LoutLibc.ScanLong(a, 2, v) THEN v := 0 END;
  LS.Clear(b); LS.Append(b, "checking memory location "); LS.Int(b, v);
  f := LoutIO.stderr; Line(f, b.s^)
END MemCheck;

(* -r<integer> *)
PROCEDURE Runs(a: ARRAY OF CHAR);
  VAR v: LONGINT;
BEGIN
  IF ~LoutLibc.ScanLong(a, 2, v) THEN Usage(32, "usage: -r<integer>") END;
  IF (v <= 0) OR (v > maxRuns) THEN Usage(33, "invalid value of -r") END;
  (* the C's assert: -r given twice, with different numbers *)
  IF (runs # 0) & (runs # v) THEN
    LoutDiag.Begin(1, 2, "assert failed in %s", LoutDiag.intern, LoutDiag.none);
    LoutDiag.S("-r"); LoutDiag.End
  END;
  runs := SHORT(v)
END Runs;

(* -p and -P with lengths, -p<length><length>: a character's width and
   height *)
PROCEDURE PlainSizes(a: ARRAY OF CHAR);
  VAR n, w, h: INTEGER; u1, u2: CHAR; t: LS.String;

  PROCEDURE Fail(num: INTEGER; fmt: ARRAY OF CHAR);
  BEGIN
    LoutDiag.Begin(1, num, fmt, LoutDiag.fatal, LoutDiag.none);
    LoutDiag.C(a[1]); LoutDiag.End
  END Fail;

  PROCEDURE Unit(c: CHAR): BOOLEAN;
  BEGIN RETURN (c = "c") OR (c = "i") OR (c = "p") OR (c = "m")
  END Unit;

BEGIN
  w := plainCharWidth; h := plainCharHeight;
  t := Tail(a, 2); n := LoutLibc.PlainLengths(t^, w, h, u1, u2);
  IF (n # 4) & (n # -1) THEN Fail(19, "usage: polout -%c<length><length>") END;
  IF ~Unit(u1) THEN Fail(20, "polout -%c: units must be c, i, p, or m") END;
  IF ~Unit(u2) THEN Fail(21, "polout -%c: units must be c, i, p, or m") END;
  IF n = -1 THEN Fail(19, "usage: polout -%c<length><length>") END;
  plainCharWidth := w; plainCharHeight := h
END PlainSizes;

(* --name{value}: the option's name, then its value's words, separated
   by gaps of one space, on options *)
PROCEDURE Option(a: ARRAY OF CHAR);
  VAR i, start: LONGINT; name, value: LS.String; y: N.Node; g: N.GapObj;
    b: LS.Buffer;

  PROCEDURE Bad(num: INTEGER);
    VAR t: LS.String;
  BEGIN
    t := Tail(a, 2);
    LoutDiag.Begin(1, num, "error in command-line option %s", LoutDiag.fatal,
      LoutDiag.none);
    LoutDiag.S(t^); LoutDiag.End
  END Bad;

  (* a[from..to-1] *)
  PROCEDURE Part(from, to: LONGINT): LS.String;
    VAR s: LS.String; k: LONGINT;
  BEGIN
    NEW(s, to - from + 1);
    FOR k := from TO to - 1 DO s[k - from] := a[k] END;
    s[to - from] := 0X;
    RETURN s
  END Part;

  PROCEDURE Word;
  BEGIN
    IF LS.Length(b.s^) > 0 THEN
      IF L.Down(y) # y THEN
        g := L.NewGapObj(); g.hspace := 1; g.vspace := 0;
        g.pos := LoutDiag.none;
        L.Link(y, g)
      END;
      L.Link(y, L.MakeWord(N.word, b.s^, LoutDiag.none));
      LS.Clear(b)
    END
  END Word;

BEGIN
  (* The GitHub fork's dd38944 (PLAN.md, decision 44): --help and
     --version, which can't be options, as they have no value, print
     the usage message and the version on standard output, and end the
     run as -u and -V do *)
  IF LS.Equal(a, "--help") THEN
    PrintUsage(LoutIO.stdout); LoutIO.Flush(LoutIO.stdout); HALT(0)
  ELSIF LS.Equal(a, "--version") THEN
    Line(LoutIO.stdout, Version); LoutIO.Flush(LoutIO.stdout); HALT(0)
  END;
  (* sscanf(a + 2, "%[^{ ] { %[^}] }", name, value) = 2 *)
  i := 2;
  WHILE (a[i] # 0X) & (a[i] # "{") & (a[i] # " ") DO INC(i) END;
  IF i = 2 THEN Bad(24) END;
  name := Part(2, i);
  WHILE IsSpace(a[i]) DO INC(i) END;
  IF a[i] # "{" THEN Bad(24) END;
  INC(i);
  WHILE IsSpace(a[i]) DO INC(i) END;
  start := i;
  WHILE (a[i] # 0X) & (a[i] # "}") DO INC(i) END;
  IF i = start THEN Bad(24) END;
  value := Part(start, i);

  L.Link(options, L.MakeWord(N.word, name^, LoutDiag.none));
  y := L.New(N.acat); L.Link(options, y);
  LS.Clear(b); i := 0;
  WHILE value[i] # 0X DO
    CASE value[i] OF
    | " ", 9X, 0DX, 0AX, "{", "}": Word
    ELSE LS.Char(b, value[i])
    END;
    INC(i)
  END;
  Word;
  IF L.Down(y) = y THEN Bad(25) END
END Option;

PROCEDURE Dir(path: INTEGER; name: ARRAY OF CHAR);
BEGIN F.AddToPath(path, L.MakeWord(N.word, name, LoutDiag.none))
END Dir;

(* The library's part dir *)
PROCEDURE LibDir(path: INTEGER; dir: ARRAY OF CHAR);
BEGIN F.AddToPath(path, L.MakeWordThree(lib^, F.dirSep, dir))
END LibDir;

(* Parse: what each of the C's runs does before it loads the predefined
   symbols: reads the command line, sets the locale's collation, opens
   the output on the last run (runNum = runs), and puts the library on
   the search paths. LoutDiag and LoutFiles must have been initialized
   for the run. *)
PROCEDURE Parse*(runNum: INTEGER);
  VAR i, n: INTEGER; a, arg: LS.String; stdinSeen, seenBefore: BOOLEAN;
    f: INTEGER; err: LoutIO.File;
BEGIN
  backEnd := postScript;
  plainCharWidth := plainWidth; plainCharHeight := plainHeight;
  plainFormFeed := FALSE; initializeAll := FALSE; useCollate := TRUE;
  allowCrossDb := TRUE; inMemoryDbIndexes := TRUE; encapsulated := FALSE;
  safeExecution := FALSE; kern := TRUE; wordCount := FALSE;
  compress := TRUE; Ch.utf8 := FALSE;
  Dir(F.sourcePath, ""); Dir(F.databasePath, ""); Dir(F.includePath, "");

  stdinSeen := FALSE; LoutDiag.altFormat := FALSE;
  crossDbName := LS.New(crossDb); outFile := LS.New(stdoutName);
  n := 0;  (* source_file_count *)
  options := L.New(N.acat);
  i := 1;
  WHILE i < argc DO
    a := args[i];
    IF a[0] = "-" THEN
      CASE a[1] OF
      | "o":
        outFile := GetArg(i);
        IF outFile = NIL THEN Usage(7, "usage: -o <filename>") END;
        IF LS.EndsWith(outFile^, F.sourceSuffix) THEN
          LoutDiag.Begin(1, 28, "-o: output file name %s ends with %s",
            LoutDiag.fatal, LoutDiag.none);
          LoutDiag.S(outFile^); LoutDiag.S(F.sourceSuffix); LoutDiag.End
        END
      | "r": Runs(a^)
      | "s": allowCrossDb := FALSE
      | "M": inMemoryDbIndexes := FALSE
      | "k": kern := FALSE
      | "l": useCollate := FALSE
      | "L": useCollate := TRUE
      | "c":
        crossDbName := GetArg(i);
        IF crossDbName = NIL THEN Usage(8, "usage: -c <filename>") END
      | "e":
        arg := GetArg(i);
        IF arg = NIL THEN Usage(9, "usage: -e <filename>") END;
        IF runNum = 1 THEN LoutDiag.SetFile(arg^) END
      | "a": LoutDiag.altFormat := TRUE
      | "E":
        IF ~LS.Equal(a^, "-EPS") THEN Usage(10, "usage: -EPS") END;
        encapsulated := TRUE
      | "D":
        arg := GetArg(i);
        IF arg = NIL THEN Usage(11, "usage: -D <directoryname>") END;
        Dir(F.databasePath, arg^); Dir(F.sysDatabasePath, arg^)
      | "C":
        arg := GetArg(i);
        IF arg = NIL THEN Usage(12, "usage: -C <directoryname>") END;
        Dir(F.mappingPath, arg^)
      | "F":
        arg := GetArg(i);
        IF arg = NIL THEN Usage(13, "usage: -F <directoryname>") END;
        Dir(F.fontPath, arg^)
      | "H":
        arg := GetArg(i);
        IF arg = NIL THEN Usage(14, "usage: -H <directoryname>") END;
        Dir(F.hyphPath, arg^)
      | "I":
        arg := GetArg(i);
        IF arg = NIL THEN Usage(15, "usage: -I <directoryname>") END;
        Dir(F.includePath, arg^); Dir(F.sysIncludePath, arg^)
      | "i":
        arg := GetArg(i);
        IF arg = NIL THEN Usage(16, "usage: -i <filename>") END;
        arg := StripSuffix(arg^);
        f := F.DefineFile(arg^, "", LoutDiag.none, F.sourceFile,
          F.sysIncludePath)
      | "h":
        IF F.FirstFile(F.hyphFile) # F.noFile THEN
          Usage(17, "two -h options illegal")
        END;
        arg := GetArg(i);
        IF arg = NIL THEN Usage(18, "usage: -h <filename>") END;
        f := F.DefineFile(arg^, "", LoutDiag.none, F.hyphFile, F.includePath);
        f := F.DefineFile(arg^, hyphSuffix, LoutDiag.none, F.hyphPackedFile,
          F.includePath)
      | "t": useTexture := FALSE
      | "V": err := LoutIO.stderr; PrintVersion(err); HALT(0)
      | "w": wordCount := TRUE
      | "Z": backEnd := pdf
      | "P", "p":
        IF LS.Equal(a^, "-PDF") THEN backEnd := pdf
        ELSE
          IF a[1] = "P" THEN plainFormFeed := TRUE END;
          backEnd := plain;
          IF a[2] # 0X THEN PlainSizes(a^) END
        END
      | "x": initializeAll := TRUE; allowCrossDb := FALSE
      | "z":
        (* polout's own: readable PDF, for tests (PLAN.md, decision 8) *)
        IF a[2] # 0X THEN Usage(36, "usage: -z") END;
        compress := FALSE
      | "8":
        (* polout's own: the input is UTF-8 (PLAN.md, decision 29) *)
        IF a[2] # 0X THEN Usage(35, "usage: -8") END;
        Ch.utf8 := TRUE
      | "u": err := LoutIO.stderr; PrintUsage(err); HALT(0)
      | "d":
        LoutDiag.Begin(1, 4, "%s - debug flags not implemented",
          LoutDiag.fatal, LoutDiag.none);
        LoutDiag.S(a^); LoutDiag.End
      | "m": MemCheck(a^)
      | 0X:
        IF stdinSeen THEN
          LoutDiag.Error(1, 23, "standard input specified twice",
            LoutDiag.fatal, LoutDiag.none)
        END;
        stdinSeen := TRUE;
        f := F.DefineFile(F.stdinName, "", LoutDiag.none, F.sourceFile,
          F.sourcePath);
        INC(n)
      | "-": Option(a^)
      | "S": safeExecution := TRUE
      | "U": safeExecution := FALSE
      ELSE
        LoutDiag.Begin(1, 26, "unknown command line flag %s",
          LoutDiag.fatalWithUsage, LoutDiag.none);
        LoutDiag.S(a^); LoutDiag.End
      END
    ELSE
      arg := StripSuffix(a^);
      f := F.DefineFile(arg^, "", LoutDiag.none, F.sourceFile,
        F.sourcePath);
      INC(n)
    END;
    INC(i)
  END;
  IF runs = 0 THEN runs := 1 END;

  IF useCollate & ~LoutLibc.SetCollate() THEN
    (* the C library then collates by byte, and the run goes on *)
    seenBefore := LoutDiag.Seen();
    LoutDiag.Error(1, 30, "unable to initialize collation", LoutDiag.warn,
      LoutDiag.none);
    LoutDiag.Excuse(seenBefore)
  END;

  (* the last run writes the output; the others write nothing *)
  out := NIL;
  IF runNum = runs THEN
    IF LS.Equal(outFile^, stdoutName) THEN out := LoutIO.stdout
    ELSE
      out := LoutIO.Open(outFile^, "w");
      IF out = NIL THEN
        LoutDiag.Begin(1, 27, "cannot open output file %s", LoutDiag.fatal,
          LoutDiag.none);
        LoutDiag.S(outFile^); LoutDiag.End
      END
    END
  END;

  F.SetLibrary(lib^);
  LibDir(F.fontPath, fontDir); LibDir(F.hyphPath, hyphDir);
  LibDir(F.mappingPath, mapsDir); LibDir(F.sysDatabasePath, dataDir);
  LibDir(F.databasePath, dataDir); LibDir(F.sysIncludePath, inclDir);
  LibDir(F.includePath, inclDir);

  IF n = 0 THEN
    f := F.DefineFile(F.stdinName, "", LoutDiag.none, F.sourceFile,
      F.sourcePath)
  END
END Parse;

PROCEDURE Init;
  VAR i: INTEGER; n: LONGINT;
BEGIN
  argc := LoutLibc.ArgCount();
  NEW(args, argc);
  FOR i := 0 TO argc - 1 DO
    NEW(args[i], LoutLibc.ArgLength(i) + 1); LoutLibc.GetArg(i, args[i]^)
  END;
  n := LoutLibc.EnvLength(libEnv);
  IF n >= 0 THEN NEW(lib, n + 1); LoutLibc.GetEnv(libEnv, lib^)
  ELSE lib := LS.New(LoutConfig.LibDir)
  END;
  runs := 0; useTexture := TRUE; out := NIL;
  LoutDiag.PrintUsage := PrintUsage
END Init;

BEGIN
  Init
END LoutCommand.
