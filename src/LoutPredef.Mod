MODULE LoutPredef;
(* LoutPredef: the predefined symbols, put into the symbol table at the
   start of each run: the primitives, the catenation operators, and the
   symbols of @FontDef and @Moment, with their named parameters. The
   order is the C's, since the symbol table's chains keep it.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z01.c
   (load, and the loads in run), z37.c (load, and the loads of
   FontInit) and z35.c (load, and the loads of InitTime). The fonts
   and the time come in later phases; their modules will take their
   symbols from here.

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

IMPORT LoutDiag, K := LoutKeywords, N := LoutNodes, L := LoutList,
  S := LoutSymbols;

VAR
  (* z37's FontDefSym and its parameters *)
  fontDefSym*, fdTag*, fdFamily*, fdFace*, fdName*, fdMetrics*,
  fdExtraMetrics*, fdMapping*, fdRecode*: N.Symbol;
  (* z35's MomentSym and its parameters *)
  momentSym*, mTag*, mSecond*, mMinute*, mHour*, mDay*, mMonth*, mYear*,
  mCentury*, mWeekday*, mYearday*, mDst*: N.Symbol;

(* z01's load: a primitive of kind pre (0 for none), enclosed by
   StartSym, with a left parameter pa and a right one pb as asked *)
PROCEDURE Load(str: ARRAY OF CHAR; pre: INTEGER; left, right,
               indef: BOOLEAN; prec: INTEGER): N.Symbol;
  VAR s, p: N.Symbol;
BEGIN
  s := S.InsertSym(str, N.local, LoutDiag.none, prec, indef, FALSE, pre,
    S.startSym, NIL);
  IF left THEN
    p := S.InsertSym("pa", N.lpar, LoutDiag.none, N.defaultPrec, FALSE,
      FALSE, 0, s, NIL)
  END;
  IF right THEN
    p := S.InsertSym("pb", N.rpar, LoutDiag.none, N.defaultPrec, FALSE,
      FALSE, 0, s, NIL)
  END;
  IF left & right & (pre # N.plus) & (pre # N.minus) THEN
    s.rightAssoc := TRUE
  END;
  RETURN s
END Load;

(* z37's and z35's load: a symbol whose body is an empty word; a named
   parameter is visible, and may be compulsory *)
PROCEDURE LoadPar(str: ARRAY OF CHAR; kind: INTEGER; encl: N.Symbol;
                  compulsory: BOOLEAN): N.Symbol;
  VAR s: N.Symbol;
BEGIN
  s := S.InsertSym(str, kind, LoutDiag.none, N.defaultPrec, FALSE, FALSE, 0,
    encl, L.MakeWord(N.word, "", LoutDiag.none));
  IF kind = N.npar THEN s.visible := TRUE END;
  IF compulsory THEN
    INC(encl.hasCompulsory);
    s.isCompulsory := TRUE
  END;
  RETURN s
END LoadPar;

(* The primitives (z01) *)
PROCEDURE Primitives;
  VAR s: N.Symbol;
BEGIN
  S.startSym := Load(K.start, 0, FALSE, FALSE, TRUE, N.noPrec);
  S.galleySym := Load(K.galley, 0, FALSE, FALSE, TRUE, N.noPrec);
  S.forceGalleySym := Load(K.forceGalley, 0, FALSE, FALSE, TRUE, N.noPrec);
  S.inputSym := Load(K.input, 0, FALSE, FALSE, TRUE, N.noPrec);
  S.printSym := Load(K.print, 0, FALSE, FALSE, TRUE, N.noPrec);
  S.filterInSym := Load(K.filterin, 0, FALSE, FALSE, FALSE, N.noPrec);
  S.filterOutSym := Load(K.filterout, 0, FALSE, FALSE, FALSE, N.noPrec);
  S.filterErrSym := Load(K.filtererr, 0, FALSE, FALSE, FALSE, N.noPrec);
  S.optGallSym := Load(K.optgall, 0, FALSE, TRUE, FALSE, N.defaultPrec);
  S.verbatimSym := Load(K.verbatim, N.verbatim, FALSE, TRUE, FALSE, N.defaultPrec);
  S.rawVerbatimSym := Load(K.rawverbatim, N.rawVerbatim, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.begin, N.begin, FALSE, FALSE, FALSE, N.beginPrec);
  s := Load(K.end, N.end, FALSE, FALSE, FALSE, N.endPrec);
  s := Load(K.env, N.env, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.enva, N.enva, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.envb, N.envb, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.envc, N.envc, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.envd, N.envd, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.cenv, N.cenv, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.clos, N.clos, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.lvis, N.lvis, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.luse, N.luse, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.leo, N.leo, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.lbr, N.lbr, FALSE, FALSE, FALSE, N.lbrPrec);
  s := Load(K.rbr, N.rbr, FALSE, FALSE, FALSE, N.rbrPrec);
  s := Load(K.include, N.include, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.sysinclude, N.sysInclude, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.prepend, N.prepend, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.sysprepend, N.sysPrepend, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.incgRepeated, N.incgRepeated, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.sincgRepeated, N.sincgRepeated, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.database, N.database, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.sysdatabase, N.sysDatabase, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.use, N.use, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.notRevealed, N.notRevealed, FALSE, FALSE, FALSE, N.noPrec);
  s := Load(K.case, N.case, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.yield, N.yield, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.backend, N.backend, FALSE, FALSE, FALSE, N.defaultPrec);
  s := Load(K.xchar, N.xchar, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.font, N.font, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.space, N.space, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.yunit, N.yunit, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.zunit, N.zunit, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.break, N.break, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.underline, N.underline, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.underlineColour, N.underlineColour, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.underlineColor, N.underlineColour, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.colour, N.colour, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.color, N.colour, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.texture, N.texture, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.outline, N.outline, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.language, N.language, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.currLang, N.currLang, FALSE, FALSE, FALSE, N.defaultPrec);
  s := Load(K.currFamily, N.currFamily, FALSE, FALSE, FALSE, N.defaultPrec);
  s := Load(K.currFace, N.currFace, FALSE, FALSE, FALSE, N.defaultPrec);
  s := Load(K.currYunit, N.currYunit, FALSE, FALSE, FALSE, N.defaultPrec);
  s := Load(K.currZunit, N.currZunit, FALSE, FALSE, FALSE, N.defaultPrec);
  s := Load(K.common, N.common, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.rump, N.rump, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.meld, N.meld, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.insert, N.insert, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.oneOf, N.oneOf, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.next, N.next, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.plus, N.plus, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.minus, N.minus, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.open, N.open, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.tagged, N.tagged, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.wide, N.wide, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.high, N.high, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.hshift, N.hshift, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.vshift, N.vshift, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.beginHeader, N.beginHeader, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.endHeader, N.endHeader, FALSE, FALSE, FALSE, N.defaultPrec);
  s := Load(K.setHeader, N.setHeader, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.clearHeader, N.clearHeader, FALSE, FALSE, FALSE, N.defaultPrec);
  s := Load(K.oneCol, N.oneCol, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.oneRow, N.oneRow, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.hmirror, N.hmirror, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.vmirror, N.vmirror, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.hscale, N.hscale, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.vscale, N.vscale, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.hcover, N.hcover, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.vcover, N.vcover, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.kernShrink, N.kernShrink, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.scale, N.scale, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.hcontract, N.hcontract, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.vcontract, N.vcontract, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.hlimited, N.hlimited, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.vlimited, N.vlimited, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.hexpand, N.hexpand, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.vexpand, N.vexpand, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.starthvspan, N.startHvspan, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.starthspan, N.startHspan, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.startvspan, N.startVspan, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.hspan, N.hspan, FALSE, FALSE, FALSE, N.defaultPrec);
  s := Load(K.vspan, N.vspan, FALSE, FALSE, FALSE, N.defaultPrec);
  s := Load(K.padjust, N.padjust, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.hadjust, N.hadjust, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.vadjust, N.vadjust, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.rotate, N.rotate, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.background, N.background, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.incgraphic, N.incgraphic, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.sincgraphic, N.sincgraphic, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.plaingraphic, N.plainGraphic, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.graphic, N.graphic, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.linkSource, N.linkSource, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.linkDest, N.linkDest, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.linkUrl, N.linkUrl, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.bookmark, N.bookmark, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.cross, N.cross, TRUE, TRUE, FALSE, N.crossopPrec);
  s := Load(K.forceCross, N.forceCross, TRUE, TRUE, FALSE, N.crossopPrec);
  s := Load(K.null, N.nullClos, FALSE, FALSE, TRUE, N.noPrec);
  s := Load(K.pageLabel, N.pageLabel, FALSE, TRUE, TRUE, N.defaultPrec);
  s := Load(K.setContext, N.setContext, TRUE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.getContext, N.getContext, FALSE, TRUE, FALSE, N.defaultPrec);
  s := Load(K.vcatNn, N.vcat, TRUE, TRUE, FALSE, N.vcatPrec); s.hasMark := FALSE; s.hasJoin := FALSE;
  s := Load(K.vcatMn, N.vcat, TRUE, TRUE, FALSE, N.vcatPrec); s.hasMark := TRUE; s.hasJoin := FALSE;
  s := Load(K.vcatNj, N.vcat, TRUE, TRUE, FALSE, N.vcatPrec); s.hasMark := FALSE; s.hasJoin := TRUE;
  s := Load(K.vcatMj, N.vcat, TRUE, TRUE, FALSE, N.vcatPrec); s.hasMark := TRUE; s.hasJoin := TRUE;
  s := Load(K.hcatNn, N.hcat, TRUE, TRUE, FALSE, N.hcatPrec); s.hasMark := FALSE; s.hasJoin := FALSE;
  s := Load(K.hcatMn, N.hcat, TRUE, TRUE, FALSE, N.hcatPrec); s.hasMark := TRUE; s.hasJoin := FALSE;
  s := Load(K.hcatNj, N.hcat, TRUE, TRUE, FALSE, N.hcatPrec); s.hasMark := FALSE; s.hasJoin := TRUE;
  s := Load(K.hcatMj, N.hcat, TRUE, TRUE, FALSE, N.hcatPrec); s.hasMark := TRUE; s.hasJoin := TRUE;
  s := Load(K.acatNj, N.acat, TRUE, TRUE, FALSE, N.acatPrec); s.hasMark := FALSE; s.hasJoin := TRUE;
  s := Load(K.acatMj, N.acat, TRUE, TRUE, FALSE, N.acatPrec); s.hasMark := TRUE; s.hasJoin := TRUE;
END Primitives;

(* FontInit's symbols (z37) *)
PROCEDURE FontDefSymbols;
BEGIN
  fontDefSym := LoadPar(K.fontdef, N.local, S.startSym, FALSE);
  fdTag := LoadPar(K.tag, N.npar, fontDefSym, TRUE);
  fdFamily := LoadPar(K.family, N.npar, fontDefSym, TRUE);
  fdFace := LoadPar(K.face, N.npar, fontDefSym, TRUE);
  fdName := LoadPar(K.name, N.npar, fontDefSym, TRUE);
  fdMetrics := LoadPar(K.metrics, N.npar, fontDefSym, TRUE);
  fdExtraMetrics := LoadPar(K.extraMetrics, N.npar, fontDefSym, FALSE);
  fdMapping := LoadPar(K.mapping, N.npar, fontDefSym, TRUE);
  fdRecode := LoadPar(K.recode, N.npar, fontDefSym, FALSE)
END FontDefSymbols;

(* InitTime's symbols (z35) *)
PROCEDURE MomentSymbols;
BEGIN
  momentSym := LoadPar(K.moment, N.local, S.startSym, FALSE);
  mTag := LoadPar(K.tag, N.npar, momentSym, FALSE);
  mSecond := LoadPar(K.second, N.npar, momentSym, FALSE);
  mMinute := LoadPar(K.minute, N.npar, momentSym, FALSE);
  mHour := LoadPar(K.hour, N.npar, momentSym, FALSE);
  mDay := LoadPar(K.day, N.npar, momentSym, FALSE);
  mMonth := LoadPar(K.month, N.npar, momentSym, FALSE);
  mYear := LoadPar(K.year, N.npar, momentSym, FALSE);
  mCentury := LoadPar(K.century, N.npar, momentSym, FALSE);
  mWeekday := LoadPar(K.weekday, N.npar, momentSym, FALSE);
  mYearday := LoadPar(K.yearday, N.npar, momentSym, FALSE);
  mDst := LoadPar(K.daylightsaving, N.npar, momentSym, FALSE)
END MomentSymbols;

(* All of them, in the C's order: the primitives, then @FontDef (FontInit),
   then @Moment (InitTime) *)
PROCEDURE Init*;
BEGIN
  Primitives;
  FontDefSymbols;
  MomentSymbols
END Init;

END LoutPredef.
