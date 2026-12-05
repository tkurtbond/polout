MODULE LoutOutline;
(* LoutOutline: the bookmarks of a document, made by @Bookmark
   (decision 39), as the tree that PDF's outline and PostScript's /OUT
   pdfmarks need, and their titles as PDF text strings.

   A bookmark's level is the number its left parameter begins with
   (dsf gives -1 for a part and a heading's contents indent for the
   rest, so 0f for a chapter or a report's section, 3f for a book's
   section); a bookmark is the child of the nearest bookmark before it
   whose level is less than its own, or of the root if there is none.
   Bookmarks are closed: only the top level shows until one is opened.

   New code for polout, under the GNU General Public License, version 3
   or later (COPYING). *)

IMPORT LS := LoutStrings, Ch := LoutChars, Utf8;

TYPE
  Item* = POINTER TO ItemDesc;
  ItemDesc* = RECORD
    level: REAL;
    title*: LS.String;          (* plain text, UTF-8 under -8 *)
    parent*, first*, last*, next*, prev*: Item;
    children*: LONGINT;         (* how many children it has *)
    num*: LONGINT;              (* 1, 2, ... in the order made *)
    obj*, page*: LONGINT;       (* the PDF back end's *)
    x*, y*: INTEGER             (* where it goes to, the back end's *)
  END;

  Outline* = RECORD
    root*: Item;                (* children: the top level *)
    made: Item;                 (* the last made *)
    count*: LONGINT             (* how many items *)
  END;

(* The number s begins with, after spaces: an optional sign, digits
   and a fraction; 0 if there is none *)
PROCEDURE Level(VAR s: ARRAY OF CHAR): REAL;
  VAR i: LONGINT; v, f: REAL; neg: BOOLEAN;
BEGIN
  i := 0; WHILE s[i] = " " DO INC(i) END;
  neg := s[i] = "-";
  IF (s[i] = "-") OR (s[i] = "+") THEN INC(i) END;
  v := 0;
  WHILE (s[i] >= "0") & (s[i] <= "9") DO
    v := v * 10 + (ORD(s[i]) - ORD("0")); INC(i)
  END;
  IF s[i] = "." THEN
    INC(i); f := 0.1;
    WHILE (s[i] >= "0") & (s[i] <= "9") DO
      v := v + f * (ORD(s[i]) - ORD("0")); f := f / 10; INC(i)
    END
  END;
  IF neg THEN v := -v END;
  RETURN v
END Level;

PROCEDURE Init*(VAR o: Outline);
BEGIN
  NEW(o.root); o.root.parent := NIL; o.root.first := NIL;
  o.root.last := NIL; o.root.children := 0;
  o.made := o.root; o.count := 0
END Init;

(* A new bookmark, placed in the tree by its level *)
PROCEDURE Add*(VAR o: Outline; level, title: ARRAY OF CHAR): Item;
  VAR it, p: Item;
BEGIN
  NEW(it); it.level := Level(level); it.title := LS.New(title);
  it.first := NIL; it.last := NIL; it.next := NIL; it.children := 0;
  p := o.made;
  WHILE (p # o.root) & (p.level >= it.level) DO p := p.parent END;
  it.parent := p; it.prev := p.last;
  IF p.last = NIL THEN p.first := it ELSE p.last.next := it END;
  p.last := it; INC(p.children);
  INC(o.count); it.num := o.count;
  o.made := it;
  RETURN it
END Add;

(* The item after it in the order of the tree, its descendants first,
   or NIL after the last *)
PROCEDURE Next*(it: Item): Item;
BEGIN
  IF it.first # NIL THEN RETURN it.first END;
  WHILE (it # NIL) & (it.next = NIL) DO it := it.parent END;
  IF it = NIL THEN RETURN NIL ELSE RETURN it.next END
END Next;

(* s as a PDF text string, for PDF and for a pdfmark alike, appended to
   b: in parentheses, with (, ) and \ escaped, and bytes below 32 and
   from 127 as \ddd, so that the file stays seven-bit; but under -8, a
   string with a character from 256, as UTF-16BE in hex with its byte
   order mark. Under -8 characters below 256 are written as Latin-1
   (PDFDocEncoding there); without -8, s's bytes are the fonts', as
   the document information has them *)
PROCEDURE TextString*(VAR b: LS.Buffer; VAR s: ARRAY OF CHAR);
  CONST hex = "0123456789ABCDEF";
  VAR i, k: LONGINT; r: Utf8.Rune; wide: BOOLEAN; t: LS.Buffer;

  PROCEDURE H16(v: LONGINT);
  BEGIN
    LS.Char(b, hex[v DIV 4096 MOD 16]); LS.Char(b, hex[v DIV 256 MOD 16]);
    LS.Char(b, hex[v DIV 16 MOD 16]); LS.Char(b, hex[v MOD 16])
  END H16;

  PROCEDURE Literal(VAR s: ARRAY OF CHAR);
    VAR i, c: LONGINT;
  BEGIN
    LS.Char(b, "("); i := 0;
    WHILE s[i] # 0X DO
      c := ORD(s[i]);
      IF (c = ORD("(")) OR (c = ORD(")")) OR (c = 5CH) THEN
        LS.Char(b, 5CX); LS.Char(b, s[i])
      ELSIF (c < 32) OR (c >= 127) THEN
        LS.Char(b, 5CX); LS.Char(b, CHR(ORD("0") + c DIV 64));
        LS.Char(b, CHR(ORD("0") + c DIV 8 MOD 8));
        LS.Char(b, CHR(ORD("0") + c MOD 8))
      ELSE LS.Char(b, s[i])
      END;
      INC(i)
    END;
    LS.Char(b, ")")
  END Literal;

BEGIN
  IF ~Ch.utf8 THEN Literal(s); RETURN END;
  (* the characters as Latin-1, and whether any is 256 or more; a
     byte that is not UTF-8 is kept as it is *)
  LS.Clear(t); wide := FALSE; i := 0;
  WHILE s[i] # 0X DO
    IF s[i] < 80X THEN LS.Char(t, s[i]); INC(i)
    ELSE
      k := i;
      IF ~Utf8.Decode(s, i, r) THEN LS.Char(t, s[k]); i := k + 1
      ELSIF r >= 256 THEN wide := TRUE
      ELSE LS.Char(t, CHR(r))
      END
    END
  END;
  IF ~wide THEN Literal(t.s^)
  ELSE
    LS.Append(b, "<FEFF"); i := 0;
    WHILE s[i] # 0X DO
      IF s[i] < 80X THEN H16(ORD(s[i])); INC(i)
      ELSE
        k := i; IF ~Utf8.Decode(s, i, r) THEN r := 0FFFDH; i := k + 1 END;
        IF r >= 10000H THEN
          DEC(r, 10000H); H16(0D800H + r DIV 1024); H16(0DC00H + r MOD 1024)
        ELSE H16(r)
        END
      END
    END;
    LS.Char(b, ">")
  END
END TextString;

END LoutOutline.
