MODULE LoutDiag;
(* LoutDiag: polout's diagnostics, as z28.c's Error writes them, and
   positions in the input (externs.h's FILE_POS).

   A message is built in pieces. Begin takes what the C's Error takes but
   its arguments: the message's set and number (kept so that each message
   can be traced to the C, and catalogues could return), its text, with
   the C's printf directives, its kind, and where in the input it is.
   S, I, C and R give the arguments, in order, and End writes the message
   (or holds it, inside an error block) as Error does:

     Begin(3, 2, "too many files (maximum is %d)", fatal, none); I(n); End

   Error is Begin and End, for a message with no arguments. The
   directives are those the C's messages use: %s, %d, %u, %o, %c and %%,
   each with an optional width (right-justified, padded with spaces),
   and %.<n>f.

   A fatal error (fatal, fatalWithUsage, intern) writes what is held,
   then the message, and ends the run with status 1 through the
   runtime's exit, as the C's exit(1) does: C's stdio, and so every
   LoutIO file, is flushed (LoutIO). It is bad input, not a programmer
   error, so it never halts.

   What a message says of a file is z03's to say. LoutFiles sets the
   procedure variables FileName (FullFileName) and FileSource
   (EchoFileSource) to say it, and the command line sets PrintUsage.
   Until then a file is known by its number.

   The C's fixed limits that show in messages are kept (20 error
   blocks, 20 held messages); its message buffers of MAX_BUFF (512)
   bytes, which a long message overran, are not (PLAN.md, upstream
   bugs).

   Halts (PLAN.md, "Halt codes"):
     101  an argument missing, of the wrong type for its directive, or
          left over; or a directive this module does not know
     102  Begin while a message is being built, or S, I, C, R or End
          without Begin
     103  LeaveErrorBlock without EnterErrorBlock, or one discarding
          the messages of a block they were to be printed from, or
          Unsilence without Silence
     104  CheckErrorBlocks with error blocks or a Silence left open

   Translated to Oberon-2 for polout from Basser Lout 3.41's z28.c, and
   EchoFileLine and EchoAltFilePos from z03.c:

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

IMPORT Platform, LoutIO, LS := LoutStrings;

