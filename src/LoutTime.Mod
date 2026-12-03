MODULE LoutTime;
(* LoutTime: the time of the run, read once at its start: the object
   that @Moment&&now gives, and the string that the PostScript back end
   writes as the creation date and in its markers.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z35.c
   (InitTime, TimeString, StartMoment). @Moment's symbols are made with
   the other predefined ones, in LoutPredef.

   The C asks the C library: time, localtime and asctime. polout asks
   podatetime (AGENTS.md), and writes the same fields and asctime's
   form from what it gives. podatetime's clock cannot fail, so the C's
   warning 35.1, for a time() of -1, is never given.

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
  LS := LoutStrings, E := LoutEnv, Predef := LoutPredef,
  Calendar, Clocks, Instants, TimeZones;

CONST
  broken = 105;

VAR
  currentMoment: N.Node;
  timeString: LS.String;

(* n in decimal, with leading zeros to at least min digits: printf's
   %.<min>d for the n >= 0 here *)
PROCEDURE Digits(VAR b: LS.Buffer; n: LONGINT; min: INTEGER);
  VAR d: ARRAY 24 OF CHAR; i: INTEGER;
BEGIN
  ASSERT(n >= 0, broken);
  i := 0;
  REPEAT d[i] := CHR(ORD("0") + n MOD 10); n := n DIV 10; INC(i)
  UNTIL n = 0;
  WHILE i < min DO d[i] := "0"; INC(i) END;
  WHILE i > 0 DO DEC(i); LS.Char(b, d[i]) END
END Digits;

(* A parameter of the moment: sym, with the word that b holds *)
PROCEDURE AddPar(sym: N.Node; VAR b: LS.Buffer);
  VAR par: N.Node; o: N.Object; s: LS.String;
BEGIN
  par := L.New(N.par); o := par(N.Object); o.actual := sym;
  L.Link(currentMoment, par);
  s := LS.Result(b);
  L.Link(par, L.MakeWord(N.word, s^, LoutDiag.none));
  LS.Clear(b)
END AddPar;

(* InitTime: read the clock, and make the moment and the time string.
   The C's tm fields from podatetime's: tm_wday counts from Sunday = 0,
   DayOfWeek from Monday = 1; tm_yday from 0, DayOfYear from 1 *)
PROCEDURE Init*;
  CONST
    days = "SunMonTueWedThuFriSat";
    months = "JanFebMarAprMayJunJulAugSepOctNovDec";
  VAR
    t: Instants.Instant; z: TimeZones.Zone; info: TimeZones.Info;
    now: Calendar.OffsetDateTime; b: LS.Buffer; o: N.Object;
    wday, yday, i: LONGINT; env: N.Node;
BEGIN
  Clocks.Now(t);
  z := TimeZones.Local();
  TimeZones.ToLocal(z, t, now);
  z.Lookup(t, info);
  wday := Calendar.DayOfWeek(now) MOD 7;
  yday := Calendar.DayOfYear(now) - 1;

  (* asctime's "%.3s %.3s%3d %.2d:%.2d:%.2d %d", without its newline *)
  LS.Clear(b);
  FOR i := 0 TO 2 DO LS.Char(b, days[wday * 3 + i]) END;
  LS.Char(b, " ");
  FOR i := 0 TO 2 DO LS.Char(b, months[(now.month - 1) * 3 + i]) END;
  IF now.day < 10 THEN LS.Append(b, "  ") ELSE LS.Char(b, " ") END;
  Digits(b, now.day, 1); LS.Char(b, " ");
  Digits(b, now.hour, 2); LS.Char(b, ":");
  Digits(b, now.minute, 2); LS.Char(b, ":");
  Digits(b, now.second, 2); LS.Char(b, " ");
  Digits(b, now.year, 1);
  timeString := LS.Result(b);
  LS.Clear(b);

  currentMoment := L.New(N.closure);
  o := currentMoment(N.Object); o.actual := Predef.momentSym;
  LS.Append(b, K.now); AddPar(Predef.mTag, b);
  Digits(b, now.second, 2); AddPar(Predef.mSecond, b);
  Digits(b, now.minute, 2); AddPar(Predef.mMinute, b);
  Digits(b, now.hour, 2); AddPar(Predef.mHour, b);
  Digits(b, now.day, 1); AddPar(Predef.mDay, b);
  Digits(b, now.month, 1); AddPar(Predef.mMonth, b);
  Digits(b, (now.year - 1900) MOD 100, 2); AddPar(Predef.mYear, b);
  Digits(b, now.year DIV 100, 1); AddPar(Predef.mCentury, b);
  Digits(b, wday + 1, 1); AddPar(Predef.mWeekday, b);
  Digits(b, yday, 1); AddPar(Predef.mYearday, b);
  IF info.isDst THEN LS.Char(b, "1") ELSE LS.Char(b, "0") END;
  AddPar(Predef.mDst, b);

  (* a null environment *)
  env := L.New(N.env);
  E.AttachEnv(env, currentMoment)
END Init;

(* TimeString: the time, as asctime gives it without its newline *)
PROCEDURE TimeString*(): LS.String;
BEGIN
  ASSERT(timeString # NIL, broken);
  RETURN timeString
END TimeString;

(* z48.c's PDF creation date, "D:%.4d%.2d%.2d%.2d%.2d%.2d" of the
   local time when the file is finished: unlike TimeString, read again
   when asked, as the C's PDFFile_Cleanup calls time() *)
PROCEDURE PDFDate*(VAR b: LS.Buffer);
  VAR t: Instants.Instant; z: TimeZones.Zone; now: Calendar.OffsetDateTime;
BEGIN
  Clocks.Now(t);
  z := TimeZones.Local();
  TimeZones.ToLocal(z, t, now);
  LS.Append(b, "D:");
  Digits(b, now.year, 4); Digits(b, now.month, 2); Digits(b, now.day, 2);
  Digits(b, now.hour, 2); Digits(b, now.minute, 2); Digits(b, now.second, 2)
END PDFDate;

(* StartMoment: a copy of the moment, for @Moment&&now *)
PROCEDURE StartMoment*(): N.Node;
BEGIN
  ASSERT(currentMoment # NIL, broken);
  RETURN L.CopyObject(currentMoment, LoutDiag.none, TRUE)
END StartMoment;

END LoutTime.
