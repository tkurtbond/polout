MODULE LoutPSTest;
(* Tests of LoutPS, the PostScript interpreter. Each operator's result
   is what ghostscript 10.06.0 gives for the same text (gs -dNODISPLAY,
   the stack printed with ==, 2026-12-04), with reals shown as cvs
   gives them, but for an error's message, which is polout's, integers
   past 32 bits, which ghostscript keeps, and what depends on the
   device: the default matrix, here the identity, and fonts, here a
   device's whose glyphs are 500 wide and 700 high. Then each
   of the packages' prologues, data/include/*.lpg, is run, as polout
   runs them in PDF, and must run without an error. *)

IMPORT Out, LS := LoutStrings, LoutLibc, IO := LoutIO, PS := LoutPS,
  LoutPostScript;

TYPE
  (* a device whose fonts have every glyph 500 wide and 700 high *)
  Device = POINTER TO RECORD (PS.DeviceDesc) painted: INTEGER END;

VAR failures: INTEGER; dev: Device;

PROCEDURE (d: Device) Width*(f: PS.Font; s: ARRAY OF CHAR; VAR w: REAL): BOOLEAN;
BEGIN w := 500.0 * LS.Length(s); RETURN TRUE
END Width;

PROCEDURE (d: Device) InkBox*(f: PS.Font; s: ARRAY OF CHAR;
    VAR llx, lly, urx, ury: REAL): BOOLEAN;
BEGIN llx := 0; lly := 0; urx := 500.0 * LS.Length(s); ury := 700; RETURN TRUE
END InkBox;

PROCEDURE (d: Device) Paint*(g: PS.GState; how: INTEGER);
BEGIN INC(d.painted)
END Paint;

PROCEDURE Report(ok: BOOLEAN; name: ARRAY OF CHAR);
BEGIN
  IF ok THEN Out.String("ok   - ") ELSE Out.String("FAIL - "); INC(failures) END;
  Out.String(name); Out.Ln
END Report;

(* o as == prints it, mostly *)
PROCEDURE Show(VAR o: PS.Object; VAR b: LS.Buffer; level: INTEGER);
  VAR s: ARRAY 40 OF CHAR; t: LS.Buffer; k: LONGINT; e: PS.Object;
BEGIN
  CASE o.type OF
  | PS.integertype: LS.Int(b, o.i)
  | PS.realtype: LoutLibc.PsReal(o.r, s); LS.Append(b, s)
  | PS.booleantype: IF o.i # 0 THEN LS.Append(b, "true") ELSE LS.Append(b, "false") END
  | PS.nametype:
      IF ~o.x THEN LS.Char(b, "/") END;
      PS.TextOf(o, t); LS.Append(b, t.s^)
  | PS.stringtype: PS.TextOf(o, t); LS.Char(b, "("); LS.Append(b, t.s^); LS.Char(b, ")")
  | PS.arraytype:
      IF o.x THEN LS.Char(b, "{") ELSE LS.Char(b, "[") END;
      FOR k := 0 TO o.len - 1 DO
        IF k > 0 THEN LS.Char(b, " ") END;
        IF level < 3 THEN PS.Elem(o, k, e); Show(e, b, level + 1) END
      END;
      IF o.x THEN LS.Char(b, "}") ELSE LS.Char(b, "]") END
  | PS.dicttype: LS.Append(b, "-dict-")
  | PS.marktype: LS.Append(b, "-mark-")
  | PS.nulltype: LS.Append(b, "null")
  | PS.operatortype: LS.Append(b, "--op--")
  ELSE LS.Append(b, "-other-")
  END
END Show;

(* text run in a fresh interpreter: the stack, bottom first, is want *)
PROCEDURE Is(text, want: ARRAY OF CHAR);
  VAR msg, b: LS.Buffer; res: INTEGER; k: LONGINT; o: PS.Object;
