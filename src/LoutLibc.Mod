MODULE LoutLibc;
(* LoutLibc: the C library's stdio, stat, setlocale and strcoll, which
   neither poc's runtime nor the po* libraries give as lout uses them
   (PLAN.md, "Design"); its part in C, LoutLibc.c, says why each is
   needed. Only LoutIO uses the stdio procedures; the others use
   LoutIO's files.

   A stream is an address, NIL (0) for none. Text going to C must end
   in 0X, which is checked.

   Halts (PLAN.md, "Halt codes"): 100, text given to C with no 0X.

   New code for polout, under the GNU General Public License, version 3
   or later (COPYING). *)

IMPORT SYSTEM;

CONST
  NoTerminator = 100;
  (* Seek's whence *)
  fromStart* = 0; fromHere* = 1; fromEnd* = 2;

TYPE
  Stream* = SYSTEM.ADDRESS;

PROCEDURE ["C", "LoutLibc.-stdin"] CStdin(): SYSTEM.ADDRESS;
PROCEDURE ["C", "LoutLibc.-stdout"] CStdout(): SYSTEM.ADDRESS;
PROCEDURE ["C", "LoutLibc.-stderr"] CStderr(): SYSTEM.ADDRESS;
PROCEDURE ["C", "LoutLibc.-fopen"] CFOpen(name, mode: ARRAY OF CHAR): SYSTEM.ADDRESS;
PROCEDURE ["C", "LoutLibc.-fclose"] CFClose(f: SYSTEM.ADDRESS): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-fflush"] CFFlush(f: SYSTEM.ADDRESS): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-getc"] CGetc(f: SYSTEM.ADDRESS): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-ungetc"] CUngetc(c: SYSTEM.INT32; f: SYSTEM.ADDRESS): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-putc"] CPutc(c: SYSTEM.INT32; f: SYSTEM.ADDRESS): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-fread"] CFRead(VAR buf: ARRAY OF CHAR;
  pos, len: LONGINT; f: SYSTEM.ADDRESS): LONGINT;
PROCEDURE ["C", "LoutLibc.-fwrite"] CFWrite(VAR buf: ARRAY OF CHAR;
  pos, len: LONGINT; f: SYSTEM.ADDRESS): LONGINT;
PROCEDURE ["C", "LoutLibc.-fseek"] CFSeek(f: SYSTEM.ADDRESS; offset: LONGINT;
  whence: SYSTEM.INT32): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-ftell"] CFTell(f: SYSTEM.ADDRESS): LONGINT;
PROCEDURE ["C", "LoutLibc.-ferror"] CFError(f: SYSTEM.ADDRESS): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-remove"] CRemove(name: ARRAY OF CHAR): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-rename"] CRename(from, to: ARRAY OF CHAR): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-mtime"] CMTime(name: ARRAY OF CHAR; VAR t: LONGINT): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-setlocale"] CSetLocale(): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-strcoll"] CStrColl(a, b: ARRAY OF CHAR): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-strcollcmp"] CStrCollCmp(a, b: ARRAY OF CHAR): SYSTEM.INT32;

PROCEDURE Check(VAR s: ARRAY OF CHAR);
  VAR i: LONGINT;
BEGIN
  i := 0; WHILE (i < LEN(s)) & (s[i] # 0X) DO INC(i) END;
  ASSERT(i < LEN(s), NoTerminator)
END Check;

PROCEDURE Stdin*(): Stream;
BEGIN RETURN CStdin()
END Stdin;

PROCEDURE Stdout*(): Stream;
BEGIN RETURN CStdout()
END Stdout;

PROCEDURE Stderr*(): Stream;
BEGIN RETURN CStderr()
END Stderr;

(* fopen(name, mode): the stream, or 0 *)
PROCEDURE Open*(name, mode: ARRAY OF CHAR): Stream;
BEGIN Check(name); Check(mode); RETURN CFOpen(name, mode)
END Open;

PROCEDURE Close*(f: Stream): BOOLEAN;
BEGIN RETURN CFClose(f) = 0
END Close;

PROCEDURE Flush*(f: Stream);
  VAR r: SYSTEM.INT32;
BEGIN r := CFFlush(f)
END Flush;

(* getc: the byte, 0..255, or -1 at the end *)
PROCEDURE Get*(f: Stream): INTEGER;
BEGIN RETURN CGetc(f)
END Get;

PROCEDURE Unget*(c: INTEGER; f: Stream);
  VAR r: SYSTEM.INT32;
BEGIN r := CUngetc(c, f)
END Unget;

PROCEDURE Put*(c: CHAR; f: Stream);
  VAR r: SYSTEM.INT32;
BEGIN r := CPutc(ORD(c), f)
END Put;

(* fread of up to len bytes into buf[pos..]: how many *)
PROCEDURE Read*(VAR buf: ARRAY OF CHAR; pos, len: LONGINT; f: Stream): LONGINT;
BEGIN
  ASSERT((pos >= 0) & (len >= 0) & (pos + len <= LEN(buf)));
  RETURN CFRead(buf, pos, len, f)
END Read;

(* fwrite of len bytes from buf[pos..]: how many *)
PROCEDURE Write*(VAR buf: ARRAY OF CHAR; pos, len: LONGINT; f: Stream): LONGINT;
BEGIN
  ASSERT((pos >= 0) & (len >= 0) & (pos + len <= LEN(buf)));
  RETURN CFWrite(buf, pos, len, f)
END Write;

(* fseek: TRUE if it worked *)
PROCEDURE Seek*(f: Stream; offset: LONGINT; whence: INTEGER): BOOLEAN;
BEGIN RETURN CFSeek(f, offset, whence) = 0
END Seek;

(* ftell: -1 where it fails, as on a pipe *)
PROCEDURE Tell*(f: Stream): LONGINT;
BEGIN RETURN CFTell(f)
END Tell;

PROCEDURE Error*(f: Stream): BOOLEAN;
BEGIN RETURN CFError(f) # 0
END Error;

PROCEDURE Remove*(name: ARRAY OF CHAR): BOOLEAN;
BEGIN Check(name); RETURN CRemove(name) = 0
END Remove;

PROCEDURE Rename*(from, to: ARRAY OF CHAR): BOOLEAN;
BEGIN Check(from); Check(to); RETURN CRename(from, to) = 0
END Rename;

(* stat's st_mtime of name, in seconds, or FALSE if stat fails *)
PROCEDURE ModTime*(name: ARRAY OF CHAR; VAR t: LONGINT): BOOLEAN;
  VAR r: SYSTEM.INT32; x: LONGINT;  (* int64_t *)
BEGIN
  Check(name); x := 0; r := CMTime(name, x); t := x;
  RETURN r = 0
END ModTime;

(* setlocale(LC_ALL, ""), as lout does at start with USELOC *)
PROCEDURE SetLocale*(): BOOLEAN;
BEGIN RETURN CSetLocale() # 0
END SetLocale;

(* strcoll(a, b) in the locale SetLocale set *)
PROCEDURE Collate*(a, b: ARRAY OF CHAR): INTEGER;
BEGIN Check(a); Check(b); RETURN CStrColl(a, b)
END Collate;

(* z39.c's strcollcmp: the order of two index lines, by their three
   tab-separated fields with strcoll, then whole with strcmp; 0 only if
   they are equal *)
PROCEDURE CollateLines*(a, b: ARRAY OF CHAR): INTEGER;
BEGIN Check(a); Check(b); RETURN CStrCollCmp(a, b)
END CollateLines;

END LoutLibc.
