MODULE LoutMaps;
(* LoutMaps: character mappings, read from Lout's LCM files: for each
   code of a font's encoding, the name of its character (glyph), and
   its upper case, lower case, unaccented form and accent.

   With LoutChars, this is where tables indexed by a character of a
   word are kept (PLAN.md, Design: room for UTF-8 later). Small
   capitals (z38's MapSmallCaps) need the fonts, and are in LoutFonts,
   which breaks the C's cycle between z37 and z38.

   A mapping is a number from 1; 0 is no mapping (@Mapping { - }).
   At most 19 are read from files, as in the C. The nth read is named
   "vec" followed by n + 1 in PostScript, as the C names it.

   Under -8 (Phase 14.5, decision 35) a face's extra pages each have
   a mapping polout makes, not reads: a page mapping. Its codes below
   128 are its base mapping's, and the others are given to characters
   as they are first set (AddChar), never taken back. It is named
   "pvec" followed by its number among them, and is printed on every
   page that uses it (EnsurePrinted), not in the setup, since it may
   grow after any page.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z38.c
   (MapInit, NameInsert, NameRetrieve, MapLoad, MapCharEncoding,
   MapEncodingName, MapEnsurePrinted, MapPrintEncodings,
   MapPrintPSResources, MapIsLowerCase).

   Where this differs from the C (PLAN.md, upstream bugs 29, 30 and 34):
   - mapping 0 is one with no characters, whose unaccented form of
     each character is itself, where the C read its table of mappings
     at 0, which is NULL, and crashed;
   - a code of 256 is too large (error 38.9), and the message says
     the largest is 255, where the C took 256, the largest its message
     gave, and wrote past the end of its tables;
   - a map whose value has no ";" after it ends the line's maps, where
     the C read the same map again for ever;
   - a line with a code but no name has no maps, where the C looked for
     them from a position it had not set, and is taken as having no
     name, where the C checked the previous line's.
   Lines have no length limit (z45's ReadOneLine cut them at 510 bytes).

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

IMPORT LoutDiag, LoutIO, LS := LoutStrings, F := LoutFiles, OT := LoutOpenType;

CONST
  (* the maps of a mapping *)
  upper* = 0; lower* = 1; unaccented* = 2; accent* = 3;
  maps = 4;
  maxMap = 20;     (* MAX_MAP: mappings read are at most maxMap - 1 *)
  maxChash = 353;  (* MAX_CHASH: the size of a mapping's hash table *)
  maxChars = 256;  (* MAX_CHARS *)
  noChar = "-none-";  (* STR_NOCHAR: a code with no character *)
  broken = 105;
  (* glyph runes (decision 42): a glyph that @Char names, whose name
     has no Unicode of 128 or over, stands in a word's runes and a
     page's codes as glyphRunes + its number in glyphNames, beyond
     every Unicode *)
  glyphRunes* = 110000H;

TYPE
  PrintProc* = PROCEDURE (m: INTEGER);

  Mapping = POINTER TO MappingDesc;
  MappingDesc = RECORD
    fileName: LS.String;
    fnum: INTEGER;
    seenRecoded: BOOLEAN;  (* a font using it needs recoding *)
    lastPagePrinted: INTEGER;
    name: LS.String;  (* its PostScript name *)
    vector: ARRAY maxChars OF LS.String;  (* character names *)
    hash: ARRAY maxChash OF CHAR;  (* codes, 0X where empty *)
    map: ARRAY maps, maxChars OF CHAR;
    (* under -8 (Phase 14.4), made when first asked for: each code's
       Unicode, -1 if its name has none, and the codes whose Unicode is
       128 or over (Symbol's alpha is at 97), ordered by it, the lowest
       code first *)
    uni: POINTER TO ARRAY maxChars OF LONGINT;
    byUni: ARRAY maxChars OF CHAR;
    nUni: INTEGER;
    page: BOOLEAN;  (* a page mapping (Phase 14.5) *)
    next: INTEGER   (* a page mapping's first free code, maxChars if none *)
  END;
  Table = POINTER TO ARRAY OF Mapping;
  Names = POINTER TO ARRAY OF LS.String;

VAR
  table: Table;
  top: INTEGER;  (* the first free slot in table; 0 is no mapping *)
  nRead, nPages: INTEGER;  (* the mappings read, and the page mappings *)
  notdef: LS.String;  (* the name of an undefined character *)
  glyphNames: Names;  (* glyph runes' names *)
  nGlyphs: INTEGER;

PROCEDURE Hash(s: ARRAY OF CHAR): INTEGER;
  VAR i, pos: INTEGER;
BEGIN
  pos := 0;
  IF s[0] # 0X THEN
    pos := 2 * ORD(s[0]); i := 1;
    WHILE (i < LEN(s)) & (s[i] # 0X) DO INC(pos, ORD(s[i])); INC(i) END
  END;
  RETURN pos MOD maxChash
END Hash;

PROCEDURE NameInsert(VAR name: ARRAY OF CHAR; code: INTEGER; map: Mapping);
  VAR pos: INTEGER;
BEGIN
  pos := Hash(name);
  WHILE map.hash[pos] # 0X DO pos := (pos + 1) MOD maxChash END;
  map.vector[code] := LS.New(name);
  map.hash[pos] := CHR(code)
END NameInsert;

(* the code of the character named name in map, 0X if none *)
PROCEDURE NameRetrieve(name: ARRAY OF CHAR; map: Mapping): CHAR;
  VAR pos: INTEGER; ch: CHAR;
BEGIN
  pos := Hash(name);
  ch := map.hash[pos];
  WHILE (ch # 0X) & ~LS.Equal(map.vector[ORD(ch)]^, name) DO
    pos := (pos + 1) MOD maxChash; ch := map.hash[pos]
  END;
  RETURN ch
END NameRetrieve;

(* Scanning a line as sscanf does *)

PROCEDURE IsSpace(c: CHAR): BOOLEAN;
BEGIN RETURN (c = " ") OR (c >= 9X) & (c <= 0DX)
END IsSpace;

PROCEDURE SkipSpace(VAR s: ARRAY OF CHAR; VAR i: LONGINT);
BEGIN WHILE IsSpace(s[i]) DO INC(i) END
END SkipSpace;

(* %d (base 10) or %o (base 8) from s[i]: FALSE if there is no number.
   A value too large for an int is kept large, so that it is still too
   large for a character code, where the C's is undefined. *)
PROCEDURE ScanInt(VAR s: ARRAY OF CHAR; VAR i: LONGINT; base: INTEGER;
                  VAR v: LONGINT): BOOLEAN;
  VAR neg, any: BOOLEAN; d: INTEGER;
BEGIN
  SkipSpace(s, i);
  neg := FALSE;
  IF s[i] = "-" THEN neg := TRUE; INC(i) ELSIF s[i] = "+" THEN INC(i) END;
  v := 0; any := FALSE;
  LOOP
    d := ORD(s[i]) - ORD("0");
    IF (d < 0) OR (d >= base) THEN EXIT END;
    IF v < 10000000000 THEN v := v * base + d END;
    any := TRUE; INC(i)
  END;
  IF neg THEN v := -v END;
  RETURN any
END ScanInt;

(* %s from s[i] into b: FALSE at the line's end *)
PROCEDURE ScanWord(VAR s: ARRAY OF CHAR; VAR i: LONGINT;
                   VAR b: LS.Buffer): BOOLEAN;
BEGIN
  SkipSpace(s, i); LS.Clear(b);
  WHILE (s[i] # 0X) & ~IsSpace(s[i]) DO LS.Char(b, s[i]); INC(i) END;
  RETURN b.len > 0
END ScanWord;

(* "%d %o %s" from the start of line: how many it found, as sscanf
   says, with i after the last *)
PROCEDURE ScanCodes(VAR line: ARRAY OF CHAR; VAR i, dc, oc: LONGINT;
                    VAR cn: LS.Buffer): INTEGER;
  VAR count: INTEGER;
BEGIN
  i := 0; count := 0; LS.Clear(cn);
  IF ScanInt(line, i, 10, dc) THEN
    INC(count);
    IF ScanInt(line, i, 8, oc) THEN
      INC(count);
      IF ScanWord(line, i, cn) THEN INC(count) END
    END
  END;
  RETURN count
END ScanCodes;

PROCEDURE LineError(num: INTEGER; fmt: ARRAY OF CHAR; pos: LoutDiag.Pos;
                    line: INTEGER);
BEGIN
  LoutDiag.Begin(38, num, fmt, LoutDiag.fatal, pos);
  LoutDiag.I(line); LoutDiag.End
END LineError;

PROCEDURE CodeError(num: INTEGER; fmt: ARRAY OF CHAR; pos: LoutDiag.Pos;
                    code: LONGINT; line: INTEGER);
BEGIN
  LoutDiag.Begin(38, num, fmt, LoutDiag.fatal, pos);
  LoutDiag.I(code); LoutDiag.I(line); LoutDiag.End
END CodeError;

(* The first pass: the codes and names only *)
PROCEDURE ReadNames(fp: LoutIO.File; map: Mapping; pos: LoutDiag.Pos);
  VAR line, cn: LS.Buffer; i, dc, oc, prev: LONGINT; lnum, count: INTEGER;
    ch: CHAR;
BEGIN
  prev := -1; lnum := 0;
  WHILE LoutIO.ReadLine(fp, line) DO
    INC(lnum);
    i := 0; SkipSpace(line.s^, i);
    IF (line.s[i] # "#") & (line.s[i] # 0X) THEN
      count := ScanCodes(line.s^, i, dc, oc, cn);
      IF count < 2 THEN
        LineError(4, "character code(s) missing in mapping file (line %d)",
          pos, lnum)
      END;
      IF dc # oc THEN
        LineError(5,
          "decimal and octal codes disagree in mapping file (line %d)",
          pos, lnum)
      END;
      IF (dc < 1) & ~LS.Equal(cn.s^, noChar) THEN
        CodeError(6,
          "code %d too small (min is 1) in mapping file (line %d)",
          pos, dc, lnum)
      END;
      IF dc < prev THEN
        CodeError(7, "code %d out of order in mapping file (line %d)",
          pos, dc, lnum)
      END;
      IF dc = prev THEN
        CodeError(8, "code %d repeated in mapping file (line %d)",
          pos, dc, lnum)
      END;
      IF dc >= maxChars THEN
        LoutDiag.Begin(38, 9,
          "code %d too large (max is %d) in mapping file (line %d)",
          LoutDiag.fatal, pos);
        LoutDiag.I(dc); LoutDiag.I(maxChars - 1); LoutDiag.I(lnum);
        LoutDiag.End
      END;
      prev := dc;
      IF (count >= 3) & ~LS.Equal(cn.s^, noChar) THEN
        (* a name may be repeated *)
        ch := NameRetrieve(cn.s^, map);
        IF ch # 0X THEN map.vector[dc] := map.vector[ORD(ch)]
        ELSE NameInsert(cn.s^, SHORT(dc), map)
        END
      END
    END
  END
END ReadNames;

(* The second pass: the maps, each a name and a value ending in ";" *)
PROCEDURE ReadMaps(fp: LoutIO.File; map: Mapping; pos: LoutDiag.Pos);
  VAR line, cn, mapname, mapval: LS.Buffer; i, dc, oc: LONGINT;
    lnum, m: INTEGER; ch: CHAR; more: BOOLEAN; fname: LS.String;
BEGIN
  lnum := 0;
  WHILE LoutIO.ReadLine(fp, line) DO
    INC(lnum);
    i := 0; SkipSpace(line.s^, i);
    IF (line.s[i] # "#") & (line.s[i] # 0X) THEN
      more := ScanCodes(line.s^, i, dc, oc, cn) = 3;
      WHILE more & ScanWord(line.s^, i, mapname) DO
        SkipSpace(line.s^, i);
        LS.Clear(mapval);
        WHILE (line.s[i] # 0X) & (line.s[i] # ";") DO
          LS.Char(mapval, line.s[i]); INC(i)
        END;
        IF mapval.len = 0 THEN more := FALSE
        ELSE
          IF line.s[i] = ";" THEN INC(i) ELSE more := FALSE END;
          IF LS.Equal(mapname.s^, "UC") THEN m := upper
          ELSIF LS.Equal(mapname.s^, "LC") THEN m := lower
          ELSIF LS.Equal(mapname.s^, "UA") THEN m := unaccented
          ELSIF LS.Equal(mapname.s^, "AC") THEN m := accent
          ELSE
            fname := F.FileName(map.fnum);
            LoutDiag.Begin(38, 10,
              "unknown mapping name %s in mapping file %s (line %d)",
              LoutDiag.fatal, pos);
            LoutDiag.S(mapname.s^); LoutDiag.S(fname^); LoutDiag.I(lnum);
            LoutDiag.End
          END;
          ch := NameRetrieve(mapval.s^, map);
          IF ch = 0X THEN
            fname := F.FileName(map.fnum);
            LoutDiag.Begin(38, 11,
              "unknown character %s in mapping file %s (line %d)",
              LoutDiag.fatal, pos);
            LoutDiag.S(mapval.s^); LoutDiag.S(fname^); LoutDiag.I(lnum);
            LoutDiag.End
          END;
          map.map[m, dc] := ch
        END
      END
    END
  END
END ReadMaps;

(* map put in the next slot of table, which grows: its number *)
PROCEDURE Slot(map: Mapping): INTEGER;
  VAR t: Table; i: LONGINT;
BEGIN
  IF top = LEN(table^) THEN
    NEW(t, 2 * LEN(table^));
    FOR i := 0 TO LEN(table^) - 1 DO t[i] := table[i] END;
    FOR i := LEN(table^) TO LEN(t^) - 1 DO t[i] := NIL END;
    table := t
  END;
  table[top] := map; INC(top);
  RETURN top - 1
END Slot;

(* MapLoad(file_name, recoded): the mapping read from file name, given
   at pos; recoded if the font using it needs recoding, so that the
   mapping may have to be printed. A file may be loaded more than once,
   giving the same mapping. Name "-" is no mapping, 0. *)
PROCEDURE Load*(name: ARRAY OF CHAR; pos: LoutDiag.Pos;
                recoded: BOOLEAN): INTEGER;
  VAR res, i, m: INTEGER; map: Mapping; fp: LoutIO.File; b: LS.Buffer;
    fpos: LoutDiag.Pos; fname: LS.String;
BEGIN
  IF LS.Equal(name, "-") THEN RETURN 0 END;
  FOR res := 1 TO top - 1 DO
    IF LS.Equal(table[res].fileName^, name) THEN
      table[res].seenRecoded := table[res].seenRecoded OR recoded;
      RETURN res
    END
  END;
  IF nRead = maxMap - 1 THEN
    LoutDiag.Error(38, 1, "too many character mappings", LoutDiag.fatal, pos)
  END;
  NEW(map); res := Slot(map); INC(nRead);
  map.fileName := LS.New(name); map.uni := NIL; map.nUni := 0;
  map.page := FALSE; map.next := maxChars;
  map.fnum := F.DefineFile(name, "", pos, F.mappingFile, F.mappingPath);
  fp := F.OpenFile(map.fnum, FALSE, FALSE);
  IF fp = NIL THEN
    F.PosOfFile(map.fnum, fpos); fname := F.FileName(map.fnum);
    LoutDiag.Begin(38, 3, "cannot open character mapping file %s",
      LoutDiag.fatal, fpos);
    LoutDiag.S(fname^); LoutDiag.End
  END;
  map.seenRecoded := recoded;
  map.lastPagePrinted := 0;
  (* named after the next slot, as the C does, counting only the
     mappings read *)
  LS.Clear(b); LS.Append(b, "vec"); LS.Int(b, nRead + 1);
  map.name := LS.Result(b);
  FOR m := 0 TO maps - 1 DO
    FOR i := 0 TO maxChars - 1 DO map.map[m, i] := 0X END
  END;
  FOR i := 0 TO maxChars - 1 DO
    map.map[unaccented, i] := CHR(i);
    map.vector[i] := notdef
  END;
  FOR i := 0 TO maxChash - 1 DO map.hash[i] := 0X END;
  ReadNames(fp, map, pos);
  IF ~LoutIO.Seek(fp, 0, LoutIO.fromStart) THEN HALT(broken) END;
  ReadMaps(fp, map, pos);
  IF LoutIO.Close(fp) THEN END;
  RETURN res
END Load;

PROCEDURE Get(m: INTEGER): Mapping;
BEGIN
  IF (m < 1) OR (m >= top) THEN HALT(broken) END;
  RETURN table[m]
END Get;

(* MapCharEncoding(str, m): the code of the character named s in
   mapping m, 0X if none *)
PROCEDURE CharEncoding*(s: ARRAY OF CHAR; m: INTEGER): CHAR;
  VAR map: Mapping;
BEGIN
  IF m = 0 THEN RETURN 0X END;  (* no mapping: no characters *)
  map := Get(m); RETURN NameRetrieve(s, map)
END CharEncoding;

(* MapEncodingName(m): the PostScript name of mapping m's encoding *)
PROCEDURE EncodingName*(m: INTEGER): LS.String;
  VAR map: Mapping;
BEGIN map := Get(m); RETURN map.name
END EncodingName;

(* The name of the character with code ch in mapping m (the C's
   vector[ch]), ".notdef" if none *)
PROCEDURE CharName*(m: INTEGER; ch: CHAR): LS.String;
  VAR map: Mapping;
BEGIN map := Get(m); RETURN map.vector[ORD(ch)]
END CharName;

(* Map which (upper, lower, unaccented or accent) of mapping m at ch:
   0X if none, but for unaccented, which is ch itself if none *)
PROCEDURE Map*(m, which: INTEGER; ch: CHAR): CHAR;
  VAR map: Mapping;
BEGIN
  IF m = 0 THEN  (* no mapping: as a mapping with no maps *)
    IF which = unaccented THEN RETURN ch ELSE RETURN 0X END
  END;
  map := Get(m); RETURN map.map[which, ORD(ch)]
END Map;

(* MapIsLowerCase(ch, m): whether ch has an upper case in mapping m *)
PROCEDURE IsLowerCase*(ch: CHAR; m: INTEGER): BOOLEAN;
BEGIN RETURN Map(m, upper, ch) # 0X
END IsLowerCase;

(* MapEnsurePrinted(m, curr_page): mapping m printed by print on page
   page, unless it has been on that page already, or on page 1, which
   is the document's setup *)
PROCEDURE EnsurePrinted*(m, page: INTEGER; print: PrintProc);
  VAR map: Mapping;
BEGIN
  map := Get(m);
  ASSERT(map.seenRecoded, broken);
  IF (map.lastPagePrinted < page)
      & ((map.lastPagePrinted # 1) OR map.page) THEN
    map.lastPagePrinted := page; print(m)
  END
END EnsurePrinted;

(* MapPrintEncodings: each mapping that may need it printed by print,
   as on page 1 *)
PROCEDURE PrintEncodings*(print: PrintProc);
  VAR m: INTEGER;
BEGIN
  FOR m := 1 TO top - 1 DO
    IF table[m].seenRecoded & ~table[m].page THEN
      print(m); table[m].lastPagePrinted := 1
    END
  END
END PrintEncodings;

(* MapPrintPSResources(fp): a DSC resource line for each of those *)
PROCEDURE PrintPSResources*(fp: LoutIO.File);
  VAR m: INTEGER;
BEGIN
  FOR m := 1 TO top - 1 DO
    IF table[m].seenRecoded THEN
      LoutIO.String(fp, "%%+ encoding "); LoutIO.String(fp, table[m].name^);
      LoutIO.Ln(fp)
    END
  END
END PrintPSResources;

(* Translation between Unicode and a mapping's codes (Phase 14.4,
   decisions 30 and 33), through each code's character name *)

(* code c, whose Unicode is map.uni[c], put in byUni if it is 128 or
   over: after the codes of the same Unicode, so that the lowest code
   is found first while codes are put in in order *)
PROCEDURE PutUni(map: Mapping; c: INTEGER);
  VAR i: INTEGER; t: CHAR;
BEGIN
  IF map.uni[c] >= 128 THEN
    i := map.nUni;
    WHILE (i > 0) & (map.uni[ORD(map.byUni[i - 1])] > map.uni[c]) DO
      map.byUni[i] := map.byUni[i - 1]; DEC(i)
    END;
    t := CHR(c); map.byUni[i] := t; INC(map.nUni)
  END
END PutUni;

PROCEDURE MakeUni(map: Mapping);
  VAR c: INTEGER;
BEGIN
  NEW(map.uni); map.nUni := 0;
  FOR c := 0 TO maxChars - 1 DO
    IF (c = 0) OR LS.Equal(map.vector[c]^, notdef^) THEN map.uni[c] := -1
    ELSE map.uni[c] := OT.NameUnicode(map.vector[c]^)
    END;
    PutUni(map, c)
  END
END MakeUni;

(* The Unicode of code ch in mapping m, -1 if none. A code below 128
   is its own (decision 33), whatever its name. *)
PROCEDURE Unicode*(m: INTEGER; ch: CHAR): LONGINT;
  VAR map: Mapping;
BEGIN
  IF ch < 80X THEN RETURN ORD(ch) END;
  map := Get(m);
  IF map.uni = NIL THEN MakeUni(map) END;
  RETURN map.uni[ORD(ch)]
END Unicode;

(* The character code ch of mapping m stands for, as Unicode: as
   Unicode gives it, but a glyph rune's is its name's, if it has one,
   else -1. For what leaves a run (plain text, messages, database
   files), where a glyph rune can't go. *)
PROCEDURE Shown*(m: INTEGER; ch: CHAR): LONGINT;
  VAR u: LONGINT;
BEGIN
  u := Unicode(m, ch);
  IF u >= glyphRunes THEN
    u := OT.NameUnicode(glyphNames[u - glyphRunes]^);
    IF u <= 0 THEN u := -1 END
  END;
  RETURN u
END Shown;

(* The glyph rune of the glyph named name (decision 42), the same each
   time it is asked for *)
PROCEDURE GlyphRune*(name: ARRAY OF CHAR): LONGINT;
  VAR i: INTEGER; t: Names;
BEGIN
  i := 0;
  WHILE (i < nGlyphs) & ~LS.Equal(glyphNames[i]^, name) DO INC(i) END;
  IF i = nGlyphs THEN
    IF nGlyphs = LEN(glyphNames^) THEN
      NEW(t, 2 * nGlyphs);
      FOR i := 0 TO nGlyphs - 1 DO t[i] := glyphNames[i] END;
      glyphNames := t; i := nGlyphs
    END;
    glyphNames[i] := LS.New(name); INC(nGlyphs)
  END;
  RETURN glyphRunes + i
END GlyphRune;

(* The name of glyph rune r *)
PROCEDURE GlyphName*(r: LONGINT): LS.String;
BEGIN
  ASSERT((r >= glyphRunes) & (r - glyphRunes < nGlyphs), broken);
  RETURN glyphNames[r - glyphRunes]
END GlyphName;

(* The code of Unicode r in mapping m, 0X if none. A character below
   128 is its own code (decision 33), whatever the mapping names
   there: a document read with -8 is set as without it while it is
   ASCII. Otherwise the lowest code whose name is r's. *)
PROCEDURE Code*(m: INTEGER; r: LONGINT): CHAR;
  VAR map: Mapping; lo, hi, mid: INTEGER;
BEGIN
  IF (r > 0) & (r < 128) THEN RETURN CHR(r) END;
  IF r <= 0 THEN RETURN 0X END;
  map := Get(m);
  IF map.uni = NIL THEN MakeUni(map) END;
  lo := 0; hi := map.nUni;
  WHILE lo < hi DO
    mid := (lo + hi) DIV 2;
    IF map.uni[ORD(map.byUni[mid])] < r THEN lo := mid + 1 ELSE hi := mid END
  END;
  IF (lo < map.nUni) & (map.uni[ORD(map.byUni[lo])] = r) THEN
    RETURN map.byUni[lo]
  END;
  RETURN 0X
END Code;

(* Page mappings (Phase 14.5, decision 35) *)

(* A new page mapping of base, a mapping read: its codes below 128,
   their names and their maps where these are below 128, are base's;
   the others are free *)
PROCEDURE NewPage*(base: INTEGER): INTEGER;
  VAR b, map: Mapping; c, k, res: INTEGER; ch: CHAR; buf: LS.Buffer;
BEGIN
  b := Get(base);
  NEW(map); res := Slot(map); INC(nPages);
  map.fileName := LS.New(""); map.fnum := b.fnum;
  map.seenRecoded := TRUE; map.lastPagePrinted := 0;
  map.page := TRUE; map.next := 128;
  LS.Clear(buf); LS.Append(buf, "pvec"); LS.Int(buf, nPages);
  map.name := LS.Result(buf);
  FOR k := 0 TO maps - 1 DO
    FOR c := 0 TO maxChars - 1 DO map.map[k, c] := 0X END
  END;
  FOR c := 0 TO maxChars - 1 DO
    map.map[unaccented, c] := CHR(c); map.vector[c] := notdef
  END;
  FOR c := 0 TO maxChash - 1 DO map.hash[c] := 0X END;
  FOR c := 1 TO 127 DO
    IF ~LS.Equal(b.vector[c]^, notdef^) THEN
      IF NameRetrieve(b.vector[c]^, map) = 0X THEN
        NameInsert(b.vector[c]^, c, map)
      ELSE map.vector[c] := b.vector[c]
      END
    END;
    FOR k := 0 TO maps - 1 DO
      ch := b.map[k, c];
      IF ch < 80X THEN map.map[k, c] := ch END
    END
  END;
  NEW(map.uni); map.nUni := 0;
  FOR c := 0 TO 127 DO
    IF (c = 0) OR LS.Equal(map.vector[c]^, notdef^) THEN map.uni[c] := -1
    ELSE map.uni[c] := OT.NameUnicode(map.vector[c]^)
    END;
    PutUni(map, c)
  END;
  FOR c := 128 TO maxChars - 1 DO map.uni[c] := -1 END;
  RETURN res
END NewPage;

(* Whether mapping m is a page mapping *)
PROCEDURE IsPage*(m: INTEGER): BOOLEAN;
BEGIN RETURN (m > 0) & (m < top) & table[m].page
END IsPage;

(* How many codes page mapping m has free *)
PROCEDURE Room*(m: INTEGER): INTEGER;
  VAR map: Mapping;
BEGIN
  map := Get(m); ASSERT(map.page, broken);
  RETURN maxChars - map.next
END Room;

(* The next free code of page mapping m given to the character named
   name, whose Unicode is u: the code, 0X if none is free. A name
   given before keeps its first code, as a repeated name in an LCM
   file does. *)
PROCEDURE AddChar*(m: INTEGER; name: ARRAY OF CHAR; u: LONGINT): CHAR;
  VAR map: Mapping; c: INTEGER;
BEGIN
  map := Get(m); ASSERT(map.page, broken);
  IF map.next = maxChars THEN RETURN 0X END;
  c := map.next; INC(map.next);
  IF NameRetrieve(name, map) = 0X THEN NameInsert(name, c, map)
  ELSE map.vector[c] := LS.New(name)
  END;
  map.uni[c] := u; PutUni(map, c);
  RETURN CHR(c)
END AddChar;

(* Map which of page mapping m at ch made to: SetMap(m, upper, c, C) *)
PROCEDURE SetMap*(m, which: INTEGER; ch, to: CHAR);
  VAR map: Mapping;
BEGIN
  map := Get(m); ASSERT(map.page, broken);
  map.map[which, ORD(ch)] := to
END SetMap;

(* MapInit *)
PROCEDURE Init*;
  VAR i: INTEGER;
BEGIN
  top := 1; nRead := 0; nPages := 0; notdef := LS.New(".notdef");
  NEW(glyphNames, 8); nGlyphs := 0;
  NEW(table, maxMap);
  FOR i := 0 TO maxMap - 1 DO table[i] := NIL END
END Init;

END LoutMaps.
