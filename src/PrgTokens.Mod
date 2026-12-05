MODULE PrgTokens;
(* PrgTokens: the tokens and languages of poprg2lout, as prg2lout.c's
   TOKEN and LANGUAGE are, without their fixed bounds (MAX_STARTS,
   MAX_NAMES, MAX_TOKENS, MAX_KEYWORDS): each list is an open array,
   and its length is how many it holds, where the C ends each with a
   NULL. PrgTables holds the tables themselves; poprg2lout sets a
   language's tokens up, as SetupOneToken does, in chtype and
   escapeChtype.

   A String is NIL where the C's is NULL, which a token's legal and
   escapeLegal may be (AllCharacters).

   Translated to Oberon-2 for polout from Basser Lout 3.41's prg2lout.c:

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
  (* print styles, the C's PRINT_... *)
  wholeQuoted* = 1; nodelimsQuoted* = 2; wholeUnquoted* = 3;
  nodelimsUnquoted* = 4; nodelimsInner* = 5; commandOnly* = 6;
  (* a language's no_match *)
  noMatchError* = 1; noMatchPrint* = 2;

TYPE
  String* = POINTER TO ARRAY OF CHAR;
  Strings* = POINTER TO ARRAY OF String;

  Token* = POINTER TO TokenDesc;
  TokenDesc* = RECORD
    name*: String;
    printStyle*: INTEGER;
    command*, alternateCommand*, followingCommand*: String;
    startLineOnly*: BOOLEAN;
    starts*, starts2*, brackets2*, ends2*: Strings;
    legal*, escape*, escapeLegal*, innerEscape*, endInnerEscape*,
    bracketDelimiter*, endDelimiter*: String;
    endStartLineOnly*, wantTwoEnds*: BOOLEAN;
    (* polout's own, none of which prg2lout.c has, so that each is
       FALSE or NIL in PrgTables' tokens and they do as the C does
       (decision 41). nests: the text that started the token opens a
       level within it, and its end delimiter closes one, so that it
       ends only at the end matching its start (Oberon-2's and
       Haskell's comments). doubledEnd: the end delimiter twice is
       one of the token's characters, not its end (Ada's "" in a
       string). stopBefore: the token ends before this, even where its
       characters are legal (a number before Ada's and Oberon-2's ..).
       tickAfter: a tick may follow the token (Language.tick) *)
    nests*, doubledEnd*, tickAfter*: BOOLEAN;
    stopBefore*: String;
    (* set up by poprg2lout: for each character, legal, escape or inner
       escape, or 0; and whether it is legal after the escape *)
    chtype*, escapeChtype*: ARRAY 256 OF SHORTINT
  END;

  Tokens* = POINTER TO ARRAY OF Token;

  Language* = POINTER TO LanguageDesc;
  LanguageDesc* = RECORD
    names*: Strings;
    setupFile*, langSym*: String;
    noMatch*: INTEGER;
    tokens*: Tokens;
    keywords*: Strings;
    (* polout's own, as TokenDesc's are. caseless: the keywords are
       found whatever the case of their letters (Ada). tick: where
       not NIL, a ' after a token whose tickAfter is set (if it is a
       keyword, one of tickWords) is this token, an attribute's tick,
       and not a token that starts with ' (Ada's character literal);
       and the word after the tick is not a keyword, since it names an
       attribute (Ada's X'Range) *)
    caseless*: BOOLEAN;
    tick*: Token;
    tickWords*: Strings
  END;

(* lit, a C string as PrgTables writes it: a backslash and three octal
   digits stand for that character, since an Oberon string can hold
   neither a quotation mark nor every byte *)
PROCEDURE S*(lit: ARRAY OF CHAR): String;
  VAR r: String; i, n: LONGINT;
BEGIN
  n := 0; i := 0;
  WHILE lit[i] # 0X DO
    IF lit[i] = "\" THEN INC(i, 4) ELSE INC(i) END;
    INC(n)
  END;
  NEW(r, n + 1);
  n := 0; i := 0;
  WHILE lit[i] # 0X DO
    IF lit[i] = "\" THEN
      r[n] := CHR((ORD(lit[i+1]) - ORD("0")) * 64
        + (ORD(lit[i+2]) - ORD("0")) * 8 + ORD(lit[i+3]) - ORD("0"));
      INC(i, 4)
    ELSE r[n] := lit[i]; INC(i)
    END;
    INC(n)
  END;
  r[n] := 0X;
  RETURN r
END S;

(* The number of strings in a *)
PROCEDURE Count*(a: Strings): LONGINT;
BEGIN
  IF a = NIL THEN RETURN 0 ELSE RETURN LEN(a^) END
END Count;

(* s added at the end of a *)
PROCEDURE Add*(VAR a: Strings; s: String);
  VAR b: Strings; i, n: LONGINT;
BEGIN
  n := Count(a);
  NEW(b, n + 1);
  FOR i := 0 TO n - 1 DO b[i] := a[i] END;
  b[n] := s; a := b
END Add;

(* The number of tokens of l *)
PROCEDURE TokenCount*(l: Language): LONGINT;
BEGIN
  IF l.tokens = NIL THEN RETURN 0 ELSE RETURN LEN(l.tokens^) END
END TokenCount;

(* t added at the end of l's tokens *)
PROCEDURE AddToken*(l: Language; t: Token);
  VAR b: Tokens; i, n: LONGINT;
BEGIN
  n := TokenCount(l);
  NEW(b, n + 1);
  FOR i := 0 TO n - 1 DO b[i] := l.tokens[i] END;
  b[n] := t; l.tokens := b
END AddToken;

END PrgTokens.
