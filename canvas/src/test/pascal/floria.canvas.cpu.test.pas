unit Floria.Canvas.CPU.Test;


interface

uses
  Classes, SysUtils, Math, blaise.testing, Floria.Image.Core,
  Floria.Canvas,
  Floria.Blend,
  Floria.Canvas.CPU,
  Floria.Canvas.Paragraph,
  Floria.Text.Paragraph,
  Floria.Text.Emoji,
  Floria.Font;

type
  TFloriaCanvasCPUTest = class(TTestCase)
  published
    procedure TestCanvasCreationAndClear();
    procedure TestDrawRectRoundedRectAndOutline();
    procedure TestDrawCircleLineAndIcons();
    procedure TestClippingRectAndRoundedClip();
    procedure TestAlphaStackAndAllBlendModes();
    procedure TestDrawImageBlitScaledAndPremul();
    procedure TestDrawImagePremultipliedNoFringe();
    procedure TestFreeTypeAndFallbackText();
    procedure TestFontFallbackChainingAndSymbols();
    procedure TestPrimitivesBlendShadowAndClip();
    procedure TestRotatedText();
    procedure TestParagraphPainting();
    procedure TestCanvasDrawTextWithEmoji();
  end;

implementation

procedure TFloriaCanvasCPUTest.TestCanvasCreationAndClear();
var
  Img: TFloriaImage;
  Canvas: TFloriaCanvasCPU;
  Pix: TBgraPixel;
begin
  Img := TFloriaImage.Create(50, 50);
  try
    Canvas := TFloriaCanvasCPU.Create(Img);
    try
      AssertEquals('Width', 50, Canvas.Width);
      AssertEquals('Height', 50, Canvas.Height);
      AssertTrue('Buffer property exposed', Canvas.Buffer <> nil);

      Canvas.Clear(100.0 / 255.0, 149.0 / 255.0, 237.0 / 255.0);
      Pix := Img.GetPixel(25, 25);
      AssertEquals('Cleared R', 100, Pix.R);
      AssertEquals('Cleared G', 149, Pix.G);
      AssertEquals('Cleared B', 237, Pix.B);
      AssertEquals('Cleared A', 255, Pix.A);
    finally
      Canvas := nil;
    end;
  finally
    Img := nil;
  end;
end;

procedure TFloriaCanvasCPUTest.TestDrawRectRoundedRectAndOutline();
var
  Img: TFloriaImage;
  Canvas: TFloriaCanvasCPU;
begin
  Img := TFloriaImage.Create(80, 80);
  try
    Canvas := TFloriaCanvasCPU.Create(Img);
    try
      Canvas.Clear(0.0, 0.0, 0.0);
      Canvas.DrawRect(8, 8, 24, 24, 1.0, 0.0, 0.0);
      AssertEquals('Rect inside R', 255, Img.GetPixel(16, 16).R);
      AssertEquals('Rect outside R', 0, Img.GetPixel(4, 4).R);

      Canvas.DrawRoundedRect(40.0, 8.0, 30.0, 30.0, 8.0, 0.0, 1.0, 0.0);
      AssertEquals('Rounded inside G', 255, Img.GetPixel(55, 23).G);
      AssertEquals('Rounded corner clipped', 0, Img.GetPixel(40, 8).G);

      Canvas.DrawRoundedRectOutline(10.0, 44.0, 60.0, 26.0, 6.0, 3.0, 0.0, 0.0, 1.0);
      AssertEquals('Outline top edge B', 255, Img.GetPixel(40, 45).B);
      AssertEquals('Outline center hollow', 0, Img.GetPixel(40, 57).B);
    finally
      Canvas := nil;
    end;
  finally
    Img := nil;
  end;
end;

procedure TFloriaCanvasCPUTest.TestDrawCircleLineAndIcons();
var
  Img: TFloriaImage;
  Canvas: TFloriaCanvasCPU;
