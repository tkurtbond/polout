# polout

A port of Basser Lout 3.41 (June 2023), Jeffrey H. Kingston's
document formatting system, to idiomatic Oberon-2, built with the
Peaseblossom Oberon Compiler (`poc`). It reads what lout 3.41 reads
and uses its packages, fonts, character maps, hyphenation patterns and
databases. Its output matches lout's: PostScript, PDF and plain text.
Its commands are `polout` and `poprg2lout`, so it can be installed
beside lout.

**Status:** the plan only. The research is in
[docs/developer/lout-port.md](docs/developer/lout-port.md), and the
plan, phase by phase, is in [PLAN.md](PLAN.md). No code has been
written yet.

## Why

- A Lout with bounds-checked arrays and a garbage collector. The C
  builds every document from about 160 kinds of node, overlaid in one
  C union and freed by hand. In Oberon-2 they become record types the
  compiler checks.
- Lout itself (the language, the galley model, the packages) is
  small, regular and well documented, and is worth keeping alive and
  readable.
- A typesetter wherever poc builds, needing only poc's runtime, libc
  and zlib: Linux, FreeBSD, NetBSD and OpenBSD, on amd64, i386 and arm64.
- Oberon modules others can reuse: AFM metrics, Liang hyphenation,
  a PostScript writer, a PDF writer.
- Room to grow after the port: UTF-8 input, OpenType and TrueType
  fonts, and PDF output that draws everything PostScript does.

## How it fits

    polout [options] file ...   > out.ps     (PostScript, the default)
    polout -PDF  file ...       > out.pdf
    polout -p    file ...       > out.txt    (plain text)

A document usually takes several runs. Each run writes the
cross-reference database (`lout.li`, `*.ld`), and the next run reads
it. polout keeps the files those runs write in lout's formats.

## Building

Not yet. It will need `poc`, GNU make, and the poc libraries pounix,
Ropes and podatetime installed in `~/.local/lib/poc`, and zlib for
compressed PDF. Testing against the original needs lout 3.41 built
from source (see AGENTS.md).
ghostscript and poppler-utils are used to check PostScript and PDF
output.

## Licence

Lout is under the GNU General Public License, version 3 or (at your
option) any later version. polout is a translation of it, so it is
under the same licence; see `COPYING` and PLAN.md, decision 1.
