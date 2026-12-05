# Ada and Oberon-2 programs

polout formats Ada (2022) and Oberon-2 programs, as Basser Lout
formats C, Eiffel, Python and the rest: two new packages, `ada` and
`oberon`, with poprg2lout as their filter (PLAN.md, decision 41).
Basser Lout has neither. Haskell's block comments now nest, as
Haskell's do.

## Using them

Include the setup file and put the program in the package's symbol,
just as for the other languages (the User's Guide's chapter on
computer programs):

    @SysInclude { ada }
    @SysInclude { oberon }
    @SysInclude { doc }
    @Doc @Text @Begin
    @ID @Ada {
    procedure Hello is
    begin
       Put_Line ("Hello");
    end Hello;
    }
    @ID @Oberon @Begin
    MODULE Hello;
    IMPORT Out;
    BEGIN Out.String("Hello"); Out.Ln
    END Hello.
    @End @Oberon
    @End @Text

The options are those of every program package: `style` (`fixed`,
`varying`, `symbol`), the fonts and faces of identifiers, keywords,
operators, numbers, strings and comments, `numbered`, `blanklines`
and the rest, set in the symbol or in the `@AdaSetup` and
`@OberonSetup` of a setup file of your own. The setup files are
`ada` and `oberon`, the packages `adaf` and `oberonf`.

poprg2lout takes them as `-lAda` (or `-lada`) and `-lOberon` (or
`-loberon`, `-lOberon-2`, `-loberon-2`), as prg2lout takes the
others:

    poprg2lout -lAda hello.adb > hello.lout
    poprg2lout -lOberon-2 -p fixed Hello.Mod > Hello.lout

## Ada

What poprg2lout knows of Ada is the Ada 2022 Reference Manual's
lexical elements (2.2 to 2.9):

- **Reserved words**, all 74, in any case: `begin`, `Begin` and
  `BEGIN` are all keywords, printed as they are written.
- **Attributes and character literals.** A tick after a name (an
  identifier, `)` or `all`) begins an attribute, and the word after
  it is the attribute's name, printed as an identifier even when it
  is reserved: `X'Range`, `P.all'Access`, `F (X)'Image`,
  `Integer'(5)`. Anywhere else a tick begins a character literal:
  `'a'`, `'''`.
- **Strings**, in which `""` stands for `"`: `"say ""hi"""`.
- **Numbers**, with `_` between digits, and based numbers with `#`:
  `1_000`, `16#FF#`, `2#1010_1010#`, `3.141_59`. A number ends
  before `..`, so `1..10` is a range.
- **Delimiters**, Ada 2022's `@` (the target name) and `[ ]`
  (aggregates) among them, and the compound delimiters `=>`, `..`,
  `**`, `:=`, `/=`, `>=`, `<=`, `<<`, `>>` and `<>`.
- **Comments**, from `--` to the end of the line. A comment beginning
  `--@` holds Lout, as in Eiffel's package.

## Oberon-2

What poprg2lout knows of Oberon-2 is the Oberon-2 report's chapter 3:

- **Reserved words**, all 34, in capitals only, as the language has
  them.
- **Strings** in `"..."` or `'...'`, with no escapes.
- **Numbers**: decimal and real (`1.5E3`, `2.0D2`), hexadecimal with
  `H` (`0FFH`) and characters with `X` (`41X`). A number ends before
  `..`, so `{0..31}` is a set of a range.
- **Operators and delimiters**, `#` among them, which `style { symbol }`
  prints as not-equal, as it prints C's `!=`.
- **Comments**, `(* ... *)`, which nest: `(* a (* b *) c *)` is one
  comment. As in OP2's scanner, `(*)` opens a level too. A
  comment whose text begins with `@`, `(*@ ... *)`, holds Lout.

## In both

The predeclared names (Ada's `Integer` and `Boolean`, Oberon-2's
`INTEGER`, `TRUE`, `FALSE`, `LEN` and `INC`) are identifiers, not
keywords, since a program may declare its own.

As in prg2lout's other languages, an exponent's sign is not part of
its number: `1.0E-3` is printed as the number `1.0E`, the operator
`-` and the number `3`, as C's `1.0e-3` is.

## Haskell

Haskell's block comments, `{- ... -}`, nest, as the Haskell 2010
Report has them (2.3): `{- a {- b -} c -}` is one comment, where
prg2lout ended it at the first `-}`.
