program TestRunner;

{$mode objfpc}{$H+}

uses
  Classes, SysUtils, fpcunit, testregistry, consoletestrunner,
  Floria.Raster.Blend.Test,
  Floria.Raster.Filter.Test,
  Floria.Raster.Test,
  Floria.Canvas.CPU.Test,
  Floria.DisplayList.Test,
  Floria.DisplayList.Spatial.Test,
  Floria.DisplayList.Cache.Test;

var
  Application: TTestRunner;

begin
  Application := TTestRunner.Create(nil);
  try
    Application.Initialize();
    Application.Run();
  finally
    Application.Free();
  end;
end.
