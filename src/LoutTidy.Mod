MODULE LoutTidy;
(* LoutTidy: making a list of words and gaps into one word, for the
   names of files, of fonts and the like, which are written in Lout as
   objects.

   It is in a module of its own, below the parser, since the lexical
   analyser needs it for the name in an @Include; the rest of z08
   comes with manifest.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z08.c
   (ReplaceWithTidy):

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

IMPORT LoutDiag, LS := LoutStrings, N := LoutNodes, L := LoutList;

CONST
  (* the spacings *)
  acatTidy* = 0;  (* a gap separates words: an ACAT of them *)
  wordTidy* = 1;  (* a gap is its spaces, in one word *)
  paraTidy* = 2;  (* a gap is its newlines, then its spaces *)
  broken = 105;   (* halt: as LoutList's *)

TYPE
  Node = N.Node;

VAR
  buff: LS.Buffer;  (* the word being made, reused *)

(* Message 8.1 or 8.2 at y, for a word of len characters *)
PROCEDURE TooLong(num: INTEGER; y: Node; len: LONGINT);
  VAR yi: N.Item;
BEGIN
  yi := y(N.Item);
  LoutDiag.Begin(8, num, "word is too long (%d characters)", LoutDiag.warn,
    yi.pos);
  LoutDiag.I(len); LoutDiag.End
END TooLong;

(* ReplaceWithTidy(x, spacing): x, if an ACAT of words and gaps, made
   into one word (or, under acatTidy, an ACAT of words), which takes
   x's place; otherwise x unchanged.

   The C keeps its word in a static buffer that is not cleared when a
   word is begun, so a word begun with one too long for it (8.1) is
   the last one this made; here it is empty (PLAN.md, upstream bugs). *)
PROCEDURE ReplaceWithTidy*(x: Node; spacing: INTEGER): Node;
  VAR link, y, tmp, res: Node; yi, xi: N.Item; yw: N.Word;
    pos: LoutDiag.Pos; typ: INTEGER; i, len: LONGINT;
BEGIN
  IF x.kind = N.acat THEN
    link := L.Down(x);
    WHILE link # x DO
      y := L.Child(link);
      IF y.kind = N.acat THEN
        tmp := L.Down(y); L.TransferLinks(tmp, y, link);
        L.DisposeChild(link); link := L.PrevDown(tmp)
      END;
      link := L.NextDown(link)
    END;
    xi := x(N.Item);
    res := NIL; LS.Clear(buff); typ := N.word; pos := xi.pos;
    link := L.Down(x);
    WHILE link # x DO
      y := L.Child(link);
      IF N.IsWord(y.kind) THEN
        yw := y(N.Word); len := LS.Length(yw.text^);
        IF buff.len + len >= N.maxWord THEN TooLong(1, y, buff.len + len)
        ELSE
          IF buff.len = 0 THEN pos := yw.pos END;
          LS.Append(buff, yw.text^);
          IF y.kind = N.qword THEN typ := N.qword END
        END
      ELSIF y.kind = N.gapObj THEN
        yi := y(N.Item);
        IF (L.Down(y) # y) OR (yi.hspace + yi.vspace > 0) THEN
          CASE spacing OF
          | wordTidy:
              IF buff.len + yi.hspace + yi.vspace >= N.maxWord THEN
                TooLong(2, y, buff.len + yi.hspace + yi.vspace)
              ELSE
                FOR i := 1 TO yi.hspace + yi.vspace DO LS.Char(buff, " ") END;
                typ := N.qword
              END
          | acatTidy:
              tmp := L.MakeWord(typ, buff.s^, pos);
              LS.Clear(buff); typ := N.word;
              IF res = NIL THEN
                res := L.New(N.acat); yi := res(N.Item); yi.pos := xi.pos
              END;
              L.Link(res, tmp); L.Link(res, y)
          | paraTidy:
              IF buff.len + yi.hspace + yi.vspace >= N.maxWord THEN
                TooLong(2, y, buff.len + yi.hspace + yi.vspace)
              ELSE
                FOR i := 1 TO yi.vspace DO LS.Char(buff, 0AX) END;
                FOR i := 1 TO yi.hspace DO LS.Char(buff, " ") END;
                typ := N.qword
              END
          ELSE HALT(broken)
          END
        END
      ELSE
        IF res # NIL THEN L.DisposeObject(res) END;
        RETURN x
      END;
      link := L.NextDown(link)
    END;
    tmp := L.MakeWord(typ, buff.s^, pos);
    IF res = NIL THEN res := tmp ELSE L.Link(res, tmp) END;
    L.ReplaceNode(res, x); L.DisposeObject(x);
    RETURN res
  ELSE
    RETURN x
  END
END ReplaceWithTidy;

END LoutTidy.
