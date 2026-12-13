program TestRunner;

uses
  SysUtils, blaise.testing, blaise.testing.runner.text,
  Floria.SVG.Test;

begin
  Halt(RunAll());
end.
