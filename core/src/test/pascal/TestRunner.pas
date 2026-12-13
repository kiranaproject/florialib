program TestRunner;


uses
  Classes, SysUtils, blaise.testing, blaise.testing.runner.text,
  Floria.Geometry.Test,
  Floria.ColorSpace.Test,
  Floria.Hash.Test,
  Floria.Compression.Test,
  Floria.Unicode.BiDi.Test;

var
  Code: Int32;

begin
  Code := RunAll();
  Halt(Code);
end.
