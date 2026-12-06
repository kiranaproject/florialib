program TestRunner;

{$mode objfpc}{$H+}

uses
  Classes, SysUtils, fpcunit, testregistry, consoletestrunner,
  Floria.Geometry.Test,
  Floria.ColorSpace.Test,
  Floria.Hash.Test,
  Floria.Compression.Test,
  Floria.Unicode.BiDi.Test;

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
