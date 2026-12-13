program TestRunner;

uses
  SysUtils, blaise.testing, blaise.testing.runner.text,
  Floria.XCB.Render.Pictures.Test,
  Floria.XCB.WM.Test,
  Floria.XCB.WM.Compositor.Test;

begin
  Halt(RunAll());
end.
