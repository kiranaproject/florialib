program TestRunner;


uses
  Classes, SysUtils, blaise.testing, blaise.testing.runner.text,
  Floria.Image.Test,
  Floria.Image.Blur.Test;

var
  Code: Int32;

begin
  Code := RunAll();
  Halt(Code);
end.
