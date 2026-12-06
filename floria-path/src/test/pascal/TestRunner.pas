program TestRunner;

{$mode objfpc}{$H+}

uses
  Classes, SysUtils, fpcunit, testregistry, consoletestrunner,
  Floria.Path.Engine.Test,
  Floria.Path.Engine.Boolean.Test,
  Floria.Path.Engine.Offset.Test,
  Floria.Path.Engine.Native.Test,
  Floria.Path.Golden.Test,
  Floria.Path.Ops.Test;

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