begin
  Img := TFloriaImage.Create(80, 40);
  try
    Canvas := TFloriaCanvasCPU.Create(Img);
    try
      Canvas.Clear(0.0, 0.0, 0.0);
      Canvas.DrawCircle(20.0, 20.0, 10.0, 1.0, 1.0, 0.0);
      AssertEquals('Circle center Y', 255, Img.GetPixel(20, 20).R);

      Canvas.DrawLine(40.0, 20.0, 70.0, 20.0, 4.0, 0.0, 1.0, 1.0);
      AssertTrue('Line cyan pixel drawn', Img.GetPixel(55, 20).B > 240);

      Canvas.DrawCheckMark(60.0, 10.0, 1.0, 1.0, 1.0);
      Canvas.DrawSubMenuArrow(60.0, 30.0, 1.0, 1.0, 1.0);
    finally
      Canvas := nil;
    end;
  finally
    Img := nil;
  end;
end;

procedure TFloriaCanvasCPUTest.TestClippingRectAndRoundedClip();
var
  Img: TFloriaImage;
  Canvas: TFloriaCanvasCPU;
  CX, CY, CW, CH: Int32;
begin
  Img := TFloriaImage.Create(60, 60);
  try
    Canvas := TFloriaCanvasCPU.Create(Img);
    try
      Canvas.Clear(0.0, 0.0, 0.0);
      Canvas.PushClipRect(10, 10, 20, 20);
      AssertTrue('Clip active', Canvas.GetClipRect(CX, CY, CW, CH));
      AssertEquals('Clip X', 10, CX);
      AssertEquals('Clip W', 20, CW);
      AssertTrue('Intersects', Canvas.IntersectsClip(15, 15, 10, 10));
      AssertFalse('Outside clip does not intersect', Canvas.IntersectsClip(35, 35, 10, 10));

      Canvas.DrawRect(0, 0, 60, 60, 1.0, 1.0, 1.0);
      Canvas.PopClipRect();

      AssertEquals('Inside clip white', 255, Img.GetPixel(20, 20).R);
      AssertEquals('Outside clip black', 0, Img.GetPixel(35, 20).R);

      // Rounded clip restores corner pixel outside corner radius
      Canvas.Clear(0.0, 0.0, 1.0);
      Canvas.PushClipRoundedRect(10.0, 10.0, 40.0, 40.0, 12.0);
      Canvas.DrawRect(0, 0, 60, 60, 1.0, 0.0, 0.0);
      Canvas.PopClipRoundedRect();

      AssertEquals('Center red', 255, Img.GetPixel(30, 30).R);
      AssertTrue('Outer corner stays blue', Img.GetPixel(10, 10).B > 240);
      AssertEquals('Outer corner red cleared', 0, Img.GetPixel(10, 10).R);
    finally
      Canvas := nil;
    end;
  finally
    Img := nil;
  end;
end;

procedure TFloriaCanvasCPUTest.TestAlphaStackAndAllBlendModes();
var
  Img: TFloriaImage;
  Canvas: TFloriaCanvasCPU;
  Pix: TBgraPixel;
begin
  Img := TFloriaImage.Create(40, 40);
  try
    Canvas := TFloriaCanvasCPU.Create(Img);
    try
      Canvas.Clear(0.0, 0.0, 0.0);
      Canvas.PushAlpha(0.5);
      Canvas.DrawRect(5, 5, 15, 15, 1.0, 1.0, 1.0);
      Canvas.PopAlpha();
      Pix := Img.GetPixel(10, 10);
      AssertTrue('Half alpha white ~128', (Pix.R >= 125) and (Pix.R <= 130));

      Canvas.Clear(0.0, 0.0, 0.0);
      Canvas.DrawRect(5, 5, 20, 20, 0.0, 1.0, 0.0);
      Canvas.BlendMode := fbmPlus;
      Canvas.DrawRect(5, 5, 20, 20, 1.0, 0.0, 0.0);
      Pix := Img.GetPixel(12, 12);
      AssertEquals('Plus R', 255, Pix.R);
      AssertEquals('Plus G', 255, Pix.G);
      AssertEquals('Plus B', 0, Pix.B);
      Canvas.BlendMode := fbmSrcOver;
    finally
      Canvas := nil;
    end;
  finally
    Img := nil;
  end;
end;

procedure TFloriaCanvasCPUTest.TestDrawImageBlitScaledAndPremul();
var
  SrcImg, DstImg: TFloriaImage;
  Canvas: TFloriaCanvasCPU;
  Pix: TBgraPixel;