BEGIN
  PS.Init(dev);
  res := PS.Run(text, msg);
  LS.Clear(b);
  IF res # PS.ok THEN LS.Append(b, "error: "); LS.Append(b, msg.s^)
  ELSE
    FOR k := PS.Count() - 1 TO 0 BY -1 DO
      PS.Peek(k, o); Show(o, b, 0);
      IF k > 0 THEN LS.Char(b, " ") END
    END
  END;
  Report(LS.Equal(b.s^, want), text);
  IF ~LS.Equal(b.s^, want) THEN
    Out.String("  got:  "); Out.String(b.s^); Out.Ln;
    Out.String("  want: "); Out.String(want); Out.Ln
  END
END Is;

PROCEDURE Arithmetic;
BEGIN
  Is("1 2 add 5 3 sub 4 6 mul", "3 2 24");
  Is("2147483647 1 add", "2.14748e+09");
  Is("7 2 div 1 4 div 6 3 div", "3.5 0.25 2.0");
  Is("7 -2 mod -7 2 mod -7 2 idiv 7 2 idiv", "1 -1 -3 3");
  Is("2.5 round -2.5 round 2.5 floor -2.5 ceiling -2.7 truncate 3 round",
    "3.0 -2.0 2.0 -2.0 -2.0 3");
  Is("90 sin 90 cos 180 cos 270 sin 30 sin", "1.0 0.0 -1.0 -1.0 0.5");
  Is("1 2 atan 0 1 atan -1 0 atan", "26.5651 0.0 270.0");
  Is("16 sqrt 2 sqrt 2 10 exp 100 log 1 ln", "4.0 1.41421 1024.0 2.0 0.0");
  Is("5 neg -3 abs 2.5 neg", "-5 3 -2.5");
  Is("rand rand", "16807 282475249");
  Is("rand pop 1 srand rand rrand", "16807 16807");
  Is("16#ff 8#17 2#101 36#z", "255 15 5 35");
  Is("1.5e2 1. .5 -.5e1 +3 1E1", "150.0 1.0 0.5 -5.0 3 10.0");
  Is("1 3 div 1e10 0.00001 100000.0 1000000.0", "0.333333 1e+10 1e-05 100000.0 1e+06");
  Is("0 -1 mul 0.0 -1 mul", "0 0.0");
  Is("3 2 bitshift -8 -1 bitshift 12 10 and 12 10 or 12 10 xor 5 not",
    "12 -4 8 14 6 -6");
  Is("1 0 div", "error: undefinedresult in div");
  Is("0 0 atan", "error: undefinedresult in atan")
END Arithmetic;

PROCEDURE Relations;
BEGIN
  Is("(abc) /abc eq 1 1.0 eq (a) (b) lt 2 1 gt 1 2 ne", "true true true true true");
  Is("true false and true false or true not", "false true false");
  Is("/a type /a type xcheck 1 type 1.0 type (x) type [] type", "nametype true integertype realtype stringtype arraytype")
END Relations;

PROCEDURE Stack;
BEGIN
  Is("1 2 3 3 1 roll", "3 1 2");
  Is("1 2 3 3 -1 roll", "2 3 1");
  Is("1 2 exch dup 2 index", "2 1 1 2");
  Is("1 2 3 2 copy count", "1 2 3 2 3 5");
  Is("mark 1 2 counttomark", "-mark- 1 2 2");
  Is("1 mark 2 3 cleartomark", "1");
  Is("[1 2 3] length [1 [2]] 1 get 0 get", "3 2");
  Is("pop", "error: stackunderflow in pop")
END Stack;

PROCEDURE Control;
BEGIN
  Is("0 1 1 4 {add} for", "10");
  Is("0 0 0.5 1 {add} for", "1.5");
  Is("0 3 {1 add} repeat", "3");
  Is("0 {1 add dup 5 eq {exit} if} loop", "5");
  Is("true {1} {2} ifelse false {3} if", "1");
  Is("0 [1 2 3] {add} forall 0 (ab) {add} forall", "6 195");
  Is("{1 0 div} stopped", "1 0 true");
  Is("{1 2} stopped", "1 2 false");
  Is("{stop} stopped {exit} loop", "true");
  Is("(1 2 add) cvx exec", "3");
  Is("foo", "error: undefined in foo");
  Is("/f {f} def f", "error: execstackoverflow in f");
  Is("errordict begin /undefined {pop 42} def end foo", "42");
  Is("$error /errorname get", "null");
  Is("{1 0 div} stopped pop pop pop $error /command get $error /errorname get",
    "--op-- /undefinedresult")
