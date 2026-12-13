program TestRunner;

uses
  SysUtils, blaise.testing, blaise.testing.runner.text,
  Floria.EGL.Test,
  Floria.GPU.Test;

begin
  Halt(RunAll());
end.
