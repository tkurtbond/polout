MODULE LoutPDFDevice;
(* LoutPDFDevice: the painting of LoutPS, the PostScript interpreter,
   as PDF (PLAN.md, Phase 14.2.3). The interpreter keeps its paths in
   device space and gives a Device each painting, show, gsave and
   grestore, and each pattern made; this module's devices write them
   as a PDF content stream: Device into a buffer, which is a pattern's
   content (and the unit tests'), and Page into the page's stream,
   through LoutPDFWriter.

   Device space is the space the drawing starts in, base: for Page,
   the page's default space, with base the PDF writer's ctm at the
   drawing's start, which the stream's CTM is then; for a pattern, its
   own space. A path is written in base's coordinates, which the
   stream's CTM takes to the page; a stroke is too where the drawing's
   CTM is base's scaled, rotated or mirrored, with its line width and
   dash scaled with it, and otherwise in the drawing's user space,
   under a cm of its own, since PDF's line width is in user space as
   PostScript's is.

   The state PDF keeps (colour, line width, cap, join, miter limit,
   dash) is written only when a painting needs it changed, and kept on
   a stack that follows q and Q; a gsave's q is written only when
   something is painted inside it, as LoutPDFWriter drops an empty
   q ... Q. Text is shown with BT ... ET, in a font found by its
   PostScript name; text in a path (charpath) is painted as text in
   the rendering mode for its painting.

   What PDF cannot be made to draw here (a pattern in a pattern, a
   second font in a pattern, a pattern whose PaintProc fails) is not
   drawn, and noted, for the client's warning (Noted).

   Textures (PLAN.md, Phase 14.1.5): Texture runs coltex's texture
   command in the interpreter and gives the PDF pattern its
   LoutMakeTexture made, replacing 14.1.5's evaluator.

   New code for polout, under the GNU General Public License, version
   3 or later (COPYING). *)

IMPORT LoutLibc, LS := LoutStrings, PS := LoutPS, W := LoutPDFWriter,
  Fonts := LoutFonts, LoutPostScript;

CONST
  (* what Texture found *)
  bad* = 0; solid* = 1; pattern* = 2;

TYPE
  (* what PDF has been told, at one level of q *)
  State = RECORD
    written: BOOLEAN;     (* the q of this level has been written *)
    colour: LS.String;    (* the colour's operators, or NIL: unknown *)
    imp: PS.Ref;          (* a pattern colour's pattern *)
    lineWidth, miterLimit: REAL;
    lineCap, lineJoin: INTEGER;
    dash: LS.String       (* the d operator's operands *)
  END;
  States = POINTER TO ARRAY OF State;

  Device* = POINTER TO DeviceDesc;
  DeviceDesc* = RECORD (PS.DeviceDesc)
    base, inv: PS.Matrix;     (* device space to the stream's space *)
    st: States;               (* each level of gsave, which grows as
                                 needed: on a page each written q is
                                 closed when its level ends *)
    top: INTEGER;             (* st[top] now *)
    out*: LS.Buffer;          (* Device's stream *)
    font: LS.String;          (* Device's one font, /F1 *)
    uncoloured: BOOLEAN       (* an uncoloured pattern's, whose stream
                                 may set no colour *)
  END;

  Page* = POINTER TO PageDesc;
  (* The page's device, for the session: the interpreter's state lasts
     the page, as PostScript's does, and every q and Q of the page goes
     through it, Lout's own (external) as well as the interpreter's, so
     that each Q closes the level it should, however the two nest *)
  PageDesc* = RECORD (DeviceDesc)
    external: BOOLEAN         (* the gsave is Lout's, its q written now *)
  END;

  (* An EPS file's trial run's device (EPS): it paints nothing, and
     takes any font and pattern, as the page does, so that what fails
     in it is only what the page could not draw *)
  Trial = POINTER TO TrialDesc;
  TrialDesc = RECORD (DeviceDesc) END;

  (* a pattern made: its PDF form, and its matrix to device space *)
  Imp = POINTER TO ImpDesc;
  ImpDesc = RECORD (PS.RefDesc)
    p: W.Pattern;
    m: PS.Matrix
  END;

VAR
  noted: LS.Buffer;          (* the first thing not drawn *)
  qsave, qnl: LS.Buffer;     (* "q" and "Q", each a line *)
  started: BOOLEAN;          (* the interpreter has the prologue *)
  scratch: Device;           (* for texture commands, which paint nothing *)
  page: Page;                (* for @Graphic's text, painting the page *)
  pageSave: PS.Ref;          (* the page's pgsave, as BeginPage made it *)

(* ---------------------------------------------------------------- *)
(* Notes *)

PROCEDURE Note(what, arg: ARRAY OF CHAR);
BEGIN
  IF noted.len = 0 THEN LS.Append(noted, what); LS.Append(noted, arg) END
END Note;

(* Noted(msg): whether something was not drawn since the last call,
   and if so what, in msg *)
PROCEDURE Noted*(VAR msg: LS.Buffer): BOOLEAN;
  VAR any: BOOLEAN;
BEGIN
  LS.Clear(msg); any := noted.len > 0;
  IF any THEN LS.Append(msg, noted.s^); LS.Clear(noted) END;
  RETURN any
END Noted;

(* ---------------------------------------------------------------- *)
(* Numbers *)

(* r with up to decimals decimals, as few as it needs *)
PROCEDURE Num(VAR b: LS.Buffer; r: REAL; decimals: INTEGER);
  VAR t: LS.Buffer; i: LONGINT;
BEGIN
  LS.Clear(t); LS.Fixed(t, r, decimals);
  i := t.len;
  IF decimals > 0 THEN
    WHILE t.s[i - 1] = "0" DO DEC(i) END;
    IF t.s[i - 1] = "." THEN DEC(i) END
  END;
  t.s[i] := 0X;
  IF (t.s[0] = "-") & (t.s[1] = "0") & (t.s[2] = 0X) THEN t.s[0] := "0"; t.s[1] := 0X END;
  LS.Append(b, t.s^)
END Num;

PROCEDURE Point(VAR b: LS.Buffer; x, y: REAL);
BEGIN Num(b, x, 3); LS.Char(b, " "); Num(b, y, 3); LS.Char(b, " ")
END Point;

(* Four decimals, since a REAL holds about seven digits, and a text
   matrix's entries are sizes in points: six showed 120.000008 *)
PROCEDURE Mat(VAR b: LS.Buffer; VAR m: PS.Matrix);
  VAR k: INTEGER;
BEGIN
  FOR k := 0 TO 3 DO Num(b, m[k], 4); LS.Char(b, " ") END;
  Point(b, m[4], m[5])
END Mat;

(* s as a PDF string in font f: its glyphs' ids, if f is an OpenType
   or TrueType font that LoutPDFWriter embeds, else its codes *)
PROCEDURE Str(VAR b: LS.Buffer; VAR s: ARRAY OF CHAR; f: PS.Font);
  VAR k: LONGINT; c: CHAR;
BEGIN
  IF W.Text(f.name^, s, b) THEN RETURN END;
  LS.Char(b, "("); k := 0;
  WHILE s[k] # 0X DO
    c := s[k];
    IF (c = "(") OR (c = ")") OR (c = "\") THEN LS.Char(b, "\"); LS.Char(b, c)
    ELSIF (c < " ") OR (c > "~") THEN
      LS.Char(b, "\");
      LS.Char(b, CHR(ORD("0") + ORD(c) DIV 64));
      LS.Char(b, CHR(ORD("0") + ORD(c) DIV 8 MOD 8));
      LS.Char(b, CHR(ORD("0") + ORD(c) MOD 8))
    ELSE LS.Char(b, c)
    END;
    INC(k)
  END;
  LS.Char(b, ")")
END Str;

(* ---------------------------------------------------------------- *)
(* The device's output *)

(* Out(s): s into the stream *)
PROCEDURE (d: Device) Out*(s: ARRAY OF CHAR);
BEGIN LS.Append(d.out, s)
END Out;

(* FontRes(f, name): the resource name of font f in the stream; FALSE,
   and noted, if it can have none. A pattern's stream has one font,
   /F1, as LoutPDFWriter writes its resources *)
PROCEDURE (d: Device) FontRes*(f: PS.Font; VAR name: LS.Buffer): BOOLEAN;
BEGIN
  LS.Clear(name);
  IF d.font = NIL THEN d.font := f.name
  ELSIF ~LS.Equal(d.font^, f.name^) THEN
    Note("a second font in a pattern: ", f.name^); RETURN FALSE
  END;
  LS.Append(name, "/F1"); RETURN TRUE
END FontRes;

(* PatternColour(g, imp): g's pattern colour set, its pattern imp;
   FALSE, and noted, if it cannot be *)
PROCEDURE (d: Device) PatternColour*(g: PS.GState; imp: PS.Ref): BOOLEAN;
BEGIN Note("a pattern painted in a pattern", ""); RETURN FALSE
END PatternColour;

(* Inv(m): the matrix from device space to the stream's space now *)
PROCEDURE (d: Device) Inv(VAR m: PS.Matrix);
BEGIN m := d.inv
END Inv;

(* OpenQ and CloseQ: a q and its Q into the stream *)
PROCEDURE (d: Device) OpenQ;
BEGIN d.Out(qsave.s^)
END OpenQ;

PROCEDURE (d: Device) CloseQ;
BEGIN d.Out(qnl.s^)
END CloseQ;

(* Cm(m): cm with m, which is text, into the stream *)
PROCEDURE (d: Device) Cm(VAR m: PS.Matrix);
  VAR b: LS.Buffer;
BEGIN
  LS.Clear(b); Mat(b, m); LS.Append(b, "cm"); LS.Char(b, 0AX); d.Out(b.s^)
END Cm;

PROCEDURE (p: Page) Out*(s: ARRAY OF CHAR);
BEGIN W.Mark; W.Write(s)
END Out;

(* The page's space changes with Lout's transformations and its cms *)
PROCEDURE (p: Page) Inv(VAR m: PS.Matrix);
  VAR ctm: PS.Matrix;
BEGIN
  W.GetCTM(ctm);
  IF ~PS.Invert(ctm, m) THEN PS.Identity(m) END
END Inv;

(* through LoutPDFWriter, which keeps its ctm and origin with each q,
   and drops a q ... Q with nothing marked between them *)
PROCEDURE (p: Page) OpenQ;
BEGIN W.Push
END OpenQ;

PROCEDURE (p: Page) CloseQ;
BEGIN W.Pop
END CloseQ;

PROCEDURE (p: Page) Cm(VAR m: PS.Matrix);
  VAR b: LS.Buffer;
BEGIN
  LS.Clear(b); Mat(b, m); LS.Append(b, "cm"); LS.Char(b, 0AX);
  W.Transform(m, b.s^)
END Cm;

PROCEDURE (p: Page) FontRes*(f: PS.Font; VAR name: LS.Buffer): BOOLEAN;
  VAR n: LS.String;
BEGIN
  LS.Clear(name); n := W.FontByName(f.name^); LS.Append(name, n^);
  RETURN TRUE
END FontRes;

PROCEDURE (p: Page) PatternColour*(g: PS.GState; imp: PS.Ref): BOOLEAN;
  VAR m, inv: PS.Matrix; k: INTEGER; i: Imp; space: INTEGER; c: ARRAY 4 OF REAL;
BEGIN
  i := imp(Imp);
  (* SetPattern takes the matrix to the space the pattern is set in,
     the stream's *)
  p.Inv(inv); PS.Concat(i.m, inv, m);
  FOR k := 0 TO 5 DO i.p.matrix[k] := m[k] END;
  CASE g.base OF
  | PS.gray: space := W.gray
  | PS.rgb: space := W.rgb
  | PS.cmyk: space := W.cmyk
  ELSE space := W.gray
  END;
  W.Mark;
  c := g.colour; W.SetPattern(i.p, space, c, g.nColour);
  RETURN TRUE
END PatternColour;

PROCEDURE (t: Trial) Out*(s: ARRAY OF CHAR);
BEGIN
END Out;

PROCEDURE (t: Trial) FontRes*(f: PS.Font; VAR name: LS.Buffer): BOOLEAN;
BEGIN LS.Clear(name); LS.Append(name, "/F1"); RETURN TRUE
END FontRes;

PROCEDURE (t: Trial) PatternColour*(g: PS.GState; imp: PS.Ref): BOOLEAN;
BEGIN RETURN TRUE
END PatternColour;

(* ---------------------------------------------------------------- *)
(* Starting and ending *)

(* Start(base): d to draw from now, its device space base's; what PDF
   has been told is PDF's initial state but for Lout's line width, set
   with Assume once the interpreter's state is the drawing's *)
PROCEDURE (d: Device) Start*(VAR base: PS.Matrix);
BEGIN
  d.base := base;
  IF ~PS.Invert(base, d.inv) THEN PS.Identity(d.inv) END;
  IF d.st = NIL THEN NEW(d.st, 16) END;
  d.top := 0; d.uncoloured := FALSE;
  (* PDF's initial colour, which is PostScript's *)
  d.st[0].written := TRUE; d.st[0].colour := LS.New("0 g 0 G"); d.st[0].imp := NIL;
  d.st[0].lineWidth := 1; d.st[0].miterLimit := 10;
  d.st[0].lineCap := 0; d.st[0].lineJoin := 0; d.st[0].dash := LS.New("[] 0")
END Start;

PROCEDURE ^ ColourOps(g: PS.GState; VAR b: LS.Buffer; VAR imp: PS.Ref): BOOLEAN;

(* Assume(g, lineWidth): the stream's state now g's, as the client set
   it in both (Lout's colour, and lineWidth, in base's units) *)
PROCEDURE (d: Device) Assume*(g: PS.GState; lineWidth: REAL);
  VAR b: LS.Buffer; imp: PS.Ref;
BEGIN
  IF ColourOps(g, b, imp) THEN d.st[d.top].colour := LS.Result(b); d.st[d.top].imp := imp
  ELSE d.st[d.top].colour := NIL
  END;
  d.st[d.top].lineWidth := lineWidth
END Assume;

(* Forget: the stream's colour and line width unknown at every level,
   so that each is written before it is first used, as on a page of
   Lout's PDF, where they are set outside graphics, at any level; its
   line cap, join, miter limit and dash are left PDF's own, which
   Lout's PDF sets only between q and Q *)
PROCEDURE (d: Device) Forget*;
  VAR k: INTEGER;
BEGIN
  FOR k := 0 TO d.top DO
    d.st[k].colour := NIL; d.st[k].imp := NIL; d.st[k].lineWidth := -1
  END
END Forget;

(* Finish: every q d wrote closed *)
PROCEDURE (d: Device) Finish*;
BEGIN
  WHILE d.top > 0 DO
    IF d.st[d.top].written THEN d.CloseQ END;
    DEC(d.top)
  END
END Finish;

(* Content(): Device's stream, and d emptied *)
PROCEDURE (d: Device) Content*(): LS.String;
  VAR s: LS.String;
BEGIN s := LS.Result(d.out); LS.Clear(d.out); RETURN s
END Content;

(* ---------------------------------------------------------------- *)
(* The state *)

(* each gsave's q not yet written, written, as something is painted *)
PROCEDURE (d: Device) Flush;
  VAR k: INTEGER;
BEGIN
  FOR k := 1 TO d.top DO
    IF ~d.st[k].written THEN d.OpenQ; d.st[k].written := TRUE END
  END
END Flush;

PROCEDURE (d: Device) GSave*;
  VAR st: States; k: INTEGER;
BEGIN
  IF d.top + 1 >= LEN(d.st^) THEN
    NEW(st, 2 * LEN(d.st^));
    FOR k := 0 TO d.top DO st[k] := d.st[k] END;
    d.st := st
  END;
  d.st[d.top + 1] := d.st[d.top]; INC(d.top); d.st[d.top].written := FALSE
END GSave;

PROCEDURE (d: Device) GRestore*;
BEGIN
  IF d.top > 0 THEN
    IF d.st[d.top].written THEN d.CloseQ END;
    DEC(d.top)
  END
END GRestore;

(* Lout's own gsave: its q written at once, as the C's PDF writes it,
   after the interpreter's q not yet written, which come first *)
PROCEDURE (p: Page) GSave*;
BEGIN
  IF p.external THEN p.Flush END;
  p.GSave^;
  IF p.external THEN p.OpenQ; p.st[p.top].written := TRUE END
END GSave;

(* the operators of g's colour, for filling and stroking alike; imp,
   a pattern colour's pattern; FALSE if g's pattern has none *)
PROCEDURE ColourOps(g: PS.GState; VAR b: LS.Buffer; VAR imp: PS.Ref): BOOLEAN;
  VAR k: INTEGER; o: PS.Object; ops: ARRAY 4 OF CHAR;
BEGIN
  LS.Clear(b); imp := NIL;
  IF g.space = PS.pattern THEN
    IF (g.pat.type # PS.dicttype) OR ~PS.DictGet(g.pat.p(PS.Dict), "Implementation", o)
        OR (o.type # PS.imptype) OR (o.p = NIL) OR ~(o.p IS Imp) THEN
      RETURN FALSE
    END;
    imp := o.p;
    LS.Append(b, "pattern ")
  END;
  FOR k := 0 TO g.nColour - 1 DO Num(b, g.colour[k], 4); LS.Char(b, " ") END;
  IF g.space = PS.pattern THEN LS.Int(b, g.base)
  ELSE
    CASE g.space OF
    | PS.gray: ops := "g"
    | PS.rgb: ops := "rg"
    | PS.cmyk: ops := "k"
    END;
    LS.Append(b, ops); LS.Char(b, " ");
    FOR k := 0 TO g.nColour - 1 DO Num(b, g.colour[k], 4); LS.Char(b, " ") END;
    (* the stroking operator: G, RG or K *)
    ops[0] := CAP(ops[0]); ops[1] := CAP(ops[1]); LS.Append(b, ops)
  END;
  RETURN TRUE
END ColourOps;

(* g's colour, written if it has changed; FALSE, and noted, if it
   cannot be *)
PROCEDURE (d: Device) Colour(g: PS.GState): BOOLEAN;
  VAR b: LS.Buffer; imp: PS.Ref; s: State;
BEGIN
  IF d.uncoloured THEN RETURN TRUE END;
  IF ~ColourOps(g, b, imp) THEN Note("a pattern of no PDF form", ""); RETURN FALSE END;
  s := d.st[d.top];
  IF (s.colour = NIL) OR ~LS.Equal(s.colour^, b.s^) OR (s.imp # imp) THEN
    d.Flush;
    IF imp # NIL THEN
      IF ~d.PatternColour(g, imp) THEN RETURN FALSE END
    ELSE LS.Char(b, 0AX); d.Out(b.s^); LS.Truncate(b, b.len - 1)
    END;
    d.st[d.top].colour := LS.Result(b); d.st[d.top].imp := imp
  END;
  RETURN TRUE
END Colour;

(* g's line state, scaled by s, written where it has changed *)
PROCEDURE (d: Device) Line(g: PS.GState; s: REAL);
  VAR b: LS.Buffer; dash: LS.Buffer; k: LONGINT; o, da: PS.Object; lw: REAL;
BEGIN
  LS.Clear(b);
  lw := PS.FMul(g.lineWidth, s);
  IF lw # d.st[d.top].lineWidth THEN
    Num(b, lw, 3); LS.Append(b, " w "); d.st[d.top].lineWidth := lw
  END;
  IF g.lineCap # d.st[d.top].lineCap THEN
    LS.Int(b, g.lineCap); LS.Append(b, " J "); d.st[d.top].lineCap := g.lineCap
  END;
  IF g.lineJoin # d.st[d.top].lineJoin THEN
    LS.Int(b, g.lineJoin); LS.Append(b, " j "); d.st[d.top].lineJoin := g.lineJoin
  END;
  IF g.miterLimit # d.st[d.top].miterLimit THEN
    Num(b, g.miterLimit, 3); LS.Append(b, " M "); d.st[d.top].miterLimit := g.miterLimit
  END;
  LS.Clear(dash); LS.Char(dash, "[");
  FOR k := 0 TO g.dash.len - 1 DO
    IF k > 0 THEN LS.Char(dash, " ") END;
    da := g.dash; PS.Elem(da, k, o); Num(dash, PS.FMul(PS.Val(o), s), 3)
  END;
  LS.Append(dash, "] "); Num(dash, PS.FMul(g.dashOffset, s), 3);
  IF ~LS.Equal(dash.s^, d.st[d.top].dash^) THEN
    LS.Append(b, dash.s^); LS.Append(b, " d "); d.st[d.top].dash := LS.Result(dash)
  END;
  IF b.len > 0 THEN
    LS.Truncate(b, b.len - 1);  (* the last operator's space *)
    d.Flush; LS.Char(b, 0AX); d.Out(b.s^)
  END
END Line;

(* ---------------------------------------------------------------- *)
(* Painting *)

(* g's path but its text, its points taken by m, into b; FALSE if it
   has no lines or curves *)
PROCEDURE PathOps(g: PS.GState; VAR m: PS.Matrix; VAR b: LS.Buffer): BOOLEAN;
  VAR k: LONGINT; e: PS.Element; x, y: REAL; any: BOOLEAN; p: PS.Path;
BEGIN
  LS.Clear(b); any := FALSE; p := g.path; k := 0;
  WHILE k < p.n DO
    e := p.e[k];
    CASE e.kind OF
    | PS.moveto: PS.Apply(m, e.x, e.y, x, y); Point(b, x, y); LS.Append(b, "m ")
    | PS.lineto:
        PS.Apply(m, e.x, e.y, x, y); Point(b, x, y); LS.Append(b, "l "); any := TRUE
    | PS.curveto:
        PS.Apply(m, e.x, e.y, x, y); Point(b, x, y);
        IF (k + 2 < p.n) & (p.e[k + 2].kind = PS.curveto) THEN
          PS.Apply(m, p.e[k + 1].x, p.e[k + 1].y, x, y); Point(b, x, y);
          PS.Apply(m, p.e[k + 2].x, p.e[k + 2].y, x, y); Point(b, x, y);
          INC(k, 2)
        END;
        LS.Append(b, "c "); any := TRUE
    | PS.closepath: LS.Append(b, "h ")
    | PS.text:
    END;
    INC(k)
  END;
  RETURN any
END PathOps;

(* the text of the path, painted in rendering mode mode *)
PROCEDURE (d: Device) PathText(g: PS.GState; mode: INTEGER);
  VAR k: LONGINT; e: PS.Element; f: PS.Font; fm, m, t, inv: PS.Matrix; b, res: LS.Buffer;
    any: BOOLEAN; i: INTEGER;
BEGIN
  LS.Clear(b); any := FALSE; d.Inv(inv);
  FOR k := 0 TO g.path.n - 1 DO
    e := g.path.e[k];
    IF (e.kind = PS.text) & PS.FontOf(e.t.font, f, fm) & d.FontRes(f, res) THEN
      IF ~any THEN LS.Append(b, "BT "); LS.Int(b, mode); LS.Append(b, " Tr "); any := TRUE END;
      (* e.t.m takes glyph space to device space; Tf 1 has a thousandth *)
      t := e.t.m; t[4] := 0; t[5] := 0;
      FOR i := 0 TO 3 DO t[i] := PS.FMul(t[i], 1000) END;
      PS.Concat(t, inv, m);
      PS.Apply(inv, e.t.m[4], e.t.m[5], m[4], m[5]);
      LS.Append(b, res.s^); LS.Append(b, " 1 Tf "); Mat(b, m); LS.Append(b, "Tm ");
      Str(b, e.t.s^, f); LS.Append(b, " Tj ")
    END
  END;
  IF any THEN
    IF mode # 0 THEN LS.Append(b, "0 Tr ") END;
    LS.Append(b, "ET"); LS.Char(b, 0AX);
    d.Flush; d.Out(b.s^)
  END
END PathText;

PROCEDURE HasText(g: PS.GState): BOOLEAN;
  VAR k: LONGINT;
BEGIN
  FOR k := 0 TO g.path.n - 1 DO IF g.path.e[k].kind = PS.text THEN RETURN TRUE END END;
  RETURN FALSE
END HasText;

(* whether m is a scaling, rotation or mirroring alone, and by how much *)
PROCEDURE Similar(VAR m: PS.Matrix; VAR s: REAL): BOOLEAN;
  VAR det, eps: REAL;
BEGIN
  det := PS.FSub(PS.FMul(m[0], m[3]), PS.FMul(m[1], m[2]));
  s := LoutLibc.Float(LoutLibc.PsSqrt(ABS(det)));
  eps := PS.FMul(s, 0.0001);
  RETURN (ABS(PS.FSub(m[0], m[3])) <= eps) & (ABS(PS.FAdd(m[1], m[2])) <= eps)
    OR (ABS(PS.FAdd(m[0], m[3])) <= eps) & (ABS(PS.FSub(m[1], m[2])) <= eps)
END Similar;

PROCEDURE (d: Device) Paint*(g: PS.GState; how: INTEGER);
  VAR b: LS.Buffer; u, ui, ctm, inv: PS.Matrix; s: REAL; text: BOOLEAN;
BEGIN
  text := HasText(g); d.Inv(inv);
  CASE how OF
  | PS.fill, PS.eofill:
      IF ~d.Colour(g) THEN RETURN END;
      IF PathOps(g, inv, b) THEN
        IF how = PS.fill THEN LS.Append(b, "f") ELSE LS.Append(b, "f*") END;
        LS.Char(b, 0AX); d.Flush; d.Out(b.s^)
      END;
      IF text THEN d.PathText(g, 0) END
  | PS.clip, PS.eoclip:
      IF PathOps(g, inv, b) THEN
        IF how = PS.clip THEN LS.Append(b, "W n") ELSE LS.Append(b, "W* n") END;
        LS.Char(b, 0AX); d.Flush; d.Out(b.s^)
      ELSIF ~text THEN
        (* no path: PostScript's clip is then empty, and so is this *)
        LS.Clear(b); LS.Append(b, "0 0 0 0 re W n"); LS.Char(b, 0AX);
        d.Flush; d.Out(b.s^)
      END;
      (* text clips with its glyphs, which intersect with the rest *)
      IF text THEN d.PathText(g, 7) END
  | PS.stroke:
      IF ~d.Colour(g) THEN RETURN END;
      ctm := g.ctm; PS.Concat(ctm, inv, u);  (* user space to the stream's *)
      IF Similar(u, s) THEN
        d.Line(g, s);
        IF PathOps(g, inv, b) THEN LS.Append(b, "S"); LS.Char(b, 0AX); d.Flush; d.Out(b.s^) END
      ELSIF PS.Invert(ctm, ui) THEN
        (* in user space, under a cm of its own; the line state is
           written inside its q, and gone with its Q *)
        IF PathOps(g, ui, b) THEN
          d.GSave; d.Flush; d.Cm(u);
          d.st[d.top].lineWidth := -1; d.st[d.top].lineCap := -1;
          d.st[d.top].lineJoin := -1; d.st[d.top].miterLimit := -1;
          d.st[d.top].dash := LS.New("?");
          d.Line(g, 1);
          LS.Append(b, "S"); LS.Char(b, 0AX); d.Out(b.s^);
          d.GRestore
        END
      END;
      (* text is stroked in base's space, with the line width scaled
         as nearly as one number can *)
      IF text THEN d.Line(g, s); d.PathText(g, 1) END
  END
END Paint;

(* Text(g, f, fm, str, x, y): str, a PDF string in font f, whose
   FontMatrix is fm, shown with g's state at (x, y) in device space *)
PROCEDURE (d: Device) Text(g: PS.GState; f: PS.Font; VAR fm: PS.Matrix;
    VAR str: ARRAY OF CHAR; x, y: REAL);
  VAR t, m, ctm, inv: PS.Matrix; b, res: LS.Buffer; i: INTEGER;
BEGIN
  d.Inv(inv);
  ctm := g.ctm;
  IF ~d.Colour(g) OR ~d.FontRes(f, res) THEN RETURN END;
  PS.Concat(fm, ctm, t); t[4] := 0; t[5] := 0;
  FOR i := 0 TO 3 DO t[i] := PS.FMul(t[i], 1000) END;
  PS.Concat(t, inv, m);
  PS.Apply(inv, x, y, m[4], m[5]);
  LS.Clear(b); LS.Append(b, "BT "); LS.Append(b, res.s^); LS.Append(b, " 1 Tf ");
  Mat(b, m); LS.Append(b, "Tm "); LS.Append(b, str); LS.Append(b, " Tj ET"); LS.Char(b, 0AX);
  d.Flush; d.Out(b.s^)
END Text;

PROCEDURE (d: Device) Show*(g: PS.GState; s: ARRAY OF CHAR; x, y: REAL);
  VAR f: PS.Font; fm: PS.Matrix; b: LS.Buffer; font: PS.Object;
BEGIN
  font := g.font;
  IF ~PS.FontOf(font, f, fm) THEN RETURN END;
  LS.Clear(b); Str(b, s, f); d.Text(g, f, fm, b.s^, x, y)
END Show;

(* GlyphShow(g, name, ...): the code the font's mapping gives the
   glyph, shown as show shows it; else, in an OpenType or TrueType
   font, the glyph by its id (LoutPDFWriter.GlyphText); else nothing,
   noted, where PostScript would show .notdef *)
PROCEDURE (d: Device) GlyphShow*(g: PS.GState; name: ARRAY OF CHAR; x, y: REAL;
    VAR w: REAL): BOOLEAN;
  VAR f: PS.Font; fm: PS.Matrix; b: LS.Buffer; font: PS.Object;
    s: ARRAY 2 OF CHAR;
BEGIN
  w := 0;
  font := g.font;
  IF ~PS.FontOf(font, f, fm) THEN RETURN FALSE END;
  LS.Clear(b);
  s[0] := Fonts.GlyphCode(f.name^, name); s[1] := 0X;
  IF s[0] # 0X THEN
    Str(b, s, f);
    IF ~d.Width(f, s, w) THEN w := 0 END
  ELSIF ~W.GlyphText(f.name^, name, b, w) THEN
    Note("a glyph the font does not have: ", name); RETURN FALSE
  END;
  d.Text(g, f, fm, b.s^, x, y);
  RETURN TRUE
END GlyphShow;

(* ---------------------------------------------------------------- *)
(* Fonts: Lout's metrics, by PostScript name *)

PROCEDURE (d: Device) Width*(f: PS.Font; s: ARRAY OF CHAR; VAR w: REAL): BOOLEAN;
  VAR llx, lly, urx, ury, adv: INTEGER;
BEGIN
  IF Fonts.InkBox(f.name^, s, 1000, llx, lly, urx, ury, adv) THEN w := adv; RETURN TRUE
  ELSE w := 0; RETURN FALSE
  END
END Width;

PROCEDURE (d: Device) InkBox*(f: PS.Font; s: ARRAY OF CHAR;
    VAR llx, lly, urx, ury: REAL): BOOLEAN;
  VAR ilx, ily, iux, iuy, adv: INTEGER;
BEGIN
  IF Fonts.InkBox(f.name^, s, 1000, ilx, ily, iux, iuy, adv) THEN
    llx := ilx; lly := ily; urx := iux; ury := iuy; RETURN TRUE
  ELSE llx := 0; lly := 0; urx := 0; ury := 0; RETURN FALSE
  END
END InkBox;

(* ---------------------------------------------------------------- *)
(* Patterns *)

PROCEDURE Number(p: PS.Dict; key: ARRAY OF CHAR; VAR r: REAL): BOOLEAN;
  VAR o: PS.Object;
BEGIN
  IF PS.DictGet(p, key, o) & PS.IsNum(o) THEN r := PS.Val(o); RETURN TRUE
  ELSE RETURN FALSE
  END
END Number;

(* the pattern's PaintProc run into a stream of its own, made a PDF
   tiling pattern *)
PROCEDURE (d: Device) MakePattern*(p: PS.Dict; VAR m: PS.Matrix): PS.Ref;
  VAR sub: Device; id: PS.Matrix; msg: LS.Buffer; res: INTEGER; imp: Imp;
    o, e: PS.Object; k: INTEGER; r: REAL; wp: W.Pattern;
BEGIN
  NEW(wp);
  IF ~PS.DictGet(p, "BBox", o) OR (o.type # PS.arraytype) OR (o.len # 4) THEN
    Note("a pattern's BBox", ""); RETURN NIL
  END;
  FOR k := 0 TO 3 DO
    PS.Elem(o, k, e);
    IF ~PS.IsNum(e) THEN Note("a pattern's BBox", ""); RETURN NIL END;
    wp.bbox[k] := PS.Val(e)
  END;
  IF ~Number(p, "PaintType", r) OR (r # 1) & (r # 2) THEN
    Note("a pattern's PaintType", ""); RETURN NIL
  END;
  wp.paintType := SHORT(ENTIER(r));
  IF ~Number(p, "XStep", wp.xStep) OR ~Number(p, "YStep", wp.yStep)
      OR (wp.xStep = 0) OR (wp.yStep = 0) THEN
    Note("a pattern's XStep or YStep", ""); RETURN NIL
  END;
  NEW(sub); PS.Identity(id); sub.Start(id); LS.Clear(sub.out); sub.font := NIL;
  sub.uncoloured := wp.paintType = 2;
  res := PS.PaintPattern(p, sub, msg);
  sub.Finish;
  IF res = PS.failed THEN Note("a pattern's PaintProc: ", msg.s^); RETURN NIL
  ELSIF res # PS.ok THEN RETURN NIL  (* aborted, which the run reports *)
  END;
  wp.content := sub.Content(); wp.font := sub.font;
  NEW(imp); imp.p := wp; imp.m := m;
  RETURN imp
END MakePattern;

(* ---------------------------------------------------------------- *)
(* The interpreter, for Lout's PDF *)

(* StartInterpreter: the interpreter made, with the PostScript back
   end's prologue, once a document, with scratch its device *)
PROCEDURE StartInterpreter*;
  VAR b, msg: LS.Buffer; res: INTEGER; id: PS.Matrix;
BEGIN
  IF ~started THEN
    started := TRUE;
    NEW(scratch); PS.Identity(id); scratch.Start(id); LS.Clear(scratch.out);
    PS.Init(scratch);
    PS.SetExpr(W.EvalExpr);
    LoutPostScript.StartUp(b);
    res := PS.Run(b.s^, msg);
    ASSERT(res = PS.ok, 105);
    (* as the PostScript back end's setup has it, for @DocInfo *)
    res := PS.Run("/pdfmark where {pop} {userdict /pdfmark /cleartomark load put} ifelse", msg);
    ASSERT(res = PS.ok, 105);
    NEW(page)
  END
END StartInterpreter;

(* Define(text, msg): text run for what it defines, as a prepend file
   and LoutGraphic are, painting nothing; FALSE, and msg why, if it
   failed *)
PROCEDURE Define*(VAR text: ARRAY OF CHAR; VAR msg: LS.Buffer): BOOLEAN;
  VAR oldDev: PS.Device; count: LONGINT; res: INTEGER; why: LS.Buffer;
    old: PS.GState; id: PS.Matrix;
BEGIN
  StartInterpreter;
  old := PS.gs; oldDev := PS.CurrentDevice(); count := PS.Count();
  PS.SetDevice(scratch); PS.Identity(id); scratch.Start(id); LS.Clear(scratch.out);
  PS.NewState(id);
  res := PS.Run(text, msg);
  LS.Clear(scratch.out); PS.SetState(old); PS.SetDevice(oldDev);
  IF PS.Count() > count THEN PS.SetCount(count) END;
  IF Noted(why) & (res = PS.ok) THEN LS.Clear(msg); LS.Append(msg, why.s^); res := PS.failed END;
  RETURN res = PS.ok
END Define;

(* The session: a page's PostScript, run in one interpreter state
   that lasts the page, as PostScript's does. Lout's q and Q, its
   transformations and its colours, textures and fonts are told to the
   interpreter as the PostScript back end would write them, so that
   what one @Graphic leaves on a stack or in the graphics state is
   there for the next, and for the objects between: graphf's @Graph,
   for one, saves in a graphic's left part and restores in its right,
   and moves its labels with translate. *)

(* the interpreter's ctm made the stream's, with a cm, inside the
   interpreter's q not yet written, so that its Q ends it; the line
   width and dash, in the stream's units, are then unknown *)
PROCEDURE Settle;
  VAR ctm, inv, m: PS.Matrix; k: INTEGER; far: BOOLEAN;
BEGIN
  W.GetCTM(ctm);
  IF PS.Invert(ctm, inv) THEN
    ctm := PS.gs.ctm; PS.Concat(ctm, inv, m);
    far := (ABS(m[4]) > 0.01) OR (ABS(m[5]) > 0.01);
    FOR k := 0 TO 3 DO
      IF (k = 0) OR (k = 3) THEN far := far OR (ABS(m[k] - 1) > 0.00001)
      ELSE far := far OR (ABS(m[k]) > 0.00001)
      END
    END;
    IF far THEN
      page.Flush; page.Cm(m);
      page.st[page.top].lineWidth := -1; page.st[page.top].dash := LS.New("?")
    END
  END
END Settle;

(* BeginPage(lineWidth): the session started on a new page of
   LoutPDFWriter's, its state PostScript's initial one in Lout's
   coordinates, with the page's line width, as the PostScript back
   end's page setup has it. Its dictionaries are saved, as that setup's
   "/pgsave save def" saves them, for EndPage to restore: what a page
   defines, as LoutGraphic's names defined in lgraphdict while a @Graph
   has it open, is gone on the next page, where the graph symbols of
   another @Graphic, which look for xmark in lgraphdict first, would
   find it *)
PROCEDURE BeginPage*(lineWidth: INTEGER);
  VAR base: PS.Matrix; t, msg: LS.Buffer; res: INTEGER;
BEGIN
  StartInterpreter;
  W.GetCTM(base);
  page.Start(base); page.external := FALSE;
  page.st[0].lineWidth := lineWidth;  (* as LoutPDFWriter's page has it *)
  PS.SetDevice(page); PS.NewState(base); PS.SetCount(0);
  LS.Clear(t); LS.Int(t, lineWidth); LS.Append(t, " setlinewidth");
  res := PS.Run(t.s^, msg);
  ASSERT(res = PS.ok, 105);
  pageSave := PS.Mark()
END BeginPage;

(* EndPage: every q the session's levels wrote closed, for the page's
   end, and its dictionaries restored, as "pgsave restore" restores
   them *)
PROCEDURE EndPage*;
BEGIN
  WHILE PS.gs.depth > 0 DO PS.GRestore END;
  PS.Release(pageSave); pageSave := NIL;
  page.Finish
END EndPage;

(* Save and Restore: Lout's q and Q; Restore ends the interpreter's top
   level, which in PostScript is what grestore ends, whichever gsave
   began it *)
PROCEDURE Save*;
BEGIN
  Settle;
  page.external := TRUE; PS.GSave; page.external := FALSE
END Save;

PROCEDURE Restore*;
BEGIN PS.GRestore; Settle
END Restore;

(* Transformed(before, after): Lout's cm, which took the stream's ctm
   from before to after, made in the interpreter's too *)
PROCEDURE Transformed*(VAR before, after: PS.Matrix);
  VAR inv, t, ctm, m: PS.Matrix;
BEGIN
  IF PS.Invert(before, inv) THEN
    PS.Concat(after, inv, t); ctm := PS.gs.ctm; PS.Concat(t, ctm, m);
    PS.SetCTM(m)
  END
END Transformed;

(* Tell(text): text run in the session, as the PostScript back end
   writes it into the page: a colour, texture or font command, or
   LoutGraphic's names. They paint nothing; what fails here fails in
   the @Graphic that uses it, as in PostScript *)
PROCEDURE Tell*(VAR text: ARRAY OF CHAR);
  VAR msg: LS.Buffer; res: INTEGER;
BEGIN
  res := PS.Run(text, msg); LS.Clear(noted)
END Tell;

(* Graphic(text, msg): @Graphic's text run in the session, painting the
   page; FALSE, and msg the first thing that failed or was not drawn,
   if any did (what came before it is drawn). What it leaves, on the
   stacks or in the graphics state, it leaves for what follows, as in
   PostScript. *)
PROCEDURE Graphic*(VAR text: ARRAY OF CHAR; VAR msg: LS.Buffer): BOOLEAN;
  VAR res: INTEGER; why: LS.Buffer;
BEGIN
  LS.Clear(msg);
  (* the page's colour and line width, which Lout's PDF sets at any
     level, unknown *)
  page.Forget;
  res := PS.Run(text, msg);
  IF Noted(why) & (res = PS.ok) THEN LS.Append(msg, why.s^); res := PS.failed END;
  RETURN res = PS.ok
END Graphic;

(* EPS(text, msg): an EPS file's text, as EPSText gives it, run in the
   session as PostScript's PrintGraphicInclude brackets it
   (LoutStartEPSF, the file, LoutEPSFCleanUp), painting the page, if a
   trial run of it, on a device that paints nothing, ran and drew all
   of it (PLAN.md, Phase 14.2.5): LoutPS.ok. If not, LoutPS.failed
   (an error, or something PDF can't draw) or LoutPS.aborted (too many
   steps), and msg the first thing that went wrong, and then the page
   has nothing of it, for the client to draw otherwise. What either run did to the
   dictionaries is undone, as LoutEPSFCleanUp's restore does, and the
   stacks are left as they were. *)
PROCEDURE EPS*(VAR text: ARRAY OF CHAR; VAR msg: LS.Buffer): INTEGER;
  VAR b, why: LS.Buffer; old: PS.GState; oldDev: PS.Device; t: Trial;
    m: PS.Ref; count: LONGINT; dicts, depth, res: INTEGER; ctm: PS.Matrix;

  PROCEDURE Tidy;
  BEGIN
    PS.Release(m);
    IF PS.Count() > count THEN PS.SetCount(count) END;
    IF PS.DictCount() > dicts THEN PS.SetDictCount(dicts) END
  END Tidy;

BEGIN
  LS.Clear(msg);
  LS.Clear(b); LS.Append(b, "LoutStartEPSF"); LS.Char(b, 0AX);
  LS.Append(b, text); LS.Char(b, 0AX); LS.Append(b, "LoutEPSFCleanUp");
  count := PS.Count(); dicts := PS.DictCount();

  (* the trial, in a state of its own *)
  old := PS.gs; oldDev := PS.CurrentDevice(); ctm := PS.gs.ctm;
  NEW(t); t.Start(ctm); LS.Clear(t.out);
  m := PS.Mark();
  PS.SetDevice(t); PS.NewState(ctm);
  res := PS.Run(b.s^, msg);
  PS.SetState(old); PS.SetDevice(oldDev);
  Tidy;
  IF Noted(why) & (res = PS.ok) THEN LS.Clear(msg); LS.Append(msg, why.s^); res := PS.failed END;
  IF res # PS.ok THEN RETURN res END;

  (* the run, which does as the trial did *)
  depth := PS.gs.depth;
  m := PS.Mark();
  page.Forget;
  res := PS.Run(b.s^, msg);
  WHILE PS.gs.depth > depth DO PS.GRestore END;
  Tidy;
  ASSERT((res = PS.ok) & ~Noted(why), 105);
  RETURN PS.ok
END EPS;

(* Colour(text, ops): the PDF operators that set the colour colour
   command text sets, run as PostScript, for filling and stroking
   alike; FALSE if it does not run, or sets a pattern *)
PROCEDURE Colour*(VAR text: ARRAY OF CHAR; VAR ops: LS.Buffer): BOOLEAN;
  VAR old, g: PS.GState; oldDev: PS.Device; id: PS.Matrix; b, why: LS.Buffer;
    res: INTEGER; count: LONGINT; imp: PS.Ref;
BEGIN
  StartInterpreter;
  old := PS.gs; oldDev := PS.CurrentDevice(); count := PS.Count();
  PS.SetDevice(scratch); PS.Identity(id); scratch.Start(id); LS.Clear(scratch.out);
  PS.NewState(id);
  res := PS.Run(text, b);
  g := PS.gs;
  PS.SetState(old); PS.SetDevice(oldDev);
  IF PS.Count() > count THEN PS.SetCount(count) END;
  RETURN (res = PS.ok) & ~Noted(why) & (g.space # PS.pattern)
    & ColourOps(g, ops, imp)
END Colour;

(* Texture(text, p, msg): what texture command text makes, solid,
   pattern (then p, its matrix from the pattern's space to the space it
   is set in) or bad (then msg says why) *)
PROCEDURE Texture*(VAR text: ARRAY OF CHAR; VAR p: W.Pattern;
    VAR msg: ARRAY OF CHAR): INTEGER;
  VAR old, g: PS.GState; oldDev: PS.Device; id: PS.Matrix; b, why: LS.Buffer;
    res, k: INTEGER; count: LONGINT; o: PS.Object; result: INTEGER;
BEGIN
  StartInterpreter;
  p := NIL; msg[0] := 0X;
  old := PS.gs; oldDev := PS.CurrentDevice(); count := PS.Count();
  PS.SetDevice(scratch); PS.Identity(id); scratch.Start(id); LS.Clear(scratch.out);
  PS.NewState(id);
  res := PS.Run(text, b);
  g := PS.gs;
  PS.SetState(old); PS.SetDevice(oldDev);
  IF PS.Count() > count THEN PS.SetCount(count) END;
  IF res # PS.ok THEN COPY(b.s^, msg); RETURN bad END;
  IF Noted(why) THEN COPY(why.s^, msg); RETURN bad END;
  result := solid;
  IF (g.space = PS.pattern) & (g.pat.type = PS.dicttype) THEN
    IF PS.DictGet(g.pat.p(PS.Dict), "Implementation", o) & (o.type = PS.imptype)
        & (o.p # NIL) & (o.p IS Imp) THEN
      p := o.p(Imp).p;
      FOR k := 0 TO 5 DO p.matrix[k] := o.p(Imp).m[k] END;
      result := pattern
    ELSE COPY("a pattern of no PDF form", msg); result := bad
    END
  ELSIF (g.space # PS.gray) OR (g.colour[0] # 0) THEN
    (* It ran in black, and left another colour, as "1 setgray" does:
       in PostScript that colour stands until Lout's next colour, but
       here a texture is only ever a pattern, or none *)
    COPY("a colour, not a pattern", msg); result := bad
  END;
  RETURN result
END Texture;

BEGIN
  LS.Clear(noted); started := FALSE;
  LS.Clear(qsave); LS.Append(qsave, "q"); LS.Char(qsave, 0AX);
  LS.Clear(qnl); LS.Append(qnl, "Q"); LS.Char(qnl, 0AX)
END LoutPDFDevice.
