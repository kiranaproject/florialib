program TestRunner;

uses
  SysUtils, blaise.testing, blaise.testing.runner.text,
  xcb.test;

begin
  Halt(RunAll());
end.
