MODULE PrgTables;
(* PrgTables: poprg2lout's languages, their tokens and their keywords,
   and the bracketing pairs.

   Written by tools/mkprgtables from prg2lout.c's tables; don't edit
   it, run that again. Each token and each character set is named
   as in the C. A string is S's: \ and three octal digits is that
   character; NIL is the C's NULL.

   Fixed here: RSLIsInToken's command, sym{element in the C, left a brace
   open (PLAN.md, upstream bug 74).

   Fixed here: RSLParToken's string and command, swapped in the C, so that
   RSL's || never matched (PLAN.md, upstream bug 76).

   Translated to Oberon-2 for polout from Basser Lout 3.41's prg2lout.c:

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

IMPORT T := PrgTokens;

VAR
  (* the languages, in the order of the C's languages[] *)
  languages*: ARRAY 13 OF T.Language;
  (* the bracketing pairs *)
  pairFirst*, pairSecond*: ARRAY 4 OF T.String;
  (* the character sets *)
  AllPrintable*: T.String;
  AllPrintablePlusNL*: T.String;
  AllPrintablePlusTab*: T.String;
  AllPrintableTabNL*: T.String;
  AllPrintableTabNLFF*: T.String;
  Letters*: T.String;
  lowercaseLetters*: T.String;
  uppercaseLetters*: T.String;
  Letter_Digit*: T.String;
  Letter_Digit_Quotes*: T.String;
  HaskellOpCharacters*: T.String;
  NonpareilOperatorPunct*: T.String;
  Ruby_Methodname*: T.String;
  (* the tokens *)
  CStringToken*: T.Token;
  CCharacterToken*: T.Token;
  EiffelStringToken*: T.Token;
  EiffelCharacterToken*: T.Token;
  PythonDblStringToken*: T.Token;
  PythonSnglStringToken*: T.Token;
  PythonTriSnglStringToken*: T.Token;
  PythonTriDblStringToken*: T.Token;
  HaskellStringToken*: T.Token;
  HaskellCharacterToken*: T.Token;
  IdentifierToken*: T.Token;
  HaskellIdentifierToken*: T.Token;
  NumberToken*: T.Token;
  NonpareilOperatorToken*: T.Token;
  HaskellOperatorToken*: T.Token;
  CCommentToken*: T.Token;
  CPPCommentToken*: T.Token;
  EiffelCommentToken*: T.Token;
  BlueCommentToken*: T.Token;
  NonpareilCommentToken*: T.Token;
  PythonCommentToken*: T.Token;
  HaskellLineCommentToken*: T.Token;
  HaskellCommentToken*: T.Token;
  CCommentEscapeToken*: T.Token;
  CPPCommentEscapeToken*: T.Token;
  EiffelCommentEscapeToken*: T.Token;
  BlueCommentEscapeToken*: T.Token;
  PythonCommentEscapeToken*: T.Token;
  HaskellCommentEscapeToken*: T.Token;
  HaskellLineCommentEscapeToken*: T.Token;
  HashToken*: T.Token;
  ExclamationToken*: T.Token;
  PercentToken*: T.Token;
  HatToken*: T.Token;
  AmpersandToken*: T.Token;
  SlashToken*: T.Token;
  ArrowToken*: T.Token;
  BackSlashToken*: T.Token;
  LeftParenToken*: T.Token;
  RightParenToken*: T.Token;
  PlusToken*: T.Token;
  EqualToken*: T.Token;
  LeftBraceToken*: T.Token;
  RightBraceToken*: T.Token;
  BarToken*: T.Token;
  CircumToken*: T.Token;
  LeftBracketToken*: T.Token;
  LeftBracketBarToken*: T.Token;
  RightBracketToken*: T.Token;
  RightBracketBarToken*: T.Token;
  SemicolonToken*: T.Token;
  ColonToken*: T.Token;
  LessToken*: T.Token;
  GreaterToken*: T.Token;
  QuestionToken*: T.Token;
  CommaToken*: T.Token;
  DotToken*: T.Token;
  DotDotToken*: T.Token;
  DotDotDotToken*: T.Token;
  LessEqualToken*: T.Token;
  GreaterEqualToken*: T.Token;
  CNotEqualToken*: T.Token;
  EiffelNotEqualToken*: T.Token;
  BlueNotEqualToken*: T.Token;
  AssignToken*: T.Token;
  QuestionAssignToken*: T.Token;
  DollarToken*: T.Token;
  ImpliesToken*: T.Token;
  LeftArrowToken*: T.Token;
  HaskellLambdaToken*: T.Token;
  HaskellAtPatternToken*: T.Token;
  DoubleColonToken*: T.Token;
  FunctionCompositionToken*: T.Token;
  HaskellEquivalenceToken*: T.Token;
  HaskellConcatenationToken*: T.Token;
  EqvToken*: T.Token;
  HaskellOrToken*: T.Token;
  HaskellAndToken*: T.Token;
  PythonPowerToken*: T.Token;
  PythonBitLeftShiftToken*: T.Token;
  PythonBitRightShiftToken*: T.Token;
  PythonBacktickToken*: T.Token;
  PythonDecoratorToken*: T.Token;
  StarToken*: T.Token;
  MinusToken*: T.Token;
  EiffelDotToken*: T.Token;
  NonpareilDotDotToken*: T.Token;
  NonpareilExclamationToken*: T.Token;
  HaskellColonToken*: T.Token;
  RubyIdentifierToken*: T.Token;
  RubyGenDelimStringToken*: T.Token;
  RSLIdentifierToken*: T.Token;
  RSLProductToken*: T.Token;
  RSLPartialMapToken*: T.Token;
  RSLAndToken*: T.Token;
  RSLAlwaysToken*: T.Token;
  RSLIsInToken*: T.Token;
  RSLSubsetToken*: T.Token;
  RSLUnionToken*: T.Token;
  RSLListStartToken*: T.Token;
  RSLParToken*: T.Token;
  RSLIntChoiceToken*: T.Token;
  RSLTurnstileToken*: T.Token;
  RSLListToken*: T.Token;
  RSLPartialFnToken*: T.Token;
  RSLRelationToken*: T.Token;
  RSLOrToken*: T.Token;
  RSLNotIsInToken*: T.Token;
  RSLProperSuperToken*: T.Token;
  RSLInterToken*: T.Token;
  RSLListEndToken*: T.Token;
  RSLInterlockToken*: T.Token;
  RSLLambdaToken*: T.Token;
  RSLImplRelToken*: T.Token;
  RSLInfListToken*: T.Token;
  RSLMapToken*: T.Token;
  RSLSTToken*: T.Token;
  RSLNotEqualToken*: T.Token;
  RSLPowerToken*: T.Token;
  RSLProperSubsetToken*: T.Token;
  RSLSupersetToken*: T.Token;
  RSLOverrideToken*: T.Token;
  RSLMapletToken*: T.Token;
  RSLExtChoiceToken*: T.Token;
  RSLApplyToken*: T.Token;
  RSLImplExprToken*: T.Token;
  RSLPrimeToken*: T.Token;
  RSLExistsOneToken*: T.Token;
  PerlSingleQuoteStringToken*: T.Token;
  PerlDoubleQuoteStringToken*: T.Token;
  PerlBackQuoteStringToken*: T.Token;
  PerlQTypeStringToken*: T.Token;
  PerlSTypeStringToken*: T.Token;
  PerlRegExpLPar*: T.Token;
  PerlRegExpEq*: T.Token;
  PerlRegExpMatch*: T.Token;
  PerlRegExpNoMatch*: T.Token;
  PerlRegExpSplit*: T.Token;
  PerlRegExpIf*: T.Token;
  PerlRegExpAnd*: T.Token;
  PerlRegExpAnd2*: T.Token;
  PerlRegExpOr*: T.Token;
  PerlRegExpOr2*: T.Token;
  PerlRegExpXor*: T.Token;
  PerlRegExpNot*: T.Token;
  PerlRegExpNot2*: T.Token;
  PerlRegExpUnless*: T.Token;
  PerlRegExpFor*: T.Token;
  PerlRegExpForEach*: T.Token;
  PerlRegExpWhile*: T.Token;
  PerlRegExpStartLineToken*: T.Token;
  HereEOTuq*: T.Token;
  HereEOTdq*: T.Token;
  HereEOTfq*: T.Token;
  HereEOTbq*: T.Token;
  HereEOFuq*: T.Token;
  HereEOFdq*: T.Token;
  HereEOFfq*: T.Token;
  HereEOFbq*: T.Token;
  HereENDuq*: T.Token;
  HereENDdq*: T.Token;
  HereENDfq*: T.Token;
  HereENDbq*: T.Token;
  HereBLAuq*: T.Token;
  HereBLAdq*: T.Token;
  HereBLAfq*: T.Token;
  HereBLAbq*: T.Token;
  PerlIdentifierToken*: T.Token;
  PerlSpecialIdentifierToken*: T.Token;
  PerlLiteralNumberToken*: T.Token;
  PerlHexNumberToken*: T.Token;
  PerlBinaryNumberToken*: T.Token;
  PerlCommentToken*: T.Token;
  PerlCommentEscapeToken*: T.Token;
  PerlPodToken*: T.Token;
  PerlIncrementToken*: T.Token;
  PerlDecrementToken*: T.Token;
  PerlExponentiateToken*: T.Token;
  PerlMatchToken*: T.Token;
  PerlNotMatchToken*: T.Token;
  PerlEqualToken*: T.Token;
  PerlAssignToken*: T.Token;
  PerlBitLeftShiftToken*: T.Token;
  PerlBitRightShiftToken*: T.Token;
  PerlSpaceshipToken*: T.Token;
  PerlAndToken*: T.Token;
  PerlOrToken*: T.Token;
  PerlRange2Token*: T.Token;
  PerlRange3Token*: T.Token;
  PerlFileTestrToken*: T.Token;
  PerlFileTestwToken*: T.Token;
  PerlFileTestxToken*: T.Token;
  PerlFileTestoToken*: T.Token;
  PerlFileTestRToken*: T.Token;
  PerlFileTestWToken*: T.Token;
  PerlFileTestXToken*: T.Token;
  PerlFileTestOToken*: T.Token;
  PerlFileTesteToken*: T.Token;
  PerlFileTestzToken*: T.Token;
  PerlFileTestsToken*: T.Token;
  PerlFileTestfToken*: T.Token;
  PerlFileTestdToken*: T.Token;
  PerlFileTestlToken*: T.Token;
  PerlFileTestpToken*: T.Token;
  PerlFileTestSToken*: T.Token;
  PerlFileTestbToken*: T.Token;
  PerlFileTestcToken*: T.Token;
  PerlFileTesttToken*: T.Token;
  PerlFileTestuToken*: T.Token;
  PerlFileTestgToken*: T.Token;
  PerlFileTestkToken*: T.Token;
  PerlFileTestTToken*: T.Token;
  PerlFileTestBToken*: T.Token;
  PerlFileTestMToken*: T.Token;
  PerlFileTestAToken*: T.Token;
  PerlFileTestCToken*: T.Token;
  PodVerbatimLineToken*: T.Token;
  PodEmptyLineToken*: T.Token;
  PodIgnoreToken*: T.Token;
  PodHeading1Token*: T.Token;
  PodHeading2Token*: T.Token;
  PodHeading3Token*: T.Token;
  PodOverToken*: T.Token;
  PodItemToken*: T.Token;
  PodBackToken*: T.Token;
  PodItemBullet*: T.Token;
  PodItem0*: T.Token;
  PodItem1*: T.Token;
  PodItem2*: T.Token;
  PodItem3*: T.Token;
  PodItem4*: T.Token;
  PodItem5*: T.Token;
  PodItem6*: T.Token;
  PodItem7*: T.Token;
  PodItem8*: T.Token;
  PodItem9*: T.Token;
  PodForToken*: T.Token;
  PodBeginToken*: T.Token;
  PodBeginLoutToken*: T.Token;
  PodItalicToken*: T.Token;
  PodBoldToken*: T.Token;
  PodNoBreakToken*: T.Token;
  PodCodeToken*: T.Token;
  PodFileToken*: T.Token;
  PodLinkToken*: T.Token;
  PodIndexToken*: T.Token;
  PodZeroToken*: T.Token;
  PodNumCharToken*: T.Token;
  PodLessThanToken*: T.Token;
  PodGreaterThanToken*: T.Token;
  PodSlashToken*: T.Token;
  PodVerbarToken*: T.Token;
  PE00*: T.Token;
  PE03*: T.Token;
  PE04*: T.Token;
  PE05*: T.Token;
  PE06*: T.Token;
  PE07*: T.Token;
  PE08*: T.Token;
  PE09*: T.Token;
  PE10*: T.Token;
  PE11*: T.Token;
  PE12*: T.Token;
  PE13*: T.Token;
  PE14*: T.Token;
  PE15*: T.Token;
  PE16*: T.Token;
  PE17*: T.Token;
  PE18*: T.Token;
  PE19*: T.Token;
  PE20*: T.Token;
  PE21*: T.Token;
  PE22*: T.Token;
  PE23*: T.Token;
  PE24*: T.Token;
  PE25*: T.Token;
  PE26*: T.Token;
  PE27*: T.Token;
  PE28*: T.Token;
  PE29*: T.Token;
  PE30*: T.Token;
  PE31*: T.Token;
  PE32*: T.Token;
  PE33*: T.Token;
  PE34*: T.Token;
  PE35*: T.Token;
  PE36*: T.Token;
  PE37*: T.Token;
  PE38*: T.Token;
  PE39*: T.Token;
  PE40*: T.Token;
  PE41*: T.Token;
  PE42*: T.Token;
  PE43*: T.Token;
  PE44*: T.Token;
  PE45*: T.Token;
  PE46*: T.Token;
  PE47*: T.Token;
  PE48*: T.Token;
  PE49*: T.Token;
  PE50*: T.Token;
  PE51*: T.Token;
  PE52*: T.Token;
  PE53*: T.Token;
  PE54*: T.Token;
  PE55*: T.Token;
  PE56*: T.Token;
  PE57*: T.Token;
  PE58*: T.Token;
  PE59*: T.Token;
  PE60*: T.Token;
  PE61*: T.Token;
  PE62*: T.Token;
  PE63*: T.Token;
  PE64*: T.Token;
  PE65*: T.Token;
  PE66*: T.Token;
  PE67*: T.Token;
  PE68*: T.Token;
  PE69*: T.Token;
  PE70*: T.Token;
  PE71*: T.Token;
  PE72*: T.Token;
  PE73*: T.Token;
  PE74*: T.Token;
  PE75*: T.Token;
  PE76*: T.Token;
  PE77*: T.Token;
  PE78*: T.Token;
  PE79*: T.Token;
  PE80*: T.Token;
  PE81*: T.Token;
  PE82*: T.Token;
  PE83*: T.Token;
  PE84*: T.Token;
  PE85*: T.Token;
  PE86*: T.Token;
  PE87*: T.Token;
  PE88*: T.Token;
  PE89*: T.Token;
  PE90*: T.Token;
  PE91*: T.Token;
  PE92*: T.Token;
  PE93*: T.Token;
  PE94*: T.Token;
  PE95*: T.Token;
  PE96*: T.Token;
  PE97*: T.Token;
  PE98*: T.Token;
  PE99*: T.Token;

(* CStringToken *)
PROCEDURE MakeCStringToken;
  VAR t: T.Token;
BEGIN
  NEW(t); CStringToken := t;
  t.name := T.S("string");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("\042"));
  t.legal := AllPrintable;
  t.escape := T.S("\134");
  t.escapeLegal := AllPrintablePlusNL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("\042");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeCStringToken;

(* CCharacterToken *)
PROCEDURE MakeCCharacterToken;
  VAR t: T.Token;
BEGIN
  NEW(t); CCharacterToken := t;
  t.name := T.S("character");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("'"));
  t.legal := AllPrintable;
  t.escape := T.S("\134");
  t.escapeLegal := AllPrintable;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("'");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeCCharacterToken;

(* EiffelStringToken *)
PROCEDURE MakeEiffelStringToken;
  VAR t: T.Token;
BEGIN
  NEW(t); EiffelStringToken := t;
  t.name := T.S("string");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("\042"));
  t.legal := AllPrintable;
  t.escape := T.S("%");
  t.escapeLegal := AllPrintable;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("\042");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeEiffelStringToken;

(* EiffelCharacterToken *)
PROCEDURE MakeEiffelCharacterToken;
  VAR t: T.Token;
BEGIN
  NEW(t); EiffelCharacterToken := t;
  t.name := T.S("character");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("'"));
  t.legal := AllPrintable;
  t.escape := T.S("%");
  t.escapeLegal := AllPrintable;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("'");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeEiffelCharacterToken;

(* PythonDblStringToken *)
PROCEDURE MakePythonDblStringToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PythonDblStringToken := t;
  t.name := T.S("string");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("\042"));
  t.legal := AllPrintable;
  t.escape := T.S("\134");
  t.escapeLegal := AllPrintablePlusNL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("\042");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePythonDblStringToken;

(* PythonSnglStringToken *)
PROCEDURE MakePythonSnglStringToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PythonSnglStringToken := t;
  t.name := T.S("string");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("'"));
  t.legal := AllPrintable;
  t.escape := T.S("\134");
  t.escapeLegal := AllPrintablePlusNL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("'");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePythonSnglStringToken;

(* PythonTriSnglStringToken *)
PROCEDURE MakePythonTriSnglStringToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PythonTriSnglStringToken := t;
  t.name := T.S("string");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("'''"));
  t.legal := AllPrintableTabNL;
  t.escape := T.S("\134");
  t.escapeLegal := AllPrintableTabNL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("'''");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePythonTriSnglStringToken;

(* PythonTriDblStringToken *)
PROCEDURE MakePythonTriDblStringToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PythonTriDblStringToken := t;
  t.name := T.S("string");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("\042\042\042"));
  t.legal := AllPrintableTabNL;
  t.escape := T.S("\134");
  t.escapeLegal := AllPrintableTabNL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("\042\042\042");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePythonTriDblStringToken;

(* HaskellStringToken *)
PROCEDURE MakeHaskellStringToken;
  VAR t: T.Token;
BEGIN
  NEW(t); HaskellStringToken := t;
  t.name := T.S("string");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("\042"));
  t.legal := AllPrintable;
  t.escape := T.S("\134");
  t.escapeLegal := AllPrintable;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("\042");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeHaskellStringToken;

(* HaskellCharacterToken *)
PROCEDURE MakeHaskellCharacterToken;
  VAR t: T.Token;
BEGIN
  NEW(t); HaskellCharacterToken := t;
  t.name := T.S("character");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("'"));
  t.legal := AllPrintable;
  t.escape := T.S("\134");
  t.escapeLegal := AllPrintable;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("'");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeHaskellCharacterToken;

(* IdentifierToken *)
PROCEDURE MakeIdentifierToken;
  VAR t: T.Token;
BEGIN
  NEW(t); IdentifierToken := t;
  t.name := T.S("identifier");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PI");
  t.alternateCommand := T.S("@PK");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("A"));
  T.Add(t.starts, T.S("B"));
  T.Add(t.starts, T.S("C"));
  T.Add(t.starts, T.S("D"));
  T.Add(t.starts, T.S("E"));
  T.Add(t.starts, T.S("F"));
  T.Add(t.starts, T.S("G"));
  T.Add(t.starts, T.S("H"));
  T.Add(t.starts, T.S("I"));
  T.Add(t.starts, T.S("J"));
  T.Add(t.starts, T.S("K"));
  T.Add(t.starts, T.S("L"));
  T.Add(t.starts, T.S("M"));
  T.Add(t.starts, T.S("N"));
  T.Add(t.starts, T.S("O"));
  T.Add(t.starts, T.S("P"));
  T.Add(t.starts, T.S("Q"));
  T.Add(t.starts, T.S("R"));
  T.Add(t.starts, T.S("S"));
  T.Add(t.starts, T.S("T"));
  T.Add(t.starts, T.S("U"));
  T.Add(t.starts, T.S("V"));
  T.Add(t.starts, T.S("W"));
  T.Add(t.starts, T.S("X"));
  T.Add(t.starts, T.S("Y"));
  T.Add(t.starts, T.S("Z"));
  T.Add(t.starts, T.S("a"));
  T.Add(t.starts, T.S("b"));
  T.Add(t.starts, T.S("c"));
  T.Add(t.starts, T.S("d"));
  T.Add(t.starts, T.S("e"));
  T.Add(t.starts, T.S("f"));
  T.Add(t.starts, T.S("g"));
  T.Add(t.starts, T.S("h"));
  T.Add(t.starts, T.S("i"));
  T.Add(t.starts, T.S("j"));
  T.Add(t.starts, T.S("k"));
  T.Add(t.starts, T.S("l"));
  T.Add(t.starts, T.S("m"));
  T.Add(t.starts, T.S("n"));
  T.Add(t.starts, T.S("o"));
  T.Add(t.starts, T.S("p"));
  T.Add(t.starts, T.S("q"));
  T.Add(t.starts, T.S("r"));
  T.Add(t.starts, T.S("s"));
  T.Add(t.starts, T.S("t"));
  T.Add(t.starts, T.S("u"));
  T.Add(t.starts, T.S("v"));
  T.Add(t.starts, T.S("w"));
  T.Add(t.starts, T.S("x"));
  T.Add(t.starts, T.S("y"));
  T.Add(t.starts, T.S("z"));
  T.Add(t.starts, T.S("_"));
  t.legal := Letter_Digit;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeIdentifierToken;

(* HaskellIdentifierToken *)
PROCEDURE MakeHaskellIdentifierToken;
  VAR t: T.Token;
BEGIN
  NEW(t); HaskellIdentifierToken := t;
  t.name := T.S("identifier");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PI");
  t.alternateCommand := T.S("@PK");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("A"));
  T.Add(t.starts, T.S("B"));
  T.Add(t.starts, T.S("C"));
  T.Add(t.starts, T.S("D"));
  T.Add(t.starts, T.S("E"));
  T.Add(t.starts, T.S("F"));
  T.Add(t.starts, T.S("G"));
  T.Add(t.starts, T.S("H"));
  T.Add(t.starts, T.S("I"));
  T.Add(t.starts, T.S("J"));
  T.Add(t.starts, T.S("K"));
  T.Add(t.starts, T.S("L"));
  T.Add(t.starts, T.S("M"));
  T.Add(t.starts, T.S("N"));
  T.Add(t.starts, T.S("O"));
  T.Add(t.starts, T.S("P"));
  T.Add(t.starts, T.S("Q"));
  T.Add(t.starts, T.S("R"));
  T.Add(t.starts, T.S("S"));
  T.Add(t.starts, T.S("T"));
  T.Add(t.starts, T.S("U"));
  T.Add(t.starts, T.S("V"));
  T.Add(t.starts, T.S("W"));
  T.Add(t.starts, T.S("X"));
  T.Add(t.starts, T.S("Y"));
  T.Add(t.starts, T.S("Z"));
  T.Add(t.starts, T.S("a"));
  T.Add(t.starts, T.S("b"));
  T.Add(t.starts, T.S("c"));
  T.Add(t.starts, T.S("d"));
  T.Add(t.starts, T.S("e"));
  T.Add(t.starts, T.S("f"));
  T.Add(t.starts, T.S("g"));
  T.Add(t.starts, T.S("h"));
  T.Add(t.starts, T.S("i"));
  T.Add(t.starts, T.S("j"));
  T.Add(t.starts, T.S("k"));
  T.Add(t.starts, T.S("l"));
  T.Add(t.starts, T.S("m"));
  T.Add(t.starts, T.S("n"));
  T.Add(t.starts, T.S("o"));
  T.Add(t.starts, T.S("p"));
  T.Add(t.starts, T.S("q"));
  T.Add(t.starts, T.S("r"));
  T.Add(t.starts, T.S("s"));
  T.Add(t.starts, T.S("t"));
  T.Add(t.starts, T.S("u"));
  T.Add(t.starts, T.S("v"));
  T.Add(t.starts, T.S("w"));
  T.Add(t.starts, T.S("x"));
  T.Add(t.starts, T.S("y"));
  T.Add(t.starts, T.S("z"));
  T.Add(t.starts, T.S("_"));
  T.Add(t.starts, T.S("`"));
  t.legal := Letter_Digit_Quotes;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeHaskellIdentifierToken;

(* NumberToken *)
PROCEDURE MakeNumberToken;
  VAR t: T.Token;
BEGIN
  NEW(t); NumberToken := t;
  t.name := T.S("number");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PN");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("0"));
  T.Add(t.starts, T.S("1"));
  T.Add(t.starts, T.S("2"));
  T.Add(t.starts, T.S("3"));
  T.Add(t.starts, T.S("4"));
  T.Add(t.starts, T.S("5"));
  T.Add(t.starts, T.S("6"));
  T.Add(t.starts, T.S("7"));
  T.Add(t.starts, T.S("8"));
  T.Add(t.starts, T.S("9"));
  t.legal := T.S("0123456789.eE");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeNumberToken;

(* NonpareilOperatorToken *)
PROCEDURE MakeNonpareilOperatorToken;
  VAR t: T.Token;
BEGIN
  NEW(t); NonpareilOperatorToken := t;
  t.name := T.S("operator");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("@"));
  T.Add(t.starts, T.S("$"));
  T.Add(t.starts, T.S("%"));
  T.Add(t.starts, T.S("^"));
  T.Add(t.starts, T.S("&"));
  T.Add(t.starts, T.S("*"));
  T.Add(t.starts, T.S("="));
  T.Add(t.starts, T.S("+"));
  T.Add(t.starts, T.S("|"));
  T.Add(t.starts, T.S("<"));
  T.Add(t.starts, T.S(">"));
  T.Add(t.starts, T.S("/"));
  T.Add(t.starts, T.S("?"));
  T.Add(t.starts, T.S("`"));
  t.legal := NonpareilOperatorPunct;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeNonpareilOperatorToken;

(* HaskellOperatorToken *)
PROCEDURE MakeHaskellOperatorToken;
  VAR t: T.Token;
BEGIN
  NEW(t); HaskellOperatorToken := t;
  t.name := T.S("operator");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("!"));
  T.Add(t.starts, T.S("#"));
  T.Add(t.starts, T.S("$"));
  T.Add(t.starts, T.S("%"));
  T.Add(t.starts, T.S("&"));
  T.Add(t.starts, T.S("*"));
  T.Add(t.starts, T.S("+"));
  T.Add(t.starts, T.S("."));
  T.Add(t.starts, T.S("/"));
  T.Add(t.starts, T.S("<"));
  T.Add(t.starts, T.S("="));
  T.Add(t.starts, T.S(">"));
  T.Add(t.starts, T.S("?"));
  T.Add(t.starts, T.S("^"));
  T.Add(t.starts, T.S("|"));
  T.Add(t.starts, T.S(":"));
  T.Add(t.starts, T.S("-"));
  T.Add(t.starts, T.S("~"));
  t.legal := HaskellOpCharacters;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeHaskellOperatorToken;

(* CCommentToken *)
PROCEDURE MakeCCommentToken;
  VAR t: T.Token;
BEGIN
  NEW(t); CCommentToken := t;
  t.name := T.S("comment");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PC");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("/*"));
  t.legal := AllPrintableTabNLFF;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("*/");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeCCommentToken;

(* CPPCommentToken *)
PROCEDURE MakeCPPCommentToken;
  VAR t: T.Token;
BEGIN
  NEW(t); CPPCommentToken := t;
  t.name := T.S("comment");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PC");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("//"));
  t.legal := AllPrintablePlusTab;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeCPPCommentToken;

(* EiffelCommentToken *)
PROCEDURE MakeEiffelCommentToken;
  VAR t: T.Token;
BEGIN
  NEW(t); EiffelCommentToken := t;
  t.name := T.S("comment");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PC");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("--"));
  t.legal := AllPrintablePlusTab;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("`");
  t.endInnerEscape := T.S("'");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeEiffelCommentToken;

(* BlueCommentToken *)
PROCEDURE MakeBlueCommentToken;
  VAR t: T.Token;
BEGIN
  NEW(t); BlueCommentToken := t;
  t.name := T.S("comment");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PC");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("=="));
  T.Add(t.starts, T.S("--"));
  t.legal := AllPrintablePlusTab;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("`");
  t.endInnerEscape := T.S("'");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeBlueCommentToken;

(* NonpareilCommentToken *)
PROCEDURE MakeNonpareilCommentToken;
  VAR t: T.Token;
BEGIN
  NEW(t); NonpareilCommentToken := t;
  t.name := T.S("comment");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PC");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("#"));
  t.legal := AllPrintablePlusTab;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("`");
  t.endInnerEscape := T.S("'");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeNonpareilCommentToken;

(* PythonCommentToken *)
PROCEDURE MakePythonCommentToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PythonCommentToken := t;
  t.name := T.S("comment");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PC");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("#"));
  t.legal := AllPrintablePlusTab;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePythonCommentToken;

(* HaskellLineCommentToken *)
PROCEDURE MakeHaskellLineCommentToken;
  VAR t: T.Token;
BEGIN
  NEW(t); HaskellLineCommentToken := t;
  t.name := T.S("line comment");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PCL");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("--"));
  t.legal := AllPrintablePlusTab;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("`");
  t.endInnerEscape := T.S("'");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeHaskellLineCommentToken;

(* HaskellCommentToken *)
PROCEDURE MakeHaskellCommentToken;
  VAR t: T.Token;
BEGIN
  NEW(t); HaskellCommentToken := t;
  t.name := T.S("comment");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PC");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("{-"));
  t.legal := AllPrintableTabNLFF;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("-}");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeHaskellCommentToken;

(* CCommentEscapeToken *)
PROCEDURE MakeCCommentEscapeToken;
  VAR t: T.Token;
BEGIN
  NEW(t); CCommentEscapeToken := t;
  t.name := T.S("Lout escape");
  t.printStyle := T.nodelimsUnquoted;
  t.command := T.S("");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("/*@"));
  t.legal := AllPrintableTabNLFF;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("*/");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeCCommentEscapeToken;

(* CPPCommentEscapeToken *)
PROCEDURE MakeCPPCommentEscapeToken;
  VAR t: T.Token;
BEGIN
  NEW(t); CPPCommentEscapeToken := t;
  t.name := T.S("Lout escape");
  t.printStyle := T.nodelimsUnquoted;
  t.command := T.S("");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("//@"));
  t.legal := AllPrintablePlusTab;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeCPPCommentEscapeToken;

