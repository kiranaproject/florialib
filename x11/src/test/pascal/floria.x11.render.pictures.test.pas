unit Floria.X11.Render.Pictures.Test;

// Tests for Floria.X11.Render.Pictures plus Phase 4 Composite, Damage, and RandR queries.

interface

uses
  Classes, SysUtils, blaise.testing,
  Floria.Blend,
  Floria.Image.Core,
  Floria.X11.Wire,
  Floria.X11.Core,
  Floria.X11.Render,
  Floria.X11.Render.Pictures,
  Floria.X11.Composite,
  Floria.X11.Damage,
  Floria.X11.RandR;

type
  TX11RenderPicturesTest = class(TTestCase)
  private
    FConn: TX11Connection;
    FRender: TX11RenderInfo;
    FRoot: UInt32;
    FVisual: UInt32;
    FDepth: Byte;
    function Connect(): Boolean;
    procedure Disconnect();
    function NewPixmap(AWidth, AHeight: Int32): UInt32;
    function PictureFor(APixmap: UInt32; ADepth: Byte): UInt32;
  published
    procedure TestCompositeDamageRandRQueries();
    procedure TestPictFormatForDepth();
    procedure TestPictFormatForVisual();
    procedure TestUnknownDepthHasNoFormat();
    procedure TestScaleHalvesAQuadrantPattern();
    procedure TestOverKeepsTheDestinationUnderTransparentSource();
    procedure TestUnscaledCompositeIsTheIdentity();
    procedure TestDemultiply();
    procedure TestReadPixmapReturnsRawBgra();
  end;

implementation

function TX11RenderPicturesTest.Connect(): Boolean;
var
  Scr: TX11ScreenInfo;
  Conn: TX11Connection;
begin
  Result := False;
  X11RenderInvalidateCache();
  Conn := TX11Connection.Create();
  if not Conn.Connect() then
  begin
    FConn := nil;
    Exit;
  end;
  FConn := Conn;
  Scr := Conn.DefaultScreen;
  if Scr.Root = 0 then
  begin
    Disconnect();
    Exit;
  end;
  FRoot := Scr.Root;
  FDepth := Scr.RootDepth;
  FVisual := Scr.RootVisual;
  FRender := X11RenderGetCachedInfo(FConn);
  Result := FRender.Available;
  if not Result then
    Disconnect();
end;

procedure TX11RenderPicturesTest.Disconnect();
begin
  X11RenderInvalidateCache();
  if FConn <> nil then
  begin
    FConn.Disconnect();
    FConn := nil;
  end;
end;

function TX11RenderPicturesTest.NewPixmap(AWidth, AHeight: Int32): UInt32;
begin
  Result := X11CreatePixmap(FConn, FRoot, FDepth, UInt16(AWidth), UInt16(AHeight));
end;

function TX11RenderPicturesTest.PictureFor(APixmap: UInt32; ADepth: Byte): UInt32;
var
  Fmt: UInt32;
  EmptyVals: array of UInt32;
begin
  Result := 0;
  Fmt := X11RenderPictFormatForDepth(FConn, ADepth);
  if Fmt = 0 then Exit;
  SetLength(EmptyVals, 0);
  Result := X11RenderCreatePicture(FConn, FRender, APixmap, Fmt, 0, EmptyVals);
end;

procedure TX11RenderPicturesTest.TestCompositeDamageRandRQueries();
var
  Comp: TX11CompositeInfo;
  Dmg: TX11DamageInfo;
  RandR: TX11RandRInfo;
  Mons: TX11MonitorGeometryArray;
  EmptyVals: array of UInt32;
  Win, Pix, DmgId: UInt32;
