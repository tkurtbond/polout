MODULE LoutKeywords;
(* LoutKeywords: the names of Lout's primitives, its predefined
   parameters and its other fixed words.

   Each is the C's KW_ string of the same name, in lower camel case:
   KW_BEGIN_HEADER is beginHeader. The constants were made from
   externs.h by a script, in externs.h's order; a backslash in a C
   string is a single one here.

   Translated to Oberon-2 for polout from Basser Lout 3.41's externs.h:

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

CONST
  start* = "\Start";
  print* = "\Print";
  optgall* = "@OptGall";
  def* = "def";
  fontdef* = "@FontDef";
  family* = "@Family";
  face* = "@Face";
  name* = "@Name";
  metrics* = "@Metrics";
  extraMetrics* = "@ExtraMetrics";
  mapping* = "@Mapping";
  recode* = "@Recode";
  langdef* = "langdef";
  force* = "force";
  horiz* = "horizontally";
  into* = "into";
  extend* = "extend";
  import* = "import";
  export* = "export";
  precedence* = "precedence";
  assoc* = "associativity";
  left* = "left";
  right* = "right";
  body* = "body";
  filter* = "@Filter";
  filterin* = "@FilterIn";
  filterout* = "@FilterOut";
  filtererr* = "@FilterErr";
  macro* = "macro";
  named* = "named";
  compulsory* = "compulsory";
  common* = "@Common";
  rump* = "@Rump";
  meld* = "@Meld";
  insert* = "@Insert";
  oneOf* = "@OneOf";
  next* = "@Next";
  plus* = "@Plus";
  minus* = "@Minus";
  wide* = "@Wide";
  high* = "@High";
  hshift* = "@HShift";
  vshift* = "@VShift";
  beginHeader* = "@BeginHeaderComponent";
  endHeader* = "@EndHeaderComponent";
  setHeader* = "@SetHeaderComponent";
  clearHeader* = "@ClearHeaderComponent";
  oneCol* = "@OneCol";
  oneRow* = "@OneRow";
  hmirror* = "@HMirror";
  vmirror* = "@VMirror";
  hscale* = "@HScale";
  vscale* = "@VScale";
  hcover* = "@HCover";
  vcover* = "@VCover";
  scale* = "@Scale";
  kernShrink* = "@KernShrink";
  hcontract* = "@HContract";
  vcontract* = "@VContract";
  hlimited* = "@HLimited";
  vlimited* = "@VLimited";
  hexpand* = "@HExpand";
  vexpand* = "@VExpand";
  starthvspan* = "@StartHVSpan";
  starthspan* = "@StartHSpan";
  startvspan* = "@StartVSpan";
  hspan* = "@HSpan";
  vspan* = "@VSpan";
  padjust* = "@PAdjust";
  hadjust* = "@HAdjust";
  vadjust* = "@VAdjust";
  rotate* = "@Rotate";
  background* = "@Background";
  incgraphic* = "@IncludeGraphic";
  sincgraphic* = "@SysIncludeGraphic";
  graphic* = "@Graphic";
  linkSource* = "@LinkSource";
  linkDest* = "@LinkDest";
  bookmark* = "@Bookmark";  (* polout's own, decision 39 *)
  linkUrl* = "@URLLink";
  plaingraphic* = "@PlainGraphic";
  verbatim* = "@Verbatim";
  rawverbatim* = "@RawVerbatim";
  case* = "@Case";
  yield* = "@Yield";
  backend* = "@BackEnd";
  xchar* = "@Char";
  font* = "@Font";
  space* = "@Space";
  yunit* = "@YUnit";
  zunit* = "@ZUnit";
  break* = "@Break";
  underline* = "@Underline";
  colour* = "@SetColour";
  color* = "@SetColor";
  underlineColour* = "@SetUnderlineColour";
  underlineColor* = "@SetUnderlineColor";
  texture* = "@SetTexture";
  outline* = "@Outline";
  language* = "@Language";
  currLang* = "@CurrLang";
  currFamily* = "@CurrFamily";
  currFace* = "@CurrFace";
  currYunit* = "@CurrYUnit";
  currZunit* = "@CurrZUnit";
  env* = "@LEnv";
  enva* = "@@A";
  envb* = "@@B";
  envc* = "@@C";
  envd* = "@@D";
  cenv* = "@@E";
  clos* = "@LClos";
  lvis* = "@@V";
  luse* = "@LUse";
  leo* = "@LEO";
  open* = "@Open";
  use* = "@Use";
  notRevealed* = "@NotRevealed";
  tagged* = "@Tagged";
  database* = "@Database";
  sysdatabase* = "@SysDatabase";
  include* = "@Include";
  sysinclude* = "@SysInclude";
  incgRepeated* = "@IncludeGraphicRepeated";
  sincgRepeated* = "@SysIncludeGraphicRepeated";
  prepend* = "@PrependGraphic";
  sysprepend* = "@SysPrependGraphic";
  target* = "@Target";
  following* = "following";
  preceding* = "preceding";
  follOrPrec* = "foll_or_prec";
  now* = "now";
  null* = "@Null";
  pageLabel* = "@PageLabel";
  galley* = "@Galley";
  forceGalley* = "@ForceGalley";
  input* = "@LInput";
  split* = "@Split";
  tag* = "@Tag";
  key* = "@Key";
  optimize* = "@Optimize";
  merge* = "@Merge";
  enclose* = "@Enclose";
  cross* = "&&";
  forceCross* = "&&&";
  lbr* = "{";
  rbr* = "}";
  begin* = "@Begin";
  end* = "@End";
  vcatNn* = "//";
  vcatMn* = "^//";
  vcatNj* = "/";
  vcatMj* = "^/";
  hcatNn* = "||";
  hcatMn* = "^||";
  hcatNj* = "|";
  hcatMj* = "^|";
  acatNj* = "&";
  acatMj* = "^&";
  moment* = "@Moment";
  second* = "@Second";
  minute* = "@Minute";
  hour* = "@Hour";
  day* = "@Day";
  month* = "@Month";
  year* = "@Year";
  century* = "@Century";
  weekday* = "@WeekDay";
  yearday* = "@YearDay";
  daylightsaving* = "@DaylightSaving";
  setContext* = "@SetContext";
  getContext* = "@GetContext";

END LoutKeywords.
