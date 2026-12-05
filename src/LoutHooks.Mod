MODULE LoutHooks;
(* LoutHooks: the calls that go up the layers (PLAN.md, Design), as
   procedure variables set by the module that gives each at start-up.

   The lexical analyser parses the file name of an @Include, which
   needs the parser, a layer above it; the definitions reader (z05)
   parses too. The parser calls the galley flusher (z18's transfers),
   the cross references (z10), the databases (z33), the filters (z40),
   the languages (z43) and the back end, all above it.

   In a program without the module that installs a hook, such as a
   unit test, the defaults here stand in: those that a run that only
   reads its input can do without do nothing (the transfers,
   LanguageDefine and IncGRepeated) or find nothing (the databases);
   the others halt with code 106. (Until Phase 12 they stood in for
   the phases not yet ported.)

   Part of polout, a translation to Oberon-2 of Basser Lout 3.41:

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

IMPORT LoutDiag, LoutIO, LoutLibc, LS := LoutStrings, N := LoutNodes;

CONST
  notInstalled = 106;  (* halt: a hook its module did not install *)

TYPE
  Node = N.Node;

  (* z06's Parse(token, encl, defs_allowed, transfer_allowed) *)
  ParseProc* = PROCEDURE (VAR token: Node; encl: Node;
    defsAllowed, transferAllowed: BOOLEAN): Node;

VAR
  parse*: ParseProc;  (* set by LoutParser *)

  (* z18 *)
  TransferInit*, TransferComponent*, TransferEnd*: PROCEDURE (x: Node);
  TransferBegin*: PROCEDURE (x: Node): Node;

  (* z33: DbCreate(x), DbLoad(stem, fpath, create, symbs, in_memory) *)
  DbCreate*: PROCEDURE (x: Node): Node;
  DbLoad*: PROCEDURE (stem: Node; fpath: INTEGER; create: BOOLEAN;
    symbs: Node; inMemory: BOOLEAN): Node;

  (* z33: DbRetrieve(db, gall, sym, tag, seq, dfnum, dfpos, dlnum,
     cont), whether db holds sym&tag (gall: a galley's entry), and if
     so its sequence string, its file, position and line number, and
     where to continue *)
  DbRetrieve*: PROCEDURE (db: Node; gall: BOOLEAN; sym: Node;
    tag: ARRAY OF CHAR; VAR seq: LS.String; VAR dfnum: INTEGER;
    VAR dfpos: LONGINT; VAR dlnum: INTEGER; VAR cont: LONGINT): BOOLEAN;

  (* z10: CrossExpand(x, env, style, crs, res_env) *)
  CrossExpand*: PROCEDURE (x, env: Node; VAR style: N.Style;
    VAR crs, resEnv: Node): Node;

  (* z10: CrossAddTag(x), CrossMake(sym, val, ctype) *)
  CrossAddTag*: PROCEDURE (x: Node);
  CrossMake*: PROCEDURE (sym, val: Node; ctype: INTEGER): Node;

  (* z40: FilterCreate(use_begin, act, xfpos) *)
  FilterCreate*: PROCEDURE (useBegin: BOOLEAN; act: Node;
    pos: LoutDiag.Pos): Node;

  (* z40: FilterWrite(x, fp, linecount), filtered object x written to
     database file fp, adding the lines written to linecount *)
  FilterWrite*: PROCEDURE (x: Node; fp: LoutIO.File; VAR linecount: INTEGER);

  (* z43: LanguageDefine(names, inside) *)
  LanguageDefine*: PROCEDURE (names, inside: Node);

  (* z37: FontSize(fnum, x), the size of font fnum, x the object
     whose position a message about it gives *)
  FontSize*: PROCEDURE (fnum: INTEGER; x: Node): INTEGER;

  (* z37: FontChange(style, x), @Font's change to style;
     FontMapping(fnum, pos), the character mapping of font fnum;
     FontFamilyAndFace, FontFamily and FontFace(fnum), its names *)
  FontChange*: PROCEDURE (VAR style: N.Style; x: Node);
  FontMapping*: PROCEDURE (fnum: INTEGER; pos: LoutDiag.Pos): INTEGER;
  FontFamilyAndFace*, FontFamily*, FontFace*:
    PROCEDURE (fnum: INTEGER): LS.String;

  (* z38: MapCharEncoding(s, map), the code of the character named s in
     mapping map, 0X if none; MapSmallCaps(x, style), word x in small
     capitals; MapPages(x, style), word x split into pieces that each
     fit a page, under -8 (polout's own, PLAN.md 14.5), or x *)
  MapCharEncoding*: PROCEDURE (s: ARRAY OF CHAR; map: INTEGER): CHAR;

  (* polout's own (decision 42): FontGlyphChar(fnum, s, pos, map), under
     -8, the code of the glyph named s of font fnum, whose mapping has
     no code for it, in a page of its face, whose mapping map is set
     to; 0X, map unchanged, if the font has no such glyph *)
  FontGlyphChar*: PROCEDURE (fnum: INTEGER; s: ARRAY OF CHAR;
    pos: LoutDiag.Pos; VAR map: INTEGER): CHAR;
  MapSmallCaps*, MapPages*: PROCEDURE (x: Node; VAR style: N.Style): Node;

  (* z43: LanguageChange(style, x), @Language's change to style;
     LanguageString(lnum), language lnum's name;
     LanguageWordEndsSentence(wd, lc_prec), whether word wd ends a
     sentence; LanguageSentenceEnds[ch], the C's array, whether ch may
     end one *)
  LanguageChange*: PROCEDURE (VAR style: N.Style; x: Node);
  LanguageString*: PROCEDURE (lnum: INTEGER): LS.String;
  LanguageWordEndsSentence*: PROCEDURE (wd: Node; lcPrec: BOOLEAN): BOOLEAN;
  LanguageSentenceEnds*: PROCEDURE (ch: CHAR): BOOLEAN;

  (* z40: FilterSetFileNames(x), FilterExecute(x, command, env) *)
  FilterSetFileNames*: PROCEDURE (x: Node);
  FilterExecute*: PROCEDURE (x: Node; command: ARRAY OF CHAR; env: Node): Node;

  (* z22: SetTarget(hd), ClearHeaders(hd); z44: BuildEnclose(hd) *)
  SetTarget*, ClearHeaders*: PROCEDURE (hd: Node);
  BuildEnclose*: PROCEDURE (hd: Node): Node;

  (* z46's optimal galleys, for the galley modules: FindOptimize(x, env),
     SetOptimize(hd, style), GazumpOptimize(hd, dest),
     CalculateOptimize(hd); reached only with cross references *)
  FindOptimize*: PROCEDURE (x, env: Node): BOOLEAN;
  SetOptimize*: PROCEDURE (hd: Node; VAR style: N.Style);
  GazumpOptimize*: PROCEDURE (hd, dest: Node);
  CalculateOptimize*: PROCEDURE (hd: Node);

  (* z10's CrossSequence(x) and GallTargEval(sym, pos), reached only
     with cross references *)
  CrossSequence*: PROCEDURE (x: Node);
  GallTargEval*: PROCEDURE (sym: Node; pos: LoutDiag.Pos): Node;

  (* z40's FilterScavenge(all): remove the filter files no longer
     needed; until @Filter is ported there are none *)
  FilterScavenge*: PROCEDURE (all: BOOLEAN);

  (* the back end's PrintLength(buff, length, length_dim), appending to
     b; PostScript's, which PDF's is too, until the back ends set it *)
  PrintLength*: PROCEDURE (VAR b: LS.Buffer; length, dim: INTEGER);

  (* BackEnd->fractional_spacing_avail: whether the back end can place
     things at fractions of its units (PostScript and PDF can, plain
     text cannot) *)
  fractionalSpacing*: BOOLEAN;

  (* BackEnd->scale_avail: whether the back end can scale objects
     (PostScript and PDF can, plain text cannot), which lets z13 shrink
     what is too wide where otherwise it deletes it *)
  scaleAvail*: BOOLEAN;

  (* z49: PS_IncGRepeated(x) *)
  IncGRepeated*: PROCEDURE (x: Node);

  (* z12's use of z03's OpenIncGraphicFile and z49's
     PS_FindBoundingBox: for @IncludeGraphic or @SysIncludeGraphic x,
     whether the bounding box of the file named by word y was found;
     it is set in y's sizes, back colm and rowm the lower left corner,
     fwd colm and rowm the upper right, in points, and is 0 if not
     found *)
  IncGraphicBBox*: PROCEDURE (x, y: Node): BOOLEAN;

  (* z01's OldCrossDb and NewCrossDb: the cross reference databases of
     the last run and of this one, set by the parser at the end of the
     definitions and used by z10 *)
  oldCrossDb*, newCrossDb*: Node;

PROCEDURE Nothing(x: Node);
END Nothing;

PROCEDURE Same(x: Node): Node;
BEGIN RETURN x
END Same;

PROCEDURE NoDb(x: Node): Node;
BEGIN RETURN NIL
END NoDb;

PROCEDURE NoDbLoad(stem: Node; fpath: INTEGER; create: BOOLEAN;
                   symbs: Node; inMemory: BOOLEAN): Node;
BEGIN RETURN NIL
END NoDbLoad;

PROCEDURE NoDbRetrieve(db: Node; gall: BOOLEAN; sym: Node;
    tag: ARRAY OF CHAR; VAR seq: LS.String; VAR dfnum: INTEGER;
    VAR dfpos: LONGINT; VAR dlnum: INTEGER; VAR cont: LONGINT): BOOLEAN;
BEGIN RETURN FALSE
END NoDbRetrieve;

PROCEDURE NoCrossExpand(x, env: Node; VAR style: N.Style;
                        VAR crs, resEnv: Node): Node;
BEGIN HALT(notInstalled)
END NoCrossExpand;

PROCEDURE NoCrossAddTag(x: Node);
BEGIN HALT(notInstalled)
END NoCrossAddTag;

PROCEDURE NoCrossMake(sym, val: Node; ctype: INTEGER): Node;
BEGIN HALT(notInstalled)
END NoCrossMake;

PROCEDURE NoFilterCreate(useBegin: BOOLEAN; act: Node;
                         pos: LoutDiag.Pos): Node;
BEGIN HALT(notInstalled)
END NoFilterCreate;

PROCEDURE NoFilterWrite(x: Node; fp: LoutIO.File; VAR linecount: INTEGER);
BEGIN HALT(notInstalled)
END NoFilterWrite;

PROCEDURE NoFontSize(fnum: INTEGER; x: Node): INTEGER;
BEGIN HALT(notInstalled)
END NoFontSize;

(* PS_PrintLength and PDF_PrintLength: centimetres, from float *)
PROCEDURE Centimetres(VAR b: LS.Buffer; length, dim: INTEGER);
  VAR r: REAL;
BEGIN r := length; r := r / N.cm; LS.Fixed(b, LoutLibc.Float(r), 3); LS.Char(b, "c")
END Centimetres;

PROCEDURE NoLanguageDefine(names, inside: Node);
END NoLanguageDefine;

PROCEDURE NoStyleChange(VAR style: N.Style; x: Node);
BEGIN HALT(notInstalled)
END NoStyleChange;

PROCEDURE NoFontMapping(fnum: INTEGER; pos: LoutDiag.Pos): INTEGER;
BEGIN HALT(notInstalled)
END NoFontMapping;

PROCEDURE NoName(n: INTEGER): LS.String;
BEGIN HALT(notInstalled)
END NoName;

PROCEDURE NoMapCharEncoding(s: ARRAY OF CHAR; map: INTEGER): CHAR;
BEGIN HALT(notInstalled)
END NoMapCharEncoding;

PROCEDURE NoFontGlyphChar(fnum: INTEGER; s: ARRAY OF CHAR;
  pos: LoutDiag.Pos; VAR map: INTEGER): CHAR;
BEGIN HALT(notInstalled)
END NoFontGlyphChar;

PROCEDURE NoMapSmallCaps(x: Node; VAR style: N.Style): Node;
BEGIN HALT(notInstalled)
END NoMapSmallCaps;

PROCEDURE NoMapPages(x: Node; VAR style: N.Style): Node;
BEGIN HALT(notInstalled)
END NoMapPages;

PROCEDURE NoWordEndsSentence(wd: Node; lcPrec: BOOLEAN): BOOLEAN;
BEGIN HALT(notInstalled)
END NoWordEndsSentence;

(* with no languages, no character ends a sentence *)
PROCEDURE NoSentenceEnds(ch: CHAR): BOOLEAN;
BEGIN RETURN FALSE
END NoSentenceEnds;

PROCEDURE NoNode(x: Node);
BEGIN HALT(notInstalled)
END NoNode;

PROCEDURE NoFilterExecute(x: Node; command: ARRAY OF CHAR; env: Node): Node;
BEGIN HALT(notInstalled)
END NoFilterExecute;

PROCEDURE NoIncGraphicBBox(x, y: Node): BOOLEAN;
BEGIN HALT(notInstalled)
END NoIncGraphicBBox;

PROCEDURE NoBuildEnclose(hd: Node): Node;
BEGIN HALT(notInstalled)
END NoBuildEnclose;

PROCEDURE NoFindOptimize(x, env: Node): BOOLEAN;
BEGIN HALT(notInstalled)
END NoFindOptimize;

PROCEDURE NoSetOptimize(hd: Node; VAR style: N.Style);
BEGIN HALT(notInstalled)
END NoSetOptimize;

PROCEDURE NoGazumpOptimize(hd, dest: Node);
BEGIN HALT(notInstalled)
END NoGazumpOptimize;

PROCEDURE NoGallTargEval(sym: Node; pos: LoutDiag.Pos): Node;
BEGIN HALT(notInstalled)
END NoGallTargEval;

PROCEDURE NoScavenge(all: BOOLEAN);
END NoScavenge;

BEGIN
  TransferInit := Nothing; TransferComponent := Nothing;
  TransferEnd := Nothing;
  (* TransferBegin's result is a CLOSURE when it fails, and the parser
     then undoes its reduction *)
  TransferBegin := Same;
  DbCreate := NoDb; DbLoad := NoDbLoad; DbRetrieve := NoDbRetrieve;
  CrossExpand := NoCrossExpand;
  CrossAddTag := NoCrossAddTag; CrossMake := NoCrossMake;
  FilterCreate := NoFilterCreate; FilterWrite := NoFilterWrite;
  LanguageDefine := NoLanguageDefine;
  IncGRepeated := Nothing; IncGraphicBBox := NoIncGraphicBBox;
  FontSize := NoFontSize;
  FontChange := NoStyleChange; FontMapping := NoFontMapping;
  FontFamilyAndFace := NoName; FontFamily := NoName; FontFace := NoName;
  FontGlyphChar := NoFontGlyphChar;
  MapCharEncoding := NoMapCharEncoding; MapSmallCaps := NoMapSmallCaps;
  MapPages := NoMapPages;
  LanguageChange := NoStyleChange; LanguageString := NoName;
  LanguageWordEndsSentence := NoWordEndsSentence;
  LanguageSentenceEnds := NoSentenceEnds;
  FilterSetFileNames := NoNode; FilterExecute := NoFilterExecute;
  SetTarget := NoNode; ClearHeaders := NoNode; BuildEnclose := NoBuildEnclose;
  FindOptimize := NoFindOptimize; SetOptimize := NoSetOptimize;
  GazumpOptimize := NoGazumpOptimize; CalculateOptimize := NoNode;
  CrossSequence := NoNode; GallTargEval := NoGallTargEval;
  FilterScavenge := NoScavenge;
  PrintLength := Centimetres;
  fractionalSpacing := TRUE; scaleAvail := TRUE
END LoutHooks.
