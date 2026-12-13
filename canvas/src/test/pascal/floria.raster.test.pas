unit Floria.Raster.Test;


interface

uses
  Classes, SysUtils, Math, blaise.testing, Floria.Geometry,
  Floria.Path.Ops,
  Floria.Image.Core,
  Floria.Blend,
  Floria.Raster.Blend,
  Floria.Raster.Types,
  Floria.Raster.Cells,
  Floria.Raster.Scanline,
  Floria.Raster.Path,
  Floria.Raster.Stroke,
  Floria.Raster.Gradient,
  Floria.Raster.Span;

type
  TFloriaRasterTest = class(TTestCase)
  published
    procedure TestSubpixelRectAndHalfEdgeCoverage();
    procedure TestWindingRulesNonZeroVsEvenOdd();
    procedure TestCurvedPathAndEllipseRasterization();
    procedure TestDirectStrokeOpenCapsAndClosedRing();
    procedure TestLinearGradientStopsAndSpreadModes();
    procedure TestBilinearImageBlit();
    procedure TestRasterPathInterop();
  end;

implementation

procedure TFloriaRasterTest.TestSubpixelRectAndHalfEdgeCoverage();
var
  Img: TFloriaImage;
  Buf: TFloriaRasterBuffer;
  Rast: TFloriaScanlineRasterizer;
  Pix: TBgraPixel;
begin
  Img := TFloriaImage.Create(32, 32, fpfBGRA32);
  Rast := TFloriaScanlineRasterizer.Create();
  try
    Img.Clear(0, 0, 0, 0);
    Buf.AttachImage(Img);
    Rast.SetClipBox(0, 0, 32, 32);

    // Rect from x=4.0 to x=12.5, y=4.0 to y=12.0 -> column x=12 has 50% horizontal coverage
    Rast.MoveToD(4.0, 4.0);
    Rast.LineToD(12.5, 4.0);
    Rast.LineToD(12.5, 12.0);
    Rast.LineToD(4.0, 12.0);
    Rast.ClosePolygon();
    Rast.RenderSolid(Buf, TBgraPixel.Create(255, 0, 0, 255), fbmSrcOver);

    Pix := Img.GetPixel(8, 8);
    AssertEquals('Interior Red', 255, Pix.R);
    AssertEquals('Interior Alpha', 255, Pix.A);

    Pix := Img.GetPixel(3, 8);
    AssertEquals('Outside left Alpha', 0, Pix.A);

    Pix := Img.GetPixel(13, 8);
    AssertEquals('Outside right Alpha', 0, Pix.A);

    Pix := Img.GetPixel(12, 8);
    AssertTrue('Half-covered edge alpha ~128 (got ' + IntToStr(Pix.A) + ')',
      (Pix.A >= 120) and (Pix.A <= 136));
    AssertTrue('Half-covered premul Red ~128', (Pix.R >= 120) and (Pix.R <= 136));
  finally
    Rast := nil;
    Img := nil;
  end;
end;

procedure TFloriaRasterTest.TestWindingRulesNonZeroVsEvenOdd();
var
  Img: TFloriaImage;
  Buf: TFloriaRasterBuffer;
  Rast: TFloriaScanlineRasterizer;

  procedure AddNestedCW(R: TFloriaScanlineRasterizer);
  begin
    R.Reset();
    R.MoveToD(2, 2); R.LineToD(22, 2); R.LineToD(22, 22); R.LineToD(2, 22); R.ClosePolygon();
    R.MoveToD(8, 8); R.LineToD(16, 8); R.LineToD(16, 16); R.LineToD(8, 16); R.ClosePolygon();
  end;

begin
  Img := TFloriaImage.Create(24, 24, fpfBGRA32);
  Rast := TFloriaScanlineRasterizer.Create();
  try
    Buf.AttachImage(Img);
    Rast.SetClipBox(0, 0, 24, 24);

    // Same clockwise winding inner square -> NonZero fills center
    Img.Clear(0, 0, 0, 0);
    Rast.FillRule := frNonZero;
    AddNestedCW(Rast);
    Rast.RenderSolid(Buf, TBgraPixel.Create(0, 255, 0, 255));
    AssertEquals('NonZero center filled', 255, Img.GetPixel(12, 12).A);

    // EvenOdd leaves nested CW hole unfilled
    Img.Clear(0, 0, 0, 0);
    Rast.FillRule := frEvenOdd;
    AddNestedCW(Rast);
    Rast.RenderSolid(Buf, TBgraPixel.Create(0, 255, 0, 255));
    AssertEquals('EvenOdd outer border filled', 255, Img.GetPixel(4, 12).A);
    AssertEquals('EvenOdd center hole empty', 0, Img.GetPixel(12, 12).A);
  finally
    Rast := nil;
    Img := nil;
  end;
