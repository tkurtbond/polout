MODULE LoutHyphTest;
(* Tests of LoutLanguages and LoutHyph: languages defined as langdef
   defines them, @Language's changes, the endings of sentences, and
   words hyphenated, in English with lout's own patterns and in small
   languages whose hyphenation files the test writes. The English
   breaks expected are those of the C's Hyphenate run over the
   reference's english.lp (checked 2026-11-24), less those inside
   Times's ligatures. Runs in the directory it is started in, writing
   fonts.ld, the hyphenation files and their packed files there; the
   warnings go to standard error, compared with LoutHyphTest.errors. *)

IMPORT Out, D := LoutDiag, LoutIO, LS := LoutStrings, N := LoutNodes,
  L := LoutList, F := LoutFiles, S := LoutSymbols, Lex := LoutLex,
  C := LoutCommand, H := LoutHooks, Predef := LoutPredef,
  P := LoutParser, E := LoutEnv, Col := LoutColour, O := LoutObjectIO,
  Maps := LoutMaps, Fonts := LoutFonts, Lang := LoutLanguages,
  Hyph := LoutHyph;

VAR
  failures: INTEGER;
  db: INTEGER;  (* fonts.ld *)
  style: N.Style;
  line: INTEGER;
  english, tiny, none, empty, holder: INTEGER;  (* the languages *)

PROCEDURE Report(ok: BOOLEAN; name: ARRAY OF CHAR);
BEGIN
  IF ok THEN Out.String("ok   - ") ELSE Out.String("FAIL - "); INC(failures) END;
  Out.String(name); Out.Ln
END Report;

(* file name, with the text s, its lines ended by "|" and "~" for a
   double quote *)
PROCEDURE Write(name, s: ARRAY OF CHAR);
  VAR f: LoutIO.File; i: INTEGER;
BEGIN
  f := LoutIO.Open(name, "w"); i := 0;
  WHILE s[i] # 0X DO
    IF s[i] = "|" THEN LoutIO.Char(f, 0AX)
    ELSIF s[i] = "~" THEN LoutIO.Char(f, '"')
    ELSE LoutIO.Char(f, s[i])
    END;
    INC(i)
  END;
  IF ~LoutIO.Close(f) THEN Report(FALSE, "file written") END
END Write;

(* file from, copied to file to *)
PROCEDURE Copy(from, to: ARRAY OF CHAR);
  VAR f, g: LoutIO.File; c: INTEGER;
BEGIN
  f := LoutIO.Open(from, "r"); g := LoutIO.Open(to, "w");
  c := LoutIO.Get(f);
  WHILE c # LoutIO.eof DO LoutIO.Char(g, CHR(c)); c := LoutIO.Get(f) END;
  IF ~LoutIO.Close(f) OR ~LoutIO.Close(g) THEN Report(FALSE, "file copied") END
END Copy;

(* fonts.ld, with Times Base, the only font *)
PROCEDURE Database;
BEGIN
  Write("fonts.ld", "{ @FontDef|    @Tag { Times-Base }|    @Family { Times }|    @Face { Base }|    @Name { Times-Roman }|    @Metrics { Ti-Rm }|    @Mapping { LtLatin1.LCM }|}|")
END Database;

(* The databases' DbRetrieve, finding fonts.ld's one entry *)
PROCEDURE Retrieve(dbx: N.Node; gall: BOOLEAN; sym: N.Node;
    tag: ARRAY OF CHAR; VAR seq: LS.String; VAR dfnum: INTEGER;
    VAR dfpos: LONGINT; VAR dlnum: INTEGER; VAR cont: LONGINT): BOOLEAN;
BEGIN
  IF tag = "Times-Base" THEN
    dfnum := db; dfpos := 0; dlnum := 1; cont := 0; RETURN TRUE
  END;
  RETURN FALSE
END Retrieve;

PROCEDURE Word(s: ARRAY OF CHAR): N.Word;
  VAR p: D.Pos;
BEGIN INC(line); D.SetPos(p, db, line, 1); RETURN L.MakeWord(N.word, s, p)
END Word;

(* an ACAT of the words of s, with a gap between each two *)
PROCEDURE Para(s: ARRAY OF CHAR): N.Node;
  VAR x, g: N.Node; o: N.Item; i, j: INTEGER; w: ARRAY 64 OF CHAR;
