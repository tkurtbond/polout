# Lout after 3.41: the GitHub fork

polout is a port of Jeffrey Kingston's Basser Lout 3.41, and is
compared with it, byte for byte. Lout has gone on changing since, in
William Bader's fork on GitHub. This file records where each source
comes from, and what the fork changes, compared with Kingston's 3.41,
change by change, with what each change means for polout. It was
written on 2026-12-05. PLAN.md's "Lout after 3.41" is its summary.

The reference stays Kingston's 3.41. Of the fork's changes polout
takes three. One is in a form of its own: an object too high for any
page overflows its page rather than ending the document (PLAN.md's
decision 43). It is at the end, under "An object too high for any
page". The others are `SOURCE_DATE_EPOCH` and `--help` and
`--version` (decision 44), under "Taken as the fork has them".

## The two sources

| What | Where |
|---|---|
| Kingston's Lout 3.41 (the reference) | `/usr/local/sw/src/doctools/lout/lout-2023_06_19`, a tarball with no version control, downloaded from Kingston's page <http://jeffreykingston.id.au/lout/> as <http://jeffreykingston.id.au/lout/lout-3.41.tar.gz> |
| Bader's fork | `/usr/local/sw/src/doctools/lout/lout`, a clone of <https://github.com/william8000/lout> (`git@github.com:william8000/lout.git`), at c8caec6 (2026-10-30), tag 3.43.5 |
| Lout's project page | <http://savannah.nongnu.org/projects/lout>, which the fork's GitHub page points to |

**Kingston's 3.41** is dated June 2023; its files are dated 2023-06-16
and 17. Its `whatsnew` ends: "Changes and new features introduced in
Version 3.41 [June 2023]: No changes to functionality, but lout and
prg2lout now compile using the current Linux C compiler without
generating any error messages". It was downloaded from Kingston's
page, <http://jeffreykingston.id.au/lout/>, whose direct link is
<http://jeffreykingston.id.au/lout/lout-3.41.tar.gz>; savannah's
releases stop at 3.40. Its `lout -V` still says 3.40, since `LOUT_VERSION` was not
changed.

**Bader's fork** begins with Lout's releases from 2.03 to 3.40
(Kingston's 3.40 is b3c8092). Its tags since are its own:

| Tag | Date | What |
|---|---|---|
| 3.41 | 2020-11-02 | 3.40 with the fixes for CVE-2019-19917 and CVE-2019-19918 (f1504df; acdabba). Not Kingston's 3.41 |
| 3.42 | 2020-12-28 | c9a7f64: `CM` and `SF`, image scaling, `AdjustSize`, segmented PostScript |
| 3.42.1, 3.42.2 | 2021-12-19, 2022-11-01 | 3.42.2 has the `tblf` fix below |
| 3.43 | 2024-01-26 | db7053d: fixes for compiler warnings, merging Kingston's June 2023 changes (it keeps a comment "made redundant by other changes JeffK 17/6/23") |
| 3.43.0 to 3.43.5 | to 2026-10-30 | the rest below |

So two programs are called 3.41, and they differ: Kingston's has his
June 2023 fixes for compiler warnings, and Bader's has the CVE fixes.
Bader's 3.43 and later have both.

## How the comparison was made

Each C file (`z*.c`, `prg2lout.c`, `externs.h`) of the tarball was
compared with the fork's HEAD with `diff -w`, after removing comments,
whitespace, `static` and `const`, and the spelling of `bool`. Each
change left was traced to its commit with `git log -S` and `-G`, and
judged by whether it can change output (PostScript, PDF, plain text,
database files), messages, exit status, the input accepted, or a crash.
The library (`include/`, `hyph/` and the rest) was compared with
`diff -r`.

## Changes polout already has

polout fixed each of these when it was ported, or never had it.

- **The CVE fixes** (f1504df, 2020-11-02; CVE-2019-19917 and
  CVE-2019-19918).
  - z02 `srcnext`: a long line at the end of an 8,192-byte block is
    copied before the buffer with no check. The fork bounds it with
    `col > mem_block`. This is PLAN.md's upstream bug 11, fixed in
    Phase 3.
  - z33 `DbRetrieveNext` and z39 `strcollcmp`: `sscanf` into fixed
    buffers, given widths of `MAX_BUFF-1` by the fork.
  - z39 `StringQuotedWord`: the fork stops at `&buff[MAX_BUFF-2]`.
  - polout's text grows as it needs to (`LoutStrings.Buffer`; PLAN.md,
    Phase 1.3), so none of these buffers has a fixed size.
