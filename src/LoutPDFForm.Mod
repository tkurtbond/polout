MODULE LoutPDFForm;
(* LoutPDFForm: an EPS file that polout's PostScript interpreter can't
   run, made by ghostscript into a PDF page, which becomes a form
   XObject in polout's PDF (decision 23; PLAN.md, Phase 14.2.5).

   gs is run as "gs -q -dSAFER -dBATCH -dNOPAUSE -sDEVICE=pdfwrite
   -dEPSCrop ...", found on PATH, with no shell between, its standard
   streams /dev/null (gs prints its errors on standard output, which
   may be polout's PDF). It writes its PDF into lout.gs.pdf in the
   current directory, where lout writes lout.eps, which is read and
   removed. -dCompatibilityLevel=1.4 keeps gs from object streams and
   cross-reference streams, which PDF 1.5 brought, so that the file has
   a cross-reference table, the one kind read here; and
   -dAutoRotatePages=/None keeps it from turning a page whose text runs
   up the page. Without compression (polout's -z) gs is told not to
   compress either, so that the cases can be read.

   With -dEPSCrop, gs makes the page the size of the EPS file's
   bounding box, %%HiResBoundingBox's if it has one, whose lower left
   corner is the page's origin, and cuts off what lies outside it. The
   caller places the page by HiRes, which says that corner.

   Of gs's file, what is kept is its page's one content stream, its
   MediaBox (the form's /BBox), its /Resources and /Group, and every
   object they lead to, each copied as gs wrote it but for the numbers
   of the objects it refers to, which become the writer's (Map). A
   stream's bytes are copied as they are, compressed or not.

   New code for polout, under the GNU General Public License, version 3
   or later (COPYING). *)

IMPORT LoutIO, LoutLibc, LS := LoutStrings, UnixProcesses, UnixErrors;

CONST
  gsOut = "lout.gs.pdf";
  maxDepth = 32;  (* of the page tree, and of references to references *)

  (* tokens *)
  tEnd = 0; tNum = 1; tName = 2; tString = 3; tDictOpen = 4;
  tDictClose = 5; tArrOpen = 6; tArrClose = 7; tWord = 8; tOther = 9;

TYPE
  Chars* = POINTER TO ARRAY OF CHAR;
  Longs = POINTER TO ARRAY OF LONGINT;

  (* A form: pdf[0..len-1] gs's file; dataPos and dataLen its content
     stream's bytes in pdf; version its header's 1.<version>; box its
     page's MediaBox. Its objects to copy are count, each with the
     number Map gave it. *)
  Form* = POINTER TO FormDesc;
  FormDesc* = RECORD
    pdf-: Chars;
    len: LONGINT;
    version-: INTEGER;
    box-: ARRAY 4 OF REAL;
    x*, y*: REAL;       (* where the client draws the page's origin *)
    dataPos-, dataLen-: LONGINT;
    count-: LONGINT;
    offset: Longs;      (* each object's offset in pdf, 0 if none *)
    old: Longs;         (* the objects to copy, by gs's number *)
    new: Longs;         (* by gs's number, the writer's *)
    boxAt, resAt, groupAt, filterAt, parmsAt: LONGINT  (* values' positions, or -1 *)
  END;

VAR
  p: Chars;    (* the file being read: the form's pdf *)
  n: LONGINT;  (* its length *)

(* ---------------------------------------------------------------- *)
(* Tokens *)

PROCEDURE IsWhite(c: CHAR): BOOLEAN;
BEGIN
  RETURN (c = 0X) OR (c = 9X) OR (c = 0AX) OR (c = 0CX) OR (c = 0DX) OR (c = " ")
END IsWhite;

PROCEDURE IsDelim(c: CHAR): BOOLEAN;
BEGIN
  RETURN (c = "(") OR (c = ")") OR (c = "<") OR (c = ">") OR (c = "[")
    OR (c = "]") OR (c = "{") OR (c = "}") OR (c = "/") OR (c = "%")
END IsDelim;

(* pos past white space and comments *)
PROCEDURE Skip(VAR pos: LONGINT);
BEGIN
  LOOP
    WHILE (pos < n) & IsWhite(p[pos]) DO INC(pos) END;
    IF (pos < n) & (p[pos] = "%") THEN
      WHILE (pos < n) & (p[pos] # 0AX) & (p[pos] # 0DX) DO INC(pos) END
    ELSE EXIT
    END
  END
END Skip;

(* The token after pos: its kind, and where it begins, start; pos past
   it *)
PROCEDURE Token(VAR pos, start: LONGINT): INTEGER;
  VAR c: CHAR; depth, kind: INTEGER;
BEGIN
  Skip(pos); start := pos;
  IF pos >= n THEN RETURN tEnd END;
  c := p[pos]; INC(pos);
  IF c = "(" THEN
    depth := 1;
    WHILE (pos < n) & (depth > 0) DO
      IF p[pos] = 5CX THEN INC(pos)  (* \ escapes the next byte *)
      ELSIF p[pos] = "(" THEN INC(depth)
      ELSIF p[pos] = ")" THEN DEC(depth)
      END;
      INC(pos)
    END;
    kind := tString
  ELSIF c = "<" THEN
    IF (pos < n) & (p[pos] = "<") THEN INC(pos); kind := tDictOpen
    ELSE
      WHILE (pos < n) & (p[pos] # ">") DO INC(pos) END;
      INC(pos); kind := tString
    END
  ELSIF c = ">" THEN
    IF (pos < n) & (p[pos] = ">") THEN INC(pos) END;
    kind := tDictClose
  ELSIF c = "[" THEN kind := tArrOpen
  ELSIF c = "]" THEN kind := tArrClose
  ELSIF (c = ")") OR (c = "{") OR (c = "}") THEN kind := tOther
  ELSE
    WHILE (pos < n) & ~IsWhite(p[pos]) & ~IsDelim(p[pos]) DO INC(pos) END;
    IF c = "/" THEN kind := tName
    ELSIF (c = "+") OR (c = "-") OR (c = ".") OR (c >= "0") & (c <= "9") THEN
      kind := tNum
    ELSE kind := tWord
    END
  END;
  IF pos > n THEN pos := n END;
  RETURN kind
END Token;

(* Whether p[start..end-1] is word *)
PROCEDURE Is(start, end: LONGINT; word: ARRAY OF CHAR): BOOLEAN;
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE (start + i < end) & (i < LEN(word)) & (word[i] # 0X) & (p[start + i] = word[i]) DO
    INC(i)
  END;
  RETURN (start + i = end) & ((i = LEN(word)) OR (word[i] = 0X))
END Is;

(* Whether p[start..end-1] is a whole number, not too big, and which *)
PROCEDURE Int(start, end: LONGINT; VAR v: LONGINT): BOOLEAN;
  VAR i: LONGINT;
BEGIN
  IF start >= end THEN RETURN FALSE END;
  v := 0;
  FOR i := start TO end - 1 DO
    IF (p[i] < "0") OR (p[i] > "9") OR (v > 100000000) THEN RETURN FALSE END;
    v := v * 10 + ORD(p[i]) - ORD("0")
  END;
  RETURN TRUE
END Int;

(* Whether a reference, "num gen R", follows pos; then num, and pos
   past it *)
PROCEDURE IsRef(VAR pos, num: LONGINT): BOOLEAN;
  VAR q, s, g: LONGINT;
BEGIN
  q := pos;
  IF (Token(q, s) # tNum) OR ~Int(s, q, num) THEN RETURN FALSE END;
  IF (Token(q, s) # tNum) OR ~Int(s, q, g) THEN RETURN FALSE END;
  IF (Token(q, s) # tWord) OR ~Is(s, q, "R") THEN RETURN FALSE END;
  pos := q; RETURN TRUE
END IsRef;

(* Whether the next byte after white space at pos is c *)
PROCEDURE Next(pos: LONGINT; c: CHAR): BOOLEAN;
BEGIN Skip(pos); RETURN (pos < n) & (p[pos] = c)
END Next;

(* pos past the value after it; FALSE if there is none *)
PROCEDURE SkipValue(VAR pos: LONGINT): BOOLEAN;
  VAR s, num: LONGINT; k: INTEGER;
BEGIN
  IF IsRef(pos, num) THEN RETURN TRUE END;
  k := Token(pos, s);
  IF k = tDictOpen THEN
    WHILE ~Next(pos, ">") DO
      IF ~SkipValue(pos) THEN RETURN FALSE END
    END;
    RETURN Token(pos, s) = tDictClose
  ELSIF k = tArrOpen THEN
    WHILE ~Next(pos, "]") DO
      IF ~SkipValue(pos) THEN RETURN FALSE END
    END;
    RETURN Token(pos, s) = tArrClose
  ELSE RETURN (k = tNum) OR (k = tName) OR (k = tString) OR (k = tWord)
  END
END SkipValue;

(* The value of key in the dictionary after pos: where it begins, v *)
PROCEDURE Get(pos: LONGINT; key: ARRAY OF CHAR; VAR v: LONGINT): BOOLEAN;
  VAR s, e: LONGINT;
BEGIN
  IF Token(pos, s) # tDictOpen THEN RETURN FALSE END;
  LOOP
    IF Token(pos, s) # tName THEN RETURN FALSE END;  (* >>, or not a dictionary *)
    e := pos; Skip(pos); v := pos;
    IF ~SkipValue(pos) THEN RETURN FALSE END;
    IF Is(s + 1, e, key) THEN RETURN TRUE END
  END
END Get;

(* Object num's value: where it begins, v *)
PROCEDURE Obj(f: Form; num: LONGINT; VAR v: LONGINT): BOOLEAN;
  VAR pos, s, x: LONGINT;
BEGIN
  IF (num <= 0) OR (num >= LEN(f.offset^)) OR (f.offset[num] = 0) THEN RETURN FALSE END;
  pos := f.offset[num];
  IF (Token(pos, s) # tNum) OR ~Int(s, pos, x) OR (x # num) THEN RETURN FALSE END;
  IF Token(pos, s) # tNum THEN RETURN FALSE END;
  IF (Token(pos, s) # tWord) OR ~Is(s, pos, "obj") THEN RETURN FALSE END;
  Skip(pos); v := pos; RETURN TRUE
END Obj;

(* v, the position of a value, moved to what it refers to, if it is a
   reference, and so on *)
PROCEDURE Resolve(f: Form; VAR v: LONGINT): BOOLEAN;
  VAR q, num: LONGINT; i: INTEGER;
BEGIN
  FOR i := 0 TO maxDepth DO
    q := v;
    IF ~IsRef(q, num) THEN Skip(v); RETURN TRUE END;
    IF ~Obj(f, num, v) THEN RETURN FALSE END
  END;
  RETURN FALSE
END Resolve;

(* The number after pos *)
PROCEDURE Real(VAR pos: LONGINT; VAR r: REAL): BOOLEAN;
  VAR s, i: LONGINT; t: ARRAY 32 OF CHAR;
BEGIN
  IF (Token(pos, s) # tNum) OR (pos - s >= LEN(t)) THEN RETURN FALSE END;
  FOR i := s TO pos - 1 DO t[i - s] := p[i] END;
  t[pos - s] := 0X;
  RETURN LoutLibc.ScanReal(t, 0, r)
END Real;

(* The stream of the object whose value is at v: its bytes'
   position and length *)
PROCEDURE Stream(f: Form; v: LONGINT; VAR pos, len: LONGINT): BOOLEAN;
  VAR q, s, lv: LONGINT;
BEGIN
  q := v;
  IF ~SkipValue(q) OR (Token(q, s) # tWord) OR ~Is(s, q, "stream") THEN RETURN FALSE END;
  IF (q < n) & (p[q] = 0DX) THEN INC(q) END;
  IF (q < n) & (p[q] = 0AX) THEN INC(q) END;
  IF ~Get(v, "Length", lv) OR ~Resolve(f, lv) THEN RETURN FALSE END;
  s := lv;
  IF (Token(lv, s) # tNum) OR ~Int(s, lv, len) OR (q + len > n) THEN RETURN FALSE END;
  pos := q; RETURN TRUE
END Stream;

(* ---------------------------------------------------------------- *)
(* Reading gs's file *)

PROCEDURE SetOffset(f: Form; num, off: LONGINT);
  VAR o: Longs; i: LONGINT;
BEGIN
  IF num >= LEN(f.offset^) THEN
    i := 2 * LEN(f.offset^); WHILE num >= i DO i := 2 * i END;
    NEW(o, i);
    FOR i := 0 TO LEN(o^) - 1 DO o[i] := 0 END;
    FOR i := 0 TO LEN(f.offset^) - 1 DO o[i] := f.offset[i] END;
    f.offset := o
  END;
  f.offset[num] := off
END SetOffset;

(* The cross-reference table, and the trailer's position, t *)
PROCEDURE ReadXref(f: Form; VAR t: LONGINT): BOOLEAN;
  VAR pos, s, e, first, cnt, off, i: LONGINT;
BEGIN
  pos := n - 1; s := n - 1024; IF s < 0 THEN s := 0 END;
  WHILE (pos >= s) & ~Is(pos, pos + 9, "startxref") DO DEC(pos) END;
  IF pos < s THEN RETURN FALSE END;
  INC(pos, 9);
  IF (Token(pos, s) # tNum) OR ~Int(s, pos, off) OR (off >= n) THEN RETURN FALSE END;
  pos := off;
  IF (Token(pos, s) # tWord) OR ~Is(s, pos, "xref") THEN RETURN FALSE END;
  NEW(f.offset, 64);
  FOR i := 0 TO 63 DO f.offset[i] := 0 END;
  LOOP
    e := pos;
    IF Token(e, s) # tNum THEN EXIT END;
    IF ~Int(s, e, first) OR (Token(e, s) # tNum) OR ~Int(s, e, cnt) THEN RETURN FALSE END;
    pos := e;
    FOR i := 0 TO cnt - 1 DO
      IF (Token(pos, s) # tNum) OR ~Int(s, pos, off) OR (Token(pos, s) # tNum)
        OR (Token(pos, s) # tWord) THEN RETURN FALSE
      END;
      IF Is(s, pos, "n") THEN SetOffset(f, first + i, off) END
    END
  END;
  IF (Token(pos, s) # tWord) OR ~Is(s, pos, "trailer") THEN RETURN FALSE END;
  Skip(pos); t := pos;
  RETURN TRUE
END ReadXref;

(* The one page, at v *)
PROCEDURE FindPage(f: Form; t: LONGINT; VAR v: LONGINT): BOOLEAN;
  VAR kids, num: LONGINT; s, i: LONGINT;
BEGIN
  IF ~Get(t, "Root", v) OR ~Resolve(f, v) OR ~Get(v, "Pages", v) OR ~Resolve(f, v) THEN
    RETURN FALSE
  END;
  i := 0;
  WHILE Get(v, "Kids", kids) DO
    IF (i = maxDepth) OR ~Resolve(f, kids) OR (Token(kids, s) # tArrOpen)
      OR ~IsRef(kids, num) OR ~Obj(f, num, v) THEN RETURN FALSE
    END;
    INC(i)
  END;
  RETURN TRUE
END FindPage;

(* The objects the value after pos and before end refers to, added to
   those to copy *)
PROCEDURE Refs(f: Form; pos, end: LONGINT);
  VAR s, num, i: LONGINT; o: Longs; known: BOOLEAN;
BEGIN
  WHILE pos < end DO
    IF IsRef(pos, num) THEN
      known := FALSE;
      FOR i := 0 TO f.count - 1 DO known := known OR (f.old[i] = num) END;
      IF ~known THEN
        IF f.count = LEN(f.old^) THEN
          NEW(o, 2 * f.count);
          FOR i := 0 TO f.count - 1 DO o[i] := f.old[i] END;
          f.old := o
        END;
        f.old[f.count] := num; INC(f.count)
      END
    ELSIF Token(pos, s) = tEnd THEN pos := end
    END
  END
END Refs;

(* Refs of the value at v, if v is not -1 *)
PROCEDURE ValueRefs(f: Form; v: LONGINT): BOOLEAN;
  VAR e: LONGINT;
BEGIN
  IF v < 0 THEN RETURN TRUE END;
  e := v;
  IF ~SkipValue(e) THEN RETURN FALSE END;
  Refs(f, v, e); RETURN TRUE
END ValueRefs;

(* The value of key in the dictionary at v, at w, or -1 *)
PROCEDURE Optional(v: LONGINT; key: ARRAY OF CHAR; VAR w: LONGINT);
BEGIN IF ~Get(v, key, w) THEN w := -1 END
END Optional;

(* Read(pdf, len, f, why): f, the form of the page of PDF file
   pdf[0..len-1], as gs writes it; FALSE, with why, if it can't be
   read *)
PROCEDURE Read*(pdf: Chars; len: LONGINT; VAR f: Form; VAR why: ARRAY OF CHAR): BOOLEAN;
  VAR t, page, c, q, s, v, i: LONGINT;
BEGIN
  NEW(f); f.pdf := pdf; f.len := len; p := pdf; n := len; f.x := 0; f.y := 0;
  f.count := 0; NEW(f.old, 16);
  IF (n < 8) OR ~Is(0, 5, "%PDF-") OR (p[6] # ".") THEN
    COPY("gs's file is not PDF", why); RETURN FALSE
  END;
  f.version := ORD(p[7]) - ORD("0");
  IF ~ReadXref(f, t) OR ~FindPage(f, t, page) THEN
    COPY("gs's PDF can't be read", why); RETURN FALSE
  END;
  IF ~Get(page, "MediaBox", f.boxAt) THEN
    COPY("gs's page has no MediaBox", why); RETURN FALSE
  END;
  q := f.boxAt;
  IF ~Resolve(f, q) OR (Token(q, s) # tArrOpen) OR ~Real(q, f.box[0])
    OR ~Real(q, f.box[1]) OR ~Real(q, f.box[2]) OR ~Real(q, f.box[3]) THEN
    COPY("gs's page has no MediaBox", why); RETURN FALSE
  END;
  Optional(page, "Resources", f.resAt);
  Optional(page, "Group", f.groupAt);
  IF ~Get(page, "Contents", c) OR ~Resolve(f, c) THEN
    COPY("gs's page has no contents", why); RETURN FALSE
  END;
  IF Next(c, "[") THEN  (* an array of one, or none *)
    q := c;
    IF (Token(q, s) # tArrOpen) OR ~IsRef(q, v) OR ~Next(q, "]") OR ~Obj(f, v, c) THEN
      COPY("gs's page has more than one content stream", why); RETURN FALSE
    END
  END;
  IF ~Stream(f, c, f.dataPos, f.dataLen) THEN
    COPY("gs's page has no contents", why); RETURN FALSE
  END;
  Optional(c, "Filter", f.filterAt);
  Optional(c, "DecodeParms", f.parmsAt);
  IF ~ValueRefs(f, f.boxAt) OR ~ValueRefs(f, f.resAt) OR ~ValueRefs(f, f.groupAt)
    OR ~ValueRefs(f, f.filterAt) OR ~ValueRefs(f, f.parmsAt) THEN
    COPY("gs's PDF can't be read", why); RETURN FALSE
  END;
  (* each object to copy, and those it refers to, which join the end *)
  i := 0;
  WHILE i < f.count DO
    IF ~Obj(f, f.old[i], v) OR ~ValueRefs(f, v) THEN
      COPY("gs's PDF can't be read", why); RETURN FALSE
    END;
    INC(i)
  END;
  NEW(f.new, LEN(f.offset^));
  FOR i := 0 TO LEN(f.new^) - 1 DO f.new[i] := 0 END;
  RETURN TRUE
END Read;

(* ---------------------------------------------------------------- *)
(* Running gs *)

(* Make(file, compress, f, why): f, the form gs makes of EPS file
   file, compressed or not; FALSE, with why, if gs can't be run or
   fails *)
PROCEDURE Make*(file: ARRAY OF CHAR; compress: BOOLEAN; VAR f: Form;
    VAR why: ARRAY OF CHAR): BOOLEAN;
  VAR cmd: UnixProcesses.Command; pr: UnixProcesses.Process;
    err: UnixErrors.Error; b: LS.Buffer; fp: LoutIO.File; pdf, bigger: Chars;
    len, got, i: LONGINT; done: BOOLEAN;
BEGIN
  cmd := UnixProcesses.NewCommand("gs");
  UnixProcesses.Add(cmd, "-q"); UnixProcesses.Add(cmd, "-dSAFER");
  UnixProcesses.Add(cmd, "-dBATCH"); UnixProcesses.Add(cmd, "-dNOPAUSE");
  UnixProcesses.Add(cmd, "-sDEVICE=pdfwrite"); UnixProcesses.Add(cmd, "-dEPSCrop");
  UnixProcesses.Add(cmd, "-dCompatibilityLevel=1.4");
  UnixProcesses.Add(cmd, "-dAutoRotatePages=/None");
  IF ~compress THEN
    UnixProcesses.Add(cmd, "-dCompressPages=false");
    UnixProcesses.Add(cmd, "-dCompressStreams=false");
    UnixProcesses.Add(cmd, "-dCompressFonts=false");
    UnixProcesses.Add(cmd, "-dEncodeColorImages=false");
    UnixProcesses.Add(cmd, "-dEncodeGrayImages=false");
    UnixProcesses.Add(cmd, "-dEncodeMonoImages=false")
  END;
  UnixProcesses.Add(cmd, "-sOutputFile=lout.gs.pdf");  (* gsOut *)
  (* -f, so that a name beginning with - is a file's *)
  LS.Clear(b); LS.Append(b, "-f"); LS.Append(b, file);
  UnixProcesses.Add(cmd, b.s^);
  UnixProcesses.SetInput(cmd, UnixProcesses.null);
  UnixProcesses.SetOutput(cmd, UnixProcesses.null);
  UnixProcesses.SetError(cmd, UnixProcesses.null);
  done := LoutLibc.Remove(gsOut);
  IF ~UnixProcesses.Start(cmd, pr, err) THEN COPY("no gs to run", why); RETURN FALSE END;
  IF ~UnixProcesses.Wait(pr, err) OR ~pr.exited OR (pr.status # 0) THEN
    done := LoutLibc.Remove(gsOut);
    COPY("gs failed", why); RETURN FALSE
  END;
  fp := LoutIO.Open(gsOut, "r");
  IF fp = NIL THEN COPY("gs wrote no PDF", why); RETURN FALSE END;
  NEW(pdf, 65536); len := 0;
  LOOP
    IF len = LEN(pdf^) THEN
      NEW(bigger, 2 * len);
      FOR i := 0 TO len - 1 DO bigger[i] := pdf[i] END;
      pdf := bigger
    END;
    got := LoutIO.Read(fp, pdf^, len, LEN(pdf^) - len);
    IF got <= 0 THEN EXIT END;
    INC(len, got)
  END;
  done := LoutIO.Close(fp);
  done := LoutLibc.Remove(gsOut);
  RETURN Read(pdf, len, f, why)
END Make;

(* HiRes(text, llx, lly): the lower left corner of %%HiResBoundingBox
   in EPS file text's header, as gs's -dEPSCrop takes it; FALSE if it
   has none *)
PROCEDURE HiRes*(VAR text: ARRAY OF CHAR; VAR llx, lly: REAL): BOOLEAN;
  CONST key = "%%HiResBoundingBox:";
  VAR i, k: LONGINT;

  (* whether text[i..] begins with word *)
  PROCEDURE At(VAR text: ARRAY OF CHAR; i: LONGINT; word: ARRAY OF CHAR): BOOLEAN;
    VAR j: LONGINT;
  BEGIN
    j := 0;
    WHILE (word[j] # 0X) & (i + j < LEN(text)) & (text[i + j] = word[j]) DO INC(j) END;
    RETURN word[j] = 0X
  END At;

BEGIN
  i := 0;
  WHILE (i < LEN(text)) & (text[i] # 0X) DO
    (* text[i] begins a line *)
    IF text[i] # "%" THEN RETURN FALSE END;  (* the header is over *)
    IF At(text, i, key) THEN
      k := i + LEN(key) - 1;
      RETURN LoutLibc.ScanRealAt(text, k, llx) & LoutLibc.ScanRealAt(text, k, lly)
    ELSIF At(text, i, "%%EndComments") THEN RETURN FALSE
    END;
    WHILE (i < LEN(text)) & (text[i] # 0X) & (text[i] # 0AX) & (text[i] # 0DX) DO INC(i) END;
    WHILE (i < LEN(text)) & ((text[i] = 0AX) OR (text[i] = 0DX)) DO INC(i) END
  END;
  RETURN FALSE
END HiRes;

(* ---------------------------------------------------------------- *)
(* Writing the form *)

(* Map(f, i, num): f's object i is to be the writer's object num *)
PROCEDURE Map*(f: Form; i, num: LONGINT);
BEGIN f.new[f.old[i]] := num
END Map;

(* Number(f, i): the writer's number for f's object i *)
PROCEDURE Number*(f: Form; i: LONGINT): LONGINT;
BEGIN RETURN f.new[f.old[i]]
END Number;

(* b gets p[from..to-1], each reference given its writer's number,
   all else as it is *)
PROCEDURE Copy(f: Form; from, to: LONGINT; VAR b: LS.Buffer);
  VAR q, s, num, i: LONGINT; k: INTEGER;
BEGIN
  WHILE from < to DO
    q := from; Skip(q); IF q > to THEN q := to END;
    FOR i := from TO q - 1 DO LS.Char(b, p[i]) END;
    from := q;
    IF from < to THEN
      IF IsRef(q, num) THEN
        LS.Int(b, f.new[num]); LS.Append(b, " 0 R")
      ELSE
        k := Token(q, s); IF q > to THEN q := to END;
        FOR i := from TO q - 1 DO LS.Char(b, p[i]) END
      END;
      from := q
    END
  END
END Copy;

(* The value at v, copied *)
PROCEDURE Value(f: Form; v: LONGINT; VAR b: LS.Buffer);
  VAR e: LONGINT; ok: BOOLEAN;
BEGIN
  e := v; ok := SkipValue(e); ASSERT(ok, 105);  (* Read went over it *)
  Copy(f, v, e, b)
END Value;

(* Object(f, i, b, pos, len): b, f's object i's value, and if it is a
   stream, its bytes pdf[pos..pos+len-1], else len -1 *)
PROCEDURE Object*(f: Form; i: LONGINT; VAR b: LS.Buffer; VAR pos, len: LONGINT);
  VAR v: LONGINT; ok: BOOLEAN;
BEGIN
  p := f.pdf; n := f.len;
  ok := Obj(f, f.old[i], v); ASSERT(ok, 105);
  LS.Clear(b); Value(f, v, b);
  IF ~Stream(f, v, pos, len) THEN len := -1 END
END Object;

(* Head(f, b): the form's dictionary; its stream is
   pdf[dataPos..dataPos+dataLen-1] *)
PROCEDURE Head*(f: Form; VAR b: LS.Buffer);
BEGIN
  p := f.pdf; n := f.len;
  LS.Clear(b);
  LS.Append(b, "<<"); LS.Char(b, 0AX);
  LS.Append(b, "/Type /XObject"); LS.Char(b, 0AX);
  LS.Append(b, "/Subtype /Form"); LS.Char(b, 0AX);
  LS.Append(b, "/BBox "); Value(f, f.boxAt, b); LS.Char(b, 0AX);
  LS.Append(b, "/Resources ");
  IF f.resAt >= 0 THEN Value(f, f.resAt, b) ELSE LS.Append(b, "<< >>") END;
  LS.Char(b, 0AX);
  IF f.groupAt >= 0 THEN
    LS.Append(b, "/Group "); Value(f, f.groupAt, b); LS.Char(b, 0AX)
  END;
  IF f.filterAt >= 0 THEN
    LS.Append(b, "/Filter "); Value(f, f.filterAt, b); LS.Char(b, 0AX)
  END;
  IF f.parmsAt >= 0 THEN
    LS.Append(b, "/DecodeParms "); Value(f, f.parmsAt, b); LS.Char(b, 0AX)
  END;
  LS.Append(b, "/Length "); LS.Int(b, f.dataLen); LS.Char(b, 0AX);
  LS.Append(b, ">>")
END Head;

END LoutPDFForm.
