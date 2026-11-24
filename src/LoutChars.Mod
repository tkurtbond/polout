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

(* The class of c *)
PROCEDURE Class*(c: CHAR): INTEGER;
BEGIN RETURN class[ORD(c)]
END Class;

(* LexLegalName: whether s can name a symbol: a letter, or an escape
   (for the internal names), followed by letters, or a run of others *)
PROCEDURE LegalName*(s: ARRAY OF CHAR): BOOLEAN;
  VAR i: LONGINT; first: INTEGER; ok: BOOLEAN;
BEGIN
  first := class[ORD(s[0])];
  IF (first = letter) OR (first = escape) THEN
    i := 1;
    WHILE (i < LEN(s)) & (class[ORD(s[i])] = letter) DO INC(i) END;
    ok := (i = LEN(s)) OR (s[i] = 0X)
  ELSIF first = other THEN
    i := 1;
    WHILE (i < LEN(s)) & (class[ORD(s[i])] = other) DO INC(i) END;
    ok := (i = LEN(s)) OR (s[i] = 0X)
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
  Init
END LoutChars.