BEGIN
  x := L.New(N.acat); o := x(N.Item); INC(line); D.SetPos(o.pos, db, line, 1);
  i := 0;
  WHILE s[i] # 0X DO
    j := 0;
    WHILE (s[i] # 0X) & (s[i] # " ") DO w[j] := s[i]; INC(i); INC(j) END;
    w[j] := 0X;
    IF L.Down(x) # x THEN g := L.NewGapObj(); L.Link(x, g) END;
    L.Link(x, Word(w));
    IF s[i] = " " THEN INC(i) END
  END;
  RETURN x
END Para;

(* langdef names { inside }: the new language's number. The names are
   an ACAT of words with no gaps, as ReadLangDef gives them *)
PROCEDURE Define(names, inside: ARRAY OF CHAR): INTEGER;
  VAR nm, link, y: N.Node;
BEGIN
  nm := Para(names); link := L.Down(nm);
  WHILE link # nm DO
    y := L.Child(link); link := L.NextDown(link);
    IF y.kind = N.gapObj THEN L.DisposeChild(L.PrevDown(link)) END
  END;
  Lang.Define(nm, Para(inside)); RETURN Lang.Count()
END Define;

(* words s in language lnum, with hyphenation on, as Hyphenate is given
   them: an ACAT of measured words, each two with a space between; a
   word "&" stands for the gap &0ch, a hyphenation gap *)
PROCEDURE Words(s: ARRAY OF CHAR; lnum: INTEGER): N.Node;
  VAR x, link, y, next: N.Node; w: N.Word; g: N.GapObj;
BEGIN
  x := Para(s);
  link := L.Down(x);
  WHILE link # x DO
    y := L.Child(link); next := L.NextDown(link);
    IF N.IsWord(y.kind) THEN
      w := y(N.Word);
      IF LS.Equal(w.text^, "&") THEN
        (* the gap before it becomes &0ch; it and the gap after go *)
        y := L.Child(L.PrevDown(link)); g := y(N.GapObj);
        N.SetGap(g.gap, TRUE, FALSE, TRUE, N.fixedUnit, N.hyphMode, 0);
        L.Link(g, Word("0ch"));
        IF next # x THEN next := L.NextDown(next); L.DisposeChild(L.PrevDown(next)) END;
        L.DisposeChild(link)
      ELSE
        w.wordFont := style.font; w.wordColour := 1; w.wordLanguage := lnum;
        w.wordLigatures := TRUE; w.wordStrut := FALSE;
        w.wordBaselinemark := FALSE; w.wordHyph := TRUE;
        Fonts.WordSize(w)
      END
    END;
    link := next
  END;
  RETURN x
END Words;

(* the first word of Words(s, lnum) *)
PROCEDURE First(s: ARRAY OF CHAR; lnum: INTEGER): N.Word;
  VAR x, y: N.Node;
BEGIN
  x := Words(s, lnum); y := L.Child(L.Down(x)); RETURN y(N.Word)
END First;

(* ACAT x as text: its words, "-" for a hyphenation gap and " " for
   any other *)
PROCEDURE Text(x: N.Node; VAR b: LS.Buffer);
  VAR link, y: N.Node;
BEGIN
  LS.Clear(b); link := L.Down(x);
  WHILE link # x DO
    y := L.Child(link);
    IF N.IsWord(y.kind) THEN LS.Append(b, y(N.Word).text^)
    ELSIF y(N.GapObj).gap.mode = N.hyphMode THEN LS.Char(b, "-")
    ELSE LS.Char(b, " ")
    END;
    link := L.NextDown(link)
  END
END Text;

(* s in language lnum hyphenated, as expected *)
PROCEDURE Check(name, s: ARRAY OF CHAR; lnum: INTEGER; expected: ARRAY OF CHAR);
  VAR x: N.Node; b: LS.Buffer;
BEGIN
  x := Hyph.Hyphenate(Words(s, lnum));
  Text(x, b);
  IF ~LS.Equal(b.s^, expected) THEN
    Out.String("  got "); Out.String(b.s^); Out.Ln
  END;
  Report(LS.Equal(b.s^, expected), name)
END Check;

(* each fragment of a hyphenated word measured as a word of its own *)
PROCEDURE Sizes(): BOOLEAN;
  VAR x, link, y: N.Node; w, z: N.Word; ok: BOOLEAN;
BEGIN
  x := Hyph.Hyphenate(Words("documentation", english));
  ok := TRUE; link := L.Down(x);
  WHILE link # x DO
    y := L.Child(link);
    IF N.IsWord(y.kind) THEN
      w := y(N.Word); z := Word(w.text^);
      z.wordFont := w.wordFont; z.wordColour := 1;
      z.wordLanguage := english; z.wordLigatures := TRUE;
      Fonts.WordSize(z);
      ok := ok & (z.fwd[N.colm] = w.fwd[N.colm]) & (w.fwd[N.colm] > 0)
        & (z.back[N.colm] = w.back[N.colm])
        & (z.wordLanguage = w.wordLanguage) & (z.wordFont = w.wordFont)
    END;
    link := L.NextDown(link)
  END;
  RETURN ok
END Sizes;

PROCEDURE Run;
  VAR a: INTEGER; cs, root, dbx: N.Node; s: LS.String; w: N.Word;
BEGIN
  D.Init; S.Init; Lex.Init; F.Init;
  a := F.DefineFile("in.lt", "", D.none, F.sourceFile, F.sourcePath);
  C.Parse(1);
  Col.Init(C.useTexture); Predef.Init; Lang.Init; Maps.Init; Fonts.Init;
  Hyph.Init; E.Init; O.Init;
  db := F.DefineFile("fonts", F.dataSuffix, D.none, F.databaseFile,
    F.databasePath);
  F.AddToPath(F.fontPath, L.MakeWord(N.word, "../../data/font", D.none));
  F.AddToPath(F.mappingPath, L.MakeWord(N.word, "../../data/maps", D.none));
  F.AddToPath(F.hyphPath, L.MakeWord(N.word, "", D.none));
  S.PushScope(S.startSym, FALSE, FALSE);
  Lex.Push(F.FirstFile(F.sourceFile), 0, F.sourceFile, 1, FALSE);
  P.InitParser(C.crossDbName^);
  H.DbRetrieve := Retrieve;
  cs := L.New(N.crossSym); root := L.New(N.acat); dbx := L.New(N.acat);
  L.Link(root, cs); L.Link(dbx, cs);
  Predef.fontDefSym.crossSym := cs;
  Fonts.Change(style, Para("Times Base 12p"));
  Report(style.font = 2, "Times Base 12p");

  (* the languages *)
  english := Define("English en", "english . : ! ? .) ?) !)");
  tiny := Define("Tiny", "tiny .");
  none := Define("None", "- .");
  empty := Define("Empty", "empty .");
  holder := Define("Holder", "holder .");
  Report((english = 1) & (holder = 5) & (Lang.Count() = 5), "five languages");
  s := Lang.String(english);
  Report(LS.Equal(s^, "English"), "a language's first name");
  w := Lang.Hyph(english);
  Report(LS.Equal(w.text^, "english"), "its hyphenation file");
  Report(Lang.Hyph(none) = NIL, "- is no hyphenation file");
  Report(Lang.SentenceEnds(".") & Lang.SentenceEnds(")")
    & Lang.SentenceEnds("?") & ~Lang.SentenceEnds("a"),
    "the last characters of sentence endings");

  (* @Language *)
  style.language := 0;
  Lang.Change(style, Word("en"));
  Report(style.language = english, "@Language by a second name");
  Lang.Change(style, Word("Tiny"));
  Report(style.language = tiny, "@Language by a first name");
  Lang.Change(style, Word(""));
  Report(style.language = tiny, "an empty @Language changes nothing");
  Lang.Change(style, Word("Klingon"));        (* 43.7 *)
  Lang.Change(style, Para("English Tiny"));   (* 43.6 *)
  Report(style.language = tiny, "bad @Languages change nothing");

  (* the ends of sentences *)
  w := First("dog.", english);
  Report(Lang.WordEndsSentence(w, TRUE), "dog. ends a sentence");
  w := First("DR.", english);
  Report(Lang.WordEndsSentence(w, FALSE) & ~Lang.WordEndsSentence(w, TRUE),
    "DR. does only if a capital may come before");
  w := First("dog?)", english);
  Report(Lang.WordEndsSentence(w, TRUE), "dog?) ends a sentence");
  w := First("dog,", english);
  Report(~Lang.WordEndsSentence(w, FALSE), "dog, does not");
  w := First("dog.", none);
  Report(Lang.WordEndsSentence(w, TRUE), "dog. in another language with .");
  w := First("dog?", none);
  Report(~Lang.WordEndsSentence(w, FALSE), "dog? not, in one without ?")
END Run;

PROCEDURE Hyphenation;
  VAR b, e: LS.Buffer;
BEGIN
  (* English, with lout's patterns, the packed file made here *)
  Check("English words", "hyphenation international typesetting documentation mathematical",
    english, "hy-phen-ation in-ter-na-tion-al type-set-ting doc-u-men-ta-tion math-e-mat-i-cal");
  Check("punctuation around a word", "(expression) reflection, encyclopedia.",
    english, "(ex-pres-sion) re-flec-tion, en-cy-clo-pe-dia.");
  Check("short words, and a capital", "table affix Ligature",
    english, "ta-ble af-fix Lig-a-ture");
  (* Times's ligatures are fi and fl: no break inside one. The patterns
     give benef-i-cent, be-at-if-i-cal and beef-less *)
  Check("no breaks inside ligatures", "beneficent beatifical beefless",
    english, "benefi-cent be-at-ifi-cal beefless");
  (* bug 39: the C cleared the place one on for each punctuation
     character at the start, giving (benef-icent) and ((beef-less) *)
  Check("ligatures after punctuation", "(beneficent) ((beefless)",
    english, "(benefi-cent) ((beefless)");
  Check("a word with a hyphen", "well-known self-",
    english, "well--known self-");
  Check("&0ch stops breaks either side", "documentation & documentation",
    english, "documentation-documentation");
  Report(Sizes(), "each fragment measured");

  (* a language with no hyphenation file, a placeholder, and one whose
     file has no patterns (bug 38) *)
  Check("no hyphenation file", "documentation", none, "documentation");
  Check("a placeholder", "documentation", holder, "documentation");
  Check("no patterns", "documentation", empty, "documentation");

  (* Tiny: classes, an escape, exceptions, a length limit, and a
     pattern last, which the C lost from the packed file (bug 36) *)
  Check("Tiny's exception", "abcdefgh", tiny, "ab-cdef-gh");
  (* f1e and e1d: gf-e-d; in the C f1e, put in last, was lost *)
  Check("Tiny's patterns", "gfedcbag (agfedcb)", tiny, "gf-e-dcbag (agf-e-dcb)");
  (* 1a\"a and \"a1: breaks either side of the a before 344X and
     after it *)
  LS.Clear(b); LS.Append(b, "aaaa"); LS.Char(b, 0E4X); LS.Append(b, "aaa");
  LS.Clear(e); LS.Append(e, "aaa-a"); LS.Char(e, 0E4X); LS.Append(e, "-aaa");
  Check("an escape", b.s^, tiny, e.s^);
  (* LengthLimit 3: a1b2c3d4 is too long to be used *)
  Check("the length limit", "babcdab", tiny, "babcdab");
  (* a character in no class (KILL) stops all breaks in its word, and
     ends the run to be broken *)
  Check("a character in no class", "gfedcbaz gfedcbag", tiny, "gfedcbaz gf-e-dcbag");

  (* read again, from the packed files *)
  Hyph.Init;
  Check("English from its packed file", "hyphenation documentation",
    english, "hy-phen-ation doc-u-men-ta-tion");
  Check("Tiny from its packed file", "abcdefgh gfedcbag", tiny, "ab-cdef-gh gf-e-dcbag");

  (* a hyphenation file that is not there: 36.8 *)
  Check("a missing file", "documentation",
    Define("Missing", "missing ."), "documentation");
  (* a bad LengthLimit: 36.20 *)
  Check("a bad length limit", "documentation",
    Define("Bad", "bad ."), "documentation")
END Hyphenation;

BEGIN
  failures := 0; line := 0;
  Database;
  Copy("../../data/hyph/english.lh", "english.lh");
  (* \"a, which is 344X, is a class of its own *)
  Write("tiny.lh", "Lout hyphenation information|% a test language|Classes: .() a b c d e f g h \~a % no z|Exceptions: ab-cdef-gh|LengthLimit: 3|Patterns:|a1b2c3d4|.a2 1a\~a \~a1|e1d f1e|");
  Write("empty.lh", "Lout hyphenation information|Classes: .|Patterns:|");
  Write("holder.lh", "Lout hyphenation placeholder|");
  Write("bad.lh", "Lout hyphenation information|Classes: . a|LengthLimit: x|Patterns:|a1a|");
  Run; Hyphenation;
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END LoutHyphTest.
