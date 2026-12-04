MODULE LoutLibc;
(* LoutLibc: the C library's stdio, stat, setlocale, strcoll and
   getenv, the command line's arguments, and sscanf of -p's lengths,
   which neither poc's runtime nor the po* libraries give as lout uses
   them (PLAN.md, "Design"); its part in C, LoutLibc.c, says why each is
   needed. Only LoutIO uses the stdio procedures; the others use
   LoutIO's files.

   A stream is an address, NIL (0) for none. Text going to C must end
   in 0X, which is checked.

   Halts (PLAN.md, "Halt codes"): 100, text given to C with no 0X.

   New code for polout, under the GNU General Public License, version 3
   or later (COPYING). *)

IMPORT SYSTEM, Args;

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
PROCEDURE ["C", "LoutLibc.-tmpfile"] CTmpFile(): SYSTEM.ADDRESS;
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
PROCEDURE ["C", "LoutLibc.-setmessages"] CSetMessages(): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-setcollate"] CSetCollate(): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-strcoll"] CStrColl(a, b: ARRAY OF CHAR): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-strcollcmp"] CStrCollCmp(a, b: ARRAY OF CHAR): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-getenv"] CGetEnv(name: ARRAY OF CHAR): SYSTEM.ADDRESS;
PROCEDURE ["C", "LoutLibc.-cstrlen"] CStrLen(s: SYSTEM.ADDRESS): LONGINT;
PROCEDURE ["C", "LoutLibc.-cstrcpy"] CStrCpy(VAR buf: ARRAY OF CHAR; s: SYSTEM.ADDRESS);
PROCEDURE ["C", "LoutLibc.-plainlengths"] CPlainLengths(s: ARRAY OF CHAR;
  VAR w, h: SYSTEM.INT32; VAR u1, u2: CHAR): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-scanfloat"] CScanFloat(s: ARRAY OF CHAR;
  pos: LONGINT; VAR f: REAL): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-scanfloatn"] CScanFloatN(s: ARRAY OF CHAR;
  pos: LONGINT; VAR f: REAL): SYSTEM.INT32;
PROCEDURE ["C", "LoutLibc.-float"] CFloat(x: REAL): REAL;
PROCEDURE ["C", "LoutLibc.-double"] CDouble(x: LONGREAL): LONGREAL;
PROCEDURE ["C", "LoutLibc.-radians"] CRadians(t: SYSTEM.INT32): REAL;
PROCEDURE ["C", "LoutLibc.-cos"] CCos(a: REAL): REAL;
PROCEDURE ["C", "LoutLibc.-sin"] CSin(a: REAL): REAL;
PROCEDURE ["C", "LoutLibc.-sindeg"] CSinDeg(d: REAL): REAL;
PROCEDURE ["C", "LoutLibc.-cosdeg"] CCosDeg(d: REAL): REAL;
PROCEDURE ["C", "LoutLibc.-pssin"] CPsSin(d: REAL): REAL;
PROCEDURE ["C", "LoutLibc.-pscos"] CPsCos(d: REAL): REAL;
PROCEDURE ["C", "LoutLibc.-psatan"] CPsAtan(num, den: REAL): REAL;
PROCEDURE ["C", "LoutLibc.-pssqrt"] CPsSqrt(x: REAL): REAL;
PROCEDURE ["C", "LoutLibc.-psexp"] CPsExp(b, e: REAL): REAL;
PROCEDURE ["C", "LoutLibc.-psln"] CPsLn(x: REAL): REAL;
PROCEDURE ["C", "LoutLibc.-pslog"] CPsLog(x: REAL): REAL;
PROCEDURE ["C", "LoutLibc.-psreal"] CPsReal(x: REAL; VAR buf: ARRAY OF CHAR);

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

(* tmpfile(): a new file for reading and writing, removed when it is
   closed, or 0 *)
PROCEDURE Temp*(): Stream;
BEGIN RETURN CTmpFile()
END Temp;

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

