program TestRunner;

{$mode objfpc}{$H+}

uses
  Classes, SysUtils, fpcunit, testregistry, consoletestrunner,
  Floria.XCB.Test,
  Floria.XCB.Render.Pictures.Test,
  Floria.XCB.WM.Test,
  Floria.XCB.WM.Compositor.Test;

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
