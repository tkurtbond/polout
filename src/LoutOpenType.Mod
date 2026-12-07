MODULE LoutOpenType;
(* LoutOpenType: polout's rules for an OpenType or TrueType font file,
   read through pofonts' OpenType (decision 45), for fonts named by
   their @Metrics files (PLAN.md, Phase 14.3.2): the metrics, kerning
   and ligatures that an AFM file would give, as the AFM files that
   fontforge writes give them. pofonts reads the tables; the choices
   below, where the format leaves one, are polout's:

   - the fields polout needs are read, and Open refuses a font that
     lacks one, with polout's own reason;
   - the GSUB and GPOS features are those of script latn, if the table
     has it, else DFLT, and of its default language;
   - a pair's kern is the sum, over the kern feature's lookups in
     LookupList order, of the first value1 XAdvance that a subtable of
     each gives the pair; the kern table (format 0, its horizontal
     subtables summed) only when GPOS gives no kern lookup;
   - liga's ligatures are given in lookup, subtable and ligature set
     order;
   - a glyph is found by its name in the CFF table's charset, if the
     font has CFF outlines and is not CID-keyed, else in post (formats
     1 and 2), and else through the Unicode of its name (uniXXXX,
     uXXXX to uXXXXXX, or the Adobe Glyph List's) in cmap (format 12,
     else 4); where two glyphs have one name, the first is found
     (fontforge renames the later ones);
   - a glyph's box is its outline's: the curves' own, extrema
     included, for TrueType as for CFF (OpenTypeCff, which runs the
     charstrings), not glyf's headers' box of the points;
   - the PostScript name is name's nameID 6, Windows's (of which only
     ASCII is kept) else Macintosh's.

   Values are in the font's units (unitsPerEm to the em); Thousandths
   turns them into an AFM file's.

   New code for polout, under the GNU General Public License, version 3
   or later (COPYING), moved from what was polout's OpenType module. *)

IMPORT OT := OpenType, Cff := OpenTypeCff;

CONST
  trueType* = OT.trueType; cff* = OT.cff;

TYPE
  Bytes* = OT.Bytes;
  Ints = OT.Ints;
  Name = POINTER TO ARRAY OF CHAR;
  Names = POINTER TO ARRAY OF Name;

  (* liga's ligature of components c[0 .. n-1] into glyph lig *)
  Ligature* = POINTER TO LigatureDesc;
  LigatureDesc* = RECORD
    c-: Ints; n-: LONGINT;
    lig-: LONGINT;
    next-: Ligature
  END;

  Font* = POINTER TO FontDesc;
  FontDesc* = RECORD (OT.FontDesc)
    hasOS2-: BOOLEAN;               (* OS/2's fields are given *)
    psName-: ARRAY 128 OF CHAR;     (* nameID 6, or "" *)
    cmap4, cmap12: LONGINT;         (* the subtables' offsets, or -1 *)
    kernTab: BOOLEAN;               (* the kern table is used *)
    kernLookups, ligaLookups: Ints; (* the lookups' offsets *)
    nKern, nLiga: LONGINT;
    names: Names;                   (* each glyph's name, or NIL *)
    order: Ints                     (* the glyphs in their names' order *)
  END;

(* v font units in thousandths of an em: truncated toward zero
   (mode 0), floored (mode -1) or ceiled (mode 1) *)
PROCEDURE Thousandths*(f: OT.Font; v: LONGINT; mode: INTEGER): LONGINT;
  VAR p, q: LONGINT;
BEGIN
  p := v * 1000; q := p DIV f.unitsPerEm;  (* DIV floors *)
  IF (q * f.unitsPerEm # p) & ((mode = 1) OR (mode = 0) & (p < 0)) THEN
    INC(q)
  END;
  RETURN q
END Thousandths;

(* v font units in thousandths of an em, floored (mode -1), ceiled
   (mode 1) or rounded to the nearest, a half up (mode 0) *)
PROCEDURE ThousandthsReal*(f: OT.Font; v: LONGREAL; mode: INTEGER): LONGINT;
  VAR q: LONGREAL; r: LONGINT;
BEGIN
  q := v * 1000 / f.unitsPerEm;
  IF mode = 0 THEN q := q + 0.5 END;
  r := ENTIER(q);
  IF (mode = 1) & (r < q) THEN INC(r) END;
  RETURN r
END ThousandthsReal;

(* The advance width of glyph g *)
PROCEDURE Advance*(f: OT.Font; g: LONGINT): LONGINT;
BEGIN RETURN OT.Advance(f, g)
END Advance;

(* The Unicode of glyph name s, -1 if none (OpenType.NameUnicode) *)
PROCEDURE NameUnicode*(s: ARRAY OF CHAR): LONGINT;
BEGIN RETURN OT.NameUnicode(s)
END NameUnicode;

(* Layout tables: the lookups of one feature *)

(* The offsets of the lookups of feature feat in layout table tag
   (GSUB or GPOS), for script latn if it has it, else DFLT, and its
   default language, in LookupList order; ext is the type of the
   extension lookup, whose subtables are given as the lookups they
   hold, of type want; each lookup's subtables are followed by -1 *)
PROCEDURE Lookups(f: Font; tag, feat: ARRAY OF CHAR;
                  want, ext: LONGINT; VAR ls: Ints; VAR n: LONGINT);
  VAR sl, fl, ll, s, i, k, j, lang, ft, li, l, st, type, o, version,
      nLookups, nf: LONGINT;
    use: POINTER TO ARRAY OF BOOLEAN; t: ARRAY 5 OF CHAR; e: OT.Error;
BEGIN
  n := 0; NEW(ls, 1);
  IF ~OT.Layout(f, tag, version, sl, fl, ll, e) OR (sl < 0) OR (fl < 0) OR (ll < 0) THEN
    RETURN
  END;
  (* the script *)
  s := -1;
  FOR i := 0 TO OT.ScriptCount(f, sl) - 1 DO
    OT.Script(f, sl, i, t, o);
    IF t = "latn" THEN s := o END
  END;
  IF s < 0 THEN
    FOR i := 0 TO OT.ScriptCount(f, sl) - 1 DO
      OT.Script(f, sl, i, t, o);
      IF t = "DFLT" THEN s := o END
    END
  END;
  IF s < 0 THEN RETURN END;
  lang := OT.DefaultLangSys(f, s);
  IF (lang < 0) OR f.bad THEN RETURN END;
  nLookups := OT.LookupCount(f, ll);
  NEW(use, nLookups + 1);
  FOR i := 0 TO nLookups - 1 DO use[i] := FALSE END;
  nf := OT.FeatureCount(f, fl);
  FOR k := 0 TO OT.LangSysFeatureCount(f, lang) - 1 DO
    i := OT.LangSysFeature(f, lang, k);
    IF i < nf THEN
      OT.Feature(f, fl, i, t, ft);
      IF t = feat THEN
        FOR j := 0 TO OT.FeatureLookupCount(f, ft) - 1 DO
          li := OT.FeatureLookup(f, ft, j);
          IF li < nLookups THEN use[li] := TRUE END
        END
      END
    END;
    IF f.bad THEN RETURN END
  END;
  (* each lookup's subtables, through its extensions *)
  FOR i := 0 TO nLookups - 1 DO
    IF use[i] THEN INC(n, OT.SubtableCount(f, OT.Lookup(f, ll, i)) + 1) END
  END;
  NEW(ls, n + 1); n := 0;
  FOR i := 0 TO nLookups - 1 DO
    IF use[i] THEN
      l := OT.Lookup(f, ll, i);
      FOR j := 0 TO OT.SubtableCount(f, l) - 1 DO
        st := OT.Subtable(f, l, j);
        IF OT.LookupType(f, l) = want THEN ls[n] := st; INC(n)
        ELSIF (OT.LookupType(f, l) = ext) & OT.Extension(f, st, type, o)
            & (type = want) THEN
          ls[n] := o; INC(n)
        END
      END;
      ls[n] := -1; INC(n)
    END;
    IF f.bad THEN n := 0; RETURN END
  END
END Lookups;

(* Kerning *)

(* The kern of glyphs a and b, in font units, 0 if none *)
PROCEDURE Kern*(f: Font; a, b: LONGINT): LONGINT;
  VAR sum, k, i, nt, t, version, len, cov, v1, r1, v2, r2: LONGINT;
    done: BOOLEAN;
BEGIN
  sum := 0;
  IF f.nKern > 0 THEN
    i := 0; done := FALSE;
    WHILE i < f.nKern DO
      IF f.kernLookups[i] = -1 THEN done := FALSE
      ELSIF ~done & OT.PairPos(f, f.kernLookups[i], a, b, v1, r1, v2, r2) THEN
        INC(sum, OT.ValueField(f, v1, r1, OT.xAdvance)); done := TRUE
      END;
      INC(i)
    END
  ELSIF f.kernTab THEN
    nt := f.kernTables; t := OT.KernFirst(f);
    FOR i := 0 TO nt - 1 DO
      OT.KernSubtable(f, t, version, len, cov);
      (* format 0, horizontal, neither minimum nor cross-stream *)
      IF (cov DIV 256 = 0) & (cov MOD 8 = 1) THEN
        IF OT.KernPairValue(f, t, a, b, k) THEN INC(sum, k) END;
        IF f.bad THEN RETURN 0 END
      END;
      IF len < 6 THEN RETURN sum END;
      INC(t, len)
    END
  END;
  RETURN sum
END Kern;

(* Ligatures *)

(* liga's ligatures, in lookup, subtable and ligature set order *)
PROCEDURE Ligatures*(f: Font): Ligature;
  VAR head, tail, l: Ligature; i, s, fmt, cov, set, nset, n, k, j, lg, cn, x: LONGINT;
    gs: Ints;
BEGIN
  head := NIL; tail := NIL;
  FOR i := 0 TO f.nLiga - 1 DO
    s := f.ligaLookups[i];
    IF s >= 0 THEN OT.LigatureFormat(f, s, fmt, cov) ELSE fmt := 0 END;
    IF fmt = 1 THEN
      OT.Covered(f, cov, gs, n);
      nset := OT.LigatureSetCount(f, s);
      FOR k := 0 TO nset - 1 DO
        set := OT.LigatureSet(f, s, k);
        FOR j := 0 TO OT.LigatureCount(f, set) - 1 DO
          lg := OT.Ligature(f, set, j);
          cn := OT.LigatureComponents(f, lg);
          IF (k < n) & (gs[k] >= 0) & (cn >= 1) & ~f.bad THEN
            NEW(l); l.n := cn; NEW(l.c, cn); l.c[0] := gs[k];
            FOR x := 1 TO cn - 1 DO l.c[x] := OT.LigatureComponent(f, lg, x) END;
            l.lig := OT.LigatureGlyph(f, lg); l.next := NIL;
            IF tail = NIL THEN head := l ELSE tail.next := l END;
            tail := l
          END
        END
      END
    END
  END;
  RETURN head
END Ligatures;

(* Bounding boxes: of the outlines' curves, as fontforge's AFM files
   give them, not of their points, as glyf's headers do *)

TYPE
  Bounds = RECORD
    empty: BOOLEAN;
    x0, y0, x1, y1: LONGREAL
  END;
  Matrix = RECORD a, b, c, d, e, f: LONGREAL END;  (* x' = ax + cy + e *)

PROCEDURE Include(VAR bb: Bounds; x, y: LONGREAL);
BEGIN
  IF bb.empty THEN bb.x0 := x; bb.x1 := x; bb.y0 := y; bb.y1 := y; bb.empty := FALSE
  ELSE
    IF x < bb.x0 THEN bb.x0 := x END; IF x > bb.x1 THEN bb.x1 := x END;
    IF y < bb.y0 THEN bb.y0 := y END; IF y > bb.y1 THEN bb.y1 := y END
  END
END Include;

(* The extremum of a quadratic's coordinates p0, p1, p2 inside the
   curve, in v, and whether it has one *)
PROCEDURE Extremum(p0, p1, p2: LONGREAL; VAR v: LONGREAL): BOOLEAN;
  VAR d, t: LONGREAL;
BEGIN
  d := p0 - 2 * p1 + p2;
  IF d = 0 THEN RETURN FALSE END;
  t := (p0 - p1) / d;
  IF (t <= 0) OR (t >= 1) THEN RETURN FALSE END;
  v := (1 - t) * (1 - t) * p0 + 2 * t * (1 - t) * p1 + t * t * p2;
  RETURN TRUE
END Extremum;

(* The quadratic from (x0, y0) through control (x1, y1) to (x2, y2) *)
PROCEDURE Quad(VAR bb: Bounds; x0, y0, x1, y1, x2, y2: LONGREAL);
  VAR v: LONGREAL;
BEGIN
  Include(bb, x2, y2);
  IF Extremum(x0, x1, x2, v) THEN Include(bb, v, y0) END;
  IF Extremum(y0, y1, y2, v) THEN Include(bb, x0, v) END
END Quad;

(* Glyph g's outline added to bb, through m; depth limits composites
   that name themselves *)
PROCEDURE AddGlyph(f: Font; g: LONGINT; m: Matrix; depth: INTEGER;
                   VAR bb: Bounds);
  VAR o, len, nc, np, p, i, j, k, s, e, fl, rep, v, flags, x, y: LONGINT;
    xs, ys, ons: Ints; px, py, sx, sy, cx, cy, qx, qy, ux, uy: LONGREAL;
    ctrl: BOOLEAN; n: Matrix; a, b, c, d: LONGREAL;

  PROCEDURE T(x, y: LONGREAL; VAR u, v: LONGREAL);
  BEGIN u := m.a * x + m.c * y + m.e; v := m.b * x + m.d * y + m.f
  END T;

  PROCEDURE F2Dot14(i: LONGINT): LONGREAL;
  BEGIN RETURN OT.S16(f, i) / 16384.0
  END F2Dot14;

BEGIN
  OT.GlyfData(f, g, o, len);
  IF (len < 10) OR (depth > 16) OR f.bad THEN RETURN END;
  nc := OT.S16(f, o);
  IF nc >= 0 THEN
    IF nc = 0 THEN RETURN END;
    np := OT.U16(f, o + 10 + 2 * (nc - 1)) + 1;
    p := o + 10 + 2 * nc;
    p := p + 2 + OT.U16(f, p);  (* past the instructions *)
    NEW(xs, np); NEW(ys, np); NEW(ons, np);
    (* the flags, with their repeats *)
    i := 0;
    WHILE (i < np) & ~f.bad DO
      fl := OT.U8(f, p); INC(p); rep := 0;
      IF ODD(fl DIV 8) THEN rep := OT.U8(f, p); INC(p) END;
      REPEAT ons[i] := fl; INC(i); DEC(rep) UNTIL (rep < 0) OR (i >= np)
    END;
    v := 0;
    FOR i := 0 TO np - 1 DO
      fl := ons[i];
      IF ODD(fl DIV 2) THEN
        IF ODD(fl DIV 16) THEN INC(v, OT.U8(f, p)) ELSE DEC(v, OT.U8(f, p)) END;
        INC(p)
      ELSIF ~ODD(fl DIV 16) THEN INC(v, OT.S16(f, p)); INC(p, 2)
      END;
      xs[i] := v
    END;
    v := 0;
    FOR i := 0 TO np - 1 DO
      fl := ons[i];
      IF ODD(fl DIV 4) THEN
        IF ODD(fl DIV 32) THEN INC(v, OT.U8(f, p)) ELSE DEC(v, OT.U8(f, p)) END;
        INC(p)
      ELSIF ~ODD(fl DIV 32) THEN INC(v, OT.S16(f, p)); INC(p, 2)
      END;
      ys[i] := v
    END;
    IF p > o + len THEN OT.MarkBad(f, o + len) END;
    IF f.bad THEN RETURN END;
    (* each contour, from an on-curve point, or from the midpoint of its
       last and first if it has none; one of a single point draws
       nothing (it is there for hinting), and fontforge leaves it out *)
    s := 0;
    FOR k := 0 TO nc - 1 DO
      e := OT.U16(f, o + 10 + 2 * k);
      IF (e < s) OR (e >= np) THEN OT.MarkBad(f, o + 10 + 2 * k); RETURN END;
      IF e = s THEN (* a single point *)
      ELSE
        j := s; WHILE (j <= e) & ~ODD(ons[j]) DO INC(j) END;
        IF j <= e THEN T(xs[j], ys[j], sx, sy)
        ELSE
          T(xs[e], ys[e], px, py); T(xs[s], ys[s], qx, qy);
          sx := (px + qx) / 2; sy := (py + qy) / 2; j := s - 1
        END;
        Include(bb, sx, sy);
        px := sx; py := sy; ctrl := FALSE;
        FOR i := 1 TO e - s + 1 DO
          x := s + (j - s + i) MOD (e - s + 1);
          T(xs[x], ys[x], qx, qy);
          IF ODD(ons[x]) THEN
            IF ctrl THEN Quad(bb, px, py, cx, cy, qx, qy) ELSE Include(bb, qx, qy) END;
            px := qx; py := qy; ctrl := FALSE
          ELSIF ctrl THEN
            ux := (cx + qx) / 2; uy := (cy + qy) / 2;
            Quad(bb, px, py, cx, cy, ux, uy);
            px := ux; py := uy; cx := qx; cy := qy
          ELSE cx := qx; cy := qy; ctrl := TRUE
          END
        END;
        IF ctrl THEN Quad(bb, px, py, cx, cy, sx, sy) END
      END;
      s := e + 1
    END
  ELSE
    p := o + 10;
    REPEAT
      flags := OT.U16(f, p); g := OT.U16(f, p + 2); INC(p, 4);
      IF ODD(flags) THEN x := OT.S16(f, p); y := OT.S16(f, p + 2); INC(p, 4)
      ELSE x := OT.S8(f, p); y := OT.S8(f, p + 1); INC(p, 2)
      END;
      IF ~ODD(flags DIV 2) THEN x := 0; y := 0 END;  (* points matched: not done *)
      a := 1; b := 0; c := 0; d := 1;
      IF ODD(flags DIV 8) THEN a := F2Dot14(p); d := a; INC(p, 2)
      ELSIF ODD(flags DIV 40H) THEN a := F2Dot14(p); d := F2Dot14(p + 2); INC(p, 4)
      ELSIF ODD(flags DIV 80H) THEN
        a := F2Dot14(p); b := F2Dot14(p + 2); c := F2Dot14(p + 4);
        d := F2Dot14(p + 6); INC(p, 8)
      END;
      (* m after the component's own transformation *)
      n.a := m.a * a + m.c * b; n.b := m.b * a + m.d * b;
      n.c := m.a * c + m.c * d; n.d := m.b * c + m.d * d;
      T(x, y, n.e, n.f);
      AddGlyph(f, g, n, depth + 1, bb)
    UNTIL ~ODD(flags DIV 20H) OR (p >= o + len) OR f.bad
  END
END AddGlyph;

(* Glyph g's bounding box, all 0 if it is empty; FALSE if its outline
   cannot be read (a CFF charstring that cannot be run) *)
PROCEDURE Box*(f: Font; g: LONGINT; VAR x0, y0, x1, y1: LONGREAL): BOOLEAN;
  VAR bb: Bounds; m: Matrix;
BEGIN
  x0 := 0; y0 := 0; x1 := 0; y1 := 0;
  IF f.outlines = cff THEN RETURN Cff.Box(f.cffFont, g, x0, y0, x1, y1) END;
  m.a := 1; m.b := 0; m.c := 0; m.d := 1; m.e := 0; m.f := 0;
  bb.empty := TRUE;
  AddGlyph(f, g, m, 0, bb);
  IF ~bb.empty THEN x0 := bb.x0; y0 := bb.y0; x1 := bb.x1; y1 := bb.y1 END;
  RETURN TRUE
END Box;

(* Glyph names *)

(* Glyph g's name, "" if the font gives none *)
PROCEDURE GlyphName*(f: Font; g: LONGINT; VAR s: ARRAY OF CHAR);
BEGIN
  IF (f.names # NIL) & (g >= 0) & (g < f.numGlyphs) & (f.names[g] # NIL) THEN
    COPY(f.names[g]^, s)
  ELSE s[0] := 0X
  END
END GlyphName;

(* The glyph that cmap gives Unicode u, 0 if none *)
PROCEDURE Lookup*(f: Font; u: LONGINT): LONGINT;
  VAR g: LONGINT;
BEGIN
  g := 0;
  IF u < 0 THEN RETURN 0
  ELSIF f.cmap12 >= 0 THEN g := OT.CmapGlyph(f, f.cmap12, u)
  ELSIF (f.cmap4 >= 0) & (u < 65536) THEN g := OT.CmapGlyph(f, f.cmap4, u)
  END;
  IF f.bad OR (g >= f.numGlyphs) THEN RETURN 0 ELSE RETURN g END
END Lookup;

(* Sorting the glyphs by name, for GlyphByName *)
PROCEDURE SortNames(f: Font);
  VAR a, b, t: Ints; w, i, lo, mid, hi, p, q, k: LONGINT;

  PROCEDURE Le(x, y: LONGINT): BOOLEAN;
  BEGIN RETURN f.names[x]^ <= f.names[y]^
  END Le;

BEGIN
  NEW(a, f.numGlyphs + 1); NEW(b, f.numGlyphs + 1);
  k := 0;
  FOR i := 0 TO f.numGlyphs - 1 DO
    IF f.names[i] # NIL THEN a[k] := i; INC(k) END
  END;
  w := 1;
  WHILE w < k DO
    lo := 0;
    WHILE lo < k DO
      mid := lo + w; IF mid > k THEN mid := k END;
      hi := lo + 2 * w; IF hi > k THEN hi := k END;
      p := lo; q := mid; i := lo;
      WHILE i < hi DO
        IF (q >= hi) OR (p < mid) & Le(a[p], a[q]) THEN b[i] := a[p]; INC(p)
        ELSE b[i] := a[q]; INC(q)
        END;
        INC(i)
      END;
      lo := hi
    END;
    t := a; a := b; b := t; w := 2 * w
  END;
  NEW(f.order, k + 1);
  FOR i := 0 TO k - 1 DO f.order[i] := a[i] END;
  f.order[k] := -1
END SortNames;

(* The glyph named s: by its name, if the font names its glyphs, else
   through its Unicode and cmap; 0 (.notdef) if none *)
PROCEDURE GlyphByName*(f: Font; s: ARRAY OF CHAR): LONGINT;
  VAR lo, hi, m, n: LONGINT;
BEGIN
  IF f.names # NIL THEN
    IF f.order = NIL THEN SortNames(f) END;
    n := LEN(f.order^) - 1; lo := 0; hi := n;
    WHILE lo < hi DO
      m := (lo + hi) DIV 2;
      IF f.names[f.order[m]]^ < s THEN lo := m + 1 ELSE hi := m END
    END;
    IF (lo < n) & (f.names[f.order[lo]]^ = s) THEN RETURN f.order[lo] END
  END;
  RETURN Lookup(f, NameUnicode(s))
END GlyphByName;

(* Opening *)

PROCEDURE NewName(s: ARRAY OF CHAR): Name;
  VAR n, i: LONGINT; r: Name;
BEGIN
  n := 0; WHILE (n < LEN(s)) & (s[n] # 0X) DO INC(n) END;
  NEW(r, n + 1);
  FOR i := 0 TO n - 1 DO r[i] := s[i] END;
  r[n] := 0X;
  RETURN r
END NewName;

(* post's glyph names, of format 1 or 2 *)
PROCEDURE ReadPostNames(f: Font);
  VAR i: LONGINT; s: ARRAY 256 OF CHAR;
BEGIN
  NEW(f.names, f.numGlyphs + 1);
  FOR i := 0 TO f.numGlyphs - 1 DO
    OT.PostName(f, i, s);
    IF s # "" THEN f.names[i] := NewName(s) ELSE f.names[i] := NIL END
  END
END ReadPostNames;

(* The CFF table's glyph names, which are the font's, whatever post
   says, as fontforge takes them *)
PROCEDURE ReadCffNames(f: Font);
  VAR i: LONGINT; s: ARRAY 256 OF CHAR;
BEGIN
  NEW(f.names, f.numGlyphs + 1); f.order := NIL;
  FOR i := 0 TO f.numGlyphs - 1 DO
    Cff.GlyphName(f.cffFont, i, s);
    IF s # "" THEN f.names[i] := NewName(s) ELSE f.names[i] := NIL END
  END;
  IF f.cffFont.bad THEN OT.MarkBad(f, f.cffOff) END
END ReadCffNames;

(* name's PostScript name (nameID 6): Windows's, in UTF-16, of which
   only ASCII is kept, else Macintosh's *)
PROCEDURE ReadPSName(f: Font);
  VAR i, best, plat, enc, lang, id, ln, o, k, j, bo, bn: LONGINT;
BEGIN
  f.psName := "";
  best := -1; bo := 0; bn := 0;
  FOR i := 0 TO f.nameCount - 1 DO
    OT.NameRecord(f, i, plat, enc, lang, id, o, ln);
    IF id = 6 THEN
      IF (plat = 3) & (best # 3) OR (plat = 1) & (best < 0) THEN
        best := plat; bo := o; bn := ln
      END
    END
  END;
  IF best < 0 THEN RETURN END;
  k := 0; j := 0;
  IF best = 3 THEN
    WHILE (j + 1 < bn) & (k < LEN(f.psName) - 1) DO
      IF (OT.U8(f, bo + j) = 0) & (OT.U8(f, bo + j + 1) > 32)
          & (OT.U8(f, bo + j + 1) < 127) THEN
        f.psName[k] := CHR(OT.U8(f, bo + j + 1)); INC(k)
      END;
      INC(j, 2)
    END
  ELSE
    WHILE (j < bn) & (k < LEN(f.psName) - 1) DO
      IF (OT.U8(f, bo + j) > 32) & (OT.U8(f, bo + j) < 127) THEN
        f.psName[k] := CHR(OT.U8(f, bo + j)); INC(k)
      END;
      INC(j)
    END
  END;
  f.psName[k] := 0X
END ReadPSName;

(* cmap's Unicode subtables: format 12 (Windows UCS-4, or Unicode),
   format 4 (Windows BMP, or Unicode) *)
PROCEDURE ReadCmap(f: Font);
  VAR i, plat, enc, s, fmt: LONGINT;
BEGIN
  FOR i := 0 TO f.cmapCount - 1 DO
    OT.CmapRecord(f, i, plat, enc, s);
    IF (plat = 0) OR (plat = 3) & ((enc = 1) OR (enc = 10)) THEN
      fmt := OT.CmapFormat(f, s);
      IF (fmt = 12) & (f.cmap12 < 0) THEN f.cmap12 := s
      ELSIF (fmt = 4) & (f.cmap4 < 0) THEN f.cmap4 := s
      END
    END
  END
END ReadCmap;

(* Opens the font in d[0 .. len-1]: FALSE, with why, if it is not one
   that can be read *)
PROCEDURE Open*(d: Bytes; len: LONGINT; VAR f: Font;
                VAR why: ARRAY OF CHAR): BOOLEAN;
  VAR t, tn: LONGINT; e: OT.Error;
BEGIN
  NEW(f);
  f.hasOS2 := FALSE; f.psName := ""; f.cmap4 := -1; f.cmap12 := -1;
  f.kernTab := FALSE; f.nKern := 0; f.nLiga := 0;
  f.names := NIL; f.order := NIL;
  IF ~OT.Open(f, d, len, e) THEN
    CASE e.kind OF
    | OT.collection: COPY("a font collection, which cannot be read", why)
    | OT.shortDirectory: COPY("font file ends early", why)
    | OT.tableOutside: COPY("a table outside the font file", why)
    ELSE COPY("not an OpenType or TrueType font", why)
    END;
    RETURN FALSE
  END;

  IF ~OT.Table(f, "head", t, tn) OR (tn < 54) OR ~OT.ReadHead(f, e) THEN
    COPY("no head table in font", why); RETURN FALSE
  END;
  IF (f.unitsPerEm < 16) OR (f.unitsPerEm > 16384) THEN
    COPY("bad unitsPerEm in font", why); RETURN FALSE
  END;

  IF ~OT.Table(f, "maxp", t, tn) OR (tn < 6) OR ~OT.ReadMaxp(f, e) THEN
    COPY("no maxp table in font", why); RETURN FALSE
  END;
  IF f.numGlyphs = 0 THEN COPY("no glyphs in font", why); RETURN FALSE END;

  IF ~OT.Table(f, "hhea", t, tn) OR (tn < 36) OR ~OT.ReadHhea(f, e) THEN
    COPY("no hhea table in font", why); RETURN FALSE
  END;
  IF (f.numHMetrics = 0) OR (f.numHMetrics > f.numGlyphs) THEN
    COPY("bad numberOfHMetrics in font", why); RETURN FALSE
  END;
  IF ~OT.ReadHmtx(f, tn, e)
      OR (tn < 4 * f.numHMetrics + 2 * (f.numGlyphs - f.numHMetrics)) THEN
    COPY("no hmtx table in font, or a short one", why); RETURN FALSE
  END;

  f.hasOS2 := OT.Table(f, "OS/2", t, tn) & (tn >= 78) & OT.ReadOS2(f, e);

  IF OT.Table(f, "post", t, tn) & (tn >= 32) & OT.ReadPost(f, e) THEN
    IF (f.postFormat = 10000H) OR (f.postFormat = 20000H) & (tn >= 34) THEN
      ReadPostNames(f)
    END
  END;

  IF OT.ReadName(f, e) THEN ReadPSName(f) END;
  IF OT.ReadCmap(f, e) THEN ReadCmap(f) END;

  IF f.outlines = trueType THEN
    IF ~OT.ReadGlyf(f, tn, e) THEN
      COPY("no glyf or loca table in font", why); RETURN FALSE
    END;
    IF (f.indexToLocFormat = 1) & (tn < 4 * (f.numGlyphs + 1))
        OR (f.indexToLocFormat # 1) & (tn < 2 * (f.numGlyphs + 1)) THEN
      COPY("a short loca table in font", why); RETURN FALSE
    END
  ELSIF ~OT.ReadCff(f, e) THEN
    IF e.kind = OT.noTable THEN COPY("no CFF table in font", why)
    ELSE COPY(e.text, why)
    END;
    RETURN FALSE
  ELSIF f.cffFont.numGlyphs # f.numGlyphs THEN
    COPY("CFF and maxp disagree on the number of glyphs", why); RETURN FALSE
  ELSIF ~f.cffFont.cid THEN ReadCffNames(f)
  END;

  Lookups(f, "GPOS", "kern", 2, 9, f.kernLookups, f.nKern);
  Lookups(f, "GSUB", "liga", 4, 7, f.ligaLookups, f.nLiga);
  f.kernTab := (f.nKern = 0) & OT.ReadKern(f, e) & (f.kernVersion = 0);

  IF f.bad OR f.postCut THEN COPY("font file damaged", why); RETURN FALSE END;
  RETURN TRUE
END Open;

END LoutOpenType.
