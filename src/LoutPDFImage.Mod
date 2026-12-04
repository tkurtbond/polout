MODULE LoutPDFImage;
(* LoutPDFImage: JPEG and PNG files read into what a PDF image XObject
   needs, for @IncludeGraphic in PDF, which lout 3.41 cannot do (its
   50.4: "cannot include EPS file in PDF output"); PLAN.md, Phase
   14.1.4.

   A file is known by its first bytes, not by its name. Its size on
   the page is its pixels at the density it records (JFIF's or EXIF's
   for JPEG, pHYs for PNG), or at 72 to the inch without one.

   A JPEG goes into the PDF as it is (/DCTDecode): grey, RGB or CMYK,
   8 bits, baseline or progressive (PDF 1.3). An Adobe CMYK JPEG (with
   an APP14 "Adobe" segment) holds its inks inverted, as Photoshop
   writes them, so it gets /Decode [1 0 1 0 1 0 1 0], as other PDF
   writers give it.

   A PNG of 8 bits or fewer, grey, RGB or palette, not interlaced, goes
   in as its IDAT data, already a zlib stream with PNG's row filters,
   which /FlateDecode's /Predictor 15 undoes; nothing is inflated. Any
   other PNG (interlaced, 16 bits, or with alpha) is inflated
   (LoutDeflate, through polibz), its rows unfiltered, interlacing
   undone, 16-bit samples cut to their high byte (PDF before 1.5 has
   no 16), grey of fewer bits widened to 8, and its alpha, if any,
   split into a soft mask (/SMask, PDF 1.4); the rest deflated again.
   A palette's or colour's transparency (tRNS) is ignored: the image
   is drawn opaque.

   New code for polout, under the GNU General Public License, version 3
   or later (COPYING). *)

IMPORT LoutIO, LS := LoutStrings, Z := LoutDeflate;