(* EiffelCommentEscapeToken *)
PROCEDURE MakeEiffelCommentEscapeToken;
  VAR t: T.Token;
BEGIN
  NEW(t); EiffelCommentEscapeToken := t;
  t.name := T.S("Lout escape");
  t.printStyle := T.nodelimsUnquoted;
  t.command := T.S("");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("--@"));
  t.legal := AllPrintablePlusTab;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeEiffelCommentEscapeToken;

(* BlueCommentEscapeToken *)
PROCEDURE MakeBlueCommentEscapeToken;
  VAR t: T.Token;
BEGIN
  NEW(t); BlueCommentEscapeToken := t;
  t.name := T.S("Lout escape");
  t.printStyle := T.nodelimsUnquoted;
  t.command := T.S("");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("==@"));
  T.Add(t.starts, T.S("--@"));
  t.legal := AllPrintablePlusTab;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeBlueCommentEscapeToken;

(* PythonCommentEscapeToken *)
PROCEDURE MakePythonCommentEscapeToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PythonCommentEscapeToken := t;
  t.name := T.S("Lout escape");
  t.printStyle := T.nodelimsUnquoted;
  t.command := T.S("");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("#@"));
  t.legal := AllPrintablePlusTab;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePythonCommentEscapeToken;

(* HaskellCommentEscapeToken *)
PROCEDURE MakeHaskellCommentEscapeToken;
  VAR t: T.Token;
BEGIN
  NEW(t); HaskellCommentEscapeToken := t;
  t.name := T.S("Lout escape");
  t.printStyle := T.nodelimsUnquoted;
  t.command := T.S("");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("{-@"));
  t.legal := AllPrintablePlusTab;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("-}");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeHaskellCommentEscapeToken;

(* HaskellLineCommentEscapeToken *)
PROCEDURE MakeHaskellLineCommentEscapeToken;
  VAR t: T.Token;
BEGIN
  NEW(t); HaskellLineCommentEscapeToken := t;
  t.name := T.S("Lout escape");
  t.printStyle := T.nodelimsUnquoted;
  t.command := T.S("");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("--@"));
  t.legal := AllPrintablePlusTab;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeHaskellLineCommentEscapeToken;

(* HashToken *)
PROCEDURE MakeHashToken;
  VAR t: T.Token;
