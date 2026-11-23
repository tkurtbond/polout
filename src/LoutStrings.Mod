MODULE LoutStrings;
(* LoutStrings: strings, and text built up without a fixed bound.

   A string is an ARRAY OF CHAR ending in 0X, as the C's FULL_CHAR *
   strings are; a String is one on the heap. The C's fixed buffers
   (MAX_BUFF, 512 bytes, and the like) are not kept: where the C wrote
   past one, polout's Buffer grows (PLAN.md, upstream bugs).

   From z39.c: StringBeginsWith, StringBeginsWithWord, StringEndsWith,
   StringContains, StringInt, StringFiveInt and StringQuotedWord.
   strcollcmp is LoutLibc.CollateLines; StringEqual, StringCopy,
   StringCat and StringLength, macros in externs.h, are Equal and
   Oberon's own assignment, Buffer and Length. Fixed is printf's
   %.<n>f, which the C writes with printf and sprintf.

   Fixed formats with poc's RealDigits (PLAN.md, decision 14), which is
   internal to poc's runtime: this is the one module that imports it.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z39.c:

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

IMPORT SYSTEM, RealDigits;

TYPE
  String* = POINTER TO ARRAY OF CHAR;

  (* Text being built: s[0..len-1], then 0X. Clear before first use. *)
  Buffer* = RECORD
    s-: String;
    len-: LONGINT
  END;

(* The length of s, up to its 0X *)
PROCEDURE Length*(s: ARRAY OF CHAR): LONGINT;
  VAR i: LONGINT;
BEGIN
  i := 0; WHILE (i < LEN(s)) & (s[i] # 0X) DO INC(i) END;
  RETURN i
END Length;

(* s, copied to the heap *)
PROCEDURE New*(s: ARRAY OF CHAR): String;
  VAR r: String; i, n: LONGINT;
BEGIN
  n := Length(s); NEW(r, n + 1);
  FOR i := 0 TO n - 1 DO r[i] := s[i] END;
  r[n] := 0X;
  RETURN r
END New;

PROCEDURE Equal*(a, b: ARRAY OF CHAR): BOOLEAN;
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE (i < LEN(a)) & (i < LEN(b)) & (a[i] # 0X) & (a[i] = b[i]) DO INC(i) END;
  RETURN ((i = LEN(a)) OR (a[i] = 0X)) & ((i = LEN(b)) OR (b[i] = 0X))
END Equal;

(* The character at s[i], or 0X past the end of s's array *)
PROCEDURE At(VAR s: ARRAY OF CHAR; i: LONGINT): CHAR;
BEGIN
  IF i < LEN(s) THEN RETURN s[i] END;
  RETURN 0X
END At;

(* s[from..] begins with pattern; at its end, i in s after it *)
PROCEDURE Prefix(VAR s: ARRAY OF CHAR; from: LONGINT; VAR pattern: ARRAY OF CHAR;
    VAR i: LONGINT): BOOLEAN;
  VAR j: LONGINT;
BEGIN
  i := from; j := 0;
  WHILE (At(s, i) # 0X) & (At(pattern, j) # 0X) DO
    IF s[i] # pattern[j] THEN RETURN FALSE END;
    INC(i); INC(j)
  END;
  RETURN At(pattern, j) = 0X
END Prefix;

(* StringBeginsWith *)
PROCEDURE BeginsWith*(s, pattern: ARRAY OF CHAR): BOOLEAN;
  VAR i: LONGINT;
BEGIN RETURN Prefix(s, 0, pattern, i)
END BeginsWith;

(* StringBeginsWithWord: as BeginsWith, with no ASCII letter after the
   pattern *)
PROCEDURE BeginsWithWord*(s, pattern: ARRAY OF CHAR): BOOLEAN;
  VAR i: LONGINT; c: CHAR;
BEGIN
  IF ~Prefix(s, 0, pattern, i) THEN RETURN FALSE END;
  c := At(s, i);
  RETURN ~((c >= "a") & (c <= "z") OR (c >= "A") & (c <= "Z"))
END BeginsWithWord;

(* StringEndsWith *)
PROCEDURE EndsWith*(s, pattern: ARRAY OF CHAR): BOOLEAN;
  VAR sl, pl, i: LONGINT;
BEGIN
  sl := Length(s); pl := Length(pattern);
  RETURN (sl >= pl) & Prefix(s, sl - pl, pattern, i)
END EndsWith;

(* StringContains *)
PROCEDURE Contains*(s, pattern: ARRAY OF CHAR): BOOLEAN;
  VAR i, k: LONGINT;
BEGIN
  i := 0;
  WHILE At(s, i) # 0X DO
    IF Prefix(s, i, pattern, k) THEN RETURN TRUE END;
    INC(i)
  END;
  RETURN FALSE
END Contains;

(* Buffers *)

PROCEDURE Clear*(VAR b: Buffer);
BEGIN
  IF b.s = NIL THEN NEW(b.s, 64) END;
  b.len := 0; b.s[0] := 0X
END Clear;

(* room for n more characters and the 0X *)
PROCEDURE Room(VAR b: Buffer; n: LONGINT);
  VAR t: String; i, m: LONGINT;
BEGIN
  IF b.s = NIL THEN Clear(b) END;
  IF b.len + n + 1 > LEN(b.s^) THEN
    m := 2 * LEN(b.s^);
    WHILE b.len + n + 1 > m DO m := 2 * m END;
    NEW(t, m);
    FOR i := 0 TO b.len DO t[i] := b.s[i] END;
    b.s := t
  END
END Room;

PROCEDURE Char*(VAR b: Buffer; c: CHAR);
BEGIN
  Room(b, 1); b.s[b.len] := c; INC(b.len); b.s[b.len] := 0X
END Char;

(* s up to its 0X *)
PROCEDURE Append*(VAR b: Buffer; s: ARRAY OF CHAR);
  VAR i, n: LONGINT;
BEGIN
  n := Length(s); Room(b, n);
  FOR i := 0 TO n - 1 DO b.s[b.len + i] := s[i] END;
  INC(b.len, n); b.s[b.len] := 0X
END Append;

(* Cuts b back to its first n characters *)
PROCEDURE Truncate*(VAR b: Buffer; n: LONGINT);
BEGIN
  ASSERT((n >= 0) & (n <= b.len));
  b.len := n; b.s[n] := 0X
END Truncate;

(* What b holds, copied *)
PROCEDURE Result*(VAR b: Buffer): String;
BEGIN
  IF b.s = NIL THEN Clear(b) END;
  RETURN New(b.s^)
END Result;

(* i's digits, at least min of them, with zeros before: printf's %.<min>d *)
PROCEDURE Digits(VAR b: Buffer; i: LONGINT; min: INTEGER);
  VAR d: ARRAY 24 OF CHAR; n: INTEGER;
BEGIN
  IF i < 0 THEN
    Char(b, "-");
    (* MIN(LONGINT) has no negation; its digits are more than min *)
    IF i = MIN(LONGINT) THEN Append(b, "9223372036854775808"); RETURN END;
    i := -i
  END;
  n := 0;
  REPEAT d[n] := CHR(ORD("0") + i MOD 10); i := i DIV 10; INC(n)
  UNTIL i = 0;
  WHILE n < min DO Char(b, "0"); DEC(min) END;
  WHILE n > 0 DO DEC(n); Char(b, d[n]) END
END Digits;

(* StringInt: i as printf's %d *)
PROCEDURE Int*(VAR b: Buffer; i: LONGINT);
BEGIN Digits(b, i, 1)
END Int;

(* StringFiveInt: i as printf's %.5d, at least five digits *)
PROCEDURE FiveInt*(VAR b: Buffer; i: LONGINT);
BEGIN Digits(b, i, 5)
END FiveInt;

(* v as printf's %.<decimals>f: the sign, if v is negative (negative
   zero too), the integer part, and, if decimals > 0, the point and that
   many digits, rounded to nearest, ties to even, from v's exact binary
   value, as glibc rounds (PLAN.md, Phase 1.3) *)
PROCEDURE Fixed*(VAR b: Buffer; v: LONGREAL; decimals: INTEGER);
  CONST max = 400;  (* MAX(LONGREAL) has 309 integer digits *)
  VAR digits: ARRAY max OF CHAR; count, e, p: INTEGER;

  PROCEDURE Digit(p: INTEGER);  (* the digit for 10^p *)
    VAR k: INTEGER;
  BEGIN
    k := e - p;
    IF (k >= 0) & (k < count) THEN Char(b, digits[k]) ELSE Char(b, "0") END
  END Digit;

BEGIN
  ASSERT((decimals >= 0) & (decimals <= 20));
  IF SYSTEM.VAL(LONGINT, v) < 0 THEN Char(b, "-"); v := -v END;
  IF v # v THEN Append(b, "nan")
  ELSIF v > MAX(LONGREAL) THEN Append(b, "inf")
  ELSE
    count := 0; e := 0;
    IF v > 0 THEN RealDigits.Fixed(v, decimals, max, digits, count, e) END;
    IF count = 0 THEN e := 0 END;
    IF e < 0 THEN Char(b, "0")
    ELSE FOR p := e TO 0 BY -1 DO Digit(p) END
    END;
    IF decimals > 0 THEN
      Char(b, ".");
      FOR p := -1 TO -decimals BY -1 DO Digit(p) END
    END
  END
END Fixed;

(* StringQuotedWord: s as it would be written as a quoted word in Lout
   source, quotes and all: control characters, the quote, the
   backslash, DEL and every byte from 128 as \ and three octal digits,
   or \" and \\. The C wrote it into a buffer of MAX_BUFF (512) bytes
   with no check, which a long word overran (PLAN.md, upstream bugs). *)
PROCEDURE QuotedWord*(VAR b: Buffer; s: ARRAY OF CHAR);
  VAR i, c: LONGINT;
BEGIN
  Char(b, 22X);
  i := 0;
  WHILE At(s, i) # 0X DO
    c := ORD(s[i]);
    IF c = 22H THEN Append(b, '\"')
    ELSIF c = 5CH THEN Append(b, "\\")
    ELSIF (c < 32) OR (c >= 127) THEN
      Char(b, "\"); Char(b, CHR(ORD("0") + c DIV 64));
      Char(b, CHR(ORD("0") + c DIV 8 MOD 8)); Char(b, CHR(ORD("0") + c MOD 8))
    ELSE Char(b, s[i])
    END;
    INC(i)
  END;
  Char(b, 22X)
END QuotedWord;

END LoutStrings.
