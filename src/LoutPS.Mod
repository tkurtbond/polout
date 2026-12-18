MODULE LoutPS;
(* LoutPS: a PostScript interpreter, for the PDF back end (PLAN.md,
   Phase 14.2, decisions 22 and 23). Lout writes its drawings as
   PostScript: the prologue z49 writes, the packages' @SysPrependGraphic
   files (bsf.lpg, diagf.lpg and the rest), each @Graphic's text, and
   EPS files. In PDF, polout runs that PostScript here and turns its
   painting into PDF, through a Device (LoutPDF's), so that a drawing
   in PDF is the one in PostScript.

   It is PostScript Level 2 as far as Lout's PostScript needs it: the
   operators of PLAN.md's inventory (14.2.1) and their near kin. The
   objects are PostScript's: integers (32 bits, as the Reference
   Manual has them, which overflow into reals; ghostscript's have 64,
   but no PostScript of Lout's comes near 2^31), reals (a float's precision, each result
   rounded to it through LoutLibc.Float, so that i386's x87 gives the
   same numbers), booleans, names, strings and arrays (whose
   getinterval shares its body, as PostScript's does), dictionaries
   (which grow, as Level 2's do), marks, null, operators, fonts and
   saves. Errors are PostScript's: an operator's error leaves the
   operand stack as it was, pushes the operator, records itself in
   $error and runs errordict's procedure for it, which by default takes
   the operator into $error and stops, which stopped catches; one nothing catches ends the text, and Run says
   which it was. A text that loops, or recurses without end, is ended
   after maxSteps objects, or at maxDepth procedures.

   save and restore are gsave and grestore, and restore undoes what
   was done to dictionaries since its save (an EPS file's definitions);
   strings and arrays changed in place are not restored, which nothing
   Lout writes relies on. There is no file but
   the text being run (no currentfile), no binary token, and no
   ASCII85 string.

   The graphics state is PostScript's: the CTM, the current path, the
   current point, line width, cap, join, miter limit and dash, colour
   and colour space, and font. The path is kept here, in device space,
   until it is painted: Device.Paint is given the graphics state, path
   and all, and makes its own of it. A Device also finds fonts and
   their widths, and makes patterns; the base Device paints nothing.
   charpath adds the string to the path as text (Text), which a device
   may draw as stroked or clipping text, as PostScript's glyph outlines
   would be, and whose box, from the font's metrics, pathbbox counts.

   New code for polout, under the GNU General Public License, version
   3 or later (COPYING), following the PostScript Language Reference,
   third edition, and, where it leaves a choice, ghostscript 10.06's
   behaviour, which the reference's PostScript is rendered by. *)

IMPORT LoutLibc, LS := LoutStrings;

CONST
  (* the types of objects *)
  nulltype* = 0; integertype* = 1; realtype* = 2; booleantype* = 3;
  nametype* = 4; stringtype* = 5; arraytype* = 6; dicttype* = 7;
  marktype* = 8; operatortype* = 9; fonttype* = 10; savetype* = 11;
  imptype* = 12;  (* a device's own object: a pattern's Implementation *)

  (* what Run gives *)
  ok* = 0; failed* = 1; aborted* = 2;

  (* the path's elements; a curve is three, each curveto *)
  moveto* = 0; lineto* = 1; curveto* = 2; closepath* = 3; text* = 4;

  (* what Device.Paint is asked to do *)
  fill* = 0; eofill* = 1; stroke* = 2; clip* = 3; eoclip* = 4;

  (* colour spaces *)
  gray* = 0; rgb* = 1; cmyk* = 2; pattern* = 3;

  (* unwinding the execution: none, exit, stop, the end of everything *)
  none = 0; exiting = 1; stopping = 2; aborting = 3; quitting = 4;

  maxOperands = 10000;
  maxDicts = 200;
  maxDepth* = 300;
  defaultSteps* = 50000000;
  nameBuckets = 1024;

TYPE
  Ref* = POINTER TO RefDesc;
  RefDesc* = RECORD END;

  Object* = RECORD
    type-: INTEGER;
    x-: BOOLEAN;        (* executable *)
    i-: LONGINT;        (* integer, boolean (1 true), operator's
                           number; string and array: where it begins in
                           its body *)
    r-: REAL;           (* real *)
    len-: LONGINT;      (* string, array: its length *)
    p-: Ref             (* string, array: the body; name; dict; font;
                           save; imptype: the device's *)
  END;

  Objects = POINTER TO ARRAY OF Object;
  Bools = POINTER TO ARRAY OF BOOLEAN;
  Chars = POINTER TO ARRAY OF CHAR;

  StringBody = POINTER TO RECORD (RefDesc) c: Chars END;
  ArrayBody = POINTER TO RECORD (RefDesc) a: Objects END;

  Name* = POINTER TO NameDesc;
  NameDesc* = RECORD (RefDesc)
    s-: LS.String;
    id: LONGINT;
    next: Name
  END;

  Dict* = POINTER TO DictDesc;
  DictDesc* = RECORD (RefDesc)
    keys, vals: Objects;
    used: Bools;
    count, maxLength: LONGINT;
    level: INTEGER        (* the save level it was made at *)
  END;

  (* A font's identity, its FID: a device's, which it extends with its
     metrics *)
  Font* = POINTER TO FontDesc;
  FontDesc* = RECORD (RefDesc)
    name*: LS.String
  END;

  (* A change to a dictionary made before the save now in force, to be
     undone at its restore: key's value before, or none *)
  Undo = POINTER TO RECORD
    next: Undo;
    d: Dict;
    key, old: Object;
    had: BOOLEAN
  END;

  (* a save: the graphics state's depth (-1 for a client's mark, which
     saves no graphics state), its level, and the journal as it was *)
  SaveBody = POINTER TO RECORD (RefDesc)
    depth, level: INTEGER;
    journal: Undo
  END;

  Matrix* = ARRAY 6 OF REAL;

  (* charpath's string: shown at the element's point, in font (a font
     dictionary), whose glyph space goes to device space by m *)
  Text* = POINTER TO TextDesc;
  TextDesc* = RECORD
    s*: LS.String;
    font*: Object;
    m*: Matrix;
    llx*, lly*, urx*, ury*: REAL  (* its box in device space *)
  END;

  Element* = RECORD
    kind-: INTEGER;
    x-, y-: REAL;       (* device space *)
    t-: Text            (* text *)
  END;
  Elements = POINTER TO ARRAY OF Element;

  Path* = POINTER TO PathDesc;
  PathDesc* = RECORD
    n-: LONGINT;
    e-: Elements;
    shared: BOOLEAN     (* by a saved graphics state: copied before a change *)
  END;

  GState* = POINTER TO GStateDesc;
  GStateDesc* = RECORD
    ctm-: Matrix;
    path-: Path;
    hasPoint-: BOOLEAN;
    cpx-, cpy-: REAL;           (* the current point, in device space *)
    startx, starty: REAL;       (* its subpath's start *)
    lineWidth-, miterLimit-, dashOffset-, flat: REAL;
    lineCap-, lineJoin-: INTEGER;
    dash-: Object;              (* an array of numbers *)
    space-: INTEGER;            (* gray, rgb, cmyk or pattern *)
    base-: INTEGER;             (* pattern: its colours' space, or -1 *)
    nColour-: INTEGER;
    colour-: ARRAY 4 OF REAL;   (* in space, or pattern's base *)
    pat-: Object;               (* pattern: the pattern, or null *)
    spaceObj: Object;           (* as setcolorspace was given it *)
    font-: Object;              (* a font dictionary, or null *)
    strokeAdjust, overprint: BOOLEAN;
    depth-: INTEGER;            (* how many are saved below *)
    saved: GState
  END;

  Device* = POINTER TO DeviceDesc;
  DeviceDesc* = RECORD END;

  OpProc = PROCEDURE;
  OpEntry = RECORD name: Name; proc: OpProc END;
  OpEntries = POINTER TO ARRAY OF OpEntry;

  (* The __name(...) expressions of the PDF back end's @Graphic, which
     LoutPDFWriter evaluates: a number, read from s[pos], pos moved *)
  ExprProc* = PROCEDURE (VAR s: ARRAY OF CHAR; VAR pos: LONGINT; VAR r: REAL);

  Scanner = RECORD
    s: Chars;
    pos, end: LONGINT;
    exprs: BOOLEAN       (* __name(...) read by expr *)
  END;

VAR
  ostack: Objects;
  osp: LONGINT;
  dstack: ARRAY maxDicts OF Dict;
  dsp: INTEGER;
  systemdict-, userdict-, errordict, errorInfo, fontDirectory, statusdict: Dict;
  ops: OpEntries;
  nOps: INTEGER;
  names: ARRAY nameBuckets OF Name;
  nNames: LONGINT;

  unwind: INTEGER;
  errName: Name;         (* an operator's error, not yet raised *)
  depth: INTEGER;
  steps-, maxSteps-: LONGINT;
  cur: Object;           (* the operator being run *)
  randSeed: LONGINT;
  why: LS.Buffer;        (* why Run failed *)

  vmLevel: INTEGER;      (* saves in force *)
  journal: Undo;         (* changes to undo, the latest first *)

  gs-: GState;           (* the current graphics state *)
  defaultMatrix: Matrix;
  dev: Device;
  expr: ExprProc;

  nameNewerror, nameErrorname, nameCommand, nameFontName, nameFontMatrix,
    nameFID, nameFontType, namePaintProc, nameImplementation, nameEncoding: Name;

(* ---------------------------------------------------------------- *)
(* The base device: paints nothing, knows no font's widths *)

PROCEDURE (d: Device) FindFont*(name: ARRAY OF CHAR): Font;
  VAR f: Font;
BEGIN NEW(f); f.name := LS.New(name); RETURN f
END FindFont;

(* Width(f, s, w): the advance of s in f, in its glyph space (a
   thousandth of an em); FALSE if f's metrics are not known *)
PROCEDURE (d: Device) Width*(f: Font; s: ARRAY OF CHAR; VAR w: REAL): BOOLEAN;
BEGIN w := 0; RETURN FALSE
END Width;

(* InkBox(f, s, ...): the box of s's ink, in glyph space *)
PROCEDURE (d: Device) InkBox*(f: Font; s: ARRAY OF CHAR;
    VAR llx, lly, urx, ury: REAL): BOOLEAN;
BEGIN llx := 0; lly := 0; urx := 0; ury := 0; RETURN FALSE
END InkBox;

(* gsave and grestore, as they happen *)
PROCEDURE (d: Device) GSave*;
END GSave;

PROCEDURE (d: Device) GRestore*;
END GRestore;

(* Paint(g, how): g's path painted (fill, eofill, stroke) or made the
   clip (clip, eoclip) with g's state *)
PROCEDURE (d: Device) Paint*(g: GState; how: INTEGER);
END Paint;

(* Show(g, s, x, y): s shown in g's font, at (x, y) in device space *)
PROCEDURE (d: Device) Show*(g: GState; s: ARRAY OF CHAR; x, y: REAL);
END Show;

(* GlyphShow(g, name, x, y, w): the glyph named name shown in g's
   font, at (x, y) in device space, and its advance, in glyph space,
   in w; FALSE, with nothing shown, if the device cannot show it *)
PROCEDURE (d: Device) GlyphShow*(g: GState; name: ARRAY OF CHAR; x, y: REAL;
    VAR w: REAL): BOOLEAN;
BEGIN w := 0; RETURN FALSE
END GlyphShow;

(* MakePattern(p, m): the device's form of pattern dictionary p, whose
   pattern space goes to device space by m, or NIL *)
PROCEDURE (d: Device) MakePattern*(p: Dict; VAR m: Matrix): Ref;
BEGIN RETURN NIL
END MakePattern;

PROCEDURE (d: Device) ShowPage*;
END ShowPage;

(* ---------------------------------------------------------------- *)
(* Errors *)

PROCEDURE ^ Intern*(s: ARRAY OF CHAR): Name;

(* the error name, raised when the operator returns *)
PROCEDURE Error(name: ARRAY OF CHAR);
BEGIN IF errName = NIL THEN errName := Intern(name) END
END Error;

PROCEDURE Abort(msg: ARRAY OF CHAR);
BEGIN
  IF unwind # aborting THEN LS.Clear(why); LS.Append(why, msg) END;
  unwind := aborting
END Abort;

(* ---------------------------------------------------------------- *)
(* Objects *)

PROCEDURE Clear(VAR o: Object; type: INTEGER);
BEGIN o.type := type; o.x := FALSE; o.i := 0; o.r := 0; o.len := 0; o.p := NIL
END Clear;

PROCEDURE MakeInt*(i: LONGINT; VAR o: Object);
BEGIN Clear(o, integertype); o.i := i
END MakeInt;

PROCEDURE MakeReal*(r: REAL; VAR o: Object);
BEGIN Clear(o, realtype); o.r := LoutLibc.Float(r)
END MakeReal;

PROCEDURE MakeBool*(b: BOOLEAN; VAR o: Object);
BEGIN Clear(o, booleantype); IF b THEN o.i := 1 END
END MakeBool;

PROCEDURE MakeNull*(VAR o: Object);
BEGIN Clear(o, nulltype)
END MakeNull;

PROCEDURE MakeName*(s: ARRAY OF CHAR; exec: BOOLEAN; VAR o: Object);
BEGIN Clear(o, nametype); o.p := Intern(s); o.x := exec
END MakeName;

PROCEDURE NameObj(n: Name; VAR o: Object);
BEGIN Clear(o, nametype); o.p := n
END NameObj;

PROCEDURE MakeDict(d: Dict; VAR o: Object);
BEGIN Clear(o, dicttype); o.p := d
END MakeDict;

PROCEDURE MakeString*(n: LONGINT; VAR o: Object);
  VAR b: StringBody; k: LONGINT;
BEGIN
  NEW(b); IF n > 0 THEN NEW(b.c, n) ELSE NEW(b.c, 1) END;
  FOR k := 0 TO LEN(b.c^) - 1 DO b.c[k] := 0X END;
  Clear(o, stringtype); o.p := b; o.len := n
END MakeString;

PROCEDURE StringFrom*(s: ARRAY OF CHAR; VAR o: Object);
  VAR n, k: LONGINT; b: StringBody;
BEGIN
  n := LS.Length(s); MakeString(n, o); b := o.p(StringBody);
  FOR k := 0 TO n - 1 DO b.c[k] := s[k] END
END StringFrom;

PROCEDURE MakeArray*(n: LONGINT; VAR o: Object);
  VAR b: ArrayBody; k: LONGINT;
BEGIN
  NEW(b); IF n > 0 THEN NEW(b.a, n) ELSE NEW(b.a, 1) END;
  FOR k := 0 TO LEN(b.a^) - 1 DO Clear(b.a[k], nulltype) END;
  Clear(o, arraytype); o.p := b; o.len := n
END MakeArray;

PROCEDURE MakeImp*(r: Ref; VAR o: Object);
BEGIN Clear(o, imptype); o.p := r
END MakeImp;

PROCEDURE SetExec*(VAR o: Object; x: BOOLEAN);
BEGIN o.x := x
END SetExec;

(* The k-th element of array a *)
PROCEDURE Elem*(VAR a: Object; k: LONGINT; VAR o: Object);
BEGIN ASSERT(a.type = arraytype); o := a.p(ArrayBody).a[a.i + k]
END Elem;

PROCEDURE SetElem*(VAR a: Object; k: LONGINT; VAR o: Object);
BEGIN ASSERT(a.type = arraytype); a.p(ArrayBody).a[a.i + k] := o
END SetElem;

PROCEDURE Char*(VAR s: Object; k: LONGINT): CHAR;
BEGIN RETURN s.p(StringBody).c[s.i + k]
END Char;

(* The text of a string or name, into b *)
PROCEDURE TextOf*(VAR o: Object; VAR b: LS.Buffer);
  VAR k: LONGINT; c: Chars;
BEGIN
  LS.Clear(b);
  IF o.type = stringtype THEN
    c := o.p(StringBody).c;
    FOR k := 0 TO o.len - 1 DO LS.Char(b, c[o.i + k]) END
  ELSIF o.type = nametype THEN LS.Append(b, o.p(Name).s^)
  END
END TextOf;

PROCEDURE IsNum*(VAR o: Object): BOOLEAN;
BEGIN RETURN (o.type = integertype) OR (o.type = realtype)
END IsNum;

PROCEDURE Val*(VAR o: Object): REAL;
BEGIN
  IF o.type = integertype THEN RETURN LoutLibc.Float(o.i) ELSE RETURN o.r END
END Val;

(* an integer's result: an integer if it fits in 32 bits, else a real;
   the results are computed in HUGEINT, which LONGINT is not on i386 *)
PROCEDURE MakeNumber(v: HUGEINT; VAR o: Object);
BEGIN
  IF (v >= -2147483648) & (v <= 2147483647) THEN MakeInt(SHORT(v), o)
  ELSE MakeReal(LoutLibc.Float(v), o)
  END
END MakeNumber;

(* Names *)

PROCEDURE Intern*(s: ARRAY OF CHAR): Name;
  VAR h, k: LONGINT; n: Name;
BEGIN
  h := 0; k := 0;
  WHILE (k < LEN(s)) & (s[k] # 0X) DO h := (h * 31 + ORD(s[k])) MOD 1000003; INC(k) END;
  h := h MOD nameBuckets;
  n := names[h];
  WHILE (n # NIL) & ~LS.Equal(n.s^, s) DO n := n.next END;
  IF n = NIL THEN
    NEW(n); n.s := LS.New(s); n.id := nNames; INC(nNames);
    n.next := names[h]; names[h] := n
  END;
  RETURN n
END Intern;

(* ---------------------------------------------------------------- *)
(* Dictionaries *)

PROCEDURE NewDict*(n: LONGINT): Dict;
  VAR d: Dict; cap, k: LONGINT;
BEGIN
  NEW(d); cap := 8;
  WHILE cap < 2 * n DO cap := 2 * cap END;
  NEW(d.keys, cap); NEW(d.vals, cap); NEW(d.used, cap);
  FOR k := 0 TO cap - 1 DO d.used[k] := FALSE END;
  d.count := 0; d.maxLength := n; d.level := vmLevel;
  RETURN d
END NewDict;

(* key, as a dictionary keeps it: a string as a name, an integral real
   as an integer; null is no key *)
PROCEDURE NormKey(VAR k: Object; VAR key: Object): BOOLEAN;
  VAR b: LS.Buffer;
BEGIN
  key := k; key.x := FALSE;
  IF k.type = stringtype THEN
    TextOf(k, b); NameObj(Intern(b.s^), key)
  ELSIF (k.type = realtype) & (k.r = ENTIER(k.r))
      & (k.r >= -2147483648.0) & (k.r <= 2147483647.0) THEN
    MakeInt(ENTIER(k.r), key)
  ELSIF k.type = nulltype THEN Error("typecheck"); RETURN FALSE
  END;
  RETURN TRUE
END NormKey;

PROCEDURE Hash(VAR k: Object): LONGINT;
BEGIN
  CASE k.type OF
  | nametype: RETURN k.p(Name).id
  | integertype, booleantype, operatortype: RETURN ABS(k.i MOD 1000003)
  | realtype: RETURN ABS(ENTIER(k.r * 7) MOD 1000003)
  ELSE RETURN 0
  END
END Hash;

PROCEDURE SameKey(VAR a, b: Object): BOOLEAN;
BEGIN
  IF a.type # b.type THEN RETURN FALSE END;
  CASE a.type OF
  | integertype, booleantype, operatortype: RETURN a.i = b.i
  | realtype: RETURN a.r = b.r
  | arraytype, stringtype: RETURN (a.p = b.p) & (a.i = b.i) & (a.len = b.len)
  | marktype, nulltype: RETURN TRUE
  ELSE RETURN a.p = b.p
  END
END SameKey;

(* where key (normalized) is, or the empty slot it would go in *)
PROCEDURE Slot(d: Dict; VAR key: Object): LONGINT;
  VAR h, cap: LONGINT;
BEGIN
  cap := LEN(d.keys^);
  h := Hash(key) MOD cap;
  WHILE d.used[h] & ~SameKey(d.keys[h], key) DO h := (h + 1) MOD cap END;
  RETURN h
END Slot;

PROCEDURE Get(d: Dict; VAR key: Object; VAR v: Object): BOOLEAN;
  VAR h: LONGINT;
BEGIN
  h := Slot(d, key);
  IF d.used[h] THEN v := d.vals[h]; RETURN TRUE ELSE RETURN FALSE END
END Get;

PROCEDURE Grow(d: Dict);
  VAR keys, vals: Objects; used: Bools; k, h, cap: LONGINT;
BEGIN
  keys := d.keys; vals := d.vals; used := d.used;
  cap := 2 * LEN(keys^);
  NEW(d.keys, cap); NEW(d.vals, cap); NEW(d.used, cap);
  FOR k := 0 TO cap - 1 DO d.used[k] := FALSE END;
  FOR k := 0 TO LEN(keys^) - 1 DO
    IF used[k] THEN
      h := Slot(d, keys[k]);
      d.used[h] := TRUE; d.keys[h] := keys[k]; d.vals[h] := vals[k]
    END
  END
END Grow;

(* VM: save and restore undo what was done to dictionaries in between,
   as PostScript's do, which an EPS file's definitions, and graphf's
   between its PRE's save and its POST's restore, rely on; strings and
   arrays changed in place are not restored, which nothing Lout writes
   relies on *)

(* the change about to be made to key in d, journaled if d is older
   than the save now in force *)
PROCEDURE Journal(d: Dict; VAR key: Object);
  VAR u: Undo; h: LONGINT;
BEGIN
  IF d.level < vmLevel THEN
    h := Slot(d, key);
    NEW(u); u.d := d; u.key := key; u.had := d.used[h];
    IF u.had THEN u.old := d.vals[h] END;
    u.next := journal; journal := u
  END
END Journal;

PROCEDURE ^ UndefRaw(d: Dict; VAR key: Object);

PROCEDURE PutRaw(d: Dict; VAR key: Object; VAR v: Object);
  VAR h: LONGINT;
BEGIN
  h := Slot(d, key);
  IF ~d.used[h] THEN
    IF 4 * (d.count + 1) > 3 * LEN(d.keys^) THEN Grow(d); h := Slot(d, key) END;
    d.used[h] := TRUE; d.keys[h] := key; INC(d.count);
    IF d.count > d.maxLength THEN d.maxLength := d.count END
  END;
  d.vals[h] := v
END PutRaw;

PROCEDURE Put(d: Dict; VAR key: Object; VAR v: Object);
BEGIN Journal(d, key); PutRaw(d, key, v)
END Put;

PROCEDURE UndefRaw(d: Dict; VAR key: Object);
  VAR h, k, cap: LONGINT; keys, vals: Objects;
BEGIN
  h := Slot(d, key);
  IF d.used[h] THEN
    (* the slots after it are put again, as open addressing needs *)
    d.used[h] := FALSE; DEC(d.count);
    cap := LEN(d.keys^); NEW(keys, cap); NEW(vals, cap);
    FOR k := 0 TO cap - 1 DO keys[k] := d.keys[k]; vals[k] := d.vals[k] END;
    h := (h + 1) MOD cap;
    WHILE d.used[h] DO
      d.used[h] := FALSE; k := Slot(d, keys[h]);
      d.used[k] := TRUE; d.keys[k] := keys[h]; d.vals[k] := vals[h];
      h := (h + 1) MOD cap
    END
  END
END UndefRaw;

PROCEDURE Undef(d: Dict; VAR key: Object);
BEGIN Journal(d, key); UndefRaw(d, key)
END Undef;

(* the journal undone back to mark, and the level made level *)
PROCEDURE UndoTo(mark: Undo; level: INTEGER);
  VAR u: Undo;
BEGIN
  WHILE (journal # NIL) & (journal # mark) DO
    u := journal; journal := u.next;
    IF u.had THEN PutRaw(u.d, u.key, u.old) ELSE UndefRaw(u.d, u.key) END
  END;
  vmLevel := level
END UndoTo;

(* Mark(): a save of the dictionaries alone, for a client; Release(m):
   what was done to them since m undone, as restore does *)
PROCEDURE Mark*(): Ref;
  VAR s: SaveBody;
BEGIN
  NEW(s); s.depth := -1; s.level := vmLevel; s.journal := journal;
  INC(vmLevel);
  RETURN s
END Mark;

PROCEDURE Release*(m: Ref);
  VAR s: SaveBody;
BEGIN
  s := m(SaveBody);
  IF s.level < vmLevel THEN UndoTo(s.journal, s.level) END
END Release;

(* Get and Put with a name given as text, for clients *)
PROCEDURE DictGet*(d: Dict; key: ARRAY OF CHAR; VAR v: Object): BOOLEAN;
  VAR k: Object;
BEGIN NameObj(Intern(key), k); RETURN Get(d, k, v)
END DictGet;

PROCEDURE DictPut*(d: Dict; key: ARRAY OF CHAR; VAR v: Object);
  VAR k: Object;
BEGIN NameObj(Intern(key), k); Put(d, k, v)
END DictPut;

PROCEDURE NameGet(d: Dict; n: Name; VAR v: Object): BOOLEAN;
  VAR k: Object;
BEGIN NameObj(n, k); RETURN Get(d, k, v)
END NameGet;

PROCEDURE NamePut(d: Dict; n: Name; VAR v: Object);
  VAR k: Object;
BEGIN NameObj(n, k); Put(d, k, v)
END NamePut;

(* key looked up in the dictionary stack, from its top *)
PROCEDURE Lookup(VAR key: Object; VAR v: Object): BOOLEAN;
  VAR k: INTEGER; nk: Object;
BEGIN
  IF key.type = nametype THEN nk := key; nk.x := FALSE
  ELSIF ~NormKey(key, nk) THEN errName := NIL; RETURN FALSE
  END;
  k := dsp - 1;
  WHILE k >= 0 DO
    IF Get(dstack[k], nk, v) THEN RETURN TRUE END;
    DEC(k)
  END;
  RETURN FALSE
END Lookup;

PROCEDURE Where(VAR key: Object): INTEGER;
  VAR k: INTEGER; v: Object;
BEGIN
  k := dsp - 1;
  WHILE (k >= 0) & ~Get(dstack[k], key, v) DO DEC(k) END;
  RETURN k
END Where;

(* name looked up as the program would, for clients *)
PROCEDURE Load*(name: ARRAY OF CHAR; VAR v: Object): BOOLEAN;
  VAR k: Object;
BEGIN NameObj(Intern(name), k); RETURN Lookup(k, v)
END Load;

(* name defined as v in userdict, for clients *)
PROCEDURE Define*(name: ARRAY OF CHAR; VAR v: Object);
BEGIN DictPut(userdict, name, v)
END Define;

(* ---------------------------------------------------------------- *)
(* The operand stack *)

PROCEDURE Push*(VAR o: Object);
BEGIN
  IF osp >= maxOperands THEN Error("stackoverflow")
  ELSE ostack[osp] := o; INC(osp)
  END
END Push;

PROCEDURE PushInt(i: HUGEINT);
  VAR o: Object;
BEGIN MakeNumber(i, o); Push(o)
END PushInt;

PROCEDURE PushReal(r: REAL);
  VAR o: Object;
BEGIN MakeReal(r, o); Push(o)
END PushReal;

PROCEDURE PushBool(b: BOOLEAN);
  VAR o: Object;
BEGIN MakeBool(b, o); Push(o)
END PushBool;

PROCEDURE PushNull;
  VAR o: Object;
BEGIN Clear(o, nulltype); Push(o)
END PushNull;

PROCEDURE Count*(): LONGINT;
BEGIN RETURN osp
END Count;

(* the operand k from the top (0 the top), for clients *)
PROCEDURE Peek*(k: LONGINT; VAR o: Object);
BEGIN ASSERT((k >= 0) & (k < osp)); o := ostack[osp - 1 - k]
END Peek;

PROCEDURE SetCount*(n: LONGINT);
BEGIN ASSERT((n >= 0) & (n <= osp)); osp := n
END SetCount;

(* the dictionary stack's depth, and the dictionaries above n taken off
   it, for a client whose text ended with some begun *)
PROCEDURE DictCount*(): INTEGER;
BEGIN RETURN dsp
END DictCount;

PROCEDURE SetDictCount*(n: INTEGER);
BEGIN ASSERT((n >= 2) & (n <= dsp)); WHILE dsp > n DO DEC(dsp); dstack[dsp] := NIL END
END SetDictCount;

PROCEDURE Args(n: LONGINT): BOOLEAN;
BEGIN
  IF osp < n THEN Error("stackunderflow"); RETURN FALSE ELSE RETURN TRUE END
END Args;

PROCEDURE PopAny(VAR o: Object): BOOLEAN;
BEGIN
  IF ~Args(1) THEN RETURN FALSE END;
  DEC(osp); o := ostack[osp]; RETURN TRUE
END PopAny;

PROCEDURE PopType(t: INTEGER; VAR o: Object): BOOLEAN;
BEGIN
  IF ~Args(1) THEN RETURN FALSE
  ELSIF ostack[osp - 1].type # t THEN Error("typecheck"); RETURN FALSE
  END;
  DEC(osp); o := ostack[osp]; RETURN TRUE
END PopType;

PROCEDURE PopNum(VAR r: REAL): BOOLEAN;
BEGIN
  IF ~Args(1) THEN RETURN FALSE
  ELSIF ~IsNum(ostack[osp - 1]) THEN Error("typecheck"); RETURN FALSE
  END;
  DEC(osp); r := Val(ostack[osp]); RETURN TRUE
END PopNum;

PROCEDURE PopNumObj(VAR o: Object): BOOLEAN;
BEGIN
  IF ~Args(1) THEN RETURN FALSE
  ELSIF ~IsNum(ostack[osp - 1]) THEN Error("typecheck"); RETURN FALSE
  END;
  DEC(osp); o := ostack[osp]; RETURN TRUE
END PopNumObj;

PROCEDURE PopInt(VAR i: LONGINT): BOOLEAN;
BEGIN
  IF ~Args(1) THEN RETURN FALSE
  ELSIF ostack[osp - 1].type # integertype THEN Error("typecheck"); RETURN FALSE
  END;
  DEC(osp); i := ostack[osp].i; RETURN TRUE
END PopInt;

PROCEDURE PopBool(VAR b: BOOLEAN): BOOLEAN;
  VAR o: Object;
BEGIN
  IF PopType(booleantype, o) THEN b := o.i # 0; RETURN TRUE ELSE RETURN FALSE END
END PopBool;

(* a procedure, for if, loop and their kin: an array or anything
   executable *)
PROCEDURE PopProc(VAR o: Object): BOOLEAN;
BEGIN
  IF ~Args(1) THEN RETURN FALSE
  ELSIF (ostack[osp - 1].type # arraytype) & ~ostack[osp - 1].x THEN
    Error("typecheck"); RETURN FALSE
  END;
  DEC(osp); o := ostack[osp]; RETURN TRUE
END PopProc;

PROCEDURE Pop2(VAR x, y: REAL): BOOLEAN;
BEGIN RETURN Args(2) & PopNum(y) & PopNum(x)
END Pop2;

(* ---------------------------------------------------------------- *)
(* Matrices: [a b c d e f], (x, y) to (ax + cy + e, bx + dy + f) *)

(* One operation each, its result rounded to a float. On 32-bit x86 an
   expression of several is the x87's, whose registers keep the partial
   results with more precision, as they keep a local variable's value:
   0 0 transformed by a matrix that moves it by 16840 and back came out
   0.001 there. These give, on every host, what float arithmetic gives
   with each result rounded, as SSE's and the C's is *)
PROCEDURE FAdd*(a, b: REAL): REAL;
BEGIN RETURN LoutLibc.Float(a + b)
END FAdd;

PROCEDURE FSub*(a, b: REAL): REAL;
BEGIN RETURN LoutLibc.Float(a - b)
END FSub;

PROCEDURE FMul*(a, b: REAL): REAL;
BEGIN RETURN LoutLibc.Float(a * b)
END FMul;

PROCEDURE FDiv*(a, b: REAL): REAL;
BEGIN RETURN LoutLibc.Float(a / b)
END FDiv;

PROCEDURE Identity*(VAR m: Matrix);
BEGIN m[0] := 1; m[1] := 0; m[2] := 0; m[3] := 1; m[4] := 0; m[5] := 0
END Identity;

(* r := a then b *)
PROCEDURE Concat*(VAR a, b, r: Matrix);
  VAR t: Matrix;
BEGIN
  t[0] := FAdd(FMul(a[0], b[0]), FMul(a[1], b[2]));
  t[1] := FAdd(FMul(a[0], b[1]), FMul(a[1], b[3]));
  t[2] := FAdd(FMul(a[2], b[0]), FMul(a[3], b[2]));
  t[3] := FAdd(FMul(a[2], b[1]), FMul(a[3], b[3]));
  t[4] := FAdd(FAdd(FMul(a[4], b[0]), FMul(a[5], b[2])), b[4]);
  t[5] := FAdd(FAdd(FMul(a[4], b[1]), FMul(a[5], b[3])), b[5]);
  r := t
END Concat;

(* In double, each operation rounded to one (LoutLibc.Double), as FAdd
   and the rest round to a float *)
PROCEDURE Invert*(VAR m, r: Matrix): BOOLEAN;
  VAR det, a, b, c, d, e, f: LONGREAL;

  PROCEDURE D(x: LONGREAL): LONGREAL;
  BEGIN RETURN LoutLibc.Double(x)
  END D;

  PROCEDURE F(x: LONGREAL): REAL;
  BEGIN RETURN LoutLibc.Float(SHORT(LoutLibc.Double(x)))
  END F;

BEGIN
  a := m[0]; b := m[1]; c := m[2]; d := m[3]; e := m[4]; f := m[5];
  det := D(D(a * d) - D(b * c));
  IF det = 0 THEN RETURN FALSE END;
  r[0] := F(d / det); r[1] := F(-b / det);
  r[2] := F(-c / det); r[3] := F(a / det);
  r[4] := F(D(D(c * f) - D(d * e)) / det);
  r[5] := F(D(D(b * e) - D(a * f)) / det);
  RETURN TRUE
END Invert;

PROCEDURE Apply*(VAR m: Matrix; x, y: REAL; VAR tx, ty: REAL);
BEGIN
  tx := FAdd(FAdd(FMul(m[0], x), FMul(m[2], y)), m[4]);
  ty := FAdd(FAdd(FMul(m[1], x), FMul(m[3], y)), m[5])
END Apply;

PROCEDURE ApplyD*(VAR m: Matrix; x, y: REAL; VAR tx, ty: REAL);
BEGIN
  tx := FAdd(FMul(m[0], x), FMul(m[2], y));
  ty := FAdd(FMul(m[1], x), FMul(m[3], y))
END ApplyD;

PROCEDURE SetM(VAR m: Matrix; a, b, c, d, e, f: REAL);
BEGIN m[0] := a; m[1] := b; m[2] := c; m[3] := d; m[4] := e; m[5] := f
END SetM;

(* an array of six numbers as a matrix *)
PROCEDURE GetMatrix(VAR o: Object; VAR m: Matrix): BOOLEAN;
  VAR k: INTEGER; e: Object;
BEGIN
  IF o.type # arraytype THEN Error("typecheck"); RETURN FALSE END;
  IF o.len # 6 THEN Error("rangecheck"); RETURN FALSE END;
  FOR k := 0 TO 5 DO
    Elem(o, k, e);
    IF ~IsNum(e) THEN Error("typecheck"); RETURN FALSE END;
    m[k] := Val(e)
  END;
  RETURN TRUE
END GetMatrix;

PROCEDURE PutMatrix(VAR o: Object; VAR m: Matrix);
  VAR k: INTEGER; e: Object;
BEGIN
  FOR k := 0 TO 5 DO MakeReal(m[k], e); SetElem(o, k, e) END
END PutMatrix;

PROCEDURE NewMatrix(VAR m: Matrix; VAR o: Object);
BEGIN MakeArray(6, o); PutMatrix(o, m)
END NewMatrix;

(* ---------------------------------------------------------------- *)
(* Execution *)

PROCEDURE ^ Execute(VAR o: Object);
PROCEDURE ^ Scan(VAR sc: Scanner; VAR o: Object; VAR eof: BOOLEAN);

(* the error of errName, from command: recorded in $error, the command
   pushed, and errordict's procedure for it run *)
PROCEDURE Raise(VAR command: Object);
  VAR n: Name; o, h: Object;
BEGIN
  n := errName; errName := NIL;
  MakeBool(TRUE, o); NamePut(errorInfo, nameNewerror, o);
  NameObj(n, o); NamePut(errorInfo, nameErrorname, o);
  IF osp < maxOperands THEN ostack[osp] := command; INC(osp) END;
  IF NameGet(errordict, n, h) THEN
    IF h.type = arraytype THEN h.x := TRUE END;
    Execute(h);
    errName := NIL
  ELSE
    NamePut(errorInfo, nameCommand, command); DEC(osp);
    unwind := stopping
  END
END Raise;

PROCEDURE CallOp(VAR o: Object);
  VAR save: LONGINT; outer: Object;
BEGIN
  save := osp; outer := cur; cur := o;
  ops[o.i].proc;
  cur := outer;
  IF errName # NIL THEN osp := save; Raise(o) END
END CallOp;

(* An executable array, its elements in turn *)
PROCEDURE RunProc(VAR o, command: Object);
  VAR k: LONGINT; a: Objects; e: Object;
BEGIN
  IF depth >= maxDepth THEN Error("execstackoverflow"); Raise(command); RETURN END;
  INC(depth);
  a := o.p(ArrayBody).a;
  k := 0;
  WHILE (k < o.len) & (unwind = none) DO
    e := a[o.i + k];
    IF e.x & (e.type # arraytype) THEN Execute(e)
    ELSE
      INC(steps); Push(e);
      IF errName # NIL THEN Raise(e) END
    END;
    INC(k)
  END;
  DEC(depth)
END RunProc;

(* The text of a string, token by token *)
PROCEDURE RunScanner(VAR sc: Scanner; VAR source: Object);
  VAR o: Object; eof: BOOLEAN;
BEGIN
  IF depth >= maxDepth THEN Error("execstackoverflow"); Raise(source); RETURN END;
  INC(depth);
  LOOP
    IF unwind # none THEN EXIT END;
    Scan(sc, o, eof);
    IF errName # NIL THEN Raise(source)
    ELSIF eof THEN EXIT
    ELSIF o.x & (o.type # arraytype) THEN Execute(o)
    ELSE
      INC(steps); Push(o);
      IF errName # NIL THEN Raise(o) END
    END
  END;
  DEC(depth)
END RunScanner;

PROCEDURE Execute(VAR o: Object);
  VAR v: Object; sc: Scanner;
BEGIN
  INC(steps);
  IF steps > maxSteps THEN Abort("too many steps (a loop without end?)"); RETURN END;
  IF ~o.x THEN Push(o)
  ELSE
    CASE o.type OF
    | nametype:
        IF Lookup(o, v) THEN
          IF v.x & (v.type = arraytype) THEN RunProc(v, o)
          ELSIF v.x THEN Execute(v)
          ELSE Push(v)
          END
        ELSE Error("undefined")
        END
    | operatortype: CallOp(o)
    | arraytype: RunProc(o, o)
    | stringtype:
        sc.s := o.p(StringBody).c; sc.pos := o.i; sc.end := o.i + o.len;
        sc.exprs := FALSE;
        RunScanner(sc, o)
    | nulltype:
    ELSE Push(o)
    END
  END;
  IF errName # NIL THEN Raise(o) END
END Execute;

(* ---------------------------------------------------------------- *)
(* The scanner *)

PROCEDURE IsSpace(c: CHAR): BOOLEAN;
BEGIN RETURN (c = " ") OR (c = 9X) OR (c = 0AX) OR (c = 0DX) OR (c = 0CX) OR (c = 0X)
END IsSpace;

PROCEDURE IsDelim(c: CHAR): BOOLEAN;
BEGIN
  RETURN IsSpace(c) OR (c = "(") OR (c = ")") OR (c = "<") OR (c = ">")
    OR (c = "[") OR (c = "]") OR (c = "{") OR (c = "}") OR (c = "/") OR (c = "%")
END IsDelim;

PROCEDURE Digit(c: CHAR; base: LONGINT): LONGINT;
  VAR d: LONGINT;
BEGIN
  IF (c >= "0") & (c <= "9") THEN d := ORD(c) - ORD("0")
  ELSIF (c >= "a") & (c <= "z") THEN d := ORD(c) - ORD("a") + 10
  ELSIF (c >= "A") & (c <= "Z") THEN d := ORD(c) - ORD("A") + 10
  ELSE d := 99
  END;
  IF d >= base THEN d := -1 END;
  RETURN d
END Digit;

(* tok as a number, if it is one *)
PROCEDURE Number(VAR tok: ARRAY OF CHAR; VAR o: Object): BOOLEAN;
  VAR k, start: LONGINT; v: HUGEINT; base: LONGINT; digits, real, over: BOOLEAN; r: REAL;
BEGIN
  k := 0;
  (* radix: base#digits, base 2 to 36 *)
  base := 0;
  WHILE (tok[k] >= "0") & (tok[k] <= "9") & (base < 100) DO
    base := 10 * base + ORD(tok[k]) - ORD("0"); INC(k)
  END;
  IF (k > 0) & (tok[k] = "#") & (base >= 2) & (base <= 36) THEN
    INC(k); start := k; v := 0; over := FALSE;
    WHILE (tok[k] # 0X) & (Digit(tok[k], base) >= 0) DO
      v := v * base + Digit(tok[k], base);
      IF v > 0FFFFFFFFH THEN over := TRUE; v := 0 END;
      INC(k)
    END;
    IF (tok[k] # 0X) OR (k = start) THEN RETURN FALSE END;
    IF over THEN MakeReal(0, o)  (* gs's limitcheck; never in Lout's *)
    ELSIF v > 7FFFFFFFH THEN MakeInt(SHORT(v - 100000000H), o)
    ELSE MakeInt(SHORT(v), o)
    END;
    RETURN TRUE
  END;
  k := 0;
  IF (tok[0] = "+") OR (tok[0] = "-") THEN INC(k) END;
  digits := FALSE; real := FALSE;
  WHILE (tok[k] >= "0") & (tok[k] <= "9") DO INC(k); digits := TRUE END;
  IF tok[k] = "." THEN
    real := TRUE; INC(k);
    WHILE (tok[k] >= "0") & (tok[k] <= "9") DO INC(k); digits := TRUE END
  END;
  IF ~digits THEN RETURN FALSE END;
  IF (tok[k] = "e") OR (tok[k] = "E") THEN
    real := TRUE; INC(k);
    IF (tok[k] = "+") OR (tok[k] = "-") THEN INC(k) END;
    IF ~((tok[k] >= "0") & (tok[k] <= "9")) THEN RETURN FALSE END;
    WHILE (tok[k] >= "0") & (tok[k] <= "9") DO INC(k) END
  END;
  IF tok[k] # 0X THEN RETURN FALSE END;
  IF ~real THEN
    (* an integer, or a real if it is too big for one *)
    k := 0; v := 0; over := FALSE;
    IF (tok[0] = "+") OR (tok[0] = "-") THEN INC(k) END;
    WHILE tok[k] # 0X DO
      IF v < 100000000000000H THEN v := 10 * v + ORD(tok[k]) - ORD("0") ELSE over := TRUE END;
      INC(k)
    END;
    IF tok[0] = "-" THEN v := -v END;
    IF ~over & (v >= -2147483648) & (v <= 2147483647) THEN MakeInt(SHORT(v), o); RETURN TRUE END
  END;
  (* the C library's conversion, which rounds correctly, as gs's does *)
  IF ~LoutLibc.ScanReal(tok, 0, r) THEN RETURN FALSE END;
  MakeReal(r, o);
  RETURN TRUE
END Number;

(* the string at sc.s[sc.pos], just after its "(" *)
PROCEDURE ScanString(VAR sc: Scanner; VAR o: Object);
  VAR b: LS.Buffer; depth, d: INTEGER; c: CHAR; code: INTEGER;
BEGIN
  LS.Clear(b); depth := 1;
  LOOP
    IF sc.pos >= sc.end THEN Error("syntaxerror"); RETURN END;
    c := sc.s[sc.pos]; INC(sc.pos);
    IF c = "\" THEN
      IF sc.pos >= sc.end THEN Error("syntaxerror"); RETURN END;
      c := sc.s[sc.pos]; INC(sc.pos);
      IF (c >= "0") & (c <= "7") THEN
        code := ORD(c) - ORD("0"); d := 1;
        WHILE (d < 3) & (sc.pos < sc.end) & (sc.s[sc.pos] >= "0") & (sc.s[sc.pos] <= "7") DO
          code := code * 8 + ORD(sc.s[sc.pos]) - ORD("0"); INC(sc.pos); INC(d)
        END;
        LS.Char(b, CHR(code MOD 256))
      ELSIF c = "n" THEN LS.Char(b, 0AX)
      ELSIF c = "r" THEN LS.Char(b, 0DX)
      ELSIF c = "t" THEN LS.Char(b, 9X)
      ELSIF c = "b" THEN LS.Char(b, 8X)
      ELSIF c = "f" THEN LS.Char(b, 0CX)
      ELSIF c = 0AX THEN  (* a line continued *)
      ELSIF c = 0DX THEN
        IF (sc.pos < sc.end) & (sc.s[sc.pos] = 0AX) THEN INC(sc.pos) END
      ELSE LS.Char(b, c)
      END
    ELSIF c = "(" THEN INC(depth); LS.Char(b, c)
    ELSIF c = ")" THEN
      DEC(depth);
      IF depth = 0 THEN EXIT END;
      LS.Char(b, c)
    ELSIF c = 0DX THEN  (* an end of line is a newline, whatever it is *)
      LS.Char(b, 0AX);
      IF (sc.pos < sc.end) & (sc.s[sc.pos] = 0AX) THEN INC(sc.pos) END
    ELSE LS.Char(b, c)
    END
  END;
  StringFrom(b.s^, o);
  (* StringFrom stops at a 0X: strings holding one are made otherwise *)
  IF o.len # b.len THEN
    MakeString(b.len, o);
    FOR d := 0 TO SHORT(b.len) - 1 DO o.p(StringBody).c[d] := b.s[d] END
  END
END ScanString;

PROCEDURE ScanHex(VAR sc: Scanner; VAR o: Object);
  VAR b: LS.Buffer; c: CHAR; v, d, n: LONGINT; k: LONGINT;
BEGIN
  LS.Clear(b); n := 0; v := 0;
  LOOP
    IF sc.pos >= sc.end THEN Error("syntaxerror"); RETURN END;
    c := sc.s[sc.pos]; INC(sc.pos);
    IF c = ">" THEN EXIT END;
    IF ~IsSpace(c) THEN
      d := Digit(c, 16);
      IF d < 0 THEN Error("syntaxerror"); RETURN END;
      v := 16 * v + d; INC(n);
      IF n = 2 THEN LS.Char(b, CHR(v)); v := 0; n := 0 END
    END
  END;
  IF n = 1 THEN LS.Char(b, CHR(16 * v)) END;
  MakeString(b.len, o);
  FOR k := 0 TO b.len - 1 DO o.p(StringBody).c[k] := b.s[k] END
END ScanHex;

PROCEDURE SkipBlank(VAR sc: Scanner);
BEGIN
  LOOP
    WHILE (sc.pos < sc.end) & IsSpace(sc.s[sc.pos]) DO INC(sc.pos) END;
    IF (sc.pos >= sc.end) OR (sc.s[sc.pos] # "%") THEN EXIT END;
    WHILE (sc.pos < sc.end) & (sc.s[sc.pos] # 0AX) & (sc.s[sc.pos] # 0DX) DO INC(sc.pos) END
  END
END SkipBlank;

(* The next token of sc, as an object: eof at the end *)
PROCEDURE Scan(VAR sc: Scanner; VAR o: Object; VAR eof: BOOLEAN);
  VAR c: CHAR; b: LS.Buffer; list: Objects; n, k: LONGINT; e: Object;
    immediate, literal, end: BOOLEAN; t: Objects; r: REAL; pos: LONGINT;
BEGIN
  eof := FALSE;
  SkipBlank(sc);
  IF sc.pos >= sc.end THEN eof := TRUE; RETURN END;
  c := sc.s[sc.pos]; INC(sc.pos);
  CASE c OF
  | "(": ScanString(sc, o)
  | "<":
      IF (sc.pos < sc.end) & (sc.s[sc.pos] = "<") THEN INC(sc.pos); MakeName("<<", TRUE, o)
      ELSIF (sc.pos < sc.end) & (sc.s[sc.pos] = "~") THEN Error("syntaxerror")
      ELSE ScanHex(sc, o)
      END
  | ">":
      IF (sc.pos < sc.end) & (sc.s[sc.pos] = ">") THEN INC(sc.pos); MakeName(">>", TRUE, o)
      ELSE Error("syntaxerror")
      END
  | "[": MakeName("[", TRUE, o)
  | "]": MakeName("]", TRUE, o)
  | "{":
      NEW(list, 16); n := 0;
      LOOP
        SkipBlank(sc);
        IF (sc.pos < sc.end) & (sc.s[sc.pos] = "}") THEN INC(sc.pos); EXIT END;
        Scan(sc, e, end);
        IF errName # NIL THEN RETURN END;
        IF end THEN Error("syntaxerror"); RETURN END;
        IF n = LEN(list^) THEN
          NEW(t, 2 * n); FOR k := 0 TO n - 1 DO t[k] := list[k] END; list := t
        END;
        list[n] := e; INC(n)
      END;
      MakeArray(n, o);
      FOR k := 0 TO n - 1 DO SetElem(o, k, list[k]) END;
      o.x := TRUE
  | "}", ")": Error("syntaxerror")
  ELSE
    DEC(sc.pos);
    IF sc.exprs & (expr # NIL) & (c = "_") & (sc.pos + 1 < sc.end)
        & (sc.s[sc.pos + 1] = "_") THEN
      pos := sc.pos; expr(sc.s^, pos, r); sc.pos := pos;
      MakeReal(r, o);
      RETURN
    END;
    literal := c = "/"; immediate := FALSE;
    IF literal THEN
      INC(sc.pos);
      IF (sc.pos < sc.end) & (sc.s[sc.pos] = "/") THEN immediate := TRUE; INC(sc.pos) END
    END;
    LS.Clear(b);
    WHILE (sc.pos < sc.end) & ~IsDelim(sc.s[sc.pos]) DO LS.Char(b, sc.s[sc.pos]); INC(sc.pos) END;
    IF immediate THEN
      MakeName(b.s^, FALSE, e);
      IF ~Lookup(e, o) THEN Error("undefined") END
    ELSIF literal THEN MakeName(b.s^, FALSE, o)
    ELSIF ~Number(b.s^, o) THEN MakeName(b.s^, TRUE, o)
    END
  END
END Scan;

(* ---------------------------------------------------------------- *)
(* Running text, for clients *)

(* Run(text, msg): the PostScript text run; ok, or failed (an error
   nothing caught) or aborted (too many steps), with why in msg *)
PROCEDURE RunChars(c: Chars; from, to: LONGINT; VAR msg: LS.Buffer): INTEGER;
  VAR sc: Scanner; src, o: Object; b: LS.Buffer; res: INTEGER;
BEGIN
  sc.s := c; sc.pos := from; sc.end := to; sc.exprs := TRUE;
  unwind := none; errName := NIL; steps := 0; depth := 0;
  StringFrom("--text--", src);
  RunScanner(sc, src);
  LS.Clear(msg);
  res := ok;
  IF unwind = aborting THEN res := aborted; LS.Append(msg, why.s^)
  ELSIF unwind = stopping THEN
    res := failed;
    IF NameGet(errorInfo, nameErrorname, o) & (o.type = nametype) THEN
      LS.Append(msg, o.p(Name).s^);
      IF NameGet(errorInfo, nameCommand, o) THEN
        LS.Append(msg, " in ");
        IF (o.type = nametype) OR (o.type = stringtype) THEN TextOf(o, b); LS.Append(msg, b.s^)
        ELSIF o.type = operatortype THEN LS.Append(msg, ops[o.i].name.s^)
        ELSE LS.Append(msg, "--nostringval--")
        END
      END
    ELSE LS.Append(msg, "stop")
    END;
    MakeBool(FALSE, o); NamePut(errorInfo, nameNewerror, o)
  ELSIF unwind = exiting THEN res := failed; LS.Append(msg, "invalidexit")
  END;
  unwind := none; errName := NIL;
  RETURN res
END RunChars;

PROCEDURE Run*(text: ARRAY OF CHAR; VAR msg: LS.Buffer): INTEGER;
  VAR c: Chars; n, k: LONGINT;
BEGIN
  n := LS.Length(text);
  NEW(c, n + 1);
  FOR k := 0 TO n - 1 DO c[k] := text[k] END;
  c[n] := 0X;
  RETURN RunChars(c, 0, n, msg)
END Run;

(* o executed, as exec would, for clients *)
PROCEDURE Exec*(VAR o: Object; VAR msg: LS.Buffer): INTEGER;
  VAR c: Chars;
BEGIN
  NEW(c, 1); c[0] := 0X;
  unwind := none; errName := NIL; steps := 0; depth := 0;
  Execute(o);
  RETURN RunChars(c, 0, 0, msg)  (* reports how it ended *)
END Exec;

(* SetLimit(n): a text is ended after n objects *)
PROCEDURE SetLimit*(n: LONGINT);
BEGIN maxSteps := n
END SetLimit;

PROCEDURE SetExpr*(e: ExprProc);
BEGIN expr := e
END SetExpr;

(* ---------------------------------------------------------------- *)
(* Operators: the stack *)

PROCEDURE OpPop;
  VAR o: Object;
BEGIN IF PopAny(o) THEN END
END OpPop;

PROCEDURE OpExch;
  VAR a, b: Object;
BEGIN IF Args(2) & PopAny(b) & PopAny(a) THEN Push(b); Push(a) END
END OpExch;

PROCEDURE OpDup;
BEGIN IF Args(1) THEN Push(ostack[osp - 1]) END
END OpDup;

PROCEDURE OpCopy;
  VAR n, k: LONGINT; a, b, e, v: Object; d, s: Dict; ca, cb: Chars;
BEGIN
  IF ~Args(1) THEN RETURN END;
  IF ostack[osp - 1].type = integertype THEN
    n := ostack[osp - 1].i;
    IF n < 0 THEN Error("rangecheck"); RETURN END;
    IF ~Args(n + 1) THEN RETURN END;
    IF osp - 1 + n > maxOperands THEN Error("stackoverflow"); RETURN END;
    DEC(osp);
    FOR k := 0 TO n - 1 DO ostack[osp + k] := ostack[osp - n + k] END;
    INC(osp, n)
  ELSIF ~Args(2) THEN
  ELSE
    b := ostack[osp - 1]; a := ostack[osp - 2];
    IF a.type # b.type THEN Error("typecheck"); RETURN END;
    CASE a.type OF
    | arraytype:
        IF a.len > b.len THEN Error("rangecheck"); RETURN END;
        IF (a.p = b.p) & (a.i < b.i) THEN
          FOR k := a.len - 1 TO 0 BY -1 DO Elem(a, k, e); SetElem(b, k, e) END
        ELSE
          FOR k := 0 TO a.len - 1 DO Elem(a, k, e); SetElem(b, k, e) END
        END;
        b.len := a.len
    | stringtype:
        IF a.len > b.len THEN Error("rangecheck"); RETURN END;
        ca := a.p(StringBody).c; cb := b.p(StringBody).c;
        IF (ca = cb) & (a.i < b.i) THEN
          FOR k := a.len - 1 TO 0 BY -1 DO cb[b.i + k] := ca[a.i + k] END
        ELSE
          FOR k := 0 TO a.len - 1 DO cb[b.i + k] := ca[a.i + k] END
        END;
        b.len := a.len
    | dicttype:
        s := a.p(Dict); d := b.p(Dict);
        FOR k := 0 TO LEN(s.keys^) - 1 DO
          IF s.used[k] THEN e := s.keys[k]; v := s.vals[k]; Put(d, e, v) END
        END
    ELSE Error("typecheck"); RETURN
    END;
    DEC(osp, 2); Push(b)
  END
END OpCopy;

PROCEDURE OpIndex;
  VAR n: LONGINT;
BEGIN
  IF PopInt(n) THEN
    IF (n < 0) OR (n >= osp) THEN Error("rangecheck") ELSE Push(ostack[osp - 1 - n]) END
  END
END OpIndex;

PROCEDURE OpRoll;
  VAR n, j, k: LONGINT; t: Objects;
BEGIN
  IF ~Args(2) THEN RETURN END;
  IF (ostack[osp - 1].type # integertype) OR (ostack[osp - 2].type # integertype) THEN
    Error("typecheck"); RETURN
  END;
  n := ostack[osp - 2].i; j := ostack[osp - 1].i;
  IF (n < 0) OR (n > osp - 2) THEN Error("rangecheck"); RETURN END;
  DEC(osp, 2);
  IF n = 0 THEN RETURN END;
  j := j MOD n;  (* Oberon's MOD is never negative *)
  IF j = 0 THEN RETURN END;
  NEW(t, n);
  FOR k := 0 TO n - 1 DO t[(k + j) MOD n] := ostack[osp - n + k] END;
  FOR k := 0 TO n - 1 DO ostack[osp - n + k] := t[k] END
END OpRoll;

PROCEDURE OpClear;
BEGIN osp := 0
END OpClear;

PROCEDURE OpCount;
BEGIN PushInt(osp)
END OpCount;

PROCEDURE OpMark;
  VAR o: Object;
BEGIN Clear(o, marktype); Push(o)
END OpMark;

PROCEDURE ToMark(): LONGINT;  (* the mark's index, or -1 *)
  VAR k: LONGINT;
BEGIN
  k := osp - 1;
  WHILE (k >= 0) & (ostack[k].type # marktype) DO DEC(k) END;
  RETURN k
END ToMark;

PROCEDURE OpClearToMark;
  VAR k: LONGINT;
BEGIN
  k := ToMark();
  IF k < 0 THEN Error("unmatchedmark") ELSE osp := k END
END OpClearToMark;

PROCEDURE OpCountToMark;
  VAR k: LONGINT;
BEGIN
  k := ToMark();
  IF k < 0 THEN Error("unmatchedmark") ELSE PushInt(osp - 1 - k) END
END OpCountToMark;

(* ] : an array of what is above the mark *)
PROCEDURE OpEndArray;
  VAR k, n, j: LONGINT; o: Object;
BEGIN
  k := ToMark();
  IF k < 0 THEN Error("unmatchedmark"); RETURN END;
  n := osp - 1 - k;
  MakeArray(n, o);
  FOR j := 0 TO n - 1 DO SetElem(o, j, ostack[k + 1 + j]) END;
  osp := k; Push(o)
END OpEndArray;

(* >> : a dictionary of the pairs above the mark *)
PROCEDURE OpEndDict;
  VAR k, n, j: LONGINT; d: Dict; o, key: Object;
BEGIN
  k := ToMark();
  IF k < 0 THEN Error("unmatchedmark"); RETURN END;
  n := osp - 1 - k;
  IF ODD(n) THEN Error("rangecheck"); RETURN END;
  d := NewDict(n DIV 2);
  j := k + 1;
  WHILE j < osp DO
    IF ~NormKey(ostack[j], key) THEN RETURN END;
    Put(d, key, ostack[j + 1]);
    INC(j, 2)
  END;
  osp := k; MakeDict(d, o); Push(o)
END OpEndDict;

(* ---------------------------------------------------------------- *)
(* Operators: arithmetic *)

PROCEDURE Arith(op: CHAR);
  VAR a, b, o: Object; x, y: REAL; i, j: HUGEINT;
BEGIN
  IF ~Args(2) THEN RETURN END;
  IF ~IsNum(ostack[osp - 1]) OR ~IsNum(ostack[osp - 2]) THEN Error("typecheck"); RETURN END;
  b := ostack[osp - 1]; a := ostack[osp - 2];
  IF (a.type = integertype) & (b.type = integertype) & (op # "/") THEN
    i := a.i; j := b.i;
    CASE op OF
    | "+": MakeNumber(i + j, o)
    | "-": MakeNumber(i - j, o)
    | "*": MakeNumber(i * j, o)
    END
  ELSE
    x := Val(a); y := Val(b);
    CASE op OF
    | "+": MakeReal(x + y, o)
    | "-": MakeReal(x - y, o)
    | "*": MakeReal(x * y, o)
    | "/":
        IF y = 0 THEN Error("undefinedresult"); RETURN END;
        MakeReal(x / y, o)
    END
  END;
  DEC(osp, 2); Push(o)
END Arith;

PROCEDURE OpAdd; BEGIN Arith("+") END OpAdd;
PROCEDURE OpSub; BEGIN Arith("-") END OpSub;
PROCEDURE OpMul; BEGIN Arith("*") END OpMul;
PROCEDURE OpDiv; BEGIN Arith("/") END OpDiv;

(* the C's / and %, which truncate *)
PROCEDURE IntDiv(VAR modulus: BOOLEAN);
  VAR i, j: LONGINT; a, b, q: HUGEINT;
BEGIN
  IF Args(2) & PopInt(j) & PopInt(i) THEN
    a := i; b := j;
    IF b = 0 THEN Error("undefinedresult"); RETURN END;
    q := ABS(a) DIV ABS(b);
    IF (a < 0) # (b < 0) THEN q := -q END;
    IF modulus THEN PushInt(a - q * b) ELSE PushInt(q) END
  END
END IntDiv;

PROCEDURE OpIdiv;
  VAR m: BOOLEAN;
BEGIN m := FALSE; IntDiv(m)
END OpIdiv;

PROCEDURE OpMod;
  VAR m: BOOLEAN;
BEGIN m := TRUE; IntDiv(m)
END OpMod;

PROCEDURE OpNeg;
  VAR o: Object; h: HUGEINT;
BEGIN
  IF PopNumObj(o) THEN
    IF o.type = integertype THEN h := o.i; PushInt(-h) ELSE PushReal(-o.r) END
  END
END OpNeg;

PROCEDURE OpAbs;
  VAR o: Object; h: HUGEINT;
BEGIN
  IF PopNumObj(o) THEN
    IF o.type = integertype THEN h := o.i; PushInt(ABS(h)) ELSE PushReal(ABS(o.r)) END
  END
END OpAbs;

(* floor, ceiling, round, truncate of a real; a float from 2^23 up is
   whole already *)
PROCEDURE Whole(how: CHAR);
  VAR o: Object; r, f: REAL;
BEGIN
  IF PopNumObj(o) THEN
    IF o.type = integertype THEN Push(o)
    ELSE
      r := o.r;
      IF ABS(r) < 8388608.0 THEN
        CASE how OF
        | "f": f := ENTIER(r)
        | "c": f := -ENTIER(-r)
        | "r": f := ENTIER(r + 0.5)
        | "t": IF r >= 0 THEN f := ENTIER(r) ELSE f := -ENTIER(-r) END
        END;
        r := f
      END;
      PushReal(r)
    END
  END
END Whole;

PROCEDURE OpFloor; BEGIN Whole("f") END OpFloor;
PROCEDURE OpCeiling; BEGIN Whole("c") END OpCeiling;
PROCEDURE OpRound; BEGIN Whole("r") END OpRound;
PROCEDURE OpTruncate; BEGIN Whole("t") END OpTruncate;

PROCEDURE OpSqrt;
  VAR x: REAL;
BEGIN
  IF PopNum(x) THEN
    IF x < 0 THEN Error("rangecheck") ELSE PushReal(LoutLibc.PsSqrt(x)) END
  END
END OpSqrt;

PROCEDURE OpSin;
  VAR x: REAL;
BEGIN IF PopNum(x) THEN PushReal(LoutLibc.PsSin(x)) END
END OpSin;

PROCEDURE OpCos;
  VAR x: REAL;
BEGIN IF PopNum(x) THEN PushReal(LoutLibc.PsCos(x)) END
END OpCos;

PROCEDURE OpAtan;
  VAR n, d: REAL;
BEGIN
  IF Pop2(n, d) THEN
    IF (n = 0) & (d = 0) THEN Error("undefinedresult") ELSE PushReal(LoutLibc.PsAtan(n, d)) END
  END
END OpAtan;

PROCEDURE OpExp;
  VAR b, e: REAL;
BEGIN
  IF Pop2(b, e) THEN
    IF (b = 0) & (e < 0) OR (b < 0) & (e # ENTIER(e)) THEN Error("undefinedresult")
    ELSE PushReal(LoutLibc.PsExp(b, e))
    END
  END
END OpExp;

PROCEDURE OpLn;
  VAR x: REAL;
BEGIN
  IF PopNum(x) THEN
    IF x <= 0 THEN Error("rangecheck") ELSE PushReal(LoutLibc.PsLn(x)) END
  END
END OpLn;

PROCEDURE OpLog;
  VAR x: REAL;
BEGIN
  IF PopNum(x) THEN
    IF x <= 0 THEN Error("rangecheck") ELSE PushReal(LoutLibc.PsLog(x)) END
  END
END OpLog;

(* ghostscript's rand: the minimal standard generator, from seed 1 *)
PROCEDURE OpRand;
BEGIN
  randSeed := 16807 * (randSeed MOD 127773) - 2836 * (randSeed DIV 127773);
  IF randSeed <= 0 THEN INC(randSeed, 7FFFFFFFH) END;
  PushInt(randSeed)
END OpRand;

PROCEDURE OpSrand;
  VAR i: LONGINT;
BEGIN
  IF PopInt(i) THEN
    i := i MOD 7FFFFFFFH; IF i = 0 THEN i := 1 END;
    randSeed := i
  END
END OpSrand;

PROCEDURE OpRrand;
BEGIN PushInt(randSeed)
END OpRrand;

(* ---------------------------------------------------------------- *)
(* Operators: relations, booleans and bits *)

PROCEDURE Equal(VAR a, b: Object): BOOLEAN;
  VAR k: LONGINT; sa, sb: LS.Buffer;
BEGIN
  IF IsNum(a) & IsNum(b) THEN
    IF (a.type = integertype) & (b.type = integertype) THEN RETURN a.i = b.i
    ELSE RETURN Val(a) = Val(b)
    END
  ELSIF ((a.type = stringtype) OR (a.type = nametype))
      & ((b.type = stringtype) OR (b.type = nametype)) THEN
    IF (a.type = nametype) & (b.type = nametype) THEN RETURN a.p = b.p END;
    TextOf(a, sa); TextOf(b, sb);
    IF sa.len # sb.len THEN RETURN FALSE END;
    FOR k := 0 TO sa.len - 1 DO IF sa.s[k] # sb.s[k] THEN RETURN FALSE END END;
    RETURN TRUE
  ELSIF a.type # b.type THEN RETURN FALSE
  ELSE RETURN SameKey(a, b)
  END
END Equal;

PROCEDURE OpEq;
  VAR a, b: Object;
BEGIN IF Args(2) & PopAny(b) & PopAny(a) THEN PushBool(Equal(a, b)) END
END OpEq;

PROCEDURE OpNe;
  VAR a, b: Object;
BEGIN IF Args(2) & PopAny(b) & PopAny(a) THEN PushBool(~Equal(a, b)) END
END OpNe;

(* -1, 0 or 1 *)
PROCEDURE Compare(): INTEGER;
  VAR a, b: Object; k, n: LONGINT; ca, cb: CHAR; x, y: REAL;
BEGIN
  IF ~Args(2) THEN RETURN 0 END;
  b := ostack[osp - 1]; a := ostack[osp - 2];
  IF IsNum(a) & IsNum(b) THEN
    DEC(osp, 2);
    IF (a.type = integertype) & (b.type = integertype) THEN
      IF a.i < b.i THEN RETURN -1 ELSIF a.i > b.i THEN RETURN 1 ELSE RETURN 0 END
    END;
    x := Val(a); y := Val(b);
    IF x < y THEN RETURN -1 ELSIF x > y THEN RETURN 1 ELSE RETURN 0 END
  ELSIF (a.type = stringtype) & (b.type = stringtype) THEN
    DEC(osp, 2);
    n := a.len; IF b.len < n THEN n := b.len END;
    FOR k := 0 TO n - 1 DO
      ca := Char(a, k); cb := Char(b, k);
      IF ca < cb THEN RETURN -1 ELSIF ca > cb THEN RETURN 1 END
    END;
    IF a.len < b.len THEN RETURN -1 ELSIF a.len > b.len THEN RETURN 1 ELSE RETURN 0 END
  ELSE Error("typecheck"); RETURN 0
  END
END Compare;

PROCEDURE OpGt; VAR c: INTEGER; BEGIN c := Compare(); IF errName = NIL THEN PushBool(c > 0) END END OpGt;
PROCEDURE OpGe; VAR c: INTEGER; BEGIN c := Compare(); IF errName = NIL THEN PushBool(c >= 0) END END OpGe;
PROCEDURE OpLt; VAR c: INTEGER; BEGIN c := Compare(); IF errName = NIL THEN PushBool(c < 0) END END OpLt;
PROCEDURE OpLe; VAR c: INTEGER; BEGIN c := Compare(); IF errName = NIL THEN PushBool(c <= 0) END END OpLe;

PROCEDURE Logic(op: CHAR);
  VAR a, b: Object; x, y, r: SET; k: INTEGER; v: HUGEINT;
BEGIN
  IF ~Args(2) THEN RETURN END;
  b := ostack[osp - 1]; a := ostack[osp - 2];
  IF (a.type = booleantype) & (b.type = booleantype) THEN
    DEC(osp, 2);
    CASE op OF
    | "&": PushBool((a.i # 0) & (b.i # 0))
    | "|": PushBool((a.i # 0) OR (b.i # 0))
    | "^": PushBool((a.i # 0) # (b.i # 0))
    END
  ELSIF (a.type = integertype) & (b.type = integertype) THEN
    DEC(osp, 2);
    (* bitwise, on the 32 bits, bit by bit so as not to depend on SET's size *)
    v := 0;
    FOR k := 31 TO 0 BY -1 DO
      x := {}; y := {};
      IF ODD(ASH(a.i, -k)) THEN x := {0} END;
      IF ODD(ASH(b.i, -k)) THEN y := {0} END;
      CASE op OF
      | "&": r := x * y
      | "|": r := x + y
      | "^": r := x / y
      END;
      v := 2 * v; IF r # {} THEN INC(v) END
    END;
    IF v > 7FFFFFFFH THEN v := v - 100000000H END;
    PushInt(v)
  ELSE Error("typecheck")
  END
END Logic;

PROCEDURE OpAnd; BEGIN Logic("&") END OpAnd;
PROCEDURE OpOr; BEGIN Logic("|") END OpOr;
PROCEDURE OpXor; BEGIN Logic("^") END OpXor;

PROCEDURE OpNot;
  VAR o: Object; v: HUGEINT;
BEGIN
  IF ~PopAny(o) THEN RETURN END;
  IF o.type = booleantype THEN PushBool(o.i = 0)
  ELSIF o.type = integertype THEN v := o.i; PushInt(-v - 1)
  ELSE Error("typecheck")
  END
END OpNot;

PROCEDURE OpBitshift;
  VAR i, s: LONGINT; v: HUGEINT;
BEGIN
  IF Args(2) & PopInt(s) & PopInt(i) THEN
    v := i;
    IF s >= 32 THEN v := 0
    ELSIF s <= -32 THEN IF i < 0 THEN v := -1 ELSE v := 0 END
    ELSE v := ASH(v, s) MOD 100000000H;
      IF v > 7FFFFFFFH THEN v := v - 100000000H END
    END;
    PushInt(v)
  END
END OpBitshift;

PROCEDURE OpTrue; BEGIN PushBool(TRUE) END OpTrue;
PROCEDURE OpFalse; BEGIN PushBool(FALSE) END OpFalse;
PROCEDURE OpNull; BEGIN PushNull END OpNull;

(* ---------------------------------------------------------------- *)
(* Operators: control *)

PROCEDURE OpExec;
  VAR o: Object;
BEGIN IF PopAny(o) THEN Execute(o) END
END OpExec;

PROCEDURE OpIf;
  VAR p: Object; b: BOOLEAN;
BEGIN
  IF Args(2) & PopProc(p) & PopBool(b) THEN
    IF b THEN Execute(p) END
  END
END OpIf;

PROCEDURE OpIfelse;
  VAR p, q: Object; b: BOOLEAN;
BEGIN
  IF Args(3) & PopProc(q) & PopProc(p) & PopBool(b) THEN
    IF b THEN Execute(p) ELSE Execute(q) END
  END
END OpIfelse;

(* after a loop's body: whether the loop goes on *)
PROCEDURE GoOn(): BOOLEAN;
BEGIN
  IF unwind = exiting THEN unwind := none; RETURN FALSE
  ELSE RETURN unwind = none
  END
END GoOn;

PROCEDURE OpFor;
  VAR p, a, b, c: Object; i, inc, lim: HUGEINT; x, dx, lx: REAL; o: Object;
BEGIN
  IF ~(Args(4) & PopProc(p) & PopNumObj(c) & PopNumObj(b) & PopNumObj(a)) THEN RETURN END;
  IF (a.type = integertype) & (b.type = integertype) & (c.type = integertype) THEN
    i := a.i; inc := b.i; lim := c.i;
    LOOP
      IF (inc >= 0) & (i > lim) OR (inc < 0) & (i < lim) THEN EXIT END;
      MakeInt(SHORT(i), o); Push(o);
      IF errName # NIL THEN EXIT END;
      Execute(p);
      IF ~GoOn() THEN EXIT END;
      i := i + inc;
      IF (i > 7FFFFFFFH) OR (i < -80000000H) THEN EXIT END
    END
  ELSE
    x := Val(a); dx := Val(b); lx := Val(c);
    LOOP
      IF (dx >= 0) & (x > lx) OR (dx < 0) & (x < lx) THEN EXIT END;
      MakeReal(x, o); Push(o);
      IF errName # NIL THEN EXIT END;
      Execute(p);
      IF ~GoOn() THEN EXIT END;
      x := LoutLibc.Float(x + dx)
    END
  END
END OpFor;

PROCEDURE OpRepeat;
  VAR p: Object; n: LONGINT;
BEGIN
  IF Args(2) & PopProc(p) & PopInt(n) THEN
    IF n < 0 THEN Error("rangecheck"); RETURN END;
    WHILE n > 0 DO
      Execute(p);
      IF ~GoOn() THEN RETURN END;
      DEC(n)
    END
  END
END OpRepeat;

PROCEDURE OpLoop;
  VAR p: Object;
BEGIN
  IF PopProc(p) THEN
    LOOP
      Execute(p);
      IF ~GoOn() THEN EXIT END
    END
  END
END OpLoop;

PROCEDURE OpExit;
BEGIN unwind := exiting
END OpExit;

PROCEDURE OpStop;
BEGIN unwind := stopping
END OpStop;

PROCEDURE OpStopped;
  VAR p: Object;
BEGIN
  IF PopAny(p) THEN
    Execute(p);
    IF unwind = stopping THEN unwind := none; PushBool(TRUE)
    ELSIF unwind = none THEN PushBool(FALSE)
    END
  END
END OpStopped;

(* errordict's procedure for each error: the command, which the error
   pushed, taken into $error, and stop *)
PROCEDURE OpErrorHandler;
  VAR o: Object;
BEGIN
  IF PopAny(o) THEN NamePut(errorInfo, nameCommand, o); unwind := stopping END
END OpErrorHandler;

PROCEDURE OpQuit;
BEGIN unwind := quitting
END OpQuit;

PROCEDURE OpForall;
  VAR p, o, e, k: Object; j: LONGINT; d: Dict; keys, vals: Objects;
    used: Bools; c: Chars;
BEGIN
  IF ~(Args(2) & PopProc(p) & PopAny(o)) THEN RETURN END;
  CASE o.type OF
  | arraytype:
      FOR j := 0 TO o.len - 1 DO
        Elem(o, j, e); Push(e);
        IF errName # NIL THEN RETURN END;
        Execute(p);
        IF ~GoOn() THEN RETURN END
      END
  | stringtype:
      c := o.p(StringBody).c;
      FOR j := 0 TO o.len - 1 DO
        PushInt(ORD(c[o.i + j]));
        IF errName # NIL THEN RETURN END;
        Execute(p);
        IF ~GoOn() THEN RETURN END
      END
  | dicttype:
      (* what it holds now: the procedure may change it *)
      d := o.p(Dict);
      NEW(keys, LEN(d.keys^)); NEW(vals, LEN(d.keys^)); NEW(used, LEN(d.keys^));
      FOR j := 0 TO LEN(d.keys^) - 1 DO
        used[j] := d.used[j]; keys[j] := d.keys[j]; vals[j] := d.vals[j]
      END;
      FOR j := 0 TO LEN(keys^) - 1 DO
        IF used[j] THEN
          k := keys[j]; Push(k); Push(vals[j]);
          IF errName # NIL THEN RETURN END;
          Execute(p);
          IF ~GoOn() THEN RETURN END
        END
      END
  ELSE Error("typecheck")
  END
END OpForall;

(* ---------------------------------------------------------------- *)
(* Operators: dictionaries *)

PROCEDURE OpDict;
  VAR n: LONGINT; o: Object;
BEGIN
  IF PopInt(n) THEN
    IF n < 0 THEN Error("rangecheck") ELSE MakeDict(NewDict(n), o); Push(o) END
  END
END OpDict;

PROCEDURE OpBegin;
  VAR o: Object;
BEGIN
  IF ~Args(1) THEN RETURN END;
  IF ostack[osp - 1].type # dicttype THEN Error("typecheck")
  ELSIF dsp >= maxDicts THEN Error("dictstackoverflow")
  ELSIF PopAny(o) THEN dstack[dsp] := o.p(Dict); INC(dsp)
  END
END OpBegin;

PROCEDURE OpEnd;
BEGIN
  IF dsp <= 2 THEN Error("dictstackunderflow") ELSE DEC(dsp); dstack[dsp] := NIL END
END OpEnd;

PROCEDURE OpDef;
  VAR k, v, key: Object;
BEGIN
  IF Args(2) & NormKey(ostack[osp - 2], key) & PopAny(v) & PopAny(k) THEN
    Put(dstack[dsp - 1], key, v)
  END
END OpDef;

PROCEDURE OpLoad;
  VAR k, v: Object;
BEGIN
  IF PopAny(k) THEN
    IF Lookup(k, v) THEN Push(v) ELSIF errName = NIL THEN Error("undefined") END
  END
END OpLoad;

PROCEDURE OpStore;
  VAR k, v, key: Object; w: INTEGER;
BEGIN
  IF Args(2) & NormKey(ostack[osp - 2], key) & PopAny(v) & PopAny(k) THEN
    w := Where(key);
    IF w < 0 THEN w := dsp - 1 END;
    Put(dstack[w], key, v)
  END
END OpStore;

PROCEDURE OpWhere;
  VAR k, key, o: Object; w: INTEGER;
BEGIN
  IF Args(1) & NormKey(ostack[osp - 1], key) & PopAny(k) THEN
    w := Where(key);
    IF w < 0 THEN PushBool(FALSE)
    ELSE MakeDict(dstack[w], o); Push(o); PushBool(TRUE)
    END
  END
END OpWhere;

PROCEDURE OpKnown;
  VAR d, k, key, v: Object;
BEGIN
  IF Args(2) & NormKey(ostack[osp - 1], key) & PopAny(k) & PopType(dicttype, d) THEN
    PushBool(Get(d.p(Dict), key, v))
  END
END OpKnown;

PROCEDURE OpUndef;
  VAR d, k, key: Object;
BEGIN
  IF Args(2) & NormKey(ostack[osp - 1], key) & PopAny(k) & PopType(dicttype, d) THEN
    Undef(d.p(Dict), key)
  END
END OpUndef;

PROCEDURE OpCurrentDict;
  VAR o: Object;
BEGIN MakeDict(dstack[dsp - 1], o); Push(o)
END OpCurrentDict;

PROCEDURE OpCountDictStack;
BEGIN PushInt(dsp)
END OpCountDictStack;

PROCEDURE OpDictStack;
  VAR a, o: Object; k: INTEGER;
BEGIN
  IF PopType(arraytype, a) THEN
    IF a.len < dsp THEN Error("rangecheck"); RETURN END;
    FOR k := 0 TO dsp - 1 DO MakeDict(dstack[k], o); SetElem(a, k, o) END;
    a.len := dsp; Push(a)
  END
END OpDictStack;

PROCEDURE OpClearDictStack;
BEGIN WHILE dsp > 2 DO DEC(dsp); dstack[dsp] := NIL END
END OpClearDictStack;

PROCEDURE OpMaxLength;
  VAR d: Object;
BEGIN IF PopType(dicttype, d) THEN PushInt(d.p(Dict).maxLength) END
END OpMaxLength;

PROCEDURE PushDict(d: Dict);
  VAR o: Object;
BEGIN MakeDict(d, o); Push(o)
END PushDict;

PROCEDURE OpSystemDict; BEGIN PushDict(systemdict) END OpSystemDict;
PROCEDURE OpUserDict; BEGIN PushDict(userdict) END OpUserDict;
PROCEDURE OpErrorDict; BEGIN PushDict(errordict) END OpErrorDict;
PROCEDURE OpErrorInfo; BEGIN PushDict(errorInfo) END OpErrorInfo;
PROCEDURE OpFontDirectory; BEGIN PushDict(fontDirectory) END OpFontDirectory;
PROCEDURE OpStatusDict; BEGIN PushDict(statusdict) END OpStatusDict;

(* ---------------------------------------------------------------- *)
(* Operators: arrays, strings and their kin *)

PROCEDURE OpArray;
  VAR n: LONGINT; o: Object;
BEGIN
  IF PopInt(n) THEN
    IF n < 0 THEN Error("rangecheck") ELSE MakeArray(n, o); Push(o) END
  END
END OpArray;

PROCEDURE OpString;
  VAR n: LONGINT; o: Object;
BEGIN
  IF PopInt(n) THEN
    IF n < 0 THEN Error("rangecheck") ELSE MakeString(n, o); Push(o) END
  END
END OpString;

PROCEDURE OpLength;
  VAR o: Object;
BEGIN
  IF ~PopAny(o) THEN RETURN END;
  CASE o.type OF
  | arraytype, stringtype: PushInt(o.len)
  | dicttype: PushInt(o.p(Dict).count)
  | nametype: PushInt(LS.Length(o.p(Name).s^))
  ELSE Error("typecheck")
  END
END OpLength;

PROCEDURE OpGet;
  VAR o, k, v, key: Object;
BEGIN
  IF ~Args(2) THEN RETURN END;
  o := ostack[osp - 2]; k := ostack[osp - 1];
  CASE o.type OF
  | arraytype, stringtype:
      IF k.type # integertype THEN Error("typecheck"); RETURN END;
      IF (k.i < 0) OR (k.i >= o.len) THEN Error("rangecheck"); RETURN END;
      DEC(osp, 2);
      IF o.type = arraytype THEN Elem(o, k.i, v); Push(v)
      ELSE PushInt(ORD(Char(o, k.i)))
      END
  | dicttype:
      IF ~NormKey(k, key) THEN RETURN END;
      IF ~Get(o.p(Dict), key, v) THEN Error("undefined"); RETURN END;
      DEC(osp, 2); Push(v)
  ELSE Error("typecheck")
  END
END OpGet;

PROCEDURE OpPut;
  VAR o, k, v, key: Object;
BEGIN
  IF ~Args(3) THEN RETURN END;
  o := ostack[osp - 3]; k := ostack[osp - 2]; v := ostack[osp - 1];
  CASE o.type OF
  | arraytype, stringtype:
      IF k.type # integertype THEN Error("typecheck"); RETURN END;
      IF (k.i < 0) OR (k.i >= o.len) THEN Error("rangecheck"); RETURN END;
      IF o.type = arraytype THEN SetElem(o, k.i, v)
      ELSIF v.type # integertype THEN Error("typecheck"); RETURN
      ELSE o.p(StringBody).c[o.i + k.i] := CHR(v.i MOD 256)
      END
  | dicttype:
      IF ~NormKey(k, key) THEN RETURN END;
      Put(o.p(Dict), key, v)
  ELSE Error("typecheck"); RETURN
  END;
  DEC(osp, 3)
END OpPut;

PROCEDURE OpGetInterval;
  VAR o: Object; i, n: LONGINT;
BEGIN
  IF ~(Args(3) & PopInt(n) & PopInt(i) & PopAny(o)) THEN RETURN END;
  IF (o.type # arraytype) & (o.type # stringtype) THEN Error("typecheck"); RETURN END;
  IF (i < 0) OR (n < 0) OR (i + n > o.len) THEN Error("rangecheck"); RETURN END;
  o.i := o.i + i; o.len := n; Push(o)
END OpGetInterval;

PROCEDURE OpPutInterval;
  VAR o, s, e: Object; i, k: LONGINT;
BEGIN
  IF ~(Args(3) & PopAny(s) & PopInt(i) & PopAny(o)) THEN RETURN END;
  IF (o.type # s.type) OR (o.type # arraytype) & (o.type # stringtype) THEN
    Error("typecheck"); RETURN
  END;
  IF (i < 0) OR (i + s.len > o.len) THEN Error("rangecheck"); RETURN END;
  IF o.type = arraytype THEN
    FOR k := 0 TO s.len - 1 DO Elem(s, k, e); SetElem(o, i + k, e) END
  ELSE
    FOR k := 0 TO s.len - 1 DO o.p(StringBody).c[o.i + i + k] := Char(s, k) END
  END
END OpPutInterval;

PROCEDURE OpAload;
  VAR a, e: Object; k: LONGINT;
BEGIN
  IF ~PopType(arraytype, a) THEN RETURN END;
  IF osp + a.len + 1 > maxOperands THEN Error("stackoverflow"); RETURN END;
  FOR k := 0 TO a.len - 1 DO Elem(a, k, e); Push(e) END;
  Push(a)
END OpAload;

PROCEDURE OpAstore;
  VAR a: Object; k: LONGINT;
BEGIN
  IF ~PopType(arraytype, a) THEN RETURN END;
  IF ~Args(a.len) THEN RETURN END;
  FOR k := 0 TO a.len - 1 DO SetElem(a, k, ostack[osp - a.len + k]) END;
  DEC(osp, a.len); Push(a)
END OpAstore;

(* string seek search: post match pre true, or string false *)
PROCEDURE Search(anchored: BOOLEAN);
  VAR s, t, post, match, pre: Object; k, j: LONGINT; found: BOOLEAN;
BEGIN
  IF ~(Args(2) & PopType(stringtype, t) & PopType(stringtype, s)) THEN RETURN END;
  found := FALSE; k := 0;
  WHILE ~found & (k + t.len <= s.len) & (~anchored OR (k = 0)) DO
    j := 0;
    WHILE (j < t.len) & (Char(s, k + j) = Char(t, j)) DO INC(j) END;
    IF j = t.len THEN found := TRUE ELSE INC(k) END
  END;
  IF found THEN
    post := s; post.i := s.i + k + t.len; post.len := s.len - k - t.len;
    match := s; match.i := s.i + k; match.len := t.len;
    pre := s; pre.len := k;
    Push(post); Push(match);
    IF ~anchored THEN Push(pre) END;
    PushBool(TRUE)
  ELSE Push(s); PushBool(FALSE)
  END
END Search;

PROCEDURE OpSearch; BEGIN Search(FALSE) END OpSearch;
PROCEDURE OpAnchorSearch; BEGIN Search(TRUE) END OpAnchorSearch;

(* ---------------------------------------------------------------- *)
(* Operators: types and conversions *)

PROCEDURE TypeName(t: INTEGER; VAR s: ARRAY OF CHAR);
BEGIN
  CASE t OF
  | nulltype: COPY("nulltype", s)
  | integertype: COPY("integertype", s)
  | realtype: COPY("realtype", s)
  | booleantype: COPY("booleantype", s)
  | nametype: COPY("nametype", s)
  | stringtype: COPY("stringtype", s)
  | arraytype: COPY("arraytype", s)
  | dicttype: COPY("dicttype", s)
  | marktype: COPY("marktype", s)
  | operatortype: COPY("operatortype", s)
  | fonttype: COPY("fonttype", s)
  | savetype: COPY("savetype", s)
  ELSE COPY("nulltype", s)
  END
END TypeName;

PROCEDURE OpType;
  VAR o, n: Object; s: ARRAY 16 OF CHAR;
BEGIN
  IF PopAny(o) THEN TypeName(o.type, s); MakeName(s, TRUE, n); Push(n) END
END OpType;

PROCEDURE OpXcheck;
  VAR o: Object;
BEGIN IF PopAny(o) THEN PushBool(o.x) END
END OpXcheck;

PROCEDURE OpCvx;
  VAR o: Object;
BEGIN IF PopAny(o) THEN o.x := TRUE; Push(o) END
END OpCvx;

PROCEDURE OpCvlit;
  VAR o: Object;
BEGIN IF PopAny(o) THEN o.x := FALSE; Push(o) END
END OpCvlit;

PROCEDURE OpCvn;
  VAR o, n: Object; b: LS.Buffer;
BEGIN
  IF PopType(stringtype, o) THEN
    TextOf(o, b); NameObj(Intern(b.s^), n); n.x := o.x; Push(n)
  END
END OpCvn;

(* a string's number, as the scanner would read it *)
PROCEDURE StringNumber(VAR s: Object; VAR o: Object): BOOLEAN;
  VAR b: LS.Buffer; k, j: LONGINT;
BEGIN
  TextOf(s, b);
  k := 0; WHILE (k < b.len) & IsSpace(b.s[k]) DO INC(k) END;
  j := b.len; WHILE (j > k) & IsSpace(b.s[j - 1]) DO DEC(j) END;
  b.s[j] := 0X;
  IF k > 0 THEN
    j := 0; WHILE b.s[k + j] # 0X DO b.s[j] := b.s[k + j]; INC(j) END; b.s[j] := 0X
  END;
  RETURN Number(b.s^, o)
END StringNumber;

PROCEDURE OpCvi;
  VAR o, n: Object; r: REAL;
BEGIN
  IF ~PopAny(o) THEN RETURN END;
  IF o.type = stringtype THEN
    IF ~StringNumber(o, n) THEN Error("syntaxerror"); RETURN END;
    o := n
  END;
  IF o.type = integertype THEN Push(o)
  ELSIF o.type = realtype THEN
    r := o.r;
    IF (r >= 2147483648.0) OR (r < -2147483648.0) OR (r # r) THEN Error("rangecheck")
    ELSIF r >= 0 THEN PushInt(ENTIER(r))
    ELSE PushInt(-ENTIER(-r))
    END
  ELSE Error("typecheck")
  END
END OpCvi;

PROCEDURE OpCvr;
  VAR o, n: Object;
BEGIN
  IF ~PopAny(o) THEN RETURN END;
  IF o.type = stringtype THEN
    IF ~StringNumber(o, n) THEN Error("syntaxerror"); RETURN END;
    o := n
  END;
  IF IsNum(o) THEN PushReal(Val(o)) ELSE Error("typecheck") END
END OpCvr;

(* o as cvs writes it *)
PROCEDURE CvsText(VAR o: Object; VAR b: LS.Buffer);
  VAR s: ARRAY 40 OF CHAR;
BEGIN
  LS.Clear(b);
  CASE o.type OF
  | integertype: LS.Int(b, o.i)
  | realtype: LoutLibc.PsReal(o.r, s); LS.Append(b, s)
  | booleantype: IF o.i # 0 THEN LS.Append(b, "true") ELSE LS.Append(b, "false") END
  | nametype, stringtype: TextOf(o, b)
  | operatortype: LS.Append(b, ops[o.i].name.s^)
  ELSE LS.Append(b, "--nostringval--")
  END
END CvsText;

PROCEDURE OpCvs;
  VAR o, s: Object; b: LS.Buffer; k: LONGINT;
BEGIN
  IF ~(Args(2) & PopType(stringtype, s) & PopAny(o)) THEN RETURN END;
  CvsText(o, b);
  IF b.len > s.len THEN Error("rangecheck"); RETURN END;
  FOR k := 0 TO b.len - 1 DO s.p(StringBody).c[s.i + k] := b.s[k] END;
  s.len := b.len; Push(s)
END OpCvs;

(* num radix string cvrs *)
PROCEDURE OpCvrs;
  VAR o, s: Object; radix, k, n: LONGINT; v: HUGEINT; b: LS.Buffer; d: ARRAY 40 OF CHAR;
BEGIN
  IF ~(Args(3) & PopType(stringtype, s) & PopInt(radix) & PopNumObj(o)) THEN RETURN END;
  IF (radix < 2) OR (radix > 36) THEN Error("rangecheck"); RETURN END;
  IF radix = 10 THEN CvsText(o, b)
  ELSE
    IF o.type = realtype THEN
      IF o.r >= 0 THEN v := ENTIER(o.r) ELSE v := -ENTIER(-o.r) END
    ELSE v := o.i
    END;
    v := v MOD 100000000H;  (* as an unsigned 32-bit number *)
    n := 0;
    REPEAT
      k := SHORT(v MOD radix);
      IF k < 10 THEN d[n] := CHR(ORD("0") + k) ELSE d[n] := CHR(ORD("A") + k - 10) END;
      v := v DIV radix; INC(n)
    UNTIL v = 0;
    LS.Clear(b);
    WHILE n > 0 DO DEC(n); LS.Char(b, d[n]) END
  END;
  IF b.len > s.len THEN Error("rangecheck"); RETURN END;
  FOR k := 0 TO b.len - 1 DO s.p(StringBody).c[s.i + k] := b.s[k] END;
  s.len := b.len; Push(s)
END OpCvrs;

(* bind: each executable name that is an operator replaced by it, in
   the procedure and the procedures within it *)
PROCEDURE Bind(VAR p: Object; level: INTEGER);
  VAR k: LONGINT; e, v: Object;
BEGIN
  IF level > 50 THEN RETURN END;
  FOR k := 0 TO p.len - 1 DO
    Elem(p, k, e);
    IF e.x & (e.type = nametype) THEN
      IF Lookup(e, v) & (v.type = operatortype) THEN SetElem(p, k, v) END
    ELSIF e.x & (e.type = arraytype) THEN Bind(e, level + 1)
    END
  END
END Bind;

PROCEDURE OpBind;
  VAR p: Object;
BEGIN
  IF ~Args(1) THEN RETURN END;
  p := ostack[osp - 1];
  IF p.type # arraytype THEN Error("typecheck") ELSE Bind(p, 0) END
END OpBind;

(* access: everything may be read and written here *)
PROCEDURE OpAccess;
BEGIN IF Args(1) THEN END
END OpAccess;

PROCEDURE OpCheckAccess;
  VAR o: Object;
BEGIN IF PopAny(o) THEN PushBool(TRUE) END
END OpCheckAccess;

(* ---------------------------------------------------------------- *)
(* Operators: what Lout's PostScript asks of the interpreter itself *)

PROCEDURE OpLanguageLevel; BEGIN PushInt(2) END OpLanguageLevel;

PROCEDURE OpVersion;
  VAR o: Object;
BEGIN StringFrom("3010", o); Push(o)
END OpVersion;

PROCEDURE OpZero; BEGIN PushInt(0) END OpZero;
PROCEDURE OpFalseResult; BEGIN PushBool(FALSE) END OpFalseResult;

PROCEDURE OpPopBool;
  VAR b: BOOLEAN;
BEGIN IF PopBool(b) THEN END
END OpPopBool;

PROCEDURE OpNothing;
END OpNothing;

PROCEDURE OpVmStatus;
BEGIN PushInt(0); PushInt(0); PushInt(10000000)
END OpVmStatus;

PROCEDURE OpCurrentSystemParams;
  VAR d: Dict; o: Object;
BEGIN
  d := NewDict(4); MakeInt(100000, o); DictPut(d, "MaxFormCache", o);
  PushDict(d)
END OpCurrentSystemParams;

PROCEDURE OpSetUserParams;
  VAR o: Object;
BEGIN IF PopType(dicttype, o) THEN END
END OpSetUserParams;

(* ---------------------------------------------------------------- *)
(* The graphics state *)

PROCEDURE NewPath(): Path;
  VAR p: Path;
BEGIN NEW(p); p.n := 0; NEW(p.e, 16); p.shared := FALSE; RETURN p
END NewPath;

(* the path, as it may be changed *)
PROCEDURE OwnPath;
  VAR p: Path; k: LONGINT;
BEGIN
  IF gs.path.shared THEN
    NEW(p); p.n := gs.path.n; NEW(p.e, LEN(gs.path.e^)); p.shared := FALSE;
    FOR k := 0 TO p.n - 1 DO p.e[k] := gs.path.e[k] END;
    gs.path := p
  END
END OwnPath;

PROCEDURE Add(kind: INTEGER; x, y: REAL; t: Text);
  VAR e: Elements; k: LONGINT; p: Path;
BEGIN
  OwnPath; p := gs.path;
  IF p.n = LEN(p.e^) THEN
    NEW(e, 2 * p.n); FOR k := 0 TO p.n - 1 DO e[k] := p.e[k] END; p.e := e
  END;
  p.e[p.n].kind := kind; p.e[p.n].x := x; p.e[p.n].y := y; p.e[p.n].t := t;
  INC(p.n)
END Add;

PROCEDURE ClearPath;
BEGIN
  IF gs.path.shared OR (gs.path.n > 0) THEN gs.path := NewPath() END;
  gs.hasPoint := FALSE
END ClearPath;

PROCEDURE InitState(g: GState);
BEGIN
  g.ctm := defaultMatrix;
  g.path := NewPath(); g.hasPoint := FALSE;
  g.lineWidth := 1; g.miterLimit := 10; g.dashOffset := 0; g.flat := 1;
  g.lineCap := 0; g.lineJoin := 0;
  MakeArray(0, g.dash);
  g.space := gray; g.base := -1; g.nColour := 1; g.colour[0] := 0;
  MakeNull(g.pat); MakeName("DeviceGray", FALSE, g.spaceObj);
  MakeNull(g.font);
  g.strokeAdjust := FALSE; g.overprint := FALSE
END InitState;

PROCEDURE GSave*;
  VAR g: GState;
BEGIN
  NEW(g); g^ := gs^; g.saved := gs; g.depth := gs.depth + 1;
  gs.path.shared := TRUE;
  gs := g;
  dev.GSave
END GSave;

PROCEDURE GRestore*;
BEGIN
  IF gs.saved # NIL THEN gs := gs.saved; dev.GRestore END
END GRestore;

PROCEDURE OpGsave; BEGIN GSave END OpGsave;
PROCEDURE OpGrestore; BEGIN GRestore END OpGrestore;

PROCEDURE OpGrestoreAll;
BEGIN WHILE gs.saved # NIL DO GRestore END
END OpGrestoreAll;

PROCEDURE OpSave;
  VAR s: SaveBody; o: Object;
BEGIN
  GSave;
  NEW(s); s.depth := gs.depth; s.level := vmLevel; s.journal := journal;
  INC(vmLevel);
  Clear(o, savetype); o.p := s; Push(o)
END OpSave;

PROCEDURE OpRestore;
  VAR o: Object; d: INTEGER; s: SaveBody;
BEGIN
  IF PopType(savetype, o) THEN
    s := o.p(SaveBody); d := s.depth;
    IF (d > gs.depth) OR (s.level >= vmLevel) THEN Error("invalidrestore"); RETURN END;
    WHILE gs.depth >= d DO GRestore END;
    UndoTo(s.journal, s.level)
  END
END OpRestore;

PROCEDURE OpInitGraphics;
BEGIN InitState(gs)
END OpInitGraphics;

(* the device's matrix and state at the start of a drawing, for clients *)
PROCEDURE SetDefault*(VAR m: Matrix);
BEGIN defaultMatrix := m; gs.ctm := m
END SetDefault;

PROCEDURE SetCTM*(VAR m: Matrix);
BEGIN gs.ctm := m
END SetCTM;

(* NewState(m): a graphics state of its own for a client's drawing,
   PostScript's initial one but for its CTM, m, with nothing saved
   below it, so that the drawing's grestores stop at it; the device is
   not told. SetState(g): g the current state again, as PS.gs was *)
PROCEDURE NewState*(VAR m: Matrix);
BEGIN NEW(gs); InitState(gs); gs.ctm := m; gs.depth := 0; gs.saved := NIL
END NewState;

PROCEDURE SetState*(g: GState);
BEGIN gs := g
END SetState;

(* Line state *)

PROCEDURE OpSetLineWidth;
  VAR r: REAL;
BEGIN IF PopNum(r) THEN gs.lineWidth := ABS(r) END
END OpSetLineWidth;

PROCEDURE OpCurrentLineWidth; BEGIN PushReal(gs.lineWidth) END OpCurrentLineWidth;

PROCEDURE OpSetLineCap;
  VAR i: LONGINT;
BEGIN
  IF PopInt(i) THEN
    IF (i < 0) OR (i > 2) THEN Error("rangecheck") ELSE gs.lineCap := SHORT(i) END
  END
END OpSetLineCap;

PROCEDURE OpCurrentLineCap; BEGIN PushInt(gs.lineCap) END OpCurrentLineCap;

PROCEDURE OpSetLineJoin;
  VAR i: LONGINT;
BEGIN
  IF PopInt(i) THEN
    IF (i < 0) OR (i > 2) THEN Error("rangecheck") ELSE gs.lineJoin := SHORT(i) END
  END
END OpSetLineJoin;

PROCEDURE OpCurrentLineJoin; BEGIN PushInt(gs.lineJoin) END OpCurrentLineJoin;

PROCEDURE OpSetMiterLimit;
  VAR r: REAL;
BEGIN
  IF PopNum(r) THEN
    IF r < 1 THEN Error("rangecheck") ELSE gs.miterLimit := r END
  END
END OpSetMiterLimit;

PROCEDURE OpCurrentMiterLimit; BEGIN PushReal(gs.miterLimit) END OpCurrentMiterLimit;

PROCEDURE OpSetDash;
  VAR a, e: Object; off: REAL; k: LONGINT; allZero: BOOLEAN;
BEGIN
  IF ~(Args(2) & PopNum(off) & PopType(arraytype, a)) THEN RETURN END;
  allZero := TRUE;
  FOR k := 0 TO a.len - 1 DO
    Elem(a, k, e);
    IF ~IsNum(e) THEN Error("typecheck"); RETURN END;
    IF Val(e) < 0 THEN Error("rangecheck"); RETURN END;
    IF Val(e) # 0 THEN allZero := FALSE END
  END;
  IF (a.len > 0) & allZero THEN Error("rangecheck"); RETURN END;
  gs.dash := a; gs.dashOffset := off
END OpSetDash;

PROCEDURE OpCurrentDash; BEGIN Push(gs.dash); PushReal(gs.dashOffset) END OpCurrentDash;

PROCEDURE OpSetFlat;
  VAR r: REAL;
BEGIN IF PopNum(r) THEN gs.flat := r END
END OpSetFlat;

PROCEDURE OpCurrentFlat; BEGIN PushReal(gs.flat) END OpCurrentFlat;

PROCEDURE OpSetStrokeAdjust;
  VAR b: BOOLEAN;
BEGIN IF PopBool(b) THEN gs.strokeAdjust := b END
END OpSetStrokeAdjust;

PROCEDURE OpSetOverprint;
  VAR b: BOOLEAN;
BEGIN IF PopBool(b) THEN gs.overprint := b END
END OpSetOverprint;

PROCEDURE OpCurrentOverprint; BEGIN PushBool(gs.overprint) END OpCurrentOverprint;
PROCEDURE OpCurrentStrokeAdjust; BEGIN PushBool(gs.strokeAdjust) END OpCurrentStrokeAdjust;

(* The matrix *)

PROCEDURE OpMatrix;
  VAR m: Matrix; o: Object;
BEGIN Identity(m); NewMatrix(m, o); Push(o)
END OpMatrix;

PROCEDURE OpIdentMatrix;
  VAR m: Matrix; o: Object;
BEGIN
  IF ~Args(1) THEN RETURN END;
  o := ostack[osp - 1];
  IF o.type # arraytype THEN Error("typecheck")
  ELSIF o.len # 6 THEN Error("rangecheck")
  ELSE Identity(m); PutMatrix(o, m)
  END
END OpIdentMatrix;

PROCEDURE FillMatrix(VAR m: Matrix);
  VAR o: Object;
BEGIN
  IF ~Args(1) THEN RETURN END;
  o := ostack[osp - 1];
  IF o.type # arraytype THEN Error("typecheck")
  ELSIF o.len # 6 THEN Error("rangecheck")
  ELSE PutMatrix(o, m)
  END
END FillMatrix;

PROCEDURE OpCurrentMatrix; BEGIN FillMatrix(gs.ctm) END OpCurrentMatrix;
PROCEDURE OpDefaultMatrix; BEGIN FillMatrix(defaultMatrix) END OpDefaultMatrix;

PROCEDURE OpSetMatrix;
  VAR o: Object; m: Matrix;
BEGIN
  IF Args(1) & GetMatrix(ostack[osp - 1], m) & PopAny(o) THEN gs.ctm := m END
END OpSetMatrix;

PROCEDURE OpInitMatrix; BEGIN gs.ctm := defaultMatrix END OpInitMatrix;

(* t applied to the CTM, or, with a matrix operand, put in it *)
PROCEDURE Transformation(VAR t: Matrix; withMatrix: BOOLEAN);
  VAR o: Object;
BEGIN
  IF withMatrix THEN
    IF PopAny(o) THEN PutMatrix(o, t); Push(o) END
  ELSE Concat(t, gs.ctm, gs.ctm)
  END
END Transformation;

PROCEDURE TopIsArray(): BOOLEAN;
BEGIN RETURN (osp > 0) & (ostack[osp - 1].type = arraytype)
END TopIsArray;

PROCEDURE OpTranslate;
  VAR t: Matrix; x, y: REAL; wm: BOOLEAN; o: Object;
BEGIN
  wm := TopIsArray();
  IF wm THEN
    o := ostack[osp - 1];
    IF o.len # 6 THEN Error("rangecheck"); RETURN END;
    DEC(osp)
  END;
  IF Pop2(x, y) THEN
    SetM(t, 1, 0, 0, 1, x, y);
    IF wm THEN Push(o) END;
    Transformation(t, wm)
  END
END OpTranslate;

PROCEDURE OpScale;
  VAR t: Matrix; x, y: REAL; wm: BOOLEAN; o: Object;
BEGIN
  wm := TopIsArray();
  IF wm THEN
    o := ostack[osp - 1];
    IF o.len # 6 THEN Error("rangecheck"); RETURN END;
    DEC(osp)
  END;
  IF Pop2(x, y) THEN
    SetM(t, x, 0, 0, y, 0, 0);
    IF wm THEN Push(o) END;
    Transformation(t, wm)
  END
END OpScale;

PROCEDURE OpRotate;
  VAR t: Matrix; a, c, s: REAL; wm: BOOLEAN; o: Object;
BEGIN
  wm := TopIsArray();
  IF wm THEN
    o := ostack[osp - 1];
    IF o.len # 6 THEN Error("rangecheck"); RETURN END;
    DEC(osp)
  END;
  IF PopNum(a) THEN
    c := LoutLibc.PsCos(a); s := LoutLibc.PsSin(a);
    SetM(t, c, s, -s, c, 0, 0);
    IF wm THEN Push(o) END;
    Transformation(t, wm)
  END
END OpRotate;

PROCEDURE OpConcat;
  VAR m: Matrix; o: Object;
BEGIN
  IF Args(1) & GetMatrix(ostack[osp - 1], m) & PopAny(o) THEN Concat(m, gs.ctm, gs.ctm) END
END OpConcat;

PROCEDURE OpConcatMatrix;
  VAR a, b, r: Matrix; o: Object;
BEGIN
  IF Args(3) & GetMatrix(ostack[osp - 3], a) & GetMatrix(ostack[osp - 2], b) THEN
    o := ostack[osp - 1];
    IF o.type # arraytype THEN Error("typecheck"); RETURN END;
    IF o.len # 6 THEN Error("rangecheck"); RETURN END;
    Concat(a, b, r); PutMatrix(o, r);
    DEC(osp, 3); Push(o)
  END
END OpConcatMatrix;

PROCEDURE OpInvertMatrix;
  VAR a, r: Matrix; o: Object;
BEGIN
  IF Args(2) & GetMatrix(ostack[osp - 2], a) THEN
    o := ostack[osp - 1];
    IF o.type # arraytype THEN Error("typecheck"); RETURN END;
    IF o.len # 6 THEN Error("rangecheck"); RETURN END;
    IF ~Invert(a, r) THEN Error("undefinedresult"); RETURN END;
    PutMatrix(o, r); DEC(osp, 2); Push(o)
  END
END OpInvertMatrix;

(* transform and its kin: x y, or x y matrix *)
PROCEDURE TransformOp(inverse, delta: BOOLEAN);
  VAR m, inv: Matrix; x, y, tx, ty: REAL; o: Object;
BEGIN
  IF TopIsArray() THEN
    IF ~GetMatrix(ostack[osp - 1], m) THEN RETURN END;
    IF ~Args(3) THEN RETURN END;
    DEC(osp)
  ELSE m := gs.ctm
  END;
  IF ~Pop2(x, y) THEN RETURN END;
  IF inverse THEN
    IF ~Invert(m, inv) THEN Error("undefinedresult"); RETURN END;
    m := inv
  END;
  IF delta THEN ApplyD(m, x, y, tx, ty) ELSE Apply(m, x, y, tx, ty) END;
  MakeReal(tx, o); Push(o); MakeReal(ty, o); Push(o)
END TransformOp;

PROCEDURE OpTransform; BEGIN TransformOp(FALSE, FALSE) END OpTransform;
PROCEDURE OpItransform; BEGIN TransformOp(TRUE, FALSE) END OpItransform;
PROCEDURE OpDtransform; BEGIN TransformOp(FALSE, TRUE) END OpDtransform;
PROCEDURE OpIdtransform; BEGIN TransformOp(TRUE, TRUE) END OpIdtransform;

(* The path *)

PROCEDURE OpNewPath; BEGIN ClearPath END OpNewPath;

PROCEDURE MoveTo(x, y: REAL);  (* device space *)
BEGIN
  OwnPath;
  IF (gs.path.n > 0) & (gs.path.e[gs.path.n - 1].kind = moveto) THEN
    (* a moveto after a moveto replaces it *)
    gs.path.e[gs.path.n - 1].x := x; gs.path.e[gs.path.n - 1].y := y
  ELSE Add(moveto, x, y, NIL)
  END;
  gs.hasPoint := TRUE; gs.cpx := x; gs.cpy := y; gs.startx := x; gs.starty := y
END MoveTo;

PROCEDURE LineTo(x, y: REAL);
BEGIN Add(lineto, x, y, NIL); gs.cpx := x; gs.cpy := y
END LineTo;

PROCEDURE CurveTo(x1, y1, x2, y2, x3, y3: REAL);
BEGIN
  Add(curveto, x1, y1, NIL); Add(curveto, x2, y2, NIL); Add(curveto, x3, y3, NIL);
  gs.cpx := x3; gs.cpy := y3
END CurveTo;

PROCEDURE NeedPoint(): BOOLEAN;
BEGIN
  IF ~gs.hasPoint THEN Error("nocurrentpoint") END;
  RETURN gs.hasPoint
END NeedPoint;

PROCEDURE OpMoveTo;
  VAR x, y, dx, dy: REAL;
BEGIN IF Pop2(x, y) THEN Apply(gs.ctm, x, y, dx, dy); MoveTo(dx, dy) END
END OpMoveTo;

PROCEDURE OpRMoveTo;
  VAR x, y, dx, dy: REAL;
BEGIN
  IF NeedPoint() & Pop2(x, y) THEN
    ApplyD(gs.ctm, x, y, dx, dy);
    MoveTo(LoutLibc.Float(gs.cpx + dx), LoutLibc.Float(gs.cpy + dy))
  END
END OpRMoveTo;

PROCEDURE OpLineTo;
  VAR x, y, dx, dy: REAL;
BEGIN
  IF NeedPoint() & Pop2(x, y) THEN Apply(gs.ctm, x, y, dx, dy); LineTo(dx, dy) END
END OpLineTo;

PROCEDURE OpRLineTo;
  VAR x, y, dx, dy: REAL;
BEGIN
  IF NeedPoint() & Pop2(x, y) THEN
    ApplyD(gs.ctm, x, y, dx, dy);
    LineTo(LoutLibc.Float(gs.cpx + dx), LoutLibc.Float(gs.cpy + dy))
  END
END OpRLineTo;

PROCEDURE OpCurveTo;
  VAR x1, y1, x2, y2, x3, y3, a, b, c, d, e, f: REAL;
BEGIN
  IF NeedPoint() & Args(6) & Pop2(x3, y3) & Pop2(x2, y2) & Pop2(x1, y1) THEN
    Apply(gs.ctm, x1, y1, a, b); Apply(gs.ctm, x2, y2, c, d); Apply(gs.ctm, x3, y3, e, f);
    CurveTo(a, b, c, d, e, f)
  END
END OpCurveTo;

PROCEDURE OpRCurveTo;
  VAR x1, y1, x2, y2, x3, y3, a, b, c, d, e, f: REAL;
BEGIN
  IF NeedPoint() & Args(6) & Pop2(x3, y3) & Pop2(x2, y2) & Pop2(x1, y1) THEN
    ApplyD(gs.ctm, x1, y1, a, b); ApplyD(gs.ctm, x2, y2, c, d); ApplyD(gs.ctm, x3, y3, e, f);
    CurveTo(gs.cpx + a, gs.cpy + b, gs.cpx + c, gs.cpy + d, gs.cpx + e, gs.cpy + f)
  END
END OpRCurveTo;

(* arc and arcn, in user space: a line to its start, then Bézier
   curves of at most 90 degrees each *)
PROCEDURE Arc(cx, cy, r, a1, a2: REAL; neg: BOOLEAN);
  VAR n, i: LONGINT; d, a, b, k, x0, y0, x3, y3, px, py, qx, qy, ux, uy: REAL;
BEGIN
  IF neg THEN WHILE a2 > a1 DO a2 := FSub(a2, 360) END
  ELSE WHILE a2 < a1 DO a2 := FAdd(a2, 360) END
  END;
  x0 := FAdd(cx, FMul(r, LoutLibc.PsCos(a1))); y0 := FAdd(cy, FMul(r, LoutLibc.PsSin(a1)));
  Apply(gs.ctm, x0, y0, ux, uy);
  IF gs.hasPoint THEN LineTo(ux, uy) ELSE MoveTo(ux, uy) END;
  d := ABS(FSub(a2, a1));
  n := ENTIER(FDiv(d, 90));
  IF n * 90 < d THEN INC(n) END;
  IF n > 0 THEN
    d := FDiv(FSub(a2, a1), n);
    k := FMul(FDiv(FMul(4 / 3, LoutLibc.PsSin(FDiv(d, 4))), LoutLibc.PsCos(FDiv(d, 4))), r);
    FOR i := 0 TO n - 1 DO
      a := FAdd(a1, FMul(i, d)); b := FAdd(a, d);
      x0 := FAdd(cx, FMul(r, LoutLibc.PsCos(a))); y0 := FAdd(cy, FMul(r, LoutLibc.PsSin(a)));
      x3 := FAdd(cx, FMul(r, LoutLibc.PsCos(b))); y3 := FAdd(cy, FMul(r, LoutLibc.PsSin(b)));
      Apply(gs.ctm, FSub(x0, FMul(k, LoutLibc.PsSin(a))), FAdd(y0, FMul(k, LoutLibc.PsCos(a))), px, py);
      Apply(gs.ctm, FAdd(x3, FMul(k, LoutLibc.PsSin(b))), FSub(y3, FMul(k, LoutLibc.PsCos(b))), qx, qy);
      Apply(gs.ctm, x3, y3, ux, uy);
      CurveTo(px, py, qx, qy, ux, uy)
    END
  END
END Arc;

PROCEDURE ArcOp(neg: BOOLEAN);
  VAR x, y, r, a1, a2: REAL;
BEGIN
  IF Args(5) & PopNum(a2) & PopNum(a1) & PopNum(r) & Pop2(x, y) THEN
    IF r < 0 THEN Error("rangecheck") ELSE Arc(x, y, r, a1, a2, neg) END
  END
END ArcOp;

PROCEDURE OpArc; BEGIN ArcOp(FALSE) END OpArc;
PROCEDURE OpArcn; BEGIN ArcOp(TRUE) END OpArcn;

(* x1 y1 x2 y2 r arct: a line toward (x1, y1) and an arc of radius r
   to the line toward (x2, y2), tangent to both *)
PROCEDURE ArcTo(push: BOOLEAN);
  VAR x0, y0, x1, y1, x2, y2, r, ax, ay, bx, by, la, lb, cosT, sinT, t,
    tx1, ty1, tx2, ty2, cx, cy, a1, a2: REAL; inv: Matrix; cross: REAL;
BEGIN
  IF ~(NeedPoint() & Args(5) & PopNum(r) & Pop2(x2, y2) & Pop2(x1, y1)) THEN RETURN END;
  IF ~Invert(gs.ctm, inv) THEN Error("undefinedresult"); RETURN END;
  Apply(inv, gs.cpx, gs.cpy, x0, y0);
  ax := x0 - x1; ay := y0 - y1; bx := x2 - x1; by := y2 - y1;
  la := LoutLibc.PsSqrt(ax * ax + ay * ay); lb := LoutLibc.PsSqrt(bx * bx + by * by);
  IF (la = 0) OR (lb = 0) THEN Error("undefinedresult"); RETURN END;
  cross := ax * by - ay * bx;
  IF cross = 0 THEN
    (* the lines are one: a line to (x1, y1) *)
    tx1 := x1; ty1 := y1; tx2 := x1; ty2 := y1;
    Apply(gs.ctm, x1, y1, cx, cy); LineTo(cx, cy)
  ELSE
    cosT := (ax * bx + ay * by) / (la * lb);
    sinT := LoutLibc.PsSqrt(1 - cosT * cosT);
    (* the tangent points are t from the corner, t = r cot(theta/2) *)
    t := r * (1 + cosT) / sinT;
    tx1 := x1 + ax / la * t; ty1 := y1 + ay / la * t;
    tx2 := x1 + bx / lb * t; ty2 := y1 + by / lb * t;
    (* the centre is r from the first tangent point, at right angles
       to the first line, on the second line's side *)
    IF ay * bx - ax * by >= 0 THEN
      cx := tx1 + ay / la * r; cy := ty1 - ax / la * r
    ELSE
      cx := tx1 - ay / la * r; cy := ty1 + ax / la * r
    END;
    IF r = 0 THEN Apply(gs.ctm, x1, y1, cx, cy); LineTo(cx, cy)
    ELSE
      (* the short way round, from the first tangent point *)
      a1 := LoutLibc.PsAtan(ty1 - cy, tx1 - cx);
      a2 := LoutLibc.PsAtan(ty2 - cy, tx2 - cx);
      IF a2 - a1 > 180 THEN a2 := a2 - 360 ELSIF a1 - a2 > 180 THEN a2 := a2 + 360 END;
      Arc(cx, cy, r, a1, a2, a2 < a1)
    END
  END;
  IF push THEN PushReal(tx1); PushReal(ty1); PushReal(tx2); PushReal(ty2) END
END ArcTo;

PROCEDURE OpArct; BEGIN ArcTo(FALSE) END OpArct;
PROCEDURE OpArcto; BEGIN ArcTo(TRUE) END OpArcto;

PROCEDURE OpClosePath;
BEGIN
  IF gs.hasPoint & (gs.path.n > 0) & (gs.path.e[gs.path.n - 1].kind # closepath) THEN
    Add(closepath, gs.startx, gs.starty, NIL);
    gs.cpx := gs.startx; gs.cpy := gs.starty
  END
END OpClosePath;

PROCEDURE OpCurrentPoint;
  VAR inv: Matrix; x, y: REAL;
BEGIN
  IF NeedPoint() THEN
    IF ~Invert(gs.ctm, inv) THEN Error("undefinedresult"); RETURN END;
    Apply(inv, gs.cpx, gs.cpy, x, y); PushReal(x); PushReal(y)
  END
END OpCurrentPoint;

(* the path's box in device space; FALSE if it has no points *)
PROCEDURE DeviceBox(VAR llx, lly, urx, ury: REAL): BOOLEAN;
  VAR k: LONGINT; e: Element; any: BOOLEAN;

  PROCEDURE In(x, y: REAL);
  BEGIN
    IF ~any THEN llx := x; lly := y; urx := x; ury := y; any := TRUE
    ELSE
      IF x < llx THEN llx := x END; IF y < lly THEN lly := y END;
      IF x > urx THEN urx := x END; IF y > ury THEN ury := y END
    END
  END In;

BEGIN
  any := FALSE;
  FOR k := 0 TO gs.path.n - 1 DO
    e := gs.path.e[k];
    IF e.kind = text THEN In(e.t.llx, e.t.lly); In(e.t.urx, e.t.ury)
    ELSE In(e.x, e.y)
    END
  END;
  IF ~any & gs.hasPoint THEN In(gs.cpx, gs.cpy) END;
  RETURN any
END DeviceBox;

PROCEDURE OpPathBBox;
  VAR llx, lly, urx, ury, x, y, a, b, c, d: REAL; inv: Matrix; k: INTEGER;
BEGIN
  IF ~DeviceBox(llx, lly, urx, ury) THEN Error("nocurrentpoint"); RETURN END;
  IF ~Invert(gs.ctm, inv) THEN Error("undefinedresult"); RETURN END;
  FOR k := 0 TO 3 DO
    IF ODD(k) THEN x := urx ELSE x := llx END;
    IF k >= 2 THEN y := ury ELSE y := lly END;
    Apply(inv, x, y, x, y);
    IF k = 0 THEN a := x; b := y; c := x; d := y
    ELSE
      IF x < a THEN a := x END; IF y < b THEN b := y END;
      IF x > c THEN c := x END; IF y > d THEN d := y END
    END
  END;
  PushReal(a); PushReal(b); PushReal(c); PushReal(d)
END OpPathBBox;

(* a Bézier curve's coordinate at t, where s = 1 - t, from its four *)
PROCEDURE Bezier(s, t, p0, p1, p2, p3: REAL): REAL;
  VAR ss, tt: REAL;
BEGIN
  ss := FMul(s, s); tt := FMul(t, t);
  RETURN FAdd(FAdd(FAdd(FMul(FMul(ss, s), p0), FMul(FMul(FMul(3, ss), t), p1)),
    FMul(FMul(FMul(3, s), tt), p2)), FMul(FMul(tt, t), p3))
END Bezier;

(* flattenpath: each curve as lines, sixteen to a curve *)
PROCEDURE OpFlattenPath;
  VAR old: Path; k: LONGINT; j: INTEGER; e: Element; x0, y0, t, s, x, y: REAL;
BEGIN
  old := gs.path; gs.path := NewPath();
  k := 0; x0 := 0; y0 := 0;
  WHILE k < old.n DO
    e := old.e[k];
    IF (e.kind = curveto) & (k + 2 < old.n) THEN
      FOR j := 1 TO 16 DO
        t := FDiv(j, 16); s := FSub(1, t);
        Add(lineto, Bezier(s, t, x0, e.x, old.e[k + 1].x, old.e[k + 2].x),
          Bezier(s, t, y0, e.y, old.e[k + 1].y, old.e[k + 2].y), NIL)
      END;
      x0 := old.e[k + 2].x; y0 := old.e[k + 2].y; INC(k, 3)
    ELSE
      Add(e.kind, e.x, e.y, e.t); x0 := e.x; y0 := e.y; INC(k)
    END
  END
END OpFlattenPath;

PROCEDURE OpPathForall;
  VAR mv, ln, cv, cl: Object; p: Path; k: LONGINT; j: INTEGER; inv: Matrix; x, y: REAL;
    e: Element;
BEGIN
  IF ~(Args(4) & PopProc(cl) & PopProc(cv) & PopProc(ln) & PopProc(mv)) THEN RETURN END;
  IF ~Invert(gs.ctm, inv) THEN Error("undefinedresult"); RETURN END;
  p := gs.path; k := 0;
  WHILE k < p.n DO
    e := p.e[k];
    CASE e.kind OF
    | moveto, lineto:
        Apply(inv, e.x, e.y, x, y); PushReal(x); PushReal(y);
        IF e.kind = moveto THEN Execute(mv) ELSE Execute(ln) END;
        INC(k)
    | curveto:
        FOR j := 0 TO 2 DO
          IF k + j < p.n THEN Apply(inv, p.e[k + j].x, p.e[k + j].y, x, y) END;
          PushReal(x); PushReal(y)
        END;
        Execute(cv); INC(k, 3)
    | closepath: Execute(cl); INC(k)
    | text: INC(k)
    ELSE INC(k)
    END;
    IF unwind # none THEN RETURN END
  END
END OpPathForall;

(* Painting *)

PROCEDURE PaintOp(how: INTEGER);
BEGIN
  (* a clip of no path is a clip to nothing, which hides what follows
     (diagf's labels write "newpath clip" for one not shown) *)
  IF (gs.path.n > 0) OR (how = clip) OR (how = eoclip) THEN dev.Paint(gs, how) END;
  IF (how # clip) & (how # eoclip) THEN ClearPath END
END PaintOp;

PROCEDURE OpFill; BEGIN PaintOp(fill) END OpFill;
PROCEDURE OpEofill; BEGIN PaintOp(eofill) END OpEofill;
PROCEDURE OpStroke; BEGIN PaintOp(stroke) END OpStroke;
PROCEDURE OpClip; BEGIN PaintOp(clip) END OpClip;
PROCEDURE OpEoclip; BEGIN PaintOp(eoclip) END OpEoclip;

(* x y w h rectfill and its kin: a path of the rectangle, painted, in
   a saved state so that the path is kept *)
PROCEDURE Rect(how: INTEGER);
  VAR x, y, w, h, a, b: REAL; old: Path; hp: BOOLEAN; cx, cy, sx, sy: REAL;
BEGIN
  IF ~(Args(4) & Pop2(w, h) & Pop2(x, y)) THEN RETURN END;
  old := gs.path; hp := gs.hasPoint; cx := gs.cpx; cy := gs.cpy;
  sx := gs.startx; sy := gs.starty;
  old.shared := TRUE;
  gs.path := NewPath(); gs.hasPoint := FALSE;
  Apply(gs.ctm, x, y, a, b); MoveTo(a, b);
  Apply(gs.ctm, x + w, y, a, b); LineTo(a, b);
  Apply(gs.ctm, x + w, y + h, a, b); LineTo(a, b);
  Apply(gs.ctm, x, y + h, a, b); LineTo(a, b);
  Add(closepath, gs.startx, gs.starty, NIL);
  dev.Paint(gs, how);
  IF how = clip THEN ClearPath
  ELSE
    gs.path := old; gs.hasPoint := hp; gs.cpx := cx; gs.cpy := cy;
    gs.startx := sx; gs.starty := sy
  END
END Rect;

PROCEDURE OpRectFill; BEGIN Rect(fill) END OpRectFill;
PROCEDURE OpRectStroke; BEGIN Rect(stroke) END OpRectStroke;
PROCEDURE OpRectClip; BEGIN Rect(clip) END OpRectClip;

PROCEDURE OpShowPage; BEGIN dev.ShowPage END OpShowPage;

(* Colour *)

PROCEDURE SetSpace(space: INTEGER; name: ARRAY OF CHAR);
BEGIN
  gs.space := space; gs.base := -1; MakeNull(gs.pat);
  MakeName(name, FALSE, gs.spaceObj)
END SetSpace;

PROCEDURE Clamp(r: REAL): REAL;
BEGIN
  IF r < 0 THEN r := 0 ELSIF r > 1 THEN r := 1 END;
  RETURN r
END Clamp;

PROCEDURE OpSetGray;
  VAR g: REAL;
BEGIN
  IF PopNum(g) THEN
    SetSpace(gray, "DeviceGray"); gs.nColour := 1; gs.colour[0] := Clamp(g)
  END
END OpSetGray;

PROCEDURE OpSetRGBColor;
  VAR r, g, b: REAL;
BEGIN
  IF Args(3) & PopNum(b) & PopNum(g) & PopNum(r) THEN
    SetSpace(rgb, "DeviceRGB"); gs.nColour := 3;
    gs.colour[0] := Clamp(r); gs.colour[1] := Clamp(g); gs.colour[2] := Clamp(b)
  END
END OpSetRGBColor;

PROCEDURE OpSetCMYKColor;
  VAR c, m, y, k: REAL;
BEGIN
  IF Args(4) & PopNum(k) & PopNum(y) & PopNum(m) & PopNum(c) THEN
    SetSpace(cmyk, "DeviceCMYK"); gs.nColour := 4;
    gs.colour[0] := Clamp(c); gs.colour[1] := Clamp(m);
    gs.colour[2] := Clamp(y); gs.colour[3] := Clamp(k)
  END
END OpSetCMYKColor;

(* hue, saturation, brightness to red, green, blue, as PostScript's
   sethsbcolor does *)
PROCEDURE HSBtoRGB(h, s, v: REAL; VAR r, g, b: REAL);
  VAR i: LONGINT; f, p, q, t: REAL;
BEGIN
  h := Clamp(h); s := Clamp(s); v := Clamp(v);
  h := FMul(h, 6); i := ENTIER(h); f := FSub(h, i);
  IF i >= 6 THEN i := 0 END;
  p := FMul(v, FSub(1, s)); q := FMul(v, FSub(1, FMul(s, f)));
  t := FMul(v, FSub(1, FMul(s, FSub(1, f))));
  CASE i OF
  | 0: r := v; g := t; b := p
  | 1: r := q; g := v; b := p
  | 2: r := p; g := v; b := t
  | 3: r := p; g := q; b := v
  | 4: r := t; g := p; b := v
  ELSE r := v; g := p; b := q
  END;
  r := LoutLibc.Float(r); g := LoutLibc.Float(g); b := LoutLibc.Float(b)
END HSBtoRGB;

PROCEDURE OpSetHSBColor;
  VAR h, s, v: REAL;
BEGIN
  IF Args(3) & PopNum(v) & PopNum(s) & PopNum(h) THEN
    SetSpace(rgb, "DeviceRGB"); gs.nColour := 3;
    HSBtoRGB(h, s, v, gs.colour[0], gs.colour[1], gs.colour[2])
  END
END OpSetHSBColor;

(* the current colour in rgb *)
PROCEDURE CurrentRGB(VAR r, g, b: REAL);
  VAR sp: INTEGER;
BEGIN
  sp := gs.space; IF sp = pattern THEN sp := gs.base END;
  CASE sp OF
  | gray: r := gs.colour[0]; g := r; b := r
  | rgb: r := gs.colour[0]; g := gs.colour[1]; b := gs.colour[2]
  | cmyk:
      r := FSub(1, Clamp(FAdd(gs.colour[0], gs.colour[3])));
      g := FSub(1, Clamp(FAdd(gs.colour[1], gs.colour[3])));
      b := FSub(1, Clamp(FAdd(gs.colour[2], gs.colour[3])))
  ELSE r := 0; g := 0; b := 0
  END
END CurrentRGB;

PROCEDURE OpCurrentRGBColor;
  VAR r, g, b: REAL;
BEGIN CurrentRGB(r, g, b); PushReal(r); PushReal(g); PushReal(b)
END OpCurrentRGBColor;

PROCEDURE OpCurrentGray;
  VAR r, g, b: REAL;
BEGIN
  IF gs.space = gray THEN PushReal(gs.colour[0])
  ELSE CurrentRGB(r, g, b); PushReal(FAdd(FAdd(FMul(0.3, r), FMul(0.59, g)), FMul(0.11, b)))
  END
END OpCurrentGray;

PROCEDURE OpCurrentCMYKColor;
  VAR r, g, b, k: REAL;
BEGIN
  IF gs.space = cmyk THEN
    PushReal(gs.colour[0]); PushReal(gs.colour[1]); PushReal(gs.colour[2]); PushReal(gs.colour[3])
  ELSE
    CurrentRGB(r, g, b);
    r := FSub(1, r); g := FSub(1, g); b := FSub(1, b);
    k := r; IF g < k THEN k := g END; IF b < k THEN k := b END;
    PushReal(FSub(r, k)); PushReal(FSub(g, k)); PushReal(FSub(b, k)); PushReal(k)
  END
END OpCurrentCMYKColor;

(* a colour space's name: gray, rgb or cmyk, or -1 *)
PROCEDURE DeviceSpace(VAR o: Object): INTEGER;
  VAR b: LS.Buffer;
BEGIN
  IF o.type # nametype THEN RETURN -1 END;
  TextOf(o, b);
  IF LS.Equal(b.s^, "DeviceGray") THEN RETURN gray
  ELSIF LS.Equal(b.s^, "DeviceRGB") THEN RETURN rgb
  ELSIF LS.Equal(b.s^, "DeviceCMYK") THEN RETURN cmyk
  ELSIF LS.Equal(b.s^, "Pattern") THEN RETURN pattern
  ELSE RETURN -1
  END
END DeviceSpace;

PROCEDURE Components(space: INTEGER): INTEGER;
BEGIN
  CASE space OF
  | gray: RETURN 1
  | rgb: RETURN 3
  | cmyk: RETURN 4
  ELSE RETURN 0
  END
END Components;

(* the initial colour of a space *)
PROCEDURE InitialColour(space: INTEGER);
BEGIN
  gs.nColour := Components(space);
  gs.colour[0] := 0; gs.colour[1] := 0; gs.colour[2] := 0; gs.colour[3] := 0;
  IF space = cmyk THEN gs.colour[3] := 1 END
END InitialColour;

PROCEDURE OpSetColorSpace;
  VAR o, n, b: Object; space, base: INTEGER;
BEGIN
  IF ~PopAny(o) THEN RETURN END;
  base := -1;
  IF o.type = nametype THEN space := DeviceSpace(o)
  ELSIF (o.type = arraytype) & (o.len >= 1) THEN
    Elem(o, 0, n); space := DeviceSpace(n);
    IF (space = pattern) & (o.len >= 2) THEN
      Elem(o, 1, b);
      (* the base as currentcolorspace gives it, [/DeviceRGB], or its name *)
      IF (b.type = arraytype) & (b.len >= 1) THEN Elem(b, 0, n); b := n END;
      base := DeviceSpace(b);
      IF (base < 0) OR (base = pattern) THEN Error("rangecheck"); RETURN END
    END
  ELSE Error("typecheck"); RETURN
  END;
  IF space < 0 THEN Error("undefined"); RETURN END;
  gs.space := space; gs.base := base; gs.spaceObj := o; MakeNull(gs.pat);
  IF space = pattern THEN InitialColour(base) ELSE InitialColour(space) END
END OpSetColorSpace;

PROCEDURE OpCurrentColorSpace;
  VAR o, n: Object;
BEGIN
  o := gs.spaceObj;
  IF o.type = nametype THEN n := o; MakeArray(1, o); SetElem(o, 0, n) END;
  Push(o)
END OpCurrentColorSpace;

PROCEDURE OpSetColor;
  VAR k, n: INTEGER; c: ARRAY 4 OF REAL; p: Object;
BEGIN
  IF gs.space = pattern THEN
    IF ~Args(1) THEN RETURN END;
    p := ostack[osp - 1];
    IF (p.type # dicttype) & (p.type # nulltype) THEN Error("typecheck"); RETURN END;
    IF gs.base >= 0 THEN n := Components(gs.base) ELSE n := 0 END;
    IF ~Args(n + 1) THEN RETURN END;
    DEC(osp);
    FOR k := n - 1 TO 0 BY -1 DO IF ~PopNum(c[k]) THEN RETURN END END;
    FOR k := 0 TO n - 1 DO gs.colour[k] := c[k] END;
    gs.nColour := n; gs.pat := p
  ELSE
    n := Components(gs.space);
    IF ~Args(n) THEN RETURN END;
    FOR k := n - 1 TO 0 BY -1 DO IF ~PopNum(c[k]) THEN RETURN END END;
    FOR k := 0 TO n - 1 DO gs.colour[k] := Clamp(c[k]) END;
    gs.nColour := n
  END
END OpSetColor;

PROCEDURE OpCurrentColor;
  VAR k: INTEGER;
BEGIN
  FOR k := 0 TO gs.nColour - 1 DO PushReal(gs.colour[k]) END;
  IF gs.space = pattern THEN Push(gs.pat) END
END OpCurrentColor;

(* dict matrix makepattern: a copy of dict, its Implementation the
   device's, with the pattern space the matrix then the CTM *)
PROCEDURE OpMakePattern;
  VAR d, mo, o, impl: Object; m, pm: Matrix; c: Dict; k: LONGINT; s: Dict; key, v: Object;
    r: Ref;
BEGIN
  IF ~(Args(2) & GetMatrix(ostack[osp - 1], m)) THEN RETURN END;
  IF ostack[osp - 2].type # dicttype THEN Error("typecheck"); RETURN END;
  IF ~NameGet(ostack[osp - 2].p(Dict), namePaintProc, o) THEN Error("undefined"); RETURN END;
  IF PopAny(mo) & PopAny(d) THEN
    s := d.p(Dict); c := NewDict(s.count + 1);
    FOR k := 0 TO LEN(s.keys^) - 1 DO
      IF s.used[k] THEN key := s.keys[k]; v := s.vals[k]; Put(c, key, v) END
    END;
    Concat(m, gs.ctm, pm);
    r := dev.MakePattern(c, pm);
    IF unwind # none THEN RETURN END;
    MakeImp(r, impl); NamePut(c, nameImplementation, impl);
    MakeDict(c, o); Push(o)
  END
END OpMakePattern;

(* PaintPattern(p, d): pattern p's PaintProc run on device d, in a
   graphics state of its own whose CTM is the pattern space's, for a
   device's MakePattern; ok, or why not in msg *)
PROCEDURE PaintPattern*(p: Dict; d: Device; VAR msg: LS.Buffer): INTEGER;
  VAR g, old: GState; oldDev: Device; proc, o: Object; m: Matrix; res: INTEGER;
    save: LONGINT;
BEGIN
  LS.Clear(msg);
  IF ~NameGet(p, namePaintProc, proc) THEN LS.Append(msg, "no PaintProc"); RETURN failed END;
  old := gs; oldDev := dev;
  NEW(g); Identity(m); g.ctm := m; gs := g;
  InitState(g); g.ctm := m; g.depth := 0; g.saved := NIL;
  dev := d;
  save := osp;
  MakeDict(p, o); Push(o);
  Execute(proc);
  res := ok;
  IF unwind = stopping THEN
    res := failed; LS.Append(msg, "an error in the PaintProc"); unwind := none
  ELSIF unwind # none THEN res := aborted
  END;
  IF osp > save THEN osp := save END;
  gs := old; dev := oldDev;
  RETURN res
END PaintPattern;

(* Fonts *)

(* a font dictionary's FID and FontMatrix *)
PROCEDURE FontOf*(VAR fd: Object; VAR f: Font; VAR m: Matrix): BOOLEAN;
  VAR o: Object;
BEGIN
  IF (fd.type # dicttype) OR ~NameGet(fd.p(Dict), nameFID, o) OR (o.type # fonttype)
      OR ~NameGet(fd.p(Dict), nameFontMatrix, o) THEN
    RETURN FALSE
  END;
  IF ~GetMatrix(o, m) THEN errName := NIL; RETURN FALSE END;
  IF NameGet(fd.p(Dict), nameFID, o) THEN f := o.p(Font) END;
  RETURN TRUE
END FontOf;

(* the font dictionary of a font named n, made with the device's *)
PROCEDURE FindFont(VAR n: Object; VAR fd: Object);
  VAR d: Dict; f: Font; o: Object; m: Matrix; b: LS.Buffer;
BEGIN
  IF Get(fontDirectory, n, fd) THEN RETURN END;
  TextOf(n, b);
  f := dev.FindFont(b.s^);
  d := NewDict(8);
  NamePut(d, nameFontName, n);
  MakeInt(1, o); NamePut(d, nameFontType, o);
  SetM(m, 0.001, 0, 0, 0.001, 0, 0); NewMatrix(m, o); NamePut(d, nameFontMatrix, o);
  Clear(o, fonttype); o.p := f; NamePut(d, nameFID, o);
  MakeDict(d, fd);
  Put(fontDirectory, n, fd)
END FindFont;

PROCEDURE OpFindFont;
  VAR n, key, fd: Object;
BEGIN
  IF Args(1) & NormKey(ostack[osp - 1], key) & PopAny(n) THEN
    FindFont(key, fd); Push(fd)
  END
END OpFindFont;

(* font m makefont: a copy of font, its FontMatrix then m *)
PROCEDURE MakeFont(VAR fd: Object; VAR m: Matrix);
  VAR d, s: Dict; k: LONGINT; key, v, o: Object; fm, r: Matrix;
BEGIN
  IF ~NameGet(fd.p(Dict), nameFontMatrix, o) OR ~GetMatrix(o, fm) THEN
    errName := NIL; Error("invalidfont"); RETURN
  END;
  s := fd.p(Dict); d := NewDict(s.count);
  FOR k := 0 TO LEN(s.keys^) - 1 DO
    IF s.used[k] THEN key := s.keys[k]; v := s.vals[k]; Put(d, key, v) END
  END;
  Concat(fm, m, r); NewMatrix(r, o); NamePut(d, nameFontMatrix, o);
  DEC(osp); MakeDict(d, o); Push(o)
END MakeFont;

PROCEDURE OpScaleFont;
  VAR s: REAL; m: Matrix;
BEGIN
  IF Args(2) & PopNum(s) THEN
    IF ostack[osp - 1].type # dicttype THEN Error("typecheck"); RETURN END;
    SetM(m, s, 0, 0, s, 0, 0); MakeFont(ostack[osp - 1], m)
  END
END OpScaleFont;

PROCEDURE OpMakeFont;
  VAR m: Matrix; o: Object;
BEGIN
  IF Args(2) & GetMatrix(ostack[osp - 1], m) & PopAny(o) THEN
    IF ostack[osp - 1].type # dicttype THEN Error("typecheck"); RETURN END;
    MakeFont(ostack[osp - 1], m)
  END
END OpMakeFont;

PROCEDURE OpSetFont;
  VAR fd: Object;
BEGIN IF PopType(dicttype, fd) THEN gs.font := fd END
END OpSetFont;

PROCEDURE OpCurrentFont;
  VAR n, fd: Object;
BEGIN
  IF gs.font.type = nulltype THEN MakeName("Courier", FALSE, n); FindFont(n, fd); gs.font := fd END;
  Push(gs.font)
END OpCurrentFont;

(* key font definefont: font, with a FID, as key's *)
PROCEDURE OpDefineFont;
  VAR k, fd, key, o, n: Object; d: Dict; f: Font; b: LS.Buffer;
BEGIN
  IF ~(Args(2) & NormKey(ostack[osp - 2], key) & PopType(dicttype, fd) & PopAny(k)) THEN RETURN END;
  d := fd.p(Dict);
  IF ~NameGet(d, nameFID, o) THEN
    IF NameGet(d, nameFontName, n) & ((n.type = nametype) OR (n.type = stringtype)) THEN
      TextOf(n, b)
    ELSE TextOf(key, b)
    END;
    f := dev.FindFont(b.s^);
    Clear(o, fonttype); o.p := f; NamePut(d, nameFID, o)
  END;
  Put(fontDirectory, key, fd);
  Push(fd)
END OpDefineFont;

(* the current font's FID and FontMatrix, or an error *)
PROCEDURE CurrentFont(VAR f: Font; VAR m: Matrix): BOOLEAN;
BEGIN
  IF gs.font.type = nulltype THEN Error("invalidfont"); RETURN FALSE END;
  IF ~FontOf(gs.font, f, m) THEN Error("invalidfont"); RETURN FALSE END;
  RETURN TRUE
END CurrentFont;

(* s's advance in user space *)
PROCEDURE Advance(f: Font; VAR fm: Matrix; VAR s: ARRAY OF CHAR; VAR wx, wy: REAL);
  VAR w: REAL;
BEGIN
  IF ~dev.Width(f, s, w) THEN w := 0 END;
  ApplyD(fm, w, 0, wx, wy)
END Advance;

PROCEDURE OpStringWidth;
  VAR s: Object; b: LS.Buffer; f: Font; fm: Matrix; wx, wy: REAL;
BEGIN
  IF ~Args(1) OR ~CurrentFont(f, fm) THEN RETURN END;
  IF PopType(stringtype, s) THEN
    TextOf(s, b); Advance(f, fm, b.s^, wx, wy); PushReal(wx); PushReal(wy)
  END
END OpStringWidth;

PROCEDURE OpShow;
  VAR s: Object; b: LS.Buffer; f: Font; fm: Matrix; wx, wy, dx, dy: REAL;
BEGIN
  IF ~Args(1) OR ~CurrentFont(f, fm) THEN RETURN END;
  IF ostack[osp - 1].type # stringtype THEN Error("typecheck"); RETURN END;
  IF ~NeedPoint() THEN RETURN END;
  IF PopType(stringtype, s) THEN
    TextOf(s, b);
    dev.Show(gs, b.s^, gs.cpx, gs.cpy);
    Advance(f, fm, b.s^, wx, wy); ApplyD(gs.ctm, wx, wy, dx, dy);
    gs.cpx := LoutLibc.Float(gs.cpx + dx); gs.cpy := LoutLibc.Float(gs.cpy + dy)
  END
END OpShow;

(* name glyphshow: the glyph of that name shown, as show shows a
   character. A name the device cannot show advances nothing, where
   PostScript shows .notdef; the device says so. There are no CIDFonts
   here, whose glyphs glyphshow takes by an integer *)
PROCEDURE OpGlyphShow;
  VAR n: Object; b: LS.Buffer; f: Font; fm: Matrix; w, wx, wy, dx, dy: REAL;
BEGIN
  IF ~Args(1) OR ~CurrentFont(f, fm) THEN RETURN END;
  IF (ostack[osp - 1].type # nametype) & (ostack[osp - 1].type # stringtype) THEN
    Error("typecheck"); RETURN
  END;
  IF ~NeedPoint() THEN RETURN END;
  IF PopAny(n) THEN
    TextOf(n, b);
    IF dev.GlyphShow(gs, b.s^, gs.cpx, gs.cpy, w) THEN
      ApplyD(fm, w, 0, wx, wy); ApplyD(gs.ctm, wx, wy, dx, dy);
      gs.cpx := LoutLibc.Float(gs.cpx + dx); gs.cpy := LoutLibc.Float(gs.cpy + dy)
    END
  END
END OpGlyphShow;

(* string bool charpath: the string, as text, added to the path *)
PROCEDURE OpCharPath;
  VAR s: Object; outline: BOOLEAN; b: LS.Buffer; f: Font; fm: Matrix; t: Text;
    wx, wy, dx, dy, llx, lly, urx, ury, x, y: REAL; k: INTEGER; m: Matrix;
BEGIN
  IF ~Args(2) OR ~CurrentFont(f, fm) THEN RETURN END;
  IF (ostack[osp - 1].type # booleantype) OR (ostack[osp - 2].type # stringtype) THEN
    Error("typecheck"); RETURN
  END;
  IF ~NeedPoint() THEN RETURN END;
  IF PopBool(outline) & PopType(stringtype, s) THEN
    TextOf(s, b);
    NEW(t); t.s := LS.Result(b); t.font := gs.font;
    Concat(fm, gs.ctm, m); m[4] := gs.cpx; m[5] := gs.cpy; t.m := m;
    IF dev.InkBox(f, b.s^, llx, lly, urx, ury) THEN
      FOR k := 0 TO 3 DO
        IF ODD(k) THEN x := urx ELSE x := llx END;
        IF k >= 2 THEN y := ury ELSE y := lly END;
        Apply(m, x, y, x, y);
        IF k = 0 THEN t.llx := x; t.lly := y; t.urx := x; t.ury := y
        ELSE
          IF x < t.llx THEN t.llx := x END; IF y < t.lly THEN t.lly := y END;
          IF x > t.urx THEN t.urx := x END; IF y > t.ury THEN t.ury := y END
        END
      END
    ELSE t.llx := gs.cpx; t.lly := gs.cpy; t.urx := gs.cpx; t.ury := gs.cpy
    END;
    Add(text, gs.cpx, gs.cpy, t);
    Advance(f, fm, b.s^, wx, wy); ApplyD(gs.ctm, wx, wy, dx, dy);
    gs.cpx := LoutLibc.Float(gs.cpx + dx); gs.cpy := LoutLibc.Float(gs.cpy + dy)
  END
END OpCharPath;

(* Output: the printing operators print nothing *)

PROCEDURE OpPrintOne;
  VAR o: Object;
BEGIN IF PopAny(o) THEN END
END OpPrintOne;

(* ---------------------------------------------------------------- *)
(* Setting up *)

PROCEDURE Register(name: ARRAY OF CHAR; p: OpProc);
  VAR o: Object; t: OpEntries; k: INTEGER;
BEGIN
  IF nOps = LEN(ops^) THEN
    NEW(t, 2 * nOps); FOR k := 0 TO nOps - 1 DO t[k] := ops[k] END; ops := t
  END;
  ops[nOps].name := Intern(name); ops[nOps].proc := p;
  Clear(o, operatortype); o.x := TRUE; o.i := nOps;
  DictPut(systemdict, name, o);
  INC(nOps)
END Register;

PROCEDURE Operators;
BEGIN
  Register("pop", OpPop); Register("exch", OpExch); Register("dup", OpDup);
  Register("copy", OpCopy); Register("index", OpIndex); Register("roll", OpRoll);
  Register("clear", OpClear); Register("count", OpCount); Register("mark", OpMark);
  Register("[", OpMark); Register("<<", OpMark);
  Register("]", OpEndArray); Register(">>", OpEndDict);
  Register("cleartomark", OpClearToMark); Register("counttomark", OpCountToMark);

  Register("add", OpAdd); Register("sub", OpSub); Register("mul", OpMul);
  Register("div", OpDiv); Register("idiv", OpIdiv); Register("mod", OpMod);
  Register("neg", OpNeg); Register("abs", OpAbs); Register("floor", OpFloor);
  Register("ceiling", OpCeiling); Register("round", OpRound);
  Register("truncate", OpTruncate); Register("sqrt", OpSqrt);
  Register("sin", OpSin); Register("cos", OpCos); Register("atan", OpAtan);
  Register("exp", OpExp); Register("ln", OpLn); Register("log", OpLog);
  Register("rand", OpRand); Register("srand", OpSrand); Register("rrand", OpRrand);

  Register("eq", OpEq); Register("ne", OpNe); Register("gt", OpGt);
  Register("ge", OpGe); Register("lt", OpLt); Register("le", OpLe);
  Register("and", OpAnd); Register("or", OpOr); Register("xor", OpXor);
  Register("not", OpNot); Register("bitshift", OpBitshift);
  Register("true", OpTrue); Register("false", OpFalse); Register("null", OpNull);

  Register("exec", OpExec); Register("if", OpIf); Register("ifelse", OpIfelse);
  Register("for", OpFor); Register("repeat", OpRepeat); Register("loop", OpLoop);
  Register("exit", OpExit); Register("stop", OpStop); Register("stopped", OpStopped);
  Register("forall", OpForall); Register("quit", OpQuit);
  Register(".errorhandler", OpErrorHandler);

  Register("dict", OpDict); Register("begin", OpBegin); Register("end", OpEnd);
  Register("def", OpDef); Register("load", OpLoad); Register("store", OpStore);
  Register("where", OpWhere); Register("known", OpKnown); Register("undef", OpUndef);
  Register("currentdict", OpCurrentDict); Register("countdictstack", OpCountDictStack);
  Register("dictstack", OpDictStack); Register("cleardictstack", OpClearDictStack);
  Register("maxlength", OpMaxLength);
  Register("systemdict", OpSystemDict); Register("userdict", OpUserDict);
  Register("globaldict", OpUserDict); Register("errordict", OpErrorDict);
  Register("$error", OpErrorInfo); Register("FontDirectory", OpFontDirectory);
  Register("statusdict", OpStatusDict);

  Register("array", OpArray); Register("string", OpString); Register("length", OpLength);
  Register("get", OpGet); Register("put", OpPut); Register("getinterval", OpGetInterval);
  Register("putinterval", OpPutInterval); Register("aload", OpAload);
  Register("astore", OpAstore); Register("search", OpSearch);
  Register("anchorsearch", OpAnchorSearch);

  Register("type", OpType); Register("xcheck", OpXcheck); Register("cvx", OpCvx);
  Register("cvlit", OpCvlit); Register("cvn", OpCvn); Register("cvi", OpCvi);
  Register("cvr", OpCvr); Register("cvs", OpCvs); Register("cvrs", OpCvrs);
  Register("bind", OpBind);
  Register("readonly", OpAccess); Register("executeonly", OpAccess);
  Register("noaccess", OpAccess); Register("rcheck", OpCheckAccess);
  Register("wcheck", OpCheckAccess);

  Register("languagelevel", OpLanguageLevel); Register("version", OpVersion);
  Register("usertime", OpZero); Register("realtime", OpZero);
  Register("vmstatus", OpVmStatus);
  Register("currentglobal", OpFalseResult); Register("setglobal", OpPopBool);
  Register("currentpacking", OpFalseResult); Register("setpacking", OpPopBool);
  Register("gcheck", OpCheckAccess);
  Register("currentsystemparams", OpCurrentSystemParams);
  Register("setuserparams", OpSetUserParams);
  Register("print", OpPrintOne); Register("=", OpPrintOne); Register("==", OpPrintOne);
  Register("pstack", OpNothing); Register("stack", OpNothing); Register("flush", OpNothing);

  Register("gsave", OpGsave); Register("grestore", OpGrestore);
  Register("grestoreall", OpGrestoreAll); Register("save", OpSave);
  Register("restore", OpRestore); Register("initgraphics", OpInitGraphics);
  Register("setlinewidth", OpSetLineWidth); Register("currentlinewidth", OpCurrentLineWidth);
  Register("setlinecap", OpSetLineCap); Register("currentlinecap", OpCurrentLineCap);
  Register("setlinejoin", OpSetLineJoin); Register("currentlinejoin", OpCurrentLineJoin);
  Register("setmiterlimit", OpSetMiterLimit); Register("currentmiterlimit", OpCurrentMiterLimit);
  Register("setdash", OpSetDash); Register("currentdash", OpCurrentDash);
  Register("setflat", OpSetFlat); Register("currentflat", OpCurrentFlat);
  Register("setstrokeadjust", OpSetStrokeAdjust);
  Register("currentstrokeadjust", OpCurrentStrokeAdjust);
  Register("setoverprint", OpSetOverprint); Register("currentoverprint", OpCurrentOverprint);

  Register("matrix", OpMatrix); Register("identmatrix", OpIdentMatrix);
  Register("currentmatrix", OpCurrentMatrix); Register("defaultmatrix", OpDefaultMatrix);
  Register("setmatrix", OpSetMatrix); Register("initmatrix", OpInitMatrix);
  Register("translate", OpTranslate); Register("scale", OpScale);
  Register("rotate", OpRotate); Register("concat", OpConcat);
  Register("concatmatrix", OpConcatMatrix); Register("invertmatrix", OpInvertMatrix);
  Register("transform", OpTransform); Register("itransform", OpItransform);
  Register("dtransform", OpDtransform); Register("idtransform", OpIdtransform);

  Register("newpath", OpNewPath); Register("moveto", OpMoveTo);
  Register("rmoveto", OpRMoveTo); Register("lineto", OpLineTo);
  Register("rlineto", OpRLineTo); Register("curveto", OpCurveTo);
  Register("rcurveto", OpRCurveTo); Register("arc", OpArc); Register("arcn", OpArcn);
  Register("arct", OpArct); Register("arcto", OpArcto);
  Register("closepath", OpClosePath); Register("currentpoint", OpCurrentPoint);
  Register("pathbbox", OpPathBBox); Register("flattenpath", OpFlattenPath);
  Register("pathforall", OpPathForall);
  Register("fill", OpFill); Register("eofill", OpEofill); Register("stroke", OpStroke);
  Register("clip", OpClip); Register("eoclip", OpEoclip);
  Register("rectfill", OpRectFill); Register("rectstroke", OpRectStroke);
  Register("rectclip", OpRectClip);
  Register("showpage", OpShowPage); Register("copypage", OpNothing);
  Register("erasepage", OpNothing);

  Register("setgray", OpSetGray); Register("setrgbcolor", OpSetRGBColor);
  Register("setcmykcolor", OpSetCMYKColor); Register("sethsbcolor", OpSetHSBColor);
  Register("currentgray", OpCurrentGray); Register("currentrgbcolor", OpCurrentRGBColor);
  Register("currentcmykcolor", OpCurrentCMYKColor);
  Register("setcolorspace", OpSetColorSpace); Register("currentcolorspace", OpCurrentColorSpace);
  Register("setcolor", OpSetColor); Register("currentcolor", OpCurrentColor);
  Register("makepattern", OpMakePattern);

  Register("findfont", OpFindFont); Register("scalefont", OpScaleFont);
  Register("makefont", OpMakeFont); Register("setfont", OpSetFont);
  Register("currentfont", OpCurrentFont); Register("definefont", OpDefineFont);
  Register("stringwidth", OpStringWidth); Register("show", OpShow);
  Register("charpath", OpCharPath); Register("glyphshow", OpGlyphShow)
END Operators;

(* the errors errordict has a procedure for: stop, each *)
PROCEDURE Errors;
  CONST n = 26;
  VAR o: Object; k: INTEGER; s: ARRAY n OF ARRAY 24 OF CHAR;
BEGIN
  s[0] := "dictfull"; s[1] := "dictstackoverflow"; s[2] := "dictstackunderflow";
  s[3] := "execstackoverflow"; s[4] := "invalidaccess"; s[5] := "invalidexit";
  s[6] := "invalidfileaccess"; s[7] := "invalidfont"; s[8] := "invalidrestore";
  s[9] := "ioerror"; s[10] := "limitcheck"; s[11] := "nocurrentpoint";
  s[12] := "rangecheck"; s[13] := "stackoverflow"; s[14] := "stackunderflow";
  s[15] := "syntaxerror"; s[16] := "timeout"; s[17] := "typecheck";
  s[18] := "undefined"; s[19] := "undefinedfilename"; s[20] := "undefinedresult";
  s[21] := "unmatchedmark"; s[22] := "unregistered"; s[23] := "VMerror";
  s[24] := "interrupt"; s[25] := "configurationerror";
  IF ~DictGet(systemdict, ".errorhandler", o) THEN HALT(105) END;
  FOR k := 0 TO n - 1 DO DictPut(errordict, s[k], o) END;
  (* handleerror, which the top level runs and polout does not *)
  DictPut(errordict, "handleerror", o)
END Errors;

(* Init(d): a new interpreter, its painting done by d *)
PROCEDURE Init*(d: Device);
  VAR k: INTEGER; o: Object;
BEGIN
  FOR k := 0 TO nameBuckets - 1 DO names[k] := NIL END;
  nNames := 0;
  vmLevel := 0; journal := NIL;
  NEW(ostack, maxOperands); osp := 0;
  systemdict := NewDict(400); userdict := NewDict(200);
  errordict := NewDict(40); errorInfo := NewDict(16);
  fontDirectory := NewDict(16); statusdict := NewDict(4);
  dstack[0] := systemdict; dstack[1] := userdict; dsp := 2;
  FOR k := 2 TO maxDicts - 1 DO dstack[k] := NIL END;
  NEW(ops, 256); nOps := 0;
  nameNewerror := Intern("newerror"); nameErrorname := Intern("errorname");
  nameCommand := Intern("command"); nameFontName := Intern("FontName");
  nameFontMatrix := Intern("FontMatrix"); nameFID := Intern("FID");
  nameFontType := Intern("FontType"); namePaintProc := Intern("PaintProc");
  nameImplementation := Intern("Implementation"); nameEncoding := Intern("Encoding");
  Operators;
  Errors;
  MakeBool(FALSE, o); NamePut(errorInfo, nameNewerror, o);
  MakeNull(o); NamePut(errorInfo, nameErrorname, o); NamePut(errorInfo, nameCommand, o);
  unwind := none; errName := NIL; depth := 0; steps := 0;
  randSeed := 1; maxSteps := defaultSteps;
  dev := d;
  Identity(defaultMatrix);
  NEW(gs); InitState(gs); gs.depth := 0; gs.saved := NIL;
  expr := NIL
END Init;

PROCEDURE SetDevice*(d: Device);
BEGIN dev := d
END SetDevice;

PROCEDURE CurrentDevice*(): Device;
BEGIN RETURN dev
END CurrentDevice;

BEGIN
  LS.Clear(why)
END LoutPS.
