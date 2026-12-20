program TestRunner;

uses
  SysUtils, blaise.testing, blaise.testing.runner.text,
  Floria.X11.Wire.Test,
  Floria.X11.Protocols.Test,
  Floria.X11.Render.Pictures.Test,
  Floria.X11.WM.Test,
  Floria.X11.WM.Compositor.Test,
  Floria.X11.DRI3.Present.Test;

begin
  Halt(RunAll());
end.