begin
  if not Connect() then Exit;
  try
    Comp := X11QueryCompositeExtension(FConn, 0, 4);
    AssertTrue('Composite extension available on display', Comp.Available);

    Dmg := X11QueryDamageExtension(FConn, 1, 1);
    AssertTrue('Damage extension available on display', Dmg.Available);
    AssertTrue('Damage FirstEvent resolved', Dmg.FirstEvent <> 0);

    SetLength(EmptyVals, 0);
    Win := X11CreateWindowFull(FConn, 0, FRoot, -200, -200, 32, 32, 0,
                               X11_WINDOW_CLASS_INPUT_OUTPUT, 0, 0, EmptyVals);
    AssertTrue('Window created', Win <> 0);
    try
      X11CompositeRedirectWindow(FConn, Comp, Win, X11_COMPOSITE_REDIRECT_MANUAL);
      X11MapWindow(FConn, Win);
      Pix := X11CompositeNameWindowPixmap(FConn, Comp, Win);
      AssertTrue('Named window pixmap id allocated', Pix <> 0);
      DmgId := X11DamageCreate(FConn, Dmg, Win, X11_DAMAGE_REPORT_NON_EMPTY);
      AssertTrue('Damage created', DmgId <> 0);
      X11DamageSubtract(FConn, Dmg, DmgId, 0, 0);
      X11DamageDestroy(FConn, Dmg, DmgId);
      X11FreePixmap(FConn, Pix);
      X11CompositeUnredirectWindow(FConn, Comp, Win, X11_COMPOSITE_REDIRECT_MANUAL);
    finally
      X11DestroyWindow(FConn, Win);
    end;

    RandR := X11QueryRandRExtension(FConn, 1, 5);
    if RandR.Available then
    begin
      Mons := X11RandRGetMonitorsSync(FConn, RandR, FRoot, True, True);
      AssertTrue('RandR GetMonitors returns at least 1 monitor when available', Length(Mons) >= 1);
      AssertTrue('First monitor has non-zero dimensions', (Mons[0].Width > 0) and (Mons[0].Height > 0));
    end;
  finally
    Disconnect();
  end;
end;

procedure TX11RenderPicturesTest.TestPictFormatForDepth();
var
  format24, format32: UInt32;
begin
  if not Connect() then Exit;
  try
    format24 := X11RenderPictFormatForDepth(FConn, 24);
    AssertTrue('depth 24 has a picture format', format24 <> 0);

    format32 := X11RenderPictFormatForDepth(FConn, 32);
    AssertTrue('depth 32 has a picture format', format32 <> 0);

    AssertTrue('the two depths do not share a format', format24 <> format32);
    AssertEquals('the cache is stable', format24, X11RenderPictFormatForDepth(FConn, 24));
  finally
    Disconnect();
  end;
end;

procedure TX11RenderPicturesTest.TestPictFormatForVisual();
var
  byVisual, byDepth: UInt32;
begin
  if not Connect() then Exit;
  try
    byVisual := X11RenderPictFormatForVisual(FConn, FVisual);
    AssertTrue('the root visual has a format', byVisual <> 0);

    byDepth := X11RenderPictFormatForDepth(FConn, FDepth);
    AssertEquals('the visual and depth lookups agree for the root visual', byDepth, byVisual);

    AssertEquals('the cache is stable', byVisual, X11RenderPictFormatForVisual(FConn, FVisual));
    AssertEquals('an unknown visual resolves to nothing', 0, X11RenderPictFormatForVisual(FConn, $7FFFFFF0));
  finally
    Disconnect();
  end;
end;

procedure TX11RenderPicturesTest.TestUnknownDepthHasNoFormat();
begin
  if not Connect() then Exit;
  try
    AssertEquals('an unused depth resolves to nothing', 0, X11RenderPictFormatForDepth(FConn, 7));
  finally
    Disconnect();
  end;
end;

procedure TX11RenderPicturesTest.TestScaleHalvesAQuadrantPattern();
const
  RED: TBgraPixel   = (B: 0; G: 0; R: 255; A: 255);
  GREEN: TBgraPixel = (B: 0; G: 255; R: 0; A: 255);
  BLUE: TBgraPixel  = (B: 255; G: 0; R: 0; A: 255);
  WHITE: TBgraPixel = (B: 255; G: 255; R: 255; A: 255);
var
  src, dst: UInt32;
  srcPic, dstPic: UInt32;
  dstFormat: UInt32;
  image: TFloriaImage;
  pixel: TBgraPixel;

  procedure CheckPixel(AX, AY: Int32; const AExpected: TBgraPixel; const ALabel: string);
  begin
    pixel := image.GetPixel(AX, AY);
    AssertEquals(ALabel + ' red', AExpected.R, pixel.R);
    AssertEquals(ALabel + ' green', AExpected.G, pixel.G);
    AssertEquals(ALabel + ' blue', AExpected.B, pixel.B);
  end;