END Control;

PROCEDURE Dictionaries;
BEGIN
  Is("/x 5 def x x mul", "25");
  Is("<< /a 1 (b) 2 >> dup /a get exch /b get", "1 2");
  Is("5 dict maxlength 5 dict length", "5 0");
  Is("/d 1 dict def d /k 3 put d /k known d /z known", "true false");
  Is("/q 1 def 5 dict begin /q 2 store end q", "2");
  Is("/q where {pop 1} {0} ifelse", "0");
  Is("/d 2 dict def d 1.0 (one) put d 1 get", "(one)");
  Is("/p {add} bind def 1 2 p /p load 0 get type", "3 operatortype");
  Is("1 dict dup /a 1 put dup /a undef length", "0");
  (* restore undoes what was done to dictionaries since its save, but
     not to those made since *)
  Is("/a 1 def save /a 2 def /b 3 def restore a /b where", "1 false");
  Is("/a 1 def save currentdict /a undef restore a", "1");
  Is("save 1 dict dup /k 5 put exch restore /k get", "5");
  Is("save save exch restore restore", "error: invalidrestore in restore");
  Is("/a 1 def save /a 2 def save /a 3 def exch restore pop a", "1")
END Dictionaries;

PROCEDURE Strings;
BEGIN
  Is("(hello) 1 3 getinterval", "(ell)");
  Is("3 4 string cvs 1.5 10 string cvs /n 5 string cvs", "(3) (1.5) (n)");
  Is("(a.b) (.) search", "(b) (.) (a) true");
  Is("(a.b) (a) anchorsearch (x) (y) search", "(.b) (a) true (x) false");
  Is("(a\(b\)c\101\n) length (a(b)c) length <41 42> (AB) eq", "7 5 true");
  Is("(12) cvi (3.5) cvr (2.7) cvi -2.7 cvi (x) cvn", "12 3.5 2 -2 /x");
  Is("255 16 3 string cvrs", "(FF)");
  Is("(abc) dup 0 88 put", "(Xbc)");
  Is("/s (abcde) def s 1 (XY) putinterval s", "(aXYde)");
  Is("[1 2] aload pop 3 2 array astore", "1 [2 3]")
END Strings;

PROCEDURE Matrices;
BEGIN
  Is("matrix currentmatrix", "[1.0 0.0 0.0 1.0 0.0 0.0]");
  Is("10 20 translate 0 0 transform", "10.0 20.0");
  Is("2 3 scale 1 1 transform 4 6 itransform", "2.0 3.0 2.0 2.0");
  Is("90 rotate 1 0 transform", "0.0 1.0");
  Is("10 0 matrix translate 2 2 matrix scale matrix concatmatrix",
    "[2.0 0.0 0.0 2.0 20.0 0.0]");
  Is("[2 0 0 4 10 20] matrix invertmatrix", "[0.5 0.0 0.0 0.25 -5.0 -5.0]");
  Is("gsave 5 5 translate grestore 0 0 transform", "0.0 0.0")
END Matrices;

PROCEDURE Paths;
BEGIN
  Is("newpath 0 0 moveto 10 0 lineto 10 5 lineto pathbbox", "0.0 0.0 10.0 5.0");
  Is("newpath 0 0 10 0 90 arc currentpoint", "0.0 10.0");
  Is("newpath 1 1 moveto 2 3 rlineto currentpoint closepath currentpoint", "3.0 4.0 1.0 1.0");
  Is("newpath 0 0 lineto", "error: nocurrentpoint in lineto");
  Is("2 2 scale newpath 1 1 moveto currentpoint", "1.0 1.0");
  Is("newpath 0 0 moveto 0 10 10 10 5 arct currentpoint", "5.0 10.0");
  Is("newpath 0 0 moveto 1 0 lineto 1 1 lineto closepath 0 {pop pop 1 add} {pop pop 1 add} {6 {pop} repeat} {1 add} pathforall",
    "4");
  dev.painted := 0;
  Is("newpath 0 0 moveto 1 1 lineto stroke 0 0 1 1 rectfill", "");
  Report(dev.painted = 2, "stroke and rectfill reach the device")
