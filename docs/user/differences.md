# Differences from Basser Lout 3.41

Where polout's behaviour or output differs from the reference's,
deliberately, with the reason and the test that shows it. Any
difference not listed here is a bug (PLAN.md, decision 2).

## The library

- **The program-text packages run `poprg2lout`** (PLAN.md, decision
  12). In `include`, the thirteen packages that format program text
  (`bluef`, `cprintf`, `eiffelf`, `haskellf`, `javaf`,
  `javascriptf`, `npf`, `perlf`, `podf`, `pythonf`, `rslf`, `rubyf`,
  `tclf`) run their filter as `"poprg2lout -r -l<Language>"` where
  upstream's run `"prg2lout -r -l<Language>"`. These 26 command
  words are the only difference between polout's library sources
  (`data/`) and upstream's. Test: to come with poprg2lout (PLAN.md,
  Phase 12).

## Messages

- **Messages name polout.** A file banner says `polout file "..."`
  where lout's says `lout file "..."`, and so do the program's other
  messages (PLAN.md, decision 6). `tools/normalize` makes them the
  same for comparing.
- **Long lines keep their positions** (PLAN.md, upstream bug 4).
  lout keeps a line number in 20 bits and a column in 12, so a
  message about line 1,048,576 or later, or column 4,096 or later,
  gives a wrong position (line 1,048,576 shows no position at all).
  polout gives the true one. Test: `LoutDiagTest`, and a file of
  over 1,048,576 lines checked by hand (PLAN.md, upstream bug 4); a
  source line can't reach column 4,096, since one of 2,048 bytes is
  too long.
- **Long text doesn't overrun** (PLAN.md, upstream bug 3). Where lout
  writes a message, a quoted word or an index line's fields into a
  512-byte buffer, a longer one overruns it, with no telling what
  follows. polout writes all of it. Test: `LoutStringsTest`; cases to
  come.
- **`-e` with `-r` keeps every run's messages** (PLAN.md, upstream
  bug 8). lout opens the `-e` file again on each run, over itself,
  and loses the last run's messages; polout opens it once, so it
  holds what lout writes to standard error without `-e`. Test: the
  case `runs-error-file`.
- **`-m` with no number says 0** (PLAN.md, upstream bug 10), where
  lout says whatever its stack held. Test: none, since lout's number
  differs from run to run.

## Reading Lout

- **A long line at a block's end is reported** (PLAN.md, upstream bug
  11). Where a line of 2,048 bytes or more crosses the end of one of
  the 8,192-byte blocks lout reads, lout writes before its buffer and
  carries on; polout gives the fatal error 2.15, "line is too long".
  Test: the case `line-too-long-block`.
- **`@Include` without `{` reads what follows once** (PLAN.md,
  upstream bug 12). After warning 2.9, lout reads the token after
  `@Include` a second time, counting its newlines twice, so later
  messages give later lines than the true ones; polout's are true.
  Test: the case `include-no-brace-lines`.
- **An `@Include` name that is not a word is skipped** (PLAN.md,
  upstream bug 13). After error 2.10, lout reads the object again as
  text; polout reads on after it. Test: the case `include-not-word`.
- **A precedence too large to hold is too high** (PLAN.md, upstream
  bug 14). lout's wraps, and it may say "precedence is too low (10
  substituted)"; polout says "precedence is too high (100
  substituted)". Test: the case `def-precedence-overflow`.
- **Verbatim lines have no limit** (PLAN.md, upstream bug 16).
  `@Verbatim` and `@RawVerbatim` in lout drop what is past a line's
  512th byte and the line breaks after it; polout keeps them. Test:
  to come once polout writes output.
- **`else` among the words of a `@Yield`'s choice is taken as such**
  (PLAN.md, upstream bug 17). Test: to come once polout writes
  output.

## Objects

- **`@Next` does not overflow** (PLAN.md, upstream bug 25). lout
  reads the number as an `int`, so `@Next 99999999999` gives
  `1215752192` and `@Next 2147483647` gives `-2147483648`; polout
  increments the digits, giving `100000000000` and `2147483648`.
  Test: `LoutManifestTest`.
- **`@Next` keeps `@Strut`** (PLAN.md, upstream bug 24). lout's new
  word loses the strut of the word it replaces; polout's keeps it.
  Test: to come once polout writes output.
- **`@Plus` and `@Minus` do not overflow** (PLAN.md, upstream bug
  26). lout's result past an `int`'s range is undefined; polout's is
  exact (`2147483647 @Plus 1` is `2147483648`), and an operand
  outside an `int`'s range gives `???`, as one that is not a number
  does in both. Test: `LoutManifestTest`.
- **Warnings 8.11 and 8.12 print `???` for a tag that is not a word**
  (PLAN.md, upstream bug 27), where lout prints whatever the memory
  holds. Test: `LoutManifestTest`.