begin
  if not Connect() then Exit;
  try
    src := NewPixmap(4, 4);
    dst := NewPixmap(2, 2);
    try
      srcPic := PictureFor(src, FDepth);
      try
        X11RenderFill(FConn, srcPic, 1, 0, 0, 1, 0, 0, 2, 2);
        X11RenderFill(FConn, srcPic, 0, 1, 0, 1, 2, 0, 2, 2);
        X11RenderFill(FConn, srcPic, 0, 0, 1, 1, 0, 2, 2, 2);
        X11RenderFill(FConn, srcPic, 1, 1, 1, 1, 2, 2, 2, 2);
      finally
        X11RenderFreePicture(FConn, FRender, srcPic);
      end;

      dstFormat := X11RenderPictFormatForDepth(FConn, FDepth);
      dstPic := PictureFor(dst, FDepth);
      try
        X11RenderFill(FConn, dstPic, 0, 0, 0, 1, 0, 0, 2, 2);
      finally
        X11RenderFreePicture(FConn, FRender, dstPic);
      end;

      AssertTrue('the scaled composite succeeded',
        X11RenderCompositeScaled(FConn, src, X11RenderPictFormatForDepth(FConn, FDepth), 4, 4,
                                 dst, dstFormat, 0, 0, 2, 2, X11_RENDER_OP_OVER));
      FConn.Flush();

      image := X11RenderPixmapToImage(FConn, dst, 2, 2, False);
      try
        AssertNotNull('the destination read back', image);
        CheckPixel(0, 0, RED, 'top left');
        CheckPixel(1, 0, GREEN, 'top right');
        CheckPixel(0, 1, BLUE, 'bottom left');
        CheckPixel(1, 1, WHITE, 'bottom right');
      finally
        image := nil;
      end;
    finally
      X11FreePixmap(FConn, src);
      X11FreePixmap(FConn, dst);
    end;
  finally
    Disconnect();
  end;
end;

procedure TX11RenderPicturesTest.TestOverKeepsTheDestinationUnderTransparentSource();
var
  src, dst: UInt32;
  srcPic, dstPic: UInt32;
  dstFormat: UInt32;
  image: TFloriaImage;
  pixel: TBgraPixel;

  procedure FillBlue();
  begin
    dstPic := PictureFor(dst, FDepth);
    try
      X11RenderFill(FConn, dstPic, 0, 0, 1, 1, 0, 0, 2, 2);
    finally
      X11RenderFreePicture(FConn, FRender, dstPic);
    end;
  end;

begin
  if not Connect() then Exit;
  try
    src := X11CreatePixmap(FConn, FRoot, 32, 2, 2);
    dst := NewPixmap(2, 2);
    try
      srcPic := PictureFor(src, 32);
      try
        X11RenderFill(FConn, srcPic, 0.5, 0, 0, 0.5, 0, 0, 2, 2);
      finally
        X11RenderFreePicture(FConn, FRender, srcPic);
      end;

      dstFormat := X11RenderPictFormatForDepth(FConn, FDepth);

      FillBlue();
      AssertTrue('the OVER composite succeeded',
        X11RenderCompositeScaled(FConn, src, X11RenderPictFormatForDepth(FConn, 32), 2, 2,
                                 dst, dstFormat, 0, 0, 2, 2));
      FConn.Flush();

      image := X11RenderPixmapToImage(FConn, dst, 2, 2, False);
      try
        AssertNotNull('the destination read back', image);
        pixel := image.GetPixel(1, 1);
        AssertTrue('OVER kept the blue underneath: got R=' + IntToStr(pixel.R) +
                   ' B=' + IntToStr(pixel.B),
                   (pixel.B > 90) and (pixel.R > 90));
      finally
        image := nil;
      end;

      FillBlue();
      AssertTrue('the SRC composite succeeded',
        X11RenderCompositeScaled(FConn, src, X11RenderPictFormatForDepth(FConn, 32), 2, 2,
                                 dst, dstFormat, 0, 0, 2, 2, X11_RENDER_OP_SRC));
      FConn.Flush();

      image := X11RenderPixmapToImage(FConn, dst, 2, 2, False);
      try
        AssertNotNull('the destination read back', image);
        pixel := image.GetPixel(1, 1);
        AssertTrue('SRC replaced the destination instead: got B=' + IntToStr(pixel.B),
                   pixel.B < 30);
      finally
        image := nil;
      end;
    finally
      X11FreePixmap(FConn, src);
      X11FreePixmap(FConn, dst);
    end;
  finally
    Disconnect();
  end;
