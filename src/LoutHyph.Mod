MODULE LoutHyph;
(* LoutHyph: hyphenation, by Liang's patterns as TeX uses them, kept in
   a packed trie.

   A language's hyphenation file (.lh) gives its classes of characters,
   its exceptions and its patterns. Read the first time, it is packed
   into a trie and written beside itself as a packed file (.lp), which
   later runs read instead; an initializing run (-x) always makes it
   again. Hyphenate then puts a hyphenation gap (&0ch, HYPH_MODE) at
   each place in a word where the patterns allow a break.

   The trie: each node is class_count slots, class_count a multiple of
   4, so that a node is named by its offset over 4 (NODE_MULT). Slot 0
   is the value of the key that ends at the node; slot c, for a
   character of class c, is 0 if no key goes on that way, a node if
   several do, or minus the offset of a string, the rest of the one
   key that does, followed by its value. A value is a string of pairs
   of 4-bit numbers (skip, digit + 2), ended by 0X: so many places with
   rating 0, then that digit.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z36.c
   (tex_codes, DecodeEscapes, HyphInit, AltCompressValue,
   AltUncompressValue, ClassConvert, NewTrie, NewTrieString,
   NewTrieNode, AddClassToTrie, TrieInsert, BeGetInt, BePutInt,
   CompressTrie, TrieRead, AccumulateRating, ReadHyphTable,
   Hyphenate).

   Where this differs from the C (PLAN.md, upstream bugs 36, 38 and
   39):
   - a string's offset in the packed trie is never 0, which a slot
     would take for empty: the packed file's strings begin with a byte
     that is not used, so that the last pattern or exception put in
     the trie, whose string came first, is not lost, as it was in
     every packed file the C wrote. polout's packed files differ from
     the C's in that byte and in every string offset, one more;
   - a hyphenation file with no patterns or exceptions hyphenates
     nothing, where the C read its trie's first node past the end of
     what it had read;
   - where a ligature's characters stop a break inside them, the rating
     cleared is that of the place after the ligature's first character,
     where the C cleared one that many places on (the number of
     punctuation characters at the start of the word), allowing the
     break and stopping another.
   A packed file that is too short or whose trie is not whole is error
   36.17, where the C read on regardless. Lines and words have no
   length limit (the C's MAX_BUFF and MAX_WORD).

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
  F := LoutFiles, LoutIO, C := LoutCommand, Lang := LoutLanguages,
  Fonts := LoutFonts, Maps := LoutMaps;

CONST
  nodeMult = 4;         (* NODE_MULT *)
  trieMagic = 5361534;  (* TRIE_MAGIC *)
  killClass = 0;        (* KILL_CLASS: a character in no class *)
  punctClass = 1;       (* PUNCT_CLASS: the first class *)
  nodeLimit = 120000;   (* TrieRead's NewTrie(120000, 32767) *)
  stringLimit = 32767;
  packedSuffix = ".lp"; (* HYPH_PACKED_SUFFIX *)
  gapZeroHyph = "0ch";  (* STR_GAP_ZERO_HYPH *)

  (* TrieRead's states *)
  startState = 0; classesState = 1; exceptionsState = 2;
  lengthLimitState = 3; patternsState = 4;

TYPE
  Node = N.Node;
  Nodes = POINTER TO ARRAY OF SHORTINT;  (* short, 16 bits under -OC *)

  Trie = POINTER TO TrieDesc;
  TrieDesc = RECORD
    classCount: INTEGER;
    class: ARRAY 256 OF INTEGER;  (* unsigned char *)
    node: Nodes;
    nodeLim, nodeFree: LONGINT;
    str: LS.String;
    stringLim, stringFirst: LONGINT
  END;

  Escape = RECORD seq: ARRAY 4 OF CHAR; ch: CHAR END;

VAR
  tables: ARRAY Lang.maxLanguage + 1 OF Trie;  (* HyphTables *)
  tried: ARRAY Lang.maxLanguage + 1 OF BOOLEAN;  (* TriedFile *)
  (* by language, the mapping of its patterns' encoding, for words on
     a page (PLAN.md, Phase 14.5, decision 37); -1 until wanted *)
  encoding: ARRAY Lang.maxLanguage + 1 OF INTEGER;
  escapes: ARRAY 64 OF Escape;  (* tex_codes *)
  escapeCount: INTEGER;
  (* Hyphenate's str and rate, grown to the longest word *)
  hstr, hrate: LS.String;

(* tex_codes: TeX's escapes for 8-bit characters in hyphenation files,
   the Latin-3 ones from Ludovic Courtes, in the C's order, the first
   that matches being taken *)
PROCEDURE Esc(seq: ARRAY OF CHAR; code: INTEGER);
BEGIN
  COPY(seq, escapes[escapeCount].seq);
  escapes[escapeCount].ch := CHR(code); INC(escapeCount)
END Esc;

PROCEDURE InitEscapes;
BEGIN
  escapeCount := 0;
  Esc("`A", 0C0H); Esc("'A", 0C1H); Esc("^A", 0C2H); Esc("~A", 0C3H);
  Esc('"A', 0C4H); Esc("`a", 0E0H); Esc("'a", 0E1H); Esc("^a", 0E2H);
  Esc("~a", 0E3H); Esc('"a', 0E4H); Esc("cc", 0E7H);
  Esc("^C", 0C6H); Esc("^c", 0E6H);
  Esc("`E", 0C8H); Esc("'E", 0C9H); Esc("^E", 0CAH); Esc('"E', 0CBH);
  Esc("`e", 0E8H); Esc("'e", 0E9H); Esc("^e", 0EAH); Esc('"e', 0EBH);
  Esc("^G", 0D8H); Esc("^g", 0F8H); Esc("^H", 0A6H); Esc("^h", 0B6H);
  Esc("`I", 0CCH); Esc("'I", 0CDH); Esc("^I", 0CEH); Esc('"I', 0CFH);
  Esc("`\i", 0ECH); Esc("'\i", 0EDH); Esc("^\i", 0EEH); Esc('"\i', 0EFH);
  Esc("^J", 0ACH); Esc("^j", 0BCH);
  Esc("`O", 0D2H); Esc("'O", 0D3H); Esc("^O", 0D4H); Esc("~O", 0D5H);
  Esc('"O', 0D6H); Esc("`o", 0F2H); Esc("'o", 0F3H); Esc("^o", 0F4H);
  Esc("~o", 0F5H); Esc('"o', 0F6H);
  Esc("^S", 0DEH); Esc("^s", 0FEH);
  Esc("`U", 0D9H); Esc("'U", 0DAH); Esc("^U", 0DBH); Esc('"U', 0DCH);
  Esc("~U", 0DDH); Esc("`u", 0F9H); Esc("'u", 0FAH); Esc("^u", 0FBH);
  Esc('"u', 0FCH); Esc("~u", 0FDH)
END InitEscapes;

(* whether s[at..] begins with t *)
PROCEDURE At(VAR s: ARRAY OF CHAR; at: LONGINT; t: ARRAY OF CHAR): BOOLEAN;
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE (i < LEN(t)) & (t[i] # 0X) DO
    IF (at + i >= LEN(s)) OR (s[at + i] # t[i]) THEN RETURN FALSE END;
    INC(i)
  END;
  RETURN TRUE
END At;

(* DecodeEscapes(str, fname, hline_num): tok with TeX's escapes
   replaced by their characters, into out *)
PROCEDURE DecodeEscapes(VAR tok: LS.Buffer; VAR out: LS.Buffer;
                        fname: ARRAY OF CHAR; line: LONGINT);
  VAR q: LONGINT; i: INTEGER; rest: LS.Buffer;
BEGIN
  LS.Clear(out); q := 0;
  WHILE q < tok.len DO
    IF tok.s[q] = "\" THEN
      i := 0;
      WHILE (i < escapeCount) & ~At(tok.s^, q + 1, escapes[i].seq) DO
        INC(i)
      END;
      IF i < escapeCount THEN
        LS.Char(out, escapes[i].ch);
        q := q + LS.Length(escapes[i].seq) + 1
      ELSE
        LS.Clear(rest);
        INC(q); WHILE q < tok.len DO LS.Char(rest, tok.s[q]); INC(q) END;
        D.Begin(36, 1,
          'in hyphenation file %s, unknown escape sequence "%s" (line %d)',
          D.fatal, D.none);
        D.S(fname); D.S(rest.s^); D.I(line); D.End
      END
    ELSE LS.Char(out, tok.s[q]); INC(q)
    END
  END
END DecodeEscapes;

(* NewTrie *)
PROCEDURE NewTrie(nodeLim, stringLim: LONGINT): Trie;
  VAR t: Trie; i: INTEGER;
BEGIN
  NEW(t); t.classCount := 1;
  FOR i := 0 TO 255 DO t.class[i] := 0 END;
  NEW(t.node, nodeLim); t.nodeLim := nodeLim; t.nodeFree := 0;
  NEW(t.str, stringLim); t.stringLim := stringLim;
  t.stringFirst := stringLim;
  RETURN t
END NewTrie;

(* NewTrieString(str, T): s, with its 0X, put below the strings so far,
   and its offset, or -1 if there is no room. Offset 0 is never given,
   since a slot of 0 is empty (bug 36) *)
PROCEDURE NewTrieString(VAR s: ARRAY OF CHAR; from: LONGINT; t: Trie): LONGINT;
  VAR n, res, i: LONGINT;
BEGIN
  n := 0; WHILE s[from + n] # 0X DO INC(n) END;
  res := t.stringFirst - n - 1;
  IF res >= 1 THEN
    t.stringFirst := res;
    FOR i := 0 TO n DO t.str[res + i] := s[from + i] END
  ELSE res := -1
  END;
  RETURN res
END NewTrieString;

(* NewTrieNode *)
PROCEDURE NewTrieNode(t: Trie): LONGINT;
  VAR res, i: LONGINT;
BEGIN
  IF t.nodeFree + t.classCount > t.nodeLim THEN
    D.Error(36, 5, "hyphenation trie node limit exceeded", D.intern, D.none)
  END;
  res := t.nodeFree; t.nodeFree := t.nodeFree + t.classCount;
  FOR i := res TO t.nodeFree - 1 DO t.node[i] := 0 END;
  RETURN res
END NewTrieNode;

(* AddClassToTrie: the characters of s, the next class *)
PROCEDURE AddClassToTrie(VAR s: LS.Buffer; t: Trie);
  VAR i: LONGINT; c: INTEGER;
BEGIN
  ASSERT(t.stringFirst = t.stringLim, 105);
  FOR i := 0 TO s.len - 1 DO
    c := ORD(s.s[i]);
    IF t.class[c] = 0 THEN t.class[c] := t.classCount
    ELSE
      D.Begin(36, 6, "hyphenation class of %c may not be changed",
        D.intern, D.none);
      D.C(s.s[i]); D.End
    END
  END;
  INC(t.classCount)
END AddClassToTrie;

(* AltCompressValue: value v, its digits, as pairs (skip, digit + 2),
   a skip of 15 being followed by a 0 if need be *)
PROCEDURE CompressValue(VAR v: LS.Buffer; VAR out: ARRAY OF CHAR);
  VAR q, prev, p: LONGINT;
BEGIN
  prev := -1; p := 0;
  FOR q := 0 TO v.len - 1 DO
    IF (v.s[q] # "0") OR (q - prev - 1 >= 15) THEN
      out[p] := CHR((q - prev - 1) * 16 + ORD(v.s[q]) - ORD("0") + 2);
      INC(p); prev := q
    END
  END;
  out[p] := 0X
END CompressValue;

(* TrieInsert(key, value, T, fname, hline_num): FALSE if the strings
   are full *)
PROCEDURE TrieInsert(VAR key, value: LS.Buffer; t: Trie;
                     fname: ARRAY OF CHAR; line: LONGINT): BOOLEAN;
  VAR s, cv: LS.String; i, cur, next, pos, ch, sp, vp: LONGINT;
BEGIN
  (* the first insertion: class_count a multiple of NODE_MULT, and the
     root *)
  IF t.nodeFree = 0 THEN
    t.classCount := SHORT((t.classCount + nodeMult - 1) DIV nodeMult * nodeMult);
    cur := NewTrieNode(t)
  END;
  NEW(cv, 2 * value.len + 2); CompressValue(value, cv^);

  (* ClassConvert *)
  NEW(s, key.len + 1);
  FOR i := 0 TO key.len - 1 DO
    ch := t.class[ORD(key.s[i])];
    IF ch = 0 THEN
      D.Begin(36, 2,
        "in hyphenation file %s, line %d: character (octal %o) is not in any class",
        D.fatal, D.none);
      D.S(fname); D.I(line); D.I(ORD(key.s[i])); D.End
    END;
    s[i] := CHR(ch)
  END;
  s[key.len] := 0X;

  (* cur is a node of the trie with prefix s[0..i-1] *)
  cur := 0; i := 0;
  LOOP
    IF s[i] = 0X THEN
      (* the key ends: its value, alone *)
      IF t.node[cur] # 0 THEN
        D.Begin(36, 7, "hyphenation string %s already inserted",
          D.intern, D.none);
        D.S(key.s^); D.End
      END;
      vp := NewTrieString(cv^, 0, t);
      IF vp < 0 THEN RETURN FALSE END;
      t.node[cur] := SHORT(SHORT(-vp));
      RETURN TRUE
    END;

    next := t.node[cur + ORD(s[i])];
    IF next = 0 THEN
      (* no key goes on this way: the rest of s, then its value *)
      vp := NewTrieString(cv^, 0, t);
      IF vp < 0 THEN RETURN FALSE END;
      sp := NewTrieString(s^, i + 1, t);
      IF sp < 0 THEN RETURN FALSE END;
      t.node[cur + ORD(s[i])] := SHORT(SHORT(-sp));
      RETURN TRUE
    END;

    IF next < 0 THEN
      (* one key went on this way: its string moves down a level, under
         a new node *)
      pos := -next; ch := ORD(t.str[pos]);
      IF t.stringFirst = pos THEN INC(t.stringFirst) END;
      next := NewTrieNode(t) DIV nodeMult;
      t.node[cur + ORD(s[i])] := SHORT(SHORT(next));
      t.node[nodeMult * next + ch] := SHORT(SHORT(-(pos + 1)))
    END;

    cur := nodeMult * next; INC(i)
  END
END TrieInsert;

(* CompressTrie: the nodes cut to those used, and the strings moved to
   the start of their memory, from the byte before the first, so that
   no offset is 0 (bug 36) *)
PROCEDURE CompressTrie(t: Trie);
  VAR base, i, n: LONGINT; s: LS.String;
BEGIN
  t.nodeLim := t.nodeFree;
  base := t.stringFirst - 1;
  FOR i := 0 TO t.nodeLim - 1 DO
    IF t.node[i] < 0 THEN t.node[i] := SHORT(SHORT(-(-t.node[i] - base))) END
  END;
  n := t.stringLim - base;
  NEW(s, n); s[0] := 0X;
  FOR i := 1 TO n - 1 DO s[i] := t.str[base + i] END;
  t.str := s; t.stringFirst := 0; t.stringLim := n
END CompressTrie;

(* BePutInt and BePutShort: big-endian *)
PROCEDURE PutInt(f: LoutIO.File; v: LONGINT);
BEGIN
  IF v < 0 THEN v := v + 100000000H END;
  LoutIO.Char(f, CHR(v DIV 1000000H MOD 256));
  LoutIO.Char(f, CHR(v DIV 10000H MOD 256));
  LoutIO.Char(f, CHR(v DIV 100H MOD 256));
  LoutIO.Char(f, CHR(v MOD 256))
END PutInt;

PROCEDURE PutShort(f: LoutIO.File; v: LONGINT);
BEGIN
  IF v < 0 THEN v := v + 10000H END;
  LoutIO.Char(f, CHR(v DIV 100H MOD 256));
  LoutIO.Char(f, CHR(v MOD 256))
END PutShort;

(* the packed file, as TrieRead writes it: magic, class_count, the
   classes, node_lim, node_free, string_lim, string_first, the nodes,
   the strings *)
PROCEDURE WritePacked(t: Trie; name: ARRAY OF CHAR);
  VAR f: LoutIO.File; i: LONGINT;
BEGIN
  f := LoutIO.Open(name, "w");
  IF f = NIL THEN
    D.Begin(36, 14, "cannot write to hyphenation file %s", D.fatal, D.none);
    D.S(name); D.End
  END;
  PutInt(f, trieMagic); PutInt(f, t.classCount);
  FOR i := 0 TO 255 DO LoutIO.Char(f, CHR(t.class[i])) END;
  PutInt(f, t.nodeLim); PutInt(f, t.nodeFree);
  PutInt(f, t.stringLim); PutInt(f, t.stringFirst);
  FOR i := 0 TO t.nodeFree - 1 DO PutShort(f, t.node[i]) END;
  FOR i := 0 TO t.stringLim - 1 DO LoutIO.Char(f, t.str[i]) END;
  IF ~LoutIO.Close(f) THEN
    D.Begin(36, 14, "cannot write to hyphenation file %s", D.fatal, D.none);
    D.S(name); D.End
  END
END WritePacked;

(* the packed file f, read; any fault is error 36.17 *)
PROCEDURE ReadPacked(f: LoutIO.File; name: ARRAY OF CHAR): Trie;
  VAR t: Trie; ok: BOOLEAN; i, v, magic: LONGINT;

  PROCEDURE Bad;
  BEGIN
    D.Begin(36, 17, "error on read from packed hyphenation file %s",
      D.fatal, D.none);
    D.S(name); D.End
  END Bad;

  PROCEDURE Byte(): LONGINT;
    VAR c: INTEGER;
  BEGIN
    c := LoutIO.Get(f);
    IF c = LoutIO.eof THEN ok := FALSE; c := 0 END;
    RETURN c
  END Byte;

  PROCEDURE Int(): LONGINT;
    VAR v: LONGINT;
  BEGIN
    v := Byte(); v := v * 256 + Byte(); v := v * 256 + Byte();
    v := v * 256 + Byte();
    IF v >= 80000000H THEN v := v - 100000000H END;
    RETURN v
  END Int;

BEGIN
  ok := TRUE; magic := Int();
  IF ~ok THEN Bad END;
  IF magic # trieMagic THEN
    D.Begin(36, 18, "bad magic number in hyphenation file %s", D.fatal,
      D.none);
    D.S(name); D.End
  END;
  NEW(t);
  v := Int();
  IF (v < 1) OR (v > 256) THEN Bad END;
  t.classCount := SHORT(v);
  FOR i := 0 TO 255 DO t.class[i] := SHORT(Byte()) END;
  t.nodeLim := Int(); t.nodeFree := Int();
  t.stringLim := Int(); t.stringFirst := Int();
  IF ~ok OR (t.nodeFree < 0) OR (t.nodeFree > nodeLimit)
     OR (t.stringLim < 0) OR (t.stringLim > stringLimit + 1) THEN Bad
  END;
  NEW(t.node, t.nodeFree + 1);  (* + 1: poc gives no array of 0 *)
  FOR i := 0 TO t.nodeFree - 1 DO
    v := Byte() * 256; v := v + Byte();
    IF v >= 8000H THEN v := v - 10000H END;
    t.node[i] := SHORT(SHORT(v))
  END;
  (* two bytes of 0X past the strings end every string and value *)
  NEW(t.str, t.stringLim + 2);
  FOR i := 0 TO t.stringLim - 1 DO t.str[i] := CHR(Byte()) END;
  t.str[t.stringLim] := 0X; t.str[t.stringLim + 1] := 0X;
  IF ~ok THEN Bad END;

  (* the trie whole: each class has its slot in a node, and each slot
     names a node or a string that is there *)
  IF t.nodeFree > 0 THEN
    FOR i := 0 TO 255 DO
      IF t.class[i] >= t.classCount THEN Bad END
    END;
    IF t.nodeFree < t.classCount THEN Bad END;
    FOR i := 0 TO t.nodeFree - 1 DO
      v := t.node[i];
      IF (v > 0) & (nodeMult * v + t.classCount > t.nodeFree)
         OR (v < 0) & (-v >= t.stringLim) THEN Bad
      END
    END
  END;
  RETURN t
END ReadPacked;

(* sscanf's %d: an optional sign and at least one digit *)
PROCEDURE ScanInt(VAR s: LS.Buffer; VAR v: LONGINT): BOOLEAN;
  VAR i: LONGINT; neg: BOOLEAN;
BEGIN
  i := 0; neg := FALSE;
  IF (s.len > 0) & ((s.s[0] = "+") OR (s.s[0] = "-")) THEN
    neg := s.s[0] = "-"; i := 1
  END;
  IF (i >= s.len) OR (s.s[i] < "0") OR (s.s[i] > "9") THEN RETURN FALSE END;
  v := 0;
  WHILE (i < s.len) & (s.s[i] >= "0") & (s.s[i] <= "9") DO
    IF v < 100000000 THEN v := v * 10 + ORD(s.s[i]) - ORD("0") END;
    INC(i)
  END;
  IF neg THEN v := -v END;
  RETURN TRUE
END ScanInt;

(* C's isspace, in the C locale *)
PROCEDURE IsSpace(c: CHAR): BOOLEAN;
BEGIN RETURN (c = " ") OR (c >= 9X) & (c <= 0DX)
END IsSpace;

(* TrieRead(lnum, success): language lnum's trie, from its packed
   file, made first from its hyphenation file if need be; NIL if it has
   none, and then ok is whether that is as it should be *)
PROCEDURE TrieRead(lnum: INTEGER; VAR ok: BOOLEAN): Trie;
  VAR fname: N.Word; packed, unpacked: INTEGER; pf, uf: LoutIO.File;
    t: Trie; line: LS.Buffer; tok, str, key, value: LS.Buffer;
    state, j: INTEGER; hline, bpos, limit, v, i: LONGINT; prev: CHAR;
    name, fn: LS.String; b: LS.Buffer;

  (* Closes the unpacked file after a warning that gives up on it,
     which the C leaves open (upstream bug 78) *)
  PROCEDURE Drop(f: LoutIO.File);
  BEGIN IF LoutIO.Close(f) THEN END
  END Drop;

  PROCEDURE TooLarge(num: INTEGER);
  BEGIN
    D.Begin(36, num, "hyphenation file %s%s is too large (at line %d)",
      D.warn, fname.pos);
    D.S(fname.text^); D.S(C.hyphSuffix); D.I(hline); D.End
  END TooLarge;

  PROCEDURE Fatal(num: INTEGER; fmt: ARRAY OF CHAR; f: INTEGER);
    VAR n: LS.String;
  BEGIN
    n := F.FileName(f);
    D.Begin(36, num, fmt, D.fatal, D.none); D.S(n^); D.End
  END Fatal;

BEGIN
  fname := Lang.Hyph(lnum);
  IF fname = NIL THEN ok := FALSE; RETURN NIL END;

  packed := F.DefineFile(fname.text^, packedSuffix, fname.pos,
    F.hyphPackedFile, F.hyphPath);
  (* an initializing run makes the packed file again (Ian Jackson's) *)
  IF C.initializeAll THEN pf := NIL
  ELSE pf := F.OpenFile(packed, FALSE, FALSE)
  END;

  IF pf = NIL THEN
    unpacked := F.DefineFile(fname.text^, C.hyphSuffix, fname.pos,
      F.hyphFile, F.hyphPath);
    uf := F.OpenFile(unpacked, FALSE, FALSE);
    IF uf = NIL THEN
      fn := F.FileName(unpacked);
      D.Begin(36, 8, "cannot open hyphenation file %s", D.warn, D.none);
      D.S(fn^); D.End;
      ok := FALSE; RETURN NIL
    END;

    (* the header, or a placeholder for a language not hyphenated *)
    IF ~LoutIO.ReadLine(uf, line)
       OR ~LS.Equal(line.s^, "Lout hyphenation information")
          & ~LS.Equal(line.s^, "Lout hyphenation placeholder") THEN
      Fatal(9, "header line of hyphenation file %s missing", unpacked)
    END;
    IF ~LS.Equal(line.s^, "Lout hyphenation information") THEN
      ok := LoutIO.Close(uf); ok := TRUE; RETURN NIL
    END;

    (* the classes, exceptions and patterns *)
    t := NewTrie(nodeLimit, stringLimit);
    state := startState; hline := 1; limit := 0;
    WHILE LoutIO.ReadLine(uf, line) DO
      INC(hline); bpos := 0;
      LOOP
        (* the next word, as sscanf's %s, up to one beginning with % *)
        WHILE (bpos < line.len) & IsSpace(line.s[bpos]) DO INC(bpos) END;
        IF (bpos >= line.len) OR (line.s[bpos] = 0X) THEN EXIT END;
        LS.Clear(tok);
        WHILE (bpos < line.len) & (line.s[bpos] # 0X) & ~IsSpace(line.s[bpos]) DO
          LS.Char(tok, line.s[bpos]); INC(bpos)
        END;
        IF tok.s[0] = "%" THEN EXIT END;
        DecodeEscapes(tok, str, fname.text^, hline);

        CASE state OF
        | startState:
          IF ~LS.Equal(str.s^, "Classes:") THEN
            Fatal(10, "Classes heading of hyphenation file %s missing",
              unpacked)
          END;
          state := classesState
        | classesState:
          IF LS.Equal(str.s^, "Exceptions:") THEN state := exceptionsState
          ELSIF LS.Equal(str.s^, "Patterns:") THEN state := patternsState
          ELSIF LS.Equal(str.s^, "LengthLimit:") THEN
            state := lengthLimitState
          ELSE AddClassToTrie(str, t)
          END
        | exceptionsState:
          IF LS.Equal(str.s^, "Patterns:") THEN state := patternsState
          ELSIF LS.Equal(str.s^, "LengthLimit:") THEN
            state := lengthLimitState
          ELSE
            (* .word., 8 between letters, 9 where a - is *)
            LS.Clear(key); LS.Clear(value);
            LS.Char(key, "."); LS.Char(value, "8"); prev := "8";
            FOR i := 0 TO str.len - 1 DO
              IF str.s[i] = "-" THEN prev := "9"
              ELSE LS.Char(key, str.s[i]); LS.Char(value, prev); prev := "8"
              END
            END;
            LS.Char(key, "."); LS.Char(value, prev); LS.Char(value, "8");
            IF ~TrieInsert(key, value, t, fname.text^, hline) THEN
              TooLarge(11); Drop(uf); ok := FALSE; RETURN NIL
            END
          END
        | lengthLimitState:
          IF LS.Equal(str.s^, "Patterns:") THEN state := patternsState
          ELSIF ScanInt(str, v) THEN limit := v
          ELSE
            D.Begin(36, 20, "bad LengthLimit in hyphenation file %s%s (line %d)",
              D.warn, fname.pos);
            D.S(fname.text^); D.S(C.hyphSuffix); D.I(hline); D.End;
            Drop(uf); ok := FALSE; RETURN NIL
          END
        | patternsState:
          (* each letter's rating, the digit before it, 0 if none *)
          LS.Clear(key); LS.Clear(value); prev := "0"; j := 0;
          FOR i := 0 TO str.len - 1 DO
            IF (str.s[i] >= "0") & (str.s[i] <= "9") THEN prev := str.s[i]
            ELSE
              LS.Char(key, str.s[i]); LS.Char(value, prev); prev := "0";
              INC(j)
            END
          END;
          LS.Char(value, prev);
          IF (limit = 0) OR (j <= limit) THEN
            IF ~TrieInsert(key, value, t, fname.text^, hline) THEN
              TooLarge(12); Drop(uf); ok := FALSE; RETURN NIL
            END
          END
        END
      END
    END;
    IF state # patternsState THEN
      Fatal(13, "format error in hyphenation file %s", unpacked)
    END;
    ok := LoutIO.Close(uf);
    CompressTrie(t);

    (* the packed file, beside the unpacked one: not FileName(packed),
       whose directory may not be right *)
    name := F.FileName(unpacked);
    LS.Clear(b); LS.Append(b, name^);
    LS.Truncate(b, b.len - LS.Length(C.hyphSuffix));
    LS.Append(b, packedSuffix);
    WritePacked(t, b.s^);
    pf := F.OpenFile(packed, FALSE, FALSE);
    IF pf = NIL THEN Fatal(15, "cannot open hyphenation file %s", packed)
    END
  END;

  name := F.FileName(packed);
  t := ReadPacked(pf, name^);
  ok := LoutIO.Close(pf);
  ok := TRUE;
  RETURN t
END TrieRead;

(* ReadHyphTable(lnum): language lnum's trie read; whether it was as it
   should be *)
PROCEDURE ReadHyphTable*(lnum: INTEGER): BOOLEAN;
  VAR ok: BOOLEAN;
BEGIN
  ASSERT((lnum > 0) & (tables[lnum] = NIL) & ~tried[lnum], 105);
  tables[lnum] := TrieRead(lnum, ok);
  tried[lnum] := TRUE;
  RETURN ok
END ReadHyphTable;

(* AltUncompressValue and AccumulateRating: the value at t.str[at],
   each place's rating the greater of it and rate's, from rate[from] *)
PROCEDURE Accumulate(t: Trie; at: LONGINT; VAR rate: ARRAY OF CHAR;
                     from, n: LONGINT);
  VAR k: LONGINT; c: INTEGER; d: CHAR;
BEGIN
  k := from;
  WHILE t.str[at] # 0X DO
    c := ORD(t.str[at]); INC(at);
    k := k + c DIV 16;  (* skip that many 0s *)
    IF k >= n THEN RETURN END;
    d := CHR(c MOD 16 + ORD("0") - 2);
    IF d > rate[k] THEN rate[k] := d END;
    INC(k)
  END
END Accumulate;

(* y split before y.text[at]: the rest, a word with y's attributes,
   after y, with a hyphenation gap (&0ch) between; y keeps text[..at-1]
   and is sized by the caller *)
PROCEDURE Split(link: Node; y: N.Word; at: LONGINT);
  VAR z: N.Word; g: N.GapObj; b: LS.Buffer; i: LONGINT;
BEGIN
  LS.Clear(b); i := at;
  WHILE y.text[i] # 0X DO LS.Char(b, y.text[i]); INC(i) END;
  z := L.MakeWord(N.word, b.s^, y.pos);
  z.wordFont := y.wordFont; z.wordColour := y.wordColour;
  z.textMap := y.textMap;
  z.wordUnderlineColour := y.wordUnderlineColour;
  z.wordTexture := y.wordTexture; z.wordOutline := y.wordOutline;
  z.wordLanguage := y.wordLanguage;
  z.wordBaselinemark := y.wordBaselinemark; z.wordStrut := y.wordStrut;
  z.wordLigatures := y.wordLigatures; z.wordHyph := y.wordHyph;
  z.underline := y.underline;
  Fonts.WordSize(z);
  L.Link(L.NextDown(link), z);
  g := L.NewGapObj();
  g.hspace := 0; g.vspace := 0;
  N.SetGap(g.gap, FALSE, FALSE, TRUE, N.fixedUnit, N.hyphMode, 0);
  g.underline := y.underline;
  L.Link(L.NextDown(link), g);
  L.Link(g, L.MakeWord(N.word, gapZeroHyph, y.pos));
  L.Own(y);  (* a copy may share its text *)
  y.text[at] := 0X
END Split;

(* The mapping of the encoding language lnum's patterns are written
   in, read the first time (decision 37). The files say it only in
   their comments, and in the characters of their classes: Latin-2
   for the Central European languages, KOI8-R for Russian, Latin-3
   (through the escapes of InitEscapes) for Esperanto, Latin-1 for the
   rest. Magyar's file uses Latin-1's otilde and ucircumflex for
   odblacute and udblacute, as Lout's Latin-1 fonts have neither, so a
   page word with those is not hyphenated. *)
PROCEDURE Encoding(lnum: INTEGER; pos: D.Pos): INTEGER;
  VAR fname: N.Word; i, j: LONGINT; base: ARRAY 64 OF CHAR;
BEGIN
  IF encoding[lnum] < 0 THEN
    fname := Lang.Hyph(lnum);
    (* the file's last component, without a suffix *)
    i := 0; j := 0;
    WHILE fname.text[i] # 0X DO
      IF fname.text[i] = "/" THEN j := 0
      ELSIF j < LEN(base) - 1 THEN base[j] := fname.text[i]; INC(j)
      END;
      INC(i)
    END;
    base[j] := 0X;
    i := 0; WHILE (base[i] # 0X) & (base[i] # ".") DO INC(i) END;
    base[i] := 0X;
    IF (base = "czech") OR (base = "polish") OR (base = "slovak")
       OR (base = "croatian") OR (base = "slovenia")
       OR (base = "uppersorbian") THEN
      encoding[lnum] := Maps.Load("LtLatin2.LCM", pos, FALSE)
    ELSIF base = "russian" THEN
      encoding[lnum] := Maps.Load("LtKOI8.LCM", pos, FALSE)
    ELSIF base = "esperanto" THEN
      encoding[lnum] := Maps.Load("LtLatin3.LCM", pos, FALSE)
    ELSE encoding[lnum] := Maps.Load("LtLatin1.LCM", pos, FALSE)
    END
  END;
  RETURN encoding[lnum]
END Encoding;

(* key, the text of y, a word set in a page's codes, in the encoding
   of language lnum's patterns, a character for a character; FALSE if
   one is not in it *)
PROCEDURE InEncoding(y: N.Word; lnum: INTEGER; VAR key: LS.String): BOOLEAN;
  VAR m, i, n: LONGINT; c: CHAR;
BEGIN
  m := Encoding(lnum, y.pos);
  n := 0; WHILE y.text[n] # 0X DO INC(n) END;
  NEW(key, n + 1);
  FOR i := 0 TO n - 1 DO
    c := Maps.Code(SHORT(m), Maps.Shown(y.textMap, y.text[i]));
    IF c = 0X THEN RETURN FALSE END;
    key[i] := c
  END;
  key[n] := 0X;
  RETURN TRUE
END InEncoding;

(* whether x is a hyphenation gap *)
PROCEDURE IsHyphGap(x: Node): BOOLEAN;
BEGIN
  RETURN (x.kind = N.gapObj) & (x(N.GapObj).gap.mode = N.hyphMode)
END IsHyphGap;

(* Hyphenate(x): ACAT x with a hyphenation gap at each place its words
   may be broken; x *)
PROCEDURE Hyphenate*(x: Node): Node;
  VAR link, nextLink, z: Node; y: N.Word; t: Trie; lnum: INTEGER;
    key: LS.String; start, stop, n, i, ss, s, cur, next, rem, p, q: LONGINT;
    hyphenated, ok: BOOLEAN; f: Fonts.Font; code: CHAR;
BEGIN
  ASSERT(x.kind = N.acat, 105);
  link := L.Down(x);
  WHILE link # x DO
    z := L.Child(link);
    (* no break in a word before &<len>h *)
    IF N.IsWord(z.kind) & z(N.Word).wordHyph & (L.NextDown(link) # x)
       & IsHyphGap(L.Child(L.NextDown(link))) THEN
      z(N.Word).wordHyph := FALSE
    END;
    IF ~N.IsWord(z.kind) OR (z(N.Word).text[0] = 0X)
       OR ~z(N.Word).wordHyph THEN
      IF IsHyphGap(z) THEN
        z(N.GapObj).gap.nobreak := FALSE;
        (* nor in a word after it *)
        IF L.NextDown(link) # x THEN
          z := L.Child(L.NextDown(link));
          IF N.IsWord(z.kind) THEN z(N.Word).wordHyph := FALSE END
        END
      END
    ELSE
      y := z(N.Word);
      lnum := y.wordLanguage;
      IF lnum = 0 THEN
        D.Begin(36, 19, "no current language for word %s", D.fatal, y.pos);
        D.S(y.text^); D.End
      END;
      t := tables[lnum];
      IF (t = NIL) & ~tried[lnum] THEN
        t := TrieRead(lnum, ok); tables[lnum] := t; tried[lnum] := TRUE
      END;
      (* no trie, or one with nothing in it (bug 38) *)
      (* a word on a page is hyphenated in the patterns' encoding, if
         it can be put in it (decision 37) *)
      IF ~Maps.IsPage(y.textMap) THEN key := y.text
      ELSIF (t # NIL) & ~InEncoding(y, lnum, key) THEN t := NIL
      END;
      IF (t # NIL) & (t.nodeFree > 0) THEN
        start := 0;
        WHILE t.class[ORD(key[start])] = punctClass DO INC(start) END;
        stop := start;
        WHILE t.class[ORD(key[stop])] > punctClass DO INC(stop) END;

        IF key[stop] = "-" THEN
          (* a - ends the run: break there only, unless it ends the word *)
          IF key[stop + 1] # 0X THEN
            Split(link, y, stop + 1); Fonts.WordSize(y);
            link := L.NextDown(link)
          END
        ELSIF (stop - start >= 5)
           & ((key[stop] = 0X) OR (t.class[ORD(key[stop])] # killClass)) THEN
          (* hstr: the classes of the run, between punctuation; hrate:
             its ratings, all 0 *)
          n := stop - start;
          IF LEN(hstr^) < n + 3 THEN NEW(hstr, n + 3); NEW(hrate, n + 4) END;
          hstr[0] := CHR(punctClass);
          FOR i := 0 TO n - 1 DO hstr[i + 1] := CHR(t.class[ORD(key[start + i])]) END;
          hstr[n + 1] := CHR(punctClass); hstr[n + 2] := 0X;
          FOR i := 0 TO n + 2 DO hrate[i] := "0" END;
          hrate[n + 3] := 0X;

          (* for each suffix of hstr, the patterns that are its
             prefixes *)
          ss := 0;
          REPEAT
            cur := 0; s := ss;
            LOOP
              IF t.node[cur] < 0 THEN
                Accumulate(t, -t.node[cur], hrate^, ss, n + 3)
              END;
              IF hstr[s] = 0X THEN EXIT END;
              next := t.node[cur + ORD(hstr[s])];
              IF next = 0 THEN EXIT END;
              IF next < 0 THEN
                (* a string: the rest of one pattern, then its value *)
                rem := -next;
                LOOP
                  IF t.str[rem] = 0X THEN
                    Accumulate(t, rem + 1, hrate^, ss, n + 3); EXIT
                  END;
                  INC(s);
                  IF hstr[s] # t.str[rem] THEN EXIT END;
                  INC(rem)
                END;
                EXIT
              END;
              cur := nodeMult * next; INC(s)
            END;
            INC(ss)
          UNTIL ORD(hstr[ss + 1]) = punctClass;

          (* no break inside a ligature: the rating of the place after
             its first character is cleared (bug 39) *)
          IF (y.wordFont >= 1) THEN
            f := Fonts.Get(y.wordFont); p := 0;
            WHILE y.text[p] # 0X DO
              IF f.Ligature(y.text^, p, q, code) THEN
                i := p - start + 2;
                IF (i >= 0) & (i <= n + 2) THEN hrate[i] := "0" END
              END;
              INC(p)
            END
          END;

          (* a break where the rating is odd *)
          hyphenated := FALSE; nextLink := L.NextDown(link);
          FOR i := n - 1 TO 3 BY -1 DO
            IF ODD(ORD(hrate[i]) - ORD("0")) THEN
              Split(link, y, start + i - 1); hyphenated := TRUE
            END
          END;
          IF hyphenated THEN
            Fonts.WordSize(y); link := L.PrevDown(nextLink)
          END
        END
      END
    END;
    link := L.NextDown(link)
  END;
  RETURN x
END Hyphenate;

(* HyphInit, and ReadHyphTable given to the languages module *)
PROCEDURE Init*;
  VAR i: INTEGER;
BEGIN
  FOR i := 0 TO Lang.maxLanguage DO
    tables[i] := NIL; tried[i] := FALSE; encoding[i] := -1
  END;
  Lang.readHyphTable := ReadHyphTable
END Init;

BEGIN
  InitEscapes; NEW(hstr, 64); NEW(hrate, 64)
END LoutHyph.
