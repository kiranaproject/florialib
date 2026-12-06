program TestRunner;

{$mode objfpc}{$H+}

uses
  Classes, SysUtils, fpcunit, testregistry, consoletestrunner,
  florialib,
  Floria.Image.Core,
  Floria.Canvas.CPU,
  Floria.Canvas.GL,
  Floria.SVG.Rasterizer,
  Floria.Toolkit;

type
  TFloriaMetaPackageTest = class(TTestCase)
  published
    procedure TestUmbrellaLinksModules();
  end;

procedure TFloriaMetaPackageTest.TestUmbrellaLinksModules();
var
  Img: TFloriaImage;
begin
  Img := TFloriaImage.Create(16, 16);
  try
    AssertEquals(16, Img.Width);
    AssertEquals(16, Img.Height);
    AssertTrue(FtApp().GetIconSvg('folder', False) <> '');
  finally
    Img.Free();
  end;
end;

var
  Application: TTestRunner;

begin
  RegisterTest(TFloriaMetaPackageTest);
  Application := TTestRunner.Create(nil);
  try
    Application.Initialize();
    Application.Run();
  finally
    Application.Free();
  end;
end.
