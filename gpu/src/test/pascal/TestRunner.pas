program TestRunner;

uses
  SysUtils, blaise.testing, blaise.testing.runner.text,
  {$IFNDEF WINDOWS}
  Floria.EGL.Test,
  {$ENDIF}
  Floria.GPU.Test;

begin
  Halt(RunAll());
end.
