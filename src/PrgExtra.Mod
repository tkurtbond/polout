MODULE PrgExtra;
(* PrgExtra: poprg2lout's languages that prg2lout lacks, Ada (2022) and
   Oberon-2, and the list of all its languages (decision 41; PLAN.md,
   Phase 14.6). Written by hand, where PrgTables is written from
   prg2lout.c by tools/mkprgtables; it takes PrgTables' tokens where
   they serve, and makes the rest on the C's model.

   Haskell's comment {- ... -} is made to nest here, as Haskell's do,
   and Oberon-2's comments nest too.

   Ada's tokens are those of the Ada 2022 Reference Manual's 2.2 to
   2.9: its 74 reserved words, in any case (2.9); character literals
   'x' (2.5), but a tick after a name (an identifier, a ")" or "all")
   being an attribute's (4.1.4), and the word after it its name,
   though it be reserved (X'Range, P'Access); strings in which ""
   stands for " (2.6); numbers with "_" and based numbers with "#"
   (2.4); comments from "--" to the end of the line (2.7). Oberon-2's
   are those of the Oberon-2 report's chapter 3: its 34 reserved words,
   in capitals; strings in "..." or '...', with no escapes; numbers,
   hexadecimal with H and characters with X; comments, which nest. In
   both, a number ends before "..", and a comment whose text begins
   with @ holds Lout, as in the other languages.

   New code for polout, on the model of Basser Lout 3.41's prg2lout.c,
   under the GNU General Public License, version 3 or later (COPYING). *)

IMPORT T := PrgTokens, P := PrgTables;

