MODULE LoutFilesTest;
(* Tests of LoutFiles: the file table, search paths, and file positions
   in messages. It runs in build/test, and makes the files it opens
   there, all named lf_*. *)

IMPORT Out, LoutIO, LoutLibc, LoutDiag, LS := LoutStrings, N := LoutNodes,
  L := LoutList, F := LoutFiles;

VAR failures: INTEGER;

PROCEDURE Report(ok: BOOLEAN; name: ARRAY OF CHAR);
BEGIN
  IF ok THEN Out.String("ok   - ") ELSE Out.String("FAIL - "); INC(failures) END;
  Out.String(name); Out.Ln
END Report;

PROCEDURE Same(VAR b: LS.Buffer; want, name: ARRAY OF CHAR);
BEGIN
  Report(LS.Equal(b.s^, want), name);
  IF ~LS.Equal(b.s^, want) THEN
    Out.String("  got  ["); Out.String(b.s^); Out.String("]"); Out.Ln;
    Out.String("  want ["); Out.String(want); Out.String("]"); Out.Ln
  END
END Same;

PROCEDURE Make(name, text: ARRAY OF CHAR);
  VAR f: LoutIO.File; ok: BOOLEAN;
BEGIN
  ok := LoutLibc.Remove(name);
  f := LoutIO.Open(name, "w"); LoutIO.String(f, text); ok := LoutIO.Close(f)
END Make;

PROCEDURE Gone(name: ARRAY OF CHAR);
  VAR ok: BOOLEAN;
BEGIN ok := LoutLibc.Remove(name)
END Gone;

PROCEDURE Dir(path: INTEGER; name: ARRAY OF CHAR);
BEGIN F.AddToPath(path, L.MakeWord(N.word, name, LoutDiag.none))
END Dir;

(* The first character of an opened file, which is closed *)
PROCEDURE First(f: LoutIO.File): CHAR;
  VAR c: INTEGER; ok: BOOLEAN;
BEGIN
  c := LoutIO.Get(f); ok := LoutIO.Close(f);
  IF c < 0 THEN RETURN "?" ELSE RETURN CHR(c) END
END First;

PROCEDURE Main;
  VAR a, inc, sub, b2, db, idx, d2, std: INTEGER; p, q: LoutDiag.Pos;
    b: LS.Buffer; f: LoutIO.File; s: LS.String;