end;

procedure TX11RenderPicturesTest.TestUnscaledCompositeIsTheIdentity();
var
  src, dst: UInt32;
  srcPic, dstPic: UInt32;
  dstFormat: UInt32;
  image: TFloriaImage;
  pixel: TBgraPixel;
begin
  if not Connect() then Exit;
  try
    src := NewPixmap(2, 2);
    dst := NewPixmap(2, 2);
    try
      srcPic := PictureFor(src, FDepth);
      try
        X11RenderFill(FConn, srcPic, 0, 1, 0, 1, 0, 0, 2, 2);
      finally
        X11RenderFreePicture(FConn, FRender, srcPic);
      end;

      dstFormat := X11RenderPictFormatForDepth(FConn, FDepth);
      dstPic := PictureFor(dst, FDepth);
      try
        X11RenderFill(FConn, dstPic, 0, 0, 0, 1, 0, 0, 2, 2);
      finally
        X11RenderFreePicture(FConn, FRender, dstPic);
      end;

      AssertTrue('the 1:1 composite succeeded',
        X11RenderCompositeScaled(FConn, src, X11RenderPictFormatForDepth(FConn, FDepth), 2, 2,
                                 dst, dstFormat, 0, 0, 2, 2, X11_RENDER_OP_OVER));
      FConn.Flush();

      image := X11RenderPixmapToImage(FConn, dst, 2, 2, False);
      try
        AssertNotNull('the destination read back', image);
        pixel := image.GetPixel(1, 1);
        AssertEquals('green survived', 255, pixel.G);
        AssertEquals('red did not appear', 0, pixel.R);
        AssertEquals('blue did not appear', 0, pixel.B);
      finally
        image := nil;
      end;
    finally
      X11FreePixmap(FConn, src);
      X11FreePixmap(FConn, dst);
    end;
  finally
    Disconnect();
  end;
end;

procedure TX11RenderPicturesTest.TestDemultiply();
var
  px: array[0..3] of TBgraPixel;
begin
  px[0].B := 0; px[0].G := 0; px[0].R := 128; px[0].A := 128;
  px[1].B := 10; px[1].G := 20; px[1].R := 30; px[1].A := 255;
  px[2].B := 0; px[2].G := 0; px[2].R := 0; px[2].A := 0;
  px[3].B := 0; px[3].G := 0; px[3].R := 64; px[3].A := 64;

  X11DemultiplyBgra(@px[0], 4, 1);

  AssertEquals('half alpha red recovers fully', 255, px[0].R);
  AssertEquals('and alpha is left alone', 128, px[0].A);
  AssertEquals('opaque red is untouched', 30, px[1].R);
  AssertEquals('transparent stays black', 0, px[2].R);
  AssertEquals('quarter alpha recovers fully', 255, px[3].R);
end;

procedure TX11RenderPicturesTest.TestReadPixmapReturnsRawBgra();
var
  pm: UInt32;
  pic: UInt32;
  buf: array of Byte;
  ok: Boolean;
begin
  if not Connect() then Exit;
  try
    pm := NewPixmap(4, 4);
    try
      pic := PictureFor(pm, FDepth);
      try
        X11RenderFill(FConn, pic, 1, 0, 0, 1, 0, 0, 4, 4);
      finally
        X11RenderFreePicture(FConn, FRender, pic);
      end;
      FConn.Flush();

      SetLength(buf, 4 * 4 * 4);
      ok := X11RenderReadPixmap(FConn, pm, 4, 4, @buf[0], Length(buf));
      AssertTrue('the read succeeded', ok);
      AssertEquals('red channel', 255, buf[2]);
      AssertEquals('green channel', 0, buf[1]);
      AssertEquals('blue channel', 0, buf[0]);

      AssertFalse('a short buffer is refused',
        X11RenderReadPixmap(FConn, pm, 4, 4, @buf[0], Length(buf) - 1));
    finally
      X11FreePixmap(FConn, pm);
    end;
  finally
    Disconnect();
  end;
end;

initialization
  RegisterTest(TX11RenderPicturesTest);

end.
