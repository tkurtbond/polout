MODULE LoutEnv;
(* LoutEnv: environments. An environment is an ENV node holding a
   closure, the invocation whose parameters are in force, and the ENV
   of the closure's own surroundings (or, when it has one child, the
   environment attached to that closure as its last child).

   Translated to Oberon-2 for polout from Basser Lout 3.41's z09.c
   (SearchEnv, SetEnv, AttachEnv, GetEnv, DetachEnv; ClosureExpand
   and ParameterCheck come with the layout, in a later phase):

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

IMPORT N := LoutNodes, L := LoutList, T := LoutTokens;

CONST
  broken = 105;  (* halt: as LoutList's *)

TYPE
  Node = N.Node;

(* SearchEnv(env, sym): the closure in env whose actual is sym, or NIL *)
PROCEDURE SearchEnv*(env, sym: Node): Node;
  VAR y, link, res: Node; done: BOOLEAN;
BEGIN
  res := NIL; done := FALSE;
  REPEAT
    ASSERT((env # NIL) & (env.kind = N.env), broken);
    IF L.Down(env) = env THEN done := TRUE
    ELSE
      y := L.Child(L.Down(env));
      ASSERT(y.kind = N.closure, broken);
      IF T.Actual(y) = sym THEN res := y; done := TRUE
      ELSE
        ASSERT(L.LastDown(y) # y, broken);
        IF L.LastDown(env) # L.Down(env) THEN link := L.LastDown(env)
        ELSE link := L.LastDown(y)
        END;
        env := L.Child(link)
      END
    END
  UNTIL done;
  RETURN res
END SearchEnv;

(* SetEnv(x, y): a new environment of closure x and, unless NIL, the
   environment y *)
PROCEDURE SetEnv*(x, y: Node): Node;
  VAR res: Node;
BEGIN
  ASSERT((x # NIL) & (x.kind = N.closure), broken);
  ASSERT((y = NIL) OR (y.kind = N.env), broken);
  res := L.New(N.env); L.Link(res, x);
  IF y # NIL THEN L.Link(res, y) END;
  RETURN res
END SetEnv;

(* AttachEnv(env, x): env, attached to closure x as its last child *)
PROCEDURE AttachEnv*(env, x: Node);
BEGIN
  ASSERT((env # NIL) & (env.kind = N.env), broken);
  ASSERT((x.kind = N.closure) OR (x.kind = N.envObj), broken);
  L.Link(x, env)
END AttachEnv;

(* GetEnv(x): the environment attached to closure x *)
PROCEDURE GetEnv*(x: Node): Node;
  VAR env: Node;
BEGIN
  ASSERT(x.kind = N.closure, broken);
  ASSERT(L.LastDown(x) # x, broken);
  env := L.Child(L.LastDown(x));
  ASSERT(env.kind = N.env, broken);
  RETURN env
END GetEnv;

(* DetachEnv(x): the environment attached to closure x, taken off *)
PROCEDURE DetachEnv*(x: Node): Node;
  VAR env: Node;
BEGIN
  ASSERT(x.kind = N.closure, broken);
  ASSERT(L.LastDown(x) # x, broken);
  env := L.Child(L.LastDown(x));
  L.DeleteLink(L.LastDown(x));
  ASSERT(env.kind = N.env, broken);
  RETURN env
END DetachEnv;

END LoutEnv.
