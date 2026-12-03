MODULE LoutOptimize;
(* LoutOptimize: optimal galleys. A galley whose @Optimize is Yes
   records, as it is promoted, its components (as words and gaps) and
   the size of each target area it fills; at its end the components are
   broken into those areas as a paragraph is broken into lines, and the
   number of components each area should take is written to the cross
   reference database as an @OptGall entry. On the next run the galley
   reads those numbers back and lets each target take only so many.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z46.c:
   FindOptimize, SetOptimize, GazumpOptimize and CalculateOptimize, set
   as LoutHooks' procedures, since the galley modules below call them.
   DebugOptimize, the C's debugging output, is left out.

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

IMPORT D := LoutDiag, LS := LoutStrings, K := LoutKeywords, N := LoutNodes,
  L := LoutList, S := LoutSymbols, M := LoutManifest, Tidy := LoutTidy,
  Db := LoutDb, OIO := LoutObjectIO, F := LoutFiles, Fill := LoutFill,
  Con := LoutConstraints, H := LoutHooks, C := LoutCommand;

CONST
  broken = 105;
  maxFiles = 65535;  (* MAX_FILES, a large number of components *)

TYPE
  Node = N.Node;

(* the tag of hd's entry in the cross reference database: its symbol's
   name and the line of its invocation, as "@Chapter.12" *)
PROCEDURE Tag(hd: Node; VAR b: LS.Buffer);
  VAR name: LS.String;
BEGIN
  name := S.SymName(hd(N.Object).actual);
  LS.Clear(b); LS.Append(b, name^); LS.Char(b, ".");
  LS.Int(b, hd(N.Item).pos.line)
END Tag;

(* sscanf(s, "%d", &num) with num first 0: white space, an optional
   sign and the digits that follow; 0 if there are none *)
PROCEDURE ScanInt(s: ARRAY OF CHAR): INTEGER;
  VAR i, v: INTEGER; neg: BOOLEAN;
BEGIN
  i := 0; v := 0;
  WHILE (s[i] = " ") OR (s[i] >= 9X) & (s[i] <= 0DX) DO INC(i) END;
  neg := s[i] = "-";
  IF (s[i] = "-") OR (s[i] = "+") THEN INC(i) END;
  WHILE (s[i] >= "0") & (s[i] <= "9") DO
    v := v * 10 + (ORD(s[i]) - ORD("0")); INC(i)
  END;
  IF neg THEN v := -v END;
  RETURN v
END ScanInt;

(* FindOptimize(x, env): whether closure x, a galley not yet sized, has
   an @Optimize parameter that is Yes, given or by default *)
PROCEDURE FindOptimize(x, env: Node): BOOLEAN;
  VAR y, link, res, sym, ntarget, nenclose, crs: Node;
    bt, ft: M.Threads; xo: N.Object; result: BOOLEAN;
BEGIN
  ASSERT(x.kind = N.closure, broken);
  xo := x(N.Object); sym := xo.actual;
  ASSERT(sym(N.Symbol).hasTarget, broken);

  (* the parameter given in x *)
  res := NIL;
  link := L.Down(x);
  WHILE link # x DO
    y := L.Child(link);
    IF (y.kind = N.par) & y(N.Object).actual(N.Symbol).isOptimize THEN
      ASSERT(L.Down(y) # y, broken);
      res := L.CopyObject(L.Child(L.Down(y)), xo.pos, FALSE);
      link := x
    ELSE link := L.NextDown(link)
    END
  END;

  (* else its default, the body of the parameter's definition *)
  IF res = NIL THEN
    link := L.Down(sym);
    WHILE link # sym DO
      y := L.Child(link);
      IF (y IS N.Symbol) & y(N.Symbol).isOptimize THEN
        res := L.CopyObject(y(N.Symbol).symBody, xo.pos, FALSE);
        link := sym
      ELSE link := L.NextDown(link)
      END
    END
  END;
  ASSERT(res # NIL, broken);

  (* manifested and tidied, Yes or No *)
  bt[N.colm] := NIL; ft[N.colm] := NIL; bt[N.rowm] := NIL; ft[N.rowm] := NIL;
  ntarget := NIL; nenclose := NIL; crs := NIL;
  res := M.Manifest(res, env, xo.saveStyle, bt, ft, ntarget, crs, TRUE,
    FALSE, nenclose, FALSE);
  res := Tidy.ReplaceWithTidy(res, Tidy.wordTidy);
  result := FALSE;
  IF ~N.IsWord(res.kind) THEN
    D.Begin(46, 1, "unable to evaluate %s parameter, assuming value is No",
      D.warn, xo.pos);
    D.S(K.optimize); D.End
  ELSIF res(N.Word).text^ = "Yes" THEN result := TRUE
  ELSIF res(N.Word).text^ = "No" THEN
  ELSE
    D.Begin(46, 2, "value of %s operator is neither Yes nor No, assuming No",
      D.warn, xo.pos);
    D.S(K.optimize); D.End
  END;
  RETURN result
END FindOptimize;

(* SetOptimize(hd, style): galley hd's optimizing begins. The counts of
   components per target that the last run found, if any, are read from
   its cross reference database: an @OptGall whose parameter is an ACAT
   of numbers, after "h" if hyphenation was used. *)
PROCEDURE SetOptimize(hd: Node; VAR style: N.Style);
  VAR h: N.Head; b: LS.Buffer; seq: LS.String; dfnum, dlnum: INTEGER;
    dfpos, cont: LONGINT; res, y, z, link: Node; ho: N.Object;
BEGIN
  h := hd(N.Head);
  h.optCounts := NIL;
  Tag(hd, b);
  IF Db.DbRetrieve(H.oldCrossDb, FALSE, S.optGallSym, b.s^, seq, dfnum,
      dfpos, dlnum, cont) THEN
    S.SwitchScope(NIL);
    res := OIO.ReadFromFile(dfnum, dfpos, dlnum);
    S.UnSwitchScope(NIL);
    (* lout wrote the entry; the C only asserts its form. One not of
       that form, from a damaged database, is taken as no counts,
       where the C would read through nil, or keep a word with no
       children, which is the same as none. *)
    IF (res # NIL) & (res.kind = N.closure)
        & (res(N.Object).actual = S.optGallSym) & (L.Down(res) # res) THEN
      y := L.Child(L.Down(res));
      IF (y.kind = N.par) & (L.Down(y) # y) THEN
        y := L.Child(L.Down(y));
        y := Tidy.ReplaceWithTidy(y, Tidy.acatTidy);
        h.optHyph := FALSE;
        IF y.kind = N.acat THEN
          link := y;
          WHILE L.NextDown(link) # y DO
            z := L.Child(L.NextDown(link));
            IF z.kind = N.gapObj THEN
              L.DisposeChild(L.NextDown(link))
            ELSIF N.IsWord(z.kind) & (z(N.Word).text^ = "h") THEN
              h.optHyph := TRUE;
              L.DisposeChild(L.NextDown(link))
            ELSIF N.IsWord(z.kind) THEN
              (* sscanf's %d; what is not a number counts 0, as in the
                 C, whose assertion that it is positive is not compiled *)
              z(N.Word).compCount := ScanInt(z(N.Word).text^);
              link := L.NextDown(link)
            ELSE
              (* not lout's: dropped, where the C's assertion is not
                 compiled and its back(z, COLM) would be taken *)
              L.DisposeChild(L.NextDown(link))
            END
          END;
          L.DeleteLink(L.Up(y));
          h.optCounts := y
        END
      END
    END;
    IF res # NIL THEN L.DisposeObject(res) END
  END;

  (* the number of components the first target may take *)
  IF (h.optCounts # NIL) & (L.Down(h.optCounts) # h.optCounts) THEN
    z := L.Child(L.Down(h.optCounts));
    h.optCompsPermitted := z(N.Sized).compCount - 1;
    L.DisposeChild(L.Up(z))
  ELSE h.optCompsPermitted := maxFiles
  END;

  (* where this run's components and constraints are kept *)
  h.optComponents := L.New(N.acat);
  h.optGazumped := FALSE;
  h.optConstraints := L.New(N.acat);
  ho := h.optComponents(N.Object);
  ho.saveStyle := style;
  IF h.gallDir = N.rowm THEN
    ho.saveStyle.hyphStyle := N.hyphOff;
    ho.saveStyle.marginkerning := FALSE
  END
END SetOptimize;

(* GazumpOptimize(hd, dest): optimizing galley hd, attached to @Galley
   dest, is to be gazumped by another galley. The size of the target
   area it filled is recorded, and its components end with &1rt {} &1c,
   which ends the line there when they are broken. *)
PROCEDURE GazumpOptimize(hd, dest: Node);
  VAR h: N.Head; tmp, prnt, junk, last: Node; g: N.GapObj; w: N.Word;
BEGIN
  ASSERT(hd.kind = N.head, broken);
  h := hd(N.Head);
  ASSERT(h.optComponents # NIL, broken);

  (* the size of the target area just completed. The C tests
     gall_dir(hd) == COLM && external_hor(dest) twice, where the second
     was surely meant to be another case, perhaps ROWM and external_ver;
     kept as the C has it until the user chooses (PLAN.md, Phase 8) *)
  tmp := L.New(N.wide);
  IF (h.gallDir = N.colm) & dest(N.Object).externalHor THEN
    N.SetConstraint(tmp(N.Object).constraint, N.maxFullLength,
      N.maxFullLength, N.maxFullLength)
  ELSE
    prnt := L.Parent(L.Up(dest));
    Con.Constrained(prnt, tmp(N.Object).constraint, h.gallDir, junk)
  END;
  L.Link(h.optConstraints, tmp);

  (* the components end here: &1rt {} &1c *)
  IF L.LastDown(h.optComponents) # h.optComponents THEN
    last := L.Child(L.LastDown(h.optComponents));
    ASSERT(last.kind = N.gapObj, broken);
    g := last(N.GapObj);

    (* the last gap becomes &1rt *)
    N.SetGap(g.gap, FALSE, FALSE, TRUE, N.availUnit, N.tabMode, 1 * N.fr);
    IF L.Down(g) # g THEN L.DisposeChild(L.Down(g)) END;
    L.Link(g, L.MakeWord(N.word, "1rt", g.pos));

    (* then an empty word *)
    w := L.MakeWord(N.word, "", g.pos);
    w.back[N.colm] := 0; w.fwd[N.colm] := 0;
    w.back[N.rowm] := 0; w.fwd[N.rowm] := 0;
    w.wordFont := 0; w.wordColour := 0; w.wordUnderlineColour := 0;
    w.wordTexture := 1; w.wordOutline := FALSE;
    w.wordLanguage := 0; w.wordHyph := FALSE;
    w.wordBaselinemark := FALSE; w.wordStrut := FALSE;
    w.wordLigatures := TRUE;
    L.Link(h.optComponents, w);

    (* and &1c *)
    g := L.NewGapObj();
    g.hspace := 1; g.vspace := 0; g.pos := w.pos;
    N.SetGap(g.gap, FALSE, FALSE, TRUE, N.fixedUnit, N.edgeMode, 1 * N.cm);
    L.Link(g, L.MakeWord(N.word, "1c", g.pos));
    L.Link(h.optComponents, g);
    h.optGazumped := TRUE
  END;

  (* the number of components the next target may take *)
  IF (h.optCounts # NIL) & (L.Down(h.optCounts) # h.optCounts) THEN
    tmp := L.Child(L.Down(h.optCounts));
    INC(h.optCompsPermitted, tmp(N.Sized).compCount - 1);
    L.DisposeChild(L.Up(tmp))
  ELSE h.optCompsPermitted := maxFiles
  END
END GazumpOptimize;

(* CalculateOptimize(hd): galley hd has ended. Its components are broken
   into its target areas as a paragraph into lines, and the number in
   each is written to the cross reference database for the next run. *)
PROCEDURE CalculateOptimize(hd: Node);
  VAR h: N.Head; last, y, z, link, ylink, og, ogPar, para: Node;
    g: N.GapObj; c: N.Constraint; count, compcount, fnum, writePos,
    writeLnum: INTEGER; hyphUsed: BOOLEAN; b: LS.Buffer;
BEGIN
  h := hd(N.Head);

  (* the gap Promote put after the last component goes *)
  ASSERT(L.LastDown(h.optComponents) # h.optComponents, broken);
  last := L.Child(L.LastDown(h.optComponents));
  ASSERT(last.kind = N.gapObj, broken);
  L.DisposeChild(L.Up(last));

  (* broken into the target areas, the last area's size given, with no
     message shown *)
  ASSERT((h.optConstraints # NIL)
    & (L.Down(h.optConstraints) # h.optConstraints), broken);
  y := L.Child(L.LastDown(h.optConstraints));
  c := y(N.Object).constraint;
  D.EnterErrorBlock(FALSE);
  h.optComponents := Fill.FillObject(h.optComponents, c, h.optConstraints,
    FALSE, FALSE, TRUE, hyphUsed);
  D.LeaveErrorBlock(FALSE);

  (* nothing to record if it fits in one *)
  IF (h.optComponents.kind # N.vcat)
      OR (L.Down(h.optComponents) = L.LastDown(h.optComponents)) THEN
    RETURN
  END;

  (* @OptGall, its parameter the counts *)
  og := L.New(N.closure);
  og(N.Object).actual := S.optGallSym;
  og(N.Item).pos := h.pos;
  ogPar := L.New(N.par);
  ogPar(N.Object).actual := S.ChildSym(S.optGallSym, N.rpar);
  L.Link(og, ogPar);
  para := L.New(N.acat);
  L.Link(ogPar, para);
  IF hyphUsed THEN L.Link(para, L.MakeWord(N.word, "h", h.pos)) END;

  (* the number of components in each line, that is each target, with a
     line break after every 20th number *)
  compcount := 0;
  link := L.Down(h.optComponents);
  WHILE link # h.optComponents DO
    y := L.Child(link);
    IF y.kind = N.acat THEN
      count := 0;
      ylink := L.Down(y);
      WHILE ylink # y DO
        z := L.Child(ylink);
        IF z.kind # N.gapObj THEN INC(count) END;
        ylink := L.NextDown(ylink)
      END;
      IF L.Down(para) # para THEN
        g := L.NewGapObj();
        N.SetGap(g.gap, FALSE, FALSE, TRUE, N.fixedUnit, N.edgeMode,
          1 * N.em);
        INC(compcount);
        IF compcount MOD 20 = 0 THEN g.hspace := 0; g.vspace := 1
        ELSE g.hspace := 1; g.vspace := 0
        END;
        L.Link(para, g)
      END;
      LS.Clear(b); LS.Int(b, count);
      L.Link(para, L.MakeWord(N.word, b.s^, y(N.Item).pos))
    END;
    link := L.NextDown(link)
  END;

  L.DisposeObject(h.optComponents); h.optComponents := NIL;
  L.DisposeObject(h.optConstraints); h.optConstraints := NIL;

  IF C.allowCrossDb THEN
    Tag(hd, b);
    fnum := F.DatabaseFileNum(h.pos);
    OIO.AppendToFile(og, fnum, writePos, writeLnum);
    Db.DbInsert(H.newCrossDb, FALSE, S.optGallSym, b.s^, h.pos, "0", fnum,
      writePos, writeLnum, FALSE)
  END
END CalculateOptimize;

BEGIN
  H.FindOptimize := FindOptimize; H.SetOptimize := SetOptimize;
  H.GazumpOptimize := GazumpOptimize; H.CalculateOptimize := CalculateOptimize
END LoutOptimize.
