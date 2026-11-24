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
