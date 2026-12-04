MODULE LoutPDFTexture;
(* LoutPDFTexture: textures in PDF (PLAN.md, Phase 14.1.5, decision
   20). A texture is the PostScript that coltex's @TextureCommand
   writes, in every back end:

     scale hscale vscale angle hshift vshift painttype bbox xstep ystep
     { paint procedure } LoutMakeTexture LoutSetTexture

   or null LoutSetTexture, or LoutTextureSolid, its lengths in Lout's
   units (1 pt is 20) and, from its options, in @Graphic's keywords
   (__mul(__pt, 2)). Make evaluates that text with a small PostScript
   of the operators coltex's textures use, and a few of their kin, and
   turns the paint procedure into the content stream of a PDF tiling
   pattern (LoutPDFWriter.Pattern); a text it cannot evaluate is not
   drawn, and the back end says so (LoutPDF).

   The paint procedure's paths are kept until they are painted, as PDF
   allows nothing between a path and its painting; charpath adds no
   path, as only the font's metrics are known here, but its ink's box
   for pathbbox, which is all the string texture asks of it.

   New code for polout, under the GNU General Public License, version
   3 or later (COPYING). *)

IMPORT LoutLibc, LS := LoutStrings, W := LoutPDFWriter, Fonts := LoutFonts;

CONST
  (* what Make found *)
  bad* = 0; solid* = 1; pattern* = 2;

  (* the kinds of values *)
  num = 0; mark = 1; array = 2; proc = 3; name = 4; string = 5;
  bool = 6; null = 7; font = 8; pat = 9; dict = 10;

  maxStack = 64;
  maxArray = 16;

TYPE
  Value = RECORD
    kind: INTEGER;
    r: REAL;                       (* num; font: its size *)
    a: ARRAY maxArray OF REAL;     (* array *)
    n: INTEGER;                    (* array: its length *)
    from, to: LONGINT;             (* proc: its text, s[from .. to-1] *)
    s, raw: LS.String;             (* name, font: the name; string, and
                                      raw its PostScript form *)
    b: BOOLEAN;                    (* bool *)
    p: W.Pattern                   (* pat *)
  END;

