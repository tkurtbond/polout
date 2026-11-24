MODULE polout;
(* polout: Basser Lout, the document formatter, in Oberon-2.

   It sets the messages' locale, then does as many runs as -r asks for,
   each reading the command line afresh (LoutCommand.Parse); only the
   last writes the output.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z01.c
   (main, and the start of run):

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

IMPORT LoutLibc, LoutDiag, N := LoutNodes, F := LoutFiles,
  S := LoutSymbols, T := LoutTokens, Lex := LoutLex, C := LoutCommand,
  H := LoutHooks, Predef := LoutPredef, P := LoutParser,
  E := LoutEnv, Col := LoutColour, Maps := LoutMaps, Fonts := LoutFonts,
  Lang := LoutLanguages, Hyph := LoutHyph;

(* One run: what the C's run does, as far as polout does it yet: the
   command line, the predefined symbols, and the input read, its
   definitions into the symbol table *)
PROCEDURE Run(runNum: INTEGER);
  VAR t, res: N.Node;
BEGIN
  LoutDiag.Init;
  S.Init;
  Lex.Init;
  F.Init;
  C.Parse(runNum);
  Col.Init(C.useTexture);
  Predef.Init;
  Lang.Init;
  Maps.Init;
  Fonts.Init;
  Hyph.Init;
  E.Init;
  S.PushScope(S.startSym, FALSE, FALSE);
  Lex.Push(F.FirstFile(F.sourceFile), 0, F.sourceFile, 1, FALSE);
  P.InitParser(C.crossDbName^);
  t := T.NewToken(N.begin, LoutDiag.none, 0, 0, N.beginPrec, S.startSym);
  res := H.parse(t, S.startSym, TRUE, TRUE);
  H.TransferEnd(res);
  LoutDiag.CheckErrorBlocks
END Run;

PROCEDURE Main;
  VAR runNum: INTEGER;
BEGIN
  (* the C's catalogue of translated messages (catopen) is not used:
     lout.lib's locale directory is empty *)
  IF ~LoutLibc.SetMessages() THEN
    LoutDiag.Error(1, 6, "unable to initialize locale", LoutDiag.warn,
      LoutDiag.none)
  END;
  runNum := 1;
  REPEAT
    IF runNum > 1 THEN
      LoutDiag.Begin(1, 34, "polout -r beginning run %d:", LoutDiag.warn,
        LoutDiag.none);
      LoutDiag.I(runNum); LoutDiag.End
    END;
    Run(runNum);
    INC(runNum)
  UNTIL runNum > C.runs
END Main;

BEGIN
  Main
END polout.
