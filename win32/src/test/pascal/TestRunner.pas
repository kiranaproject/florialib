program TestRunner;

uses
  SysUtils, blaise.testing, blaise.testing.runner.text,
  Floria.Win32.KeyMap.Test;

begin
  RegisterTest(TFloriaWin32Test);
  Halt(RunAll());
end.
