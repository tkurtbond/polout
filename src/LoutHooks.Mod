MODULE LoutHooks;
(* LoutHooks: the calls that go up the layers (PLAN.md, Design), as
   procedure variables set by the module that gives each at start-up.

   The lexical analyser parses the file name of an @Include, which
   needs the parser, a layer above it; the definitions reader (z05)
   parses too. The parser calls the galley flusher (z18's transfers),
   the cross references (z10), the databases (z33), the filters (z40),
   the languages (z41) and the back end, all above it.

   Until a later phase gives each, the defaults here stand in: those
   that a run that only reads its input can do without do nothing (the
   transfers, LanguageDefine and IncGRepeated) or find nothing (the
   databases); the others halt with code 106, a later phase's
   operation not yet ported.

   Part of polout, a translation to Oberon-2 of Basser Lout 3.41:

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

IMPORT LoutDiag, N := LoutNodes;

CONST
  notYet = 106;  (* halt: a later phase's operation not yet ported *)

TYPE
  Node = N.Node;

  (* z06's Parse(token, encl, defs_allowed, transfer_allowed) *)
  ParseProc* = PROCEDURE (VAR token: Node; encl: Node;
    defsAllowed, transferAllowed: BOOLEAN): Node;

VAR
  parse*: ParseProc;  (* set by LoutParser *)

  (* z18 *)
  TransferInit*, TransferComponent*, TransferEnd*: PROCEDURE (x: Node);
  TransferBegin*: PROCEDURE (x: Node): Node;

  (* z33: DbCreate(x), DbLoad(stem, fpath, create, symbs, in_memory) *)
  DbCreate*: PROCEDURE (x: Node): Node;
  DbLoad*: PROCEDURE (stem: Node; fpath: INTEGER; create: BOOLEAN;
    symbs: Node; inMemory: BOOLEAN): Node;

  (* z10: CrossExpand(x, env, style, crs, res_env) *)
  CrossExpand*: PROCEDURE (x, env: Node; VAR style: N.Style;
    VAR crs, resEnv: Node): Node;

  (* z10: the environments of a cross reference database *)
  EnvReadInsert*: PROCEDURE (file: INTEGER; offset: LONGINT; env: Node);
  EnvReadRetrieve*: PROCEDURE (file: INTEGER; offset: LONGINT;
    VAR env: Node): BOOLEAN;

  (* z40: FilterCreate(use_begin, act, xfpos) *)
  FilterCreate*: PROCEDURE (useBegin: BOOLEAN; act: Node;
    pos: LoutDiag.Pos): Node;

  (* z41: LanguageDefine(names, inside) *)
  LanguageDefine*: PROCEDURE (names, inside: Node);

  (* z49: PS_IncGRepeated(x) *)
  IncGRepeated*: PROCEDURE (x: Node);

  (* z01's OldCrossDb and NewCrossDb: the cross reference databases of
     the last run and of this one, set by the parser at the end of the
     definitions and used by z10 *)
  oldCrossDb*, newCrossDb*: Node;

PROCEDURE Nothing(x: Node);
END Nothing;

PROCEDURE Same(x: Node): Node;
BEGIN RETURN x
END Same;

PROCEDURE NoDb(x: Node): Node;
BEGIN RETURN NIL
END NoDb;

PROCEDURE NoDbLoad(stem: Node; fpath: INTEGER; create: BOOLEAN;
                   symbs: Node; inMemory: BOOLEAN): Node;
BEGIN RETURN NIL
END NoDbLoad;

PROCEDURE NoCrossExpand(x, env: Node; VAR style: N.Style;
                        VAR crs, resEnv: Node): Node;
BEGIN HALT(notYet)
END NoCrossExpand;

PROCEDURE NoEnvReadInsert(file: INTEGER; offset: LONGINT; env: Node);
BEGIN HALT(notYet)
END NoEnvReadInsert;

PROCEDURE NoEnvReadRetrieve(file: INTEGER; offset: LONGINT;
                            VAR env: Node): BOOLEAN;
BEGIN HALT(notYet)
END NoEnvReadRetrieve;

PROCEDURE NoFilterCreate(useBegin: BOOLEAN; act: Node;
                         pos: LoutDiag.Pos): Node;
BEGIN HALT(notYet)
END NoFilterCreate;

PROCEDURE NoLanguageDefine(names, inside: Node);
END NoLanguageDefine;

BEGIN
  TransferInit := Nothing; TransferComponent := Nothing;
  TransferEnd := Nothing;
  (* TransferBegin's result is a CLOSURE when it fails, and the parser
     then undoes its reduction *)
  TransferBegin := Same;
  DbCreate := NoDb; DbLoad := NoDbLoad;
  CrossExpand := NoCrossExpand;
  EnvReadInsert := NoEnvReadInsert; EnvReadRetrieve := NoEnvReadRetrieve;
  FilterCreate := NoFilterCreate;
  LanguageDefine := NoLanguageDefine;
  IncGRepeated := Nothing
END LoutHooks.
