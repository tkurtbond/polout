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
