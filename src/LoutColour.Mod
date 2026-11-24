MODULE LoutColour;
(* LoutColour: the colours of @SetColour and @SetUnderlineColour and
   the textures of @SetTexture. Each distinct left parameter is kept
   once, as a word, and a style holds its number, which the back end
   turns back into the word with ColourCommand or TextureCommand.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z42.c
   (ColourInit, ColChange, ColourChange, ColourUnderlineChange,
   ColourCommand) and z52.c (TextureInit, TextureChange,
   TextureCommand), whose two tables are one type here. The C's hash
   chains of ACAT objects are only a way to find a name; numbers are
   given in the order the names are first seen, as the C gives them,
   so the output is the same. ctab_debug and ptab_debug are for the
   C's debugging output only, and are left out.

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

IMPORT LoutDiag, LS := LoutStrings, K := LoutKeywords, N := LoutNodes,
  L := LoutList;

CONST
  broken = 105;  (* halt: as LoutList's *)
  maxNumber = 65535;  (* MAX_COLOUR, MAX_TEXTURE: numbers fit 16 bits *)
  initSize = 100;  (* INIT_COLOUR_NUM, INIT_TEXTURE_NUM *)
  buckets = 211;
  noChange = "nochange";  (* STR_COLOUR_NOCHANGE, STR_TEXTURE_NOCHANGE *)

TYPE
  Node = N.Node;
  Words = POINTER TO ARRAY OF N.Word;
  Entry = POINTER TO EntryDesc;
  EntryDesc = RECORD
    word: N.Word;
    num: INTEGER;
    next: Entry
  END;
  Table = RECORD
    count: INTEGER;
    byNumber: Words;  (* byNumber[1..count]; 0 is unused *)
    byName: ARRAY buckets OF Entry
  END;

VAR
  colours, textures: Table;
  useTexture: BOOLEAN;  (* -t was not given *)

PROCEDURE Hash(s: ARRAY OF CHAR): INTEGER;
  VAR i, h: INTEGER;
BEGIN
  h := 0; i := 0;
  WHILE s[i] # 0X DO h := (h * 31 + ORD(s[i])) MOD buckets; INC(i) END;
  RETURN h
END Hash;

PROCEDURE Clear(VAR t: Table);
  VAR i: INTEGER;
BEGIN
  t.count := 0; NEW(t.byNumber, initSize);
  FOR i := 0 TO buckets - 1 DO t.byName[i] := NIL END
END Clear;

PROCEDURE Retrieve(VAR t: Table; s: ARRAY OF CHAR): INTEGER;
  VAR e: Entry; num: INTEGER;
BEGIN
  e := t.byName[Hash(s)];
  WHILE (e # NIL) & ~LS.Equal(e.word.text^, s) DO e := e.next END;
  IF e = NIL THEN num := 0 ELSE num := e.num END;
  RETURN num
END Retrieve;

(* Insert w, which is not yet in t, and give its number; what is
   "too many" is set by what, the C's two messages 42.2 *)
PROCEDURE Insert(VAR t: Table; w: N.Word; what: ARRAY OF CHAR): INTEGER;
  VAR e: Entry; h, i: INTEGER; bigger: Words; p: LoutDiag.Pos;
BEGIN
  IF t.count = maxNumber THEN
    N.GetPos(w, p);
    LoutDiag.Begin(42, 2, "too many %s (maximum is %d)", LoutDiag.fatal, p);
    LoutDiag.S(what); LoutDiag.I(maxNumber); LoutDiag.End
  END;
  INC(t.count);
  IF t.count = LEN(t.byNumber^) THEN
    NEW(bigger, 2 * LEN(t.byNumber^));
    FOR i := 1 TO t.count - 1 DO bigger[i] := t.byNumber[i] END;
    t.byNumber := bigger
  END;
  t.byNumber[t.count] := w;
  h := Hash(w.text^);
  NEW(e); e.word := w; e.num := t.count; e.next := t.byName[h];
  t.byName[h] := e;
  RETURN t.count
END Insert;

(* The number of the word x names in t, inserting a copy of x if it is
   new; FALSE, with a warning naming keyword, if x is not a word;
   TRUE leaving num alone if x is empty or nochange (ColChange) *)
PROCEDURE Change(VAR t: Table; x: Node; keyword, what: ARRAY OF CHAR;
                 colour: BOOLEAN; VAR num: INTEGER): BOOLEAN;
  VAR w, copy: N.Word; p: LoutDiag.Pos; n: INTEGER; ok: BOOLEAN;
BEGIN
  ok := TRUE;
  IF ~N.IsWord(x.kind) THEN
    N.GetPos(x, p);
    LoutDiag.Begin(42, 3, "%s ignored (illegal left parameter)",
      LoutDiag.warn, p);
    LoutDiag.S(keyword); LoutDiag.End;
    ok := FALSE
  ELSE
    w := x(N.Word);
    IF ~colour & ~useTexture THEN (* do nothing *)
    ELSIF LS.Equal(w.text^, noChange) OR (w.text[0] = 0X) THEN (* nor *)
    ELSE
      n := Retrieve(t, w.text^);
      IF n = 0 THEN
        N.GetPos(w, p); copy := L.MakeWord(w.kind, w.text^, p);
        n := Insert(t, copy, what);
        IF colour THEN copy.wordColour := n ELSE copy.wordTexture := n END
      END;
      num := n
    END
  END;
  RETURN ok
END Change;

(* ColourChange: the colour x names becomes style's colour and
   underline colour *)
PROCEDURE ColourChange*(VAR style: N.Style; x: Node);
BEGIN
  IF Change(colours, x, K.colour, "colours", TRUE, style.colour) THEN
    style.underlineColour := style.colour
  END
END ColourChange;

(* ColourUnderlineChange: the colour x names becomes style's underline
   colour *)
PROCEDURE ColourUnderlineChange*(VAR style: N.Style; x: Node);
BEGIN
  IF Change(colours, x, K.underlineColour, "colours", TRUE,
      style.underlineColour) THEN
  END
END ColourUnderlineChange;

(* TextureChange: the texture x names becomes style's texture, unless
   textures are not used *)
PROCEDURE TextureChange*(VAR style: N.Style; x: Node);
BEGIN
  IF Change(textures, x, K.texture, "textures", FALSE, style.texture) THEN
  END
END TextureChange;

(* ColourCommand: the PostScript for colour number num *)
PROCEDURE ColourCommand*(num: INTEGER): N.Word;
BEGIN
  IF (num <= 0) OR (num > colours.count) THEN HALT(broken) END;
  RETURN colours.byNumber[num]
END ColourCommand;

(* TextureCommand: the PostScript for texture number num *)
PROCEDURE TextureCommand*(num: INTEGER): N.Word;
BEGIN
  IF (num <= 0) OR (num > textures.count) THEN HALT(broken) END;
  RETURN textures.byNumber[num]
END TextureCommand;

(* Init: empty tables for a run, with texture 1 the solid texture
   (ColourInit, TextureInit); textures are not used if use is FALSE
   (the C's UseTexture, which -t clears) *)
PROCEDURE Init*(use: BOOLEAN);
  VAR w: N.Word; n: INTEGER;
BEGIN
  useTexture := use;
  Clear(colours); Clear(textures);
  w := L.MakeWord(N.word, "LoutTextureSolid", LoutDiag.none);
  n := Insert(textures, w, "textures"); w.wordTexture := n
END Init;

BEGIN
  useTexture := TRUE;
  Clear(colours); Clear(textures)
END LoutColour.
