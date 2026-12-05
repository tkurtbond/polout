MODULE Hello; (* outer (*@ not an escape here *) still outer *)
IMPORT Out;
BEGIN
  IF 1 # 2 THEN Out.String("Hello") END; Out.Ln
END Hello.
