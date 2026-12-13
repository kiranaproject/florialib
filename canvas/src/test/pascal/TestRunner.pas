program TestRunner;

uses
  SysUtils, blaise.testing, blaise.testing.runner.text,
  Floria.Raster.Blend.Test,
  Floria.Raster.Filter.Test,
  Floria.Raster.Test,
  Floria.Canvas.CPU.Test,
  Floria.DisplayList.Test,
  Floria.DisplayList.Spatial.Test,
  Floria.DisplayList.Cache.Test;

begin
  Halt(RunAll());
end.
