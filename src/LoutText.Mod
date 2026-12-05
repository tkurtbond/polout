MODULE LoutText;
(* LoutText: a word's text as the input wrote it, for what is written
   out of a run and read back by a later one: database files and the
   tags and sequences of cross references (PLAN.md, Phase 14.4).

   Under -8 a word given a font is turned into the codes of the font's
   mapping (LoutFonts.Turn), and the next run, reading the database
   file as UTF-8, must get the characters back, not the codes, which
   would not decode; and a tag must be the same key whichever font
   its word was set in. So a word whose mark is a mapping's is turned
   back to UTF-8 through the mapping. A raw word (a library file's, or
   a quoted word with \ddd codes, decision 34) has no characters, only
   codes: it is written as a quoted word with its high codes as \ddd,
   which read back are raw again. Without -8 nothing changes.

   New code for polout, under the GNU General Public License, version 3
   or later (COPYING). *)

IMPORT D := LoutDiag, LS := LoutStrings, N := LoutNodes, Ch := LoutChars,
  Maps := LoutMaps, L := LoutList, U := Utf8;

(* Whether s has a byte of 80X or over *)
PROCEDURE High(VAR s: ARRAY OF CHAR): BOOLEAN;
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE (i < LEN(s)) & (s[i] # 0X) DO
    IF s[i] >= 80X THEN RETURN TRUE END;
    INC(i)
  END;
  RETURN FALSE
END High;

(* Whether w's text, as Utf8 gives it, can stand for it: under -8, a
   raw word all ASCII, or a word of a mapping whose every code has a
   character *)
PROCEDURE Plain*(w: N.Word): BOOLEAN;
  VAR i: LONGINT;
BEGIN
  IF ~Ch.utf8 OR (w.textMap = N.utf8Text) THEN RETURN TRUE
  ELSIF w.textMap = N.rawText THEN RETURN ~High(w.text^)
  END;
  i := 0;
  WHILE w.text[i] # 0X DO
    IF (w.text[i] >= 80X) & (Maps.Unicode(w.textMap, w.text[i]) <= 0) THEN
      RETURN FALSE
    END;
    INC(i)
  END;
  RETURN TRUE
END Plain;

(* w's text, under -8 as UTF-8, into b, cleared first: codes of a
   mapping turned to their characters; a code with none, or a raw
   word's, kept as it is (Plain says whether there is one) *)
PROCEDURE Utf8*(w: N.Word; VAR b: LS.Buffer);
  VAR i, n, k: LONGINT; r: LONGINT; u: ARRAY 8 OF CHAR;
BEGIN
  LS.Clear(b);
  IF ~Ch.utf8 OR (w.textMap <= 0) OR ~High(w.text^) THEN
    LS.Append(b, w.text^); RETURN
  END;
  i := 0;
  WHILE w.text[i] # 0X DO
    r := Maps.Unicode(w.textMap, w.text[i]);
    n := 0;
    IF (r > 0) & U.Encode(SHORT(r), u, n) THEN
      FOR k := 0 TO n - 1 DO LS.Char(b, u[k]) END
    ELSE LS.Char(b, w.text[i])
    END;
    INC(i)
  END
END Utf8;

(* s as a quoted word in Lout source, as LS.QuotedWord writes it but
   that bytes of 80X and over, UTF-8, are kept *)
PROCEDURE QuotedUtf8(VAR b: LS.Buffer; VAR s: ARRAY OF CHAR);
  VAR i, c: LONGINT;
BEGIN
  LS.Char(b, 22X);
  i := 0;
  WHILE s[i] # 0X DO
    c := ORD(s[i]);
    IF c = 22H THEN LS.Append(b, '\"')
    ELSIF c = 5CH THEN LS.Append(b, "\\")
    ELSIF (c < 32) OR (c = 127) THEN
      LS.Char(b, "\"); LS.Char(b, CHR(ORD("0") + c DIV 64));
      LS.Char(b, CHR(ORD("0") + c DIV 8 MOD 8)); LS.Char(b, CHR(ORD("0") + c MOD 8))
    ELSE LS.Char(b, s[i])
    END;
    INC(i)
  END;
  LS.Char(b, 22X)
END QuotedUtf8;

(* w as Lout source, into b, cleared first: as a quoted word if quoted
   or if, raw with high codes, only \ddd can say it *)
PROCEDURE Source*(w: N.Word; quoted: BOOLEAN; VAR b: LS.Buffer);
  VAR t: LS.Buffer;
BEGIN
  IF ~Ch.utf8 THEN
    LS.Clear(b);
    IF quoted THEN LS.QuotedWord(b, w.text^) ELSE LS.Append(b, w.text^) END
  ELSIF ~Plain(w) THEN
    LS.Clear(b); LS.QuotedWord(b, w.text^)
  ELSE
    Utf8(w, t); LS.Clear(b);
    IF quoted THEN QuotedUtf8(b, t.s^) ELSE LS.Append(b, t.s^) END
  END
END Source;

(* w's text, as Utf8 gives it, as a message's %s: under -8 a message
   is in UTF-8, as the input is *)
PROCEDURE Say*(w: N.Word);
  VAR b: LS.Buffer;
BEGIN
  Utf8(w, b); D.S(b.s^)
END Say;

(* Code c of mapping m as a quoted word, as a message's %s: under -8
   its character, if it has one, else \ddd *)
PROCEDURE SayCode*(m: INTEGER; c: CHAR);
  VAR b: LS.Buffer; one: ARRAY 2 OF CHAR; u: ARRAY 8 OF CHAR;
    r, n: LONGINT;
BEGIN
  LS.Clear(b);
  one[0] := c; one[1] := 0X; r := 0;
  IF Ch.utf8 & (m > 0) & (c >= 80X) THEN r := Maps.Unicode(m, c) END;
  n := 0;
  IF (r > 0) & U.Encode(SHORT(r), u, n) THEN
    u[n] := 0X; QuotedUtf8(b, u)
  ELSE LS.QuotedWord(b, one)
  END;
  D.S(b.s^)
END SayCode;

(* Bookmark(x, b): manifested object x as one line of plain text, for
   a bookmark's title (decision 39), into b, cleared first: its words
   in order, with one space wherever there was white space or a gap
   of some width between them, and none at either end. A word is under -8 its characters,
   as Utf8 gives them, a raw word's high codes taken as Latin-1 (the
   library's words are Latin-1, decision 32); without -8 its bytes,
   in its font's encoding, as the PDF's document information takes
   them. Of an operator only its body, its last child, is text, and of
   a split (the threads of | and /) one child. The
   text stops before N.maxWord bytes, at a character's start *)
PROCEDURE Bookmark*(x: N.Node; VAR b: LS.Buffer);
  VAR t: LS.Buffer; space: BOOLEAN; n: LONGINT;

  PROCEDURE Add(VAR s: ARRAY OF CHAR);
    VAR i: LONGINT;
  BEGIN
    IF s[0] # 0X THEN
      IF space & (b.len > 0) THEN LS.Char(b, " ") END;
      space := FALSE;
      i := 0; WHILE s[i] # 0X DO LS.Char(b, s[i]); INC(i) END
    END
  END Add;

  PROCEDURE Walk(x: N.Node);
    VAR link: N.Node; w: N.Word; g: N.GapObj; i, k, n: LONGINT;
      u: ARRAY 8 OF CHAR;
  BEGIN
    IF N.IsWord(x.kind) THEN
      w := x(N.Word);
      IF Ch.utf8 & (w.textMap = N.rawText) & High(w.text^) THEN
        LS.Clear(t); i := 0;
        WHILE w.text[i] # 0X DO
          IF w.text[i] < 80X THEN LS.Char(t, w.text[i])
          ELSE
            n := 0;
            IF U.Encode(ORD(w.text[i]), u, n) THEN
              FOR k := 0 TO n - 1 DO LS.Char(t, u[k]) END
            END
          END;
          INC(i)
        END
      ELSE Utf8(w, t)
      END;
      Add(t.s^)
    ELSIF x.kind = N.gapObj THEN
      g := x(N.GapObj);
      IF (L.Down(x) # x) OR (g.hspace + g.vspace > 0) OR (g.gap.width > 0) THEN
        space := TRUE
      END
    ELSIF (x.kind = N.acat) OR (x.kind = N.hcat) OR (x.kind = N.vcat)
       OR (x.kind = N.colThr) OR (x.kind = N.rowThr) THEN
      link := L.Down(x);
      WHILE link # x DO Walk(L.Child(link)); link := L.NextDown(link) END
    ELSIF x.kind = N.split THEN
      (* its two children, threads or not, lead to the same object *)
      Walk(L.Child(L.Down(x)))
    ELSIF N.IsDefinite(x.kind) & (L.LastDown(x) # x) THEN
      Walk(L.Child(L.LastDown(x)))
    END
  END Walk;

BEGIN
  LS.Clear(b); space := FALSE;
  Walk(x);
  IF b.len >= N.maxWord THEN
    n := N.maxWord - 1;
    IF Ch.utf8 THEN
      WHILE (n > 0) & (b.s[n] >= 80X) & (b.s[n] < 0C0X) DO DEC(n) END
    END;
    LS.Truncate(b, n)
  END
END Bookmark;

END LoutText.