CONST
  (* the kinds of message, externs.h's etype *)
  warn* = 0; fatal* = 1; fatalWithUsage* = 2; intern* = 3;

  BadArgument = 101; NotBuilding = 102; BadBlock = 103; OpenBlocks = 104;

  maxBlocks = 20;   (* MAX_BLOCKS: error blocks open at once *)
  maxHeld = 20;     (* MAX_ERRORS: messages held at once *)
  maxArgs = 8;      (* the C's messages have at most six *)

  noFile* = 0;      (* NO_FILE *)

  (* an argument's type *)
  str = 0; int = 1; chr = 2; real = 3;

TYPE
  (* FILE_POS: a file number, then line and column from 1 (0 when
     unknown). The C kept them in 16, 20 and 12 bits, and a line or
     column past those wrapped; polout's do not (PLAN.md, upstream
     bugs). *)
  Pos* = RECORD
    file*: INTEGER;
    line*, col*: LONGINT
  END;

  Arg = RECORD
    type: INTEGER;
    s: LS.String;
    i: LONGINT;
    c: CHAR;
    r: LONGREAL
  END;

  Held = RECORD
    text: LS.String;
    file: INTEGER
  END;

VAR
  none-: Pos;  (* no_fpos *)

  (* -a: messages as file:line:col: text, without file banners *)
  altFormat*: BOOLEAN;

  (* FullFileName of file number f, and EchoFileSource: what a banner
     says of where file f came from, each appended to b; called only
     for f > 0, since for no file the C's EchoFileSource says nothing *)
  FileName*, FileSource*: PROCEDURE (VAR b: LS.Buffer; f: INTEGER);
  (* PrintUsage, for fatalWithUsage *)
  PrintUsage*: PROCEDURE (f: LoutIO.File);
  (* What must be done before a fatal error closes the files: the
     PostScript back end writes out the output it holds back *)
  AtFatal*: PROCEDURE;

  out: LoutIO.File;      (* fp: where messages go; NIL until first used *)
  named: BOOLEAN;        (* -e has been given *)
  seen: BOOLEAN;         (* error_seen *)
  printBlock: ARRAY maxBlocks OF BOOLEAN;
  startBlock: ARRAY maxBlocks OF INTEGER;
  blockTop: INTEGER;
  held: ARRAY maxHeld OF Held;
  heldTop: INTEGER;
  silent: INTEGER;       (* polout's own: Silence's depth *)
  bannerFile: INTEGER;   (* CurrentFileNum *)

  (* the message being built *)
  building: BOOLEAN;
  mSet, mNum, mKind: INTEGER;
  mFormat: LS.String;
  mPos: Pos;
  args: ARRAY maxArgs OF Arg;
  argTop: INTEGER;

(* Positions *)

PROCEDURE SetPos*(VAR p: Pos; file: INTEGER; line, col: LONGINT);
BEGIN p.file := file; p.line := line; p.col := col
END SetPos;

PROCEDURE NumberName(VAR b: LS.Buffer; f: INTEGER);
BEGIN LS.Append(b, "file "); LS.Int(b, f)
END NumberName;

PROCEDURE NoSource(VAR b: LS.Buffer; f: INTEGER);
BEGIN LS.Append(b, " file "); LS.Int(b, f)
END NoSource;

(* EchoFileLine: "line,col", or nothing if p has no file or line *)
PROCEDURE FileLine*(VAR b: LS.Buffer; p: Pos);
BEGIN
  IF (p.file > 0) & (p.line # 0) THEN
    LS.Int(b, p.line); LS.Char(b, ","); LS.Int(b, p.col)
  END
END FileLine;

(* EchoAltFilePos: "name:line:col", "name", or nothing *)
PROCEDURE AltFilePos*(VAR b: LS.Buffer; p: Pos);
BEGIN
  IF p.file > 0 THEN
    FileName(b, p.file);
    IF p.line # 0 THEN
      LS.Char(b, ":"); LS.Int(b, p.line); LS.Char(b, ":"); LS.Int(b, p.col)
    END
  END
END AltFilePos;

(* Where messages go *)

PROCEDURE Out(): LoutIO.File;
BEGIN
  IF out = NIL THEN out := LoutIO.stderr END;
  RETURN out
END Out;

(* ErrorSeen: TRUE once a warning has been written or held *)
PROCEDURE Seen*(): BOOLEAN;
BEGIN RETURN seen
END Seen;

(* PrintFileBanner: "polout" and where file f came from, unless the
   last banner was f's *)
PROCEDURE Banner(f: INTEGER);
  VAR b: LS.Buffer;
BEGIN
  IF f # bannerFile THEN
    LS.Clear(b); LS.Append(b, "polout");
    IF f > 0 THEN FileSource(b, f) END; LS.Char(b, ":");
    LoutIO.String(Out(), b.s^); LoutIO.Ln(Out());
    bannerFile := f
  END
END Banner;

(* Building a message *)

PROCEDURE Begin*(set, num: INTEGER; fmt: ARRAY OF CHAR; kind: INTEGER; pos: Pos);
BEGIN
  ASSERT(~building, NotBuilding);
  ASSERT((kind >= warn) & (kind <= intern), BadArgument);
  building := TRUE;
  mSet := set; mNum := num; mFormat := LS.New(fmt); mKind := kind; mPos := pos;
  argTop := 0
END Begin;

PROCEDURE Push(type: INTEGER);
BEGIN
  ASSERT(building, NotBuilding);
  ASSERT(argTop < maxArgs, BadArgument);
  args[argTop].type := type; INC(argTop)
END Push;

(* an argument for %s *)
PROCEDURE S*(s: ARRAY OF CHAR);
BEGIN Push(str); args[argTop - 1].s := LS.New(s)
END S;

(* an argument for %d, %u or %o *)
PROCEDURE I*(i: LONGINT);
BEGIN Push(int); args[argTop - 1].i := i
END I;

(* an argument for %c *)
PROCEDURE C*(c: CHAR);
BEGIN Push(chr); args[argTop - 1].c := c
END C;

(* an argument for %.<n>f *)
PROCEDURE R*(r: LONGREAL);
BEGIN Push(real); args[argTop - 1].r := r
END R;

(* text, right-justified in width places *)
PROCEDURE Pad(VAR b: LS.Buffer; VAR text: LS.Buffer; width: LONGINT);
BEGIN
  WHILE width > text.len DO LS.Char(b, " "); DEC(width) END;
  LS.Append(b, text.s^)
END Pad;

PROCEDURE Octal(VAR b: LS.Buffer; i: LONGINT);
BEGIN
  IF i >= 8 THEN Octal(b, i DIV 8) END;
  LS.Char(b, CHR(ORD("0") + i MOD 8))
END Octal;

(* The message: mFormat with the arguments in place of its directives *)
PROCEDURE Format(VAR b: LS.Buffer);
  VAR i, n, width, prec: LONGINT; t: LS.Buffer; c: CHAR;

  PROCEDURE Next(type: INTEGER);
  BEGIN
    ASSERT((n < argTop) & (args[n].type = type), BadArgument);
    INC(n)
  END Next;

  (* %u and %o print a C unsigned int *)
  PROCEDURE Unsigned(i: LONGINT): LONGINT;
  BEGIN
    IF i < 0 THEN i := i MOD 100000000H END;
    RETURN i
  END Unsigned;

BEGIN
  LS.Clear(t);
  i := 0; n := 0;
  WHILE mFormat[i] # 0X DO
    IF mFormat[i] # "%" THEN LS.Char(b, mFormat[i]); INC(i)
    ELSE
      INC(i); width := 0; prec := -1;
      WHILE (mFormat[i] >= "0") & (mFormat[i] <= "9") DO
        width := width * 10 + ORD(mFormat[i]) - ORD("0"); INC(i)
      END;
      IF mFormat[i] = "." THEN
        INC(i); prec := 0;
        WHILE (mFormat[i] >= "0") & (mFormat[i] <= "9") DO
          prec := prec * 10 + ORD(mFormat[i]) - ORD("0"); INC(i)
        END
      END;
      c := mFormat[i]; INC(i);
      LS.Truncate(t, 0);
      CASE c OF
      | "%": LS.Char(t, "%")
      | "s": Next(str); LS.Append(t, args[n - 1].s^)
      | "d": Next(int); LS.Int(t, args[n - 1].i)
      | "u": Next(int); LS.Int(t, Unsigned(args[n - 1].i))
      | "o": Next(int); Octal(t, Unsigned(args[n - 1].i))
      | "c": Next(chr); LS.Char(t, args[n - 1].c)
      | "f":
        Next(real);
        IF prec < 0 THEN prec := 6 END;
        LS.Fixed(t, args[n - 1].r, SHORT(prec))
      ELSE HALT(BadArgument)
      END;
      Pad(b, t, width)
    END
  END;
  ASSERT(n = argTop, BadArgument)
END Format;

(* Error blocks *)

(* Writes the innermost block's messages if commit, else forgets them *)
PROCEDURE LeaveErrorBlock*(commit: BOOLEAN);
  VAR i: INTEGER;
BEGIN
  ASSERT(blockTop > 0, BadBlock);
  ASSERT(commit OR ~printBlock[blockTop - 1], BadBlock);
  IF commit THEN
    FOR i := startBlock[blockTop - 1] TO heldTop - 1 DO
      IF ~altFormat THEN Banner(held[i].file) END;
      LoutIO.String(Out(), held[i].text^)
    END
  END;
  DEC(blockTop);
  heldTop := startBlock[blockTop]
END LeaveErrorBlock;

(* The fatal kinds: everything held, then the message, then exit(1) *)
PROCEDURE Fatal(VAR text: LS.Buffer; kind: INTEGER; pos: Pos);
  VAR b, place: LS.Buffer; p: PROCEDURE;
BEGIN
  WHILE blockTop > 0 DO LeaveErrorBlock(TRUE) END;
  LS.Clear(b); LS.Clear(place);
  IF altFormat THEN
    AltFilePos(b, pos);
    IF kind = intern THEN LS.Append(b, " internal error: ")
    ELSE LS.Append(b, ": fatal error: ")
    END
  ELSE
    Banner(pos.file);
    LS.Append(b, "  "); FileLine(place, pos); Pad(b, place, 6);
    IF kind = intern THEN LS.Append(b, " internal error: ")
    ELSE LS.Append(b, ": fatal error: ")
    END
  END;
  LS.Append(b, text.s^);
  LoutIO.String(Out(), b.s^); LoutIO.Ln(Out());
  IF (kind = fatalWithUsage) & (PrintUsage # NIL) THEN PrintUsage(Out()) END;
  IF AtFatal # NIL THEN
    p := AtFatal; AtFatal := NIL;  (* once, though p meet a fatal error *)
    p
  END;
  LoutIO.CloseAll;
  Platform.Exit(1)
END Fatal;

(* Writes the message, or holds it, or ends the run, as its kind says *)
PROCEDURE End*;
  VAR text, b, place: LS.Buffer; kind: INTEGER; pos: Pos;
BEGIN
  ASSERT(building, NotBuilding);
  LS.Clear(text); Format(text);
  kind := mKind; pos := mPos;
  building := FALSE;
  IF kind # warn THEN Fatal(text, kind, pos)
  ELSE
    LS.Clear(b);
    IF altFormat THEN AltFilePos(b, pos)
    ELSE LS.Clear(place); FileLine(place, pos); LS.Append(b, "  "); Pad(b, place, 6)
    END;
    LS.Append(b, ": "); LS.Append(b, text.s^); LS.Char(b, 0AX);
    IF silent > 0 THEN (* dropped, not held: see Silence *)
    ELSIF (blockTop = 0) OR printBlock[blockTop - 1] THEN
      IF ~altFormat THEN Banner(pos.file) END;
      LoutIO.String(Out(), b.s^)
    ELSIF heldTop < maxHeld THEN
      held[heldTop].text := LS.Result(b); held[heldTop].file := pos.file;
      INC(heldTop)
    ELSE Begin(28, 6, "too many error messages", fatal, pos); End
    END;
    seen := TRUE
  END
END End;

(* A message with no arguments *)
PROCEDURE Error*(set, num: INTEGER; fmt: ARRAY OF CHAR; kind: INTEGER; pos: Pos);
BEGIN Begin(set, num, fmt, kind, pos); End
END Error;

PROCEDURE EnterErrorBlock*(print: BOOLEAN);
BEGIN
  IF blockTop < maxBlocks THEN
    printBlock[blockTop] := print; startBlock[blockTop] := heldTop;
    INC(blockTop)
  ELSE Error(28, 3, "too many levels of error messages", fatal, none)
  END
END EnterErrorBlock;

(* polout's own. Until the matching Unsilence, warnings are dropped,
   neither written nor held, whatever block is open; fatal errors are
   still fatal. For what is done twice, once only to be read, whose
   messages the other doing gives (@Bookmark's title). A block that
   is never to be printed would drop them too, but holds them till it
   is left, and the C's twenty held messages were too few for a
   sub-subsection's title on a first run (POLOUT-BUGS.md, bug 4) *)
PROCEDURE Silence*;
BEGIN INC(silent)
END Silence;

PROCEDURE Unsilence*;
BEGIN ASSERT(silent > 0, BadBlock); DEC(silent)
END Unsilence;

(* At the end of the run: every block has been left, and no silence
   is left open *)
PROCEDURE CheckErrorBlocks*;
BEGIN ASSERT((blockTop = 0) & (silent = 0), OpenBlocks)
END CheckErrorBlocks;

(* polout's own. Seen() is as it was, seenBefore, before a warning that
   is not about the document. The parser ends a run whose definitions
   gave a warning, and in the C a warning about the locale, given before
   any file was read, ended it too (PLAN.md, upstream bug 88) *)
PROCEDURE Excuse*(seenBefore: BOOLEAN);
BEGIN ASSERT(~building, NotBuilding); seen := seenBefore
END Excuse;

(* ErrorInit, which each run begins with: no error seen, no error block
   open, no file's banner written. Unlike the C's, it leaves the -e file
   open, so that every run's messages go to it: the C forgot the file at
   each run, and with -r and -e opened it again over itself, and lost
   the last run's messages (PLAN.md, upstream bug 8). *)
PROCEDURE Init*;
BEGIN
  ASSERT(~building, NotBuilding);
  seen := FALSE; blockTop := 0; heldTop := 0; silent := 0; bannerFile := -1
END Init;

(* ErrorSetFile: -e name, given once in a run of polout, however many
   runs -r asks for. A second -e is reported in the first's file, a file
   that can't be opened on standard error, as in the C. *)
PROCEDURE SetFile*(name: ARRAY OF CHAR);
BEGIN
  IF named THEN
    Error(28, 1, "-e argument appears twice in command line", fatal, none)
  ELSE
    named := TRUE;
    out := LoutIO.Open(name, "w");
    IF out = NIL THEN
      Begin(28, 2, "cannot open error file %s", fatal, none); S(name); End
    END
  END
END SetFile;

BEGIN
  none.file := noFile; none.line := 0; none.col := 0;
  altFormat := FALSE;
  FileName := NumberName; FileSource := NoSource; PrintUsage := NIL;
  AtFatal := NIL;
  out := NIL; named := FALSE; seen := FALSE; blockTop := 0; heldTop := 0; silent := 0;
  bannerFile := -1;
  building := FALSE
END LoutDiag.