VAR
  stack: ARRAY maxStack OF Value;
  sp: INTEGER;
  failed: BOOLEAN;
  why: LS.Buffer;
  result: INTEGER;
  made: W.Pattern;
  painting: BOOLEAN;               (* in the paint procedure *)

  (* the paint procedure's state *)
  content, path: LS.Buffer;
  cp, hasBox, charPath: BOOLEAN;
  cpx, cpy, startx, starty: REAL;  (* the current point; its subpath's *)
  llx, lly, urx, ury: REAL;        (* the path's box, for pathbbox *)
  fontName, patFont: LS.String;    (* the current font; the pattern's *)
  fontSize: REAL;

PROCEDURE Fail(msg, arg: ARRAY OF CHAR);
BEGIN
  IF ~failed THEN
    failed := TRUE; LS.Clear(why); LS.Append(why, msg); LS.Append(why, arg)
  END
END Fail;

(* The operand stack *)

PROCEDURE Push(VAR v: Value);
BEGIN
  IF sp >= maxStack THEN Fail("stack overflow", "")
  ELSE stack[sp] := v; INC(sp)
  END
END Push;

(* Every number is pushed with a float's precision, as gs keeps it, so
   that i386's x87, which computes in more, gives the same sums. *)
PROCEDURE PushNum(r: REAL);
  VAR v: Value;
BEGIN v.kind := num; v.r := LoutLibc.Float(r); Push(v)
END PushNum;

PROCEDURE PushKind(kind: INTEGER);
  VAR v: Value;
BEGIN v.kind := kind; Push(v)
END PushKind;

(* Pop(kind, op, v): the top of the stack, which must be of kind, or -1
   for any kind, into v; op the operator that needs it *)
PROCEDURE Pop(kind: INTEGER; op: ARRAY OF CHAR; VAR v: Value): BOOLEAN;
BEGIN
  IF failed THEN RETURN FALSE
  ELSIF sp = 0 THEN Fail("stack underflow in ", op); RETURN FALSE
  ELSIF (kind >= 0) & (stack[sp - 1].kind # kind) THEN
    Fail("type check in ", op); RETURN FALSE
  ELSE DEC(sp); v := stack[sp]; RETURN TRUE
  END
END Pop;

PROCEDURE PopNum(op: ARRAY OF CHAR; VAR r: REAL): BOOLEAN;
  VAR v: Value;
BEGIN
  IF Pop(num, op, v) THEN r := v.r; RETURN TRUE ELSE RETURN FALSE END
END PopNum;

PROCEDURE Pop2(op: ARRAY OF CHAR; VAR x, y: REAL): BOOLEAN;
BEGIN RETURN PopNum(op, y) & PopNum(op, x)
END Pop2;

(* Output *)

(* r with up to three decimals, as few as it needs *)
PROCEDURE Num(VAR b: LS.Buffer; r: REAL);
  VAR t: LS.Buffer; i: LONGINT;
BEGIN
  LS.Clear(t); LS.Fixed(t, r, 3);
  i := t.len;
  WHILE t.s[i - 1] = "0" DO DEC(i) END;
  IF t.s[i - 1] = "." THEN DEC(i) END;
  t.s[i] := 0X;
  IF (t.s[0] = "-") & (t.s[1] = "0") & (t.s[2] = 0X) THEN t.s[0] := "0"; t.s[1] := 0X END;
  LS.Append(b, t.s^)
END Num;

PROCEDURE Point(VAR b: LS.Buffer; x, y: REAL; op: ARRAY OF CHAR);
BEGIN Num(b, x); LS.Char(b, " "); Num(b, y); LS.Char(b, " "); LS.Append(b, op)
END Point;

PROCEDURE Box(x, y: REAL);
BEGIN
  IF ~hasBox THEN llx := x; lly := y; urx := x; ury := y; hasBox := TRUE
  ELSE
    IF x < llx THEN llx := x END; IF y < lly THEN lly := y END;
    IF x > urx THEN urx := x END; IF y > ury THEN ury := y END
  END
END Box;

PROCEDURE NewPath;
BEGIN LS.Clear(path); cp := FALSE; hasBox := FALSE; charPath := FALSE
END NewPath;

PROCEDURE MoveTo(x, y: REAL);
BEGIN
  Point(path, x, y, "m "); cpx := x; cpy := y; startx := x; starty := y;
  cp := TRUE
END MoveTo;

(* A segment's start is in the box, but not a moveto's point alone,
   which the next moveto would replace *)
PROCEDURE LineTo(x, y: REAL);
BEGIN
  Box(cpx, cpy); Box(x, y);
  Point(path, x, y, "l "); cpx := x; cpy := y
END LineTo;

PROCEDURE CurveTo(x1, y1, x2, y2, x3, y3: REAL);
BEGIN
  Box(cpx, cpy); Box(x1, y1); Box(x2, y2); Box(x3, y3);
  Point(path, x1, y1, ""); LS.Char(path, " ");
  Point(path, x2, y2, ""); LS.Char(path, " ");
  Point(path, x3, y3, "c "); cpx := x3; cpy := y3
END CurveTo;

(* arc and arcn: Bézier curves of at most 90 degrees each *)
PROCEDURE Arc(cx, cy, r, a1, a2: REAL; neg: BOOLEAN);
  VAR n, i: INTEGER; d, a, b, k, x0, y0, x3, y3: REAL;
BEGIN
  IF neg THEN WHILE a2 > a1 DO a2 := a2 - 360 END
  ELSE WHILE a2 < a1 DO a2 := a2 + 360 END
  END;
  x0 := cx + r * LoutLibc.CosDeg(a1); y0 := cy + r * LoutLibc.SinDeg(a1);
  IF cp THEN LineTo(x0, y0) ELSE MoveTo(x0, y0) END;
  n := SHORT(ENTIER(ABS(a2 - a1) / 90));
  IF n * 90 < ABS(a2 - a1) THEN INC(n) END;
  IF n > 0 THEN
    d := (a2 - a1) / n;
    k := 4 / 3 * LoutLibc.SinDeg(d / 4) / LoutLibc.CosDeg(d / 4) * r;
    FOR i := 0 TO n - 1 DO
      a := a1 + i * d; b := a + d;
      x0 := cx + r * LoutLibc.CosDeg(a); y0 := cy + r * LoutLibc.SinDeg(a);
      x3 := cx + r * LoutLibc.CosDeg(b); y3 := cy + r * LoutLibc.SinDeg(b);
      CurveTo(x0 - k * LoutLibc.SinDeg(a), y0 + k * LoutLibc.CosDeg(a),
        x3 + k * LoutLibc.SinDeg(b), y3 - k * LoutLibc.CosDeg(b), x3, y3)
    END
  END
END Arc;

(* The path painted with op, and gone *)
PROCEDURE Paint(op: ARRAY OF CHAR);
BEGIN
  IF charPath THEN Fail("charpath painted by ", op)
  ELSE
    IF path.len > 0 THEN
      LS.Append(content, path.s^); LS.Append(content, op); LS.Char(content, 0AX)
    END;
    NewPath
  END
END Paint;

(* String constants *)

PROCEDURE IsDelim(c: CHAR): BOOLEAN;
BEGIN
  RETURN (c <= " ") OR (c = "(") OR (c = ")") OR (c = "[") OR (c = "]")
    OR (c = "{") OR (c = "}") OR (c = "/") OR (c = "<") OR (c = ">")
    OR (c = "%")
END IsDelim;

(* The string at s[pos] = "(", to its ")": raw as written, which PDF's
   literal strings share, and its characters *)
PROCEDURE ReadString(VAR s: ARRAY OF CHAR; VAR pos: LONGINT; to: LONGINT;
    VAR raw, text: LS.String): BOOLEAN;
  VAR depth, d: INTEGER; start: LONGINT; t: LS.Buffer; c: CHAR; code: INTEGER;
BEGIN
  start := pos; INC(pos); depth := 1; LS.Clear(t);
  WHILE (pos < to) & (depth > 0) DO
    c := s[pos]; INC(pos);
    IF c = "\" THEN
      IF pos >= to THEN RETURN FALSE END;
      c := s[pos]; INC(pos);
      IF (c >= "0") & (c <= "7") THEN
        code := ORD(c) - ORD("0"); d := 1;
        WHILE (d < 3) & (pos < to) & (s[pos] >= "0") & (s[pos] <= "7") DO
          code := code * 8 + ORD(s[pos]) - ORD("0"); INC(pos); INC(d)
        END;
        LS.Char(t, CHR(code MOD 256))
      ELSIF c = "n" THEN LS.Char(t, 0AX)
      ELSIF c = "t" THEN LS.Char(t, 9X)
      ELSIF c = "r" THEN LS.Char(t, 0DX)
      ELSE LS.Char(t, c)
      END
    ELSIF c = "(" THEN INC(depth); LS.Char(t, c)
    ELSIF c = ")" THEN
      DEC(depth);
      IF depth > 0 THEN LS.Char(t, c) END
    ELSE LS.Char(t, c)
    END
  END;
  IF depth > 0 THEN RETURN FALSE END;
  text := LS.Result(t);
  LS.Clear(t);
  WHILE start < pos DO LS.Char(t, s[start]); INC(start) END;
  raw := LS.Result(t);
  RETURN TRUE
END ReadString;

(* A number, as PostScript writes the ones Lout does. The digits are
   only checked here: the value is the C library's (sscanf), which
   rounds correctly, since summing digits rounds differently on
   i386's x87 (0.886 was a float apart, on yishana and cymoril). *)
PROCEDURE Number(VAR tok: ARRAY OF CHAR; VAR r: REAL): BOOLEAN;
  VAR i: INTEGER; digits: BOOLEAN;
BEGIN
  i := 0; digits := FALSE; r := 0;
  IF (tok[0] = "-") OR (tok[0] = "+") THEN INC(i) END;
  WHILE (tok[i] >= "0") & (tok[i] <= "9") DO INC(i); digits := TRUE END;
  IF tok[i] = "." THEN
    INC(i);
    WHILE (tok[i] >= "0") & (tok[i] <= "9") DO INC(i); digits := TRUE END
  END;
  RETURN digits & (tok[i] = 0X) & LoutLibc.ScanReal(tok, 0, r)
END Number;

(* The unit named u, __pt and its kin, from LoutPDFWriter *)
PROCEDURE Unit(u: ARRAY OF CHAR): REAL;
  VAR t: LS.Buffer; pos: LONGINT; v: REAL;
BEGIN
  LS.Clear(t); LS.Append(t, "__"); LS.Append(t, u); pos := 0;
  W.EvalExpr(t.s^, pos, v);
  RETURN v
END Unit;

(* Matrices, as PostScript's: a then b *)
PROCEDURE Mul(VAR a, b, m: ARRAY OF REAL);
  VAR r: ARRAY 6 OF REAL; i: INTEGER;
BEGIN
  r[0] := a[0] * b[0] + a[1] * b[2]; r[1] := a[0] * b[1] + a[1] * b[3];
  r[2] := a[2] * b[0] + a[3] * b[2]; r[3] := a[2] * b[1] + a[3] * b[3];
  r[4] := a[4] * b[0] + a[5] * b[2] + b[4];
  r[5] := a[4] * b[1] + a[5] * b[3] + b[5];
  (* with a float's precision, as PushNum's numbers *)
  FOR i := 0 TO 5 DO m[i] := LoutLibc.Float(r[i]) END
END Mul;

PROCEDURE Set(VAR m: ARRAY OF REAL; a, b, c, d, e, f: REAL);
BEGIN m[0] := a; m[1] := b; m[2] := c; m[3] := d; m[4] := e; m[5] := f
END Set;

PROCEDURE ^ Run(VAR s: ARRAY OF CHAR; from, to: LONGINT);

(* LoutMakeTexture: the pattern, as the PostScript prologue's makes it *)
PROCEDURE MakeTexture(VAR s: ARRAY OF CHAR);
  VAR pr, bb: Value; ystep, xstep, ptype, vshift, hshift, angle, vscale,
    hscale, scale: REAL; t, r, sc, sc2, m: ARRAY 6 OF REAL; base, i: INTEGER;
    p: W.Pattern; d: Value;
BEGIN
  IF painting THEN Fail("LoutMakeTexture in a paint procedure", ""); RETURN END;
  IF Pop(proc, "LoutMakeTexture", pr) & PopNum("LoutMakeTexture", ystep)
      & PopNum("LoutMakeTexture", xstep) & Pop(array, "LoutMakeTexture", bb)
      & PopNum("LoutMakeTexture", ptype) & PopNum("LoutMakeTexture", vshift)
      & PopNum("LoutMakeTexture", hshift) & PopNum("LoutMakeTexture", angle)
      & PopNum("LoutMakeTexture", vscale) & PopNum("LoutMakeTexture", hscale)
      & PopNum("LoutMakeTexture", scale) THEN
    IF bb.n # 4 THEN Fail("range check in LoutMakeTexture", ""); RETURN END;
    IF (ptype # 1) & (ptype # 2) THEN Fail("range check in LoutMakeTexture", ""); RETURN END;
    IF (xstep = 0) OR (ystep = 0) THEN Fail("range check in LoutMakeTexture", ""); RETURN END;

    (* the paint procedure, run with the pattern's dictionary *)
    LS.Clear(content); NewPath; fontName := NIL; fontSize := 1; patFont := NIL;
    painting := TRUE; base := sp;
    d.kind := dict; Push(d);
    Run(s, pr.from, pr.to);
    painting := FALSE; sp := base;
    IF failed THEN RETURN END;

    NEW(p);
    p.paintType := SHORT(ENTIER(ptype));
    FOR i := 0 TO 3 DO p.bbox[i] := bb.a[i] END;
    p.xStep := xstep; p.yStep := ystep;
    (* translate, then rotate, then scale twice *)
    Set(t, 1, 0, 0, 1, hshift, vshift);
    Set(r, LoutLibc.CosDeg(angle), LoutLibc.SinDeg(angle),
      -LoutLibc.SinDeg(angle), LoutLibc.CosDeg(angle), 0, 0);
    Set(sc, hscale, 0, 0, vscale, 0, 0);
    Set(sc2, scale, 0, 0, scale, 0, 0);
    Mul(sc, sc2, m); Mul(r, m, m); Mul(t, m, m);
    FOR i := 0 TO 5 DO p.matrix[i] := m[i] END;
    p.content := LS.Result(content);
    p.font := patFont;
    d.kind := pat; d.p := p; Push(d)
  END
END MakeTexture;

(* The operator named op *)
PROCEDURE Op(VAR s: ARRAY OF CHAR; op: ARRAY OF CHAR);
  VAR x, y, x1, y1, x2, y2, r, a1, a2: REAL; v, w: Value; i: INTEGER;
    ilx, ily, iux, iuy, adv: INTEGER; b: LS.Buffer;

  PROCEDURE Is(t: ARRAY OF CHAR): BOOLEAN;
  BEGIN RETURN LS.Equal(op, t)
  END Is;

  PROCEDURE NeedPaint;
  BEGIN IF ~painting THEN Fail("graphics outside a paint procedure: ", op) END
  END NeedPaint;

  PROCEDURE NeedPoint(): BOOLEAN;
  BEGIN
    IF ~cp THEN Fail("no current point in ", op) END;
    RETURN cp
  END NeedPoint;

BEGIN
  (* arithmetic and the stack *)
  IF Is("add") THEN IF Pop2(op, x, y) THEN PushNum(x + y) END
  ELSIF Is("sub") THEN IF Pop2(op, x, y) THEN PushNum(x - y) END
  ELSIF Is("mul") THEN IF Pop2(op, x, y) THEN PushNum(x * y) END
  ELSIF Is("div") THEN
    IF Pop2(op, x, y) THEN
      IF y = 0 THEN Fail("undefined result in ", op) ELSE PushNum(x / y) END
    END
  ELSIF Is("neg") THEN IF PopNum(op, x) THEN PushNum(-x) END
  ELSIF Is("abs") THEN IF PopNum(op, x) THEN PushNum(ABS(x)) END
  ELSIF Is("sin") THEN IF PopNum(op, x) THEN PushNum(LoutLibc.SinDeg(x)) END
  ELSIF Is("cos") THEN IF PopNum(op, x) THEN PushNum(LoutLibc.CosDeg(x)) END
  ELSIF Is("dup") THEN IF Pop(-1, op, v) THEN Push(v); Push(v) END
  ELSIF Is("pop") THEN IF Pop(-1, op, v) THEN END
  ELSIF Is("exch") THEN IF Pop(-1, op, v) & Pop(-1, op, w) THEN Push(v); Push(w) END
  ELSIF Is("true") OR Is("false") THEN v.kind := bool; v.b := Is("true"); Push(v)
  ELSIF Is("null") THEN PushKind(null)

  (* lengths, as the PostScript prologue defines them *)
  ELSIF Is("pt") OR Is("in") OR Is("cm") OR Is("em") THEN
    IF PopNum(op, x) THEN PushNum(x * Unit(op)) END
  ELSIF Is("sp") THEN IF PopNum(op, x) THEN PushNum(x * Unit("louts")) END
  ELSIF Is("vs") THEN IF PopNum(op, x) THEN PushNum(x * Unit("loutv")) END
  ELSIF Is("ft") THEN IF PopNum(op, x) THEN PushNum(x * Unit("loutf")) END
  ELSIF Is("dg") THEN IF PopNum(op, x) THEN PushNum(x) END

  (* textures *)
  ELSIF Is("LoutMakeTexture") THEN MakeTexture(s)
  ELSIF Is("LoutSetTexture") THEN
    IF painting THEN Fail("LoutSetTexture in a paint procedure", "")
    ELSIF Pop(-1, op, v) THEN
      IF v.kind = null THEN result := solid; made := NIL
      ELSIF v.kind = pat THEN result := pattern; made := v.p
      ELSE Fail("type check in ", op)
      END
    END
  ELSIF Is("LoutTextureSolid") THEN
    IF painting THEN Fail("LoutTextureSolid in a paint procedure", "")
    ELSE result := solid; made := NIL
    END

  (* paths and painting *)
  ELSIF Is("moveto") THEN NeedPaint; IF Pop2(op, x, y) THEN MoveTo(x, y) END
  ELSIF Is("rmoveto") THEN
    NeedPaint; IF Pop2(op, x, y) & NeedPoint() THEN MoveTo(cpx + x, cpy + y) END
  ELSIF Is("lineto") THEN
    NeedPaint; IF Pop2(op, x, y) & NeedPoint() THEN LineTo(x, y) END
  ELSIF Is("rlineto") THEN
    NeedPaint; IF Pop2(op, x, y) & NeedPoint() THEN LineTo(cpx + x, cpy + y) END
  ELSIF Is("curveto") OR Is("rcurveto") THEN
    NeedPaint;
    IF Pop2(op, x, y) & Pop2(op, x2, y2) & Pop2(op, x1, y1) & NeedPoint() THEN
      IF Is("rcurveto") THEN
        x1 := cpx + x1; y1 := cpy + y1; x2 := cpx + x2; y2 := cpy + y2;
        x := cpx + x; y := cpy + y
      END;
      CurveTo(x1, y1, x2, y2, x, y)
    END
  ELSIF Is("arc") OR Is("arcn") THEN
    NeedPaint;
    IF PopNum(op, a2) & PopNum(op, a1) & PopNum(op, r) & Pop2(op, x, y) THEN
      Arc(x, y, r, a1, a2, Is("arcn"))
    END
  ELSIF Is("closepath") THEN
    NeedPaint;
    IF cp THEN LS.Append(path, "h "); cpx := startx; cpy := starty END
  ELSIF Is("newpath") THEN NeedPaint; NewPath
  ELSIF Is("fill") THEN NeedPaint; Paint("f")
  ELSIF Is("eofill") THEN NeedPaint; Paint("f*")
  ELSIF Is("stroke") THEN NeedPaint; Paint("S")
  ELSIF Is("setlinewidth") THEN
    NeedPaint;
    IF PopNum(op, x) THEN Num(content, x); LS.Append(content, " w") ; LS.Char(content, 0AX) END
  ELSIF Is("setlinecap") OR Is("setlinejoin") THEN
    NeedPaint;
    IF PopNum(op, x) THEN
      IF (x # 0) & (x # 1) & (x # 2) THEN Fail("range check in ", op)
      ELSE
        Num(content, x);
        IF Is("setlinecap") THEN LS.Append(content, " J") ELSE LS.Append(content, " j") END;
        LS.Char(content, 0AX)
      END
    END
  ELSIF Is("setdash") THEN
    NeedPaint;
    IF PopNum(op, x) & Pop(array, op, v) THEN
      LS.Char(content, "[");
      FOR i := 0 TO v.n - 1 DO
        IF i > 0 THEN LS.Char(content, " ") END;
        Num(content, v.a[i])
      END;
      LS.Append(content, "] "); Num(content, x); LS.Append(content, " d");
      LS.Char(content, 0AX)
    END

  (* text, for the string texture *)
  ELSIF Is("findfont") THEN
    NeedPaint;
    IF Pop(name, op, v) THEN v.kind := font; v.r := 1; Push(v) END
  ELSIF Is("scalefont") THEN
    NeedPaint;
    IF PopNum(op, x) & Pop(font, op, v) THEN v.r := v.r * x; Push(v) END
  ELSIF Is("setfont") THEN
    NeedPaint;
    IF Pop(font, op, v) THEN fontName := v.s; fontSize := v.r END
  ELSIF Is("show") THEN
    NeedPaint;
    IF Pop(string, op, v) & NeedPoint() THEN
      IF fontName = NIL THEN Fail("no current font in ", op)
      ELSIF (patFont # NIL) & ~LS.Equal(patFont^, fontName^) THEN
        Fail("a second font in ", op)
      ELSE
        patFont := fontName;
        LS.Clear(b); LS.Append(b, "BT /F1 "); Num(b, fontSize); LS.Append(b, " Tf ");
        Point(b, cpx, cpy, "Td "); LS.Append(b, v.raw^); LS.Append(b, " Tj ET");
        LS.Append(content, b.s^); LS.Char(content, 0AX);
        IF Fonts.InkBox(fontName^, v.s^, SHORT(ENTIER(fontSize + 0.5)),
            ilx, ily, iux, iuy, adv) THEN
          cpx := cpx + adv
        ELSE cp := FALSE
        END
      END
    END
  ELSIF Is("charpath") THEN
    NeedPaint;
    IF Pop(bool, op, w) & Pop(string, op, v) & NeedPoint() THEN
      IF fontName = NIL THEN Fail("no current font in ", op)
      ELSIF ~Fonts.InkBox(fontName^, v.s^, SHORT(ENTIER(fontSize + 0.5)),
          ilx, ily, iux, iuy, adv) THEN
        Fail("no metrics of font ", fontName^)
      ELSE
        IF v.s[0] # 0X THEN
          Box(cpx + ilx, cpy + ily); Box(cpx + iux, cpy + iuy); charPath := TRUE
        END;
        cpx := cpx + adv
      END
    END
  ELSIF Is("flattenpath") THEN NeedPaint
  ELSIF Is("pathbbox") THEN
    NeedPaint;
    IF ~hasBox THEN Fail("no current point in ", op)
    ELSE PushNum(llx); PushNum(lly); PushNum(urx); PushNum(ury)
    END
  ELSE Fail("unknown operator ", op)
  END
END Op;

(* Run(s, from, to): the PostScript of s[from .. to-1] *)
PROCEDURE Run(VAR s: ARRAY OF CHAR; from, to: LONGINT);
  VAR pos, start: LONGINT; c: CHAR; depth, i: INTEGER; v: Value;
    tok: ARRAY 64 OF CHAR; r: REAL; raw, text: LS.String;
BEGIN
  pos := from;
  LOOP
    WHILE (pos < to) & (s[pos] <= " ") DO INC(pos) END;
    IF failed OR (pos >= to) THEN EXIT END;
    c := s[pos];
    IF c = "{" THEN
      start := pos + 1; depth := 1; INC(pos);
      WHILE (pos < to) & (depth > 0) DO
        IF s[pos] = "{" THEN INC(depth)
        ELSIF s[pos] = "}" THEN DEC(depth)
        ELSIF s[pos] = "(" THEN
          IF ~ReadString(s, pos, to, raw, text) THEN Fail("unended string", ""); EXIT END;
          DEC(pos)
        END;
        INC(pos)
      END;
      IF depth > 0 THEN Fail("unended procedure", ""); EXIT END;
      v.kind := proc; v.from := start; v.to := pos - 1; Push(v)
    ELSIF c = "}" THEN Fail("unbalanced }", ""); EXIT
    ELSIF c = "[" THEN PushKind(mark); INC(pos)
    ELSIF c = "]" THEN
      INC(pos);
      i := sp - 1;
      WHILE (i >= 0) & (stack[i].kind = num) DO DEC(i) END;
      IF (i < 0) OR (stack[i].kind # mark) THEN Fail("unmatched mark or not a number in ]", ""); EXIT END;
      IF sp - 1 - i > maxArray THEN Fail("array too long", ""); EXIT END;
      v.kind := array; v.n := sp - 1 - i;
      FOR depth := 0 TO v.n - 1 DO v.a[depth] := stack[i + 1 + depth].r END;
      sp := i; Push(v)
    ELSIF c = "(" THEN
      IF ~ReadString(s, pos, to, raw, text) THEN Fail("unended string", ""); EXIT END;
      v.kind := string; v.s := text; v.raw := raw; Push(v)
    ELSIF (c = "_") & (pos + 1 < to) & (s[pos + 1] = "_") THEN
      W.EvalExpr(s, pos, r); PushNum(r)
    ELSIF (c = ")") OR (c = "<") OR (c = ">") OR (c = "%") THEN
      tok[0] := c; tok[1] := 0X; Fail("cannot read ", tok); EXIT
    ELSE
      IF c = "/" THEN INC(pos) END;
      i := 0;
      WHILE (pos < to) & ~IsDelim(s[pos]) DO
        IF i < LEN(tok) - 1 THEN tok[i] := s[pos]; INC(i) END;
        INC(pos)
      END;
      tok[i] := 0X;
      IF c = "/" THEN v.kind := name; v.s := LS.New(tok); Push(v)
      ELSIF Number(tok, r) THEN PushNum(r)
      ELSE Op(s, tok)
      END
    END
  END
END Run;

(* Make(text, p, msg): what the texture text is, solid, pattern (then
   p) or bad (then msg says why) *)
PROCEDURE Make*(VAR text: ARRAY OF CHAR; VAR p: W.Pattern;
    VAR msg: ARRAY OF CHAR): INTEGER;
BEGIN
  sp := 0; failed := FALSE; result := bad; made := NIL; painting := FALSE;
  Run(text, 0, LS.Length(text));
  IF ~failed & (result = bad) THEN Fail("no LoutSetTexture", "") END;
  p := NIL; msg[0] := 0X;
  IF failed THEN COPY(why.s^, msg); RETURN bad
  ELSE p := made; RETURN result
  END
END Make;

BEGIN
  LS.Clear(why)
END LoutPDFTexture.