BEGIN
  (* the table *)
  a := F.DefineFile("lf_a", "", LoutDiag.none, F.sourceFile, F.sourcePath);
  Report(a = 1, "the first file is number 1");
  LoutDiag.SetPos(p, a, 3, 4);
  inc := F.DefineFile("lf_inc", "", p, F.includeFile, F.includePath);
  LoutDiag.SetPos(q, inc, 5, 6);
  sub := F.DefineFile("lf_sub", "", q, F.includeFile, F.includePath);
  b2 := F.DefineFile("lf_b", "", LoutDiag.none, F.sourceFile, F.sourcePath);
  Report((inc = 2) & (sub = 3) & (b2 = 4), "numbers follow in order");
  Report(F.FileNum("lf_inc", "") = inc, "FileNum finds a file");
  Report(F.FileNum("lf_", "inc") = inc, "FileNum joins name and suffix");
  Report(F.FileNum("lf_none", "") = F.noFile, "FileNum of no file");
  d2 := F.DefineFile("lf_inc", "", LoutDiag.none, F.mappingFile, F.mappingPath);
  Report((d2 = 5) & (F.FileNum("lf_inc", "") = inc),
    "FileNum finds the first of two files with one name");
  s := F.FileName(sub);
  Report(LS.Equal(s^, "lf_sub"), "FileName before opening is as defined");
  Report((F.FileType(a) = F.sourceFile) & (F.FileType(sub) = F.includeFile),
    "FileType");
  Report((F.FirstFile(F.sourceFile) = a) & (F.NextFile(a) = b2)
    & (F.NextFile(b2) = F.noFile), "the source files, in order");
  Report((F.FirstFile(F.includeFile) = inc) & (F.NextFile(inc) = sub)
    & (F.NextFile(sub) = F.noFile), "the include files, in order");
  Report(F.FirstFile(F.fontFile) = F.noFile, "no font files");
  F.PosOfFile(sub, p);
  Report((p.file = inc) & (p.line = 5) & (p.col = 6), "PosOfFile");

  (* positions *)
  LoutDiag.SetPos(p, sub, 7, 8);
  F.FilePos(b, p);
  Same(b, ' "lf_a" 3,4 / "lf_inc" 5,6 / "lf_sub" 7,8', "FilePos follows the includes");
  LoutDiag.SetPos(p, a, 0, 0);
  F.FilePos(b, p);
  Same(b, ' "lf_a"', "FilePos with no line");
  F.FilePos(b, LoutDiag.none);
  Same(b, '', "FilePos of no file");
  LS.Clear(b); F.FileSource(b, sub);
  Same(b, ' file "lf_sub" (from "lf_inc" line 5, from "lf_a" line 3)',
    "FileSource follows the includes");
  LS.Clear(b); F.FileSource(b, a);
  Same(b, ' file "lf_a"', "FileSource of a command-line file");

  (* opening: a source file found only with .lt *)
  Make("lf_a.lt", "A"); Gone("lf_a");
  Dir(F.sourcePath, "");
  f := F.OpenFile(a, FALSE, TRUE);
  Report((f # NIL) & (First(f) = "A"), "a source file found with .lt");
  LS.Clear(b); F.FullFileName(b, a);
  Same(b, "lf_a.lt", "FullFileName adds .lt");
  s := F.FileName(a);
  Report(LS.Equal(s^, "lf_a"), "FileName doesn't");
  LS.Clear(b); F.FileSource(b, inc);
  Same(b, ' file "lf_inc" (from "lf_a" line 3)',
    "FileSource names the files it came from as defined");

  (* opening on a search path of several directories *)
  Make("lf_inc", "I");
  Dir(F.includePath, "lf_nowhere"); Dir(F.includePath, ".");
  f := F.OpenFile(inc, FALSE, FALSE);
  Report((f # NIL) & (First(f) = "I"), "found in the second directory");
  s := F.FileName(inc);
  Report(LS.Equal(s^, "./lf_inc"), "FileName is then the full name");
  LoutDiag.SetPos(p, inc, 1, 2);
  F.FilePos(b, p);
  Same(b, ' "lf_a" 3,4 / "lf_inc" 1,2', "FilePos keeps the defined name");
  LS.Clear(b); LoutDiag.AltFilePos(b, p);
  Same(b, "./lf_inc:1:2", "AltFilePos uses the full name");
  Make("lf_inc", "J");
  f := F.OpenFile(inc, FALSE, FALSE);
  Report((f # NIL) & (First(f) = "J"), "opened again by its full name");
  f := F.OpenFile(sub, FALSE, FALSE);
  Report(f = NIL, "a file on no directory of its path");
  Make("lf_t.lt", "T"); Gone("lf_t");
  d2 := F.DefineFile("lf_t", "", LoutDiag.none, F.includeFile, F.includePath);
  f := F.OpenFile(d2, FALSE, TRUE);
  Report((f # NIL) & (First(f) = "T"), "an include file found with .lt");
  f := F.OpenFile(d2, FALSE, TRUE);
  Report((f # NIL) & (First(f) = "T"), "is reopened with .lt (upstream bug 5)");
  LS.Clear(b); F.FullFileName(b, d2);
  Same(b, "./lf_t.lt", "its FullFileName");

  (* names given in full, and standard input *)
  d2 := F.DefineFile("/lf_nonexistent/lf_x", "", LoutDiag.none,
    F.includeFile, F.includePath);
  f := F.OpenFile(d2, FALSE, FALSE);
  Report(f = NIL, "an absolute name isn't looked for on the path");
  std := F.DefineFile(F.stdinName, "", LoutDiag.none, F.sourceFile, F.sourcePath);
  f := F.OpenFile(std, FALSE, FALSE);
  Report(f = LoutIO.stdin, "- is standard input");

  (* a database's index *)
  Make("lf_d.ld", "D"); Gone("lf_d.li");
  Dir(F.databasePath, "lf_nowhere"); Dir(F.databasePath, ".");
  Make("lf_nowhere.li", "");  (* so a stray file isn't taken *)
  idx := F.DefineFile("lf_d", F.indexSuffix, LoutDiag.none, F.indexFile,
    F.databasePath);
  f := F.OpenFile(idx, TRUE, FALSE);
  Report(f = NIL, "no index beside its database is not found");
  Make("lf_e.li", "E"); Gone("lf_e.ld");
  idx := F.DefineFile("lf_e", F.indexSuffix, LoutDiag.none, F.indexFile,
    F.databasePath);
  f := F.OpenFile(idx, TRUE, FALSE);
  Report((f # NIL) & (First(f) = "E"), "an index with no database is found");

  (* databases written *)
  LoutDiag.SetPos(p, a, 9, 1);
  db := F.DatabaseFileNum(p);
  s := F.FileName(db);
  Report(LS.Equal(s^, "lf_a.ld") & (F.FileType(db) = F.databaseFile),
    "a source file's database is defined");
  Report(F.DatabaseFileNum(p) = db, "and found the second time");
  LoutDiag.SetPos(q, db, 2, 1);
  Report(F.DatabaseFileNum(q) = db, "a database file's position leads to its source's database");
  Report(~F.Updated(db) & (F.LineCount(db) = 0), "not yet updated");
  F.SetUpdated(db, 42);
  Report(F.Updated(db) & (F.LineCount(db) = 42), "SetUpdated");

  (* the hooks: a banner and position, on standard error *)
  LoutDiag.SetPos(p, sub, 7, 8);
  LoutDiag.Error(99, 1, "a warning in lf_sub", LoutDiag.warn, p);
  LoutDiag.SetPos(p, a, 2, 1);
  LoutDiag.Error(99, 2, "a warning in lf_a", LoutDiag.warn, p);

  Gone("lf_a.lt"); Gone("lf_inc"); Gone("lf_d.ld"); Gone("lf_e.li");
  Gone("lf_nowhere.li"); Gone("lf_t.lt");
  IF failures = 0 THEN Out.String("all passed") ELSE
    Out.Int(failures, 0); Out.String(" failed")
  END;
  Out.Ln
END Main;

BEGIN
  failures := 0;
  Main
END LoutFilesTest.