CONST
  (* Sniff's results *)
  none* = 0; jpeg* = 1; png* = 2;
  chunk = 65536;

TYPE
  Bytes* = Z.Bytes;

  Image* = POINTER TO ImageDesc;
  ImageDesc* = RECORD
    kind-: INTEGER;
    width-, height-: LONGINT;     (* in pixels *)
    xdpi-, ydpi-: REAL;           (* the density recorded, or 0 *)
    bits-: INTEGER;               (* /BitsPerComponent *)
    colorSpace-: LS.String;       (* a name, or an /Indexed array *)
    filter-: ARRAY 16 OF CHAR;    (* /DCTDecode or /FlateDecode *)
    parms-: LS.String;            (* /DecodeParms, or "" *)
    decode-: LS.String;           (* /Decode, or "" *)
    data-: Bytes; len-: LONGINT;  (* the stream, data[0 .. len-1] *)
    smask-: Image;                (* the alpha channel, or NIL *)
    version-: INTEGER             (* the PDF 1.x it needs *)
  END;

(* What the file's first n bytes, head, say it is *)
PROCEDURE Sniff*(VAR head: ARRAY OF CHAR; n: LONGINT): INTEGER;
BEGIN
  IF (n >= 3) & (head[0] = 0FFX) & (head[1] = 0D8X) & (head[2] = 0FFX) THEN
    RETURN jpeg
  ELSIF (n >= 8) & (head[0] = 89X) & (head[1] = "P") & (head[2] = "N")
      & (head[3] = "G") & (head[4] = 0DX) & (head[5] = 0AX)
      & (head[6] = 1AX) & (head[7] = 0AX) THEN
    RETURN png
  ELSE RETURN none
  END
END Sniff;

(* The whole of fp, from where it is, in d[0 .. len-1] *)
PROCEDURE ReadAll(fp: LoutIO.File; VAR d: Bytes; VAR len: LONGINT);
  VAR n, i: LONGINT; b: Bytes;
BEGIN
  NEW(d, chunk); len := 0;
  LOOP
    IF len + chunk > LEN(d^) THEN
      NEW(b, 2 * LEN(d^));
      FOR i := 0 TO len - 1 DO b[i] := d[i] END;
      d := b
    END;
    n := LoutIO.Read(fp, d^, len, chunk);
    IF n <= 0 THEN EXIT END;
    INC(len, n)
  END
END ReadAll;

PROCEDURE U8(d: Bytes; i: LONGINT): LONGINT;
BEGIN RETURN ORD(d[i])
END U8;

PROCEDURE U16(d: Bytes; i: LONGINT): LONGINT;
BEGIN RETURN ORD(d[i]) * 256 + ORD(d[i + 1])
END U16;

PROCEDURE U32(d: Bytes; i: LONGINT): LONGINT;
BEGIN RETURN U16(d, i) * 65536 + U16(d, i + 2)
END U32;

(* Whether d[i ..] begins with s *)
PROCEDURE At(d: Bytes; len, i: LONGINT; s: ARRAY OF CHAR): BOOLEAN;
  VAR k: LONGINT;
BEGIN
  k := 0;
  WHILE (k < LEN(s)) & (s[k] # 0X) DO
    IF (i + k >= len) OR (d[i + k] # s[k]) THEN RETURN FALSE END;
    INC(k)
  END;
  RETURN TRUE
END At;

PROCEDURE Str(s: ARRAY OF CHAR): LS.String;
BEGIN RETURN LS.New(s)
END Str;

(* JPEG *)

(* EXIF's resolution, from the TIFF structure at d[t .. end-1]: x and y
   per inch, 0 if not there *)
PROCEDURE Exif(d: Bytes; t, end: LONGINT; VAR xdpi, ydpi: REAL);
  VAR little: BOOLEAN; ifd, n, i, e, tag, typ, off, unit: LONGINT;
    xr, yr: REAL;

  PROCEDURE G16(i: LONGINT): LONGINT;
  BEGIN
    IF little THEN RETURN ORD(d[i + 1]) * 256 + ORD(d[i])
    ELSE RETURN U16(d, i)
    END
  END G16;

  PROCEDURE G32(i: LONGINT): LONGINT;
  BEGIN
    IF little THEN RETURN G16(i + 2) * 65536 + G16(i)
    ELSE RETURN U32(d, i)
    END
  END G32;

  (* the RATIONAL at offset off, or 0 *)
  PROCEDURE Rational(off: LONGINT): REAL;
    VAR num, den: LONGINT;
  BEGIN
    IF (off < 0) OR (t + off + 8 > end) THEN RETURN 0 END;
    num := G32(t + off); den := G32(t + off + 4);
    IF den = 0 THEN RETURN 0 ELSE RETURN num / den END
  END Rational;

BEGIN
  xdpi := 0; ydpi := 0;
  IF t + 8 > end THEN RETURN END;
  IF (d[t] = "I") & (d[t + 1] = "I") THEN little := TRUE
  ELSIF (d[t] = "M") & (d[t + 1] = "M") THEN little := FALSE
  ELSE RETURN
  END;
  IF G16(t + 2) # 42 THEN RETURN END;
  ifd := G32(t + 4);
  IF (ifd < 8) OR (t + ifd + 2 > end) THEN RETURN END;
  n := G16(t + ifd);
  xr := 0; yr := 0; unit := 2;  (* inches, TIFF's default *)
  FOR i := 0 TO n - 1 DO
    e := t + ifd + 2 + 12 * i;
    IF e + 12 <= end THEN
      tag := G16(e); typ := G16(e + 2);
      off := G32(e + 8);
      IF (tag = 11AH) & (typ = 5) THEN xr := Rational(off)
      ELSIF (tag = 11BH) & (typ = 5) THEN yr := Rational(off)
      ELSIF (tag = 128H) & (typ = 3) THEN unit := G16(e + 8)
      END
    END
  END;
  IF unit = 3 THEN xr := xr * 2.54; yr := yr * 2.54
  ELSIF unit # 2 THEN xr := 0; yr := 0
  END;
  IF (xr > 0) & (yr > 0) THEN xdpi := xr; ydpi := yr END
END Exif;

PROCEDURE ReadJpeg(d: Bytes; len: LONGINT; img: Image;
                   VAR why: ARRAY OF CHAR): BOOLEAN;
  VAR p, m, seg, end, comps: LONGINT; adobe, sof, jfif: BOOLEAN;
    units: LONGINT; xd, yd: REAL;
BEGIN
  p := 2; adobe := FALSE; sof := FALSE; jfif := FALSE; comps := 0;
  WHILE ~sof DO
    IF (p >= len) OR (d[p] # 0FFX) THEN
      COPY("no JPEG frame header", why); RETURN FALSE
    END;
    WHILE (p < len) & (d[p] = 0FFX) DO INC(p) END;  (* fill bytes *)
    IF p >= len THEN COPY("no JPEG frame header", why); RETURN FALSE END;
    m := U8(d, p); INC(p);
    IF (m = 1) OR (m >= 0D0H) & (m <= 0D8H) THEN
      (* no length *)
    ELSIF (m = 0D9H) OR (m = 0DAH) THEN
      COPY("no JPEG frame header", why); RETURN FALSE
    ELSE
      IF p + 2 > len THEN COPY("JPEG file ends early", why); RETURN FALSE END;
      seg := p + 2; end := p + U16(d, p);
      IF (end < seg) OR (end > len) THEN
        COPY("JPEG file ends early", why); RETURN FALSE
      END;
      IF (m >= 0C0H) & (m <= 0CFH) & (m # 0C4H) & (m # 0C8H) & (m # 0CCH) THEN
        (* a frame: baseline, extended or progressive Huffman only *)
        IF (m # 0C0H) & (m # 0C1H) & (m # 0C2H) THEN
          COPY("JPEG of a kind PDF cannot hold", why); RETURN FALSE
        END;
        IF seg + 6 > end THEN COPY("bad JPEG frame header", why); RETURN FALSE END;
        img.bits := SHORT(U8(d, seg));
        img.height := U16(d, seg + 1); img.width := U16(d, seg + 3);
        comps := U8(d, seg + 5);
        IF m = 0C2H THEN img.version := 3 END;
        sof := TRUE
      ELSIF (m = 0E0H) & At(d, end, seg, "JFIF") & (seg + 12 <= end) THEN
        units := U8(d, seg + 7);
        xd := U16(d, seg + 8); yd := U16(d, seg + 10);
        IF units = 2 THEN xd := xd * 2.54; yd := yd * 2.54 END;
        IF ((units = 1) OR (units = 2)) & (xd > 0) & (yd > 0) THEN
          img.xdpi := xd; img.ydpi := yd; jfif := TRUE
        END
      ELSIF (m = 0E1H) & At(d, end, seg, "Exif") & ~jfif THEN
        Exif(d, seg + 6, end, img.xdpi, img.ydpi)
      ELSIF (m = 0EEH) & At(d, end, seg, "Adobe") THEN
        adobe := TRUE
      END;
      p := end
    END
  END;
  IF img.bits # 8 THEN
    COPY("JPEG not of 8 bits", why); RETURN FALSE
  ELSIF (img.width = 0) OR (img.height = 0) THEN
    COPY("JPEG of no size", why); RETURN FALSE
  END;
  IF comps = 1 THEN img.colorSpace := Str("/DeviceGray")
  ELSIF comps = 3 THEN img.colorSpace := Str("/DeviceRGB")
  ELSIF comps = 4 THEN
    img.colorSpace := Str("/DeviceCMYK");
    IF adobe THEN img.decode := Str("[1 0 1 0 1 0 1 0]") END
  ELSE COPY("JPEG of neither 1, 3 nor 4 colours", why); RETURN FALSE
  END;
  img.filter := "/DCTDecode";
  img.data := d; img.len := len;
  RETURN TRUE
END ReadJpeg;

(* PNG *)

(* PNG's Paeth predictor *)
PROCEDURE Paeth(a, b, c: LONGINT): LONGINT;
  VAR p, pa, pb, pc: LONGINT;
BEGIN
  p := a + b - c; pa := ABS(p - a); pb := ABS(p - b); pc := ABS(p - c);
  IF (pa <= pb) & (pa <= pc) THEN RETURN a
  ELSIF pb <= pc THEN RETURN b
  ELSE RETURN c
  END
END Paeth;

(* The row of n bytes at r[at ..], its filter byte at r[at - 1],
   unfiltered in place; the row before at r[prev ..], or none if prev
   is negative; bpp bytes to a pixel, or 1 *)
PROCEDURE Unfilter(r: Bytes; at, prev, n, bpp: LONGINT): BOOLEAN;
  VAR i, a, b, c, x, f: LONGINT;
BEGIN
  f := ORD(r[at - 1]);
  IF f > 4 THEN RETURN FALSE END;
  FOR i := 0 TO n - 1 DO
    IF i >= bpp THEN a := ORD(r[at + i - bpp]) ELSE a := 0 END;
    IF prev >= 0 THEN b := ORD(r[prev + i]) ELSE b := 0 END;
    IF (prev >= 0) & (i >= bpp) THEN c := ORD(r[prev + i - bpp]) ELSE c := 0 END;
    x := ORD(r[at + i]);
    CASE f OF
      0:
    | 1: x := x + a
    | 2: x := x + b
    | 3: x := x + (a + b) DIV 2
    | 4: x := x + Paeth(a, b, c)
    END;
    r[at + i] := CHR(x MOD 256)
  END;
  RETURN TRUE
END Unfilter;

(* The inflated image data r[0 .. rlen-1] as 8-bit samples: colour,
   colours to a pixel, and alpha, if alpha is not NIL; Adam7 passes if
   interlaced *)
PROCEDURE Decode(r: Bytes; rlen, w, h, depth, ct, channels, colours: LONGINT;
                 interlaced: BOOLEAN; colour, alpha: Bytes): BOOLEAN;
  VAR pass, xs, ys, dx, dy, pw, ph, rowBytes, bpp, pos, prev, row, x, ch,
    bit, v, max, px, at: LONGINT;
  CONST
    xStart = "04020100"; yStart = "00402010"; xStep = "88442211";
    yStep = "88844221";
BEGIN
  max := 1; FOR v := 1 TO depth DO max := max * 2 END; DEC(max);
  bpp := channels * depth DIV 8; IF bpp < 1 THEN bpp := 1 END;
  pos := 0;
  FOR pass := 0 TO 6 DO
    IF interlaced THEN
      xs := ORD(xStart[pass]) - ORD("0"); ys := ORD(yStart[pass]) - ORD("0");
      dx := ORD(xStep[pass]) - ORD("0"); dy := ORD(yStep[pass]) - ORD("0")
    ELSE xs := 0; ys := 0; dx := 1; dy := 1
    END;
    IF interlaced OR (pass = 0) THEN
      pw := (w - xs + dx - 1) DIV dx; ph := (h - ys + dy - 1) DIV dy;
      IF w <= xs THEN pw := 0 END;
      IF h <= ys THEN ph := 0 END;
      IF (pw > 0) & (ph > 0) THEN
        rowBytes := (pw * channels * depth + 7) DIV 8;
        prev := -1;
        FOR row := 0 TO ph - 1 DO
          IF pos + 1 + rowBytes > rlen THEN RETURN FALSE END;
          IF ~Unfilter(r, pos + 1, prev, rowBytes, bpp) THEN RETURN FALSE END;
          at := pos + 1;
          FOR x := 0 TO pw - 1 DO
            px := (ys + row * dy) * w + xs + x * dx;
            FOR ch := 0 TO channels - 1 DO
              IF depth = 16 THEN
                v := ORD(r[at + (x * channels + ch) * 2])  (* the high byte *)
              ELSIF depth = 8 THEN
                v := ORD(r[at + x * channels + ch])
              ELSE  (* grey or palette, one channel, packed from the left *)
                bit := x * depth;
                v := ORD(r[at + bit DIV 8]);
                v := v DIV ASH(1, 8 - depth - bit MOD 8) MOD (max + 1);
                IF ct = 0 THEN v := v * 255 DIV max END
              END;
              IF ch < colours THEN colour[px * colours + ch] := CHR(v)
              ELSE alpha[px] := CHR(v)
              END
            END
          END;
          prev := pos + 1; pos := pos + 1 + rowBytes
        END
      END
    END
  END;
  RETURN TRUE
END Decode;

PROCEDURE ReadPng(d: Bytes; len: LONGINT; deflate: BOOLEAN; img: Image;
                  VAR why: ARRAY OF CHAR): BOOLEAN;
  VAR p, n, depth, ct, interlace, channels, colours, i, plen, idatLen,
    rlen, clen, alen: LONGINT;
    idat, r, colour, alpha, cdata, adata: Bytes; ended, ihdr: BOOLEAN;
    b: LS.Buffer; hex: ARRAY 17 OF CHAR; mask: Image;
BEGIN
  hex := "0123456789abcdef";
  p := 8; ended := FALSE; ihdr := FALSE; plen := -1;
  NEW(idat, 4096); idatLen := 0;
  depth := 0; ct := 0; interlace := 0; channels := 0;
  WHILE ~ended DO
    IF p + 8 > len THEN COPY("PNG file ends early", why); RETURN FALSE END;
    n := U32(d, p);
    IF (n < 0) OR (p + 12 + n > len) THEN
      COPY("PNG file ends early", why); RETURN FALSE
    END;
    IF At(d, len, p + 4, "IHDR") THEN
      IF n < 13 THEN COPY("bad PNG header", why); RETURN FALSE END;
      img.width := U32(d, p + 8); img.height := U32(d, p + 12);
      depth := U8(d, p + 16); ct := U8(d, p + 17);
      interlace := U8(d, p + 20);
      IF (U8(d, p + 18) # 0) OR (U8(d, p + 19) # 0) OR (interlace > 1) THEN
        COPY("bad PNG header", why); RETURN FALSE
      END;
      CASE ct OF
        0: channels := 1;
          IF (depth # 1) & (depth # 2) & (depth # 4) & (depth # 8) & (depth # 16) THEN
            channels := 0
          END
      | 3: channels := 1;
          IF (depth # 1) & (depth # 2) & (depth # 4) & (depth # 8) THEN
            channels := 0
          END
      | 2, 4, 6:
          IF ct = 2 THEN channels := 3 ELSIF ct = 4 THEN channels := 2
          ELSE channels := 4
          END;
          IF (depth # 8) & (depth # 16) THEN channels := 0 END
      ELSE channels := 0
      END;
      IF channels = 0 THEN COPY("bad PNG header", why); RETURN FALSE END;
      ihdr := TRUE
    ELSIF ~ihdr THEN
      COPY("PNG header missing", why); RETURN FALSE
    ELSIF At(d, len, p + 4, "PLTE") THEN
      IF (n MOD 3 # 0) OR (n = 0) OR (n > 768) THEN
        COPY("bad PNG palette", why); RETURN FALSE
      END;
      plen := n DIV 3;
      LS.Clear(b);
      LS.Append(b, "[/Indexed /DeviceRGB "); LS.Int(b, plen - 1);
      LS.Append(b, " <");
      FOR i := 0 TO n - 1 DO
        LS.Char(b, hex[U8(d, p + 8 + i) DIV 16]);
        LS.Char(b, hex[U8(d, p + 8 + i) MOD 16])
      END;
      LS.Append(b, ">]");
      img.colorSpace := LS.Result(b)
    ELSIF At(d, len, p + 4, "pHYs") & (n >= 9) THEN
      IF U8(d, p + 16) = 1 THEN  (* per metre *)
        img.xdpi := U32(d, p + 8) * 0.0254; img.ydpi := U32(d, p + 12) * 0.0254
      END
    ELSIF At(d, len, p + 4, "IDAT") THEN
      IF idatLen + n > LEN(idat^) THEN
        NEW(r, 2 * (idatLen + n));
        FOR i := 0 TO idatLen - 1 DO r[i] := idat[i] END;
        idat := r
      END;
      FOR i := 0 TO n - 1 DO idat[idatLen + i] := d[p + 8 + i] END;
      INC(idatLen, n)
    ELSIF At(d, len, p + 4, "IEND") THEN
      ended := TRUE
    END;
    p := p + 12 + n
  END;
  IF (img.width <= 0) OR (img.height <= 0) THEN
    COPY("PNG of no size", why); RETURN FALSE
  ELSIF idatLen = 0 THEN COPY("PNG with no image data", why); RETURN FALSE
  ELSIF (ct = 3) & (plen < 0) THEN COPY("PNG palette missing", why); RETURN FALSE
  END;
  IF ct = 0 THEN img.colorSpace := Str("/DeviceGray")
  ELSIF ct = 2 THEN img.colorSpace := Str("/DeviceRGB")
  ELSIF ct = 4 THEN img.colorSpace := Str("/DeviceGray")
  ELSIF ct = 6 THEN img.colorSpace := Str("/DeviceRGB")
  END;
  img.filter := "/FlateDecode";

  IF (depth <= 8) & (interlace = 0) & ((ct = 0) OR (ct = 2) OR (ct = 3)) THEN
    (* as it is: PDF's PNG predictor undoes the row filters *)
    img.bits := SHORT(depth);
    LS.Clear(b);
    LS.Append(b, "<< /Predictor 15 /Colors "); LS.Int(b, channels);
    LS.Append(b, " /BitsPerComponent "); LS.Int(b, depth);
    LS.Append(b, " /Columns "); LS.Int(b, img.width); LS.Append(b, " >>");
    img.parms := LS.Result(b);
    img.data := idat; img.len := idatLen;
    RETURN TRUE
  END;

  (* inflated, decoded and deflated again *)
  IF (img.width > 100000) OR (img.height > 100000) THEN
    COPY("PNG too large", why); RETURN FALSE
  END;
  IF ~Z.Inflate(idat^, idatLen, r, rlen) THEN
    COPY("bad PNG image data", why); RETURN FALSE
  END;
  idat := NIL;
  IF (ct = 4) OR (ct = 6) THEN colours := channels - 1 ELSE colours := channels END;
  clen := img.width * img.height * colours;
  NEW(colour, clen);
  IF colours < channels THEN alen := img.width * img.height; NEW(alpha, alen)
  ELSE alpha := NIL
  END;
  IF ~Decode(r, rlen, img.width, img.height, depth, ct, channels, colours,
      interlace = 1, colour, alpha) THEN
    COPY("bad PNG image data", why); RETURN FALSE
  END;
  r := NIL;
  img.bits := 8;
  img.parms := Str("");
  (* without compression (-z) the samples go in as they are, so that
     the file's bytes don't depend on which zlib deflated them *)
  IF deflate THEN Z.Deflate(colour^, clen, cdata, img.len); img.data := cdata
  ELSE img.filter := ""; img.data := colour; img.len := clen
  END;
  IF alpha # NIL THEN
    NEW(mask);
    mask.kind := png; mask.width := img.width; mask.height := img.height;
    mask.bits := 8; mask.colorSpace := Str("/DeviceGray");
    mask.parms := Str(""); mask.decode := Str("");
    IF deflate THEN
      mask.filter := "/FlateDecode";
      Z.Deflate(alpha^, alen, adata, mask.len); mask.data := adata
    ELSE mask.filter := ""; mask.data := alpha; mask.len := alen
    END;
    mask.version := 4;
    img.smask := mask; img.version := 4
  END;
  RETURN TRUE
END ReadPng;

(* Read(fp, deflate, img, why): the image in fp, from its start, or
   FALSE with why saying what is wrong with it; image data polout
   must decode is deflated again only if deflate is TRUE *)
PROCEDURE Read*(fp: LoutIO.File; deflate: BOOLEAN; VAR img: Image;
    VAR why: ARRAY OF CHAR): BOOLEAN;
  VAR d: Bytes; len: LONGINT; ok: BOOLEAN;
BEGIN
  ReadAll(fp, d, len);
  NEW(img);
  img.kind := Sniff(d^, len);
  img.width := 0; img.height := 0; img.xdpi := 0; img.ydpi := 0;
  img.bits := 0; img.colorSpace := Str(""); img.filter := "";
  img.parms := Str(""); img.decode := Str(""); img.data := NIL; img.len := 0;
  img.smask := NIL; img.version := 2;
  COPY("", why);
  IF img.kind = jpeg THEN ok := ReadJpeg(d, len, img, why)
  ELSIF img.kind = png THEN ok := ReadPng(d, len, deflate, img, why)
  ELSE COPY("neither JPEG nor PNG", why); ok := FALSE
  END;
  IF ~ok THEN img := NIL END;
  RETURN ok
END Read;

(* The size of img in points, at its density or 72 to the inch *)
PROCEDURE Size*(img: Image; VAR w, h: INTEGER);
BEGIN
  IF (img.xdpi > 0) & (img.ydpi > 0) THEN
    w := SHORT(ENTIER(img.width * 72 / img.xdpi + 0.5));
    h := SHORT(ENTIER(img.height * 72 / img.ydpi + 0.5))
  ELSE w := SHORT(img.width); h := SHORT(img.height)
  END
END Size;

END LoutPDFImage.