end;

procedure TFloriaRasterTest.TestCurvedPathAndEllipseRasterization();
var
  Img: TFloriaImage;
  Buf: TFloriaRasterBuffer;
  Path: TFloriaRasterPath;
  Rast: TFloriaScanlineRasterizer;
  AAEdges: Int32;
  X, Y: Int32;
  Pix: TBgraPixel;
begin
  Img := TFloriaImage.Create(40, 40, fpfBGRA32);
  Path := TFloriaRasterPath.Create();
  Rast := TFloriaScanlineRasterizer.Create();
  try
    Img.Clear(0, 0, 0, 0);
    Buf.AttachImage(Img);
    Rast.SetClipBox(0, 0, 40, 40);

    Path.AddEllipse(20.0, 20.0, 14.0, 14.0);
    Path.FeedToRasterizer(Rast);
    Rast.RenderSolid(Buf, TBgraPixel.Create(64, 128, 255, 255));

    AssertEquals('Circle center full alpha', 255, Img.GetPixel(20, 20).A);
    AssertEquals('Circle corner empty', 0, Img.GetPixel(1, 1).A);

    AAEdges := 0;
    for Y := 0 to 39 do
      for X := 0 to 39 do
      begin
        Pix := Img.GetPixel(X, Y);
        if (Pix.A > 0) and (Pix.A < 255) then
          Inc(AAEdges);
      end;
    AssertTrue('Circle has anti-aliased perimeter pixels', AAEdges >= 24);
  finally
    Rast := nil;
    Path := nil;
    Img := nil;
  end;
end;

procedure TFloriaRasterTest.TestDirectStrokeOpenCapsAndClosedRing();
var
  Img: TFloriaImage;
  Buf: TFloriaRasterBuffer;
  Src, Stroked: TFloriaRasterPath;
  Rast: TFloriaScanlineRasterizer;
begin
  Img := TFloriaImage.Create(40, 40, fpfBGRA32);
  Src := TFloriaRasterPath.Create();
  Stroked := TFloriaRasterPath.Create();
  Rast := TFloriaScanlineRasterizer.Create();
  try
    Buf.AttachImage(Img);
    Rast.SetClipBox(0, 0, 40, 40);

    // 1. Open line with square cap extends halfWidth past endpoints
    Img.Clear(0, 0, 0, 0);
    Src.MoveTo(10, 20);
    Src.LineTo(30, 20);
    FloriaBuildStrokePath(Src, Stroked, 4.0, fscSquare, fsjMiter, 4.0);
    Stroked.FeedToRasterizer(Rast);
    Rast.RenderSolid(Buf, TBgraPixel.Create(255, 255, 255, 255));

    AssertEquals('Stroke body covered', 255, Img.GetPixel(20, 20).A);
    AssertEquals('Square cap extended before start', 255, Img.GetPixel(9, 20).A);
    AssertEquals('Beyond square cap empty', 0, Img.GetPixel(6, 20).A);

    // 2. Closed square ring leaves interior hollow under NonZero
    Img.Clear(0, 0, 0, 0);
    Src.Clear();
    Src.AddRect(6, 6, 28, 28);
    FloriaBuildStrokePath(Src, Stroked, 4.0, fscButt, fsjMiter, 4.0);
    Rast.Reset();
    Rast.FillRule := frNonZero;
    Stroked.FeedToRasterizer(Rast);
    Rast.RenderSolid(Buf, TBgraPixel.Create(255, 200, 0, 255));

    AssertEquals('Closed ring edge covered', 255, Img.GetPixel(6, 20).A);
    AssertEquals('Closed ring interior hollow', 0, Img.GetPixel(20, 20).A);
  finally
    Rast := nil;
    Stroked := nil;
    Src := nil;
    Img := nil;
  end;
end;

procedure TFloriaRasterTest.TestLinearGradientStopsAndSpreadModes();
var
  Img: TFloriaImage;
  Buf: TFloriaRasterBuffer;
  LUT: TFloriaGradientLUT;
  Rast: TFloriaScanlineRasterizer;
  Ctx: TFloriaGradientSpanContext;
  Stops: array[0..1] of TFloriaGradientStop;
  PixL, PixM, PixR: TBgraPixel;