END Paths;

PROCEDURE Colours;
BEGIN
  Is("1 0 0 0 setcmykcolor currentrgbcolor", "0.0 1.0 1.0");
  Is("0.5 setgray currentgray currentrgbcolor", "0.5 0.5 0.5 0.5");
  Is("0 1 1 sethsbcolor currentrgbcolor", "1.0 0.0 0.0");
  Is("/DeviceRGB setcolorspace 0.1 0.2 0.3 setcolor currentcolor", "0.1 0.2 0.3");
  Is("[/Pattern /DeviceGray] setcolorspace currentcolorspace 0 get", "/Pattern");
  (* An underlying space as an array, as LoutSetCCSP makes it *)
  Is("[/Pattern [/DeviceRGB]] setcolorspace currentcolorspace 0 get", "/Pattern");
  Is("<< /PatternType 1 /PaintType 1 /TilingType 1 /BBox [0 0 1 1] /XStep 1 /YStep 1 /PaintProc {pop} >> matrix makepattern /Implementation known",
    "true")
END Colours;

PROCEDURE Fonts;
BEGIN
  Is("/Times-Roman findfont 10 scalefont setfont (ab) stringwidth", "10.0 0.0");
  Is("/Times-Roman findfont dup /FontName get exch /FontMatrix get", "/Times-Roman [0.001 0.0 0.0 0.001 0.0 0.0]");
  Is("/Times-Roman findfont 10 scalefont setfont 0 0 moveto (ab) show currentpoint", "10.0 0.0");
  Is("/Times-Roman findfont 10 scalefont setfont newpath 0 0 moveto (ab) true charpath pathbbox",
    "0.0 0.0 10.0 7.0");
  Is("/F /Times-Roman findfont definefont pop /F findfont /FontName get", "/Times-Roman")
END Fonts;

PROCEDURE Limits;
  VAR msg: LS.Buffer; res: INTEGER;
BEGIN
  PS.Init(dev); PS.SetLimit(100000);
  res := PS.Run("{} loop", msg);
  Report((res = PS.aborted) & (PS.steps > 100000), "a loop without end is ended")
END Limits;

(* z49's prologue, then each package's, run as polout runs them in PDF *)
PROCEDURE Prologues;
  VAR names: ARRAY 6 OF ARRAY 16 OF CHAR; k: INTEGER; f: IO.File; b, line, msg: LS.Buffer;
    res: INTEGER;
BEGIN
  names[0] := "bsf.lpg"; names[1] := "diagf.lpg"; names[2] := "figf.lpg";
  names[3] := "graphf.lpg"; names[4] := "pief.lpg"; names[5] := "tabf.lpg";
  PS.Init(dev);
  LoutPostScript.StartUp(b);
  res := PS.Run(b.s^, msg);
  Report((res = PS.ok) & (PS.Count() = 0), "z49's prologue, LoutStartUp");
  IF res # PS.ok THEN Out.String("  "); Out.String(msg.s^); Out.Ln END;
  Report((PS.Run("1 0 0 LoutSetRGBColor currentrgbcolor 2 in", msg) = PS.ok)
    & (PS.Count() = 4), "its procedures");
  PS.SetCount(0);
  FOR k := 0 TO LEN(names) - 1 DO
    LS.Clear(line); LS.Append(line, "../../data/include/"); LS.Append(line, names[k]);
    f := IO.Open(line.s^, "r");
    IF f # NIL THEN
      LS.Clear(b);
      WHILE IO.ReadLine(f, line) DO LS.Append(b, line.s^); LS.Char(b, 0AX) END;
      IF IO.Close(f) THEN END;
      res := PS.Run(b.s^, msg);
      Report((res = PS.ok) & (PS.Count() = 0), names[k]);
      IF res # PS.ok THEN Out.String("  "); Out.String(msg.s^); Out.Ln END
    END
  END
END Prologues;

BEGIN
  failures := 0;
  NEW(dev); dev.painted := 0;
  Arithmetic; Relations; Stack; Control; Dictionaries; Strings; Matrices;
  Paths; Colours; Fonts; Limits; Prologues;
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END LoutPSTest.
