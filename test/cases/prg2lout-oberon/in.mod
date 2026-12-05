MODULE Demo; (* comments (* nest *), and (*) opens a level *) still *)
IMPORT Out;
CONST max = 0FFH; ch = 41X; tab = 9X; eps = 1.5E3; big = 2.0D2;
TYPE P = POINTER TO R; R = RECORD next: P; s: SET END;
VAR a: ARRAY 10 OF INTEGER; p: P; s: SET; i: INTEGER;
BEGIN
  s := {0..31, 3}; i := 0;
  WHILE (i < LEN(a)) & ~(a[i] # max) DO INC(i) END;
  IF (i >= 1) OR (i <= 2) THEN p^.s := s - {1} END;
  Out.String("double"); Out.String('single "quoted"'); Out.Ln
  (*@ @B { a Lout escape } *)
END Demo.
