MODULE LoutNodes;
(* LoutNodes: the kinds and layouts of the nodes of Lout's object
   graph, and the values held in them (gaps, constraints, styles).

   A node is a Node record or one of its extensions. Every node has
   kind, the C's type(x), and two doubly linked circular lists, pred
   and succ, indexed by child (0) and parent (1). The kinds stay
   constants, as the C's type codes are, since the algorithms CASE on
   them; the C's ten layouts (externs.h, union rec, os1 to os10)
   become extensions:

     Node
       Link       LINK (os4)
       CrossRef   CROSS_SYM, CR_ROOT (os7)
       ExtGalley  EXT_GALL (os8)
       Item       what has a position and SECOND_UNION's fields
         GapObj   GAP_OBJ, TSPACE, TJUXTA (os5)
         Symbol   MACRO, LOCAL, LPAR, NPAR, RPAR (os6)
         Sized    what has THIRD_UNION's fields, but for Word's own
           Word   WORD, QWORD (os1)
           Object every other kind (os2, os3)
             Head HEAD (os2a)

   New in LoutList says which kind gets which layout, as z31's MemInit
   does for the C's record sizes. GapObj is so called because Gap is
   the value type, the C's GAP. os9, the uses list, is Uses; os10, the
   hash bucket, belongs to the symbol table.

   The C's unions put fields of different meanings in the same bytes,
   and its macros give some fields a second name (spanner_count for
   word_font, comp_count for back(x, COLM), shift_gap for
   line_gap(save_style(x)) and so on). Here each meaning has a field
   of its own, with its own type. Where the C wrote one meaning and
   read the other, polout differs; PLAN.md, Phase 2, lists the places
   to check as the modules that use them are ported.

   Narrow C fields are INTEGER here and do not wrap; the C's widths
   are given in the comments, for checking against output.

   Image is z26.c's Image.

   Translated to Oberon-2 for polout from Basser Lout 3.41's externs.h
   and z26.c:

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

IMPORT LoutDiag, LoutIO, LS := LoutStrings, K := LoutKeywords;

CONST
  (* A word's textMap: UTF-8, or raw codes from a library file *)
  utf8Text* = 0; rawText* = -1;

  (* The kinds, externs.h's type codes in its order: LINK is link,
     GAP_OBJ is gapObj. The comments there say which are objects,
     tokens, indexes and the rest. *)
  link* = 0;
  gapObj* = 1;
  closure* = 2;
  underRec* = 3;
  pageLabel* = 4;
  nullClos* = 5;
  cross* = 6;
  forceCross* = 7;
  linkDestNull* = 8;
  head* = 9;
  split* = 10;
  par* = 11;
  word* = 12;
  qword* = 13;
  hspanner* = 14;
  vspanner* = 15;
  rowThr* = 16;
  colThr* = 17;
  acat* = 18;
  hcat* = 19;
  vcat* = 20;
  beginHeader* = 21;
  endHeader* = 22;
  setHeader* = 23;
  clearHeader* = 24;
  oneCol* = 25;
  oneRow* = 26;
  wide* = 27;
  high* = 28;
  hshift* = 29;
  vshift* = 30;
  hmirror* = 31;
  vmirror* = 32;
  hscale* = 33;
  vscale* = 34;
  hcover* = 35;
  vcover* = 36;
  scale* = 37;
  kernShrink* = 38;
  hcontract* = 39;
  vcontract* = 40;
  hlimited* = 41;
  vlimited* = 42;
  hexpand* = 43;
  vexpand* = 44;
  startHspan* = 45;
  startVspan* = 46;
  startHvspan* = 47;
  hspan* = 48;
  vspan* = 49;
  padjust* = 50;
  hadjust* = 51;
  vadjust* = 52;
  rotate* = 53;
  background* = 54;
  case* = 55;
  verbatim* = 56;
  rawVerbatim* = 57;
  yield* = 58;
  backend* = 59;
  filtered* = 60;
  xchar* = 61;
  font* = 62;
  space* = 63;
  yunit* = 64;
  zunit* = 65;
  setContext* = 66;
  getContext* = 67;
  break* = 68;
  underline* = 69;
  underlineColour* = 70;
  colour* = 71;
  texture* = 72;
  outline* = 73;
  language* = 74;
  currLang* = 75;
  currFamily* = 76;
  currFace* = 77;
  currYunit* = 78;
  currZunit* = 79;
  common* = 80;
  rump* = 81;
  meld* = 82;
  insert* = 83;
  oneOf* = 84;
  next* = 85;
  plus* = 86;
  minus* = 87;
  envObj* = 88;
  env* = 89;
  enva* = 90;
  envb* = 91;
  envc* = 92;
  envd* = 93;
  cenv* = 94;
  clos* = 95;
  lvis* = 96;
  luse* = 97;
  leo* = 98;
  open* = 99;
  tagged* = 100;
  incgraphic* = 101;
  sincgraphic* = 102;
  plainGraphic* = 103;
  graphic* = 104;
  linkSource* = 105;
  linkDest* = 106;
  linkUrl* = 107;
  tspace* = 108;
  tjuxta* = 109;
  lbr* = 110;
  rbr* = 111;
  begin* = 112;
  end* = 113;
  use* = 114;
  notRevealed* = 115;
  gstubNone* = 116;
  gstubInt* = 117;
  gstubExt* = 118;
  unexpectedEof* = 119;
  include* = 120;
  sysInclude* = 121;
  prepend* = 122;
  sysPrepend* = 123;
  incgRepeated* = 124;
  sincgRepeated* = 125;
  database* = 126;
  sysDatabase* = 127;
  dead* = 128;
  unattached* = 129;
  receptive* = 130;
  receiving* = 131;
  recursive* = 132;
  precedes* = 133;
  follows* = 134;
  crossLit* = 135;
  crossFoll* = 136;
  crossFollOrPrec* = 137;
  gallFoll* = 138;
  gallFollOrPrec* = 139;
  crossTarg* = 140;
  gallTarg* = 141;
  gallPrec* = 142;
  crossPrec* = 143;
  pageLabelInd* = 144;
  scaleInd* = 145;
  coverInd* = 146;
  expandInd* = 147;
  thread* = 148;
  crossSym* = 149;
  crRoot* = 150;
  macro* = 151;
  local* = 152;
  lpar* = 153;
  npar* = 154;
  rpar* = 155;
  extGall* = 156;
  crList* = 157;
  scopeSnapshot* = 158;
  disposed* = 159;
  back* = 160;
  on* = 161;
  fwd* = 162;
  promote* = 163;
  close* = 164;
  block* = 165;
  clear* = 166;
  gapAbs* = 167;
  gapInc* = 168;
  gapDec* = 169;
  (* polout's own, decision 39: @Bookmark, made a linkDestNull by
     Manifest *)
  bookmark* = 170;
  kinds* = 171;  (* kinds are 0 .. kinds-1 *)

  (* Directions: an index into pred and succ, and a dimension *)
  child* = 0; parent* = 1;
  colm* = 0; rowm* = 1;

  (* Precedences, of tokens and symbols (externs.h) *)
  noPrec* = 0; beginPrec* = 1; endPrec* = 2; lbrPrec* = 3; rbrPrec* = 4;
  vcatPrec* = 5; hcatPrec* = 6; acatPrec* = 7;
  minPrec* = 10; maxPrec* = 100; defaultPrec* = 100;
  crossopPrec* = 101; gapPrec* = 102; juxtaPrec* = 103; filterPrec* = 104;
  forcePrec* = 105;

  (* The C's limits that its messages show *)
  maxBuff* = 512;    (* MAX_BUFF *)
  maxWord* = 2048;   (* MAX_WORD *)
  maxLine* = 2048;   (* MAX_LINE *)

  maxFullLength* = 8388607;  (* MAX_FULL_LENGTH, 2^23 - 1 *)
  maxHCopies* = 3;           (* MAX_HCOPIES: Head.headers *)

  (* Gap.mode *)
  noMode* = 0; edgeMode* = 1; hyphMode* = 2; markMode* = 3;
  overMode* = 4; kernMode* = 5; tabMode* = 6; addHyph* = 7;

  (* Gap.units *)
  noUnit* = 0; fixedUnit* = 1; frameUnit* = 2; availUnit* = 3;
  degUnit* = 4; nextUnit* = 5;

  (* Units of length *)
  cm* = 567; in* = 1440; em* = 120; pt* = 20;
  fr* = 4096;  (* frame units *)
  dg* = 128;   (* degrees *)
  sf* = 256;   (* @Scale factors *)

  (* Style.hyphStyle *)
  hyphUndef* = 0; hyphOff* = 1; hyphOn* = 2;
  (* Style.fillStyle *)
  fillUndef* = 0; fillOff* = 1; fillOn* = 2;
  (* Item.underline *)
  underUndef* = 0; underOff* = 1; underOn* = 2;
  (* Style.spaceStyle *)
  spaceLout* = 0; spaceCompress* = 1; spaceSeparate* = 2;
  spaceTroff* = 3; spaceTex* = 4;
  (* Style.displayStyle *)
  displayUndef* = 0; displayAdjust* = 1; displayOutdent* = 2;
  displayORagged* = 3; displayLeft* = 4; displayCentre* = 5;
  displayRight* = 6;
  displayDoAdjust* = 7;  (* DO_ADJUST: put in an ACAT by FillObject and
                            BreakObject when its line is to be adjusted *)
  (* Style.smallCaps *)
  smallCapsOff* = 0; smallCapsOn* = 1;

  (* Item.thrState *)
  notSized* = 0; sized* = 1; finalSize* = 2;

TYPE
  Node* = POINTER TO NodeDesc;
  StylePtr* = POINTER TO Style;

  (* GAP *)
  Gap* = RECORD
    width*: INTEGER;
    nobreak*, mark*, join*: BOOLEAN;
    units*: INTEGER;  (* 3 bits in the C *)
    mode*: INTEGER    (* 3 bits *)
  END;

  (* CONSTRAINT *)
  Constraint* = RECORD
    bc*, bfc*, fc*, sparec*: INTEGER
  END;

  (* CONTEXT: one entry of @SetContext's stack *)
  Context* = RECORD
    key*, value*, env*: Node;
    style*: StylePtr
  END;

  (* STYLE. The C's StyleCopy is assignment. *)
  Style* = RECORD
    lineGap*, spaceGap*: Gap;
    yunit*, zunit*, outdentLen*, smallcapsLen*: INTEGER;
    font*, colour*, underlineColour*, texture*: INTEGER;  (* 16 bits *)
    blanklinescale*: INTEGER;                           (* 16 bits *)
    language*: INTEGER;                                 (* 6 bits *)
    vadjust*, hadjust*, padjust*: BOOLEAN;
    smallCaps*, spaceStyle*, hyphStyle*, fillStyle*, displayStyle*: INTEGER;
    outline*: BOOLEAN;
    nobreakfirst*, nobreaklast*, baselinemark*, strut*, ligatures*,
    marginkerning*: BOOLEAN;
    context*: Context
  END;

  (* LINE *: an in-memory database's lines *)
  Lines* = POINTER TO ARRAY OF LS.String;

  (* os9: a symbol's uses, for the call graph *)
  Uses* = POINTER TO UsesDesc;
  UsesDesc* = RECORD
    item*: Node;
    next*: Uses
  END;

  NodeDesc* = RECORD
    kind*: INTEGER;
    (* LoutList's: the record layout New made the node with, from 1,
       for its free lists; 0 for a node made otherwise, which the free
       lists do not take (LoutEnv's cache entries extend Object) *)
    layout*: SHORTINT;
    pred*, succ*: ARRAY 2 OF Node
  END;

  (* os4 *)
  Link* = POINTER TO LinkDesc;
  LinkDesc* = RECORD (NodeDesc)
    number*: INTEGER;  (* 8 bits *)
    dbTarg*: BOOLEAN
  END;

  (* os7: a symbol's cross-reference state *)
  CrossRef* = POINTER TO CrossRefDesc;
  CrossRefDesc* = RECORD (NodeDesc)
    targetState*: INTEGER;
    targetFile*: INTEGER;  (* FILE_NUM, 16 bits *)
    targetVal*: Node;
    targetSeq*, targetPos*, targetLnum*, gallSeq*: INTEGER;
    symb*, gallTag*: Node;
    gallTfile*: INTEGER    (* FILE_NUM *)
  END;

  (* os8: an external galley not yet read *)
  ExtGalley* = POINTER TO ExtGalleyDesc;
  ExtGalleyDesc* = RECORD (NodeDesc)
    egFnum*: INTEGER;  (* FILE_NUM *)
    egLnum*: INTEGER;
    egFpos*, egCont*: LONGINT;  (* long *)
    egSymbol*: Node
  END;

  (* FIRST_UNION's fpos and SECOND_UNION but for os26 *)
  Item* = POINTER TO ItemDesc;
  ItemDesc* = RECORD (NodeDesc)
    pos*: LoutDiag.Pos;
    (* os21: tokens *)
    precedence*, hspace*, vspace*: INTEGER;  (* 8 bits each *)
    (* os22: words, but underline is every object's *)
    wordFont*, wordColour*, wordUnderlineColour*, wordTexture*: INTEGER;
    underline*: INTEGER;       (* 2 bits *)
    wordOutline*: BOOLEAN;
    wordLanguage*: INTEGER;    (* 6 bits *)
    wordBaselinemark*, wordStrut*, wordLigatures*, wordHyph*: BOOLEAN;
    (* os22's aliases *)
    spannerCount*: INTEGER;    (* word_font, 16 bits *)
    spannerSized*: INTEGER;    (* word_colour, 16 bits *)
    spannerFixed*: INTEGER;    (* word_language, 6 bits *)
    spannerBroken*: BOOLEAN;   (* word_outline *)
    incgType*: INTEGER;        (* word_font *)
    filterUseBegin*: BOOLEAN;  (* word_colour *)
    ssNparsOnly*, ssVisOnly*, ssBodyOk*, ssSuppress*: BOOLEAN;
    (* os23: other objects *)
    follOrPrec*, crossType*: INTEGER;  (* 16 bits *)
    nonBlocking*, sized*, threaded*, externalHor*, externalVer*,
    blocked*, triggerExternals*, mustExpand*: BOOLEAN;
    gallDir*: INTEGER;  (* colm or rowm *)
    optHyph*, optGazumped*, adjustCat*, forceGall*: BOOLEAN;
    (* os23's aliases *)
    vertSized*: BOOLEAN;      (* non_blocking *)
    seenNojoin*: BOOLEAN;     (* blocked *)
    thrState*: INTEGER;       (* cross_type *)
    incgraphicOk*: BOOLEAN;   (* cross_type *)
    (* os24: words as database nodes *)
    leftPos*: LONGINT;        (* 16 bits in the C, which wrap *)
    dbLinesLen*: LONGINT;     (* left_pos *)
    reading*, inMemory*: BOOLEAN;
    collated*: BOOLEAN;       (* polout's: its index is sorted by strcoll *)
    (* os25: words as font records *)
    fontBboxLly*, fontBboxUry*: INTEGER
  END;

  (* os5 *)
  GapObj* = POINTER TO GapObjDesc;
  GapObjDesc* = RECORD (ItemDesc)
    gap*: Gap;
    (* the optimal paragraph breaker's *)
    saveBadness*, saveSpace*, saveActualGap*: INTEGER;
    savePrev*, saveCwid*: Node;
    (* polout's: a gap between pieces of a word split by LoutFonts.
       MapPages, whose width is set when the piece before it is sized *)
    pageJoin*: BOOLEAN
  END;

  (* os6 and os26: symbol table entries *)
  Symbol* = POINTER TO SymbolDesc;
  SymbolDesc* = RECORD (ItemDesc)
    enclosing*, symBody*: Node;
    baseUses*, uses*: Uses;
    marker*, crossSym*, imports*, filter*, useInvocation*: Node;
    predefined*, hasCompulsory*: INTEGER;  (* 16 bits *)
    usesCount*: INTEGER;  (* 8 bits *)
    nparCode*: CHAR;
    isOptimize*, hasOptimize*, isMerge*, hasMerge*, isEnclose*,
    hasEnclose*, isCompulsory*: BOOLEAN;
    (* os26; its precedence is Item's *)
    isTag*, hasTag*, hasLpar*, hasRpar*, rightAssoc*, isTarget*,
    hasTarget*, forceTarget*, hasBody*, indefinite*, recursive*,
    usesExternTarget*, isExternTarget*, isKey*, hasKey*, dirty*,
    visible*, hasMark*, hasJoin*, hasPar*, usesGalley*: BOOLEAN;
    horizGalley*: INTEGER;  (* colm or rowm, 1 bit *)
    importsEncl*: BOOLEAN
  END;

  (* THIRD_UNION, but for the fields only words use, which are Word's.
     They would make an Object more than 512 bytes with the heap's
     header, and poc's heap keeps free blocks by exact size only up to
     that: beyond it, it searches a list of mixed sizes. *)
  Sized* = POINTER TO SizedDesc;
  SizedDesc* = RECORD (ItemDesc)
    (* os31: an object's size *)
    back*, fwd*: ARRAY 2 OF INTEGER;
    compCount*: INTEGER;   (* back(x, COLM) *)
    (* a filter's symbol *)
    filterActual*: Node
  END;

  (* os1: the C's text is inline, with MAX_WORD as its limit *)
  Word* = POINTER TO WordDesc;
  WordDesc* = RECORD (SizedDesc)
    text*: LS.String;
    saveMark*: INTEGER;  (* word_save_mark, over fpos's line and column *)
    (* what text's bytes are (Phase 14.4, decisions 30 and 32): under
       -8, utf8Text until Manifest gives the word its font, and then the
       codes of that font's mapping, the number here; rawText, codes
       from a library file, which are never translated *)
    textMap*: INTEGER;
    (* THIRD_UNION's fields for words with other uses *)
    (* a database *)
    dbFile*: LoutIO.File;  (* db_filep *)
    dbLines*: Lines;
    dbChecksym*: Node;     (* filter_actual *)
    (* os32: a font record *)
    fontSize*, fontXheight2*, fontSpacewidth*: INTEGER;
    fontNum*, fontPage*: INTEGER;  (* 16 bits *)
    fontMapping*: INTEGER;         (* 7 bits *)
    fontRecoded*: BOOLEAN;
    (* os33: cross references, in z10 *)
    csType*: INTEGER;  (* 8 bits *)
    csFnum*: INTEGER;  (* FILE_NUM *)
    csPos*, csLnum*: INTEGER;
    (* os34: a file definition *)
    lineCount*: INTEGER;  (* unsigned *)
    fileNumber*: INTEGER; (* 16 bits *)
    typeOfFile*: INTEGER;
    usedSuffix*: BOOLEAN;
    updated*: BOOLEAN;
    path*: INTEGER
  END;

  (* os2, os3: closures and the other objects *)
  Object* = POINTER TO ObjectDesc;
  ObjectDesc* = RECORD (SizedDesc)
    (* FOURTH_UNION *)
    saveStyle*: Style;
    constraint*: Constraint;
    shiftType*: INTEGER;  (* width(space_gap(save_style)) *)
    shiftGap*: Gap;       (* line_gap(save_style) *)
    igFnum*, igXtrans*, igYtrans*: INTEGER;  (* the constraint's *)
    actual*: Node;
    (* oux *)
    whereto*, pinpoint*: Node;
    saveMark*: INTEGER
  END;

  (* os2a: a galley's header *)
  Head* = POINTER TO HeadDesc;
  HeadDesc* = RECORD (ObjectDesc)
    readyGalls*, optComponents*, optConstraints*, optCounts*,
    limiter*, encloseObj*: Node;
    headers*: ARRAY maxHCopies OF Node;
    headNext*, optCompsPermitted*: INTEGER
  END;

VAR
  names: ARRAY kinds OF LS.String;

(* Kinds *)

(* is_indefinite: ignored in catenations *)
PROCEDURE IsIndefinite*(k: INTEGER): BOOLEAN;
BEGIN RETURN (k >= closure) & (k <= head)
END IsIndefinite;

PROCEDURE IsHeader*(k: INTEGER): BOOLEAN;
BEGIN RETURN (k >= beginHeader) & (k <= clearHeader)
END IsHeader;

PROCEDURE IsDefinite*(k: INTEGER): BOOLEAN;
BEGIN RETURN (k >= split) & (k <= linkUrl)
END IsDefinite;

PROCEDURE IsPar*(k: INTEGER): BOOLEAN;
BEGIN RETURN (k >= lpar) & (k <= rpar)
END IsPar;

PROCEDURE IsIndex*(k: INTEGER): BOOLEAN;
BEGIN RETURN (k >= dead) & (k <= expandInd)
END IsIndex;

PROCEDURE IsType*(k: INTEGER): BOOLEAN;
BEGIN RETURN (k >= link) & (k < disposed)
END IsType;

(* fpos(x): where object or token x came from *)
PROCEDURE GetPos*(x: Node; VAR p: LoutDiag.Pos);
  VAR i: Item;
BEGIN i := x(Item); p := i.pos
END GetPos;

PROCEDURE IsWord*(k: INTEGER): BOOLEAN;
BEGIN RETURN (k = word) OR (k = qword)
END IsWord;

PROCEDURE IsCross*(k: INTEGER): BOOLEAN;
BEGIN RETURN (k = cross) OR (k = forceCross)
END IsCross;

(* The C's is_cat_op, used once (z06), is left for the parser: as
   written, (x)<=TJUXTA, it is true of every kind up to TJUXTA. *)

(* A name for kind k, for messages *)
PROCEDURE Image*(k: INTEGER): LS.String;
  VAR b: LS.Buffer;
BEGIN
  IF (k >= 0) & (k < kinds) & (names[k] # NIL) THEN RETURN names[k]
  ELSE
    LS.Clear(b); LS.Append(b, "?? ("); LS.Int(b, k); LS.Char(b, ")");
    RETURN LS.Result(b)
  END
END Image;

PROCEDURE Name(k: INTEGER; s: ARRAY OF CHAR);
BEGIN names[k] := LS.New(s)
END Name;

(* Gaps *)

PROCEDURE SetGap*(VAR g: Gap; nobreak, mark, join: BOOLEAN;
                  units, mode, width: INTEGER);
BEGIN
  g.nobreak := nobreak; g.mark := mark; g.join := join;
  g.units := units; g.mode := mode; g.width := width
END SetGap;

PROCEDURE GapEqual*(VAR a, b: Gap): BOOLEAN;
BEGIN
  RETURN (a.nobreak = b.nobreak) & (a.mark = b.mark) & (a.join = b.join)
    & (a.units = b.units) & (a.mode = b.mode) & (a.width = b.width)
END GapEqual;

PROCEDURE ClearGap*(VAR g: Gap);
BEGIN SetGap(g, FALSE, FALSE, TRUE, fixedUnit, noMode, 0)
END ClearGap;

(* Constraints *)

PROCEDURE Constrained*(VAR c: Constraint): BOOLEAN;
BEGIN
  RETURN (c.bc # maxFullLength) OR (c.bfc # maxFullLength)
    OR (c.fc # maxFullLength)
END Constrained;

PROCEDURE SetConstraint*(VAR c: Constraint; bc, bfc, fc: INTEGER);
BEGIN c.bc := bc; c.bfc := bfc; c.fc := fc
END SetConstraint;

(* CopyConstraint: all but sparec *)
PROCEDURE CopyConstraint*(VAR x: Constraint; VAR y: Constraint);
BEGIN x.bc := y.bc; x.bfc := y.bfc; x.fc := y.fc
END CopyConstraint;

PROCEDURE FlipConstraint*(VAR x: Constraint; VAR y: Constraint);
  VAR bc, fc: INTEGER;
BEGIN bc := y.fc; fc := y.bc; x.bc := bc; x.bfc := y.bfc; x.fc := fc
END FlipConstraint;

PROCEDURE FitsConstraint*(b, f: INTEGER; VAR c: Constraint): BOOLEAN;
BEGIN RETURN (b <= c.bc) & (b + f <= c.bfc) & (f <= c.fc)
END FitsConstraint;

PROCEDURE EqualConstraint*(VAR a, b: Constraint): BOOLEAN;
BEGIN RETURN (a.bc = b.bc) & (a.bfc = b.bfc) & (a.fc = b.fc)
END EqualConstraint;

(* The C's back(x, dim), fwd(x, dim) and size(x, dim), and the pair of
   assignments that sets the first two; x must be Sized *)
PROCEDURE Back*(x: Node; dim: INTEGER): INTEGER;
BEGIN RETURN x(Sized).back[dim]
END Back;

PROCEDURE Fwd*(x: Node; dim: INTEGER): INTEGER;
BEGIN RETURN x(Sized).fwd[dim]
END Fwd;

PROCEDURE Size*(x: Node; dim: INTEGER): INTEGER;
BEGIN RETURN x(Sized).back[dim] + x(Sized).fwd[dim]
END Size;

PROCEDURE SetSize*(x: Node; dim, b, f: INTEGER);
BEGIN x(Sized).back[dim] := b; x(Sized).fwd[dim] := f
END SetSize;

BEGIN
  Name(link, "link");
  Name(split, "split");
  Name(head, "head");
  Name(par, "par");
  Name(word, "word");
  Name(qword, "qword");
  Name(gapObj, "gap_obj");
  Name(rowThr, "row_thr");
  Name(colThr, "col_thr");
  Name(closure, "closure");
  Name(nullClos, K.null);
  Name(pageLabel, K.pageLabel);
  Name(cross, K.cross);
  Name(forceCross, K.forceCross);
  Name(beginHeader, K.beginHeader);
  Name(endHeader, K.endHeader);
  Name(setHeader, K.setHeader);
  Name(clearHeader, K.clearHeader);
  Name(oneCol, K.oneCol);
  Name(oneRow, K.oneRow);
  Name(wide, K.wide);
  Name(high, K.high);
  Name(hshift, K.hshift);
  Name(vshift, K.vshift);
  Name(hmirror, K.hmirror);
  Name(vmirror, K.vmirror);
  Name(hscale, K.hscale);
  Name(vscale, K.vscale);
  Name(hcover, K.hcover);
  Name(vcover, K.vcover);
  Name(hcontract, K.hcontract);
  Name(vcontract, K.vcontract);
  Name(hlimited, K.hlimited);
  Name(vlimited, K.vlimited);
  Name(hexpand, K.hexpand);
  Name(vexpand, K.vexpand);
  Name(startHvspan, K.starthvspan);
  Name(startHspan, K.starthspan);
  Name(startVspan, K.startvspan);
  Name(hspan, K.hspan);
  Name(vspan, K.vspan);
  Name(hspanner, "hspannner");
  Name(vspanner, "vspannner");
  Name(padjust, K.padjust);
  Name(hadjust, K.hadjust);
  Name(vadjust, K.vadjust);
  Name(rotate, K.rotate);
  Name(background, K.background);
  Name(scale, K.scale);
  Name(kernShrink, K.kernShrink);
  Name(rawVerbatim, K.rawverbatim);
  Name(verbatim, K.verbatim);
  Name(case, K.case);
  Name(yield, K.yield);
  Name(backend, K.backend);
  Name(filtered, "filtered");
  Name(xchar, K.xchar);
  Name(font, K.font);
  Name(space, K.space);
  Name(yunit, K.yunit);
  Name(zunit, K.zunit);
  Name(setContext, K.setContext);
  Name(getContext, K.getContext);
  Name(break, K.break);
  Name(underline, K.underline);
  Name(underlineColour, K.underlineColour);
  Name(colour, K.colour);
  Name(texture, K.texture);
  Name(outline, K.outline);
  Name(language, K.language);
  Name(currLang, K.currLang);
  Name(currFamily, K.currFamily);
  Name(currFace, K.currFace);
  Name(currYunit, K.currYunit);
  Name(currZunit, K.currZunit);
  Name(common, K.common);
  Name(rump, K.rump);
  Name(meld, K.meld);
  Name(insert, K.insert);
  Name(oneOf, K.oneOf);
  Name(next, K.next);
  Name(plus, K.plus);
  Name(minus, K.minus);
  Name(envObj, "env_obj");
  Name(env, K.env);
  Name(enva, K.enva);
  Name(envb, K.envb);
  Name(envc, K.envc);
  Name(envd, K.envd);
  Name(cenv, K.cenv);
  Name(clos, K.clos);
  Name(lvis, K.lvis);
  Name(luse, K.luse);
  Name(leo, K.leo);
  Name(open, K.open);
  Name(tagged, K.tagged);
  Name(incgraphic, K.incgraphic);
  Name(sincgraphic, K.sincgraphic);
  Name(plainGraphic, K.plaingraphic);
  Name(graphic, K.graphic);
  Name(linkSource, K.linkSource);
  Name(linkDest, K.linkDest);
  Name(linkDestNull, K.linkDest);
  Name(linkUrl, K.linkUrl);
  Name(bookmark, K.bookmark);
  Name(acat, "acat");
  Name(hcat, "hcat");
  Name(vcat, "vcat");
  Name(tspace, "tspace");
  Name(tjuxta, "tjuxta");
  Name(lbr, "lbr");
  Name(rbr, "rbr");
  Name(unexpectedEof, "unexpected_eof");
  Name(begin, K.begin);
  Name(end, K.end);
  Name(use, K.use);
  Name(notRevealed, K.notRevealed);
  Name(gstubNone, "gstub_none");
  Name(gstubInt, "gstub_int");
  Name(gstubExt, "gstub_ext");
  Name(include, K.include);
  Name(sysInclude, K.sysinclude);
  Name(prepend, K.prepend);
  Name(sysPrepend, K.sysprepend);
  Name(incgRepeated, K.incgRepeated);
  Name(sincgRepeated, K.sincgRepeated);
  Name(database, K.database);
  Name(sysDatabase, K.sysdatabase);
  Name(dead, "dead");
  Name(unattached, "unattached");
  Name(receptive, "receptive");
  Name(receiving, "receiving");
  Name(recursive, "recursive");
  Name(precedes, "precedes");
  Name(follows, "follows");
  Name(crossLit, "cross_lit");
  Name(crossFoll, "cross_foll");
  Name(crossFollOrPrec, "cross_foll_or_prec");
  Name(gallFoll, "gall_foll");
  Name(gallFollOrPrec, "gall_foll_or_prec");
  Name(crossTarg, "cross_targ");
  Name(gallTarg, "gall_targ");
  Name(gallPrec, "gall_prec");
  Name(crossPrec, "cross_prec");
  Name(pageLabelInd, "page_label_ind");
  Name(scaleInd, "scale_ind");
  Name(coverInd, "cover_ind");
  Name(expandInd, "expand_ind");
  Name(thread, "thread");
  Name(crossSym, "cross_sym");
  Name(crRoot, "cr_root");
  Name(macro, K.macro);
  Name(local, "local");
  Name(lpar, "lpar");
  Name(npar, "npar");
  Name(rpar, "rpar");
  Name(crList, "cr_list");
  Name(extGall, "ext_gall");
  Name(disposed, "disposed");
  Name(back, "back");
  Name(on, "on");
  Name(fwd, "fwd");
  Name(promote, "promote");
  Name(close, "close");
  Name(block, "block");
  Name(clear, "clear");
  Name(gapAbs, "abs");
  Name(gapInc, "inc");
  Name(gapDec, "dec");
END LoutNodes.
