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
  LoutLibc, Calendar, Clocks, Instants, TimeZones;

CONST
  broken = 105;
  (* the last second whose local time is in Calendar's years, whatever
     the zone: 9999-12-31 00:00:00 UTC less one *)
  maxEpoch = 253402214399;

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

(* The time: SOURCE_DATE_EPOCH's, when it is set to a number of seconds
   since 1970 that is above 0, else the clock's (the GitHub fork's
   f483e84, PLAN.md decision 44). As the fork reads it, with strtoll:
   white space, a sign and digits, and anything after them ignored;
   with nothing to read, or 0 or below, the clock. A value past the year
   9999, which Calendar can't hold, is the clock's too. Either is shown
   in local time, as in the fork (the user's choice), so a run that is
   to be the same everywhere sets TZ=UTC0 too. *)
PROCEDURE Now(VAR t: Instants.Instant);
  VAR len, i: LONGINT; v: HUGEINT; neg: BOOLEAN; s: LS.String;
BEGIN
  len := LoutLibc.EnvLength("SOURCE_DATE_EPOCH");
  v := 0;
  IF len > 0 THEN
    NEW(s, len + 1); LoutLibc.GetEnv("SOURCE_DATE_EPOCH", s^);
    i := 0;
    WHILE (s[i] = " ") OR (s[i] >= 9X) & (s[i] <= 0DX) DO INC(i) END;
    neg := s[i] = "-";
    IF (s[i] = "-") OR (s[i] = "+") THEN INC(i) END;
    WHILE (s[i] >= "0") & (s[i] <= "9") & (v <= maxEpoch) DO
      v := v * 10 + ORD(s[i]) - ORD("0"); INC(i)
    END;
    IF neg THEN v := -v END
  END;
  IF (v > 0) & (v <= maxEpoch) THEN Instants.FromUnix(t, v, 0)
  ELSE Clocks.Now(t)
  END
END Now;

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
  Now(t);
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
   when asked, as the C's PDFFile_Cleanup calls time(). SOURCE_DATE_EPOCH
   holds it too, which the fork's z48.c does not do *)
PROCEDURE PDFDate*(VAR b: LS.Buffer);
  VAR t: Instants.Instant; z: TimeZones.Zone; now: Calendar.OffsetDateTime;
BEGIN
  Now(t);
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
