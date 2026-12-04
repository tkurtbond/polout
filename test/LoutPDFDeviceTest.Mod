MODULE LoutPDFDeviceTest;
(* Tests of LoutPDFDevice, the PDF device of LoutPS: the content
   stream small programs make, run in a device whose base matrix is
   [2 0 0 2 10 20], so that PostScript's space and the stream's
   differ. Each stream was checked by hand, 2026-12-04: what is drawn,
   and that q, colours and line state are written only when they must
   be. Text needs a font's metrics, which a unit test has none of, so
   it is left to the case tests. *)

IMPORT Out, LS := LoutStrings, PS := LoutPS, W := LoutPDFWriter,
  Dev := LoutPDFDevice;

VAR dev: Dev.Device; base: PS.Matrix;

(* text run from a new state, and the stream it makes *)
PROCEDURE Run(name, text: ARRAY OF CHAR);
  VAR msg: LS.Buffer; res: INTEGER; s: LS.String;
BEGIN
  dev.Start(base); PS.NewState(base); PS.SetCount(0);
  (* as a client does; PostScript's user space is the stream's, so its
     line width, 1, is the stream's *)
  dev.Assume(PS.gs, 1);
  res := PS.Run(text, msg);
  dev.Finish; s := dev.Content();
  Out.String("# "); Out.String(name); Out.Ln;
  IF res # PS.ok THEN Out.String("error: "); Out.String(msg.s^); Out.Ln END;
  IF Dev.Noted(msg) THEN Out.String("noted: "); Out.String(msg.s^); Out.Ln END;
  Out.String(s^)
END Run;

PROCEDURE Texture(name, text: ARRAY OF CHAR);
  VAR p: W.Pattern; msg: ARRAY 128 OF CHAR; t: ARRAY 512 OF CHAR; res, k: INTEGER;
BEGIN
  COPY(text, t);
  res := Dev.Texture(t, p, msg);
  Out.String("# "); Out.String(name); Out.String(": ");
  CASE res OF
  | Dev.bad: Out.String("bad, "); Out.String(msg); Out.Ln
  | Dev.solid: Out.String("solid"); Out.Ln
  | Dev.pattern:
      Out.String("pattern, matrix");
      FOR k := 0 TO 5 DO Out.Char(" "); Out.Real(p.matrix[k], 0) END;
      Out.Ln; Out.String(p.content^)
  END
END Texture;

BEGIN
  Dev.StartInterpreter;
  NEW(dev); PS.SetDevice(dev);
  PS.Identity(base); base[0] := 2; base[3] := 2; base[4] := 10; base[5] := 20;
  Run("fill, in the base's space", "0 0 moveto 10 0 lineto 10 5 lineto closepath fill");
  Run("eofill and a curve", "0 0 moveto 1 2 3 4 5 6 curveto eofill");
  Run("a colour, written once", "0.5 setgray 0 0 moveto 1 1 lineto fill 0 0 moveto 1 0 lineto fill");
  Run("a stroke, scaled evenly", "3 setlinewidth 1 setlinecap 2 2 scale 0 0 moveto 4 4 lineto stroke");
  Run("a stroke, scaled unevenly", "1 0 0 setrgbcolor 3 1 scale 0 0 moveto 1 1 lineto stroke");
  Run("a dash", "[3 1] 0 setdash 0 0 moveto 5 0 lineto stroke");
  Run("gsave with nothing painted writes no q", "gsave 0.2 setgray grestore 0 0 moveto 1 0 lineto 1 1 lineto fill");
  Run("gsave around a fill", "gsave 0 0 1 setrgbcolor 0 0 moveto 1 0 lineto 1 1 lineto fill grestore 0 0 moveto 2 0 lineto 2 2 lineto fill");
  Run("a clip", "0 0 moveto 4 0 lineto 4 4 lineto clip newpath 0 0 moveto 8 8 lineto stroke");
  Run("a clip of no path hides what follows", "newpath clip 0 0 moveto 1 0 lineto 1 1 lineto fill");
  Run("cmyk", "0 1 0 0 setcmykcolor 0 0 moveto 1 0 lineto 1 1 lineto fill");
  Texture("solid", "LoutTextureSolid");
  Texture("a colour", "1 setgray");
  Texture("an unknown operator", "1 2 frob");
  Texture("a pattern", "1 1 1 0 0 0 1 [0 0 10 10] 10 10 { pop 0 0 moveto 5 0 lineto 5 5 lineto fill } LoutMakeTexture LoutSetTexture");
  Texture("a pattern in a pattern", "1 1 1 0 0 0 1 [0 0 10 10] 10 10 { pop 1 1 1 0 0 0 1 [0 0 1 1] 1 1 { pop } LoutMakeTexture LoutSetTexture 0 0 moveto 1 0 lineto 1 1 lineto fill } LoutMakeTexture LoutSetTexture")
END LoutPDFDeviceTest.