- **Uninitialized sizes** (c9a7f64, 3.42, for "AdjustSize: Up(x) ==
  x!"). The fork sets the column and row sizes in `CopyObject` (z07),
  `insert_split` (z08), `MinSize`'s `ROTATE` (z12) and `BreakObject`'s
  deletion of a rotation (z13). polout's nodes are zeroed when they
  are made or reused (`LoutList`).
- **z37's font count** (db7053d). `font_count` is a `FONT_NUM`, an
  `unsigned short`, and `MAX_FONT` is 65535, so Kingston's test
  `font_count > MAX_FONT` can never be true, and the count wraps to 0.
  This means errors 37.21 and 37.51 are never given. The fork tests
  `>=`. polout's count is an `INTEGER`, so its test works. It takes
  65,535 fonts and sizes to show.
- **prg2lout's `ErrorHeader`** (c9a7f64). Its buffer is `MAX_LINE`
  (1,024) bytes, and it holds "prg2lout", the file name (up to
  `MAX_LINE`) and the position, so a long file name overruns it. The
  fork makes it `MAX_LINE * 2`. poprg2lout's messages are built with
  no fixed size.
- **z14 `KernWordLeftMargin`** (c9a7f64, then c75ada3). The fork
  gives `kerned_glyphs` room for its closing 0X. Kingston's 3.41 had
  already guarded it ("added by JeffK 17/6/2023"). Oberon checks
  bounds.
- **NULL checks** (c75ada3, 2025-03-10).
  - z07 `DisposeObject` returns for a NULL object.
  - z48 `PDFObject_New` gives error 48.1 when it is out of memory,
    and `PDFFont_Set` gains a missing `return`.
  - z22 `SetTarget`: Kingston's code dereferences `cr` with no check
    when it is NULL (its `assert` is compiled out), and the fork gives
    error 22.6 "target of %s is not a cross reference" instead. `cr`
    is NULL only when the galley's closure has no `@Target` argument
    and the first child of its symbol marked as a target has no body.
    No input that makes this was found: a body, or a left or right
    parameter named `@Target`, already gives 22.6 in the reference,
    without a crash. It seems unreachable, and the check is defensive.
  - Oberon checks NIL.
- **z14 `IntervalInit`** (db7053d) now sets `tab_pos` and
  `width_to_tab` in its `AT_END` branch too. They are not read there,
  so nothing changes.

## Changes only to messages

- **z22's message 22.2** (538768b, 2026-02-18): "FindSplitInGalley
  failed" was given an argument (the object's type) that its format
  has no `%s` for. The fork adds ", image %s". polout prints
  Kingston's text, which is what Kingston's lout prints. It is an
  internal error.
- **z08's "word is too long"** (538768b) changes `%d` to `%ld`, which
  only matches C's types.
- **z13 `BreakVcat`** (538768b) gives `b` and `f` initial values of
  0, for the compiler's warning. They are read only once a group has
  begun, which sets them, so nothing changes.

## A change polout never reaches

- **`include/tblf`'s `@PaintBox`** (a8833f6, 2022-11-01): its PDF
  branch names `col` where it means `p`. polout's `data/include/tblf`
  is Kingston's. Under decision 22, `@BackEnd @Case` takes its
  PostScript branch under `-PDF`, so polout never takes the PDF
  branch.

## Changes to output, not adopted

Each of these would make polout differ from the reference, for the
same input.

- **The centimetre** (c9a7f64, 3.42). `CM` was 567 and is now
  `(72*20/2.54)`, 566.93 as a double. Every length or gap in `c` moves
  (z17 `GetWidth` and `GetGap`: `2c` is 1,133 rather than 1,134). The
  packages give most of their defaults in `c`, so most documents'
  output can move. It also changes `-a` and `-P` lengths given in `c`
  for plain text (z01), `FindOptimize`'s `1c` (z46), the PDF back
  end's `cm` (z48, z50, truncated to 566), and the lengths printed in
  messages (z19's warnings, z49 and z50's `EchoLength`).
- **The scale factor** (c9a7f64). `ALT_SCALE_FACTOR_SHIFT` is 12, so
  `SF` (the unit of `@Scale` factors) is 4,096 where it was 256.
  `MAX_FULL_LENGTH` falls from 8,388,607 (about 148 m) to 524,287
  (about 9.2 m), so lengths beyond 9.2 m behave differently. This
  makes included images scale more finely.
- **z49's `/cm`** (c9a7f64) is written as `/cm { %.3f mul }` from the
  new `CM`.
- **z16 `AdjustSize`** (c9a7f64).
  - A negative size is no longer fatal when the object is a
    `ROTATE`. The test looks only at the starting object, not at the
    ancestors the loop climbs to.
  - Whenever `b` or `f` is negative, the fork writes the sizes and
    types to stderr (`b %d < 0, back(x, dim %d) = %d, ...`), not as
    Lout messages, even when it is not built for debugging.
  - Message 16.5 becomes "back < 0; cannot recover from earlier
    errors" or "fwd < 0 and not rotate; cannot recover from earlier
    errors".
  - polout gives Kingston's 16.5 (`LoutConstraints`).
- **`@IncludeGraphic`** (z03; c9a7f64, then d39c1a5, 2025-05-20). The
  fork includes PDF, bitmap and WebP files by converting them with
  `pdftops`, `convert` or `magick`. It also reads
  `@name@start:end` segments of PostScript files. polout's PDF back
  end embeds JPEG and PNG itself (Phase 14.1).
- **Debug builds only**: z27's `-dal` flag, z31's statistics and
  optional system `malloc`, and z48's `Assert` (c9a7f64). Not
  relevant to polout.

## Changes with no effect on behaviour

- **No change in behaviour:** z04 to z06, z09 to z11, z15, z18, z20,
  z21, z24 to z26, z28 to z30, z32, z34, z36, z38, z40 to z45, z47,
  z51 and z52.
- **Only the changes above:** z02, z03, z08, z12, z13, z22, z23, z33,
  z35, z39, z48, z49 and z50.
- **prg2lout.c:** the rest is `bool` becoming `BOOLEAN`, and unused
  tokens and tables (`DotDotToken`, `EqvToken`, `HaskellColonToken`,
  letter tables) dropped (ac3f4cc, "No functionality change", and
  others).
- **z01:** `catclose` is no longer called with an invalid argument
  (5e7b8f9). polout has no message catalogues.
- **The library:**
  - the `hyph/*.lh` files differ by Fedora's patch of the FSF's
    address (cb71303, 2013), in comments;
  - the `doc/` trees differ in `doc/expert/all`, `doc/user/all`,
    `doc/user/mat_summ` and `doc/user/README`. polout's `manuals/` is
    the tarball's.

## An object too high for any page

The fork's c8caec6 (2026-10-30,
z19 `AttachGalley`) says "Plain text output now splits long tables
across pages instead of stopping."