(* setlocale(LC_MESSAGES, ""), as lout's main does with LOCALE_ON *)
PROCEDURE SetMessages*(): BOOLEAN;
BEGIN RETURN CSetMessages() # 0
END SetMessages;

(* setlocale(LC_COLLATE, ""), as each of lout's runs does when it
   collates by the locale (-L, the default) *)
PROCEDURE SetCollate*(): BOOLEAN;
BEGIN RETURN CSetCollate() # 0
END SetCollate;

(* strcoll(a, b) in the locale SetCollate set *)
PROCEDURE Collate*(a, b: ARRAY OF CHAR): INTEGER;
BEGIN Check(a); Check(b); RETURN CStrColl(a, b)
END Collate;

(* z39.c's strcollcmp: the order of two index lines, by their three
   tab-separated fields with strcoll, then whole with strcmp; 0 only if
   they are equal *)
PROCEDURE CollateLines*(a, b: ARRAY OF CHAR): INTEGER;
BEGIN Check(a); Check(b); RETURN CStrCollCmp(a, b)
END CollateLines;

(* A C string at address a, whose length is n, copied into s *)
PROCEDURE Copy(a: SYSTEM.ADDRESS; n: LONGINT; VAR s: ARRAY OF CHAR);
BEGIN
  ASSERT(LEN(s) > n, NoTerminator);
  CStrCpy(s, a)
END Copy;

PROCEDURE ArgAddress(n: INTEGER): SYSTEM.ADDRESS;
  VAR a: SYSTEM.ADDRESS;
BEGIN
  ASSERT((n >= 0) & (n < Args.argc));
  SYSTEM.GET(Args.argv + n * SIZE(SYSTEM.ADDRESS), a);
  RETURN a
END ArgAddress;

(* The number of arguments, the program's name, number 0, included *)
PROCEDURE ArgCount*(): INTEGER;
BEGIN RETURN Args.argc
END ArgCount;

(* The length of argument n, 0 <= n < ArgCount() *)
PROCEDURE ArgLength*(n: INTEGER): LONGINT;
BEGIN RETURN CStrLen(ArgAddress(n))
END ArgLength;

(* Argument n, in s, which has room for ArgLength(n) + 1 *)
PROCEDURE GetArg*(n: INTEGER; VAR s: ARRAY OF CHAR);
  VAR a: SYSTEM.ADDRESS;
BEGIN a := ArgAddress(n); Copy(a, CStrLen(a), s)
END GetArg;

(* The length of environment variable name's value, -1 if it isn't set *)
PROCEDURE EnvLength*(name: ARRAY OF CHAR): LONGINT;
  VAR a: SYSTEM.ADDRESS;
BEGIN
  Check(name); a := CGetEnv(name);
  IF a = 0 THEN RETURN -1 ELSE RETURN CStrLen(a) END
END EnvLength;

(* Environment variable name's value, in s, which has room for
   EnvLength(name) + 1; "" if it isn't set *)
PROCEDURE GetEnv*(name: ARRAY OF CHAR; VAR s: ARRAY OF CHAR);
  VAR a: SYSTEM.ADDRESS;
BEGIN
  Check(name); a := CGetEnv(name);
  IF a = 0 THEN s[0] := 0X ELSE Copy(a, CStrLen(a), s) END
END GetEnv;

(* z01.c's sscanf(s, "%f%c%f%c") of -p's and -P's lengths: the number
   of fields read, with the two units' letters in u1 and u2 when it is
   4, and the lengths times the units' sizes in w and h for each unit
   that is c, i, p or m. -1, with u1 and u2 set, when a length times its
   unit is too large for an int. *)
PROCEDURE PlainLengths*(s: ARRAY OF CHAR; VAR w, h: INTEGER;
  VAR u1, u2: CHAR): INTEGER;
  VAR n, x, y: SYSTEM.INT32;
BEGIN
  Check(s); x := w; y := h; u1 := 0X; u2 := 0X;
  n := CPlainLengths(s, x, y, u1, u2);
  w := x; h := y;
  RETURN n
END PlainLengths;

(* sscanf(s + pos, "%f", &r) = 1: whether a number begins at s[pos],
   read as the C reads it, into r *)
PROCEDURE ScanReal*(s: ARRAY OF CHAR; pos: LONGINT; VAR r: REAL): BOOLEAN;
BEGIN
  Check(s); ASSERT((pos >= 0) & (pos < LEN(s)), NoTerminator);
  RETURN CScanFloat(s, pos, r) = 1
END ScanReal;

(* ScanReal, for numbers read one after another (the C's sscanf of
   "%f %f ..."): pos is moved past the number read *)
PROCEDURE ScanRealAt*(s: ARRAY OF CHAR; VAR pos: LONGINT; VAR r: REAL): BOOLEAN;
  VAR n: LONGINT;
BEGIN
  Check(s); ASSERT((pos >= 0) & (pos < LEN(s)), NoTerminator);
  n := CScanFloatN(s, pos, r); pos := pos + n;
  RETURN n > 0
END ScanRealAt;

(* sscanf's %d and %ld at s[at]: white space, a sign and decimal digits;
   FALSE if there are no digits, and v the largest or smallest LONGINT
   if they are too many for it, as strtol's *)
PROCEDURE ScanLong*(s: ARRAY OF CHAR; at: LONGINT; VAR v: LONGINT): BOOLEAN;
  CONST max = MAX(LONGINT);
  VAR neg, over: BOOLEAN; d, start: LONGINT;
BEGIN
  WHILE (s[at] = " ") OR (s[at] >= 9X) & (s[at] <= 0DX) DO INC(at) END;
  neg := s[at] = "-";
  IF (s[at] = "-") OR (s[at] = "+") THEN INC(at) END;
  start := at; v := 0; over := FALSE;
  WHILE (s[at] >= "0") & (s[at] <= "9") DO
    d := ORD(s[at]) - ORD("0");
    IF ~over & (v <= (max - d) DIV 10) THEN v := 10 * v + d ELSE over := TRUE END;
    INC(at)
  END;
  IF over THEN
    IF neg THEN v := MIN(LONGINT) ELSE v := max END
  ELSIF neg THEN v := -v
  END;
  RETURN at > start
END ScanLong;

(* sscanf's %d at s[at], for numbers read one after another: at is moved
   past the number read; v saturates at the bounds of INTEGER, where the
   C's int would be undefined *)
PROCEDURE ScanIntAt*(s: ARRAY OF CHAR; VAR at: LONGINT; VAR v: INTEGER): BOOLEAN;
  CONST max = MAX(LONGINT);
  VAR neg, over: BOOLEAN; d, start, w: LONGINT;
BEGIN
  WHILE (s[at] = " ") OR (s[at] >= 9X) & (s[at] <= 0DX) DO INC(at) END;
  neg := s[at] = "-";
  IF (s[at] = "-") OR (s[at] = "+") THEN INC(at) END;
  start := at; w := 0; over := FALSE;
  WHILE (s[at] >= "0") & (s[at] <= "9") DO
    d := ORD(s[at]) - ORD("0");
    IF ~over & (w <= (max - d) DIV 10) THEN w := 10 * w + d ELSE over := TRUE END;
    INC(at)
  END;
  IF neg THEN w := -w END;
  IF over OR (w > MAX(INTEGER)) THEN
    IF neg THEN v := MIN(INTEGER) ELSE v := MAX(INTEGER) END
  ELSIF w < MIN(INTEGER) THEN v := MIN(INTEGER)
  ELSE v := SHORT(w)
  END;
  RETURN at > start
END ScanIntAt;

(* Int(r): the C's conversion of a float to int, which truncates. A
   value outside the int's range, or a NaN, is undefined in the C (on
   x86 it gives MIN(INTEGER)); here it saturates, and a NaN is 0. *)
PROCEDURE Int*(r: LONGREAL): INTEGER;
  VAR i: INTEGER;
BEGIN
  IF r # r THEN i := 0
  ELSIF r >= 2147483648.0D0 THEN i := MAX(INTEGER)
  ELSIF r <= -2147483649.0D0 THEN i := MIN(INTEGER)
  ELSIF r >= 0 THEN i := SHORT(ENTIER(r))
  ELSE i := -SHORT(ENTIER(-r))
  END;
  RETURN i
END Int;

(* Float(r): r, a result of REAL arithmetic, with a float's precision.
   The C's float arithmetic rounds each result to a float; on 32-bit
   x86, poc's REAL arithmetic is the x87's, whose registers keep more
   precision, which reaches a LONGREAL (Int's parameter, a printed
   number) unrounded: 0.7 * 240 there is 167.99999..., where the C's
   is 168.0. Each REAL result that is truncated or printed goes through
   here, and so is what the C's is on every host. *)
PROCEDURE Float*(r: REAL): REAL;
BEGIN RETURN CFloat(r)
END Float;

(* Double(r): r, a result of LONGREAL arithmetic, with a double's
   precision, as Float for REAL *)
PROCEDURE Double*(r: LONGREAL): LONGREAL;
BEGIN RETURN CDouble(r)
END Double;

(* FloatInt(r): the C's (int) of a float result: Int(Float(r)) *)
PROCEDURE FloatInt*(r: REAL): INTEGER;
BEGIN RETURN Int(CFloat(r))
END FloatInt;

(* The PDF back end's trigonometry, as the C computes it: in double,
   then rounded to float. Radians(t): t degrees in radians; Cos and Sin
   of radians; SinDeg and CosDeg of degrees *)
PROCEDURE Radians*(t: INTEGER): REAL;
BEGIN RETURN CRadians(t)
END Radians;

PROCEDURE Cos*(a: REAL): REAL;
BEGIN RETURN CCos(a)
END Cos;

PROCEDURE Sin*(a: REAL): REAL;
BEGIN RETURN CSin(a)
END Sin;

PROCEDURE SinDeg*(d: REAL): REAL;
BEGIN RETURN CSinDeg(d)
END SinDeg;

PROCEDURE CosDeg*(d: REAL): REAL;
BEGIN RETURN CCosDeg(d)
END CosDeg;

(* PostScript's arithmetic, for LoutPS, as ghostscript computes it: in
   double, rounded to float. PsSin and PsCos take degrees and are exact
   at multiples of 90; PsAtan(num, den) is in degrees, 0 to 360 *)
PROCEDURE PsSin*(d: REAL): REAL;
BEGIN RETURN CPsSin(d)
END PsSin;

PROCEDURE PsCos*(d: REAL): REAL;
BEGIN RETURN CPsCos(d)
END PsCos;

PROCEDURE PsAtan*(num, den: REAL): REAL;
BEGIN RETURN CPsAtan(num, den)
END PsAtan;

PROCEDURE PsSqrt*(x: REAL): REAL;
BEGIN RETURN CPsSqrt(x)
END PsSqrt;

PROCEDURE PsExp*(b, e: REAL): REAL;
BEGIN RETURN CPsExp(b, e)
END PsExp;

PROCEDURE PsLn*(x: REAL): REAL;
BEGIN RETURN CPsLn(x)
END PsLn;

PROCEDURE PsLog*(x: REAL): REAL;
BEGIN RETURN CPsLog(x)
END PsLog;

(* PsReal(x, s): x as PostScript's cvs writes a real, which is
   ghostscript's %g, with ".0" when that has no point or exponent *)
PROCEDURE PsReal*(x: REAL; VAR s: ARRAY OF CHAR);
  VAR buf: ARRAY 32 OF CHAR;
BEGIN CPsReal(x, buf); COPY(buf, s)
END PsReal;

END LoutLibc.