begin
  Img := TFloriaImage.Create(64, 16, fpfBGRA32);
  LUT := TFloriaGradientLUT.Create();
  Rast := TFloriaScanlineRasterizer.Create();
  try
    Img.Clear(0, 0, 0, 0);
    Buf.AttachImage(Img);
    Rast.SetClipBox(0, 0, 64, 16);

    Stops[0].Offset := 0.0; Stops[0].R := 1.0; Stops[0].G := 0.0; Stops[0].B := 0.0; Stops[0].A := 1.0;
    Stops[1].Offset := 1.0; Stops[1].R := 0.0; Stops[1].G := 0.0; Stops[1].B := 1.0; Stops[1].A := 1.0;
    LUT.BuildFromStops(Stops, 1.0);

    FloriaInitGradientSpanContext(Ctx);
    Ctx.Kind := fgkLinear;
    Ctx.LUT := LUT;
    Ctx.Spread := fsmPad;
    Ctx.BlendMode := fbmSrcOver;
    Ctx.InvMatrix := TFloriaRasterMatrix.Identity();
    Ctx.LengthInv := 1.0 / 64.0;

    Rast.MoveToD(0, 0); Rast.LineToD(64, 0); Rast.LineToD(64, 16); Rast.LineToD(0, 16);
    Rast.ClosePolygon();
    Rast.RenderSpanCallback(Buf, @FloriaRenderGradientSpan, @Ctx);

    PixL := Img.GetPixel(0, 8);
    PixM := Img.GetPixel(32, 8);
    PixR := Img.GetPixel(63, 8);

    AssertTrue('Gradient left red dominant', PixL.R > 240);
    AssertTrue('Gradient left blue low', PixL.B < 15);
    AssertTrue('Gradient middle balanced', Abs(PixM.R - PixM.B) <= 10);
    AssertTrue('Gradient right blue dominant', PixR.B > 240);
    AssertTrue('Gradient right red low', PixR.R < 15);
  finally
    Rast := nil;
    LUT := nil;
    Img := nil;
  end;
end;

procedure TFloriaRasterTest.TestBilinearImageBlit();
var
  SrcImg, DstImg: TFloriaImage;
  Buf: TFloriaRasterBuffer;
begin
  SrcImg := TFloriaImage.Create(4, 4, fpfBGRA32);
  DstImg := TFloriaImage.Create(16, 16, fpfBGRA32);
  try
    SrcImg.Clear(20, 140, 220, 255);
    DstImg.Clear(0, 0, 0, 255);
    Buf.AttachImage(DstImg);

    FloriaBlitImageBilinear(Buf, SrcImg, 2.0, 2.0, 12.0, 12.0, 0, 0, 4, 4,
      0, 0, 16, 16, 1.0, fbmSrcOver);

    AssertEquals('Scaled interior R', 20, DstImg.GetPixel(8, 8).R);
    AssertEquals('Scaled interior G', 140, DstImg.GetPixel(8, 8).G);
    AssertEquals('Scaled interior B', 220, DstImg.GetPixel(8, 8).B);
    AssertEquals('Outside blit untouched', 0, DstImg.GetPixel(0, 0).G);
  finally
    DstImg := nil;
    SrcImg := nil;
  end;
end;

procedure TFloriaRasterTest.TestRasterPathInterop();
var
  PathA, PathB: TFloriaPath;
  RPath, FlatPath: TFloriaRasterPath;
  B_Orig, B_Imported: TRectD;
  Pts: TPathD;
  Paths: TPathsD;
  I: Int32;
  V: TFloriaRasterVertex;
begin
  PathA := TFloriaPath.Create();
  RPath := TFloriaRasterPath.Create();
  FlatPath := TFloriaRasterPath.Create();
  try
    PathA.AddRoundedRect(10, 10, 80, 60, 10, 10, 8);
    B_Orig := PathA.GetBounds();

    RPath.ImportFloriaPath(PathA);
    RPath.FlattenInto(FlatPath);

    SetLength(Pts, 0);
    for I := 0 to FlatPath.Count - 1 do
    begin
      V := FlatPath.VertexAt(I);
      if (V.Cmd = frcMoveTo) or (V.Cmd = frcLineTo) then
      begin
        SetLength(Pts, Length(Pts) + 1);
        Pts[High(Pts)] := PointD(V.X, V.Y);
      end;
    end;
    SetLength(Paths, 1);
    Paths[0] := Pts;

    PathB := TFloriaPath.Create();
    try
      PathB.FromPathsD(Paths);
      B_Imported := PathB.GetBounds();
      AssertTrue('Bounds Left match', Abs(B_Orig.Left - B_Imported.Left) < 0.1);
      AssertTrue('Bounds Right match', Abs(B_Orig.Right - B_Imported.Right) < 0.1);
      AssertTrue('Bounds Top match', Abs(B_Orig.Top - B_Imported.Top) < 0.1);
      AssertTrue('Bounds Bottom match', Abs(B_Orig.Bottom - B_Imported.Bottom) < 0.1);
      AssertTrue('Area match', Abs(PathA.GetArea() - PathB.GetArea()) < 5.0);
    finally
      PathB := nil;
    end;
  finally
    FlatPath := nil;
    RPath := nil;
    PathA := nil;
  end;
end;

initialization
  RegisterTest(TFloriaRasterTest);

end.
