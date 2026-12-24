MODULE polout;
(* polout: a port to Oberon-2 of Basser Lout, Jeffrey H. Kingston's
   document formatter.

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

IMPORT LoutLibc, LoutIO, LoutDiag, N := LoutNodes, F := LoutFiles,
  S := LoutSymbols, T := LoutTokens, Lex := LoutLex, C := LoutCommand,
  H := LoutHooks, Predef := LoutPredef, P := LoutParser,
  E := LoutEnv, Col := LoutColour, Maps := LoutMaps, Fonts := LoutFonts,
  Lang := LoutLanguages, Hyph := LoutHyph, Time := LoutTime, Db := LoutDb,
  OIO := LoutObjectIO, B := LoutBackEnd, PS := LoutPostScript,
  Plain := LoutPlain, PDF := LoutPDF,
  Gall := LoutGalleys, Cross := LoutCross, Opt := LoutOptimize,
  Filter := LoutFilter;

(* The back end: the real one on the last run, which writes the output,
   and a null one of the same kind before it. The C has no null back
   end for PDF and used PostScript's, so that @BackEnd was PostScript
   in the runs before the last and the cross references and floats of
   -r with -PDF came from the PostScript layout (PLAN.md, upstream bug
   58); here @BackEnd is the same in every run, as it is when the runs
   are made one by one *)
PROCEDURE SelectBackEnd(runNum: INTEGER);
  VAR b: B.BackEnd;
BEGIN
  IF runNum = C.runs THEN
    IF C.backEnd = C.postScript THEN b := PS.New()
    ELSIF C.backEnd = C.plain THEN b := Plain.New()
    ELSE b := PDF.New()
    END
  ELSE b := B.Null(C.backEnd)
  END;
  B.Select(b);
  b.PrintInitialize(C.out, C.encapsulated)
END SelectBackEnd;

(* One run: what the C's run does *)
PROCEDURE Run(runNum: INTEGER);
  VAR t, res: N.Node;
BEGIN
  LoutDiag.Init;
  S.Init;
  Lex.Init;
  F.Init;
  C.Parse(runNum);
  SelectBackEnd(runNum);
  Col.Init(C.useTexture);
  Predef.Init;
  Lang.Init;
  Maps.Init;
  Fonts.Init;
  Filter.Init;
  Time.Init;
  Hyph.Init;
  Db.Init;
  Cross.Init;
  E.Init;
  OIO.Init;
  Gall.PromoteInit;
  S.PushScope(S.startSym, FALSE, FALSE);
  Lex.Push(F.FirstFile(F.sourceFile), 0, F.sourceFile, 1, FALSE);
  P.InitParser(C.crossDbName^);
  t := T.NewToken(N.begin, LoutDiag.none, 0, 0, N.beginPrec, S.startSym);
  res := H.parse(t, S.startSym, TRUE, TRUE);
  H.TransferEnd(res);
  Gall.TransferClose;

  B.current.PrintAfterLastPage;
  B.current.LinkCheck;
  Cross.CrossClose;
  OIO.CloseFiles;
  H.FilterScavenge(TRUE);
  IF C.wordCount & (runNum = C.runs) THEN
    LoutDiag.Begin(1, 29, "total of all words printed: %d", LoutDiag.warn,
      LoutDiag.none);
    LoutDiag.I(B.totalWordCount); LoutDiag.End
  END;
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
  UNTIL runNum > C.runs;
  (* what is still open: the -e file, which lasts all the runs, and the
     indexes read from their files (-M), which last a run; the C leaves
     them to exit *)
  LoutIO.CloseAll
END Main;

BEGIN
  Main
END polout.
