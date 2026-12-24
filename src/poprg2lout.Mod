MODULE poprg2lout;
(* poprg2lout: upstream's prg2lout, which formats program text for
   Lout. Under -r (raw mode), as the program-text packages (@CP,
   @Eiffel, ...) run it through @Filter, it reads one program and writes
   it as Lout: each token of the language with the package's symbol for
   its kind (@PS for a string, @PK for a keyword, ...), its characters
   quoted as Lout needs. Without -r it writes a Lout document that
   includes the files named, unformatted, inside the language's symbol,
   so that Lout calls it back in raw mode on each.

   The languages are PrgTables'. A token starts where the longest of the
   starting delimiters of the language's tokens matches the input; what
   follows belongs to it until its end delimiter, or until a character
   it does not allow. Process is the C's state machine, recursive for a
   token inside another (an escape back into Lout within a comment).

   The input is read as the C reads it, a line at a time into a buffer
   (line), in which the C may read ahead (InputMatches) by a line or
   more, and NextChar moves to the next line already read before
   reading another. The buffer has no fixed size, where the C's 1024
   characters end the input at any longer line (upstream bug 68).

   Messages say "poprg2lout" where prg2lout's say "prg2lout" (PLAN.md,
   decision 12).

   Translated to Oberon-2 for polout from Basser Lout 3.41's prg2lout.c
   (all but its tables, which are PrgTables'):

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

IMPORT Platform, LoutIO, LoutLibc, LS := LoutStrings, T := PrgTokens,
  Tables := PrgTables, Extra := PrgExtra;

CONST
  version = "poprg2lout Version 0.5.0 (ported from prg2lout 2.5)";
  name = "poprg2lout";
  broken = 105;   (* one of the C's internal errors *)

  (* chtype and escapeChtype *)
  legal = 1; escape = 2; innerEscape = 3;

  (* blanknumbered *)
  blankNo = 0; blankNoPrint = 1; blankYes = 2;

  (* Process's states *)
  start = 1; inToken = 2; needingDelim = 3; afterEscape = 4;
  afterInnerEscape = 5; stop = 6;

  maxSym = 609;   (* MAX_SYM, the size of the keywords' hash table *)

TYPE
  String = T.String;

  (* TRIE: the tokens whose starting delimiters begin with a prefix *)
  Trie = POINTER TO TrieDesc;
  TrieDesc = RECORD
    sub: ARRAY 256 OF Trie;
    value: ARRAY 256 OF T.Token
  END;

VAR
  fileName: String;            (* file_name, from -i *)
  line: String;                (* curr_line: the text read, from line[1] *)
  lineNum, linePos: LONGINT;   (* line_num and line_pos *)
  raw: BOOLEAN;                (* raw_seen *)
  (* -q, polout's own (decision 42): ' and ` in program text written
     as @Char quotesingle and @Char grave, straight under polout -8,
     where Lout's mappings make them quoteright and quoteleft *)
  straight: BOOLEAN;

  tabBySpacing: BOOLEAN;
  tabIn: INTEGER;
  tabOut: REAL;
  tabUnit: CHAR;
  printLines: BOOLEAN;
  blanknumbered: INTEGER;
  printNum: INTEGER;

  inFp, outFp, errFp: LoutIO.File;

  (* the back end's state *)
  save: LS.Buffer;             (* save_value and save_len *)
  saveOn: BOOLEAN;
  saveLanguage: T.Language;
  outLinepos: INTEGER;
  outLinestart, outFormfeed: BOOLEAN;
  braceDepth: INTEGER;

  trie, startLineTrie: Trie;
  hashTable: ARRAY maxSym OF String;
  hashTableCount: INTEGER;

  (* the tick rule (PrgTokens.LanguageDesc.tick): whether a tick may
     follow the last token, and whether the last token was a tick *)
  lastTickable, attribute: BOOLEAN;

  msg: LS.Buffer;              (* the message being built *)

(* Messages *)

(* ErrorHeader(): the start of every message, with the input position
   in raw mode once reading has begun *)
PROCEDURE Header;
BEGIN
  LS.Clear(msg);
  IF (lineNum = 0) OR (linePos = 0) THEN LS.Append(msg, name)
  ELSIF raw THEN
    LS.Append(msg, name); LS.Char(msg, " "); LS.Int(msg, lineNum);
    LS.Char(msg, ","); LS.Int(msg, linePos)
  ELSE
    LS.Append(msg, name); LS.Char(msg, " "); LS.Append(msg, fileName^);
    LS.Char(msg, " "); LS.Int(msg, lineNum); LS.Char(msg, ",");
    LS.Int(msg, linePos)
  END
END Header;

PROCEDURE Append(s: ARRAY OF CHAR);
BEGIN LS.Append(msg, s)
END Append;

(* printf's %o *)
PROCEDURE Octal(i: INTEGER);
  VAR d: ARRAY 12 OF CHAR; n: INTEGER;
BEGIN
  n := 0;
  REPEAT d[n] := CHR(ORD("0") + i MOD 8); i := i DIV 8; INC(n) UNTIL i = 0;
  WHILE n > 0 DO DEC(n); LS.Char(msg, d[n]) END
END Octal;

(* the message built, with a newline, to f *)
PROCEDURE SendTo(f: LoutIO.File);
BEGIN LoutIO.String(f, msg.s^); LoutIO.Ln(f)
END SendTo;

PROCEDURE Send;
BEGIN SendTo(errFp)
END Send;

(* Header, then ": " and s *)
PROCEDURE Message(s: ARRAY OF CHAR);
BEGIN Header; Append(": "); Append(s)
END Message;

(* Every way out of poprg2lout, as the C's exit is: its files closed
   first (LoutIO.CloseAll) *)
PROCEDURE Exit(code: INTEGER);
BEGIN LoutIO.CloseAll; Platform.Exit(code)
END Exit;

(* The input *)

(* room in line for its first n characters *)
PROCEDURE Room(n: LONGINT);
  VAR t: String; i, m: LONGINT;
BEGIN
  IF n > LEN(line^) THEN
    m := 2 * LEN(line^);
    WHILE n > m DO m := 2 * m END;
    NEW(t, m);
    FOR i := 0 TO LEN(line^) - 1 DO t[i] := line[i] END;
    line := t
  END
END Room;

(* fgets(&line[p], ..., in_fp) # NULL: the next line of input, with its
   newline if it has one, into line from p, ending with 0X; FALSE, and
   line unchanged, if the input has ended. A NUL read ends the text
   there, and the input with it, as in the C *)
PROCEDURE ReadLine(p: LONGINT): BOOLEAN;
  VAR c: INTEGER; q: LONGINT;
BEGIN
  c := LoutIO.Get(inFp);
  IF c = LoutIO.eof THEN RETURN FALSE END;
  q := p;
  LOOP
    Room(q + 2); line[q] := CHR(c); INC(q);
    IF c = 0AH THEN EXIT END;
    c := LoutIO.Get(inFp);
    IF c = LoutIO.eof THEN EXIT END
  END;
  line[q] := 0X;
  RETURN TRUE
END ReadLine;

(* NextChar: moves to the next character, line[linePos]; 0X at the end.
   The C moves past the 0X that ends the input, which no caller does *)
PROCEDURE NextChar;
  VAR i: LONGINT;
BEGIN
  IF line[linePos] = 0X THEN (* the end *)
  ELSIF line[linePos] # 0AX THEN INC(linePos)
  ELSIF line[linePos+1] # 0X THEN
    (* the next line has been read already *)
    i := 0;
    REPEAT line[1+i] := line[linePos+1+i]; INC(i)
    UNTIL line[linePos+i] = 0X;
    INC(lineNum); linePos := 1
  ELSE
    INC(lineNum); linePos := 1;
    IF ~ReadLine(1) THEN line[1] := 0X END
  END
END NextChar;

(* InputMatches(pattern): whether the input from line[linePos] begins
   with pattern, reading more lines to see *)
PROCEDURE InputMatches(pattern: ARRAY OF CHAR): BOOLEAN;
  VAR p, q: LONGINT;
BEGIN
  p := linePos; q := 0;
  WHILE pattern[q] # 0X DO
    IF line[p] = 0X THEN
      IF ~ReadLine(p) THEN line[p] := 0X END
    END;
    IF line[p] # pattern[q] THEN RETURN FALSE END;
    INC(p); INC(q)
  END;
  RETURN TRUE
END InputMatches;

(* Tries *)

(* TrieInsert(&t, str, val): FALSE if str is empty or already there *)
PROCEDURE TrieInsert(VAR t: Trie; str: String; val: T.Token): BOOLEAN;
  VAR i: LONGINT; p: Trie; c: INTEGER;
BEGIN
  IF str[0] = 0X THEN RETURN FALSE END;
  IF t = NIL THEN NEW(t) END;
  p := t; i := 0;
  WHILE str[i+1] # 0X DO
    c := ORD(str[i]);
    IF p.sub[c] = NIL THEN NEW(p.sub[c]) END;
    p := p.sub[c]; INC(i)
  END;
  c := ORD(str[i]);
  IF p.value[c] # NIL THEN RETURN FALSE END;
  p.value[c] := val;
  RETURN TRUE
END TrieInsert;

(* TrieRetrieve(t, &line[linePos], &len): the token whose starting
   delimiter is the longest that the input begins with, and its length;
   NIL if none. It reads no more input *)
PROCEDURE TrieRetrieve(t: Trie; VAR len: LONGINT): T.Token;
  VAR res: T.Token; i: LONGINT; c: INTEGER;
BEGIN
  res := NIL; len := 0; i := 0;
  WHILE t # NIL DO
    c := ORD(line[linePos+i]);
    IF t.value[c] # NIL THEN res := t.value[c]; len := i + 1 END;
    IF c = 0 THEN t := NIL ELSE t := t.sub[c] END;
    INC(i)
  END;
  RETURN res
END TrieRetrieve;

(* The keywords *)

(* hash(key). The C sums the key's chars, which are signed, so that a
   byte from 128 up gave a negative index (upstream bug 71) *)
PROCEDURE Hash(key: ARRAY OF CHAR): INTEGER;
  VAR i, res: LONGINT;
BEGIN
  res := 0; i := 0;
  WHILE key[i] # 0X DO INC(res, ORD(key[i])); INC(i) END;
  RETURN SHORT(res MOD maxSym)
END Hash;

PROCEDURE HashInsert(str: String);
  VAR i: INTEGER;
BEGIN
  ASSERT(hashTableCount < maxSym - 20, broken);
  i := Hash(str^);
  WHILE hashTable[i] # NIL DO i := (i + 1) MOD maxSym END;
  hashTable[i] := str;
  INC(hashTableCount)
END HashInsert;

PROCEDURE HashRetrieve(str: ARRAY OF CHAR): BOOLEAN;
  VAR i: INTEGER;
BEGIN
  i := Hash(str);
  WHILE hashTable[i] # NIL DO
    IF hashTable[i]^ = str THEN RETURN TRUE END;
    i := (i + 1) MOD maxSym
  END;
  RETURN FALSE
END HashRetrieve;

(* Lower(s): s with A to Z made a to z, for a language whose keywords
   are caseless *)
PROCEDURE Lower(s: ARRAY OF CHAR): String;
  VAR r: String; i, n: LONGINT;
BEGIN
  n := LS.Length(s);
  NEW(r, n + 1);
  FOR i := 0 TO n - 1 DO
    IF (s[i] >= "A") & (s[i] <= "Z") THEN r[i] := CHR(ORD(s[i]) + 32)
    ELSE r[i] := s[i]
    END
  END;
  r[n] := 0X;
  RETURN r
END Lower;

(* IsKeyword(word): whether word is one of the language's keywords *)
PROCEDURE IsKeyword(word: ARRAY OF CHAR): BOOLEAN;
  VAR w: String;
BEGIN
  IF saveLanguage.caseless THEN w := Lower(word); RETURN HashRetrieve(w^)
  ELSE RETURN HashRetrieve(word)
  END
END IsKeyword;

(* IsTickWord(word): whether word is one of the keywords after which
   the language has a tick *)
PROCEDURE IsTickWord(word: ARRAY OF CHAR): BOOLEAN;
  VAR i: LONGINT; w: String;
BEGIN
  IF saveLanguage.caseless THEN w := Lower(word)
  ELSE NEW(w, LS.Length(word) + 1); COPY(word, w^)
  END;
  FOR i := 0 TO T.Count(saveLanguage.tickWords) - 1 DO
    IF saveLanguage.tickWords[i]^ = w^ THEN RETURN TRUE END
  END;
  RETURN FALSE
END IsTickWord;

(* The back end. A token is emitted by StartEmit, then Emit for each
   character, then EndEmit; white space between tokens goes straight to
   EmitRaw. A quoted token is saved until its end, since it may be a
   keyword. *)

PROCEDURE Put(c: CHAR);
BEGIN LoutIO.Char(outFp, c)
END Put;

PROCEDURE PutS(s: ARRAY OF CHAR);
BEGIN LoutIO.String(outFp, s)
END PutS;

PROCEDURE PutLn(s: ARRAY OF CHAR);
BEGIN LoutIO.String(outFp, s); LoutIO.Char(outFp, 0AX)
END PutLn;

(* EmitTab: one tab, out to the next multiple of tabIn: spaces, or,
   under -T, a Lout tab to a column tabOut wide *)
PROCEDURE EmitTab;
  VAR b: LS.Buffer;
BEGIN
  IF tabBySpacing THEN
    Put(" "); INC(outLinepos);
    WHILE outLinepos MOD tabIn # 0 DO Put(" "); INC(outLinepos) END
  ELSE
    INC(outLinepos);
    WHILE outLinepos MOD tabIn # 0 DO INC(outLinepos) END;
    LS.Clear(b); LS.Append(b, '$>"');
    IF outLinestart THEN
      (* {} is needed if nothing follows on the line *)
      LS.Fixed(b, tabOut, 1); LS.Char(b, tabUnit); LS.Append(b, '" {}')
    ELSE
      (* the C's int (outLinepos / tabIn) times the float tabOut *)
      LS.Fixed(b, LoutLibc.Float((outLinepos DIV tabIn) * tabOut), 1);
      LS.Char(b, tabUnit); LS.Append(b, 't" {}')
    END;
    PutS(b.s^)
  END;
  outFormfeed := FALSE
END EmitTab;

(* the line number, under -L, at the start of an output line *)
PROCEDURE LineNumber;
  VAR b: LS.Buffer;
BEGIN
  LS.Clear(b); LS.Int(b, printNum);
  PutS('@PL{"'); PutS(b.s^); PutS('"}');
  INC(outLinepos, SHORT(b.len));
  outLinestart := FALSE;
  EmitTab
END LineNumber;

(* EmitRaw(ch): ch at once, keeping track of the output column, for
   tabs; it must not be saving. Empty lines after a formfeed are
   dropped *)
PROCEDURE EmitRaw(ch: CHAR);
BEGIN
  ASSERT(~saveOn, broken);
  IF outFormfeed & ((ch = 0AX) OR (ch = 0CX)) THEN
    outFormfeed := ch = 0CX;
    RETURN
  END;
  IF printLines & (outLinepos = 0) THEN
    IF outFormfeed THEN DEC(printNum) END;
    IF (ch # 0AX) OR (blanknumbered = blankYes) THEN LineNumber END;
    IF (ch # 0AX) OR (blanknumbered # blankNo) THEN INC(printNum) END
  END;
  CASE ch OF
  | " ": Put(ch); INC(outLinepos); outFormfeed := FALSE
  | 9X: EmitTab; outFormfeed := FALSE
  | 0AX: Put(ch); outLinepos := 0; outLinestart := TRUE; outFormfeed := FALSE
  | 0CX:
    Put(0AX); PutLn("@NP");
    outLinepos := 0; outLinestart := TRUE; outFormfeed := TRUE
  ELSE
    Put(ch); INC(outLinepos); outLinestart := FALSE; outFormfeed := FALSE
  END
END EmitRaw;

(* EmitChar(name): a character of program text as @Char name, one
   column of the output, as EmitRaw counts it (decision 42) *)
PROCEDURE EmitChar(name: ARRAY OF CHAR);
BEGIN
  ASSERT(~saveOn, broken);
  IF printLines & (outLinepos = 0) THEN
    IF outFormfeed THEN DEC(printNum) END;
    LineNumber; INC(printNum)
  END;
  PutS("{@Char "); PutS(name); Put("}");
  INC(outLinepos); outLinestart := FALSE; outFormfeed := FALSE
END EmitChar;

PROCEDURE ^ Emit(tok: T.Token; ch: CHAR);

(* StartEmit(lang, tok, &line[linePos], len): starts token tok, which
   began with the len characters of the input from line[linePos] *)
PROCEDURE StartEmit(lang: T.Language; tok: T.Token; len: LONGINT);
  VAR i: LONGINT;
BEGIN
  ASSERT(~saveOn, broken);
  saveLanguage := lang;
  IF printLines & (outLinepos = 0) THEN
    IF outFormfeed THEN DEC(printNum) END;
    LineNumber;
    INC(printNum)
  END;
  CASE tok.printStyle OF
  | T.wholeQuoted:
    saveOn := TRUE; LS.Clear(save);
    FOR i := 0 TO len - 1 DO Emit(tok, line[linePos+i]) END
  | T.nodelimsQuoted:
    saveOn := TRUE; LS.Clear(save)
  | T.wholeUnquoted:
    IF tok.command[0] # 0X THEN PutS(tok.command^); Put("{") END;
    FOR i := 0 TO len - 1 DO Put(line[linePos+i]) END;
    (* the braces it holds are counted from here, as nodelimsUnquoted's
       are; the C doesn't reset the count here, so that a count left by
       an earlier token could close braces this token never opened
       (upstream bug 77) *)
    braceDepth := 0
  | T.nodelimsUnquoted:
    IF tok.command[0] # 0X THEN PutS(tok.command^); Put("{") END;
    braceDepth := 0
  | T.nodelimsInner:
    PutS(tok.command^); Put("{")
  | T.commandOnly:
    PutS(tok.command^)
  END
END StartEmit;

(* EndEmit(tok, endDelim): ends token tok, whose end delimiter was
   endDelim. A saved token is written now, with its keyword's command if
   it is one, and its characters quoted as Lout needs *)
PROCEDURE EndEmit(tok: T.Token; endDelim: ARRAY OF CHAR);
  VAR com: String; i: LONGINT; quoted, keyword: BOOLEAN; c: CHAR;

  PROCEDURE AtStartLine(i: LONGINT): BOOLEAN;
  BEGIN
    RETURN (i = 0) OR (save.s[i-1] = 0AX) OR (save.s[i-1] = 0CX)
  END AtStartLine;

BEGIN
  keyword := FALSE;
  CASE tok.printStyle OF
  | T.wholeQuoted, T.nodelimsQuoted:
    IF tok.printStyle = T.wholeQuoted THEN
      i := 0;
      WHILE endDelim[i] # 0X DO Emit(tok, endDelim[i]); INC(i) END
    END;
    (* a word after a tick names an attribute, and is no keyword *)
    keyword := (tok.alternateCommand[0] # 0X) & ~attribute
      & IsKeyword(save.s^);
    IF keyword THEN
      com := tok.alternateCommand
    ELSE com := tok.command
    END;
    IF com[0] # 0X THEN PutS(com^); Put("{") END;
    saveOn := FALSE; quoted := FALSE;
    FOR i := 0 TO save.len - 1 DO
      c := save.s[i];
      IF straight & ((c = "'") OR (c = "`")) THEN
        IF quoted THEN Put('"'); quoted := FALSE END;
        IF c = "'" THEN EmitChar("quotesingle") ELSE EmitChar("grave") END;
        c := 0X  (* written *)
      END;
      CASE c OF
      | 0X:
      | "@", "/", "|", "&", "#", "{", "}", "^", "~", "-", ".", "'":
        IF ~quoted THEN Put('"'); quoted := TRUE END;
        EmitRaw(c)
      | '"', "\":
        IF ~quoted THEN Put('"'); quoted := TRUE END;
        Put("\"); EmitRaw(c)
      | " ", 9X:
        (* white space at the start of a line is made significant by "" *)
        IF ~quoted & AtStartLine(i) THEN
          Put('"'); quoted := TRUE; outLinestart := FALSE
        END;
        IF quoted THEN Put('"'); quoted := FALSE END;
        EmitRaw(c)
      | 0AX, 0CX:
        HALT(broken)  (* never saved *)
      ELSE
        EmitRaw(c)
      END
    END;
    IF quoted THEN Put('"')
    ELSIF save.len > 0 THEN
      (* trailing white space is made significant by "" *)
      c := save.s[save.len-1];
      IF (c = " ") OR (c = 9X) OR (c = 0AX) OR (c = 0CX) THEN PutS('""') END
    END;
    IF com[0] # 0X THEN Put("}") END
  | T.wholeUnquoted, T.nodelimsUnquoted:
    IF tok.printStyle = T.wholeUnquoted THEN PutS(endDelim) END;
    IF tok.command[0] # 0X THEN
      IF braceDepth > 0 THEN
        Header;
        IF braceDepth > 1 THEN
          Append(": inserted "); LS.Int(msg, braceDepth);
          Append(" closing braces at end of ")
        ELSE Append(": inserted one closing brace at end of ")
        END;
        Append(tok.name^); Send;
        WHILE braceDepth > 0 DO Put("}"); DEC(braceDepth) END
      END;
      Put("}")
    END
  | T.nodelimsInner:
    Put("}")
  | T.commandOnly:
  END;
  IF tok.followingCommand # NIL THEN PutS(tok.followingCommand^) END;
  lastTickable := tok.tickAfter & (~keyword OR IsTickWord(save.s^));
  attribute := tok = saveLanguage.tick
END EndEmit;

(* Emit(tok, ch): one character of token tok *)
PROCEDURE Emit(tok: T.Token; ch: CHAR);
BEGIN
  CASE tok.printStyle OF
  | T.wholeQuoted, T.nodelimsQuoted:
    ASSERT(saveOn, broken);
    IF (ch = 0AX) OR (ch = 0CX) THEN
      (* a newline ends what is saved, and the token goes on after it *)
      EndEmit(tok, "");
      EmitRaw(ch);
      StartEmit(saveLanguage, tok, 0)
    ELSE
      (* the C's save_value held 1023, and a longer token was an
         internal error (upstream bug 69) *)
      LS.Char(save, ch)
    END
  | T.wholeUnquoted, T.nodelimsUnquoted:
    (* braces are counted, and one is inserted where a } has no { *)
    IF ch = "{" THEN INC(braceDepth)
    ELSIF ch = "}" THEN
      DEC(braceDepth);
      IF (braceDepth < 0) & (tok.command[0] # 0X) THEN
        Message("inserted opening brace within "); Append(tok.name^); Send;
        Put("{");
        INC(braceDepth)
      END
    END;
    Put(ch)
  | T.nodelimsInner:
    HALT(broken)
  | T.commandOnly:
  END
END Emit;

(* EmitProtected(ch): ch, quoted if Lout needs it *)
PROCEDURE EmitProtected(ch: CHAR);
BEGIN
  CASE ch OF
  | "@", "/", "|", "&", "#", "{", "}", "^", "~", "-":
    Put('"'); EmitRaw(ch); Put('"')
  | '"', "\":
    Put('"'); Put("\"); EmitRaw(ch); Put('"')
  ELSE
    EmitRaw(ch)
  END
END EmitProtected;

(* Setting up *)

PROCEDURE Concat(a, b: String): String;
  VAR r: String; i, n: LONGINT;
BEGIN
  n := LS.Length(a^);
  NEW(r, n + LS.Length(b^) + 1);
  FOR i := 0 TO n - 1 DO r[i] := a[i] END;
  i := 0;
  REPEAT r[n + i] := b[i]; INC(i) UNTIL b[i - 1] = 0X;
  RETURN r
END Concat;

(* ExpandToken(t, j): a token as t, but whose starting delimiters are
   t's followed by starts2[j], and which ends at ends2[j], bracketed by
   brackets2[j] *)
PROCEDURE ExpandToken(t: T.Token; j: LONGINT): T.Token;
  VAR res: T.Token; i: LONGINT;
BEGIN
  NEW(res);
  res.name := t.name;
  res.printStyle := t.printStyle;
  res.command := t.command;
  res.alternateCommand := t.alternateCommand;
  res.followingCommand := t.followingCommand;
  res.startLineOnly := t.startLineOnly;
  FOR i := 0 TO T.Count(t.starts) - 1 DO
    T.Add(res.starts, Concat(t.starts[i], t.starts2[j]))
  END;
  res.legal := t.legal;
  res.escape := t.escape;
  res.escapeLegal := t.escapeLegal;
  res.innerEscape := t.innerEscape;
  res.endInnerEscape := t.endInnerEscape;
  res.bracketDelimiter := t.brackets2[j];
  res.endDelimiter := t.ends2[j];
  res.endStartLineOnly := t.endStartLineOnly;
  res.wantTwoEnds := t.wantTwoEnds;
  res.nests := t.nests;
  res.doubledEnd := t.doubledEnd;
  res.tickAfter := t.tickAfter;
  res.stopBefore := t.stopBefore;
  RETURN res
END ExpandToken;

(* SetupOneToken(t): t's chtype and escapeChtype, and its starting
   delimiters in the tries *)
PROCEDURE SetupOneToken(t: T.Token);
  VAR j: LONGINT; ok: BOOLEAN;
BEGIN
  IF (t.printStyle = T.nodelimsInner)
      & ((t.endDelimiter = NIL) OR (t.endDelimiter[0] = 0X)) THEN
    (* The C gives the header and the token's name the other way round
       (upstream bug 72) *)
    Message("token "); Append(t.name^);
    Append(" is INNER but has no end delimiter"); Send
  END;

  FOR j := 0 TO 255 DO t.chtype[j] := 0; t.escapeChtype[j] := 0 END;
  IF t.legal = NIL THEN
    FOR j := 0 TO 255 DO t.chtype[j] := legal END
  ELSE
    j := 0;
    WHILE t.legal[j] # 0X DO t.chtype[ORD(t.legal[j])] := legal; INC(j) END
  END;
  IF t.escape[0] # 0X THEN t.chtype[ORD(t.escape[0])] := escape END;
  IF t.innerEscape[0] # 0X THEN
    t.chtype[ORD(t.innerEscape[0])] := innerEscape
  END;

  IF t.escapeLegal = NIL THEN
    FOR j := 0 TO 255 DO t.escapeChtype[j] := legal END
  ELSE
    j := 0;
    WHILE t.escapeLegal[j] # 0X DO
      t.escapeChtype[ORD(t.escapeLegal[j])] := legal; INC(j)
    END
  END;

  FOR j := 0 TO T.Count(t.starts) - 1 DO
    IF t.startLineOnly THEN ok := TrieInsert(startLineTrie, t.starts[j], t)
    ELSE ok := TrieInsert(trie, t.starts[j], t)
    END;
    IF ~ok THEN
      IF t.starts[j][0] = 0X THEN Message("empty starting delimiter")
      ELSE
        Message("starting delimiter "); Append(t.starts[j]^);
        Append(" appears twice")
      END;
      Send
    END
  END
END SetupOneToken;

(* SetupLanguage(lang): its tokens, each expanded into one for each of
   its starts2, and its keywords *)
PROCEDURE SetupLanguage(lang: T.Language);
  VAR i, j: LONGINT; t: T.Token;
BEGIN
  FOR i := 0 TO T.TokenCount(lang) - 1 DO
    t := lang.tokens[i];
    IF T.Count(t.starts2) > 0 THEN
      FOR j := 0 TO T.Count(t.starts2) - 1 DO SetupOneToken(ExpandToken(t, j)) END
    ELSE SetupOneToken(t)
    END
  END;
  FOR j := 0 TO T.Count(lang.keywords) - 1 DO
    IF lang.caseless THEN HashInsert(Lower(lang.keywords[j]^))
    ELSE HashInsert(lang.keywords[j])
    END
  END
END SetupLanguage;

(* Printable(ch): whether ch is one of AllPrintable *)
PROCEDURE Printable(ch: CHAR): BOOLEAN;
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE (Tables.AllPrintable[i] # 0X) & (Tables.AllPrintable[i] # ch) DO
    INC(i)
  END;
  RETURN Tables.AllPrintable[i] = ch
END Printable;

(* TokenStartingHere(&len): the token whose starting delimiter the input
   begins with, if any; one allowed only at the start of a line first *)
PROCEDURE TokenStartingHere(VAR len: LONGINT): T.Token;
  VAR res: T.Token;
BEGIN
  IF linePos = 1 THEN
    res := TrieRetrieve(startLineTrie, len);
    IF res = NIL THEN res := TrieRetrieve(trie, len) END
  ELSE res := TrieRetrieve(trie, len)
  END;
  RETURN res
END TokenStartingHere;

(* Matching(): the index of the bracketing pair the input begins with,
   or the number of pairs *)
PROCEDURE Matching(): INTEGER;
  VAR i: INTEGER;
BEGIN
  i := 0;
  WHILE (i < LEN(Tables.pairFirst)) & ~InputMatches(Tables.pairFirst[i]^) DO
    INC(i)
  END;
  RETURN i
END Matching;

PROCEDURE IsWhite(c: CHAR): BOOLEAN;
BEGIN
  RETURN (c = " ") OR (c = 9X) OR (c = 0AX) OR (c = 0CX)
END IsWhite;

(* "<header>: <outer>'s token ended within <current>": the input has
   ended within a token *)
PROCEDURE EndedWithin(outer, current: T.Token; after: ARRAY OF CHAR);
BEGIN
  Header;
  IF outer = NIL THEN Append(": program text ended within ")
  ELSE Append(": "); Append(outer.name^); Append(" token ended within ")
  END;
  Append(current.name^); Append(after); Send
END EndedWithin;


(* "<header>: skipping <c> ...": the C's words for a character that is
   or is not printable *)
PROCEDURE CharOrOctal(c: CHAR);
BEGIN
  IF Printable(c) THEN LS.Char(msg, c)
  ELSE Append("unprintable character (octal "); Octal(ORD(c)); Append(")")
  END
END CharOrOctal;

(* Process(lang, outer, outerEnd): the tokens of the input, up to its
   end, or, within token outer, up to outerEnd outside any token *)
PROCEDURE Process(lang: T.Language; outer: T.Token; outerEnd: String);
  VAR tok: T.Token; len, i: LONGINT; state, depth, count, k, nest: INTEGER;
    currEnd, currBracket, currOpen, currDouble: String; c: CHAR;

  (* EmitN(n): the next n characters of the input, as tok's *)
  PROCEDURE EmitN(n: LONGINT);
    VAR i: LONGINT;
  BEGIN
    FOR i := 1 TO n DO Emit(tok, line[linePos]); NextChar END
  END EmitN;

BEGIN
  tok := NIL; depth := 0; count := 0; nest := 0;
  currEnd := T.S(""); currBracket := currEnd;
  currOpen := NIL; currDouble := NIL;
  state := start;
  WHILE (line[linePos] # 0X) & (state # stop) DO
    c := line[linePos];
    CASE state OF
    | start:  (* between tokens *)
      IF (outer # NIL) & (c = outerEnd[0]) & InputMatches(outerEnd^) THEN
        (* outer ends here *)
        len := LS.Length(outerEnd^);
        FOR i := 1 TO len DO NextChar END;
        state := stop
      ELSE
        IF (c = "'") & (lang.tick # NIL) & lastTickable THEN
          (* an attribute's tick, not a character literal *)
          tok := lang.tick; len := 1
        ELSE tok := TokenStartingHere(len)
        END;
        IF tok # NIL THEN
          IF tok.nests THEN
            (* the text that started it opens each level within it *)
            NEW(currOpen, len + 1);
            FOR i := 0 TO len - 1 DO currOpen[i] := line[linePos+i] END;
            currOpen[len] := 0X;
            nest := 0
          END;
          IF tok.doubledEnd THEN
            currDouble := Concat(tok.endDelimiter, tok.endDelimiter)
          END;
          StartEmit(lang, tok, len);
          FOR i := 1 TO len DO NextChar END;
          IF tok.printStyle = T.nodelimsInner THEN
            Process(lang, tok, tok.endDelimiter);
            EndEmit(tok, "")
          ELSE
            depth := 1;
            IF tok.wantTwoEnds THEN count := 2 ELSE count := 1 END;
            currEnd := tok.endDelimiter;
            currBracket := tok.bracketDelimiter;
            state := inToken
          END
        ELSIF IsWhite(c) THEN EmitRaw(c); NextChar
        ELSIF lang.noMatch = T.noMatchPrint THEN
          EmitProtected(c); NextChar; lastTickable := FALSE
        ELSE
          lastTickable := FALSE;
          Header;
          IF Printable(c) THEN
            Append(": skipping unexpected "); LS.Char(msg, c);
            Append(" character")
          ELSE
            Append(": skipping unexpected unprintable character (octal ");
            Octal(ORD(c)); Append(")")
          END;
          Send; NextChar
        END
      END

    | inToken:  (* within tok *)
      IF tok.doubledEnd & (depth = 1) & InputMatches(currDouble^) THEN
        (* its end delimiter twice is one of its characters *)
        EmitN(LS.Length(currDouble^))
      ELSIF tok.nests & (nest > 0) & InputMatches(currEnd^) THEN
        (* the end of a level within it *)
        EmitN(LS.Length(currEnd^)); DEC(nest)
      ELSIF (currEnd[0] # 0X) & (~tok.endStartLineOnly OR (linePos = 1))
          & InputMatches(currEnd^) THEN
        DEC(depth);
        IF depth > 0 THEN
          (* it closes a bracketing delimiter, not the token *)
          Emit(tok, c); NextChar
        ELSE
          DEC(count);
          IF count = 0 THEN
            len := LS.Length(currEnd^);
            FOR i := 1 TO len DO NextChar END;
            EndEmit(tok, currEnd^);
            state := start
          ELSE
            (* a second end delimiter is wanted *)
            Emit(tok, c); NextChar;
            IF currBracket[0] # 0X THEN state := needingDelim
            ELSE state := inToken
            END
          END
        END
      ELSIF tok.nests & InputMatches(currOpen^) THEN
        (* a level within it *)
        EmitN(LS.Length(currOpen^)); INC(nest)
      ELSIF (tok.stopBefore # NIL) & (currEnd[0] = 0X)
          & InputMatches(tok.stopBefore^) THEN
        EndEmit(tok, "");
        state := start
      ELSE
        IF (currBracket[0] # 0X) & InputMatches(currBracket^) THEN
          INC(depth)
        END;
        CASE tok.chtype[ORD(c)] OF
        | legal: Emit(tok, c); NextChar
        | escape: NextChar; state := afterEscape
        | innerEscape:
          EndEmit(tok, "");
          NextChar;
          Process(lang, tok, tok.endInnerEscape);
          state := afterInnerEscape
        ELSE
          IF currEnd[0] # 0X THEN
            (* the token ends at its delimiter, not here *)
            Header; Append(": skipping ");
            IF Printable(c) THEN LS.Char(msg, c); Append(" character")
            ELSIF c = 9X THEN Append("tab character")
            ELSIF c = 0AX THEN Append("newline character")
            ELSIF c = 0CX THEN Append("formfeed character")
            ELSE Append("unprintable character, octal code "); Octal(ORD(c))
            END;
            Append(" (not allowed in "); Append(tok.name^); Append(")");
            Send;
            NextChar
          ELSE
            (* the token ends after its last legal character *)
            EndEmit(tok, "");
            state := start
          END
        END
      END

    | needingDelim:  (* within tok, wanting a new bracketing delimiter *)
      IF IsWhite(c) THEN Emit(tok, c); NextChar
      ELSE
        k := Matching();
        IF k = LEN(Tables.pairFirst) THEN
          Message("expected new delimiter here, found "); LS.Char(msg, c);
          Send;
          (* the C exits with 0 here, after an error (upstream bug 75) *)
          Exit(1)
        END;
        currBracket := Tables.pairFirst[k];
        currEnd := Tables.pairSecond[k];
        Emit(tok, c); NextChar;
        INC(depth);
        state := inToken
      END

    | afterEscape:
      IF tok.escapeChtype[ORD(c)] = legal THEN
        Emit(tok, tok.escape[0]); Emit(tok, c)
      ELSE
        Header; Append(": skipping "); LS.Char(msg, tok.escape[0]);
        IF Printable(c) THEN
          LS.Char(msg, c); Append(" in "); Append(tok.name^);
          Append(", since "); LS.Char(msg, c); Append(" not legal here")
        ELSE
          Append(" and unprintable unexpected character (octal ");
          Octal(ORD(c)); Append(")")
        END;
        Send
      END;
      NextChar;
      state := inToken

    | afterInnerEscape:  (* the inner escape's end has been read *)
      StartEmit(lang, tok, 0);
      state := inToken
    END
  END;

  (* what is left at the end *)
  CASE state OF
  | start, stop:
  | inToken:
    IF tok.endDelimiter[0] # 0X THEN
      EndedWithin(outer, tok, ""); EndEmit(tok, "")
    END
  | needingDelim:
    EndedWithin(outer, tok, ""); EndEmit(tok, "")
  | afterEscape:
    Header; Append(": skipping "); LS.Char(msg, tok.escape[0]);
    Append(" at end of program text"); Send;
    EndEmit(tok, "")
  | afterInnerEscape:
    (* no EndEmit here *)
    IF tok.endDelimiter[0] # 0X THEN EndedWithin(outer, tok, " after escape") END
  END
END Process;

(* The command line *)

PROCEDURE PrintUsage;
  VAR i: INTEGER; f: LoutIO.File;

  PROCEDURE L(s: ARRAY OF CHAR);
  BEGIN LoutIO.String(f, s); LoutIO.Ln(f)
  END L;

BEGIN
  f := errFp;
  L("");
  L("usage: poprg2lout <options> <files>"); L("");
  L("where <options> can be");
  L("");
  L("    -r           raw mode (used within Lout only)");
  L("    -i<file>     take input from <file>");
  L("    -o<file>     send output to <file>");
  L("    -e<file>     send error messages to <file>");
  L("    -l<language> input is in this programming language");
  L("    -p<style>    print style: fixed, varying, symbol");
  L("    -f<family>   font family (e.g. Times)");
  L("    -s<size>     font size (e.g. 10p or 12p)");
  L("    -v<space>    line spacing (e.g. 1.1fx)");
  L("    -t<num>      tab interval (e.g. 8 is default)");
  L("    -T<dist>     output tab interval (e.g. 0.5i)");
  L("    -S<file>     use this as the setup file");
  L("    -L<num>      number lines from <num> (default is 1)");
  L("    -n           no file names as page headers");
  L("    -q           straight quotes: ' and ` as @Char quotesingle and grave");
  L("    -V           print version information and exit");
  L("    -u           print this usage message and exit");
  L("");
  L("and <language> (which is compulsory) can be any one of:"); L("");
  FOR i := 0 TO LEN(Extra.languages) - 1 DO
    LoutIO.String(f, "    "); L(Extra.languages[i].names[0]^)
  END;
  L("");
  L("The values of all formatting options not given are");
  L("taken from the setup file: either the file given after");
  L("-S, or the system default setup file for this language");
  L("if there is no -S option.");
  L("")
END PrintUsage;

(* main *)
PROCEDURE Main;
  VAR argc, argPos, i, j, ch: INTEGER; argv: POINTER TO ARRAY OF String;
    lang: T.Language; at: LONGINT; ok: BOOLEAN;
    style, font, size, lineOpt, bls, tabinOpt, taboutOpt, setup,
    language, numbered, arg: String;
    headers: BOOLEAN; files: T.Strings; b: LS.Buffer;

  (* GetArg: the option's value, after its letter or in the next
     argument if that is not an option; NIL, if nullOk, when there is
     none after its letter *)
  PROCEDURE GetArg(VAR arg: String; message: ARRAY OF CHAR; nullOk: BOOLEAN);
    VAR s: String; i: LONGINT;
  BEGIN
    s := argv[argPos];
    IF s[2] # 0X THEN
      NEW(arg, LEN(s^) - 2);
      i := 2; REPEAT arg[i-2] := s[i]; INC(i) UNTIL s[i-1] = 0X
    ELSIF ~nullOk & (argPos < argc - 1) & (argv[argPos+1][0] # "-") THEN
      INC(argPos); arg := argv[argPos]
    ELSIF nullOk THEN arg := NIL
    ELSE Message(message); Send; Exit(1)
    END
  END GetArg;

  (* "<header>: -<c> illegal with -r option", unless not raw *)
  PROCEDURE NotRaw(c: CHAR);
  BEGIN
    IF raw THEN
      Header; Append(": -"); LS.Char(msg, c); Append(" illegal with -r option");
      Send; Exit(1)
    END
  END NotRaw;

  PROCEDURE Fail(s: ARRAY OF CHAR);
  BEGIN Message(s); Send; Exit(1)
  END Fail;

  PROCEDURE Option(name: ARRAY OF CHAR; value: String);
  BEGIN
    IF value # NIL THEN
      PutS("    "); PutS(name); PutS(" { "); PutS(value^); PutLn(" }")
    END
  END Option;

BEGIN
  argc := LoutLibc.ArgCount();
  NEW(argv, argc);
  FOR i := 0 TO argc - 1 DO
    NEW(argv[i], LoutLibc.ArgLength(i) + 1); LoutLibc.GetArg(i, argv[i]^)
  END;

  inFp := NIL; outFp := NIL; errFp := LoutIO.stderr;
  lineNum := 0; linePos := 0; raw := FALSE; straight := FALSE;
  tabBySpacing := TRUE; tabIn := 8; tabOut := 3; tabUnit := "f";
  printLines := FALSE; blanknumbered := blankYes;
  numbered := NIL; headers := TRUE;
  style := NIL; font := NIL; size := NIL; lineOpt := NIL; bls := NIL;
  tabinOpt := NIL; taboutOpt := NIL; setup := NIL; language := NIL;
  lang := NIL; files := NIL;
  IF argc = 1 THEN PrintUsage; Exit(1) END;

  argPos := 1;
  WHILE argPos < argc DO
    arg := argv[argPos];
    IF arg[0] = "-" THEN
      CASE arg[1] OF
      | "r":
        IF argPos > 1 THEN Fail("-r must be first if it occurs at all") END;
        raw := TRUE
      | "i":
        IF ~raw THEN Fail("-i illegal without -r") END;
        IF inFp # NIL THEN Fail("-i seen twice") END;
        GetArg(fileName, "usage: -i<filename>", FALSE);
        inFp := LoutIO.Open(fileName^, "r");
        IF inFp = NIL THEN
          Message("cannot open input file "); Append(fileName^); Send; Exit(1)
        END;
        lineNum := 1; linePos := 0
      | "o":
        IF outFp # NIL THEN Fail("-o seen twice") END;
        GetArg(arg, "usage: -o<filename>", FALSE);
        outFp := LoutIO.Open(arg^, "w");
        IF outFp = NIL THEN
          Message("cannot open output file "); Append(arg^); Send; Exit(1)
        END
      | "e":
        GetArg(arg, "usage: -e<filename>", FALSE);
        errFp := LoutIO.Open(arg^, "w");
        IF errFp = NIL THEN
          (* the C's message has no newline (upstream bug 70) *)
          Message("cannot open error file "); Append(arg^);
          SendTo(LoutIO.stderr); Exit(1)
        END
      | "p":
        NotRaw("p");
        GetArg(style, "usage: -p<printstyle>", FALSE);
        IF (style^ # "fixed") & (style^ # "varying") & (style^ # "symbol") THEN
          Message("unknown -p option "); Append(style^); Send; Exit(1)
        END
      | "f": NotRaw("f"); GetArg(font, "usage: -f<font_family>", FALSE)
      | "s": NotRaw("s"); GetArg(size, "usage: -s<size>", FALSE)
      | "v": NotRaw("v"); GetArg(lineOpt, "usage: -v<line_spacing>", FALSE)
      | "b": NotRaw("b"); GetArg(bls, "usage: -b<scale_factor>", FALSE)
      | "t":
        GetArg(tabinOpt, "usage: -t<number>", TRUE);
        at := 0;
        IF (tabinOpt # NIL) & ~LoutLibc.ScanIntAt(tabinOpt^, at, tabIn) THEN
          Header; Append(" usage: -t<number>"); Send; Exit(1)
        END;
        IF tabIn <= 0 THEN
          Header; Append(" -t: tab interval must be greater than 0"); Send;
          Exit(1)
        END
      | "T":
        GetArg(taboutOpt, "usage: -T<number><unit>", TRUE);
        IF taboutOpt # NIL THEN
          (* sscanf(..., "%f%c", ...) = 2 *)
          at := 0;
          IF ~LoutLibc.ScanRealAt(taboutOpt^, at, tabOut)
              OR (taboutOpt[at] = 0X) THEN
            Header; Append(" usage: -T<number><unit>"); Send; Exit(1)
          END;
          tabUnit := taboutOpt[at];
          IF (tabOut <= 0) OR (tabOut >= 50) THEN
            Header; Append(" -T: unreasonably large or small tab interval");
            Send; Exit(1)
          END;
          CASE tabUnit OF
          | "c", "i", "p", "m", "f", "s", "v":
          ELSE
            Header; Append(" -T: tab unit must be one of cipmfsv"); Send;
            Exit(1)
          END;
          tabBySpacing := FALSE
        END
      | "S": NotRaw("S"); GetArg(setup, "usage: -S<filename>", FALSE)
      | "L":
        GetArg(numbered, "usage: -L<number>", TRUE);
        printLines := TRUE; printNum := 1;
        at := 0;
        IF (numbered # NIL) & ~LoutLibc.ScanIntAt(numbered^, at, printNum) THEN
          Header; Append(" usage: -L  or  -L<number>"); Send; Exit(1)
        END
      | "N": blanknumbered := blankNoPrint
      | "M": blanknumbered := blankNo
      | "n": NotRaw("n"); headers := FALSE
      | "q": straight := TRUE
      | "V":
        NotRaw("V");
        LoutIO.String(errFp, version); LoutIO.Ln(errFp); Exit(0)
      | "u": NotRaw("u"); PrintUsage; Exit(0)
      | "l":
        IF language # NIL THEN Fail("-l seen twice") END;
        GetArg(language, "usage: -l<language>", FALSE);
        i := 0;
        WHILE (lang = NIL) & (i < LEN(Extra.languages)) DO
          j := 0;
          WHILE (lang = NIL) & (j < T.Count(Extra.languages[i].names)) DO
            IF Extra.languages[i].names[j]^ = language^ THEN
              lang := Extra.languages[i]
            END;
            INC(j)
          END;
          INC(i)
        END;
        IF lang = NIL THEN
          Message("unknown language "); Append(language^); Send; Exit(1)
        END
      ELSE
        Message("unknown command line flag "); Append(arg^); Send; Exit(1)
      END
    ELSE
      IF raw THEN Fail("file parameter illegal with -r flag") END;
      (* the C held 1024 (upstream bug 73) *)
      T.Add(files, arg)
    END;
    INC(argPos)
  END;

  (* the C exits with 0 here, after an error (upstream bug 75) *)
  IF lang = NIL THEN Message("missing -l option"); Send; Exit(1) END;

  IF raw THEN
    IF inFp = NIL THEN inFp := LoutIO.stdin END;
    IF outFp = NIL THEN
      Header; Append(" -r: missing -o option"); Send; Exit(1)
    END;
    SetupLanguage(lang);
    linePos := 1;
    line[1] := 0AX; line[2] := 0X;  (* makes NextChar read a line *)
    lineNum := 0;
    NextChar;
    Process(lang, NIL, T.S(""))
  ELSIF T.Count(files) > 0 THEN
    IF outFp = NIL THEN outFp := LoutIO.stdout END;
    PutLn("@SysInclude { doc }");
    IF setup # NIL THEN PutS("@Include { "); PutS(setup^); PutLn(" }")
    ELSE PutS("@SysInclude { "); PutS(lang.setupFile^); PutLn(" }")
    END;
    PutLn("@Document");
    PutLn("    @InitialBreak { lines 1.2fx nohyphen }");
    PutLn("//");
    PutLn("@Text @Begin");
    FOR i := 0 TO SHORT(T.Count(files)) - 1 DO
      inFp := LoutIO.Open(files[i]^, "r");
      IF inFp = NIL THEN
        Message("skipping input file "); Append(files[i]^);
        Append(" (cannot open)"); Send
      ELSE
        (* the C held 511 characters (upstream bug 73) *)
        fileName := files[i];
        IF i > 0 THEN Put(0AX); Put(0AX); PutLn("@NP"); Put(0AX) END;
        IF headers THEN
          PutS('{ Times Bold "+3p" } @Font "'); PutS(files[i]^);
          Put('"'); Put(0AX); PutLn("@DP")
        END;
        PutS(lang.langSym^); Put(0AX);
        Option("style", style);
        Option("font", font);
        Option("size", size);
        Option("line", lineOpt);
        Option("blanklinescale", bls);
        Option("tabin", tabinOpt);
        Option("tabout", taboutOpt);
        IF printLines THEN
          LS.Clear(b); LS.Int(b, printNum);
          PutS("    numbered { "); PutS(b.s^); PutLn(" }")
        END;
        IF printLines & (blanknumbered # blankYes) THEN
          PutS("    blanknumbered { ");
          IF blanknumbered = blankNo THEN PutS("No") ELSE PutS("NoPrint") END;
          PutLn(" }")
        END;
        (* every program package but Pod's, which is prose, has the
           option (decision 42) *)
        IF straight & ~LS.Equal(lang.langSym^, "@Pod") THEN
          PutLn("    straightquotes { Yes }")
        END;
        PutLn("@Begin");
        ch := LoutIO.Get(inFp);
        WHILE ch # LoutIO.eof DO Put(CHR(ch)); ch := LoutIO.Get(inFp) END;
        ok := LoutIO.Close(inFp);
        PutS("@End "); PutS(lang.langSym^); Put(0AX)
      END
    END;
    PutLn("@End @Text")
  END;
  Exit(0)
END Main;

BEGIN
  NEW(line, 1024);
  NEW(fileName, 1); fileName[0] := 0X;
  LS.Clear(save); LS.Clear(msg);
  saveOn := FALSE; outLinepos := 0; outLinestart := TRUE; outFormfeed := FALSE;
  braceDepth := 0; hashTableCount := 0;
  trie := NIL; startLineTrie := NIL;
  Main
END poprg2lout.