`AttachGalley` handles a forcing galley (`force into`, or a target
that forces). A `@Display` in a document's text is one. When a
component of nonzero size is too tall for the vertical space left,
there are two places this can happen:

- the first component, `y`, doesn't fit `dest`;
- the last component, `z`, doesn't fit `target`, and
  `limiter(hd) != why`.

| | Kingston's 3.41 | The fork, plain text only | polout, every back end |
|---|---|---|---|
| Fits if scaled by more than 0.5 | `@Scale` inserted (19.4, 19.8) | no scaling | `@Scale` inserted (19.4, 19.8) |
| Needs a scale of 0.5 or less | rejected with 19.12 or 19.14, "will try elsewhere" | accepted, with new warnings 19.16 or 19.17, "%s object too high for %s space; page will overflow" | accepted, with 19.16 or 19.17, as the fork |

No page is taller, so in 3.41 a component taller than twice the space
is never placed. The galley stops there, the rest of the document is
lost, and the exit status is 0, with only that warning to show it.

This was checked on 2026-12-05 with a document of "Before.", then a
120-line `@OneRow` in its own paragraph, then "After.":

- under `-p`, lout 3.41 and polout (before decision 43) each print
  "51.0c object too high for 21.6c space; will try elsewhere" and
  write one page with "Before." and nothing else;
- lout 3.41 in PostScript does the same ("61.1c ... 23.7c").

The fork changes plain text only, since plain text cannot scale; in
PostScript and PDF the document is still lost. Any horizontal overflow
is unchanged.

polout, by the user's choice (decision 43, 2026-12-05), lets the
object overflow in every back end, with the fork's warnings 19.16 and
19.17. It still scales where Kingston's 3.41 scales, and only the
height is affected, as in the fork. With it, the test document comes
out whole, in plain text and PostScript: "Before.", the 120 lines
running past the bottom of their page, then "After.". polout warns
"51.0c object too high for 21.6c space; page will overflow" (61.1c and
23.7c in PostScript), and then the size finder's own warning that the
page's size constraint is broken. In PostScript and PDF the
overflowing page is printed with its top at the paper's top (the
first page's height), so that it runs off the bottom of the paper.

Of lout's manuals, only the User's Guide in plain text meets this.
The `@Graph` summary (`gra_summ`) is 51.3c high for a 21.6c page, so
lout 3.41's plain-text User's Guide stops after 264 lines, in its
table of contents. polout's now runs to the end of the index. The difference is listed in
`docs/user/differences.md`, with the tests `tall-object-plain` and
`tall-object-ps`.

## Taken as the fork has them

PLAN.md's decision 44 (2026-12-05).

- **`SOURCE_DATE_EPOCH`** (f483e84, 2025-04-09, by Bernhard M.
  Wiedemann; the fork's tests set it since 9937e8a). z35 `InitTime`
  takes the time from the variable when `strtoll` reads a number
  above 0 from it, else from `time()`, silently, and gives it to
  `localtime` as before. polout does the same (`LoutTime.Now`), with
  local time as the fork has it (the user's choice; `TZ=UTC0` gives
  UTC), and a value past 9999-12-30, which
  podatetime can't hold, read as the clock's. The fork's z48 still
  calls `time()` for the PDF's `/CreationDate`; polout's PDF takes
  `SOURCE_DATE_EPOCH` there too, so that its PDF is reproducible.
  Tests: `epoch-ps`, `epoch-pdf`.
- **`--help` and `--version`** (dd38944, 2026-04-13, by Basile
  Starynkevitch). In z01, an argument beginning `--` that is not an
  option `--name{value}` is checked for these two before error 1.24;
  `--help` prints the usage message, which now lists both, and
  `--version` the version string, each on standard output, with exit
  status 0. polout does the same, its version string being its own.
  prg2lout has neither, and nor has poprg2lout. Tests: `option-help`,
  `option-version`, `usage`.