BEGIN
  NEW(t); HashToken := t;
  t.name := T.S("#");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("#"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeHashToken;

(* ExclamationToken *)
PROCEDURE MakeExclamationToken;
  VAR t: T.Token;
BEGIN
  NEW(t); ExclamationToken := t;
  t.name := T.S("!");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("!"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeExclamationToken;

(* PercentToken *)
PROCEDURE MakePercentToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PercentToken := t;
  t.name := T.S("%");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("%"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePercentToken;

(* HatToken *)
PROCEDURE MakeHatToken;
  VAR t: T.Token;
BEGIN
  NEW(t); HatToken := t;
  t.name := T.S("^");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("^"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeHatToken;

(* AmpersandToken *)
PROCEDURE MakeAmpersandToken;
  VAR t: T.Token;
BEGIN
  NEW(t); AmpersandToken := t;
  t.name := T.S("&");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("&"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeAmpersandToken;

(* SlashToken *)
PROCEDURE MakeSlashToken;
  VAR t: T.Token;
BEGIN
  NEW(t); SlashToken := t;
  t.name := T.S("/");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("/"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeSlashToken;

(* ArrowToken *)
PROCEDURE MakeArrowToken;
  VAR t: T.Token;
BEGIN
  NEW(t); ArrowToken := t;
  t.name := T.S("->");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym {arrowright} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("->"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeArrowToken;

(* BackSlashToken *)
PROCEDURE MakeBackSlashToken;
  VAR t: T.Token;
BEGIN
  NEW(t); BackSlashToken := t;
  t.name := T.S("\134");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("\134"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeBackSlashToken;

(* LeftParenToken *)
PROCEDURE MakeLeftParenToken;
  VAR t: T.Token;
BEGIN
  NEW(t); LeftParenToken := t;
  t.name := T.S("(");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("("));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeLeftParenToken;

(* RightParenToken *)
PROCEDURE MakeRightParenToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RightParenToken := t;
  t.name := T.S(")");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S(")"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRightParenToken;

(* PlusToken *)
PROCEDURE MakePlusToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PlusToken := t;
  t.name := T.S("+");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym {plus} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("+"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePlusToken;

(* EqualToken *)
PROCEDURE MakeEqualToken;
  VAR t: T.Token;
BEGIN
  NEW(t); EqualToken := t;
  t.name := T.S("=");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym {equal} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("="));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeEqualToken;

(* LeftBraceToken *)
PROCEDURE MakeLeftBraceToken;
  VAR t: T.Token;
BEGIN
  NEW(t); LeftBraceToken := t;
  t.name := T.S("{");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("{"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeLeftBraceToken;

(* RightBraceToken *)
PROCEDURE MakeRightBraceToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RightBraceToken := t;
  t.name := T.S("}");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("}"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRightBraceToken;

(* BarToken *)
PROCEDURE MakeBarToken;
  VAR t: T.Token;
BEGIN
  NEW(t); BarToken := t;
  t.name := T.S("|");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("|"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeBarToken;

(* CircumToken *)
PROCEDURE MakeCircumToken;
  VAR t: T.Token;
BEGIN
  NEW(t); CircumToken := t;
  t.name := T.S("~");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("~"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeCircumToken;

(* LeftBracketToken *)
PROCEDURE MakeLeftBracketToken;
  VAR t: T.Token;
BEGIN
  NEW(t); LeftBracketToken := t;
  t.name := T.S("[");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("["));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeLeftBracketToken;

(* LeftBracketBarToken *)
PROCEDURE MakeLeftBracketBarToken;
  VAR t: T.Token;
BEGIN
  NEW(t); LeftBracketBarToken := t;
  t.name := T.S("[|");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("[|"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeLeftBracketBarToken;

(* RightBracketToken *)
PROCEDURE MakeRightBracketToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RightBracketToken := t;
  t.name := T.S("]");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("]"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRightBracketToken;

(* RightBracketBarToken *)
PROCEDURE MakeRightBracketBarToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RightBracketBarToken := t;
  t.name := T.S("|]");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("|]"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRightBracketBarToken;

(* SemicolonToken *)
PROCEDURE MakeSemicolonToken;
  VAR t: T.Token;
BEGIN
  NEW(t); SemicolonToken := t;
  t.name := T.S(";");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S(";"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeSemicolonToken;

(* ColonToken *)
PROCEDURE MakeColonToken;
  VAR t: T.Token;
BEGIN
  NEW(t); ColonToken := t;
  t.name := T.S(":");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S(":"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeColonToken;

(* LessToken *)
PROCEDURE MakeLessToken;
  VAR t: T.Token;
BEGIN
  NEW(t); LessToken := t;
  t.name := T.S("<");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym {less} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeLessToken;

(* GreaterToken *)
PROCEDURE MakeGreaterToken;
  VAR t: T.Token;
BEGIN
  NEW(t); GreaterToken := t;
  t.name := T.S(">");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym {greater} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S(">"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeGreaterToken;

(* QuestionToken *)
PROCEDURE MakeQuestionToken;
  VAR t: T.Token;
BEGIN
  NEW(t); QuestionToken := t;
  t.name := T.S("?");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("?"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeQuestionToken;

(* CommaToken *)
PROCEDURE MakeCommaToken;
  VAR t: T.Token;
BEGIN
  NEW(t); CommaToken := t;
  t.name := T.S(",");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S(","));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeCommaToken;

(* DotToken *)
PROCEDURE MakeDotToken;
  VAR t: T.Token;
BEGIN
  NEW(t); DotToken := t;
  t.name := T.S(".");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("."));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeDotToken;

(* DotDotToken *)
PROCEDURE MakeDotDotToken;
  VAR t: T.Token;
BEGIN
  NEW(t); DotDotToken := t;
  t.name := T.S("..");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S(".."));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeDotDotToken;

(* DotDotDotToken *)
PROCEDURE MakeDotDotDotToken;
  VAR t: T.Token;
BEGIN
  NEW(t); DotDotDotToken := t;
  t.name := T.S("...");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("..."));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeDotDotDotToken;

(* LessEqualToken *)
PROCEDURE MakeLessEqualToken;
  VAR t: T.Token;
BEGIN
  NEW(t); LessEqualToken := t;
  t.name := T.S("<=");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym {lessequal} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<="));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeLessEqualToken;

(* GreaterEqualToken *)
PROCEDURE MakeGreaterEqualToken;
  VAR t: T.Token;
BEGIN
  NEW(t); GreaterEqualToken := t;
  t.name := T.S(">=");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym {greaterequal} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S(">="));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeGreaterEqualToken;

(* CNotEqualToken *)
PROCEDURE MakeCNotEqualToken;
  VAR t: T.Token;
BEGIN
  NEW(t); CNotEqualToken := t;
  t.name := T.S("!=");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym {notequal} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("!="));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeCNotEqualToken;

(* EiffelNotEqualToken *)
PROCEDURE MakeEiffelNotEqualToken;
  VAR t: T.Token;
BEGIN
  NEW(t); EiffelNotEqualToken := t;
  t.name := T.S("/=");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym {notequal} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("/="));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeEiffelNotEqualToken;

(* BlueNotEqualToken *)
PROCEDURE MakeBlueNotEqualToken;
  VAR t: T.Token;
BEGIN
  NEW(t); BlueNotEqualToken := t;
  t.name := T.S("<>");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym {notequal} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeBlueNotEqualToken;

(* AssignToken *)
PROCEDURE MakeAssignToken;
  VAR t: T.Token;
BEGIN
  NEW(t); AssignToken := t;
  t.name := T.S(":=");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S(":="));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeAssignToken;

(* QuestionAssignToken *)
PROCEDURE MakeQuestionAssignToken;
  VAR t: T.Token;
BEGIN
  NEW(t); QuestionAssignToken := t;
  t.name := T.S("?=");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("?="));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeQuestionAssignToken;

(* DollarToken *)
PROCEDURE MakeDollarToken;
  VAR t: T.Token;
BEGIN
  NEW(t); DollarToken := t;
  t.name := T.S("$");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("$"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeDollarToken;

(* ImpliesToken *)
PROCEDURE MakeImpliesToken;
  VAR t: T.Token;
BEGIN
  NEW(t); ImpliesToken := t;
  t.name := T.S("=>");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym {arrowdblright} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("=>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeImpliesToken;

(* LeftArrowToken *)
PROCEDURE MakeLeftArrowToken;
  VAR t: T.Token;
BEGIN
  NEW(t); LeftArrowToken := t;
  t.name := T.S("<-");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym {arrowleft} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<-"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeLeftArrowToken;

(* HaskellLambdaToken *)
PROCEDURE MakeHaskellLambdaToken;
  VAR t: T.Token;
BEGIN
  NEW(t); HaskellLambdaToken := t;
  t.name := T.S("\134");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PLAMBDA");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("\134"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeHaskellLambdaToken;

(* HaskellAtPatternToken *)
PROCEDURE MakeHaskellAtPatternToken;
  VAR t: T.Token;
BEGIN
  NEW(t); HaskellAtPatternToken := t;
  t.name := T.S("@");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("@"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeHaskellAtPatternToken;

(* DoubleColonToken *)
PROCEDURE MakeDoubleColonToken;
  VAR t: T.Token;
BEGIN
  NEW(t); DoubleColonToken := t;
  t.name := T.S("::");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PDOUBLECOLON");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("::"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeDoubleColonToken;

(* FunctionCompositionToken *)
PROCEDURE MakeFunctionCompositionToken;
  VAR t: T.Token;
BEGIN
  NEW(t); FunctionCompositionToken := t;
  t.name := T.S(" . ");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PCIRC");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S(" . "));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeFunctionCompositionToken;

(* HaskellEquivalenceToken *)
PROCEDURE MakeHaskellEquivalenceToken;
  VAR t: T.Token;
BEGIN
  NEW(t); HaskellEquivalenceToken := t;
  t.name := T.S("==");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym {equivalence} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("=="));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeHaskellEquivalenceToken;

(* HaskellConcatenationToken *)
PROCEDURE MakeHaskellConcatenationToken;
  VAR t: T.Token;
BEGIN
  NEW(t); HaskellConcatenationToken := t;
  t.name := T.S("++");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PPLUSPLUS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("++"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeHaskellConcatenationToken;

(* EqvToken *)
PROCEDURE MakeEqvToken;
  VAR t: T.Token;
BEGIN
  NEW(t); EqvToken := t;
  t.name := T.S("<=>");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym {arrowdblboth} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<=>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeEqvToken;

(* HaskellOrToken *)
PROCEDURE MakeHaskellOrToken;
  VAR t: T.Token;
BEGIN
  NEW(t); HaskellOrToken := t;
  t.name := T.S("||");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("||"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeHaskellOrToken;

(* HaskellAndToken *)
PROCEDURE MakeHaskellAndToken;
  VAR t: T.Token;
BEGIN
  NEW(t); HaskellAndToken := t;
  t.name := T.S("&&");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("&&"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeHaskellAndToken;

(* PythonPowerToken *)
PROCEDURE MakePythonPowerToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PythonPowerToken := t;
  t.name := T.S("**");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("**"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePythonPowerToken;

(* PythonBitLeftShiftToken *)
PROCEDURE MakePythonBitLeftShiftToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PythonBitLeftShiftToken := t;
  t.name := T.S("<<");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePythonBitLeftShiftToken;

(* PythonBitRightShiftToken *)
PROCEDURE MakePythonBitRightShiftToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PythonBitRightShiftToken := t;
  t.name := T.S(">>");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S(">>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePythonBitRightShiftToken;

(* PythonBacktickToken *)
PROCEDURE MakePythonBacktickToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PythonBacktickToken := t;
  t.name := T.S("`");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("`"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePythonBacktickToken;

(* PythonDecoratorToken *)
PROCEDURE MakePythonDecoratorToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PythonDecoratorToken := t;
  t.name := T.S("@");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("@"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePythonDecoratorToken;

(* StarToken *)
PROCEDURE MakeStarToken;
  VAR t: T.Token;
BEGIN
  NEW(t); StarToken := t;
  t.name := T.S("*");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@PA}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("*"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeStarToken;

(* MinusToken *)
PROCEDURE MakeMinusToken;
  VAR t: T.Token;
BEGIN
  NEW(t); MinusToken := t;
  t.name := T.S("-");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@PM}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeMinusToken;

(* EiffelDotToken *)
PROCEDURE MakeEiffelDotToken;
  VAR t: T.Token;
BEGIN
  NEW(t); EiffelDotToken := t;
  t.name := T.S(".");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@PD}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("."));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeEiffelDotToken;

(* NonpareilDotDotToken *)
PROCEDURE MakeNonpareilDotDotToken;
  VAR t: T.Token;
BEGIN
  NEW(t); NonpareilDotDotToken := t;
  t.name := T.S("..");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@PDD}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S(".."));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeNonpareilDotDotToken;

(* NonpareilExclamationToken *)
PROCEDURE MakeNonpareilExclamationToken;
  VAR t: T.Token;
BEGIN
  NEW(t); NonpareilExclamationToken := t;
  t.name := T.S("!");
  t.printStyle := T.commandOnly;
  t.command := T.S("@PO{\042!\042 &0.1f}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("!"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeNonpareilExclamationToken;

(* HaskellColonToken *)
PROCEDURE MakeHaskellColonToken;
  VAR t: T.Token;
BEGIN
  NEW(t); HaskellColonToken := t;
  t.name := T.S(":");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@PCOLON}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S(":"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeHaskellColonToken;

(* RubyIdentifierToken *)
PROCEDURE MakeRubyIdentifierToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RubyIdentifierToken := t;
  t.name := T.S("identifier");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PI");
  t.alternateCommand := T.S("@PK");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("A"));
  T.Add(t.starts, T.S("B"));
  T.Add(t.starts, T.S("C"));
  T.Add(t.starts, T.S("D"));
  T.Add(t.starts, T.S("E"));
  T.Add(t.starts, T.S("F"));
  T.Add(t.starts, T.S("G"));
  T.Add(t.starts, T.S("H"));
  T.Add(t.starts, T.S("I"));
  T.Add(t.starts, T.S("J"));
  T.Add(t.starts, T.S("K"));
  T.Add(t.starts, T.S("L"));
  T.Add(t.starts, T.S("M"));
  T.Add(t.starts, T.S("N"));
  T.Add(t.starts, T.S("O"));
  T.Add(t.starts, T.S("P"));
  T.Add(t.starts, T.S("Q"));
  T.Add(t.starts, T.S("R"));
  T.Add(t.starts, T.S("S"));
  T.Add(t.starts, T.S("T"));
  T.Add(t.starts, T.S("U"));
  T.Add(t.starts, T.S("V"));
  T.Add(t.starts, T.S("W"));
  T.Add(t.starts, T.S("X"));
  T.Add(t.starts, T.S("Y"));
  T.Add(t.starts, T.S("Z"));
  T.Add(t.starts, T.S("a"));
  T.Add(t.starts, T.S("b"));
  T.Add(t.starts, T.S("c"));
  T.Add(t.starts, T.S("d"));
  T.Add(t.starts, T.S("e"));
  T.Add(t.starts, T.S("f"));
  T.Add(t.starts, T.S("g"));
  T.Add(t.starts, T.S("h"));
  T.Add(t.starts, T.S("i"));
  T.Add(t.starts, T.S("j"));
  T.Add(t.starts, T.S("k"));
  T.Add(t.starts, T.S("l"));
  T.Add(t.starts, T.S("m"));
  T.Add(t.starts, T.S("n"));
  T.Add(t.starts, T.S("o"));
  T.Add(t.starts, T.S("p"));
  T.Add(t.starts, T.S("q"));
  T.Add(t.starts, T.S("r"));
  T.Add(t.starts, T.S("s"));
  T.Add(t.starts, T.S("t"));
  T.Add(t.starts, T.S("u"));
  T.Add(t.starts, T.S("v"));
  T.Add(t.starts, T.S("w"));
  T.Add(t.starts, T.S("x"));
  T.Add(t.starts, T.S("y"));
  T.Add(t.starts, T.S("z"));
  T.Add(t.starts, T.S("_"));
  T.Add(t.starts, T.S("$"));
  T.Add(t.starts, T.S("@@"));
  T.Add(t.starts, T.S("@"));
  t.legal := Ruby_Methodname;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRubyIdentifierToken;

(* RubyGenDelimStringToken *)
PROCEDURE MakeRubyGenDelimStringToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RubyGenDelimStringToken := t;
  t.name := T.S("generalized string");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("%"));
  T.Add(t.starts, T.S("%q"));
  T.Add(t.starts, T.S("%Q"));
  T.Add(t.starts, T.S("%w"));
  T.Add(t.starts, T.S("%r"));
  T.Add(t.starts, T.S("%x"));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S("("));
  T.Add(t.starts2, T.S("["));
  T.Add(t.starts2, T.S("{"));
  T.Add(t.starts2, T.S("<"));
  T.Add(t.starts2, T.S("!"));
  T.Add(t.starts2, T.S("%"));
  T.Add(t.starts2, T.S("#"));
  T.Add(t.starts2, T.S("|"));
  T.Add(t.starts2, T.S(","));
  T.Add(t.starts2, T.S(":"));
  T.Add(t.starts2, T.S(";"));
  T.Add(t.starts2, T.S("$"));
  T.Add(t.starts2, T.S("\042"));
  T.Add(t.starts2, T.S("^"));
  T.Add(t.starts2, T.S("&"));
  T.Add(t.starts2, T.S("*"));
  T.Add(t.starts2, T.S("-"));
  T.Add(t.starts2, T.S("="));
  T.Add(t.starts2, T.S("+"));
  T.Add(t.starts2, T.S("~"));
  T.Add(t.starts2, T.S("'"));
  T.Add(t.starts2, T.S("@"));
  T.Add(t.starts2, T.S("?"));
  T.Add(t.starts2, T.S("."));
  T.Add(t.starts2, T.S("`"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S("("));
  T.Add(t.brackets2, T.S("["));
  T.Add(t.brackets2, T.S("{"));
  T.Add(t.brackets2, T.S("<"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S(")"));
  T.Add(t.ends2, T.S("]"));
  T.Add(t.ends2, T.S("}"));
  T.Add(t.ends2, T.S(">"));
  T.Add(t.ends2, T.S("!"));
  T.Add(t.ends2, T.S("%"));
  T.Add(t.ends2, T.S("#"));
  T.Add(t.ends2, T.S("|"));
  T.Add(t.ends2, T.S(","));
  T.Add(t.ends2, T.S(":"));
  T.Add(t.ends2, T.S(";"));
  T.Add(t.ends2, T.S("$"));
  T.Add(t.ends2, T.S("\042"));
  T.Add(t.ends2, T.S("^"));
  T.Add(t.ends2, T.S("&"));
  T.Add(t.ends2, T.S("*"));
  T.Add(t.ends2, T.S("-"));
  T.Add(t.ends2, T.S("="));
  T.Add(t.ends2, T.S("+"));
  T.Add(t.ends2, T.S("~"));
  T.Add(t.ends2, T.S("'"));
  T.Add(t.ends2, T.S("@"));
  T.Add(t.ends2, T.S("?"));
  T.Add(t.ends2, T.S("."));
  T.Add(t.ends2, T.S("`"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRubyGenDelimStringToken;

(* RSLIdentifierToken *)
PROCEDURE MakeRSLIdentifierToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLIdentifierToken := t;
  t.name := T.S("identifier");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PI");
  t.alternateCommand := T.S("@PK");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("A"));
  T.Add(t.starts, T.S("B"));
  T.Add(t.starts, T.S("C"));
  T.Add(t.starts, T.S("D"));
  T.Add(t.starts, T.S("E"));
  T.Add(t.starts, T.S("F"));
  T.Add(t.starts, T.S("G"));
  T.Add(t.starts, T.S("H"));
  T.Add(t.starts, T.S("I"));
  T.Add(t.starts, T.S("J"));
  T.Add(t.starts, T.S("K"));
  T.Add(t.starts, T.S("L"));
  T.Add(t.starts, T.S("M"));
  T.Add(t.starts, T.S("N"));
  T.Add(t.starts, T.S("O"));
  T.Add(t.starts, T.S("P"));
  T.Add(t.starts, T.S("Q"));
  T.Add(t.starts, T.S("R"));
  T.Add(t.starts, T.S("S"));
  T.Add(t.starts, T.S("T"));
  T.Add(t.starts, T.S("U"));
  T.Add(t.starts, T.S("V"));
  T.Add(t.starts, T.S("W"));
  T.Add(t.starts, T.S("X"));
  T.Add(t.starts, T.S("Y"));
  T.Add(t.starts, T.S("Z"));
  T.Add(t.starts, T.S("a"));
  T.Add(t.starts, T.S("b"));
  T.Add(t.starts, T.S("c"));
  T.Add(t.starts, T.S("d"));
  T.Add(t.starts, T.S("e"));
  T.Add(t.starts, T.S("f"));
  T.Add(t.starts, T.S("g"));
  T.Add(t.starts, T.S("h"));
  T.Add(t.starts, T.S("i"));
  T.Add(t.starts, T.S("j"));
  T.Add(t.starts, T.S("k"));
  T.Add(t.starts, T.S("l"));
  T.Add(t.starts, T.S("m"));
  T.Add(t.starts, T.S("n"));
  T.Add(t.starts, T.S("o"));
  T.Add(t.starts, T.S("p"));
  T.Add(t.starts, T.S("q"));
  T.Add(t.starts, T.S("r"));
  T.Add(t.starts, T.S("s"));
  T.Add(t.starts, T.S("t"));
  T.Add(t.starts, T.S("u"));
  T.Add(t.starts, T.S("v"));
  T.Add(t.starts, T.S("w"));
  T.Add(t.starts, T.S("x"));
  T.Add(t.starts, T.S("y"));
  T.Add(t.starts, T.S("z"));
  T.Add(t.starts, T.S("_"));
  T.Add(t.starts, T.S("`"));
  t.legal := Letter_Digit;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLIdentifierToken;

(* RSLProductToken *)
PROCEDURE MakeRSLProductToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLProductToken := t;
  t.name := T.S("><");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{multiply} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("><"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLProductToken;

(* RSLPartialMapToken *)
PROCEDURE MakeRSLPartialMapToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLPartialMapToken := t;
  t.name := T.S("-~m->");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PartialMap @FA @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-~m->"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLPartialMapToken;

(* RSLAndToken *)
PROCEDURE MakeRSLAndToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLAndToken := t;
  t.name := T.S("/\134");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{logicaland} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("/\134"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLAndToken;

(* RSLAlwaysToken *)
PROCEDURE MakeRSLAlwaysToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLAlwaysToken := t;
  t.name := T.S("always");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@Eq { square } @FA @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("always"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLAlwaysToken;

(* RSLIsInToken *)
PROCEDURE MakeRSLIsInToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLIsInToken := t;
  t.name := T.S("isin");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{element} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("isin"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLIsInToken;

(* RSLSubsetToken *)
PROCEDURE MakeRSLSubsetToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLSubsetToken := t;
  t.name := T.S("<<=");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{reflexsubset} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<="));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLSubsetToken;

(* RSLUnionToken *)
PROCEDURE MakeRSLUnionToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLUnionToken := t;
  t.name := T.S("union");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{union} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("union"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLUnionToken;

(* RSLListStartToken *)
PROCEDURE MakeRSLListStartToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLListStartToken := t;
  t.name := T.S("<.");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{angleleft} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<."));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLListStartToken;

(* RSLParToken *)
PROCEDURE MakeRSLParToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLParToken := t;
  t.name := T.S("||");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@Eq { dbar } @FA @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("||"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLParToken;

(* RSLIntChoiceToken *)
PROCEDURE MakeRSLIntChoiceToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLIntChoiceToken := t;
  t.name := T.S("|^|");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@IntChoice @FA @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("|^|"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLIntChoiceToken;

(* RSLTurnstileToken *)
PROCEDURE MakeRSLTurnstileToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLTurnstileToken := t;
  t.name := T.S("|-");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@Eq { vdash } @FA @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("|-"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLTurnstileToken;

(* RSLListToken *)
PROCEDURE MakeRSLListToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLListToken := t;
  t.name := T.S("-list");
  t.printStyle := T.commandOnly;
  t.command := T.S("{*}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-list"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLListToken;

(* RSLPartialFnToken *)
PROCEDURE MakeRSLPartialFnToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLPartialFnToken := t;
  t.name := T.S("-~->");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PartialFn @FA @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-~->"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLPartialFnToken;

(* RSLRelationToken *)
PROCEDURE MakeRSLRelationToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLRelationToken := t;
  t.name := T.S("<->");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{arrowboth} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<->"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLRelationToken;

(* RSLOrToken *)
PROCEDURE MakeRSLOrToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLOrToken := t;
  t.name := T.S("\134/");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{logicalor} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("\134/"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLOrToken;

(* RSLNotIsInToken *)
PROCEDURE MakeRSLNotIsInToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLNotIsInToken := t;
  t.name := T.S("~isin");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{notelement }@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("~isin"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLNotIsInToken;

(* RSLProperSuperToken *)
PROCEDURE MakeRSLProperSuperToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLProperSuperToken := t;
  t.name := T.S(">>");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{propersuperset} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S(">>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLProperSuperToken;

(* RSLInterToken *)
PROCEDURE MakeRSLInterToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLInterToken := t;
  t.name := T.S("inter");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{intersection} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("inter"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLInterToken;

(* RSLListEndToken *)
PROCEDURE MakeRSLListEndToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLListEndToken := t;
  t.name := T.S(".>");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{angleright} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S(".>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLListEndToken;

(* RSLInterlockToken *)
PROCEDURE MakeRSLInterlockToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLInterlockToken := t;
  t.name := T.S("++");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@Interlock @FA @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("++"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLInterlockToken;

(* RSLLambdaToken *)
PROCEDURE MakeRSLLambdaToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLLambdaToken := t;
  t.name := T.S("-\134");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{lambda} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-\134"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLLambdaToken;

(* RSLImplRelToken *)
PROCEDURE MakeRSLImplRelToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLImplRelToken := t;
  t.name := T.S("{=");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@Eq { preceq } @FA @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("{="));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLImplRelToken;

(* RSLInfListToken *)
PROCEDURE MakeRSLInfListToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLInfListToken := t;
  t.name := T.S("-inflist");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@InfList @FA @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-inflist"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLInfListToken;

(* RSLMapToken *)
PROCEDURE MakeRSLMapToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLMapToken := t;
  t.name := T.S("-m->");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@Map @FA @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-m->"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLMapToken;

(* RSLSTToken *)
PROCEDURE MakeRSLSTToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLSTToken := t;
  t.name := T.S(":-");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{dotmath} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S(":-"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLSTToken;

(* RSLNotEqualToken *)
PROCEDURE MakeRSLNotEqualToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLNotEqualToken := t;
  t.name := T.S("~=");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{notequal} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("~="));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLNotEqualToken;

(* RSLPowerToken *)
PROCEDURE MakeRSLPowerToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLPowerToken := t;
  t.name := T.S("**");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{arrowup} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("**"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLPowerToken;

(* RSLProperSubsetToken *)
PROCEDURE MakeRSLProperSubsetToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLProperSubsetToken := t;
  t.name := T.S("<<");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{propersubset} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLProperSubsetToken;

(* RSLSupersetToken *)
PROCEDURE MakeRSLSupersetToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLSupersetToken := t;
  t.name := T.S(">>=");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{reflexsuperset} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S(">>="));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLSupersetToken;

(* RSLOverrideToken *)
PROCEDURE MakeRSLOverrideToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLOverrideToken := t;
  t.name := T.S("!!");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@Dagger @FA @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("!!"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLOverrideToken;

(* RSLMapletToken *)
PROCEDURE MakeRSLMapletToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLMapletToken := t;
  t.name := T.S("+>");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@Eq { mapsto } @FA @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("+>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLMapletToken;

(* RSLExtChoiceToken *)
PROCEDURE MakeRSLExtChoiceToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLExtChoiceToken := t;
  t.name := T.S("|=|");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@ExtChoice @FA @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("|=|"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLExtChoiceToken;

(* RSLApplyToken *)
PROCEDURE MakeRSLApplyToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLApplyToken := t;
  t.name := T.S("#");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@A sym{degree} @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("#"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLApplyToken;

(* RSLImplExprToken *)
PROCEDURE MakeRSLImplExprToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLImplExprToken := t;
  t.name := T.S("[=");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@Eq { sqsubseteq } @FA @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("[="));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLImplExprToken;

(* RSLPrimeToken *)
PROCEDURE MakeRSLPrimeToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLPrimeToken := t;
  t.name := T.S("'");
  t.printStyle := T.commandOnly;
  t.command := T.S("{'}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("'"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLPrimeToken;

(* RSLExistsOneToken *)
PROCEDURE MakeRSLExistsOneToken;
  VAR t: T.Token;
BEGIN
  NEW(t); RSLExistsOneToken := t;
  t.name := T.S("exists!");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("{@Sym existential}! @FA @PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("exists!"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakeRSLExistsOneToken;

(* PerlSingleQuoteStringToken *)
PROCEDURE MakePerlSingleQuoteStringToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlSingleQuoteStringToken := t;
  t.name := T.S("''-string");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("'"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("'");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlSingleQuoteStringToken;

(* PerlDoubleQuoteStringToken *)
PROCEDURE MakePerlDoubleQuoteStringToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlDoubleQuoteStringToken := t;
  t.name := T.S("\042\042-string");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("\042"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("\042");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlDoubleQuoteStringToken;

(* PerlBackQuoteStringToken *)
PROCEDURE MakePerlBackQuoteStringToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlBackQuoteStringToken := t;
  t.name := T.S("``-string");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("`"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("`");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlBackQuoteStringToken;

(* PerlQTypeStringToken *)
PROCEDURE MakePerlQTypeStringToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlQTypeStringToken := t;
  t.name := T.S("q-type string");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("q"));
  T.Add(t.starts, T.S("qq"));
  T.Add(t.starts, T.S("qx"));
  T.Add(t.starts, T.S("qw"));
  T.Add(t.starts, T.S("qr"));
  T.Add(t.starts, T.S("m"));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S("("));
  T.Add(t.starts2, T.S("["));
  T.Add(t.starts2, T.S("{"));
  T.Add(t.starts2, T.S("<"));
  T.Add(t.starts2, T.S("!"));
  T.Add(t.starts2, T.S("%"));
  T.Add(t.starts2, T.S("#"));
  T.Add(t.starts2, T.S("|"));
  T.Add(t.starts2, T.S(","));
  T.Add(t.starts2, T.S(":"));
  T.Add(t.starts2, T.S(";"));
  T.Add(t.starts2, T.S("$"));
  T.Add(t.starts2, T.S("\042"));
  T.Add(t.starts2, T.S("^"));
  T.Add(t.starts2, T.S("&"));
  T.Add(t.starts2, T.S("*"));
  T.Add(t.starts2, T.S("-"));
  T.Add(t.starts2, T.S("="));
  T.Add(t.starts2, T.S("+"));
  T.Add(t.starts2, T.S("~"));
  T.Add(t.starts2, T.S("'"));
  T.Add(t.starts2, T.S("@"));
  T.Add(t.starts2, T.S("?"));
  T.Add(t.starts2, T.S("."));
  T.Add(t.starts2, T.S("`"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S("("));
  T.Add(t.brackets2, T.S("["));
  T.Add(t.brackets2, T.S("{"));
  T.Add(t.brackets2, T.S("<"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S(")"));
  T.Add(t.ends2, T.S("]"));
  T.Add(t.ends2, T.S("}"));
  T.Add(t.ends2, T.S(">"));
  T.Add(t.ends2, T.S("!"));
  T.Add(t.ends2, T.S("%"));
  T.Add(t.ends2, T.S("#"));
  T.Add(t.ends2, T.S("|"));
  T.Add(t.ends2, T.S(","));
  T.Add(t.ends2, T.S(":"));
  T.Add(t.ends2, T.S(";"));
  T.Add(t.ends2, T.S("$"));
  T.Add(t.ends2, T.S("\042"));
  T.Add(t.ends2, T.S("^"));
  T.Add(t.ends2, T.S("&"));
  T.Add(t.ends2, T.S("*"));
  T.Add(t.ends2, T.S("-"));
  T.Add(t.ends2, T.S("="));
  T.Add(t.ends2, T.S("+"));
  T.Add(t.ends2, T.S("~"));
  T.Add(t.ends2, T.S("'"));
  T.Add(t.ends2, T.S("@"));
  T.Add(t.ends2, T.S("?"));
  T.Add(t.ends2, T.S("."));
  T.Add(t.ends2, T.S("`"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlQTypeStringToken;

(* PerlSTypeStringToken *)
PROCEDURE MakePerlSTypeStringToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlSTypeStringToken := t;
  t.name := T.S("s-type string");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("s"));
  T.Add(t.starts, T.S("y"));
  T.Add(t.starts, T.S("tr"));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S("("));
  T.Add(t.starts2, T.S("["));
  T.Add(t.starts2, T.S("{"));
  T.Add(t.starts2, T.S("<"));
  T.Add(t.starts2, T.S("!"));
  T.Add(t.starts2, T.S("%"));
  T.Add(t.starts2, T.S("#"));
  T.Add(t.starts2, T.S("|"));
  T.Add(t.starts2, T.S(","));
  T.Add(t.starts2, T.S(":"));
  T.Add(t.starts2, T.S(";"));
  T.Add(t.starts2, T.S("$"));
  T.Add(t.starts2, T.S("\042"));
  T.Add(t.starts2, T.S("^"));
  T.Add(t.starts2, T.S("&"));
  T.Add(t.starts2, T.S("*"));
  T.Add(t.starts2, T.S("-"));
  T.Add(t.starts2, T.S("="));
  T.Add(t.starts2, T.S("+"));
  T.Add(t.starts2, T.S("~"));
  T.Add(t.starts2, T.S("'"));
  T.Add(t.starts2, T.S("@"));
  T.Add(t.starts2, T.S("?"));
  T.Add(t.starts2, T.S("."));
  T.Add(t.starts2, T.S("`"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S("("));
  T.Add(t.brackets2, T.S("["));
  T.Add(t.brackets2, T.S("{"));
  T.Add(t.brackets2, T.S("<"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S(")"));
  T.Add(t.ends2, T.S("]"));
  T.Add(t.ends2, T.S("}"));
  T.Add(t.ends2, T.S(">"));
  T.Add(t.ends2, T.S("!"));
  T.Add(t.ends2, T.S("%"));
  T.Add(t.ends2, T.S("#"));
  T.Add(t.ends2, T.S("|"));
  T.Add(t.ends2, T.S(","));
  T.Add(t.ends2, T.S(":"));
  T.Add(t.ends2, T.S(";"));
  T.Add(t.ends2, T.S("$"));
  T.Add(t.ends2, T.S("\042"));
  T.Add(t.ends2, T.S("^"));
  T.Add(t.ends2, T.S("&"));
  T.Add(t.ends2, T.S("*"));
  T.Add(t.ends2, T.S("-"));
  T.Add(t.ends2, T.S("="));
  T.Add(t.ends2, T.S("+"));
  T.Add(t.ends2, T.S("~"));
  T.Add(t.ends2, T.S("'"));
  T.Add(t.ends2, T.S("@"));
  T.Add(t.ends2, T.S("?"));
  T.Add(t.ends2, T.S("."));
  T.Add(t.ends2, T.S("`"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := TRUE
END MakePerlSTypeStringToken;

(* PerlRegExpLPar *)
PROCEDURE MakePerlRegExpLPar;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRegExpLPar := t;
  t.name := T.S("regex");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PO{\042(\042}@PS{\042/\042}@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("@PS{\042/\042}");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("("));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S(" /"));
  T.Add(t.starts2, T.S("\011/"));
  T.Add(t.starts2, T.S("  /"));
  T.Add(t.starts2, T.S(" \011/"));
  T.Add(t.starts2, T.S("\011 /"));
  T.Add(t.starts2, T.S("\011\011/"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRegExpLPar;

(* PerlRegExpEq *)
PROCEDURE MakePerlRegExpEq;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRegExpEq := t;
  t.name := T.S("regex");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PO{\042=\042} @PS{\042/\042}@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("@PS{\042/\042}");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("="));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S(" /"));
  T.Add(t.starts2, T.S("\011/"));
  T.Add(t.starts2, T.S("  /"));
  T.Add(t.starts2, T.S(" \011/"));
  T.Add(t.starts2, T.S("\011 /"));
  T.Add(t.starts2, T.S("\011\011/"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRegExpEq;

(* PerlRegExpMatch *)
PROCEDURE MakePerlRegExpMatch;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRegExpMatch := t;
  t.name := T.S("regex");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PO{\042=~\042} @PS{\042/\042}@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("@PS{\042/\042}");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("=~"));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S(" /"));
  T.Add(t.starts2, T.S("\011/"));
  T.Add(t.starts2, T.S("  /"));
  T.Add(t.starts2, T.S(" \011/"));
  T.Add(t.starts2, T.S("\011 /"));
  T.Add(t.starts2, T.S("\011\011/"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRegExpMatch;

(* PerlRegExpNoMatch *)
PROCEDURE MakePerlRegExpNoMatch;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRegExpNoMatch := t;
  t.name := T.S("regex");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PO{\042!~\042} @PS{\042/\042}@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("@PS{\042/\042}");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("!~"));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S(" /"));
  T.Add(t.starts2, T.S("\011/"));
  T.Add(t.starts2, T.S("  /"));
  T.Add(t.starts2, T.S(" \011/"));
  T.Add(t.starts2, T.S("\011 /"));
  T.Add(t.starts2, T.S("\011\011/"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRegExpNoMatch;

(* PerlRegExpSplit *)
PROCEDURE MakePerlRegExpSplit;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRegExpSplit := t;
  t.name := T.S("regex");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PK{split} @PS{\042/\042}@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("@PS{\042/\042}");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("split"));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S(" /"));
  T.Add(t.starts2, T.S("\011/"));
  T.Add(t.starts2, T.S("  /"));
  T.Add(t.starts2, T.S(" \011/"));
  T.Add(t.starts2, T.S("\011 /"));
  T.Add(t.starts2, T.S("\011\011/"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRegExpSplit;

(* PerlRegExpIf *)
PROCEDURE MakePerlRegExpIf;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRegExpIf := t;
  t.name := T.S("regex");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PK{if} @PS{\042/\042}@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("@PS{\042/\042}");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("if"));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S(" /"));
  T.Add(t.starts2, T.S("\011/"));
  T.Add(t.starts2, T.S("  /"));
  T.Add(t.starts2, T.S(" \011/"));
  T.Add(t.starts2, T.S("\011 /"));
  T.Add(t.starts2, T.S("\011\011/"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRegExpIf;

(* PerlRegExpAnd *)
PROCEDURE MakePerlRegExpAnd;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRegExpAnd := t;
  t.name := T.S("regex");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PK{and} @PS{\042/\042}@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("@PS{\042/\042}");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("and"));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S(" /"));
  T.Add(t.starts2, T.S("\011/"));
  T.Add(t.starts2, T.S("  /"));
  T.Add(t.starts2, T.S(" \011/"));
  T.Add(t.starts2, T.S("\011 /"));
  T.Add(t.starts2, T.S("\011\011/"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRegExpAnd;

(* PerlRegExpAnd2 *)
PROCEDURE MakePerlRegExpAnd2;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRegExpAnd2 := t;
  t.name := T.S("regex");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PO{\042&&\042} @PS{\042/\042}@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("@PS{\042/\042}");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("&&"));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S(" /"));
  T.Add(t.starts2, T.S("\011/"));
  T.Add(t.starts2, T.S("  /"));
  T.Add(t.starts2, T.S(" \011/"));
  T.Add(t.starts2, T.S("\011 /"));
  T.Add(t.starts2, T.S("\011\011/"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRegExpAnd2;

(* PerlRegExpOr *)
PROCEDURE MakePerlRegExpOr;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRegExpOr := t;
  t.name := T.S("regex");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PK{or} @PS{\042/\042}@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("@PS{\042/\042}");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("or"));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S(" /"));
  T.Add(t.starts2, T.S("\011/"));
  T.Add(t.starts2, T.S("  /"));
  T.Add(t.starts2, T.S(" \011/"));
  T.Add(t.starts2, T.S("\011 /"));
  T.Add(t.starts2, T.S("\011\011/"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRegExpOr;

(* PerlRegExpOr2 *)
PROCEDURE MakePerlRegExpOr2;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRegExpOr2 := t;
  t.name := T.S("regex");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PO{\042||\042} @PS{\042/\042}@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("@PS{\042/\042}");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("||"));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S(" /"));
  T.Add(t.starts2, T.S("\011/"));
  T.Add(t.starts2, T.S("  /"));
  T.Add(t.starts2, T.S(" \011/"));
  T.Add(t.starts2, T.S("\011 /"));
  T.Add(t.starts2, T.S("\011\011/"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRegExpOr2;

(* PerlRegExpXor *)
PROCEDURE MakePerlRegExpXor;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRegExpXor := t;
  t.name := T.S("regex");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PK{xor} @PS{\042/\042}@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("@PS{\042/\042}");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("xor"));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S(" /"));
  T.Add(t.starts2, T.S("\011/"));
  T.Add(t.starts2, T.S("  /"));
  T.Add(t.starts2, T.S(" \011/"));
  T.Add(t.starts2, T.S("\011 /"));
  T.Add(t.starts2, T.S("\011\011/"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRegExpXor;

(* PerlRegExpNot *)
PROCEDURE MakePerlRegExpNot;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRegExpNot := t;
  t.name := T.S("regex");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PK{not} @PS{\042/\042}@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("@PS{\042/\042}");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("not"));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S(" /"));
  T.Add(t.starts2, T.S("\011/"));
  T.Add(t.starts2, T.S("  /"));
  T.Add(t.starts2, T.S(" \011/"));
  T.Add(t.starts2, T.S("\011 /"));
  T.Add(t.starts2, T.S("\011\011/"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRegExpNot;

(* PerlRegExpNot2 *)
PROCEDURE MakePerlRegExpNot2;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRegExpNot2 := t;
  t.name := T.S("regex");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PO{\042!\042} @PS{\042/\042}@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("@PS{\042/\042}");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("!"));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S(" /"));
  T.Add(t.starts2, T.S("\011/"));
  T.Add(t.starts2, T.S("  /"));
  T.Add(t.starts2, T.S(" \011/"));
  T.Add(t.starts2, T.S("\011 /"));
  T.Add(t.starts2, T.S("\011\011/"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRegExpNot2;

(* PerlRegExpUnless *)
PROCEDURE MakePerlRegExpUnless;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRegExpUnless := t;
  t.name := T.S("regex");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PK{unless} @PS{\042/\042}@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("@PS{\042/\042}");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("unless"));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S(" /"));
  T.Add(t.starts2, T.S("\011/"));
  T.Add(t.starts2, T.S("  /"));
  T.Add(t.starts2, T.S(" \011/"));
  T.Add(t.starts2, T.S("\011 /"));
  T.Add(t.starts2, T.S("\011\011/"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRegExpUnless;

(* PerlRegExpFor *)
PROCEDURE MakePerlRegExpFor;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRegExpFor := t;
  t.name := T.S("regex");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PK{for} @PS{\042/\042}@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("@PS{\042/\042}");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("for"));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S(" /"));
  T.Add(t.starts2, T.S("\011/"));
  T.Add(t.starts2, T.S("  /"));
  T.Add(t.starts2, T.S(" \011/"));
  T.Add(t.starts2, T.S("\011 /"));
  T.Add(t.starts2, T.S("\011\011/"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRegExpFor;

(* PerlRegExpForEach *)
PROCEDURE MakePerlRegExpForEach;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRegExpForEach := t;
  t.name := T.S("regex");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PK{foreach} @PS{\042/\042}@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("@PS{\042/\042}");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("foreach"));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S(" /"));
  T.Add(t.starts2, T.S("\011/"));
  T.Add(t.starts2, T.S("  /"));
  T.Add(t.starts2, T.S(" \011/"));
  T.Add(t.starts2, T.S("\011 /"));
  T.Add(t.starts2, T.S("\011\011/"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRegExpForEach;

(* PerlRegExpWhile *)
PROCEDURE MakePerlRegExpWhile;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRegExpWhile := t;
  t.name := T.S("regex");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PK{while} @PS{\042/\042}@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("@PS{\042/\042}");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("while"));
  T.Add(t.starts2, T.S("/"));
  T.Add(t.starts2, T.S(" /"));
  T.Add(t.starts2, T.S("\011/"));
  T.Add(t.starts2, T.S("  /"));
  T.Add(t.starts2, T.S(" \011/"));
  T.Add(t.starts2, T.S("\011 /"));
  T.Add(t.starts2, T.S("\011\011/"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  T.Add(t.ends2, T.S("/"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRegExpWhile;

(* PerlRegExpStartLineToken *)
PROCEDURE MakePerlRegExpStartLineToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRegExpStartLineToken := t;
  t.name := T.S("regex");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("/"));
  t.legal := NIL;
  t.escape := T.S("\134");
  t.escapeLegal := NIL;
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("/");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRegExpStartLineToken;

(* HereEOTuq *)
PROCEDURE MakeHereEOTuq;
  VAR t: T.Token;
BEGIN
  NEW(t); HereEOTuq := t;
  t.name := T.S("here-document");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<EOT"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("EOT\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakeHereEOTuq;

(* HereEOTdq *)
PROCEDURE MakeHereEOTdq;
  VAR t: T.Token;
BEGIN
  NEW(t); HereEOTdq := t;
  t.name := T.S("here-document");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<\042EOT\042"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("EOT\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakeHereEOTdq;

(* HereEOTfq *)
PROCEDURE MakeHereEOTfq;
  VAR t: T.Token;
BEGIN
  NEW(t); HereEOTfq := t;
  t.name := T.S("here-document");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<'EOT'"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("EOT\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakeHereEOTfq;

(* HereEOTbq *)
PROCEDURE MakeHereEOTbq;
  VAR t: T.Token;
BEGIN
  NEW(t); HereEOTbq := t;
  t.name := T.S("here-document");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<`EOT`"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("EOT\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakeHereEOTbq;

(* HereEOFuq *)
PROCEDURE MakeHereEOFuq;
  VAR t: T.Token;
BEGIN
  NEW(t); HereEOFuq := t;
  t.name := T.S("here-document");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<EOF"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("EOF\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakeHereEOFuq;

(* HereEOFdq *)
PROCEDURE MakeHereEOFdq;
  VAR t: T.Token;
BEGIN
  NEW(t); HereEOFdq := t;
  t.name := T.S("here-document");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<\042EOF\042"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("EOF\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakeHereEOFdq;

(* HereEOFfq *)
PROCEDURE MakeHereEOFfq;
  VAR t: T.Token;
BEGIN
  NEW(t); HereEOFfq := t;
  t.name := T.S("here-document");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<'EOF'"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("EOF\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakeHereEOFfq;

(* HereEOFbq *)
PROCEDURE MakeHereEOFbq;
  VAR t: T.Token;
BEGIN
  NEW(t); HereEOFbq := t;
  t.name := T.S("here-document");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<`EOF`"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("EOF\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakeHereEOFbq;

(* HereENDuq *)
PROCEDURE MakeHereENDuq;
  VAR t: T.Token;
BEGIN
  NEW(t); HereENDuq := t;
  t.name := T.S("here-document");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<END"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("END\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakeHereENDuq;

(* HereENDdq *)
PROCEDURE MakeHereENDdq;
  VAR t: T.Token;
BEGIN
  NEW(t); HereENDdq := t;
  t.name := T.S("here-document");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<\042END\042"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("END\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakeHereENDdq;

(* HereENDfq *)
PROCEDURE MakeHereENDfq;
  VAR t: T.Token;
BEGIN
  NEW(t); HereENDfq := t;
  t.name := T.S("here-document");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<'END'"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("END\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakeHereENDfq;

(* HereENDbq *)
PROCEDURE MakeHereENDbq;
  VAR t: T.Token;
BEGIN
  NEW(t); HereENDbq := t;
  t.name := T.S("here-document");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<`END`"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("END\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakeHereENDbq;

(* HereBLAuq *)
PROCEDURE MakeHereBLAuq;
  VAR t: T.Token;
BEGIN
  NEW(t); HereBLAuq := t;
  t.name := T.S("here-document");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<< "));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakeHereBLAuq;

(* HereBLAdq *)
PROCEDURE MakeHereBLAdq;
  VAR t: T.Token;
BEGIN
  NEW(t); HereBLAdq := t;
  t.name := T.S("here-document");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<\042\042"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakeHereBLAdq;

(* HereBLAfq *)
PROCEDURE MakeHereBLAfq;
  VAR t: T.Token;
BEGIN
  NEW(t); HereBLAfq := t;
  t.name := T.S("here-document");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<''"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakeHereBLAfq;

(* HereBLAbq *)
PROCEDURE MakeHereBLAbq;
  VAR t: T.Token;
BEGIN
  NEW(t); HereBLAbq := t;
  t.name := T.S("here-document");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PS");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<``"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakeHereBLAbq;

(* PerlIdentifierToken *)
PROCEDURE MakePerlIdentifierToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlIdentifierToken := t;
  t.name := T.S("identifier");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PI");
  t.alternateCommand := T.S("@PK");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("A"));
  T.Add(t.starts, T.S("B"));
  T.Add(t.starts, T.S("C"));
  T.Add(t.starts, T.S("D"));
  T.Add(t.starts, T.S("E"));
  T.Add(t.starts, T.S("F"));
  T.Add(t.starts, T.S("G"));
  T.Add(t.starts, T.S("H"));
  T.Add(t.starts, T.S("I"));
  T.Add(t.starts, T.S("J"));
  T.Add(t.starts, T.S("K"));
  T.Add(t.starts, T.S("L"));
  T.Add(t.starts, T.S("M"));
  T.Add(t.starts, T.S("N"));
  T.Add(t.starts, T.S("O"));
  T.Add(t.starts, T.S("P"));
  T.Add(t.starts, T.S("Q"));
  T.Add(t.starts, T.S("R"));
  T.Add(t.starts, T.S("S"));
  T.Add(t.starts, T.S("T"));
  T.Add(t.starts, T.S("U"));
  T.Add(t.starts, T.S("V"));
  T.Add(t.starts, T.S("W"));
  T.Add(t.starts, T.S("X"));
  T.Add(t.starts, T.S("Y"));
  T.Add(t.starts, T.S("Z"));
  T.Add(t.starts, T.S("a"));
  T.Add(t.starts, T.S("b"));
  T.Add(t.starts, T.S("c"));
  T.Add(t.starts, T.S("d"));
  T.Add(t.starts, T.S("e"));
  T.Add(t.starts, T.S("f"));
  T.Add(t.starts, T.S("g"));
  T.Add(t.starts, T.S("h"));
  T.Add(t.starts, T.S("i"));
  T.Add(t.starts, T.S("j"));
  T.Add(t.starts, T.S("k"));
  T.Add(t.starts, T.S("l"));
  T.Add(t.starts, T.S("m"));
  T.Add(t.starts, T.S("n"));
  T.Add(t.starts, T.S("o"));
  T.Add(t.starts, T.S("p"));
  T.Add(t.starts, T.S("q"));
  T.Add(t.starts, T.S("r"));
  T.Add(t.starts, T.S("s"));
  T.Add(t.starts, T.S("t"));
  T.Add(t.starts, T.S("u"));
  T.Add(t.starts, T.S("v"));
  T.Add(t.starts, T.S("w"));
  T.Add(t.starts, T.S("x"));
  T.Add(t.starts, T.S("y"));
  T.Add(t.starts, T.S("z"));
  T.Add(t.starts, T.S("_"));
  T.Add(t.starts, T.S("$"));
  T.Add(t.starts, T.S("@"));
  T.Add(t.starts, T.S("%A"));
  T.Add(t.starts, T.S("%B"));
  T.Add(t.starts, T.S("%C"));
  T.Add(t.starts, T.S("%D"));
  T.Add(t.starts, T.S("%E"));
  T.Add(t.starts, T.S("%F"));
  T.Add(t.starts, T.S("%G"));
  T.Add(t.starts, T.S("%H"));
  T.Add(t.starts, T.S("%I"));
  T.Add(t.starts, T.S("%J"));
  T.Add(t.starts, T.S("%K"));
  T.Add(t.starts, T.S("%L"));
  T.Add(t.starts, T.S("%M"));
  T.Add(t.starts, T.S("%N"));
  T.Add(t.starts, T.S("%O"));
  T.Add(t.starts, T.S("%P"));
  T.Add(t.starts, T.S("%Q"));
  T.Add(t.starts, T.S("%R"));
  T.Add(t.starts, T.S("%S"));
  T.Add(t.starts, T.S("%T"));
  T.Add(t.starts, T.S("%U"));
  T.Add(t.starts, T.S("%V"));
  T.Add(t.starts, T.S("%W"));
  T.Add(t.starts, T.S("%X"));
  T.Add(t.starts, T.S("%Y"));
  T.Add(t.starts, T.S("%Z"));
  T.Add(t.starts, T.S("%a"));
  T.Add(t.starts, T.S("%b"));
  T.Add(t.starts, T.S("%c"));
  T.Add(t.starts, T.S("%d"));
  T.Add(t.starts, T.S("%e"));
  T.Add(t.starts, T.S("%f"));
  T.Add(t.starts, T.S("%g"));
  T.Add(t.starts, T.S("%h"));
  T.Add(t.starts, T.S("%i"));
  T.Add(t.starts, T.S("%j"));
  T.Add(t.starts, T.S("%k"));
  T.Add(t.starts, T.S("%l"));
  T.Add(t.starts, T.S("%m"));
  T.Add(t.starts, T.S("%n"));
  T.Add(t.starts, T.S("%o"));
  T.Add(t.starts, T.S("%p"));
  T.Add(t.starts, T.S("%q"));
  T.Add(t.starts, T.S("%r"));
  T.Add(t.starts, T.S("%s"));
  T.Add(t.starts, T.S("%t"));
  T.Add(t.starts, T.S("%u"));
  T.Add(t.starts, T.S("%v"));
  T.Add(t.starts, T.S("%w"));
  T.Add(t.starts, T.S("%x"));
  T.Add(t.starts, T.S("%y"));
  T.Add(t.starts, T.S("%z"));
  T.Add(t.starts, T.S("%_"));
  t.legal := Letter_Digit;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlIdentifierToken;

(* PerlSpecialIdentifierToken *)
PROCEDURE MakePerlSpecialIdentifierToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlSpecialIdentifierToken := t;
  t.name := T.S("special variable");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PI");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("$&"));
  T.Add(t.starts, T.S("$`"));
  T.Add(t.starts, T.S("$'"));
  T.Add(t.starts, T.S("$+"));
  T.Add(t.starts, T.S("@+"));
  T.Add(t.starts, T.S("$*"));
  T.Add(t.starts, T.S("$."));
  T.Add(t.starts, T.S("$/"));
  T.Add(t.starts, T.S("$|"));
  T.Add(t.starts, T.S("$,"));
  T.Add(t.starts, T.S("$\134"));
  T.Add(t.starts, T.S("$\042"));
  T.Add(t.starts, T.S("$;"));
  T.Add(t.starts, T.S("$#"));
  T.Add(t.starts, T.S("$%"));
  T.Add(t.starts, T.S("$="));
  T.Add(t.starts, T.S("$-"));
  T.Add(t.starts, T.S("@-"));
  T.Add(t.starts, T.S("$~"));
  T.Add(t.starts, T.S("$^"));
  T.Add(t.starts, T.S("$:"));
  T.Add(t.starts, T.S("$^L"));
  T.Add(t.starts, T.S("$^A"));
  T.Add(t.starts, T.S("$?"));
  T.Add(t.starts, T.S("$!"));
  T.Add(t.starts, T.S("$^E"));
  T.Add(t.starts, T.S("$@"));
  T.Add(t.starts, T.S("$$"));
  T.Add(t.starts, T.S("$<"));
  T.Add(t.starts, T.S("$>"));
  T.Add(t.starts, T.S("$("));
  T.Add(t.starts, T.S("$)"));
  T.Add(t.starts, T.S("$0"));
  T.Add(t.starts, T.S("$["));
  T.Add(t.starts, T.S("$]"));
  T.Add(t.starts, T.S("$^C"));
  T.Add(t.starts, T.S("$^D"));
  T.Add(t.starts, T.S("$^F"));
  T.Add(t.starts, T.S("$^H"));
  T.Add(t.starts, T.S("%^H"));
  T.Add(t.starts, T.S("$^I"));
  T.Add(t.starts, T.S("$^M"));
  T.Add(t.starts, T.S("$^O"));
  T.Add(t.starts, T.S("$^P"));
  T.Add(t.starts, T.S("$^R"));
  T.Add(t.starts, T.S("$^S"));
  T.Add(t.starts, T.S("$^T"));
  T.Add(t.starts, T.S("$^V"));
  T.Add(t.starts, T.S("$^W"));
  T.Add(t.starts, T.S("${^WARNING_BITS}"));
  T.Add(t.starts, T.S("${^WIDE_SYSTEM_CALLS}"));
  T.Add(t.starts, T.S("$^X"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlSpecialIdentifierToken;

(* PerlLiteralNumberToken *)
PROCEDURE MakePerlLiteralNumberToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlLiteralNumberToken := t;
  t.name := T.S("number");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PN");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("0"));
  T.Add(t.starts, T.S("1"));
  T.Add(t.starts, T.S("2"));
  T.Add(t.starts, T.S("3"));
  T.Add(t.starts, T.S("4"));
  T.Add(t.starts, T.S("5"));
  T.Add(t.starts, T.S("6"));
  T.Add(t.starts, T.S("7"));
  T.Add(t.starts, T.S("8"));
  T.Add(t.starts, T.S("9"));
  t.legal := T.S("0123456789.eE_");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlLiteralNumberToken;

(* PerlHexNumberToken *)
PROCEDURE MakePerlHexNumberToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlHexNumberToken := t;
  t.name := T.S("number");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PN");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("0x"));
  t.legal := T.S("0123456789AaBbCcDdEeFf");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlHexNumberToken;

(* PerlBinaryNumberToken *)
PROCEDURE MakePerlBinaryNumberToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlBinaryNumberToken := t;
  t.name := T.S("number");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PN");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("0b"));
  t.legal := T.S("01");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlBinaryNumberToken;

(* PerlCommentToken *)
PROCEDURE MakePerlCommentToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlCommentToken := t;
  t.name := T.S("comment");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PC");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("#"));
  t.legal := AllPrintablePlusTab;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlCommentToken;

(* PerlCommentEscapeToken *)
PROCEDURE MakePerlCommentEscapeToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlCommentEscapeToken := t;
  t.name := T.S("Lout escape");
  t.printStyle := T.nodelimsUnquoted;
  t.command := T.S("");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("#@"));
  t.legal := AllPrintablePlusTab;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlCommentEscapeToken;

(* PerlPodToken *)
PROCEDURE MakePerlPodToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlPodToken := t;
  t.name := T.S("perl-pod");
  t.printStyle := T.nodelimsUnquoted;
  t.command := T.S("@DP @Pod");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("@DP\012");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("="));
  T.Add(t.starts, T.S("=pod"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("=cut");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakePerlPodToken;

(* PerlIncrementToken *)
PROCEDURE MakePerlIncrementToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlIncrementToken := t;
  t.name := T.S("++");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("++"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlIncrementToken;

(* PerlDecrementToken *)
PROCEDURE MakePerlDecrementToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlDecrementToken := t;
  t.name := T.S("--");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("--"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlDecrementToken;

(* PerlExponentiateToken *)
PROCEDURE MakePerlExponentiateToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlExponentiateToken := t;
  t.name := T.S("**");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("**"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlExponentiateToken;

(* PerlMatchToken *)
PROCEDURE MakePerlMatchToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlMatchToken := t;
  t.name := T.S("=~");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("=~"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlMatchToken;

(* PerlNotMatchToken *)
PROCEDURE MakePerlNotMatchToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlNotMatchToken := t;
  t.name := T.S("!~");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("!~"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlNotMatchToken;

(* PerlEqualToken *)
PROCEDURE MakePerlEqualToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlEqualToken := t;
  t.name := T.S("==");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("=="));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlEqualToken;

(* PerlAssignToken *)
PROCEDURE MakePerlAssignToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlAssignToken := t;
  t.name := T.S("=");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("="));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlAssignToken;

(* PerlBitLeftShiftToken *)
PROCEDURE MakePerlBitLeftShiftToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlBitLeftShiftToken := t;
  t.name := T.S("<<");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<<"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlBitLeftShiftToken;

(* PerlBitRightShiftToken *)
PROCEDURE MakePerlBitRightShiftToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlBitRightShiftToken := t;
  t.name := T.S(">>");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S(">>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlBitRightShiftToken;

(* PerlSpaceshipToken *)
PROCEDURE MakePerlSpaceshipToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlSpaceshipToken := t;
  t.name := T.S("<=>");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("<=>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlSpaceshipToken;

(* PerlAndToken *)
PROCEDURE MakePerlAndToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlAndToken := t;
  t.name := T.S("&&");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("&&"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlAndToken;

(* PerlOrToken *)
PROCEDURE MakePerlOrToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlOrToken := t;
  t.name := T.S("||");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("||"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlOrToken;

(* PerlRange2Token *)
PROCEDURE MakePerlRange2Token;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRange2Token := t;
  t.name := T.S("..");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S(".."));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRange2Token;

(* PerlRange3Token *)
PROCEDURE MakePerlRange3Token;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlRange3Token := t;
  t.name := T.S("...");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("..."));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlRange3Token;

(* PerlFileTestrToken *)
PROCEDURE MakePerlFileTestrToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestrToken := t;
  t.name := T.S("-r");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-r"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestrToken;

(* PerlFileTestwToken *)
PROCEDURE MakePerlFileTestwToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestwToken := t;
  t.name := T.S("-w");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-w"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestwToken;

(* PerlFileTestxToken *)
PROCEDURE MakePerlFileTestxToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestxToken := t;
  t.name := T.S("-x");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-x"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestxToken;

(* PerlFileTestoToken *)
PROCEDURE MakePerlFileTestoToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestoToken := t;
  t.name := T.S("-o");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-o"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestoToken;

(* PerlFileTestRToken *)
PROCEDURE MakePerlFileTestRToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestRToken := t;
  t.name := T.S("-R");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-R"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestRToken;

(* PerlFileTestWToken *)
PROCEDURE MakePerlFileTestWToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestWToken := t;
  t.name := T.S("-W");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-W"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestWToken;

(* PerlFileTestXToken *)
PROCEDURE MakePerlFileTestXToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestXToken := t;
  t.name := T.S("-X");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-X"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestXToken;

(* PerlFileTestOToken *)
PROCEDURE MakePerlFileTestOToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestOToken := t;
  t.name := T.S("-O");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-O"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestOToken;

(* PerlFileTesteToken *)
PROCEDURE MakePerlFileTesteToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTesteToken := t;
  t.name := T.S("-e");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-e"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTesteToken;

(* PerlFileTestzToken *)
PROCEDURE MakePerlFileTestzToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestzToken := t;
  t.name := T.S("-z");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-z"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestzToken;

(* PerlFileTestsToken *)
PROCEDURE MakePerlFileTestsToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestsToken := t;
  t.name := T.S("-s");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-s"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestsToken;

(* PerlFileTestfToken *)
PROCEDURE MakePerlFileTestfToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestfToken := t;
  t.name := T.S("-f");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-f"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestfToken;

(* PerlFileTestdToken *)
PROCEDURE MakePerlFileTestdToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestdToken := t;
  t.name := T.S("-d");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-d"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestdToken;

(* PerlFileTestlToken *)
PROCEDURE MakePerlFileTestlToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestlToken := t;
  t.name := T.S("-l");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-l"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestlToken;

(* PerlFileTestpToken *)
PROCEDURE MakePerlFileTestpToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestpToken := t;
  t.name := T.S("-p");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-p"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestpToken;

(* PerlFileTestSToken *)
PROCEDURE MakePerlFileTestSToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestSToken := t;
  t.name := T.S("-S");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-S"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestSToken;

(* PerlFileTestbToken *)
PROCEDURE MakePerlFileTestbToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestbToken := t;
  t.name := T.S("-b");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-b"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestbToken;

(* PerlFileTestcToken *)
PROCEDURE MakePerlFileTestcToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestcToken := t;
  t.name := T.S("-c");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-c"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestcToken;

(* PerlFileTesttToken *)
PROCEDURE MakePerlFileTesttToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTesttToken := t;
  t.name := T.S("-t");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-t"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTesttToken;

(* PerlFileTestuToken *)
PROCEDURE MakePerlFileTestuToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestuToken := t;
  t.name := T.S("-u");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-u"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestuToken;

(* PerlFileTestgToken *)
PROCEDURE MakePerlFileTestgToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestgToken := t;
  t.name := T.S("-g");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-g"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestgToken;

(* PerlFileTestkToken *)
PROCEDURE MakePerlFileTestkToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestkToken := t;
  t.name := T.S("-k");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-k"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestkToken;

(* PerlFileTestTToken *)
PROCEDURE MakePerlFileTestTToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestTToken := t;
  t.name := T.S("-T");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-T"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestTToken;

(* PerlFileTestBToken *)
PROCEDURE MakePerlFileTestBToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestBToken := t;
  t.name := T.S("-B");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-B"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestBToken;

(* PerlFileTestMToken *)
PROCEDURE MakePerlFileTestMToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestMToken := t;
  t.name := T.S("-M");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-M"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestMToken;

(* PerlFileTestAToken *)
PROCEDURE MakePerlFileTestAToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestAToken := t;
  t.name := T.S("-A");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-A"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestAToken;

(* PerlFileTestCToken *)
PROCEDURE MakePerlFileTestCToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PerlFileTestCToken := t;
  t.name := T.S("-C");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PO");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("-C"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(""));
  T.Add(t.ends2, T.S(""));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePerlFileTestCToken;

(* PodVerbatimLineToken *)
PROCEDURE MakePodVerbatimLineToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodVerbatimLineToken := t;
  t.name := T.S("verbatim-para");
  t.printStyle := T.wholeQuoted;
  t.command := T.S("@PV ");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("\011"));
  T.Add(t.starts, T.S(" "));
  t.legal := AllPrintablePlusTab;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodVerbatimLineToken;

(* PodEmptyLineToken *)
PROCEDURE MakePodEmptyLineToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodEmptyLineToken := t;
  t.name := T.S("pod-empty-line");
  t.printStyle := T.commandOnly;
  t.command := T.S("@PPG\012");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("\012"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodEmptyLineToken;

(* PodIgnoreToken *)
PROCEDURE MakePodIgnoreToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodIgnoreToken := t;
  t.name := T.S("pod-cut");
  t.printStyle := T.commandOnly;
  t.command := T.S("");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=pod"));
  T.Add(t.starts, T.S("=cut"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakePodIgnoreToken;

(* PodHeading1Token *)
PROCEDURE MakePodHeading1Token;
  VAR t: T.Token;
BEGIN
  NEW(t); PodHeading1Token := t;
  t.name := T.S("=head1");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@PHA");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=head1"));
  T.Add(t.starts, T.S("head1"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("\012"));
  T.Add(t.ends2, T.S("\012"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("\012\012");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodHeading1Token;

(* PodHeading2Token *)
PROCEDURE MakePodHeading2Token;
  VAR t: T.Token;
BEGIN
  NEW(t); PodHeading2Token := t;
  t.name := T.S("=head2");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@PHB");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=head2"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("\012"));
  T.Add(t.ends2, T.S("\012"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("\012\012");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodHeading2Token;

(* PodHeading3Token *)
PROCEDURE MakePodHeading3Token;
  VAR t: T.Token;
BEGIN
  NEW(t); PodHeading3Token := t;
  t.name := T.S("=head3");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@PHC");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=head3"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("\012"));
  T.Add(t.ends2, T.S("\012"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("\012\012");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodHeading3Token;

(* PodOverToken *)
PROCEDURE MakePodOverToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodOverToken := t;
  t.name := T.S("=over");
  t.printStyle := T.nodelimsUnquoted;
  t.command := T.S("@RawTaggedList gap{@PLG}indent{@PLI}rightindent{@PLRI}labelwidth{@PLLW ");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("} // {");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=over"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakePodOverToken;

(* PodItemToken *)
PROCEDURE MakePodItemToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodItemToken := t;
  t.name := T.S("=item");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@Null //}\012@DTI {@PLL");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("} {");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=item"));
  T.Add(t.starts2, T.S(" "));
  T.Add(t.starts2, T.S("\011"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("\012\012"));
  T.Add(t.ends2, T.S("\012\012"));
  t.legal := AllPrintableTabNL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodItemToken;

(* PodBackToken *)
PROCEDURE MakePodBackToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodBackToken := t;
  t.name := T.S("=back");
  t.printStyle := T.commandOnly;
  t.command := T.S("@Null // }\012@EndList\012");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=back"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakePodBackToken;

(* PodItemBullet *)
PROCEDURE MakePodItemBullet;
  VAR t: T.Token;
BEGIN
  NEW(t); PodItemBullet := t;
  t.name := T.S("=item");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@Null //}\012@TI {@PLL {*");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("}} {");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=item"));
  T.Add(t.starts, T.S("=item "));
  T.Add(t.starts, T.S("=item\011"));
  T.Add(t.starts, T.S("=item  "));
  T.Add(t.starts, T.S("=item \011"));
  T.Add(t.starts, T.S("=item\011 "));
  T.Add(t.starts, T.S("=item\011\011"));
  T.Add(t.starts2, T.S("*"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("\012\012"));
  T.Add(t.ends2, T.S("\012\012"));
  t.legal := AllPrintableTabNL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodItemBullet;

(* PodItem0 *)
PROCEDURE MakePodItem0;
  VAR t: T.Token;
BEGIN
  NEW(t); PodItem0 := t;
  t.name := T.S("=item");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@Null //}\012@TI {@PLL {0");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("}} {");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=item"));
  T.Add(t.starts, T.S("=item "));
  T.Add(t.starts, T.S("=item\011"));
  T.Add(t.starts, T.S("=item  "));
  T.Add(t.starts, T.S("=item \011"));
  T.Add(t.starts, T.S("=item\011 "));
  T.Add(t.starts, T.S("=item\011\011"));
  T.Add(t.starts2, T.S("0"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("\012\012"));
  T.Add(t.ends2, T.S("\012\012"));
  t.legal := AllPrintableTabNL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodItem0;

(* PodItem1 *)
PROCEDURE MakePodItem1;
  VAR t: T.Token;
BEGIN
  NEW(t); PodItem1 := t;
  t.name := T.S("=item");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@Null //}\012@TI {@PLL {1");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("}} {");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=item"));
  T.Add(t.starts, T.S("=item "));
  T.Add(t.starts, T.S("=item\011"));
  T.Add(t.starts, T.S("=item  "));
  T.Add(t.starts, T.S("=item \011"));
  T.Add(t.starts, T.S("=item\011 "));
  T.Add(t.starts, T.S("=item\011\011"));
  T.Add(t.starts2, T.S("1"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("\012\012"));
  T.Add(t.ends2, T.S("\012\012"));
  t.legal := AllPrintableTabNL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodItem1;

(* PodItem2 *)
PROCEDURE MakePodItem2;
  VAR t: T.Token;
BEGIN
  NEW(t); PodItem2 := t;
  t.name := T.S("=item");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@Null //}\012@TI {@PLL {2");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("}} {");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=item"));
  T.Add(t.starts, T.S("=item "));
  T.Add(t.starts, T.S("=item\011"));
  T.Add(t.starts, T.S("=item  "));
  T.Add(t.starts, T.S("=item \011"));
  T.Add(t.starts, T.S("=item\011 "));
  T.Add(t.starts, T.S("=item\011\011"));
  T.Add(t.starts2, T.S("2"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("\012\012"));
  T.Add(t.ends2, T.S("\012\012"));
  t.legal := AllPrintableTabNL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodItem2;

(* PodItem3 *)
PROCEDURE MakePodItem3;
  VAR t: T.Token;
BEGIN
  NEW(t); PodItem3 := t;
  t.name := T.S("=item");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@Null //}\012@TI {@PLL {3");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("}} {");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=item"));
  T.Add(t.starts, T.S("=item "));
  T.Add(t.starts, T.S("=item\011"));
  T.Add(t.starts, T.S("=item  "));
  T.Add(t.starts, T.S("=item \011"));
  T.Add(t.starts, T.S("=item\011 "));
  T.Add(t.starts, T.S("=item\011\011"));
  T.Add(t.starts2, T.S("3"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("\012\012"));
  T.Add(t.ends2, T.S("\012\012"));
  t.legal := AllPrintableTabNL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodItem3;

(* PodItem4 *)
PROCEDURE MakePodItem4;
  VAR t: T.Token;
BEGIN
  NEW(t); PodItem4 := t;
  t.name := T.S("=item");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@Null //}\012@TI {@PLL {4");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("}} {");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=item"));
  T.Add(t.starts, T.S("=item "));
  T.Add(t.starts, T.S("=item\011"));
  T.Add(t.starts, T.S("=item  "));
  T.Add(t.starts, T.S("=item \011"));
  T.Add(t.starts, T.S("=item\011 "));
  T.Add(t.starts, T.S("=item\011\011"));
  T.Add(t.starts2, T.S("4"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("\012\012"));
  T.Add(t.ends2, T.S("\012\012"));
  t.legal := AllPrintableTabNL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodItem4;

(* PodItem5 *)
PROCEDURE MakePodItem5;
  VAR t: T.Token;
BEGIN
  NEW(t); PodItem5 := t;
  t.name := T.S("=item");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@Null //}\012@TI {@PLL {5");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("}} {");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=item"));
  T.Add(t.starts, T.S("=item "));
  T.Add(t.starts, T.S("=item\011"));
  T.Add(t.starts, T.S("=item  "));
  T.Add(t.starts, T.S("=item \011"));
  T.Add(t.starts, T.S("=item\011 "));
  T.Add(t.starts, T.S("=item\011\011"));
  T.Add(t.starts2, T.S("5"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("\012\012"));
  T.Add(t.ends2, T.S("\012\012"));
  t.legal := AllPrintableTabNL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodItem5;

(* PodItem6 *)
PROCEDURE MakePodItem6;
  VAR t: T.Token;
BEGIN
  NEW(t); PodItem6 := t;
  t.name := T.S("=item");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@Null //}\012@TI {@PLL {6");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("}} {");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=item"));
  T.Add(t.starts, T.S("=item "));
  T.Add(t.starts, T.S("=item\011"));
  T.Add(t.starts, T.S("=item  "));
  T.Add(t.starts, T.S("=item \011"));
  T.Add(t.starts, T.S("=item\011 "));
  T.Add(t.starts, T.S("=item\011\011"));
  T.Add(t.starts2, T.S("6"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("\012\012"));
  T.Add(t.ends2, T.S("\012\012"));
  t.legal := AllPrintableTabNL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodItem6;

(* PodItem7 *)
PROCEDURE MakePodItem7;
  VAR t: T.Token;
BEGIN
  NEW(t); PodItem7 := t;
  t.name := T.S("=item");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@Null //}\012@TI {@PLL {7");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("}} {");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=item"));
  T.Add(t.starts, T.S("=item "));
  T.Add(t.starts, T.S("=item\011"));
  T.Add(t.starts, T.S("=item  "));
  T.Add(t.starts, T.S("=item \011"));
  T.Add(t.starts, T.S("=item\011 "));
  T.Add(t.starts, T.S("=item\011\011"));
  T.Add(t.starts2, T.S("7"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("\012\012"));
  T.Add(t.ends2, T.S("\012\012"));
  t.legal := AllPrintableTabNL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodItem7;

(* PodItem8 *)
PROCEDURE MakePodItem8;
  VAR t: T.Token;
BEGIN
  NEW(t); PodItem8 := t;
  t.name := T.S("=item");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@Null //}\012@TI {@PLL {8");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("}} {");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=item"));
  T.Add(t.starts, T.S("=item "));
  T.Add(t.starts, T.S("=item\011"));
  T.Add(t.starts, T.S("=item  "));
  T.Add(t.starts, T.S("=item \011"));
  T.Add(t.starts, T.S("=item\011 "));
  T.Add(t.starts, T.S("=item\011\011"));
  T.Add(t.starts2, T.S("8"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("\012\012"));
  T.Add(t.ends2, T.S("\012\012"));
  t.legal := AllPrintableTabNL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodItem8;

(* PodItem9 *)
PROCEDURE MakePodItem9;
  VAR t: T.Token;
BEGIN
  NEW(t); PodItem9 := t;
  t.name := T.S("=item");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@Null //}\012@TI {@PLL {9");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("}} {");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=item"));
  T.Add(t.starts, T.S("=item "));
  T.Add(t.starts, T.S("=item\011"));
  T.Add(t.starts, T.S("=item  "));
  T.Add(t.starts, T.S("=item \011"));
  T.Add(t.starts, T.S("=item\011 "));
  T.Add(t.starts, T.S("=item\011\011"));
  T.Add(t.starts2, T.S("9"));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S("\012\012"));
  T.Add(t.ends2, T.S("\012\012"));
  t.legal := AllPrintableTabNL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodItem9;

(* PodForToken *)
PROCEDURE MakePodForToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodForToken := t;
  t.name := T.S("=for");
  t.printStyle := T.commandOnly;
  t.command := T.S("");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=for"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("\012");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakePodForToken;

(* PodBeginToken *)
PROCEDURE MakePodBeginToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodBeginToken := t;
  t.name := T.S("=begin");
  t.printStyle := T.commandOnly;
  t.command := T.S("");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=begin"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("=end");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakePodBeginToken;

(* PodBeginLoutToken *)
PROCEDURE MakePodBeginLoutToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodBeginLoutToken := t;
  t.name := T.S("=begin lout");
  t.printStyle := T.nodelimsUnquoted;
  t.command := T.S("");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := TRUE;
  T.Add(t.starts, T.S("=begin lout"));
  T.Add(t.starts, T.S("=begin Lout"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("=end");
  t.endStartLineOnly := TRUE;
  t.wantTwoEnds := FALSE
END MakePodBeginLoutToken;

(* PodItalicToken *)
PROCEDURE MakePodItalicToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodItalicToken := t;
  t.name := T.S("I");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@PFI");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("I"));
  T.Add(t.starts2, T.S("<"));
  T.Add(t.starts2, T.S("<< "));
  T.Add(t.starts2, T.S("<<< "));
  T.Add(t.starts2, T.S("<<<< "));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(">"));
  T.Add(t.ends2, T.S(" >>"));
  T.Add(t.ends2, T.S(" >>>"));
  T.Add(t.ends2, T.S(" >>>>"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodItalicToken;

(* PodBoldToken *)
PROCEDURE MakePodBoldToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodBoldToken := t;
  t.name := T.S("B");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@PFB");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("B"));
  T.Add(t.starts2, T.S("<"));
  T.Add(t.starts2, T.S("<< "));
  T.Add(t.starts2, T.S("<<< "));
  T.Add(t.starts2, T.S("<<<< "));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(">"));
  T.Add(t.ends2, T.S(" >>"));
  T.Add(t.ends2, T.S(" >>>"));
  T.Add(t.ends2, T.S(" >>>>"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodBoldToken;

(* PodNoBreakToken *)
PROCEDURE MakePodNoBreakToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodNoBreakToken := t;
  t.name := T.S("S");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@OneCol");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("S"));
  T.Add(t.starts2, T.S("<"));
  T.Add(t.starts2, T.S("<< "));
  T.Add(t.starts2, T.S("<<< "));
  T.Add(t.starts2, T.S("<<<< "));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(">"));
  T.Add(t.ends2, T.S(" >>"));
  T.Add(t.ends2, T.S(" >>>"));
  T.Add(t.ends2, T.S(" >>>>"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodNoBreakToken;

(* PodCodeToken *)
PROCEDURE MakePodCodeToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodCodeToken := t;
  t.name := T.S("C");
  t.printStyle := T.nodelimsInner;
  t.command := T.S("@PFC");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("C"));
  T.Add(t.starts2, T.S("<"));
  T.Add(t.starts2, T.S("<< "));
  T.Add(t.starts2, T.S("<<< "));
  T.Add(t.starts2, T.S("<<<< "));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(">"));
  T.Add(t.ends2, T.S(" >>"));
  T.Add(t.ends2, T.S(" >>>"));
  T.Add(t.ends2, T.S(" >>>>"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodCodeToken;

(* PodFileToken *)
PROCEDURE MakePodFileToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodFileToken := t;
  t.name := T.S("F");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PFF");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("F"));
  T.Add(t.starts2, T.S("<"));
  T.Add(t.starts2, T.S("<< "));
  T.Add(t.starts2, T.S("<<< "));
  T.Add(t.starts2, T.S("<<<< "));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(">"));
  T.Add(t.ends2, T.S(" >>"));
  T.Add(t.ends2, T.S(" >>>"));
  T.Add(t.ends2, T.S(" >>>>"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodFileToken;

(* PodLinkToken *)
PROCEDURE MakePodLinkToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodLinkToken := t;
  t.name := T.S("L");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PFL");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("L"));
  T.Add(t.starts2, T.S("<"));
  T.Add(t.starts2, T.S("<< "));
  T.Add(t.starts2, T.S("<<< "));
  T.Add(t.starts2, T.S("<<<< "));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(">"));
  T.Add(t.ends2, T.S(" >>"));
  T.Add(t.ends2, T.S(" >>>"));
  T.Add(t.ends2, T.S(" >>>>"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodLinkToken;

(* PodIndexToken *)
PROCEDURE MakePodIndexToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodIndexToken := t;
  t.name := T.S("X");
  t.printStyle := T.nodelimsQuoted;
  t.command := T.S("@PFX");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("X"));
  T.Add(t.starts2, T.S("<"));
  T.Add(t.starts2, T.S("<< "));
  T.Add(t.starts2, T.S("<<< "));
  T.Add(t.starts2, T.S("<<<< "));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(">"));
  T.Add(t.ends2, T.S(" >>"));
  T.Add(t.ends2, T.S(" >>>"));
  T.Add(t.ends2, T.S(" >>>>"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodIndexToken;

(* PodZeroToken *)
PROCEDURE MakePodZeroToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodZeroToken := t;
  t.name := T.S("Z");
  t.printStyle := T.commandOnly;
  t.command := T.S("");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("Z"));
  T.Add(t.starts2, T.S("<"));
  T.Add(t.starts2, T.S("<< "));
  T.Add(t.starts2, T.S("<<< "));
  T.Add(t.starts2, T.S("<<<< "));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.brackets2, T.S(""));
  T.Add(t.ends2, T.S(">"));
  T.Add(t.ends2, T.S(" >>"));
  T.Add(t.ends2, T.S(" >>>"));
  T.Add(t.ends2, T.S(" >>>>"));
  t.legal := NIL;
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodZeroToken;

(* PodNumCharToken *)
PROCEDURE MakePodNumCharToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodNumCharToken := t;
  t.name := T.S("E<>");
  t.printStyle := T.nodelimsUnquoted;
  t.command := T.S("\042\134");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("\042");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<"));
  t.legal := T.S("0123456789");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S(">");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodNumCharToken;

(* PodLessThanToken *)
PROCEDURE MakePodLessThanToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodLessThanToken := t;
  t.name := T.S("E<lt>");
  t.printStyle := T.commandOnly;
  t.command := T.S("<");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<lt>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodLessThanToken;

(* PodGreaterThanToken *)
PROCEDURE MakePodGreaterThanToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodGreaterThanToken := t;
  t.name := T.S("E<gt>");
  t.printStyle := T.commandOnly;
  t.command := T.S(">");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<gt>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodGreaterThanToken;

(* PodSlashToken *)
PROCEDURE MakePodSlashToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodSlashToken := t;
  t.name := T.S("E<sol>");
  t.printStyle := T.commandOnly;
  t.command := T.S("/");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<sol>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodSlashToken;

(* PodVerbarToken *)
PROCEDURE MakePodVerbarToken;
  VAR t: T.Token;
BEGIN
  NEW(t); PodVerbarToken := t;
  t.name := T.S("E<verbar>");
  t.printStyle := T.commandOnly;
  t.command := T.S("|");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<verbar>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePodVerbarToken;

(* PE00 *)
PROCEDURE MakePE00;
  VAR t: T.Token;
BEGIN
  NEW(t); PE00 := t;
  t.name := T.S("E<amp>");
  t.printStyle := T.commandOnly;
  t.command := T.S("&");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<amp>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE00;

(* PE03 *)
PROCEDURE MakePE03;
  VAR t: T.Token;
BEGIN
  NEW(t); PE03 := t;
  t.name := T.S("E<quot>");
  t.printStyle := T.commandOnly;
  t.command := T.S("\042\134\042\042");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<quot>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE03;

(* PE04 *)
PROCEDURE MakePE04;
  VAR t: T.Token;
BEGIN
  NEW(t); PE04 := t;
  t.name := T.S("E<AElig>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char AE}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<AElig>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE04;

(* PE05 *)
PROCEDURE MakePE05;
  VAR t: T.Token;
BEGIN
  NEW(t); PE05 := t;
  t.name := T.S("E<Aacute>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Aacute}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Aacute>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE05;

(* PE06 *)
PROCEDURE MakePE06;
  VAR t: T.Token;
BEGIN
  NEW(t); PE06 := t;
  t.name := T.S("E<Acirc>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Acircumflex}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Acirc>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE06;

(* PE07 *)
PROCEDURE MakePE07;
  VAR t: T.Token;
BEGIN
  NEW(t); PE07 := t;
  t.name := T.S("E<Agrave>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Agrave}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Agrave>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE07;

(* PE08 *)
PROCEDURE MakePE08;
  VAR t: T.Token;
BEGIN
  NEW(t); PE08 := t;
  t.name := T.S("E<Aring>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Aring}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Aring>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE08;

(* PE09 *)
PROCEDURE MakePE09;
  VAR t: T.Token;
BEGIN
  NEW(t); PE09 := t;
  t.name := T.S("E<Atilde>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Atilde}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Atilde>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE09;

(* PE10 *)
PROCEDURE MakePE10;
  VAR t: T.Token;
BEGIN
  NEW(t); PE10 := t;
  t.name := T.S("E<Auml>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Adieresis}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Auml>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE10;

(* PE11 *)
PROCEDURE MakePE11;
  VAR t: T.Token;
BEGIN
  NEW(t); PE11 := t;
  t.name := T.S("E<Ccedil>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Ccedilla}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Ccedil>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE11;

(* PE12 *)
PROCEDURE MakePE12;
  VAR t: T.Token;
BEGIN
  NEW(t); PE12 := t;
  t.name := T.S("E<ETH>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Eth}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<ETH>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE12;

(* PE13 *)
PROCEDURE MakePE13;
  VAR t: T.Token;
BEGIN
  NEW(t); PE13 := t;
  t.name := T.S("E<Eacute>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Eacute}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Eacute>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE13;

(* PE14 *)
PROCEDURE MakePE14;
  VAR t: T.Token;
BEGIN
  NEW(t); PE14 := t;
  t.name := T.S("E<Ecirc>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Ecircumflex}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Ecirc>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE14;

(* PE15 *)
PROCEDURE MakePE15;
  VAR t: T.Token;
BEGIN
  NEW(t); PE15 := t;
  t.name := T.S("E<Egrave>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Egrave}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Egrave>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE15;

(* PE16 *)
PROCEDURE MakePE16;
  VAR t: T.Token;
BEGIN
  NEW(t); PE16 := t;
  t.name := T.S("E<Euml>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Edieresis}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Euml>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE16;

(* PE17 *)
PROCEDURE MakePE17;
  VAR t: T.Token;
BEGIN
  NEW(t); PE17 := t;
  t.name := T.S("E<Iacute>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Iacute}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Iacute>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE17;

(* PE18 *)
PROCEDURE MakePE18;
  VAR t: T.Token;
BEGIN
  NEW(t); PE18 := t;
  t.name := T.S("E<Icirc>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Icircumflex}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Icirc>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE18;

(* PE19 *)
PROCEDURE MakePE19;
  VAR t: T.Token;
BEGIN
  NEW(t); PE19 := t;
  t.name := T.S("E<Igrave>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Igrave}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Igrave>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE19;

(* PE20 *)
PROCEDURE MakePE20;
  VAR t: T.Token;
BEGIN
  NEW(t); PE20 := t;
  t.name := T.S("E<Iuml>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Idieresis}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Iuml>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE20;

(* PE21 *)
PROCEDURE MakePE21;
  VAR t: T.Token;
BEGIN
  NEW(t); PE21 := t;
  t.name := T.S("E<Ntilde>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Ntilde}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Ntilde>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE21;

(* PE22 *)
PROCEDURE MakePE22;
  VAR t: T.Token;
BEGIN
  NEW(t); PE22 := t;
  t.name := T.S("E<Oacute>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Oacute}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Oacute>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE22;

(* PE23 *)
PROCEDURE MakePE23;
  VAR t: T.Token;
BEGIN
  NEW(t); PE23 := t;
  t.name := T.S("E<Ocirc>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Ocircumflex}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Ocirc>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE23;

(* PE24 *)
PROCEDURE MakePE24;
  VAR t: T.Token;
BEGIN
  NEW(t); PE24 := t;
  t.name := T.S("E<Ograve>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Ograve}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Ograve>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE24;

(* PE25 *)
PROCEDURE MakePE25;
  VAR t: T.Token;
BEGIN
  NEW(t); PE25 := t;
  t.name := T.S("E<Oslash>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Oslash}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Oslash>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE25;

(* PE26 *)
PROCEDURE MakePE26;
  VAR t: T.Token;
BEGIN
  NEW(t); PE26 := t;
  t.name := T.S("E<Otilde>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Otilde}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Otilde>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE26;

(* PE27 *)
PROCEDURE MakePE27;
  VAR t: T.Token;
BEGIN
  NEW(t); PE27 := t;
  t.name := T.S("E<Ouml>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Odieresis}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Ouml>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE27;

(* PE28 *)
PROCEDURE MakePE28;
  VAR t: T.Token;
BEGIN
  NEW(t); PE28 := t;
  t.name := T.S("E<THORN>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Thorn}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<THORN>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE28;

(* PE29 *)
PROCEDURE MakePE29;
  VAR t: T.Token;
BEGIN
  NEW(t); PE29 := t;
  t.name := T.S("E<Uacute>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Uacute}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Uacute>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE29;

(* PE30 *)
PROCEDURE MakePE30;
  VAR t: T.Token;
BEGIN
  NEW(t); PE30 := t;
  t.name := T.S("E<Ucirc>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Ucircumflex}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Ucirc>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE30;

(* PE31 *)
PROCEDURE MakePE31;
  VAR t: T.Token;
BEGIN
  NEW(t); PE31 := t;
  t.name := T.S("E<Ugrave>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Ugrave}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Ugrave>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE31;

(* PE32 *)
PROCEDURE MakePE32;
  VAR t: T.Token;
BEGIN
  NEW(t); PE32 := t;
  t.name := T.S("E<Uuml>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Udieresis}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Uuml>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE32;

(* PE33 *)
PROCEDURE MakePE33;
  VAR t: T.Token;
BEGIN
  NEW(t); PE33 := t;
  t.name := T.S("E<Yacute>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char Yacute}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<Yacute>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE33;

(* PE34 *)
PROCEDURE MakePE34;
  VAR t: T.Token;
BEGIN
  NEW(t); PE34 := t;
  t.name := T.S("E<aacute>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char aacute}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<aacute>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE34;

(* PE35 *)
PROCEDURE MakePE35;
  VAR t: T.Token;
BEGIN
  NEW(t); PE35 := t;
  t.name := T.S("E<acirc>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char acircumflex}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<acirc>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE35;

(* PE36 *)
PROCEDURE MakePE36;
  VAR t: T.Token;
BEGIN
  NEW(t); PE36 := t;
  t.name := T.S("E<aelig>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char ae}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<aelig>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE36;

(* PE37 *)
PROCEDURE MakePE37;
  VAR t: T.Token;
BEGIN
  NEW(t); PE37 := t;
  t.name := T.S("E<agrave>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char agrave}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<agrave>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE37;

(* PE38 *)
PROCEDURE MakePE38;
  VAR t: T.Token;
BEGIN
  NEW(t); PE38 := t;
  t.name := T.S("E<aring>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char aring}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<aring>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE38;

(* PE39 *)
PROCEDURE MakePE39;
  VAR t: T.Token;
BEGIN
  NEW(t); PE39 := t;
  t.name := T.S("E<atilde>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char atilde}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<atilde>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE39;

(* PE40 *)
PROCEDURE MakePE40;
  VAR t: T.Token;
BEGIN
  NEW(t); PE40 := t;
  t.name := T.S("E<auml>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char adieresis}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<auml>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE40;

(* PE41 *)
PROCEDURE MakePE41;
  VAR t: T.Token;
BEGIN
  NEW(t); PE41 := t;
  t.name := T.S("E<ccedil>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char ccedilla}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<ccedil>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE41;

(* PE42 *)
PROCEDURE MakePE42;
  VAR t: T.Token;
BEGIN
  NEW(t); PE42 := t;
  t.name := T.S("E<eacute>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char eacute}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<eacute>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE42;

(* PE43 *)
PROCEDURE MakePE43;
  VAR t: T.Token;
BEGIN
  NEW(t); PE43 := t;
  t.name := T.S("E<ecirc>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char ecircumflex}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<ecirc>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE43;

(* PE44 *)
PROCEDURE MakePE44;
  VAR t: T.Token;
BEGIN
  NEW(t); PE44 := t;
  t.name := T.S("E<egrave>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char egrave}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<egrave>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE44;

(* PE45 *)
PROCEDURE MakePE45;
  VAR t: T.Token;
BEGIN
  NEW(t); PE45 := t;
  t.name := T.S("E<eth>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char eth}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<eth>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE45;

(* PE46 *)
PROCEDURE MakePE46;
  VAR t: T.Token;
BEGIN
  NEW(t); PE46 := t;
  t.name := T.S("E<euml>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char edieresis}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<euml>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE46;

(* PE47 *)
PROCEDURE MakePE47;
  VAR t: T.Token;
BEGIN
  NEW(t); PE47 := t;
  t.name := T.S("E<iacute>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char iacute}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<iacute>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE47;

(* PE48 *)
PROCEDURE MakePE48;
  VAR t: T.Token;
BEGIN
  NEW(t); PE48 := t;
  t.name := T.S("E<icirc>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char icircumflex}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<icirc>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE48;

(* PE49 *)
PROCEDURE MakePE49;
  VAR t: T.Token;
BEGIN
  NEW(t); PE49 := t;
  t.name := T.S("E<igrave>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char igrave}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<igrave>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE49;

(* PE50 *)
PROCEDURE MakePE50;
  VAR t: T.Token;
BEGIN
  NEW(t); PE50 := t;
  t.name := T.S("E<iuml>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char idieresis}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<iuml>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE50;

(* PE51 *)
PROCEDURE MakePE51;
  VAR t: T.Token;
BEGIN
  NEW(t); PE51 := t;
  t.name := T.S("E<ntilde>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char ntilde}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<ntilde>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE51;

(* PE52 *)
PROCEDURE MakePE52;
  VAR t: T.Token;
BEGIN
  NEW(t); PE52 := t;
  t.name := T.S("E<oacute>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char oacute}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<oacute>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE52;

(* PE53 *)
PROCEDURE MakePE53;
  VAR t: T.Token;
BEGIN
  NEW(t); PE53 := t;
  t.name := T.S("E<ocirc>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char ocircumflex}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<ocirc>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE53;

(* PE54 *)
PROCEDURE MakePE54;
  VAR t: T.Token;
BEGIN
  NEW(t); PE54 := t;
  t.name := T.S("E<ograve>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char ograve}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<ograve>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE54;

(* PE55 *)
PROCEDURE MakePE55;
  VAR t: T.Token;
BEGIN
  NEW(t); PE55 := t;
  t.name := T.S("E<oslash>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char oslash}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<oslash>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE55;

(* PE56 *)
PROCEDURE MakePE56;
  VAR t: T.Token;
BEGIN
  NEW(t); PE56 := t;
  t.name := T.S("E<otilde>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char otilde}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<otilde>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE56;

(* PE57 *)
PROCEDURE MakePE57;
  VAR t: T.Token;
BEGIN
  NEW(t); PE57 := t;
  t.name := T.S("E<ouml>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char odieresis}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<ouml>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE57;

(* PE58 *)
PROCEDURE MakePE58;
  VAR t: T.Token;
BEGIN
  NEW(t); PE58 := t;
  t.name := T.S("E<szlig>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char germandbls}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<szlig>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE58;

(* PE59 *)
PROCEDURE MakePE59;
  VAR t: T.Token;
BEGIN
  NEW(t); PE59 := t;
  t.name := T.S("E<thorn>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char thorn}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<thorn>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE59;

(* PE60 *)
PROCEDURE MakePE60;
  VAR t: T.Token;
BEGIN
  NEW(t); PE60 := t;
  t.name := T.S("E<uacute>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char uacute}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<uacute>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE60;

(* PE61 *)
PROCEDURE MakePE61;
  VAR t: T.Token;
BEGIN
  NEW(t); PE61 := t;
  t.name := T.S("E<ucirc>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char ucircumflex}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<ucirc>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE61;

(* PE62 *)
PROCEDURE MakePE62;
  VAR t: T.Token;
BEGIN
  NEW(t); PE62 := t;
  t.name := T.S("E<ugrave>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char ugrave}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<ugrave>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE62;

(* PE63 *)
PROCEDURE MakePE63;
  VAR t: T.Token;
BEGIN
  NEW(t); PE63 := t;
  t.name := T.S("E<uuml>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char udieresis}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<uuml>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE63;

(* PE64 *)
PROCEDURE MakePE64;
  VAR t: T.Token;
BEGIN
  NEW(t); PE64 := t;
  t.name := T.S("E<yacute>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char yacute}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<yacute>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE64;

(* PE65 *)
PROCEDURE MakePE65;
  VAR t: T.Token;
BEGIN
  NEW(t); PE65 := t;
  t.name := T.S("E<yuml>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char ydieresis}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<yuml>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE65;

(* PE66 *)
PROCEDURE MakePE66;
  VAR t: T.Token;
BEGIN
  NEW(t); PE66 := t;
  t.name := T.S("E<copy>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@CopyRight}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<copy>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE66;

(* PE67 *)
PROCEDURE MakePE67;
  VAR t: T.Token;
BEGIN
  NEW(t); PE67 := t;
  t.name := T.S("E<reg>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Register}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<reg>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE67;

(* PE68 *)
PROCEDURE MakePE68;
  VAR t: T.Token;
BEGIN
  NEW(t); PE68 := t;
  t.name := T.S("E<nbsp>");
  t.printStyle := T.commandOnly;
  t.command := T.S("~");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<nbsp>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE68;

(* PE69 *)
PROCEDURE MakePE69;
  VAR t: T.Token;
BEGIN
  NEW(t); PE69 := t;
  t.name := T.S("E<iexcl>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char exclamdown}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<iexcl>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE69;

(* PE70 *)
PROCEDURE MakePE70;
  VAR t: T.Token;
BEGIN
  NEW(t); PE70 := t;
  t.name := T.S("E<cent>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char cent}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<cent>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE70;

(* PE71 *)
PROCEDURE MakePE71;
  VAR t: T.Token;
BEGIN
  NEW(t); PE71 := t;
  t.name := T.S("E<pound>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Sterling}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<pound>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE71;

(* PE72 *)
PROCEDURE MakePE72;
  VAR t: T.Token;
BEGIN
  NEW(t); PE72 := t;
  t.name := T.S("E<curren>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char currency}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<curren>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE72;

(* PE73 *)
PROCEDURE MakePE73;
  VAR t: T.Token;
BEGIN
  NEW(t); PE73 := t;
  t.name := T.S("E<yen>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Yen}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<yen>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE73;

(* PE74 *)
PROCEDURE MakePE74;
  VAR t: T.Token;
BEGIN
  NEW(t); PE74 := t;
  t.name := T.S("E<brvbar>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char bar}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<brvbar>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE74;

(* PE75 *)
PROCEDURE MakePE75;
  VAR t: T.Token;
BEGIN
  NEW(t); PE75 := t;
  t.name := T.S("E<sect>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@SectSym}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<sect>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE75;

(* PE76 *)
PROCEDURE MakePE76;
  VAR t: T.Token;
BEGIN
  NEW(t); PE76 := t;
  t.name := T.S("E<uml>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char dieresis}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<uml>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE76;

(* PE77 *)
PROCEDURE MakePE77;
  VAR t: T.Token;
BEGIN
  NEW(t); PE77 := t;
  t.name := T.S("E<ordf>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char ordfeminine}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<ordf>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE77;

(* PE78 *)
PROCEDURE MakePE78;
  VAR t: T.Token;
BEGIN
  NEW(t); PE78 := t;
  t.name := T.S("E<laquo>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char guillemotleft}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<laquo>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE78;

(* PE79 *)
PROCEDURE MakePE79;
  VAR t: T.Token;
BEGIN
  NEW(t); PE79 := t;
  t.name := T.S("E<not>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char logicalnot}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<not>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE79;

(* PE80 *)
PROCEDURE MakePE80;
  VAR t: T.Token;
BEGIN
  NEW(t); PE80 := t;
  t.name := T.S("E<shy>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char hyphen}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<shy>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE80;

(* PE81 *)
PROCEDURE MakePE81;
  VAR t: T.Token;
BEGIN
  NEW(t); PE81 := t;
  t.name := T.S("E<macr>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char macron}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<macr>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE81;

(* PE82 *)
PROCEDURE MakePE82;
  VAR t: T.Token;
BEGIN
  NEW(t); PE82 := t;
  t.name := T.S("E<deg>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char degree}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<deg>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE82;

(* PE83 *)
PROCEDURE MakePE83;
  VAR t: T.Token;
BEGIN
  NEW(t); PE83 := t;
  t.name := T.S("E<plusmn>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char plusminus}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<plusmn>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE83;

(* PE84 *)
PROCEDURE MakePE84;
  VAR t: T.Token;
BEGIN
  NEW(t); PE84 := t;
  t.name := T.S("E<sup1>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char onesuperior}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<sup1>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE84;

(* PE85 *)
PROCEDURE MakePE85;
  VAR t: T.Token;
BEGIN
  NEW(t); PE85 := t;
  t.name := T.S("E<sup2>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char twosuperior}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<sup2>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE85;

(* PE86 *)
PROCEDURE MakePE86;
  VAR t: T.Token;
BEGIN
  NEW(t); PE86 := t;
  t.name := T.S("E<sup3>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char threesuperior}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<sup3>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE86;

(* PE87 *)
PROCEDURE MakePE87;
  VAR t: T.Token;
BEGIN
  NEW(t); PE87 := t;
  t.name := T.S("E<acute>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char acute}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<acute>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE87;

(* PE88 *)
PROCEDURE MakePE88;
  VAR t: T.Token;
BEGIN
  NEW(t); PE88 := t;
  t.name := T.S("E<micro>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char mu}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<micro>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE88;

(* PE89 *)
PROCEDURE MakePE89;
  VAR t: T.Token;
BEGIN
  NEW(t); PE89 := t;
  t.name := T.S("E<para>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@ParSym}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<para>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE89;

(* PE90 *)
PROCEDURE MakePE90;
  VAR t: T.Token;
BEGIN
  NEW(t); PE90 := t;
  t.name := T.S("E<middot>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char periodcentered}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<middot>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE90;

(* PE91 *)
PROCEDURE MakePE91;
  VAR t: T.Token;
BEGIN
  NEW(t); PE91 := t;
  t.name := T.S("E<cedil>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char cedilla}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<cedil>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE91;

(* PE92 *)
PROCEDURE MakePE92;
  VAR t: T.Token;
BEGIN
  NEW(t); PE92 := t;
  t.name := T.S("E<ordm>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char ordmasculine}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<ordm>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE92;

(* PE93 *)
PROCEDURE MakePE93;
  VAR t: T.Token;
BEGIN
  NEW(t); PE93 := t;
  t.name := T.S("E<raquo>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char guillemotright}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<raquo>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE93;

(* PE94 *)
PROCEDURE MakePE94;
  VAR t: T.Token;
BEGIN
  NEW(t); PE94 := t;
  t.name := T.S("E<frac14>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char onequarter}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<frac14>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE94;

(* PE95 *)
PROCEDURE MakePE95;
  VAR t: T.Token;
BEGIN
  NEW(t); PE95 := t;
  t.name := T.S("E<frac12>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char onehalf}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<frac12>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE95;

(* PE96 *)
PROCEDURE MakePE96;
  VAR t: T.Token;
BEGIN
  NEW(t); PE96 := t;
  t.name := T.S("E<frac34>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char threequarters}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<frac34>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE96;

(* PE97 *)
PROCEDURE MakePE97;
  VAR t: T.Token;
BEGIN
  NEW(t); PE97 := t;
  t.name := T.S("E<iquest>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Char questiondown}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<iquest>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE97;

(* PE98 *)
PROCEDURE MakePE98;
  VAR t: T.Token;
BEGIN
  NEW(t); PE98 := t;
  t.name := T.S("E<times>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Multiply}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<times>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE98;

(* PE99 *)
PROCEDURE MakePE99;
  VAR t: T.Token;
BEGIN
  NEW(t); PE99 := t;
  t.name := T.S("E<divide>");
  t.printStyle := T.commandOnly;
  t.command := T.S("{@Divide}");
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  t.startLineOnly := FALSE;
  T.Add(t.starts, T.S("E<divide>"));
  t.legal := T.S("");
  t.escape := T.S("");
  t.escapeLegal := T.S("");
  t.innerEscape := T.S("");
  t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S("");
  t.endStartLineOnly := FALSE;
  t.wantTwoEnds := FALSE
END MakePE99;

(* CLanguage *)
PROCEDURE MakeCLanguage(): T.Language;
  VAR l: T.Language;
BEGIN
  NEW(l);
  T.Add(l.names, T.S("C"));
  T.Add(l.names, T.S("c"));
  T.Add(l.names, T.S("C++"));
  T.Add(l.names, T.S("c++"));
  l.setupFile := T.S("cprint");
  l.langSym := T.S("@CP");
  l.noMatch := T.noMatchError;
  T.AddToken(l, CStringToken);
  T.AddToken(l, CCharacterToken);
  T.AddToken(l, IdentifierToken);
  T.AddToken(l, NumberToken);
  T.AddToken(l, CCommentToken);
  T.AddToken(l, CCommentEscapeToken);
  T.AddToken(l, CPPCommentToken);
  T.AddToken(l, CPPCommentEscapeToken);
  T.AddToken(l, HashToken);
  T.AddToken(l, ExclamationToken);
  T.AddToken(l, PercentToken);
  T.AddToken(l, HatToken);
  T.AddToken(l, AmpersandToken);
  T.AddToken(l, StarToken);
  T.AddToken(l, LeftParenToken);
  T.AddToken(l, RightParenToken);
  T.AddToken(l, MinusToken);
  T.AddToken(l, PlusToken);
  T.AddToken(l, EqualToken);
  T.AddToken(l, LeftBraceToken);
  T.AddToken(l, RightBraceToken);
  T.AddToken(l, BarToken);
  T.AddToken(l, CircumToken);
  T.AddToken(l, LeftBracketToken);
  T.AddToken(l, RightBracketToken);
  T.AddToken(l, SemicolonToken);
  T.AddToken(l, ColonToken);
  T.AddToken(l, LessToken);
  T.AddToken(l, GreaterToken);
  T.AddToken(l, QuestionToken);
  T.AddToken(l, CommaToken);
  T.AddToken(l, DotToken);
  T.AddToken(l, SlashToken);
  T.AddToken(l, BackSlashToken);
  T.AddToken(l, ArrowToken);
  T.AddToken(l, LessEqualToken);
  T.AddToken(l, GreaterEqualToken);
  T.AddToken(l, CNotEqualToken);
  T.Add(l.keywords, T.S("asm"));
  T.Add(l.keywords, T.S("auto"));
  T.Add(l.keywords, T.S("break"));
  T.Add(l.keywords, T.S("case"));
  T.Add(l.keywords, T.S("catch"));
  T.Add(l.keywords, T.S("char"));
  T.Add(l.keywords, T.S("class"));
  T.Add(l.keywords, T.S("const"));
  T.Add(l.keywords, T.S("continue"));
  T.Add(l.keywords, T.S("default"));
  T.Add(l.keywords, T.S("delete"));
  T.Add(l.keywords, T.S("do"));
  T.Add(l.keywords, T.S("double"));
  T.Add(l.keywords, T.S("else"));
  T.Add(l.keywords, T.S("enum"));
  T.Add(l.keywords, T.S("extern"));
  T.Add(l.keywords, T.S("float"));
  T.Add(l.keywords, T.S("for"));
  T.Add(l.keywords, T.S("friend"));
  T.Add(l.keywords, T.S("goto"));
  T.Add(l.keywords, T.S("if"));
  T.Add(l.keywords, T.S("inline"));
  T.Add(l.keywords, T.S("int"));
  T.Add(l.keywords, T.S("long"));
  T.Add(l.keywords, T.S("new"));
  T.Add(l.keywords, T.S("operator"));
  T.Add(l.keywords, T.S("private"));
  T.Add(l.keywords, T.S("protected"));
  T.Add(l.keywords, T.S("public"));
  T.Add(l.keywords, T.S("register"));
  T.Add(l.keywords, T.S("return"));
  T.Add(l.keywords, T.S("short"));
  T.Add(l.keywords, T.S("signed"));
  T.Add(l.keywords, T.S("sizeof"));
  T.Add(l.keywords, T.S("static"));
  T.Add(l.keywords, T.S("struct"));
  T.Add(l.keywords, T.S("switch"));
  T.Add(l.keywords, T.S("template"));
  T.Add(l.keywords, T.S("this"));
  T.Add(l.keywords, T.S("throw"));
  T.Add(l.keywords, T.S("try"));
  T.Add(l.keywords, T.S("typedef"));
  T.Add(l.keywords, T.S("union"));
  T.Add(l.keywords, T.S("unsigned"));
  T.Add(l.keywords, T.S("virtual"));
  T.Add(l.keywords, T.S("void"));
  T.Add(l.keywords, T.S("volatile"));
  T.Add(l.keywords, T.S("while"));
  T.Add(l.keywords, T.S("bool"));
  T.Add(l.keywords, T.S("wchar_t"));
  T.Add(l.keywords, T.S("typeid"));
  T.Add(l.keywords, T.S("typename"));
  T.Add(l.keywords, T.S("false"));
  T.Add(l.keywords, T.S("true"));
  T.Add(l.keywords, T.S("const_cast"));
  T.Add(l.keywords, T.S("dynamic_cast"));
  T.Add(l.keywords, T.S("reinterpret_cast"));
  T.Add(l.keywords, T.S("static_cast"));
  T.Add(l.keywords, T.S("namespace"));
  T.Add(l.keywords, T.S("using"));
  T.Add(l.keywords, T.S("and"));
  T.Add(l.keywords, T.S("and_eq"));
  T.Add(l.keywords, T.S("bitand"));
  T.Add(l.keywords, T.S("bitor"));
  T.Add(l.keywords, T.S("compl"));
  T.Add(l.keywords, T.S("not"));
  T.Add(l.keywords, T.S("not_eq"));
  T.Add(l.keywords, T.S("or"));
  T.Add(l.keywords, T.S("or_eq"));
  T.Add(l.keywords, T.S("xor"));
  T.Add(l.keywords, T.S("xor_eq"));
  T.Add(l.keywords, T.S("explicit"));
  T.Add(l.keywords, T.S("export"));
  T.Add(l.keywords, T.S("mutable"));
  RETURN l
END MakeCLanguage;

(* PythonLanguage *)
PROCEDURE MakePythonLanguage(): T.Language;
  VAR l: T.Language;
BEGIN
  NEW(l);
  T.Add(l.names, T.S("Python"));
  T.Add(l.names, T.S("python"));
  l.setupFile := T.S("python");
  l.langSym := T.S("@Python");
  l.noMatch := T.noMatchError;
  T.AddToken(l, BackSlashToken);
  T.AddToken(l, PythonDblStringToken);
  T.AddToken(l, PythonSnglStringToken);
  T.AddToken(l, PythonTriSnglStringToken);
  T.AddToken(l, PythonTriDblStringToken);
  T.AddToken(l, PythonCommentToken);
  T.AddToken(l, PythonCommentEscapeToken);
  T.AddToken(l, IdentifierToken);
  T.AddToken(l, NumberToken);
  T.AddToken(l, PlusToken);
  T.AddToken(l, MinusToken);
  T.AddToken(l, StarToken);
  T.AddToken(l, PythonPowerToken);
  T.AddToken(l, SlashToken);
  T.AddToken(l, PercentToken);
  T.AddToken(l, PythonBitLeftShiftToken);
  T.AddToken(l, PythonBitRightShiftToken);
  T.AddToken(l, AmpersandToken);
  T.AddToken(l, BarToken);
  T.AddToken(l, HatToken);
  T.AddToken(l, CircumToken);
  T.AddToken(l, LessToken);
  T.AddToken(l, GreaterToken);
  T.AddToken(l, LessEqualToken);
  T.AddToken(l, GreaterEqualToken);
  T.AddToken(l, BlueNotEqualToken);
  T.AddToken(l, CNotEqualToken);
  T.AddToken(l, LeftParenToken);
  T.AddToken(l, RightParenToken);
  T.AddToken(l, LeftBraceToken);
  T.AddToken(l, RightBraceToken);
  T.AddToken(l, LeftBracketToken);
  T.AddToken(l, RightBracketToken);
  T.AddToken(l, CommaToken);
  T.AddToken(l, ColonToken);
  T.AddToken(l, DotToken);
  T.AddToken(l, PythonBacktickToken);
  T.AddToken(l, EqualToken);
  T.AddToken(l, SemicolonToken);
  T.AddToken(l, PythonDecoratorToken);
  T.AddToken(l, DotDotDotToken);
  T.Add(l.keywords, T.S("and"));
  T.Add(l.keywords, T.S("del"));
  T.Add(l.keywords, T.S("for"));
  T.Add(l.keywords, T.S("is"));
  T.Add(l.keywords, T.S("raise"));
  T.Add(l.keywords, T.S("as"));
  T.Add(l.keywords, T.S("elif"));
  T.Add(l.keywords, T.S("from"));
  T.Add(l.keywords, T.S("lambda"));
  T.Add(l.keywords, T.S("return"));
  T.Add(l.keywords, T.S("break"));
  T.Add(l.keywords, T.S("else"));
  T.Add(l.keywords, T.S("global"));
  T.Add(l.keywords, T.S("not"));
  T.Add(l.keywords, T.S("try"));
  T.Add(l.keywords, T.S("class"));
  T.Add(l.keywords, T.S("except"));
  T.Add(l.keywords, T.S("if"));
  T.Add(l.keywords, T.S("or"));
  T.Add(l.keywords, T.S("while"));
  T.Add(l.keywords, T.S("continue"));
  T.Add(l.keywords, T.S("exec"));
  T.Add(l.keywords, T.S("import"));
  T.Add(l.keywords, T.S("pass"));
  T.Add(l.keywords, T.S("with"));
  T.Add(l.keywords, T.S("def"));
  T.Add(l.keywords, T.S("finally"));
  T.Add(l.keywords, T.S("in"));
  T.Add(l.keywords, T.S("print"));
  T.Add(l.keywords, T.S("yield"));
  T.Add(l.keywords, T.S("False"));
  T.Add(l.keywords, T.S("True"));
  T.Add(l.keywords, T.S("None"));
  T.Add(l.keywords, T.S("NotImplemented"));
  T.Add(l.keywords, T.S("Ellipsis"));
  T.Add(l.keywords, T.S("BaseException"));
  T.Add(l.keywords, T.S("SystemExit"));
  T.Add(l.keywords, T.S("KeyboardInterrupt"));
  T.Add(l.keywords, T.S("Exception"));
  T.Add(l.keywords, T.S("GeneratorExit"));
  T.Add(l.keywords, T.S("StopIteration"));
  T.Add(l.keywords, T.S("StandardError"));
  T.Add(l.keywords, T.S("ArithmeticError"));
  T.Add(l.keywords, T.S("FloatingPointError"));
  T.Add(l.keywords, T.S("OverflowError"));
  T.Add(l.keywords, T.S("ZeroDivisionError"));
  T.Add(l.keywords, T.S("AssertionError"));
  T.Add(l.keywords, T.S("AttributeError"));
  T.Add(l.keywords, T.S("EnvironmentError"));
  T.Add(l.keywords, T.S("IOError"));
  T.Add(l.keywords, T.S("OSError"));
  T.Add(l.keywords, T.S("WindowsError"));
  T.Add(l.keywords, T.S("VMSError"));
  T.Add(l.keywords, T.S("EOFError"));
  T.Add(l.keywords, T.S("ImportError"));
  T.Add(l.keywords, T.S("LookupError"));
  T.Add(l.keywords, T.S("IndexError"));
  T.Add(l.keywords, T.S("KeyError"));
  T.Add(l.keywords, T.S("MemoryError"));
  T.Add(l.keywords, T.S("NameError"));
  T.Add(l.keywords, T.S("UnboundLocalError"));
  T.Add(l.keywords, T.S("ReferenceError"));
  T.Add(l.keywords, T.S("RuntimeError"));
  T.Add(l.keywords, T.S("NotImplementedError"));
  T.Add(l.keywords, T.S("SyntaxError"));
  T.Add(l.keywords, T.S("IndentationError"));
  T.Add(l.keywords, T.S("TabError"));
  T.Add(l.keywords, T.S("SystemError"));
  T.Add(l.keywords, T.S("TypeError"));
  T.Add(l.keywords, T.S("ValueError"));
  T.Add(l.keywords, T.S("UnicodeError"));
  T.Add(l.keywords, T.S("UnicodeDecodeError"));
  T.Add(l.keywords, T.S("UnicodeEncodeError"));
  T.Add(l.keywords, T.S("UnicodeTranslateError"));
  T.Add(l.keywords, T.S("Warning"));
  T.Add(l.keywords, T.S("DeprecationWarning"));
  T.Add(l.keywords, T.S("PendingDeprecationWarning"));
  T.Add(l.keywords, T.S("RuntimeWarning"));
  T.Add(l.keywords, T.S("SyntaxWarning"));
  T.Add(l.keywords, T.S("UserWarning"));
  T.Add(l.keywords, T.S("FutureWarning"));
  T.Add(l.keywords, T.S("ImportWarning"));
  T.Add(l.keywords, T.S("UnicodeWarning"));
  T.Add(l.keywords, T.S("__import__"));
  T.Add(l.keywords, T.S("abs"));
  T.Add(l.keywords, T.S("all"));
  T.Add(l.keywords, T.S("any"));
  T.Add(l.keywords, T.S("basestring"));
  T.Add(l.keywords, T.S("bool"));
  T.Add(l.keywords, T.S("callable"));
  T.Add(l.keywords, T.S("chr"));
  T.Add(l.keywords, T.S("classmethod"));
  T.Add(l.keywords, T.S("cmp"));
  T.Add(l.keywords, T.S("compile"));
  T.Add(l.keywords, T.S("complex"));
  T.Add(l.keywords, T.S("delattr"));
  T.Add(l.keywords, T.S("dict"));
  T.Add(l.keywords, T.S("dir"));
  T.Add(l.keywords, T.S("divmod"));
  T.Add(l.keywords, T.S("enumerate"));
  T.Add(l.keywords, T.S("eval"));
  T.Add(l.keywords, T.S("execfile"));
  T.Add(l.keywords, T.S("file"));
  T.Add(l.keywords, T.S("filter"));
  T.Add(l.keywords, T.S("float"));
  T.Add(l.keywords, T.S("frozenset"));
  T.Add(l.keywords, T.S("getattr"));
  T.Add(l.keywords, T.S("globals"));
  T.Add(l.keywords, T.S("hasattr"));
  T.Add(l.keywords, T.S("hash"));
  T.Add(l.keywords, T.S("help"));
  T.Add(l.keywords, T.S("hex"));
  T.Add(l.keywords, T.S("id"));
  T.Add(l.keywords, T.S("input"));
  T.Add(l.keywords, T.S("int"));
  T.Add(l.keywords, T.S("isinstance"));
  T.Add(l.keywords, T.S("issubclass"));
  T.Add(l.keywords, T.S("iter"));
  T.Add(l.keywords, T.S("len"));
  T.Add(l.keywords, T.S("list"));
  T.Add(l.keywords, T.S("locals"));
  T.Add(l.keywords, T.S("long"));
  T.Add(l.keywords, T.S("map"));
  T.Add(l.keywords, T.S("max"));
  T.Add(l.keywords, T.S("min"));
  T.Add(l.keywords, T.S("object"));
  T.Add(l.keywords, T.S("oct"));
  T.Add(l.keywords, T.S("open"));
  T.Add(l.keywords, T.S("ord"));
  T.Add(l.keywords, T.S("pow"));
  T.Add(l.keywords, T.S("property"));
  T.Add(l.keywords, T.S("range"));
  T.Add(l.keywords, T.S("raw_input"));
  T.Add(l.keywords, T.S("reduce"));
  T.Add(l.keywords, T.S("reload"));
  T.Add(l.keywords, T.S("repr"));
  T.Add(l.keywords, T.S("reversed"));
  T.Add(l.keywords, T.S("round"));
  T.Add(l.keywords, T.S("set"));
  T.Add(l.keywords, T.S("setattr"));
  T.Add(l.keywords, T.S("slice"));
  T.Add(l.keywords, T.S("sorted"));
  T.Add(l.keywords, T.S("staticmethod"));
  T.Add(l.keywords, T.S("str"));
  T.Add(l.keywords, T.S("sum"));
  T.Add(l.keywords, T.S("super"));
  T.Add(l.keywords, T.S("tuple"));
  T.Add(l.keywords, T.S("type"));
  T.Add(l.keywords, T.S("unichr"));
  T.Add(l.keywords, T.S("unicode"));
  T.Add(l.keywords, T.S("vars"));
  T.Add(l.keywords, T.S("xrange"));
  T.Add(l.keywords, T.S("zip"));
  RETURN l
END MakePythonLanguage;

(* RubyLanguage *)
PROCEDURE MakeRubyLanguage(): T.Language;
  VAR l: T.Language;
BEGIN
  NEW(l);
  T.Add(l.names, T.S("Ruby"));
  T.Add(l.names, T.S("ruby"));
  l.setupFile := T.S("ruby");
  l.langSym := T.S("@Ruby");
  l.noMatch := T.noMatchError;
  T.AddToken(l, BackSlashToken);
  T.AddToken(l, PerlRegExpLPar);
  T.AddToken(l, PerlRegExpEq);
  T.AddToken(l, PerlRegExpMatch);
  T.AddToken(l, PerlRegExpNoMatch);
  T.AddToken(l, PerlRegExpSplit);
  T.AddToken(l, PerlRegExpIf);
  T.AddToken(l, PerlRegExpAnd);
  T.AddToken(l, PerlRegExpAnd2);
  T.AddToken(l, PerlRegExpOr);
  T.AddToken(l, PerlRegExpOr2);
  T.AddToken(l, PerlRegExpXor);
  T.AddToken(l, PerlRegExpNot);
  T.AddToken(l, PerlRegExpNot2);
  T.AddToken(l, PerlRegExpUnless);
  T.AddToken(l, PerlDoubleQuoteStringToken);
  T.AddToken(l, PerlSingleQuoteStringToken);
  T.AddToken(l, PerlBackQuoteStringToken);
  T.AddToken(l, RubyGenDelimStringToken);
  T.AddToken(l, RubyIdentifierToken);
  T.AddToken(l, NumberToken);
  T.AddToken(l, PerlCommentToken);
  T.AddToken(l, PerlCommentEscapeToken);
  T.AddToken(l, SemicolonToken);
  T.AddToken(l, CommaToken);
  T.AddToken(l, ColonToken);
  T.AddToken(l, EiffelDotToken);
  T.AddToken(l, HereEOTuq);
  T.AddToken(l, HereEOTdq);
  T.AddToken(l, HereEOTfq);
  T.AddToken(l, HereEOTbq);
  T.AddToken(l, HereEOFuq);
  T.AddToken(l, HereEOFdq);
  T.AddToken(l, HereEOFfq);
  T.AddToken(l, HereEOFbq);
  T.AddToken(l, HereENDuq);
  T.AddToken(l, HereENDdq);
  T.AddToken(l, HereENDfq);
  T.AddToken(l, HereENDbq);
  T.AddToken(l, HereBLAuq);
  T.AddToken(l, HereBLAdq);
  T.AddToken(l, HereBLAfq);
  T.AddToken(l, HereBLAbq);
  T.AddToken(l, ExclamationToken);
  T.AddToken(l, EqualToken);
  T.AddToken(l, CNotEqualToken);
  T.AddToken(l, LeftParenToken);
  T.AddToken(l, RightParenToken);
  T.AddToken(l, LeftBracketToken);
  T.AddToken(l, RightBracketToken);
  T.AddToken(l, LeftBraceToken);
  T.AddToken(l, RightBraceToken);
  T.AddToken(l, AssignToken);
  T.AddToken(l, QuestionAssignToken);
  T.AddToken(l, PlusToken);
  T.AddToken(l, MinusToken);
  T.AddToken(l, StarToken);
  T.AddToken(l, PercentToken);
  T.AddToken(l, HatToken);
  T.AddToken(l, SlashToken);
  T.AddToken(l, BarToken);
  T.AddToken(l, LessToken);
  T.AddToken(l, GreaterToken);
  T.AddToken(l, LessEqualToken);
  T.AddToken(l, CircumToken);
  T.AddToken(l, GreaterEqualToken);
  T.Add(l.keywords, T.S("alias"));
  T.Add(l.keywords, T.S("and"));
  T.Add(l.keywords, T.S("begin"));
  T.Add(l.keywords, T.S("break"));
  T.Add(l.keywords, T.S("case"));
  T.Add(l.keywords, T.S("catch"));
  T.Add(l.keywords, T.S("class"));
  T.Add(l.keywords, T.S("def"));
  T.Add(l.keywords, T.S("do"));
  T.Add(l.keywords, T.S("elsif"));
  T.Add(l.keywords, T.S("else"));
  T.Add(l.keywords, T.S("fail"));
  T.Add(l.keywords, T.S("ensure"));
  T.Add(l.keywords, T.S("for"));
  T.Add(l.keywords, T.S("end"));
  T.Add(l.keywords, T.S("if"));
  T.Add(l.keywords, T.S("in"));
  T.Add(l.keywords, T.S("module"));
  T.Add(l.keywords, T.S("next"));
  T.Add(l.keywords, T.S("not"));
  T.Add(l.keywords, T.S("or"));
  T.Add(l.keywords, T.S("raise"));
  T.Add(l.keywords, T.S("redo"));
  T.Add(l.keywords, T.S("rescue"));
  T.Add(l.keywords, T.S("retry"));
  T.Add(l.keywords, T.S("return"));
  T.Add(l.keywords, T.S("then"));
  T.Add(l.keywords, T.S("throw"));
  T.Add(l.keywords, T.S("super"));
  T.Add(l.keywords, T.S("unless"));
  T.Add(l.keywords, T.S("undef"));
  T.Add(l.keywords, T.S("until"));
  T.Add(l.keywords, T.S("when"));
  T.Add(l.keywords, T.S("while"));
  T.Add(l.keywords, T.S("yield"));
  RETURN l
END MakeRubyLanguage;

(* EiffelLanguage *)
PROCEDURE MakeEiffelLanguage(): T.Language;
  VAR l: T.Language;
BEGIN
  NEW(l);
  T.Add(l.names, T.S("Eiffel"));
  T.Add(l.names, T.S("eiffel"));
  l.setupFile := T.S("eiffel");
  l.langSym := T.S("@Eiffel");
  l.noMatch := T.noMatchError;
  T.AddToken(l, EiffelStringToken);
  T.AddToken(l, EiffelCharacterToken);
  T.AddToken(l, IdentifierToken);
  T.AddToken(l, NumberToken);
  T.AddToken(l, EiffelCommentToken);
  T.AddToken(l, EiffelCommentEscapeToken);
  T.AddToken(l, SemicolonToken);
  T.AddToken(l, CommaToken);
  T.AddToken(l, ColonToken);
  T.AddToken(l, EiffelDotToken);
  T.AddToken(l, ExclamationToken);
  T.AddToken(l, EqualToken);
  T.AddToken(l, EiffelNotEqualToken);
  T.AddToken(l, LeftParenToken);
  T.AddToken(l, RightParenToken);
  T.AddToken(l, LeftBracketToken);
  T.AddToken(l, RightBracketToken);
  T.AddToken(l, LeftBraceToken);
  T.AddToken(l, RightBraceToken);
  T.AddToken(l, AssignToken);
  T.AddToken(l, QuestionAssignToken);
  T.AddToken(l, PlusToken);
  T.AddToken(l, MinusToken);
  T.AddToken(l, StarToken);
  T.AddToken(l, DollarToken);
  T.AddToken(l, HatToken);
  T.AddToken(l, SlashToken);
  T.AddToken(l, BackSlashToken);
  T.AddToken(l, LessToken);
  T.AddToken(l, GreaterToken);
  T.AddToken(l, LessEqualToken);
  T.AddToken(l, GreaterEqualToken);
  T.Add(l.keywords, T.S("alias"));
  T.Add(l.keywords, T.S("all"));
  T.Add(l.keywords, T.S("and"));
  T.Add(l.keywords, T.S("as"));
  T.Add(l.keywords, T.S("check"));
  T.Add(l.keywords, T.S("class"));
  T.Add(l.keywords, T.S("creation"));
  T.Add(l.keywords, T.S("debug"));
  T.Add(l.keywords, T.S("deferred"));
  T.Add(l.keywords, T.S("do"));
  T.Add(l.keywords, T.S("else"));
  T.Add(l.keywords, T.S("elseif"));
  T.Add(l.keywords, T.S("end"));
  T.Add(l.keywords, T.S("ensure"));
  T.Add(l.keywords, T.S("expanded"));
  T.Add(l.keywords, T.S("export"));
  T.Add(l.keywords, T.S("external"));
  T.Add(l.keywords, T.S("false"));
  T.Add(l.keywords, T.S("feature"));
  T.Add(l.keywords, T.S("from"));
  T.Add(l.keywords, T.S("frozen"));
  T.Add(l.keywords, T.S("if"));
  T.Add(l.keywords, T.S("implies"));
  T.Add(l.keywords, T.S("indexing"));
  T.Add(l.keywords, T.S("infix"));
  T.Add(l.keywords, T.S("inherit"));
  T.Add(l.keywords, T.S("inspect"));
  T.Add(l.keywords, T.S("invariant"));
  T.Add(l.keywords, T.S("is"));
  T.Add(l.keywords, T.S("like"));
  T.Add(l.keywords, T.S("local"));
  T.Add(l.keywords, T.S("loop"));
  T.Add(l.keywords, T.S("obsolete"));
  T.Add(l.keywords, T.S("old"));
  T.Add(l.keywords, T.S("once"));
  T.Add(l.keywords, T.S("or"));
  T.Add(l.keywords, T.S("prefix"));
  T.Add(l.keywords, T.S("redefine"));
  T.Add(l.keywords, T.S("rename"));
  T.Add(l.keywords, T.S("require"));
  T.Add(l.keywords, T.S("rescue"));
  T.Add(l.keywords, T.S("retry"));
  T.Add(l.keywords, T.S("select"));
  T.Add(l.keywords, T.S("separate"));
  T.Add(l.keywords, T.S("strip"));
  T.Add(l.keywords, T.S("then"));
  T.Add(l.keywords, T.S("true"));
  T.Add(l.keywords, T.S("undefine"));
  T.Add(l.keywords, T.S("unique"));
  T.Add(l.keywords, T.S("until"));
  T.Add(l.keywords, T.S("variant"));
  T.Add(l.keywords, T.S("when"));
  T.Add(l.keywords, T.S("xor"));
  T.Add(l.keywords, T.S("not"));
  T.Add(l.keywords, T.S("interface"));
  RETURN l
END MakeEiffelLanguage;

(* BlueLanguage *)
PROCEDURE MakeBlueLanguage(): T.Language;
  VAR l: T.Language;
BEGIN
  NEW(l);
  T.Add(l.names, T.S("Blue"));
  T.Add(l.names, T.S("blue"));
  l.setupFile := T.S("blue");
  l.langSym := T.S("@Blue");
  l.noMatch := T.noMatchError;
  T.AddToken(l, CStringToken);
  T.AddToken(l, IdentifierToken);
  T.AddToken(l, NumberToken);
  T.AddToken(l, BlueCommentToken);
  T.AddToken(l, BlueCommentEscapeToken);
  T.AddToken(l, CommaToken);
  T.AddToken(l, LessToken);
  T.AddToken(l, GreaterToken);
  T.AddToken(l, ColonToken);
  T.AddToken(l, AssignToken);
  T.AddToken(l, LeftParenToken);
  T.AddToken(l, RightParenToken);
  T.AddToken(l, LeftBracketToken);
  T.AddToken(l, RightBracketToken);
  T.AddToken(l, QuestionAssignToken);
  T.AddToken(l, ExclamationToken);
  T.AddToken(l, EiffelDotToken);
  T.AddToken(l, ImpliesToken);
  T.AddToken(l, EqualToken);
  T.AddToken(l, BlueNotEqualToken);
  T.AddToken(l, LeftBraceToken);
  T.AddToken(l, RightBraceToken);
  T.AddToken(l, PlusToken);
  T.AddToken(l, MinusToken);
  T.AddToken(l, StarToken);
  T.AddToken(l, SlashToken);
  T.AddToken(l, HatToken);
  T.AddToken(l, LessEqualToken);
  T.AddToken(l, GreaterEqualToken);
  T.Add(l.keywords, T.S("and"));
  T.Add(l.keywords, T.S("assert"));
  T.Add(l.keywords, T.S("builtin"));
  T.Add(l.keywords, T.S("case"));
  T.Add(l.keywords, T.S("class"));
  T.Add(l.keywords, T.S("const"));
  T.Add(l.keywords, T.S("create"));
  T.Add(l.keywords, T.S("creation"));
  T.Add(l.keywords, T.S("deferred"));
  T.Add(l.keywords, T.S("div"));
  T.Add(l.keywords, T.S("do"));
  T.Add(l.keywords, T.S("else"));
  T.Add(l.keywords, T.S("elseif"));
  T.Add(l.keywords, T.S("end"));
  T.Add(l.keywords, T.S("Enumeration"));
  T.Add(l.keywords, T.S("enumeration"));
  T.Add(l.keywords, T.S("exit"));
  T.Add(l.keywords, T.S("if"));
  T.Add(l.keywords, T.S("in"));
  T.Add(l.keywords, T.S("interface"));
  T.Add(l.keywords, T.S("internal"));
  T.Add(l.keywords, T.S("invariant"));
  T.Add(l.keywords, T.S("is"));
  T.Add(l.keywords, T.S("loop"));
  T.Add(l.keywords, T.S("manifest"));
  T.Add(l.keywords, T.S("mod"));
  T.Add(l.keywords, T.S("not"));
  T.Add(l.keywords, T.S("of"));
  T.Add(l.keywords, T.S("old"));
  T.Add(l.keywords, T.S("on"));
  T.Add(l.keywords, T.S("or"));
  T.Add(l.keywords, T.S("post"));
  T.Add(l.keywords, T.S("pre"));
  T.Add(l.keywords, T.S("redefined"));
  T.Add(l.keywords, T.S("return"));
  T.Add(l.keywords, T.S("routines"));
  T.Add(l.keywords, T.S("super"));
  T.Add(l.keywords, T.S("then"));
  T.Add(l.keywords, T.S("uses"));
  T.Add(l.keywords, T.S("var"));
  RETURN l
END MakeBlueLanguage;

(* JavaLanguage *)
PROCEDURE MakeJavaLanguage(): T.Language;
  VAR l: T.Language;
BEGIN
  NEW(l);
  T.Add(l.names, T.S("Java"));
  T.Add(l.names, T.S("java"));
  l.setupFile := T.S("java");
  l.langSym := T.S("@Java");
  l.noMatch := T.noMatchError;
  T.AddToken(l, CStringToken);
  T.AddToken(l, CCharacterToken);
  T.AddToken(l, IdentifierToken);
  T.AddToken(l, NumberToken);
  T.AddToken(l, CCommentToken);
  T.AddToken(l, CCommentEscapeToken);
  T.AddToken(l, CPPCommentToken);
  T.AddToken(l, CPPCommentEscapeToken);
  T.AddToken(l, HashToken);
  T.AddToken(l, ExclamationToken);
  T.AddToken(l, PercentToken);
  T.AddToken(l, HatToken);
  T.AddToken(l, AmpersandToken);
  T.AddToken(l, StarToken);
  T.AddToken(l, LeftParenToken);
  T.AddToken(l, RightParenToken);
  T.AddToken(l, MinusToken);
  T.AddToken(l, PlusToken);
  T.AddToken(l, EqualToken);
  T.AddToken(l, LeftBraceToken);
  T.AddToken(l, RightBraceToken);
  T.AddToken(l, BarToken);
  T.AddToken(l, CircumToken);
  T.AddToken(l, LeftBracketToken);
  T.AddToken(l, RightBracketToken);
  T.AddToken(l, SemicolonToken);
  T.AddToken(l, ColonToken);
  T.AddToken(l, LessToken);
  T.AddToken(l, GreaterToken);
  T.AddToken(l, QuestionToken);
  T.AddToken(l, CommaToken);
  T.AddToken(l, DotToken);
  T.AddToken(l, SlashToken);
  T.AddToken(l, BackSlashToken);
  T.AddToken(l, LessEqualToken);
  T.AddToken(l, GreaterEqualToken);
  T.AddToken(l, CNotEqualToken);
  T.Add(l.keywords, T.S("abstract"));
  T.Add(l.keywords, T.S("boolean"));
  T.Add(l.keywords, T.S("break"));
  T.Add(l.keywords, T.S("byte"));
  T.Add(l.keywords, T.S("case"));
  T.Add(l.keywords, T.S("catch"));
  T.Add(l.keywords, T.S("char"));
  T.Add(l.keywords, T.S("class"));
  T.Add(l.keywords, T.S("const"));
  T.Add(l.keywords, T.S("continue"));
  T.Add(l.keywords, T.S("default"));
  T.Add(l.keywords, T.S("do"));
  T.Add(l.keywords, T.S("double"));
  T.Add(l.keywords, T.S("else"));
  T.Add(l.keywords, T.S("extends"));
  T.Add(l.keywords, T.S("final"));
  T.Add(l.keywords, T.S("finally"));
  T.Add(l.keywords, T.S("float"));
  T.Add(l.keywords, T.S("for"));
  T.Add(l.keywords, T.S("goto"));
  T.Add(l.keywords, T.S("if"));
  T.Add(l.keywords, T.S("implements"));
  T.Add(l.keywords, T.S("import"));
  T.Add(l.keywords, T.S("instanceof"));
  T.Add(l.keywords, T.S("int"));
  T.Add(l.keywords, T.S("interface"));
  T.Add(l.keywords, T.S("long"));
  T.Add(l.keywords, T.S("native"));
  T.Add(l.keywords, T.S("new"));
  T.Add(l.keywords, T.S("package"));
  T.Add(l.keywords, T.S("private"));
  T.Add(l.keywords, T.S("protected"));
  T.Add(l.keywords, T.S("public"));
  T.Add(l.keywords, T.S("return"));
  T.Add(l.keywords, T.S("short"));
  T.Add(l.keywords, T.S("static"));
  T.Add(l.keywords, T.S("strictfp"));
  T.Add(l.keywords, T.S("super"));
  T.Add(l.keywords, T.S("switch"));
  T.Add(l.keywords, T.S("synchronized"));
  T.Add(l.keywords, T.S("this"));
  T.Add(l.keywords, T.S("throw"));
  T.Add(l.keywords, T.S("throws"));
  T.Add(l.keywords, T.S("transient"));
  T.Add(l.keywords, T.S("try"));
  T.Add(l.keywords, T.S("void"));
  T.Add(l.keywords, T.S("volatile"));
  T.Add(l.keywords, T.S("while"));
  RETURN l
END MakeJavaLanguage;

(* NonpareilLanguage *)
PROCEDURE MakeNonpareilLanguage(): T.Language;
  VAR l: T.Language;
BEGIN
  NEW(l);
  T.Add(l.names, T.S("Nonpareil"));
  T.Add(l.names, T.S("nonpareil"));
  l.setupFile := T.S("nonpareil");
  l.langSym := T.S("@Nonpareil");
  l.noMatch := T.noMatchError;
  T.AddToken(l, CStringToken);
  T.AddToken(l, CCharacterToken);
  T.AddToken(l, IdentifierToken);
  T.AddToken(l, NumberToken);
  T.AddToken(l, CCommentToken);
  T.AddToken(l, CPPCommentToken);
  T.AddToken(l, PythonCommentEscapeToken);
  T.AddToken(l, MinusToken);
  T.AddToken(l, LeftBraceToken);
  T.AddToken(l, RightBraceToken);
  T.AddToken(l, LeftBracketToken);
  T.AddToken(l, LeftBracketBarToken);
  T.AddToken(l, RightBracketToken);
  T.AddToken(l, RightBracketBarToken);
  T.AddToken(l, CommaToken);
  T.AddToken(l, ColonToken);
  T.AddToken(l, AssignToken);
  T.AddToken(l, LeftParenToken);
  T.AddToken(l, RightParenToken);
  T.AddToken(l, EiffelDotToken);
  T.AddToken(l, NonpareilExclamationToken);
  T.AddToken(l, NonpareilDotDotToken);
  T.AddToken(l, DotDotDotToken);
  T.AddToken(l, NonpareilOperatorToken);
  T.AddToken(l, SemicolonToken);
  T.Add(l.keywords, T.S("abstract"));
  T.Add(l.keywords, T.S("break"));
  T.Add(l.keywords, T.S("builtin"));
  T.Add(l.keywords, T.S("case"));
  T.Add(l.keywords, T.S("class"));
  T.Add(l.keywords, T.S("coerce"));
  T.Add(l.keywords, T.S("cometo"));
  T.Add(l.keywords, T.S("continue"));
  T.Add(l.keywords, T.S("default"));
  T.Add(l.keywords, T.S("do"));
  T.Add(l.keywords, T.S("else"));
  T.Add(l.keywords, T.S("enum"));
  T.Add(l.keywords, T.S("extension"));
  T.Add(l.keywords, T.S("filter"));
  T.Add(l.keywords, T.S("for"));
  T.Add(l.keywords, T.S("fun"));
  T.Add(l.keywords, T.S("goto"));
  T.Add(l.keywords, T.S("if"));
  T.Add(l.keywords, T.S("import"));
  T.Add(l.keywords, T.S("include"));
  T.Add(l.keywords, T.S("infix"));
  T.Add(l.keywords, T.S("inherit"));
  T.Add(l.keywords, T.S("is"));
  T.Add(l.keywords, T.S("meet"));
  T.Add(l.keywords, T.S("methods"));
  T.Add(l.keywords, T.S("module"));
  T.Add(l.keywords, T.S("operator"));
  T.Add(l.keywords, T.S("postfix"));
  T.Add(l.keywords, T.S("predefined"));
  T.Add(l.keywords, T.S("prefix"));
  T.Add(l.keywords, T.S("prefun"));
  T.Add(l.keywords, T.S("private"));
  T.Add(l.keywords, T.S("renames"));
  T.Add(l.keywords, T.S("return"));
  T.Add(l.keywords, T.S("self"));
  T.Add(l.keywords, T.S("switch"));
  T.Add(l.keywords, T.S("typedef"));
  T.Add(l.keywords, T.S("typeobj"));
  T.Add(l.keywords, T.S("upto"));
  T.Add(l.keywords, T.S("while"));
  T.Add(l.keywords, T.S("false"));
  T.Add(l.keywords, T.S("true"));
  RETURN l
END MakeNonpareilLanguage;

(* HaskellLanguage *)
PROCEDURE MakeHaskellLanguage(): T.Language;
  VAR l: T.Language;
BEGIN
  NEW(l);
  T.Add(l.names, T.S("Haskell"));
  T.Add(l.names, T.S("haskell"));
  l.setupFile := T.S("haskell");
  l.langSym := T.S("@Haskell");
  l.noMatch := T.noMatchError;
  T.AddToken(l, HaskellStringToken);
  T.AddToken(l, HaskellCharacterToken);
  T.AddToken(l, HaskellIdentifierToken);
  T.AddToken(l, NumberToken);
  T.AddToken(l, HaskellLineCommentToken);
  T.AddToken(l, HaskellCommentToken);
  T.AddToken(l, HaskellCommentEscapeToken);
  T.AddToken(l, HaskellLineCommentEscapeToken);
  T.AddToken(l, SemicolonToken);
  T.AddToken(l, CommaToken);
  T.AddToken(l, DoubleColonToken);
  T.AddToken(l, HaskellEquivalenceToken);
  T.AddToken(l, FunctionCompositionToken);
  T.AddToken(l, ArrowToken);
  T.AddToken(l, LeftArrowToken);
  T.AddToken(l, HaskellLambdaToken);
  T.AddToken(l, LeftParenToken);
  T.AddToken(l, RightParenToken);
  T.AddToken(l, LeftBracketToken);
  T.AddToken(l, RightBracketToken);
  T.AddToken(l, LeftBraceToken);
  T.AddToken(l, RightBraceToken);
  T.AddToken(l, EiffelNotEqualToken);
  T.AddToken(l, LessEqualToken);
  T.AddToken(l, ImpliesToken);
  T.AddToken(l, GreaterEqualToken);
  T.AddToken(l, HaskellConcatenationToken);
  T.AddToken(l, HaskellOperatorToken);
  T.AddToken(l, HaskellOrToken);
  T.AddToken(l, HaskellAndToken);
  T.AddToken(l, HaskellAtPatternToken);
  T.Add(l.keywords, T.S("case"));
  T.Add(l.keywords, T.S("class"));
  T.Add(l.keywords, T.S("data"));
  T.Add(l.keywords, T.S("default"));
  T.Add(l.keywords, T.S("deriving"));
  T.Add(l.keywords, T.S("do"));
  T.Add(l.keywords, T.S("else"));
  T.Add(l.keywords, T.S("if"));
  T.Add(l.keywords, T.S("import"));
  T.Add(l.keywords, T.S("in"));
  T.Add(l.keywords, T.S("infix"));
  T.Add(l.keywords, T.S("infixl"));
  T.Add(l.keywords, T.S("infixr"));
  T.Add(l.keywords, T.S("instance"));
  T.Add(l.keywords, T.S("let"));
  T.Add(l.keywords, T.S("mdo"));
  T.Add(l.keywords, T.S("module"));
  T.Add(l.keywords, T.S("newtype"));
  T.Add(l.keywords, T.S("of"));
  T.Add(l.keywords, T.S("then"));
  T.Add(l.keywords, T.S("type"));
  T.Add(l.keywords, T.S("where"));
  T.Add(l.keywords, T.S("as"));
  T.Add(l.keywords, T.S("hiding"));
  T.Add(l.keywords, T.S("qualified"));
  T.Add(l.keywords, T.S("True"));
  T.Add(l.keywords, T.S("False"));
  RETURN l
END MakeHaskellLanguage;

(* RSLLanguage *)
PROCEDURE MakeRSLLanguage(): T.Language;
  VAR l: T.Language;
BEGIN
  NEW(l);
  T.Add(l.names, T.S("RSL"));
  T.Add(l.names, T.S("rsl"));
  l.setupFile := T.S("rsl");
  l.langSym := T.S("@RSL");
  l.noMatch := T.noMatchError;
  T.AddToken(l, RSLIdentifierToken);
  T.AddToken(l, CommaToken);
  T.AddToken(l, EqualToken);
  T.AddToken(l, ColonToken);
  T.AddToken(l, LeftParenToken);
  T.AddToken(l, RightParenToken);
  T.AddToken(l, LeftBraceToken);
  T.AddToken(l, RightBraceToken);
  T.AddToken(l, EiffelDotToken);
  T.AddToken(l, CircumToken);
  T.AddToken(l, NumberToken);
  T.AddToken(l, SemicolonToken);
  T.AddToken(l, MinusToken);
  T.AddToken(l, LeftBracketToken);
  T.AddToken(l, RightBracketToken);
  T.AddToken(l, PlusToken);
  T.AddToken(l, BarToken);
  T.AddToken(l, CCommentToken);
  T.AddToken(l, HatToken);
  T.AddToken(l, SlashToken);
  T.AddToken(l, LessToken);
  T.AddToken(l, GreaterToken);
  T.AddToken(l, RSLPrimeToken);
  T.AddToken(l, RSLProductToken);
  T.AddToken(l, ArrowToken);
  T.AddToken(l, RSLPartialMapToken);
  T.AddToken(l, RSLAndToken);
  T.AddToken(l, RSLAlwaysToken);
  T.AddToken(l, LessEqualToken);
  T.AddToken(l, RSLIsInToken);
  T.AddToken(l, RSLSubsetToken);
  T.AddToken(l, RSLUnionToken);
  T.AddToken(l, RSLListStartToken);
  T.AddToken(l, RSLParToken);
  T.AddToken(l, RSLIntChoiceToken);
  T.AddToken(l, RSLTurnstileToken);
  T.AddToken(l, RSLListToken);
  T.AddToken(l, RSLPartialFnToken);
  T.AddToken(l, RSLRelationToken);
  T.AddToken(l, RSLOrToken);
  T.AddToken(l, GreaterEqualToken);
  T.AddToken(l, RSLNotIsInToken);
  T.AddToken(l, RSLProperSuperToken);
  T.AddToken(l, RSLInterToken);
  T.AddToken(l, RSLListEndToken);
  T.AddToken(l, RSLInterlockToken);
  T.AddToken(l, RSLLambdaToken);
  T.AddToken(l, RSLImplRelToken);
  T.AddToken(l, RSLInfListToken);
  T.AddToken(l, RSLMapToken);
  T.AddToken(l, ImpliesToken);
  T.AddToken(l, RSLSTToken);
  T.AddToken(l, RSLNotEqualToken);
  T.AddToken(l, RSLPowerToken);
  T.AddToken(l, RSLProperSubsetToken);
  T.AddToken(l, RSLSupersetToken);
  T.AddToken(l, RSLOverrideToken);
  T.AddToken(l, RSLMapletToken);
  T.AddToken(l, RSLExtChoiceToken);
  T.AddToken(l, RSLApplyToken);
  T.AddToken(l, RSLImplExprToken);
  T.AddToken(l, CCommentEscapeToken);
  T.AddToken(l, EiffelCommentToken);
  T.AddToken(l, EiffelCommentEscapeToken);
  T.AddToken(l, BackSlashToken);
  T.AddToken(l, RSLExistsOneToken);
  T.AddToken(l, StarToken);
  T.Add(l.keywords, T.S("Bool"));
  T.Add(l.keywords, T.S("Char"));
  T.Add(l.keywords, T.S("Int"));
  T.Add(l.keywords, T.S("Nat"));
  T.Add(l.keywords, T.S("Real"));
  T.Add(l.keywords, T.S("Text"));
  T.Add(l.keywords, T.S("Unit"));
  T.Add(l.keywords, T.S("abs"));
  T.Add(l.keywords, T.S("any"));
  T.Add(l.keywords, T.S("as"));
  T.Add(l.keywords, T.S("axiom"));
  T.Add(l.keywords, T.S("card"));
  T.Add(l.keywords, T.S("case"));
  T.Add(l.keywords, T.S("channel"));
  T.Add(l.keywords, T.S("chaos"));
  T.Add(l.keywords, T.S("class"));
  T.Add(l.keywords, T.S("do"));
  T.Add(l.keywords, T.S("dom"));
  T.Add(l.keywords, T.S("elems"));
  T.Add(l.keywords, T.S("else"));
  T.Add(l.keywords, T.S("elsif"));
  T.Add(l.keywords, T.S("end"));
  T.Add(l.keywords, T.S("extend"));
  T.Add(l.keywords, T.S("false"));
  T.Add(l.keywords, T.S("for"));
  T.Add(l.keywords, T.S("hd"));
  T.Add(l.keywords, T.S("hide"));
  T.Add(l.keywords, T.S("if"));
  T.Add(l.keywords, T.S("in"));
  T.Add(l.keywords, T.S("inds"));
  T.Add(l.keywords, T.S("initialise"));
  T.Add(l.keywords, T.S("int"));
  T.Add(l.keywords, T.S("len"));
  T.Add(l.keywords, T.S("let"));
  T.Add(l.keywords, T.S("local"));
  T.Add(l.keywords, T.S("object"));
  T.Add(l.keywords, T.S("of"));
  T.Add(l.keywords, T.S("out"));
  T.Add(l.keywords, T.S("post"));
  T.Add(l.keywords, T.S("pre"));
  T.Add(l.keywords, T.S("read"));
  T.Add(l.keywords, T.S("real"));
  T.Add(l.keywords, T.S("rng"));
  T.Add(l.keywords, T.S("scheme"));
  T.Add(l.keywords, T.S("skip"));
  T.Add(l.keywords, T.S("stop"));
  T.Add(l.keywords, T.S("swap"));
  T.Add(l.keywords, T.S("test_case"));
  T.Add(l.keywords, T.S("then"));
  T.Add(l.keywords, T.S("tl"));
  T.Add(l.keywords, T.S("true"));
  T.Add(l.keywords, T.S("type"));
  T.Add(l.keywords, T.S("until"));
  T.Add(l.keywords, T.S("use"));
  T.Add(l.keywords, T.S("value"));
  T.Add(l.keywords, T.S("variable"));
  T.Add(l.keywords, T.S("while"));
  T.Add(l.keywords, T.S("with"));
  T.Add(l.keywords, T.S("write"));
  T.Add(l.keywords, T.S("is"));
  T.Add(l.keywords, T.S("exists"));
  T.Add(l.keywords, T.S("all"));
  RETURN l
END MakeRSLLanguage;

(* PerlLanguage *)
PROCEDURE MakePerlLanguage(): T.Language;
  VAR l: T.Language;
BEGIN
  NEW(l);
  T.Add(l.names, T.S("Perl"));
  T.Add(l.names, T.S("perl"));
  l.setupFile := T.S("perl");
  l.langSym := T.S("@Perl");
  l.noMatch := T.noMatchError;
  T.AddToken(l, PerlSingleQuoteStringToken);
  T.AddToken(l, PerlDoubleQuoteStringToken);
  T.AddToken(l, PerlBackQuoteStringToken);
  T.AddToken(l, PerlQTypeStringToken);
  T.AddToken(l, PerlSTypeStringToken);
  T.AddToken(l, PerlRegExpLPar);
  T.AddToken(l, PerlRegExpEq);
  T.AddToken(l, PerlRegExpMatch);
  T.AddToken(l, PerlRegExpNoMatch);
  T.AddToken(l, PerlRegExpSplit);
  T.AddToken(l, PerlRegExpIf);
  T.AddToken(l, PerlRegExpAnd);
  T.AddToken(l, PerlRegExpAnd2);
  T.AddToken(l, PerlRegExpOr);
  T.AddToken(l, PerlRegExpOr2);
  T.AddToken(l, PerlRegExpXor);
  T.AddToken(l, PerlRegExpNot);
  T.AddToken(l, PerlRegExpNot2);
  T.AddToken(l, PerlRegExpUnless);
  T.AddToken(l, PerlRegExpFor);
  T.AddToken(l, PerlRegExpForEach);
  T.AddToken(l, PerlRegExpWhile);
  T.AddToken(l, PerlRegExpStartLineToken);
  T.AddToken(l, HereEOTuq);
  T.AddToken(l, HereEOTdq);
  T.AddToken(l, HereEOTfq);
  T.AddToken(l, HereEOTbq);
  T.AddToken(l, HereEOFuq);
  T.AddToken(l, HereEOFdq);
  T.AddToken(l, HereEOFfq);
  T.AddToken(l, HereEOFbq);
  T.AddToken(l, HereENDuq);
  T.AddToken(l, HereENDdq);
  T.AddToken(l, HereENDfq);
  T.AddToken(l, HereENDbq);
  T.AddToken(l, HereBLAuq);
  T.AddToken(l, HereBLAdq);
  T.AddToken(l, HereBLAfq);
  T.AddToken(l, HereBLAbq);
  T.AddToken(l, PerlIdentifierToken);
  T.AddToken(l, PerlSpecialIdentifierToken);
  T.AddToken(l, PerlLiteralNumberToken);
  T.AddToken(l, PerlHexNumberToken);
  T.AddToken(l, PerlBinaryNumberToken);
  T.AddToken(l, PerlCommentToken);
  T.AddToken(l, PerlCommentEscapeToken);
  T.AddToken(l, PerlPodToken);
  T.AddToken(l, ExclamationToken);
  T.AddToken(l, PercentToken);
  T.AddToken(l, HatToken);
  T.AddToken(l, AmpersandToken);
  T.AddToken(l, StarToken);
  T.AddToken(l, SlashToken);
  T.AddToken(l, ArrowToken);
  T.AddToken(l, BackSlashToken);
  T.AddToken(l, LeftParenToken);
  T.AddToken(l, RightParenToken);
  T.AddToken(l, MinusToken);
  T.AddToken(l, PlusToken);
  T.AddToken(l, LeftBraceToken);
  T.AddToken(l, RightBraceToken);
  T.AddToken(l, BarToken);
  T.AddToken(l, CircumToken);
  T.AddToken(l, LeftBracketToken);
  T.AddToken(l, RightBracketToken);
  T.AddToken(l, SemicolonToken);
  T.AddToken(l, ColonToken);
  T.AddToken(l, LessToken);
  T.AddToken(l, GreaterToken);
  T.AddToken(l, QuestionToken);
  T.AddToken(l, CommaToken);
  T.AddToken(l, DotToken);
  T.AddToken(l, LessEqualToken);
  T.AddToken(l, GreaterEqualToken);
  T.AddToken(l, CNotEqualToken);
  T.AddToken(l, PerlIncrementToken);
  T.AddToken(l, PerlDecrementToken);
  T.AddToken(l, PerlExponentiateToken);
  T.AddToken(l, PerlMatchToken);
  T.AddToken(l, PerlNotMatchToken);
  T.AddToken(l, PerlEqualToken);
  T.AddToken(l, PerlAssignToken);
  T.AddToken(l, PerlBitLeftShiftToken);
  T.AddToken(l, PerlBitRightShiftToken);
  T.AddToken(l, PerlSpaceshipToken);
  T.AddToken(l, PerlAndToken);
  T.AddToken(l, PerlOrToken);
  T.AddToken(l, PerlRange2Token);
  T.AddToken(l, PerlRange3Token);
  T.AddToken(l, PerlFileTestrToken);
  T.AddToken(l, PerlFileTestwToken);
  T.AddToken(l, PerlFileTestxToken);
  T.AddToken(l, PerlFileTestoToken);
  T.AddToken(l, PerlFileTestRToken);
  T.AddToken(l, PerlFileTestWToken);
  T.AddToken(l, PerlFileTestXToken);
  T.AddToken(l, PerlFileTestOToken);
  T.AddToken(l, PerlFileTesteToken);
  T.AddToken(l, PerlFileTestzToken);
  T.AddToken(l, PerlFileTestsToken);
  T.AddToken(l, PerlFileTestfToken);
  T.AddToken(l, PerlFileTestdToken);
  T.AddToken(l, PerlFileTestlToken);
  T.AddToken(l, PerlFileTestpToken);
  T.AddToken(l, PerlFileTestSToken);
  T.AddToken(l, PerlFileTestbToken);
  T.AddToken(l, PerlFileTestcToken);
  T.AddToken(l, PerlFileTesttToken);
  T.AddToken(l, PerlFileTestuToken);
  T.AddToken(l, PerlFileTestgToken);
  T.AddToken(l, PerlFileTestkToken);
  T.AddToken(l, PerlFileTestTToken);
  T.AddToken(l, PerlFileTestBToken);
  T.AddToken(l, PerlFileTestMToken);
  T.AddToken(l, PerlFileTestAToken);
  T.AddToken(l, PerlFileTestCToken);
  T.Add(l.keywords, T.S("abs"));
  T.Add(l.keywords, T.S("accept"));
  T.Add(l.keywords, T.S("alarm"));
  T.Add(l.keywords, T.S("atan2"));
  T.Add(l.keywords, T.S("bind"));
  T.Add(l.keywords, T.S("binmode"));
  T.Add(l.keywords, T.S("bless"));
  T.Add(l.keywords, T.S("caller"));
  T.Add(l.keywords, T.S("can"));
  T.Add(l.keywords, T.S("chdir"));
  T.Add(l.keywords, T.S("chmod"));
  T.Add(l.keywords, T.S("chomp"));
  T.Add(l.keywords, T.S("chop"));
  T.Add(l.keywords, T.S("chown"));
  T.Add(l.keywords, T.S("chr"));
  T.Add(l.keywords, T.S("chroot"));
  T.Add(l.keywords, T.S("close"));
  T.Add(l.keywords, T.S("closedir"));
  T.Add(l.keywords, T.S("connect"));
  T.Add(l.keywords, T.S("continue"));
  T.Add(l.keywords, T.S("cos"));
  T.Add(l.keywords, T.S("crypt"));
  T.Add(l.keywords, T.S("defined"));
  T.Add(l.keywords, T.S("delete"));
  T.Add(l.keywords, T.S("die"));
  T.Add(l.keywords, T.S("do"));
  T.Add(l.keywords, T.S("dump"));
  T.Add(l.keywords, T.S("each"));
  T.Add(l.keywords, T.S("endgrent"));
  T.Add(l.keywords, T.S("endhostent"));
  T.Add(l.keywords, T.S("endnetent"));
  T.Add(l.keywords, T.S("endprotoent"));
  T.Add(l.keywords, T.S("endpwent"));
  T.Add(l.keywords, T.S("endservent"));
  T.Add(l.keywords, T.S("eof"));
  T.Add(l.keywords, T.S("eval"));
  T.Add(l.keywords, T.S("exec"));
  T.Add(l.keywords, T.S("exists"));
  T.Add(l.keywords, T.S("exit"));
  T.Add(l.keywords, T.S("exp"));
  T.Add(l.keywords, T.S("fcntl"));
  T.Add(l.keywords, T.S("fileno"));
  T.Add(l.keywords, T.S("flock"));
  T.Add(l.keywords, T.S("fork"));
  T.Add(l.keywords, T.S("format"));
  T.Add(l.keywords, T.S("formline"));
  T.Add(l.keywords, T.S("getc"));
  T.Add(l.keywords, T.S("getgrent"));
  T.Add(l.keywords, T.S("getgrgid"));
  T.Add(l.keywords, T.S("getgrnam"));
  T.Add(l.keywords, T.S("gethostbyaddr"));
  T.Add(l.keywords, T.S("gethostbyname"));
  T.Add(l.keywords, T.S("gethostent"));
  T.Add(l.keywords, T.S("getlogin"));
  T.Add(l.keywords, T.S("getnetbyaddr"));
  T.Add(l.keywords, T.S("getnetbyname"));
  T.Add(l.keywords, T.S("getnetent"));
  T.Add(l.keywords, T.S("getpeername"));
  T.Add(l.keywords, T.S("getpgrp"));
  T.Add(l.keywords, T.S("getppid"));
  T.Add(l.keywords, T.S("getpriority"));
  T.Add(l.keywords, T.S("getprotobyname"));
  T.Add(l.keywords, T.S("getprotobynumber"));
  T.Add(l.keywords, T.S("getprotoent"));
  T.Add(l.keywords, T.S("getpwent"));
  T.Add(l.keywords, T.S("getpwnam"));
  T.Add(l.keywords, T.S("getpwuid"));
  T.Add(l.keywords, T.S("getservbyname"));
  T.Add(l.keywords, T.S("getservbyport"));
  T.Add(l.keywords, T.S("getservent"));
  T.Add(l.keywords, T.S("getsockname"));
  T.Add(l.keywords, T.S("getsockopt"));
  T.Add(l.keywords, T.S("glob"));
  T.Add(l.keywords, T.S("gmtime"));
  T.Add(l.keywords, T.S("goto"));
  T.Add(l.keywords, T.S("grep"));
  T.Add(l.keywords, T.S("hex"));
  T.Add(l.keywords, T.S("import"));
  T.Add(l.keywords, T.S("index"));
  T.Add(l.keywords, T.S("int"));
  T.Add(l.keywords, T.S("ioctl"));
  T.Add(l.keywords, T.S("isa"));
  T.Add(l.keywords, T.S("join"));
  T.Add(l.keywords, T.S("keys"));
  T.Add(l.keywords, T.S("kill"));
  T.Add(l.keywords, T.S("last"));
  T.Add(l.keywords, T.S("lc"));
  T.Add(l.keywords, T.S("lcfirst"));
  T.Add(l.keywords, T.S("length"));
  T.Add(l.keywords, T.S("link"));
  T.Add(l.keywords, T.S("listen"));
  T.Add(l.keywords, T.S("local"));
  T.Add(l.keywords, T.S("localtime"));
  T.Add(l.keywords, T.S("lock"));
  T.Add(l.keywords, T.S("log"));
  T.Add(l.keywords, T.S("lstat"));
  T.Add(l.keywords, T.S("map"));
  T.Add(l.keywords, T.S("mkdir"));
  T.Add(l.keywords, T.S("msgctl"));
  T.Add(l.keywords, T.S("msgget"));
  T.Add(l.keywords, T.S("msgrcv"));
  T.Add(l.keywords, T.S("msgsnd"));
  T.Add(l.keywords, T.S("my"));
  T.Add(l.keywords, T.S("next"));
  T.Add(l.keywords, T.S("no"));
  T.Add(l.keywords, T.S("oct"));
  T.Add(l.keywords, T.S("open"));
  T.Add(l.keywords, T.S("opendir"));
  T.Add(l.keywords, T.S("ord"));
  T.Add(l.keywords, T.S("our"));
  T.Add(l.keywords, T.S("pack"));
  T.Add(l.keywords, T.S("package"));
  T.Add(l.keywords, T.S("pipe"));
  T.Add(l.keywords, T.S("pop"));
  T.Add(l.keywords, T.S("pos"));
  T.Add(l.keywords, T.S("print"));
  T.Add(l.keywords, T.S("printf"));
  T.Add(l.keywords, T.S("prototype"));
  T.Add(l.keywords, T.S("push"));
  T.Add(l.keywords, T.S("quotemeta"));
  T.Add(l.keywords, T.S("rand"));
  T.Add(l.keywords, T.S("read"));
  T.Add(l.keywords, T.S("readdir"));
  T.Add(l.keywords, T.S("readline"));
  T.Add(l.keywords, T.S("readlink"));
  T.Add(l.keywords, T.S("readpipe"));
  T.Add(l.keywords, T.S("recv"));
  T.Add(l.keywords, T.S("redo"));
  T.Add(l.keywords, T.S("ref"));
  T.Add(l.keywords, T.S("rename"));
  T.Add(l.keywords, T.S("require"));
  T.Add(l.keywords, T.S("reset"));
  T.Add(l.keywords, T.S("return"));
  T.Add(l.keywords, T.S("reverse"));
  T.Add(l.keywords, T.S("rewinddir"));
  T.Add(l.keywords, T.S("rindex"));
  T.Add(l.keywords, T.S("rmdir"));
  T.Add(l.keywords, T.S("scalar"));
  T.Add(l.keywords, T.S("seek"));
  T.Add(l.keywords, T.S("seekdir"));
  T.Add(l.keywords, T.S("select"));
  T.Add(l.keywords, T.S("semctl"));
  T.Add(l.keywords, T.S("semget"));
  T.Add(l.keywords, T.S("semop"));
  T.Add(l.keywords, T.S("send"));
  T.Add(l.keywords, T.S("setgrent"));
  T.Add(l.keywords, T.S("sethostent"));
  T.Add(l.keywords, T.S("setnetent"));
  T.Add(l.keywords, T.S("setpgrp"));
  T.Add(l.keywords, T.S("setpriority"));
  T.Add(l.keywords, T.S("setprotoent"));
  T.Add(l.keywords, T.S("setpwent"));
  T.Add(l.keywords, T.S("setservent"));
  T.Add(l.keywords, T.S("setsockopt"));
  T.Add(l.keywords, T.S("shift"));
  T.Add(l.keywords, T.S("shmctl"));
  T.Add(l.keywords, T.S("shmget"));
  T.Add(l.keywords, T.S("shmread"));
  T.Add(l.keywords, T.S("shmwrite"));
  T.Add(l.keywords, T.S("shutdown"));
  T.Add(l.keywords, T.S("sin"));
  T.Add(l.keywords, T.S("sleep"));
  T.Add(l.keywords, T.S("socket"));
  T.Add(l.keywords, T.S("socketpair"));
  T.Add(l.keywords, T.S("sort"));
  T.Add(l.keywords, T.S("splice"));
  T.Add(l.keywords, T.S("split"));
  T.Add(l.keywords, T.S("sprintf"));
  T.Add(l.keywords, T.S("sqrt"));
  T.Add(l.keywords, T.S("srand"));
  T.Add(l.keywords, T.S("stat"));
  T.Add(l.keywords, T.S("study"));
  T.Add(l.keywords, T.S("sub"));
  T.Add(l.keywords, T.S("substr"));
  T.Add(l.keywords, T.S("symlink"));
  T.Add(l.keywords, T.S("syscall"));
  T.Add(l.keywords, T.S("sysopen"));
  T.Add(l.keywords, T.S("sysread"));
  T.Add(l.keywords, T.S("sysseek"));
  T.Add(l.keywords, T.S("system"));
  T.Add(l.keywords, T.S("syswrite"));
  T.Add(l.keywords, T.S("tell"));
  T.Add(l.keywords, T.S("telldir"));
  T.Add(l.keywords, T.S("tie"));
  T.Add(l.keywords, T.S("tied"));
  T.Add(l.keywords, T.S("time"));
  T.Add(l.keywords, T.S("times"));
  T.Add(l.keywords, T.S("truncate"));
  T.Add(l.keywords, T.S("unimport"));
  T.Add(l.keywords, T.S("uc"));
  T.Add(l.keywords, T.S("ucfirst"));
  T.Add(l.keywords, T.S("umask"));
  T.Add(l.keywords, T.S("undef"));
  T.Add(l.keywords, T.S("unlink"));
  T.Add(l.keywords, T.S("unpack"));
  T.Add(l.keywords, T.S("unshift"));
  T.Add(l.keywords, T.S("untie"));
  T.Add(l.keywords, T.S("use"));
  T.Add(l.keywords, T.S("utime"));
  T.Add(l.keywords, T.S("values"));
  T.Add(l.keywords, T.S("vec"));
  T.Add(l.keywords, T.S("VERSION"));
  T.Add(l.keywords, T.S("wait"));
  T.Add(l.keywords, T.S("waitpid"));
  T.Add(l.keywords, T.S("wantarray"));
  T.Add(l.keywords, T.S("warn"));
  T.Add(l.keywords, T.S("write"));
  T.Add(l.keywords, T.S("lt"));
  T.Add(l.keywords, T.S("gt"));
  T.Add(l.keywords, T.S("eq"));
  T.Add(l.keywords, T.S("ne"));
  T.Add(l.keywords, T.S("cmp"));
  T.Add(l.keywords, T.S("le"));
  T.Add(l.keywords, T.S("ge"));
  T.Add(l.keywords, T.S("__DATA__"));
  T.Add(l.keywords, T.S("__END__"));
  T.Add(l.keywords, T.S("__FILE__"));
  T.Add(l.keywords, T.S("__LINE__"));
  T.Add(l.keywords, T.S("__PACKAGE__"));
  T.Add(l.keywords, T.S("ARGV"));
  T.Add(l.keywords, T.S("ARGVOUT"));
  T.Add(l.keywords, T.S("STDERR"));
  T.Add(l.keywords, T.S("STDIN"));
  T.Add(l.keywords, T.S("STDOUT"));
  T.Add(l.keywords, T.S("DATAattributes"));
  T.Add(l.keywords, T.S("autouse"));
  T.Add(l.keywords, T.S("base"));
  T.Add(l.keywords, T.S("blib"));
  T.Add(l.keywords, T.S("bytes"));
  T.Add(l.keywords, T.S("constant"));
  T.Add(l.keywords, T.S("charnames"));
  T.Add(l.keywords, T.S("diagnostics"));
  T.Add(l.keywords, T.S("fields"));
  T.Add(l.keywords, T.S("filetest"));
  T.Add(l.keywords, T.S("integer"));
  T.Add(l.keywords, T.S("less"));
  T.Add(l.keywords, T.S("lib"));
  T.Add(l.keywords, T.S("locale"));
  T.Add(l.keywords, T.S("ops"));
  T.Add(l.keywords, T.S("overload"));
  T.Add(l.keywords, T.S("re"));
  T.Add(l.keywords, T.S("sigtrap"));
  T.Add(l.keywords, T.S("strict"));
  T.Add(l.keywords, T.S("subs"));
  T.Add(l.keywords, T.S("utf8"));
  T.Add(l.keywords, T.S("vars"));
  T.Add(l.keywords, T.S("warnings"));
  T.Add(l.keywords, T.S("and"));
  T.Add(l.keywords, T.S("or"));
  T.Add(l.keywords, T.S("xor"));
  T.Add(l.keywords, T.S("not"));
  T.Add(l.keywords, T.S("x"));
  T.Add(l.keywords, T.S("if"));
  T.Add(l.keywords, T.S("elsif"));
  T.Add(l.keywords, T.S("else"));
  T.Add(l.keywords, T.S("unless"));
  T.Add(l.keywords, T.S("while"));
  T.Add(l.keywords, T.S("for"));
  T.Add(l.keywords, T.S("foreach"));
  T.Add(l.keywords, T.S("continue"));
  T.Add(l.keywords, T.S("until"));
  T.Add(l.keywords, T.S("AUTOLOAD"));
  T.Add(l.keywords, T.S("BEGIN"));
  T.Add(l.keywords, T.S("CHECK"));
  T.Add(l.keywords, T.S("END"));
  T.Add(l.keywords, T.S("DESTROY"));
  T.Add(l.keywords, T.S("INIT"));
  T.Add(l.keywords, T.S("CORE"));
  T.Add(l.keywords, T.S("GLOBAL"));
  T.Add(l.keywords, T.S("UNIVERSAL"));
  T.Add(l.keywords, T.S("SUPER"));
  T.Add(l.keywords, T.S("TIESCALAR"));
  T.Add(l.keywords, T.S("FETCH"));
  T.Add(l.keywords, T.S("STORE"));
  T.Add(l.keywords, T.S("TIEARRAY"));
  T.Add(l.keywords, T.S("FETCHSIZE"));
  T.Add(l.keywords, T.S("STORESIZE"));
  T.Add(l.keywords, T.S("EXISTS"));
  T.Add(l.keywords, T.S("DELETE"));
  T.Add(l.keywords, T.S("CLEAR"));
  T.Add(l.keywords, T.S("PUSH"));
  T.Add(l.keywords, T.S("POP"));
  T.Add(l.keywords, T.S("SHIFT"));
  T.Add(l.keywords, T.S("UNSHIFT"));
  T.Add(l.keywords, T.S("SPLICE"));
  T.Add(l.keywords, T.S("EXTEND"));
  T.Add(l.keywords, T.S("TIEHASH"));
  T.Add(l.keywords, T.S("FIRSTKEY"));
  T.Add(l.keywords, T.S("NEXTKEYTIEHANDLE"));
  T.Add(l.keywords, T.S("PRINT"));
  T.Add(l.keywords, T.S("PRINTF"));
  T.Add(l.keywords, T.S("WRITE"));
  T.Add(l.keywords, T.S("READLINE"));
  T.Add(l.keywords, T.S("GETC"));
  T.Add(l.keywords, T.S("READ"));
  T.Add(l.keywords, T.S("CLOSE"));
  T.Add(l.keywords, T.S("BINMODE"));
  T.Add(l.keywords, T.S("OPEN"));
  T.Add(l.keywords, T.S("EOF"));
  T.Add(l.keywords, T.S("FILENO"));
  T.Add(l.keywords, T.S("SEEK"));
  T.Add(l.keywords, T.S("TELL"));
  RETURN l
END MakePerlLanguage;

(* PodLanguage *)
PROCEDURE MakePodLanguage(): T.Language;
  VAR l: T.Language;
BEGIN
  NEW(l);
  T.Add(l.names, T.S("Pod"));
  T.Add(l.names, T.S("pod"));
  T.Add(l.names, T.S("POD"));
  l.setupFile := T.S("pod");
  l.langSym := T.S("@Pod");
  l.noMatch := T.noMatchPrint;
  T.AddToken(l, PodVerbatimLineToken);
  T.AddToken(l, PodEmptyLineToken);
  T.AddToken(l, PodIgnoreToken);
  T.AddToken(l, PodHeading1Token);
  T.AddToken(l, PodHeading2Token);
  T.AddToken(l, PodHeading3Token);
  T.AddToken(l, PodOverToken);
  T.AddToken(l, PodItemToken);
  T.AddToken(l, PodBackToken);
  T.AddToken(l, PodItemBullet);
  T.AddToken(l, PodItem0);
  T.AddToken(l, PodItem1);
  T.AddToken(l, PodItem2);
  T.AddToken(l, PodItem3);
  T.AddToken(l, PodItem4);
  T.AddToken(l, PodItem5);
  T.AddToken(l, PodItem6);
  T.AddToken(l, PodItem7);
  T.AddToken(l, PodItem8);
  T.AddToken(l, PodItem9);
  T.AddToken(l, PodForToken);
  T.AddToken(l, PodBeginToken);
  T.AddToken(l, PodBeginLoutToken);
  T.AddToken(l, PodItalicToken);
  T.AddToken(l, PodBoldToken);
  T.AddToken(l, PodCodeToken);
  T.AddToken(l, PodFileToken);
  T.AddToken(l, PodNoBreakToken);
  T.AddToken(l, PodLinkToken);
  T.AddToken(l, PodIndexToken);
  T.AddToken(l, PodZeroToken);
  T.AddToken(l, PodLessThanToken);
  T.AddToken(l, PodGreaterThanToken);
  T.AddToken(l, PodSlashToken);
  T.AddToken(l, PodVerbarToken);
  T.AddToken(l, PE00);
  T.AddToken(l, PE03);
  T.AddToken(l, PE04);
  T.AddToken(l, PE05);
  T.AddToken(l, PE06);
  T.AddToken(l, PE07);
  T.AddToken(l, PE08);
  T.AddToken(l, PE09);
  T.AddToken(l, PE10);
  T.AddToken(l, PE11);
  T.AddToken(l, PE12);
  T.AddToken(l, PE13);
  T.AddToken(l, PE14);
  T.AddToken(l, PE15);
  T.AddToken(l, PE16);
  T.AddToken(l, PE17);
  T.AddToken(l, PE18);
  T.AddToken(l, PE19);
  T.AddToken(l, PE20);
  T.AddToken(l, PE21);
  T.AddToken(l, PE22);
  T.AddToken(l, PE23);
  T.AddToken(l, PE24);
  T.AddToken(l, PE25);
  T.AddToken(l, PE26);
  T.AddToken(l, PE27);
  T.AddToken(l, PE28);
  T.AddToken(l, PE29);
  T.AddToken(l, PE30);
  T.AddToken(l, PE31);
  T.AddToken(l, PE32);
  T.AddToken(l, PE33);
  T.AddToken(l, PE34);
  T.AddToken(l, PE35);
  T.AddToken(l, PE36);
  T.AddToken(l, PE37);
  T.AddToken(l, PE38);
  T.AddToken(l, PE39);
  T.AddToken(l, PE40);
  T.AddToken(l, PE41);
  T.AddToken(l, PE42);
  T.AddToken(l, PE43);
  T.AddToken(l, PE44);
  T.AddToken(l, PE45);
  T.AddToken(l, PE46);
  T.AddToken(l, PE47);
  T.AddToken(l, PE48);
  T.AddToken(l, PE49);
  T.AddToken(l, PE50);
  T.AddToken(l, PE51);
  T.AddToken(l, PE52);
  T.AddToken(l, PE53);
  T.AddToken(l, PE54);
  T.AddToken(l, PE55);
  T.AddToken(l, PE56);
  T.AddToken(l, PE57);
  T.AddToken(l, PE58);
  T.AddToken(l, PE59);
  T.AddToken(l, PE60);
  T.AddToken(l, PE61);
  T.AddToken(l, PE62);
  T.AddToken(l, PE63);
  T.AddToken(l, PE64);
  T.AddToken(l, PE65);
  T.AddToken(l, PE66);
  T.AddToken(l, PE67);
  T.AddToken(l, PE68);
  T.AddToken(l, PE69);
  T.AddToken(l, PE70);
  T.AddToken(l, PE71);
  T.AddToken(l, PE72);
  T.AddToken(l, PE73);
  T.AddToken(l, PE74);
  T.AddToken(l, PE75);
  T.AddToken(l, PE76);
  T.AddToken(l, PE77);
  T.AddToken(l, PE78);
  T.AddToken(l, PE79);
  T.AddToken(l, PE80);
  T.AddToken(l, PE81);
  T.AddToken(l, PE82);
  T.AddToken(l, PE83);
  T.AddToken(l, PE84);
  T.AddToken(l, PE85);
  T.AddToken(l, PE86);
  T.AddToken(l, PE87);
  T.AddToken(l, PE88);
  T.AddToken(l, PE89);
  T.AddToken(l, PE90);
  T.AddToken(l, PE91);
  T.AddToken(l, PE92);
  T.AddToken(l, PE93);
  T.AddToken(l, PE94);
  T.AddToken(l, PE95);
  T.AddToken(l, PE96);
  T.AddToken(l, PE97);
  T.AddToken(l, PE98);
  T.AddToken(l, PE99);
  T.AddToken(l, PodNumCharToken);
  RETURN l
END MakePodLanguage;

(* JavaScriptLanguage *)
PROCEDURE MakeJavaScriptLanguage(): T.Language;
  VAR l: T.Language;
BEGIN
  NEW(l);
  T.Add(l.names, T.S("JavaScript"));
  T.Add(l.names, T.S("javascript"));
  l.setupFile := T.S("javascript");
  l.langSym := T.S("@JavaScript");
  l.noMatch := T.noMatchError;
  T.AddToken(l, CStringToken);
  T.AddToken(l, PythonSnglStringToken);
  T.AddToken(l, IdentifierToken);
  T.AddToken(l, MinusToken);
  T.AddToken(l, NumberToken);
  T.AddToken(l, CCommentToken);
  T.AddToken(l, CPPCommentToken);
  T.AddToken(l, CPPCommentEscapeToken);
  T.AddToken(l, AmpersandToken);
  T.AddToken(l, ExclamationToken);
  T.AddToken(l, PercentToken);
  T.AddToken(l, HatToken);
  T.AddToken(l, SlashToken);
  T.AddToken(l, BackSlashToken);
  T.AddToken(l, LeftParenToken);
  T.AddToken(l, RightParenToken);
  T.AddToken(l, LeftBraceToken);
  T.AddToken(l, RightBraceToken);
  T.AddToken(l, BarToken);
  T.AddToken(l, LeftBracketToken);
  T.AddToken(l, RightBracketToken);
  T.AddToken(l, SemicolonToken);
  T.AddToken(l, ColonToken);
  T.AddToken(l, CommaToken);
  T.AddToken(l, DotToken);
  T.AddToken(l, DollarToken);
  T.AddToken(l, PythonBitLeftShiftToken);
  T.AddToken(l, PythonBitRightShiftToken);
  T.AddToken(l, PlusToken);
  T.AddToken(l, EqualToken);
  T.AddToken(l, LessToken);
  T.AddToken(l, GreaterToken);
  T.AddToken(l, LessEqualToken);
  T.AddToken(l, GreaterEqualToken);
  T.AddToken(l, CNotEqualToken);
  T.AddToken(l, QuestionToken);
  T.Add(l.keywords, T.S("break"));
  T.Add(l.keywords, T.S("case"));
  T.Add(l.keywords, T.S("catch"));
  T.Add(l.keywords, T.S("class"));
  T.Add(l.keywords, T.S("const"));
  T.Add(l.keywords, T.S("continue"));
  T.Add(l.keywords, T.S("debugger"));
  T.Add(l.keywords, T.S("default"));
  T.Add(l.keywords, T.S("delete"));
  T.Add(l.keywords, T.S("do"));
  T.Add(l.keywords, T.S("else"));
  T.Add(l.keywords, T.S("enum"));
  T.Add(l.keywords, T.S("export"));
  T.Add(l.keywords, T.S("extends"));
  T.Add(l.keywords, T.S("finally"));
  T.Add(l.keywords, T.S("for"));
  T.Add(l.keywords, T.S("function"));
  T.Add(l.keywords, T.S("if"));
  T.Add(l.keywords, T.S("implements"));
  T.Add(l.keywords, T.S("import"));
  T.Add(l.keywords, T.S("in"));
  T.Add(l.keywords, T.S("instanceof"));
  T.Add(l.keywords, T.S("interface"));
  T.Add(l.keywords, T.S("let"));
  T.Add(l.keywords, T.S("new"));
  T.Add(l.keywords, T.S("package"));
  T.Add(l.keywords, T.S("private"));
  T.Add(l.keywords, T.S("protected"));
  T.Add(l.keywords, T.S("public"));
  T.Add(l.keywords, T.S("return"));
  T.Add(l.keywords, T.S("static"));
  T.Add(l.keywords, T.S("super"));
  T.Add(l.keywords, T.S("switch"));
  T.Add(l.keywords, T.S("this"));
  T.Add(l.keywords, T.S("throw"));
  T.Add(l.keywords, T.S("try"));
  T.Add(l.keywords, T.S("typeof"));
  T.Add(l.keywords, T.S("var"));
  T.Add(l.keywords, T.S("void"));
  T.Add(l.keywords, T.S("while"));
  T.Add(l.keywords, T.S("with"));
  T.Add(l.keywords, T.S("yield"));
  RETURN l
END MakeJavaScriptLanguage;

(* TclLanguage *)
PROCEDURE MakeTclLanguage(): T.Language;
  VAR l: T.Language;
BEGIN
  NEW(l);
  T.Add(l.names, T.S("Tcl"));
  T.Add(l.names, T.S("tcl"));
  l.setupFile := T.S("tcl");
  l.langSym := T.S("@Tcl");
  l.noMatch := T.noMatchError;
  T.AddToken(l, CStringToken);
  T.AddToken(l, PythonSnglStringToken);
  T.AddToken(l, IdentifierToken);
  T.AddToken(l, MinusToken);
  T.AddToken(l, NumberToken);
  T.AddToken(l, PythonCommentToken);
  T.AddToken(l, PythonCommentEscapeToken);
  T.AddToken(l, ExclamationToken);
  T.AddToken(l, PercentToken);
  T.AddToken(l, HatToken);
  T.AddToken(l, AmpersandToken);
  T.AddToken(l, SlashToken);
  T.AddToken(l, BackSlashToken);
  T.AddToken(l, LeftParenToken);
  T.AddToken(l, RightParenToken);
  T.AddToken(l, LeftBraceToken);
  T.AddToken(l, RightBraceToken);
  T.AddToken(l, BarToken);
  T.AddToken(l, CircumToken);
  T.AddToken(l, LeftBracketToken);
  T.AddToken(l, RightBracketToken);
  T.AddToken(l, DollarToken);
  T.AddToken(l, CommaToken);
  T.AddToken(l, PlusToken);
  T.AddToken(l, EqualToken);
  T.AddToken(l, LessToken);
  T.AddToken(l, GreaterToken);
  T.AddToken(l, LessEqualToken);
  T.AddToken(l, GreaterEqualToken);
  T.AddToken(l, CNotEqualToken);
  T.AddToken(l, QuestionToken);
  T.AddToken(l, ColonToken);
  T.AddToken(l, DotToken);
  T.Add(l.keywords, T.S("after"));
  T.Add(l.keywords, T.S("append"));
  T.Add(l.keywords, T.S("apply"));
  T.Add(l.keywords, T.S("array"));
  T.Add(l.keywords, T.S("auto_execok"));
  T.Add(l.keywords, T.S("auto_import"));
  T.Add(l.keywords, T.S("auto_load"));
  T.Add(l.keywords, T.S("auto_mkindex"));
  T.Add(l.keywords, T.S("auto_mkindex_old"));
  T.Add(l.keywords, T.S("auto_qualify"));
  T.Add(l.keywords, T.S("auto_reset"));
  T.Add(l.keywords, T.S("bgerror"));
  T.Add(l.keywords, T.S("binary"));
  T.Add(l.keywords, T.S("catch"));
  T.Add(l.keywords, T.S("cd"));
  T.Add(l.keywords, T.S("chan"));
  T.Add(l.keywords, T.S("clock"));
  T.Add(l.keywords, T.S("close"));
  T.Add(l.keywords, T.S("concat"));
  T.Add(l.keywords, T.S("coroutine"));
  T.Add(l.keywords, T.S("dde"));
  T.Add(l.keywords, T.S("dict"));
  T.Add(l.keywords, T.S("encoding"));
  T.Add(l.keywords, T.S("eof"));
  T.Add(l.keywords, T.S("error"));
  T.Add(l.keywords, T.S("eval"));
  T.Add(l.keywords, T.S("exec"));
  T.Add(l.keywords, T.S("exit"));
  T.Add(l.keywords, T.S("expr"));
  T.Add(l.keywords, T.S("fblocked"));
  T.Add(l.keywords, T.S("fconfigure"));
  T.Add(l.keywords, T.S("fcopy"));
  T.Add(l.keywords, T.S("file"));
  T.Add(l.keywords, T.S("fileevent"));
  T.Add(l.keywords, T.S("filename"));
  T.Add(l.keywords, T.S("flush"));
  T.Add(l.keywords, T.S("format"));
  T.Add(l.keywords, T.S("gets"));
  T.Add(l.keywords, T.S("glob"));
  T.Add(l.keywords, T.S("global"));
  T.Add(l.keywords, T.S("history"));
  T.Add(l.keywords, T.S("incr"));
  T.Add(l.keywords, T.S("info"));
  T.Add(l.keywords, T.S("interp"));
  T.Add(l.keywords, T.S("join"));
  T.Add(l.keywords, T.S("lappend"));
  T.Add(l.keywords, T.S("lassign"));
  T.Add(l.keywords, T.S("lindex"));
  T.Add(l.keywords, T.S("linsert"));
  T.Add(l.keywords, T.S("list"));
  T.Add(l.keywords, T.S("llength"));
  T.Add(l.keywords, T.S("load"));
  T.Add(l.keywords, T.S("lrange"));
  T.Add(l.keywords, T.S("lrepeat"));
  T.Add(l.keywords, T.S("lreplace"));
  T.Add(l.keywords, T.S("lreverse"));
  T.Add(l.keywords, T.S("lsearch"));
  T.Add(l.keywords, T.S("lset"));
  T.Add(l.keywords, T.S("lsort"));
  T.Add(l.keywords, T.S("memory"));
  T.Add(l.keywords, T.S("my"));
  T.Add(l.keywords, T.S("namespace"));
  T.Add(l.keywords, T.S("oo::copy"));
  T.Add(l.keywords, T.S("oo::define"));
  T.Add(l.keywords, T.S("oo::objdefine"));
  T.Add(l.keywords, T.S("open"));
  T.Add(l.keywords, T.S("package"));
  T.Add(l.keywords, T.S("parray"));
  T.Add(l.keywords, T.S("pid"));
  T.Add(l.keywords, T.S("proc"));
  T.Add(l.keywords, T.S("puts"));
  T.Add(l.keywords, T.S("pwd"));
  T.Add(l.keywords, T.S("read"));
  T.Add(l.keywords, T.S("regexp"));
  T.Add(l.keywords, T.S("registry"));
  T.Add(l.keywords, T.S("regsub"));
  T.Add(l.keywords, T.S("rename"));
  T.Add(l.keywords, T.S("return"));
  T.Add(l.keywords, T.S("scan"));
  T.Add(l.keywords, T.S("seek"));
  T.Add(l.keywords, T.S("self"));
  T.Add(l.keywords, T.S("set"));
  T.Add(l.keywords, T.S("socket"));
  T.Add(l.keywords, T.S("source"));
  T.Add(l.keywords, T.S("split"));
  T.Add(l.keywords, T.S("string"));
  T.Add(l.keywords, T.S("subst"));
  T.Add(l.keywords, T.S("tailcall"));
  T.Add(l.keywords, T.S("tcl_endOfWord"));
  T.Add(l.keywords, T.S("tcl_findLibrary"));
  T.Add(l.keywords, T.S("tcl_startOfNextWord"));
  T.Add(l.keywords, T.S("tcl_startOfPreviousWord"));
  T.Add(l.keywords, T.S("tcl_wordBreakAfter"));
  T.Add(l.keywords, T.S("tcl_wordBreakBefore"));
  T.Add(l.keywords, T.S("tell"));
  T.Add(l.keywords, T.S("throw"));
  T.Add(l.keywords, T.S("time"));
  T.Add(l.keywords, T.S("trace"));
  T.Add(l.keywords, T.S("unknown"));
  T.Add(l.keywords, T.S("unload"));
  T.Add(l.keywords, T.S("unset"));
  T.Add(l.keywords, T.S("update"));
  T.Add(l.keywords, T.S("uplevel"));
  T.Add(l.keywords, T.S("upvar"));
  T.Add(l.keywords, T.S("variable"));
  T.Add(l.keywords, T.S("vwait"));
  T.Add(l.keywords, T.S("yield"));
  RETURN l
END MakeTclLanguage;

BEGIN
  pairFirst[0] := T.S("("); pairSecond[0] := T.S(")");
  pairFirst[1] := T.S("{"); pairSecond[1] := T.S("}");
  pairFirst[2] := T.S("["); pairSecond[2] := T.S("]");
  pairFirst[3] := T.S("<"); pairSecond[3] := T.S(">");
  AllPrintable := T.S(" !\042#$%&'()*+,-./0123456789:;<=>?@[\134]^_`\134{|}~ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz\240\241\242\243\244\245\246\247\250\251\252\253\254\255\256\257\260\261\262\263\264\265\266\267\270\271\272\273\274\275\276\277\300\301\302\303\304\305\306\307\310\311\312\313\314\315\316\317\320\321\322\323\324\325\326\327\330\331\332\333\334\335\336\337\340\341\342\343\344\345\346\347\350\351\352\353\354\355\356\357\360\361\362\363\364\365\366\367\370\371\372\373\374\375\376\377");
  AllPrintablePlusNL := T.S(" !\042#$%&'()*+,-./0123456789:;<=>?@[\134]^_`\134{|}~ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz\012\240\241\242\243\244\245\246\247\250\251\252\253\254\255\256\257\260\261\262\263\264\265\266\267\270\271\272\273\274\275\276\277\300\301\302\303\304\305\306\307\310\311\312\313\314\315\316\317\320\321\322\323\324\325\326\327\330\331\332\333\334\335\336\337\340\341\342\343\344\345\346\347\350\351\352\353\354\355\356\357\360\361\362\363\364\365\366\367\370\371\372\373\374\375\376\377");
  AllPrintablePlusTab := T.S(" !\042#$%&'()*+,-./0123456789:;<=>?@[\134]^_`\134{|}~ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz\011\240\241\242\243\244\245\246\247\250\251\252\253\254\255\256\257\260\261\262\263\264\265\266\267\270\271\272\273\274\275\276\277\300\301\302\303\304\305\306\307\310\311\312\313\314\315\316\317\320\321\322\323\324\325\326\327\330\331\332\333\334\335\336\337\340\341\342\343\344\345\346\347\350\351\352\353\354\355\356\357\360\361\362\363\364\365\366\367\370\371\372\373\374\375\376\377");
  AllPrintableTabNL := T.S(" !\042#$%&'()*+,-./0123456789:;<=>?@[\134]^_`\134{|}~ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz\012\011\240\241\242\243\244\245\246\247\250\251\252\253\254\255\256\257\260\261\262\263\264\265\266\267\270\271\272\273\274\275\276\277\300\301\302\303\304\305\306\307\310\311\312\313\314\315\316\317\320\321\322\323\324\325\326\327\330\331\332\333\334\335\336\337\340\341\342\343\344\345\346\347\350\351\352\353\354\355\356\357\360\361\362\363\364\365\366\367\370\371\372\373\374\375\376\377");
  AllPrintableTabNLFF := T.S(" !\042#$%&'()*+,-./0123456789:;<=>?@[\134]^_`\134{|}~ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz\012\011\014\240\241\242\243\244\245\246\247\250\251\252\253\254\255\256\257\260\261\262\263\264\265\266\267\270\271\272\273\274\275\276\277\300\301\302\303\304\305\306\307\310\311\312\313\314\315\316\317\320\321\322\323\324\325\326\327\330\331\332\333\334\335\336\337\340\341\342\343\344\345\346\347\350\351\352\353\354\355\356\357\360\361\362\363\364\365\366\367\370\371\372\373\374\375\376\377");
  Letters := T.S("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz");
  lowercaseLetters := T.S("abcdefghijklmnopqrstuvwxyz");
  uppercaseLetters := T.S("ABCDEFGHIJKLMNOPQRSTUVWXYZ");
  Letter_Digit := T.S("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_0123456789");
  Letter_Digit_Quotes := T.S("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_0123456789`'");
  HaskellOpCharacters := T.S("!#$%&*+./<=>?^|:-~");
  NonpareilOperatorPunct := T.S("@$%^&*=+|<>/?`");
  Ruby_Methodname := T.S("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_0123456789?!=");
  MakeCStringToken;
  MakeCCharacterToken;
  MakeEiffelStringToken;
  MakeEiffelCharacterToken;
  MakePythonDblStringToken;
  MakePythonSnglStringToken;
  MakePythonTriSnglStringToken;
  MakePythonTriDblStringToken;
  MakeHaskellStringToken;
  MakeHaskellCharacterToken;
  MakeIdentifierToken;
  MakeHaskellIdentifierToken;
  MakeNumberToken;
  MakeNonpareilOperatorToken;
  MakeHaskellOperatorToken;
  MakeCCommentToken;
  MakeCPPCommentToken;
  MakeEiffelCommentToken;
  MakeBlueCommentToken;
  MakeNonpareilCommentToken;
  MakePythonCommentToken;
  MakeHaskellLineCommentToken;
  MakeHaskellCommentToken;
  MakeCCommentEscapeToken;
  MakeCPPCommentEscapeToken;
  MakeEiffelCommentEscapeToken;
  MakeBlueCommentEscapeToken;
  MakePythonCommentEscapeToken;
  MakeHaskellCommentEscapeToken;
  MakeHaskellLineCommentEscapeToken;
  MakeHashToken;
  MakeExclamationToken;
  MakePercentToken;
  MakeHatToken;
  MakeAmpersandToken;
  MakeSlashToken;
  MakeArrowToken;
  MakeBackSlashToken;
  MakeLeftParenToken;
  MakeRightParenToken;
  MakePlusToken;
  MakeEqualToken;
  MakeLeftBraceToken;
  MakeRightBraceToken;
  MakeBarToken;
  MakeCircumToken;
  MakeLeftBracketToken;
  MakeLeftBracketBarToken;
  MakeRightBracketToken;
  MakeRightBracketBarToken;
  MakeSemicolonToken;
  MakeColonToken;
  MakeLessToken;
  MakeGreaterToken;
  MakeQuestionToken;
  MakeCommaToken;
  MakeDotToken;
  MakeDotDotToken;
  MakeDotDotDotToken;
  MakeLessEqualToken;
  MakeGreaterEqualToken;
  MakeCNotEqualToken;
  MakeEiffelNotEqualToken;
  MakeBlueNotEqualToken;
  MakeAssignToken;
  MakeQuestionAssignToken;
  MakeDollarToken;
  MakeImpliesToken;
  MakeLeftArrowToken;
  MakeHaskellLambdaToken;
  MakeHaskellAtPatternToken;
  MakeDoubleColonToken;
  MakeFunctionCompositionToken;
  MakeHaskellEquivalenceToken;
  MakeHaskellConcatenationToken;
  MakeEqvToken;
  MakeHaskellOrToken;
  MakeHaskellAndToken;
  MakePythonPowerToken;
  MakePythonBitLeftShiftToken;
  MakePythonBitRightShiftToken;
  MakePythonBacktickToken;
  MakePythonDecoratorToken;
  MakeStarToken;
  MakeMinusToken;
  MakeEiffelDotToken;
  MakeNonpareilDotDotToken;
  MakeNonpareilExclamationToken;
  MakeHaskellColonToken;
  MakeRubyIdentifierToken;
  MakeRubyGenDelimStringToken;
  MakeRSLIdentifierToken;
  MakeRSLProductToken;
  MakeRSLPartialMapToken;
  MakeRSLAndToken;
  MakeRSLAlwaysToken;
  MakeRSLIsInToken;
  MakeRSLSubsetToken;
  MakeRSLUnionToken;
  MakeRSLListStartToken;
  MakeRSLParToken;
  MakeRSLIntChoiceToken;
  MakeRSLTurnstileToken;
  MakeRSLListToken;
  MakeRSLPartialFnToken;
  MakeRSLRelationToken;
  MakeRSLOrToken;
  MakeRSLNotIsInToken;
  MakeRSLProperSuperToken;
  MakeRSLInterToken;
  MakeRSLListEndToken;
  MakeRSLInterlockToken;
  MakeRSLLambdaToken;
  MakeRSLImplRelToken;
  MakeRSLInfListToken;
  MakeRSLMapToken;
  MakeRSLSTToken;
  MakeRSLNotEqualToken;
  MakeRSLPowerToken;
  MakeRSLProperSubsetToken;
  MakeRSLSupersetToken;
  MakeRSLOverrideToken;
  MakeRSLMapletToken;
  MakeRSLExtChoiceToken;
  MakeRSLApplyToken;
  MakeRSLImplExprToken;
  MakeRSLPrimeToken;
  MakeRSLExistsOneToken;
  MakePerlSingleQuoteStringToken;
  MakePerlDoubleQuoteStringToken;
  MakePerlBackQuoteStringToken;
  MakePerlQTypeStringToken;
  MakePerlSTypeStringToken;
  MakePerlRegExpLPar;
  MakePerlRegExpEq;
  MakePerlRegExpMatch;
  MakePerlRegExpNoMatch;
  MakePerlRegExpSplit;
  MakePerlRegExpIf;
  MakePerlRegExpAnd;
  MakePerlRegExpAnd2;
  MakePerlRegExpOr;
  MakePerlRegExpOr2;
  MakePerlRegExpXor;
  MakePerlRegExpNot;
  MakePerlRegExpNot2;
  MakePerlRegExpUnless;
  MakePerlRegExpFor;
  MakePerlRegExpForEach;
  MakePerlRegExpWhile;
  MakePerlRegExpStartLineToken;
  MakeHereEOTuq;
  MakeHereEOTdq;
  MakeHereEOTfq;
  MakeHereEOTbq;
  MakeHereEOFuq;
  MakeHereEOFdq;
  MakeHereEOFfq;
  MakeHereEOFbq;
  MakeHereENDuq;
  MakeHereENDdq;
  MakeHereENDfq;
  MakeHereENDbq;
  MakeHereBLAuq;
  MakeHereBLAdq;
  MakeHereBLAfq;
  MakeHereBLAbq;
  MakePerlIdentifierToken;
  MakePerlSpecialIdentifierToken;
  MakePerlLiteralNumberToken;
  MakePerlHexNumberToken;
  MakePerlBinaryNumberToken;
  MakePerlCommentToken;
  MakePerlCommentEscapeToken;
  MakePerlPodToken;
  MakePerlIncrementToken;
  MakePerlDecrementToken;
  MakePerlExponentiateToken;
  MakePerlMatchToken;
  MakePerlNotMatchToken;
  MakePerlEqualToken;
  MakePerlAssignToken;
  MakePerlBitLeftShiftToken;
  MakePerlBitRightShiftToken;
  MakePerlSpaceshipToken;
  MakePerlAndToken;
  MakePerlOrToken;
  MakePerlRange2Token;
  MakePerlRange3Token;
  MakePerlFileTestrToken;
  MakePerlFileTestwToken;
  MakePerlFileTestxToken;
  MakePerlFileTestoToken;
  MakePerlFileTestRToken;
  MakePerlFileTestWToken;
  MakePerlFileTestXToken;
  MakePerlFileTestOToken;
  MakePerlFileTesteToken;
  MakePerlFileTestzToken;
  MakePerlFileTestsToken;
  MakePerlFileTestfToken;
  MakePerlFileTestdToken;
  MakePerlFileTestlToken;
  MakePerlFileTestpToken;
  MakePerlFileTestSToken;
  MakePerlFileTestbToken;
  MakePerlFileTestcToken;
  MakePerlFileTesttToken;
  MakePerlFileTestuToken;
  MakePerlFileTestgToken;
  MakePerlFileTestkToken;
  MakePerlFileTestTToken;
  MakePerlFileTestBToken;
  MakePerlFileTestMToken;
  MakePerlFileTestAToken;
  MakePerlFileTestCToken;
  MakePodVerbatimLineToken;
  MakePodEmptyLineToken;
  MakePodIgnoreToken;
  MakePodHeading1Token;
  MakePodHeading2Token;
  MakePodHeading3Token;
  MakePodOverToken;
  MakePodItemToken;
  MakePodBackToken;
  MakePodItemBullet;
  MakePodItem0;
  MakePodItem1;
  MakePodItem2;
  MakePodItem3;
  MakePodItem4;
  MakePodItem5;
  MakePodItem6;
  MakePodItem7;
  MakePodItem8;
  MakePodItem9;
  MakePodForToken;
  MakePodBeginToken;
  MakePodBeginLoutToken;
  MakePodItalicToken;
  MakePodBoldToken;
  MakePodNoBreakToken;
  MakePodCodeToken;
  MakePodFileToken;
  MakePodLinkToken;
  MakePodIndexToken;
  MakePodZeroToken;
  MakePodNumCharToken;
  MakePodLessThanToken;
  MakePodGreaterThanToken;
  MakePodSlashToken;
  MakePodVerbarToken;
  MakePE00;
  MakePE03;
  MakePE04;
  MakePE05;
  MakePE06;
  MakePE07;
  MakePE08;
  MakePE09;
  MakePE10;
  MakePE11;
  MakePE12;
  MakePE13;
  MakePE14;
  MakePE15;
  MakePE16;
  MakePE17;
  MakePE18;
  MakePE19;
  MakePE20;
  MakePE21;
  MakePE22;
  MakePE23;
  MakePE24;
  MakePE25;
  MakePE26;
  MakePE27;
  MakePE28;
  MakePE29;
  MakePE30;
  MakePE31;
  MakePE32;
  MakePE33;
  MakePE34;
  MakePE35;
  MakePE36;
  MakePE37;
  MakePE38;
  MakePE39;
  MakePE40;
  MakePE41;
  MakePE42;
  MakePE43;
  MakePE44;
  MakePE45;
  MakePE46;
  MakePE47;
  MakePE48;
  MakePE49;
  MakePE50;
  MakePE51;
  MakePE52;
  MakePE53;
  MakePE54;
  MakePE55;
  MakePE56;
  MakePE57;
  MakePE58;
  MakePE59;
  MakePE60;
  MakePE61;
  MakePE62;
  MakePE63;
  MakePE64;
  MakePE65;
  MakePE66;
  MakePE67;
  MakePE68;
  MakePE69;
  MakePE70;
  MakePE71;
  MakePE72;
  MakePE73;
  MakePE74;
  MakePE75;
  MakePE76;
  MakePE77;
  MakePE78;
  MakePE79;
  MakePE80;
  MakePE81;
  MakePE82;
  MakePE83;
  MakePE84;
  MakePE85;
  MakePE86;
  MakePE87;
  MakePE88;
  MakePE89;
  MakePE90;
  MakePE91;
  MakePE92;
  MakePE93;
  MakePE94;
  MakePE95;
  MakePE96;
  MakePE97;
  MakePE98;
  MakePE99;
  languages[0] := MakeBlueLanguage();
  languages[1] := MakeCLanguage();
  languages[2] := MakeEiffelLanguage();
  languages[3] := MakeHaskellLanguage();
  languages[4] := MakeJavaLanguage();
  languages[5] := MakeJavaScriptLanguage();
  languages[6] := MakeNonpareilLanguage();
  languages[7] := MakePerlLanguage();
  languages[8] := MakePodLanguage();
  languages[9] := MakePythonLanguage();
  languages[10] := MakeRSLLanguage();
  languages[11] := MakeRubyLanguage();
  languages[12] := MakeTclLanguage()
END PrgTables.
