MODULE LoutTokens;
(* LoutTokens: making tokens and copying lists of them.

   A token is a node made by the lexical analyser: a WORD or QWORD,
   or a node of the kind of the symbol it stands for, with the
   symbol in actual, its precedence, and the space before it (hspace
   columns, vspace lines). A list of tokens, such as a macro's body,
   is linked through the nodes' parent lists, as in the C.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z04.c
   (NewToken, CopyTokenList, EchoCatOp; EchoToken is the C's
   debugging only):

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

IMPORT LoutDiag, LS := LoutStrings, K := LoutKeywords, N := LoutNodes,
  L := LoutList;

CONST
  broken = 105;  (* halt: as LoutList's *)

TYPE
  Node = N.Node;

(* NewToken: a token that is not a word. Only the Object layout has
   actual; a token of another layout (TSPACE, TJUXTA) has none. *)
PROCEDURE NewToken*(kind: INTEGER; pos: LoutDiag.Pos; vspace, hspace,
                    prec: INTEGER; actual: Node): N.Item;
  VAR x: Node; t: N.Item; o: N.Object;
BEGIN
  x := L.New(kind); t := x(N.Item);
  t.pos := pos; t.vspace := vspace; t.hspace := hspace;
  t.precedence := prec;
  IF x IS N.Object THEN o := x(N.Object); o.actual := actual
  ELSE ASSERT(actual = NIL, broken)
  END;
  RETURN t
END NewToken;

(* The actual of token x, or NIL if its layout has none *)
PROCEDURE Actual*(x: Node): Node;
  VAR o: N.Object;
BEGIN
  IF x IS N.Object THEN o := x(N.Object); RETURN o.actual
  ELSE RETURN NIL
  END
END Actual;

(* CopyTokenList(x, pos): a copy of the token list x, every token at
   pos *)
PROCEDURE CopyTokenList*(x: Node; pos: LoutDiag.Pos): Node;
  VAR y, z, res: Node; yi, zi: N.Item; w: N.Word;
BEGIN
  res := NIL; y := x;
  IF x # NIL THEN
    REPEAT
      yi := y(N.Item);
      IF N.IsWord(y.kind) THEN
        w := y(N.Word);
        z := L.MakeWord(y.kind, w.text^, pos);
        z(N.Word).textMap := w.textMap;
        zi := z(N.Item); zi.vspace := yi.vspace; zi.hspace := yi.hspace
      ELSE
        z := NewToken(y.kind, pos, yi.vspace, yi.hspace, yi.precedence,
          Actual(y))
      END;
      res := L.Append(res, z, N.parent);
      y := y.succ[N.parent]
    UNTIL y = x
  END;
  RETURN res
END CopyTokenList;

(* EchoCatOp: the catenation operator of the kind, mark and join *)
PROCEDURE EchoCatOp*(kind: INTEGER; mark, join: BOOLEAN): LS.String;
  VAR s: LS.String;
BEGIN
  CASE kind OF
  | N.vcat:
      IF mark THEN
        IF join THEN s := LS.New(K.vcatMj) ELSE s := LS.New(K.vcatMn) END
      ELSIF join THEN s := LS.New(K.vcatNj) ELSE s := LS.New(K.vcatNn)
      END
  | N.hcat:
      IF mark THEN
        IF join THEN s := LS.New(K.hcatMj) ELSE s := LS.New(K.hcatMn) END
      ELSIF join THEN s := LS.New(K.hcatNj) ELSE s := LS.New(K.hcatNn)
      END
  | N.acat:
      IF mark THEN
        IF join THEN s := LS.New(K.acatMj) ELSE s := LS.New("??") END
      ELSIF join THEN s := LS.New(K.acatNj) ELSE s := LS.New("??")
      END
  ELSE HALT(broken)
  END;
  RETURN s
END EchoCatOp;

END LoutTokens.
