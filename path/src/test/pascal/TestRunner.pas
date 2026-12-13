program TestRunner;


uses
  Classes, SysUtils, blaise.testing, blaise.testing.runner.text,
  Floria.Path.Engine.Test,
  Floria.Path.Engine.Boolean.Test,
  Floria.Path.Engine.Offset.Test,
  Floria.Path.Engine.Native.Test,
  Floria.Path.Golden.Test,
  Floria.Path.Ops.Test;

var
  Code: Int32;

begin
  Code := RunAll();
  Halt(Code);
end.
