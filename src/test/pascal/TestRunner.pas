program TestRunner;

{$mode objfpc}{$H+}

uses
  Classes, SysUtils, fpcunit, testregistry, consoletestrunner,
  { Register all test suites }
  Floria.CSS.Tokenizer.Test,
  Floria.CSS.Parser.Test,
  Floria.CSS.Values.Test,
  Floria.CSS.Properties.Test,
  Floria.CSS.Selectors.Test,
  Floria.CSS.Cascade.Test,
  Floria.XCB.Test,
  Floria.XCB.WM.Test,
  Floria.XCB.Render.Pictures.Test,
  Floria.XML.Test,
  Floria.SVG.Test,
  Floria.HTML.Test,
  Floria.Image.Test,
  Floria.Image.Blur.Test,
  Floria.Canvas.CPU.Test,
  Floria.Raster.Test,
  Floria.Canvas.Blend.Test,
  Floria.Canvas.Filter.Test,
  Floria.Geometry.Test,
  Floria.Path.Engine.Test,
  Floria.Path.Engine.Native.Test,
  Floria.Path.Engine.Boolean.Test,
  Floria.Path.Engine.Offset.Test,
  Floria.Path.Golden.Test,
  Floria.Path.Ops.Test,
  Floria.Text.Paragraph.Test,
  Floria.Text.Emoji.Test,
  Floria.DisplayList.Test,
  Floria.DisplayList.Spatial.Test,
  Floria.DisplayList.Cache.Test,
  Floria.ColorSpace.Test,
  Floria.Hash.Test,
  Floria.Compression.Test,
  Floria.Unicode.BiDi.Test,
  Floria.Text.HarfBuzz.Test,
  Floria.EGL.Test,
  Floria.GPU.Test,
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
