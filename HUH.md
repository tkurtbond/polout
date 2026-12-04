# HUH.md

Behaviour of lout that looks odd, where it is not clear that lout is
wrong, and that polout keeps so that its output stays the same as
lout's. Each was raised with the user, who chose to keep it; the date
is when. Bugs that polout fixes are in PLAN.md ("Upstream bugs") and
[docs/user/differences.md](docs/user/differences.md) instead.

## `@Underline`, `@Meld`, `@Common` and `@Rump` turn off `@PAdjust` for what follows them

Kept 2026-11-24 (found reading z08.c, 2026-11-23).

In z08.c's `Manifest`, a paragraph (`ACAT`) records whether it is to be
adjusted (`@PAdjust`) and turns adjustment off only in a copy of the
style, for what is inside it:

```c
case ACAT:
  StyleCopy(save_style(x), *style);
  adjust_cat(x) = padjust(*style);
  StyleCopy(new_style, *style);
  padjust(new_style) = FALSE;
```

But `@Underline`, which becomes a paragraph, turns it off in the style
`Manifest` was given, not in a copy (and saves the style after doing
so, where `ACAT` saves it before):

```c
case UNDERLINE:
  type(x) = ACAT;
  adjust_cat(x) = padjust(*style);
  padjust(*style) = FALSE;
  StyleCopy(save_style(x), *style);
```

and `@Meld`, `@Common` and `@Rump` do the same when they wrap a
parameter that is not a paragraph in one (`newx1`, `newx2`).

The style given is often not the caller's own: `ManifestCat` gives
each child of a `|` or `/` concatenation the same copy, `new_style`.
So once one child is an `@Underline` (or one of the others with a
parameter that is not a paragraph), the children after it in the
same concatenation are manifested with `padjust` off, and a paragraph
among them is not adjusted though an `@PAdjust` encloses them all.
The children before it are not affected.

polout does the same: `LoutManifest.Manifest`'s `UNDERLINE` case and
its `MeldPart` set `style.padjust := FALSE` on the `VAR` style they
were given. Test: to come once polout writes output.

## `GazumpOptimize` tests the same condition twice

Kept 2026-12-03 (found porting z46.c, 2026-12-03).

When an optimized galley is gazumped, z46.c's `GazumpOptimize` records
the size of the target area just completed: the largest size if the
target is external, otherwise the area's own constraint.

```c
if( (gall_dir(hd) == COLM && external_hor(dest)) ||
    (gall_dir(hd) == COLM && external_hor(dest)) )
{ SetConstraint(constraint(tmp), MAX_FULL_LENGTH, MAX_FULL_LENGTH, MAX_FULL_LENGTH);
}
else
{ Parent(prnt, Up(dest));
  Constrained(prnt, &constraint(tmp), gall_dir(hd), &junk);
}
```

Both halves are the same, and neither has a side effect (`gall_dir`
and `external_hor` are field reads, externs.h), so the test is simply
`gall_dir(hd) == COLM && external_hor(dest)`. The second half was
surely meant to be another case, but which is a guess: externs.h says
`external_hor` is true of a symbol external in a horizontal galley and
`external_ver` in a vertical one, which suggests other pairings than
the one written. A change would reach only an optimized galley whose
target is external in the other direction, which no case or manual
has.

polout does the same: `LoutOptimize.GazumpOptimize` tests
`(h.gallDir = N.colm) & dest(N.Object).externalHor` once. Test:
`optimize-book` reaches `GazumpOptimize`.

## A failed filter leaves its output file

Kept 2026-12-03 (found in the filter spike, Phase 1.3, 2026-11-23).

z40.c's `FilterExecute` removes the filter's output, `lout<n>`, after
reading it back, but only when the command succeeds. When it fails,
the command's `> @FilterOut` may have made `lout<n>`, and lout leaves
it in the current directory beside the document (the inputs,
`louti<n>`, are removed whatever happens, at `FilterScavenge`). What
a failed filter wrote may help to find out why it failed.

polout does the same: `LoutFilter.Execute` removes `lout<n>` only on
status 0. Test: `filter-fail`, whose `files/` holds `lout1`.

## A Perl regular expression over several lines repeats its operator

Kept 2026-12-03 (found reading prg2lout.c, 2026-12-03).

prg2lout prints a quoted token that runs over several lines a line at
a time: at each line break `Emit` closes the token (`EndEmit`), writes
the newline, and opens it again (`StartEmit`) with its whole command,
and `EndEmit` writes the token's following command each time. For a
string that is harmless, each line being `@PS{...}`. A Perl regular
expression's command holds its operator and delimiter, and its
following command the closing delimiter, so `$x =~ /(ab` newline
`cd)/x` comes out as

```
@PI{$x} @PO{"=~"} @PS{"/"}@PS{(ab}@PS{"/"}
@PO{"=~"} @PS{"/"}@PS{cd)}@PS{"/"}@PK{x}@PO{;}
```

and the reader sees `=~ /.../` twice. Doing otherwise would mean
deciding which part of each command to repeat, which prg2lout's tables
don't say. poprg2lout does the same. Test:
`prg2lout-perl-regex-lines`.
