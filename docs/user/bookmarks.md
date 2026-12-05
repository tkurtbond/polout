# PDF bookmarks

polout gives PDF documents bookmarks (an outline) for their headings,
and adds a symbol, `@Bookmark`, for making bookmarks of your own
(PLAN.md, decision 39). Basser Lout has neither.

## Headings

Every chapter, section, subsection, sub-subsection, appendix,
preface, introduction, part, contents, index and bibliography that
the standard packages (`doc`, `report`, `book`, `slides`) print a
heading for has a bookmark, numbered or not, whether or not the
document has a table of contents. Its title is the heading's number
and title, as the heading prints them, in plain text:

    Chapter 1 First Steps
      1.1 Installing
        1.1.1 On Linux
      1.2 Running
    Appendix A Options

A section is under its chapter, a subsection under its section, and
so on, by the heading's contents indent. A part is at the top, and
everything after it, to the next part, is under it, back matter
included. Bookmarks start closed: only the top level shows until
one is opened. The PDF opens with its bookmarks shown
(`/PageMode /UseOutlines`), and each goes to the top left of its
heading.

There is nothing to turn on. Plain text (`-p`, `-P`) has no
bookmarks.

## PostScript

In PostScript polout writes the bookmarks as pdfmarks: a `/DEST`
where each heading is, and `/OUT` marks and a `/DOCVIEW` after the
last page. Printers and viewers ignore them; Ghostscript's `ps2pdf`
and Distiller turn them into the same bookmarks that polout's own
PDF has:

    polout book.lout > book.ps
    ps2pdf -sPAPERSIZE=a4 book.ps

## `@Bookmark`

    level @Bookmark title

prints nothing, and takes no room, but makes a bookmark that goes to
where it is printed (as `@LinkDest @Null` would be a destination
there). `title` is any object; the bookmark's text is its words, in
order, with a space where the object has white space or a gap between
them. Fonts, colours and other operators are left out, only what they
apply to is kept. `level` is a word beginning with a number: `-1`,
`0`, `2.5f` (a unit after the number is ignored; a word with no number
is level 0). A bookmark goes under the nearest bookmark before it
whose level is smaller, so

    -1 @Bookmark { Part One }
    0 @Bookmark { Getting started }
    1 @Bookmark { Installing }
    0 @Bookmark { Reference }

gives

    Part One
      Getting started
        Installing
      Reference

Since headings' bookmarks use the levels -1 (a part) and the
heading's contents indent (`0f` for a chapter, or for a report's or a
document's section, more for the levels below), a level between two
of those puts your bookmark between them.

`@Bookmark` is polout's own; Basser Lout reports it as an unknown
symbol, so a document that uses it can't be formatted by lout.

## Titles beyond ASCII

Without `-8`, a title is in its fonts' encoding (Latin-1 for the
standard fonts), as Lout's PDF document information is. Under `-8`
([utf8.md](utf8.md)) a title is the characters of the source: Latin-1
where all its characters are, else UTF-16, so a title in Greek or
Cyrillic shows as written in the bookmarks, even where the font has
no glyphs for it.
