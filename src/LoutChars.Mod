MODULE LoutChars;
(* LoutChars: the classes of the characters of Lout's input, for the
   lexical analyser and for checking symbol names.

   This is the one place that indexes a table by a character of the
   input (PLAN.md, Design: room for UTF-8 later). Later phases add
   case and the character maps here.

   The classes are z02's: a letter is a-z, A-Z, @, _ and, since the
   reference is built with CHAR_IN = 1, the Latin-1 letters 300 to 377
   octal but for 327 and 367 (the multiplication and division signs).
   Both LF and CR are newlines, and 0X ends a file's text.

   Under -8 (PLAN.md, Phase 14.4, decision 29) the input is UTF-8, and
   a byte above 177 octal is part of a character of several bytes,
   whose class is that character's: a letter if it is a Unicode
   letter, else other. Such a character is seen whole only through
   ClassAt; Class gives a byte's class, which for those bytes says
   only that they are letters or others, as in 8-bit.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z02.c
   (LexLegalName, LexInit) and externs.h (the STR_LETTERS strings):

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

IMPORT Utf8, Unicode;

CONST
  (* The classes, z02's *)
  other* = 0;     (* punctuation and every character not named *)
  letter* = 1;
  quote* = 2;     (* " *)
  escape* = 3;    (* \ *)
  comment* = 4;   (* # *)
  space* = 5;
  formfeed* = 6;
  tab* = 7;
  newline* = 8;   (* LF or CR *)
  endfile* = 9;   (* 0X *)

VAR
  class: ARRAY 256 OF SHORTINT;
  utf8*: BOOLEAN;  (* -8: the input is UTF-8 *)

(* The class of c *)
PROCEDURE Class*(c: CHAR): INTEGER;
BEGIN RETURN class[ORD(c)]
END Class;

(* The class of the character at s[i], and in n its length in bytes:
   under -8, a character of several bytes is a letter if it is a
   Unicode letter, and a sequence that is not UTF-8 is one other
   byte. ClassIn says with u what ClassAt says with utf8: the lexer
   reads the library's files byte by byte under -8 (PLAN.md,
   decision 32). *)
PROCEDURE ClassIn*(u: BOOLEAN; VAR s: ARRAY OF CHAR; i: LONGINT;
                   VAR n: LONGINT): INTEGER;
  VAR j: LONGINT; r: Utf8.Rune;
BEGIN
  IF ~u OR (s[i] < 80X) THEN n := 1; RETURN class[ORD(s[i])] END;
  j := i;
  IF Utf8.Decode(s, j, r) THEN
    n := j - i;
    IF Unicode.IsLetter(r) THEN RETURN letter END
  ELSE n := 1
  END;
  RETURN other
END ClassIn;

PROCEDURE ClassAt*(VAR s: ARRAY OF CHAR; i: LONGINT; VAR n: LONGINT): INTEGER;
BEGIN RETURN ClassIn(utf8, s, i, n)
END ClassAt;

(* The characters of s[from] to s[to - 1]: bytes, or under -8 the
   bytes that are not continuations, for columns; CountIn with u in
   place of utf8 *)
PROCEDURE CountIn*(u: BOOLEAN; VAR s: ARRAY OF CHAR; from, to: LONGINT): LONGINT;
  VAR i, n: LONGINT;
BEGIN
  IF ~u THEN RETURN to - from END;
  n := 0;
  FOR i := from TO to - 1 DO
    IF (s[i] < 80X) OR (s[i] > 0BFX) THEN INC(n) END
  END;
  RETURN n
END CountIn;

PROCEDURE Count*(VAR s: ARRAY OF CHAR; from, to: LONGINT): LONGINT;
BEGIN RETURN CountIn(utf8, s, from, to)
END Count;

(* LexLegalName: whether s can name a symbol: a letter, or an escape
   (for the internal names), followed by letters, or a run of others *)
PROCEDURE LegalName*(s: ARRAY OF CHAR): BOOLEAN;
  VAR i, n: LONGINT; first: INTEGER; ok: BOOLEAN;
BEGIN
  first := ClassAt(s, 0, n);
  IF (first = letter) OR (first = escape) THEN
    i := n;
    WHILE (i < LEN(s)) & (ClassAt(s, i, n) = letter) DO INC(i, n) END;
    ok := (i >= LEN(s)) OR (s[i] = 0X)
  ELSIF first = other THEN
    i := n;
    WHILE (i < LEN(s)) & (ClassAt(s, i, n) = other) DO INC(i, n) END;
    ok := (i >= LEN(s)) OR (s[i] = 0X)
  ELSE ok := FALSE
  END;
  RETURN ok
END LegalName;

PROCEDURE Init;
  VAR i: INTEGER;
BEGIN
  FOR i := 0 TO 255 DO class[i] := other END;
  FOR i := ORD("a") TO ORD("z") DO class[i] := letter END;
  FOR i := ORD("A") TO ORD("Z") DO class[i] := letter END;
  class[ORD("@")] := letter; class[ORD("_")] := letter;
  FOR i := 0C0H TO 0FFH DO class[i] := letter END;
  class[0D7H] := other; class[0F7H] := other;
  class[ORD('"')] := quote;
  class[ORD("\")] := escape;
  class[ORD("#")] := comment;
  class[ORD(" ")] := space;
  class[12] := formfeed;
  class[9] := tab;
  class[10] := newline; class[13] := newline;
  class[0] := endfile
END Init;

BEGIN
  utf8 := FALSE; Init
END LoutChars.