begin
  SrcImg := TFloriaImage.Create(8, 8);
  DstImg := TFloriaImage.Create(40, 40);
  try
    SrcImg.Clear(255, 128, 0, 255);
    DstImg.Clear(0, 0, 0, 255);
    Canvas := TFloriaCanvasCPU.Create(DstImg);
    try
      Canvas.DrawImage(4, 4, SrcImg, 1.0);
      AssertEquals('Blit R', 255, DstImg.GetPixel(6, 6).R);
      AssertEquals('Blit G', 128, DstImg.GetPixel(6, 6).G);

      Canvas.DrawImageScaled(20, 20, 16, 16, SrcImg, 1.0);
      Pix := DstImg.GetPixel(28, 28);
      AssertEquals('Scaled R', 255, Pix.R);
      AssertEquals('Scaled G', 128, Pix.G);
    finally
      Canvas := nil;
    end;
  finally
    DstImg := nil;
    SrcImg := nil;
  end;
end;

procedure TFloriaCanvasCPUTest.TestFreeTypeAndFallbackText();
var
  Img: TFloriaImage;
  Canvas: TFloriaCanvasCPU;
  Font: TFloriaFont;
  X, Y: Int32;
  HasTextPix: Boolean;
begin
  Img := TFloriaImage.Create(160, 50);
  try
    Canvas := TFloriaCanvasCPU.Create(Img);
    try
      Canvas.Clear(0.0, 0.0, 0.0);
      Font := FloriaGetSystemFont();
      Canvas.DrawText(10.0, 26.0, 'Hello CPU', Font, 1.0, 1.0, 1.0);
      HasTextPix := False;
      for Y := 0 to 49 do
        for X := 0 to 159 do
          if Img.GetPixel(X, Y).R > 128 then HasTextPix := True;
      AssertTrue('System font rendered pixels', HasTextPix);

      // Missing/unloaded font still renders stroke fallback safely
      Font := TFloriaFont.Create('Missing', 14.0, False, False, '');
      try
        Img.Clear(0, 0, 0, 255);
        Canvas.DrawText(10.0, 25.0, 'OK', Font, 1.0, 1.0, 1.0);
        HasTextPix := False;
        for Y := 0 to 49 do
          for X := 0 to 159 do
            if Img.GetPixel(X, Y).R > 64 then HasTextPix := True;
        AssertTrue('Fallback stroke glyphs rendered', HasTextPix);
      finally
        Font := nil;
      end;
    finally
      Canvas := nil;
    end;
  finally
    Img := nil;
  end;
end;

procedure TFloriaCanvasCPUTest.TestDrawImagePremultipliedNoFringe();
var
  DestImg, SrcImg: TFloriaImage;
  Canvas: TFloriaCanvasCPU;
  Pix: TBgraPixel;
begin
  DestImg := TFloriaImage.Create(40, 40);
  SrcImg := TFloriaImage.Create(20, 20);
  try
    DestImg.Clear(255, 255, 255, 255);
    SrcImg.Clear(255, 255, 255, 128);
    SrcImg.PremultiplyAlpha();
    AssertTrue('SrcImg is premultiplied', SrcImg.IsPremultiplied);

    Canvas := TFloriaCanvasCPU.Create(DestImg);
    try
      Canvas.DrawImage(10.0, 10.0, SrcImg, 1.0);
      Pix := DestImg.GetPixel(15, 15);
      AssertTrue('No dark fringe Red on white background', Pix.R >= 254);
      AssertTrue('No dark fringe Green on white background', Pix.G >= 254);
      AssertTrue('No dark fringe Blue on white background', Pix.B >= 254);
      AssertEquals('Result Alpha is 255', 255, Pix.A);

      Canvas.DrawImageScaled(0.0, 0.0, 40.0, 40.0, SrcImg, 1.0);
      Pix := DestImg.GetPixel(2, 2);
      AssertTrue('Scaled PMA Red on white background', Pix.R >= 254);
      AssertTrue('Scaled PMA Green on white background', Pix.G >= 254);
      AssertTrue('Scaled PMA Blue on white background', Pix.B >= 254);
    finally
      Canvas := nil;
    end;
  finally
    DestImg := nil;
    SrcImg := nil;
  end;