VAR
  (* every language, in the alphabetical order of prg2lout's *)
  languages*: ARRAY 15 OF T.Language;

(* A token with the C's defaults: no alternate or following command,
   anywhere on a line, no escapes, no bracketing delimiter *)
PROCEDURE New(name: ARRAY OF CHAR; style: INTEGER; command: ARRAY OF CHAR;
  start: ARRAY OF CHAR; legal: T.String; end: ARRAY OF CHAR): T.Token;
  VAR t: T.Token;
BEGIN
  NEW(t);
  t.name := T.S(name);
  t.printStyle := style;
  t.command := T.S(command);
  t.alternateCommand := T.S("");
  t.followingCommand := T.S("");
  IF start # "" THEN T.Add(t.starts, T.S(start)) END;
  t.legal := legal;
  t.escape := T.S(""); t.escapeLegal := T.S("");
  t.innerEscape := T.S(""); t.endInnerEscape := T.S("");
  t.bracketDelimiter := T.S("");
  t.endDelimiter := T.S(end);
  RETURN t
END New;

(* The C's FixedToken: str, printed with command *)
PROCEDURE Fixed(str, command: ARRAY OF CHAR): T.Token;
BEGIN
  RETURN New(str, T.wholeQuoted, command, str, T.S(""), "")
END Fixed;

(* A copy of t, to change without changing the languages t is in *)
PROCEDURE Copy(t: T.Token): T.Token;
  VAR r: T.Token;
BEGIN
  NEW(r); r^ := t^;
  RETURN r
END Copy;

(* s as a String, as it is: T.S would take a backslash in it for the
   start of an octal escape *)
PROCEDURE Str(s: ARRAY OF CHAR): T.String;
  VAR r: T.String;
BEGIN
  NEW(r, LEN(s)); COPY(s, r^);
  RETURN r
END Str;

PROCEDURE Add(l: T.Language; t: T.Token);
BEGIN T.AddToken(l, t)
END Add;

PROCEDURE Keywords(l: T.Language; words: ARRAY OF CHAR);
  VAR i, j: LONGINT; w: ARRAY 32 OF CHAR;
BEGIN
  i := 0;
  WHILE words[i] # 0X DO
    WHILE words[i] = " " DO INC(i) END;
    j := 0;
    WHILE (words[i] # " ") & (words[i] # 0X) DO
      w[j] := words[i]; INC(i); INC(j)
    END;
    w[j] := 0X;
    IF j > 0 THEN T.Add(l.keywords, T.S(w)) END
  END
END Keywords;

(* A number: digits and the letters of legal, ending before ".." *)
PROCEDURE Number(legal: ARRAY OF CHAR): T.Token;
  VAR t: T.Token;
BEGIN
  t := New("number", T.wholeQuoted, "@PN", "", T.S(legal), "");
  t.starts := P.NumberToken.starts;
  t.stopBefore := T.S("..");
  RETURN t
END Number;

PROCEDURE MakeAda(): T.Language;
  VAR l: T.Language; t: T.Token; i: LONGINT; c: INTEGER; s: ARRAY 4 OF CHAR;
    seen: ARRAY 256 OF BOOLEAN;
BEGIN
  NEW(l);
  T.Add(l.names, T.S("Ada")); T.Add(l.names, T.S("ada"));
  l.setupFile := T.S("ada"); l.langSym := T.S("@Ada");
  l.noMatch := T.noMatchError;
  l.caseless := TRUE;
  l.tick := Fixed("'", "@PO");
  T.Add(l.tickWords, T.S("all"));

  t := New("string", T.wholeQuoted, "@PS", '"', P.AllPrintable, '"');
  t.doubledEnd := TRUE;
  Add(l, t);
  (* a character literal: ', any printable character, ' *)
  t := New("character", T.wholeQuoted, "@PS", "", T.S(""), "");
  (* AllPrintable has a backslash twice, as the C's does *)
  i := 0; s[0] := "'"; s[2] := "'"; s[3] := 0X;
  FOR c := 0 TO 255 DO seen[c] := FALSE END;
  WHILE P.AllPrintable[i] # 0X DO
    c := ORD(P.AllPrintable[i]);
    IF ~seen[c] THEN
      seen[c] := TRUE;
      s[1] := P.AllPrintable[i]; T.Add(t.starts, Str(s))
    END;
    INC(i)
  END;
  Add(l, t);
  t := Copy(P.IdentifierToken); t.tickAfter := TRUE; Add(l, t);
  Add(l, Number("0123456789_#.ABCDEFabcdef"));
  Add(l, New("comment", T.wholeQuoted, "@PC", "--", P.AllPrintablePlusTab,
    ""));
  Add(l, P.EiffelCommentEscapeToken);  (* --@ *)

  (* the delimiters (2.2) *)
  Add(l, P.AmpersandToken);
  Add(l, P.LeftParenToken);
  t := Copy(P.RightParenToken); t.tickAfter := TRUE; Add(l, t);
  Add(l, P.StarToken); Add(l, P.PlusToken); Add(l, P.CommaToken);
  Add(l, P.MinusToken); Add(l, P.EiffelDotToken); Add(l, P.SlashToken);
  Add(l, P.ColonToken); Add(l, P.SemicolonToken); Add(l, P.LessToken);
  Add(l, P.EqualToken); Add(l, P.GreaterToken);
  Add(l, P.PythonDecoratorToken);  (* @ *)
  Add(l, P.LeftBracketToken); Add(l, P.RightBracketToken);
  Add(l, P.BarToken);
  Add(l, P.ImpliesToken); Add(l, P.DotDotToken);
  Add(l, P.PythonPowerToken);  (* ** *)
  Add(l, P.AssignToken); Add(l, P.EiffelNotEqualToken);  (* /= *)
  Add(l, P.GreaterEqualToken); Add(l, P.LessEqualToken);
  Add(l, P.PythonBitLeftShiftToken); Add(l, P.PythonBitRightShiftToken);
  (* a box, not BlueNotEqualToken's not equal *)
  Add(l, Fixed("<>", "@PO"));

  Keywords(l, "abort abs abstract accept access aliased all and array at");
  Keywords(l, "begin body case constant declare delay delta digits do");
  Keywords(l, "else elsif end entry exception exit for function generic");
  Keywords(l, "goto if in interface is limited loop mod new not null of");
  Keywords(l, "or others out overriding package parallel pragma private");
  Keywords(l, "procedure protected raise range record rem renames");
  Keywords(l, "requeue return reverse select separate some subtype");
  Keywords(l, "synchronized tagged task terminate then type until use");
  Keywords(l, "when while with xor");
  RETURN l
END MakeAda;

PROCEDURE MakeOberon(): T.Language;
  VAR l: T.Language; t: T.Token;
BEGIN
  NEW(l);
  T.Add(l.names, T.S("Oberon")); T.Add(l.names, T.S("oberon"));
  T.Add(l.names, T.S("Oberon-2")); T.Add(l.names, T.S("oberon-2"));
  l.setupFile := T.S("oberon"); l.langSym := T.S("@Oberon");
  l.noMatch := T.noMatchError;

  Add(l, New("string", T.wholeQuoted, "@PS", '"', P.AllPrintable, '"'));
  Add(l, New("string", T.wholeQuoted, "@PS", "'", P.AllPrintable, "'"));
  Add(l, P.IdentifierToken);
  Add(l, Number("0123456789ABCDEFHX."));
  t := New("comment", T.wholeQuoted, "@PC", "(*", P.AllPrintableTabNLFF,
    "*)");
  t.nests := TRUE;
  Add(l, t);
  Add(l, New("Lout escape", T.nodelimsUnquoted, "", "(*@",
    P.AllPrintableTabNLFF, "*)"));

  (* the operators and delimiters (the report's 3.5) *)
  Add(l, P.PlusToken); Add(l, P.MinusToken); Add(l, P.StarToken);
  Add(l, P.SlashToken); Add(l, P.CircumToken); Add(l, P.AmpersandToken);
  Add(l, P.EiffelDotToken); Add(l, P.CommaToken); Add(l, P.SemicolonToken);
  Add(l, P.BarToken); Add(l, P.LeftParenToken); Add(l, P.RightParenToken);
  Add(l, P.LeftBracketToken); Add(l, P.RightBracketToken);
  Add(l, P.LeftBraceToken); Add(l, P.RightBraceToken);
  Add(l, P.AssignToken); Add(l, P.HatToken); Add(l, P.EqualToken);
  Add(l, Fixed("#", "@A sym {notequal} @PO"));
  Add(l, P.LessToken); Add(l, P.GreaterToken);
  Add(l, P.LessEqualToken); Add(l, P.GreaterEqualToken);
  Add(l, P.DotDotToken); Add(l, P.ColonToken);

  Keywords(l, "ARRAY BEGIN BY CASE CONST DIV DO ELSE ELSIF END EXIT FOR IF");
  Keywords(l, "IMPORT IN IS LOOP MOD MODULE NIL OF OR POINTER PROCEDURE");
  Keywords(l, "RECORD REPEAT RETURN THEN TO TYPE UNTIL VAR WHILE WITH");
  RETURN l
END MakeOberon;

BEGIN
  (* Haskell's block comments nest (the Haskell 2010 Report, 2.3) *)
  P.HaskellCommentToken.nests := TRUE;

  languages[0] := MakeAda();
  languages[1] := P.languages[0];   (* Blue *)
  languages[2] := P.languages[1];   (* C *)
  languages[3] := P.languages[2];   (* Eiffel *)
  languages[4] := P.languages[3];   (* Haskell *)
  languages[5] := P.languages[4];   (* Java *)
  languages[6] := P.languages[5];   (* JavaScript *)
  languages[7] := P.languages[6];   (* Nonpareil *)
  languages[8] := MakeOberon();
  languages[9] := P.languages[7];   (* Perl *)
  languages[10] := P.languages[8];  (* Pod *)
  languages[11] := P.languages[9];  (* Python *)
  languages[12] := P.languages[10]; (* RSL *)
  languages[13] := P.languages[11]; (* Ruby *)
  languages[14] := P.languages[12]  (* Tcl *)
END PrgExtra.
