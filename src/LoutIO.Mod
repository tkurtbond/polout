MODULE LoutIO;
(* LoutIO: polout's files, read and written as lout's are, through C's
   stdio (LoutLibc), for the reasons LoutLibc.c gives: the same
   buffering, getc and ungetc, seeking and its failure on a pipe,
   standard input as a file, and every file flushed at exit, as a fatal
   error needs (z28.c exits with lout's output files part written, and
   what they hold then is part of what the tests compare).

   A File is NIL where the C's FILE * is NULL. The C's "r" and "w" modes
   are its READ_FILE and WRITE_FILE (externs.h); on the hosts text and
   binary are the same.

   ReadLine is z45.c's ReadOneLine.

   New code for polout, under the GNU General Public License, version 3
   or later (COPYING). *)

IMPORT LoutLibc, LS := LoutStrings;

CONST
  eof* = -1;  (* what Get gives at the end *)
  (* Seek's whence *)
  fromStart* = LoutLibc.fromStart; fromHere* = LoutLibc.fromHere;
  fromEnd* = LoutLibc.fromEnd;

TYPE
  File* = POINTER TO FileDesc;
  FileDesc = RECORD
    s: LoutLibc.Stream;
    prev, next: File  (* in open, if Open opened it and it is open *)
  END;

VAR
  stdin-, stdout-, stderr-: File;
  (* The files Open opened that are not closed, for CloseAll: a ring
     through its own head, so a file is taken out with no search *)
  open: File;

PROCEDURE Wrap(s: LoutLibc.Stream): File;
  VAR f: File;
BEGIN
  NEW(f); f.s := s; RETURN f
END Wrap;

(* f in open, for CloseAll *)
PROCEDURE Register(f: File);
BEGIN
  f.next := open.next; f.prev := open;
  open.next.prev := f; open.next := f
END Register;

(* fopen(name, mode), mode "r" or "w" (or "a"): the file, or NIL *)
PROCEDURE Open*(name, mode: ARRAY OF CHAR): File;
  VAR s: LoutLibc.Stream; f: File;
BEGIN
  s := LoutLibc.Open(name, mode);
  IF s = 0 THEN RETURN NIL END;
  f := Wrap(s); Register(f); RETURN f
END Open;

(* A new file for writing and reading back, removed when it is closed,
   or NIL *)
PROCEDURE Temp*(): File;
  VAR s: LoutLibc.Stream; f: File;
BEGIN
  s := LoutLibc.Temp();
  IF s = 0 THEN RETURN NIL END;
  f := Wrap(s); Register(f); RETURN f
END Temp;

(* Closes f, which can't then be used; FALSE if writing what was left
   failed *)
PROCEDURE Close*(f: File): BOOLEAN;
  VAR ok: BOOLEAN;
BEGIN
  IF f.next # NIL THEN
    f.prev.next := f.next; f.next.prev := f.prev;
    f.next := NIL; f.prev := NIL
  END;
  ok := LoutLibc.Close(f.s); f.s := 0; RETURN ok
END Close;

(* Closes every file Open opened that is still open, the latest first,
   as a program ends. C's exit would only flush them, and the C programs
   leave it at that (lout after a fatal error, prg2lout always); closing
   writes the same, and leaves no descriptor open for valgrind's
   --track-fds to report (make valgrind). A failure to write is
   ignored, as exit ignores it. *)
PROCEDURE CloseAll*;
BEGIN
  WHILE open.next # open DO
    IF Close(open.next) THEN END
  END
END CloseAll;

PROCEDURE Flush*(f: File);
BEGIN LoutLibc.Flush(f.s)
END Flush;

(* The next byte, 0..255, or eof *)
PROCEDURE Get*(f: File): INTEGER;
BEGIN RETURN LoutLibc.Get(f.s)
END Get;

(* Gives c, a byte Get gave, back, to be got again *)
PROCEDURE Unget*(f: File; c: INTEGER);
BEGIN LoutLibc.Unget(c, f.s)
END Unget;

(* Up to len bytes into buf[pos..]: how many, fewer only at the end *)
PROCEDURE Read*(f: File; VAR buf: ARRAY OF CHAR; pos, len: LONGINT): LONGINT;
BEGIN RETURN LoutLibc.Read(buf, pos, len, f.s)
END Read;

(* ReadOneLine: the next line of f into b, without its end (LF, CR, or
   either followed by the other); FALSE at the end of f, with nothing
   read. The C stops a line at 510 bytes and gives the rest as the next
   line; no file it reads this way (character maps and font metrics)
   has lines so long, and here a line has no limit. *)
PROCEDURE ReadLine*(f: File; VAR b: LS.Buffer): BOOLEAN;
  VAR c, d: INTEGER;
BEGIN
  LS.Clear(b);
  c := Get(f);
  WHILE (c # eof) & (c # 0AH) & (c # 0DH) DO
    LS.Char(b, CHR(c)); c := Get(f)
  END;
  IF c = 0AH THEN
    d := Get(f); IF d # 0DH THEN Unget(f, d) END
  ELSIF c = 0DH THEN
    d := Get(f); IF d # 0AH THEN Unget(f, d) END
  END;
  RETURN (c # eof) OR (b.len > 0)
END ReadLine;

PROCEDURE Char*(f: File; c: CHAR);
BEGIN LoutLibc.Put(c, f.s)
END Char;

(* s up to its 0X, or the whole of it if it has none *)
PROCEDURE String*(f: File; s: ARRAY OF CHAR);
  VAR n, w: LONGINT;
BEGIN
  n := 0; WHILE (n < LEN(s)) & (s[n] # 0X) DO INC(n) END;
  w := LoutLibc.Write(s, 0, n, f.s)
END String;

(* len bytes of buf from buf[pos], 0X or not *)
PROCEDURE Bytes*(f: File; VAR buf: ARRAY OF CHAR; pos, len: LONGINT);
  VAR w: LONGINT;
BEGIN w := LoutLibc.Write(buf, pos, len, f.s)
END Bytes;

PROCEDURE Ln*(f: File);
BEGIN LoutLibc.Put(0AX, f.s)
END Ln;

(* fseek: TRUE if it worked *)
PROCEDURE Seek*(f: File; offset: LONGINT; whence: INTEGER): BOOLEAN;
BEGIN RETURN LoutLibc.Seek(f.s, offset, whence)
END Seek;

(* ftell: -1 where it fails, as on a pipe *)
PROCEDURE Tell*(f: File): LONGINT;
BEGIN RETURN LoutLibc.Tell(f.s)
END Tell;

PROCEDURE Error*(f: File): BOOLEAN;
BEGIN RETURN LoutLibc.Error(f.s)
END Error;

BEGIN
  NEW(open); open.next := open; open.prev := open;
  stdin := Wrap(LoutLibc.Stdin());
  stdout := Wrap(LoutLibc.Stdout());
  stderr := Wrap(LoutLibc.Stderr())
END LoutIO.
