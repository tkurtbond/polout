--  keywords in any case; a tick after a name is an attribute's
WITH Ada.Text_IO; Use Ada.Text_IO;
procedure Demo is
   type Index is range 1 .. 10;
   type Vec is array (Index range <>) of Float;
   C : Character := ''';
   D : constant Character := Character'Val (16#41#);
   E : Character := Character'('x');
   S : String := "say ""hi"" and ""bye""";
   N : Integer := 2#1010_1010# + 8#777# + 1_000;
   R : Float := 3.141_59 * 1.0E3 ** 2;
   V : Vec := [1 .. 3 => 0.0];
   P : access Integer := new Integer'(5);
begin
   for I in V'Range loop
      V (I) := @ + 1.0;   -- target name
   end loop;
   if N /= 0 and then P.all'Size >= 8 then
      Put_Line (S (1 .. 3) & Index'Image (V'Last)'Image);
   end if;
   --@ @B { a Lout escape }
END Demo;