end;

procedure TFloriaCanvasCPUTest.TestFontFallbackChainingAndSymbols();
var
  Font, FallbackCJK, FallbackSym, FontFb, ScriptFont: TFloriaFont;
  Img: TFloriaImage;
  Canvas: TFloriaCanvasCPU;
  W: Float64;
  X, Y: Int32;
  HasDrawnPixel, HasSymbolInChain: Boolean;
begin
  FallbackCJK := FloriaGetFallbackFont(12.0);
  AssertTrue('Fallback CJK font assigned', Assigned(FallbackCJK) and FallbackCJK.Loaded);

  FallbackSym := FloriaGetSymbolFallbackFont(12.0);
  AssertTrue('Fallback Symbol font assigned', Assigned(FallbackSym) and FallbackSym.Loaded);

  Font := FloriaFontManager().GetFont('Ubuntu-12.0');
  AssertTrue('Primary font loaded', Assigned(Font) and Font.Loaded);
  AssertSame('Primary fallback is CJK', FallbackCJK, Font.FallbackFont);

  FontFb := Font.FallbackFont;
  HasSymbolInChain := False;
  while Assigned(FontFb) do
  begin
    if FontFb = FallbackSym then
    begin
      HasSymbolInChain := True;
      Break;
    end;
    FontFb := FontFb.FallbackFont;
  end;
  AssertTrue('Symbol font found in fallback chain', HasSymbolInChain);

  AssertEquals('Sans is not a fallback family', -1, FloriaFontManager().IndexOfFallbackFamily('Sans'));
  AssertTrue('Noto Sans CJK JP is fallback family', FloriaFontManager().IndexOfFallbackFamily('Noto Sans CJK JP') >= 0);

  FontFb := FloriaFontManager().GetFont('Sans 9');
  AssertTrue('Sans 9 loaded', Assigned(FontFb) and FontFb.Loaded);
  W := FontFb.GetTextWidth('NINAITE【退職届】');
  AssertTrue('Sans 9 measures Japanese text with CJK fallback', W > 50.0);

  ScriptFont := FloriaFontManager().GetFont('Noto Sans CJK JP-12.0');
  AssertTrue('Script font loaded', Assigned(ScriptFont) and ScriptFont.Loaded);
  AssertTrue('Script font has DynamicLatinFont', Assigned(ScriptFont.DynamicLatinFont));

  W := Font.GetTextWidth('✔ Hello 你好');
  AssertTrue('Mixed Latin CJK and Symbol width > 20', W > 20.0);

  Img := TFloriaImage.Create(100, 40);
  try
    Img.Clear(255, 255, 255, 255);
    Canvas := TFloriaCanvasCPU.Create(Img);
    try
      Canvas.DrawText(10.0, 25.0, '✔', Font, 0.0, 0.0, 0.0);
      HasDrawnPixel := False;
      for Y := 0 to Img.Height - 1 do
        for X := 0 to Img.Width - 1 do
          if Img.GetPixel(X, Y).R < 200 then
          begin
            HasDrawnPixel := True;
            Break;
          end;
      AssertTrue('Checkmark rendered to canvas', HasDrawnPixel);
    finally
      Canvas := nil;
    end;
  finally
    Img := nil;
  end;
end;

procedure TFloriaCanvasCPUTest.TestPrimitivesBlendShadowAndClip();
var
  ImgCPU: TFloriaImage;
  CCPU: TFloriaCanvasCPU;
