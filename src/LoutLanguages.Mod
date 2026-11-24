MODULE LoutLanguages;
(* LoutLanguages: the languages that langdef defines, each with its
   names, its hyphenation file and the endings of its sentences, and
   @Language's change to the style.

   A language is a number, 1 to maxLanguage; 0 is none. It is kept in
   a style and in each word (word_language, 6 bits).

   The hyphenation module is above this one and asks it for each
   language's file (Hyph); this one reads a language's hyphenation
   table on an initializing run through readHyphTable, which the
   hyphenation module sets.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z43.c
   (ltab_new, ltab_insert, ltab_retrieve, LanguageInit, LanguageDefine,
   LanguageWordEndsSentence, LanguageChange, LanguageString,
   LanguageHyph, LanguageSentenceEnds).

   Where this differs from the C (PLAN.md, upstream bug 37): a 64th
   language is fatal error 43.8, where the C wrote past its table of
   sentence endings and numbered the language 0 in its words, which
   have 6 bits for it. The C's table of names was to double when full,
   but it never counted its entries, so it never did; its rehash would
   have lost names. Here the names are in 100 chains, as the C's
   always were, and nothing grows.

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

IMPORT D := LoutDiag, LS := LoutStrings, N := LoutNodes, L := LoutList,
  F := LoutFiles, H := LoutHooks, K := LoutKeywords, C := LoutCommand,
  Maps := LoutMaps, Fonts := LoutFonts;

CONST
  maxLanguage* = 63;  (* word_language's 6 bits; MAX_LANGUAGE is 64 *)
  buckets = 100;      (* INIT_LANGUAGE_NUM *)

TYPE
  Node = N.Node;

  (* a chain of the names that hash alike *)
  Name = POINTER TO NameDesc;
  NameDesc = RECORD
    word: N.Word;  (* the name, its word_language the language *)
    next: Name
  END;

VAR
  (* readHyphTable(lnum): z36's ReadHyphTable, set by the hyphenation
     module *)
  readHyphTable*: PROCEDURE (lnum: INTEGER): BOOLEAN;

  names: ARRAY buckets OF Name;
  count: INTEGER;  (* lang_count *)
  canonical, hyph: ARRAY maxLanguage + 1 OF N.Word;
  ends: ARRAY maxLanguage + 1 OF Node;  (* lang_ends: ACATs of words *)
  sentenceEnds: ARRAY 256 OF BOOLEAN;  (* LanguageSentenceEnds *)

(* the C's hash: the sum of the characters, mod the table's size *)
PROCEDURE Hash(s: ARRAY OF CHAR): INTEGER;
  VAR i, h: LONGINT;
BEGIN
  h := 0; i := 0;
  WHILE (i < LEN(s)) & (s[i] # 0X) DO h := h + ORD(s[i]); INC(i) END;
  RETURN SHORT(h MOD buckets)
END Hash;

(* ltab_insert *)
PROCEDURE Insert(x: N.Word);
  VAR h: INTEGER; p: Name; b: LS.Buffer;
BEGIN
  h := Hash(x.text^); p := names[h];
  WHILE p # NIL DO
    IF LS.Equal(x.text^, p.word.text^) THEN
      LS.Clear(b); F.FilePos(b, p.word.pos);
      D.Begin(43, 2, "language name %s used twice (first at%s)", D.fatal,
        x.pos);
      D.S(x.text^); D.S(b.s^); D.End
    END;
    p := p.next
  END;
  NEW(p); p.word := x; p.next := names[h]; names[h] := p
END Insert;

(* ltab_retrieve *)
PROCEDURE Retrieve(s: ARRAY OF CHAR): N.Word;
  VAR p: Name;
BEGIN
  p := names[Hash(s)];
  WHILE (p # NIL) & ~LS.Equal(s, p.word.text^) DO p := p.next END;
  IF p = NIL THEN RETURN NIL ELSE RETURN p.word END
END Retrieve;

(* LanguageDefine(names, inside): a language named by the words of
   ACAT nm, whose hyphenation file is inside's first word and whose
   sentence endings are its other words *)
PROCEDURE Define*(nm, inside: Node);
  VAR link, y, acat: Node; w: N.Word; n: LONGINT; ok: BOOLEAN;
BEGIN
  ASSERT((nm # NIL) & (nm.kind = N.acat), 105);
  ASSERT(L.Down(nm) # nm, 105);
  link := L.Down(nm); y := L.Child(link);
  IF count = maxLanguage THEN
    D.Begin(43, 8, "too many languages (the most is %d)", D.fatal,
      y(N.Word).pos);
    D.I(maxLanguage); D.End
  END;
  INC(count);

  (* each name into the table *)
  WHILE link # nm DO
    y := L.Child(link); ASSERT(N.IsWord(y.kind), 105);
    w := y(N.Word); w.wordLanguage := count; Insert(w);
    link := L.NextDown(link)
  END;
  y := L.Child(L.Down(nm)); canonical[count] := y(N.Word);

  (* inside an ACAT if it is not one *)
  IF inside.kind # N.acat THEN
    y := L.New(N.acat); y(N.Item).pos := inside(N.Item).pos;
    L.Link(y, inside); inside := y
  END;

  (* its first child is the hyphenation file, "" or "-" if none *)
  y := L.Child(L.Down(inside)); L.DeleteLink(L.Down(inside));
  IF ~N.IsWord(y.kind) THEN
    D.Error(43, 3, "hyphenation file name expected here", D.fatal,
      inside(N.Item).pos)
  END;
  w := y(N.Word);
  IF (w.text[0] = 0X) OR LS.Equal(w.text^, "-") THEN
    L.Dispose(w); hyph[count] := NIL
  ELSE hyph[count] := w
  END;

  (* the rest are the sentence endings, the gaps between them dropped *)
  ends[count] := inside;
  link := L.Down(inside);
  WHILE link # inside DO
    y := L.Child(link);
    IF y.kind = N.gapObj THEN
      link := L.PrevDown(link); L.DisposeChild(L.NextDown(link))
    ELSE
      IF ~N.IsWord(y.kind) THEN
        D.Error(43, 4, "expected word ending pattern here", D.fatal,
          y(N.Item).pos)
      END;
      w := y(N.Word); n := LS.Length(w.text^);
      IF n = 0 THEN
        D.Error(43, 5, "empty word ending pattern", D.fatal, w.pos)
      END;
      sentenceEnds[ORD(w.text[n - 1])] := TRUE
    END;
    link := L.NextDown(link)
  END;

  (* an initializing run makes the packed hyphenation file now *)
  IF C.initializeAll & (hyph[count] # NIL) THEN ok := readHyphTable(count)
  END
END Define;

(* LanguageSentenceEnds[ch]: whether ch ends a sentence's ending in
   some language *)
PROCEDURE SentenceEnds*(ch: CHAR): BOOLEAN;
BEGIN RETURN sentenceEnds[ORD(ch)]
END SentenceEnds;

(* LanguageWordEndsSentence(wd, lc_prec): whether word wd ends with a
   sentence ending of its language, and, if lcPrec, with a lower case
   letter before it *)
PROCEDURE WordEndsSentence*(wd: Node; lcPrec: BOOLEAN): BOOLEAN;
  VAR w, e: N.Word; link, x, y: Node; pos: LONGINT; m: INTEGER;
BEGIN
  w := wd(N.Word);
  (* the C has no list for language 0; reading Lout, a word with no
     language is a fatal error before this is asked *)
  IF w.wordLanguage = 0 THEN RETURN FALSE END;
  x := ends[w.wordLanguage];
  link := L.Down(x);
  WHILE link # x DO
    y := L.Child(link); e := y(N.Word);
    IF LS.EndsWith(w.text^, e.text^) THEN
      IF ~lcPrec THEN RETURN TRUE END;
      pos := LS.Length(w.text^) - LS.Length(e.text^) - 1;
      IF pos >= 0 THEN
        m := Fonts.Mapping(w.wordFont, w.pos);
        IF Maps.IsLowerCase(w.text[pos], m) THEN RETURN TRUE END
      END
    END;
    link := L.NextDown(link)
  END;
  RETURN FALSE
END WordEndsSentence;

(* LanguageChange(style, x): @Language's change to style, x its left
   parameter *)
PROCEDURE Change*(VAR style: N.Style; x: Node);
  VAR w, name: N.Word;
BEGIN
  IF ~N.IsWord(x.kind) THEN
    D.Begin(43, 6, "%s ignored (illegal left parameter)", D.warn,
      x(N.Item).pos);
    D.S(K.language); D.End
  ELSE
    w := x(N.Word);
    IF w.text[0] # 0X THEN
      name := Retrieve(w.text^);
      IF name = NIL THEN
        D.Begin(43, 7, "%s ignored (unknown language %s)", D.warn, w.pos);
        D.S(K.language); D.S(w.text^); D.End
      ELSE style.language := name.wordLanguage
      END
    END
  END
END Change;

(* LanguageString(lnum): language lnum's first name *)
PROCEDURE String*(lnum: INTEGER): LS.String;
BEGIN
  ASSERT((lnum > 0) & (lnum <= count), 105);
  RETURN canonical[lnum].text
END String;

(* LanguageHyph(lnum): language lnum's hyphenation file, NIL if none *)
PROCEDURE Hyph*(lnum: INTEGER): N.Word;
BEGIN
  ASSERT((lnum > 0) & (lnum <= count), 105);
  RETURN hyph[lnum]
END Hyph;

(* the number of languages defined *)
PROCEDURE Count*(): INTEGER;
BEGIN RETURN count
END Count;

PROCEDURE NoHyphTable(lnum: INTEGER): BOOLEAN;
BEGIN RETURN FALSE
END NoHyphTable;

(* LanguageInit, and this module's operations given to LoutHooks *)
PROCEDURE Init*;
  VAR i: INTEGER;
BEGIN
  FOR i := 0 TO buckets - 1 DO names[i] := NIL END;
  FOR i := 0 TO maxLanguage DO
    canonical[i] := NIL; hyph[i] := NIL; ends[i] := NIL
  END;
  FOR i := 0 TO 255 DO sentenceEnds[i] := FALSE END;
  count := 0;
  H.LanguageDefine := Define; H.LanguageChange := Change;
  H.LanguageString := String;
  H.LanguageWordEndsSentence := WordEndsSentence;
  H.LanguageSentenceEnds := SentenceEnds
END Init;

BEGIN
  readHyphTable := NoHyphTable
END LoutLanguages.
