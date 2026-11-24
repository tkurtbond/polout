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
  polout gives the true one. Test: `LoutDiagTest`; a case to come
  with Phase 3.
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