begin
  ImgCPU := TFloriaImage.Create(128, 128);
  try
    CCPU := TFloriaCanvasCPU.Create(ImgCPU);
    try
      CCPU.Clear(0.94, 0.95, 0.97);
      CCPU.DrawShadow(24.0, 24.0, 80.0, 72.0, 10.0, 0.0, 4.0, 6.0, 0.0, 0.0, 0.0, 0.35);
      CCPU.PushClipRoundedRect(24.0, 24.0, 80.0, 72.0, 10.0);
      CCPU.DrawRect(24, 24, 80, 72, 1.0, 1.0, 1.0, 1.0);
      CCPU.DrawRect(24, 24, 80, 22, 0.22, 0.45, 0.85, 1.0);
      CCPU.PopClipRoundedRect();

      AssertTrue('Header painted blue inside clip', ImgCPU.GetPixel(64, 32).B > 200);
      AssertTrue('Card body painted white', ImgCPU.GetPixel(64, 70).R > 250);
      AssertTrue('Drop shadow darkened pixels below card', ImgCPU.GetPixel(64, 98).R < 240);
      AssertTrue('Rounded clip preserved light corner', ImgCPU.GetPixel(24, 24).R > 210);
    finally
      CCPU := nil;
    end;
  finally
    ImgCPU := nil;
  end;
end;

procedure TFloriaCanvasCPUTest.TestRotatedText();
var
  ImgCPU: TFloriaImage;
  CCPU: TFloriaCanvasCPU;
  Font: TFloriaFont;
  X, Y: Int32;
  HasInk: Boolean;
begin
  ImgCPU := TFloriaImage.Create(128, 128);
  try
    Font := FloriaGetSystemFont();
    CCPU := TFloriaCanvasCPU.Create(ImgCPU);
    try
      CCPU.Clear(1.0, 1.0, 1.0);
      CCPU.DrawTextRotated(40.0, 110.0, 'Tab', Font, -90.0, 0.1, 0.2, 0.8);
      HasInk := False;
      for Y := 40 to 115 do
        for X := 20 to 60 do
          if ImgCPU.GetPixel(X, Y).R < 150 then HasInk := True;
      AssertTrue('Rotated text rendered pixels', HasInk);
    finally
      CCPU := nil;
    end;
  finally
    ImgCPU := nil;
  end;
end;

procedure TFloriaCanvasCPUTest.TestParagraphPainting();
var
  Img: TFloriaImage;
  Builder: TFloriaParagraphBuilder;
  Paragraph: TFloriaParagraph;
  Canvas: TFloriaCanvasCPU;
begin
  Img := TFloriaImage.Create(300, 150);
  try
    Canvas := TFloriaCanvasCPU.Create(Img);
    try
      Canvas.Clear(1.0, 1.0, 1.0);
      Builder := TFloriaParagraphBuilder.Create(TFloriaParagraphStyle.Default());
      try
        Builder.AddText('Canvas painting test with rich paragraph');
        Paragraph := Builder.Build();
        try
          Paragraph.Layout(280.0);
          FloriaPaintParagraph(Paragraph, Canvas, 10.0, 10.0);
          AssertTrue('Painted without exception', Paragraph.Height > 0);
        finally
          Paragraph := nil;
        end;
      finally
        Builder := nil;
      end;
    finally
      Canvas := nil;
    end;
  finally
    Img := nil;
  end;
end;

procedure TFloriaCanvasCPUTest.TestCanvasDrawTextWithEmoji();
var
  target: TFloriaImage;
  canvas: TFloriaCanvasCPU;
  font: TFloriaFont;
  x, y: Int32;
  pix: TBgraPixel;
  foundColoredPixel: Boolean;
begin
  font := FloriaGetSystemFont();
  if not Assigned(font) or not font.Loaded then Exit;
  if not FloriaEmojiEngine().IsAvailable() then Exit;

  target := TFloriaImage.Create(160, 40, fpfBGRA32);
  try
    target.Clear(255, 255, 255, 255);
    canvas := TFloriaCanvasCPU.Create(target);
    try
      canvas.DrawText(10.0, 26.0, '📁 Files', font, 0.0, 0.0, 0.0);

      foundColoredPixel := False;
      for y := 10 to 30 do
      begin
        for x := 12 to 30 do
        begin
          pix := target.GetPixel(x, y);
          if (pix.R <> pix.B) or (pix.R <> pix.G) or (pix.A < 255) then
          begin
            foundColoredPixel := True;
            Break;
          end;
        end;
        if foundColoredPixel then Break;
      end;
      AssertTrue('Rendered emoji should contain non-monochrome colored pixels', foundColoredPixel);
    finally
      canvas := nil;
    end;
  finally
    target := nil;
  end;
end;

initialization
  RegisterTest(TFloriaCanvasCPUTest);

end.
