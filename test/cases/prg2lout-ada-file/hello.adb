with Ada.Text_IO; use Ada.Text_IO;
procedure Hello is
   Count : Natural := 0;
begin
   Put_Line ("Hello, ""world""");  -- greet
   Count := Count'Succ (Count);
end Hello;
