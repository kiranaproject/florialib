unit Floria.Image.Test;

// Floria.Image.Test
// =================
// Comprehensive unit test suite for Floria.Image subsystem (Core, BMP, PNG, JPEG).
// Validates raster buffer allocation, stride math, pixel getters/setters,
// sub-rect blitting, scaling, format auto-detection, and lossless BMP/PNG round-trips.


interface

uses
  Classes, SysUtils, Streams, blaise.testing, Floria.Blend, Floria.Image.Core,
  Floria.Compression.BitStream,
  Floria.Compression.Zlib,
  Floria.Hash.CRC,
  Floria.Image.BMP,
  Floria.Image.PNG,
  Floria.Image.GIF,
  Floria.Image.JPEG,
  Floria.Image.WebP;

type
  TFakeImageReader = class(TFloriaImageReader)
  public
    function CanRead(AStream: TInputStream): Boolean; override;
    function Format(): TFloriaImageFormat; override;
    procedure ReadImage(AStream: TInputStream; AImage: TFloriaImage); override;
  end;

  TFloriaImageTest = class(TTestCase)
  published
    procedure TestImageAllocationAndClear();
    procedure TestPixelGetSet();
    procedure TestImageClone();
    procedure TestImageCopyFrom();
    procedure TestImageScaling();
    procedure TestBMPRoundTrip();
    procedure TestPNGRoundTrip();
    procedure TestPNGPalettedTransparency();
    procedure TestFormatAutoDetection();
    procedure TestCodecRegistryRegistration();
    procedure TestJPEGMarkerDetection();
    procedure TestInvalidStreamHandling();
    procedure TestPremultipliedAlpha();
    procedure TestBaselineJPEGDecode();
    procedure TestProgressiveJPEGDecode();
    procedure TestWebPDecode();
    procedure TestWebPRoundTrip();
    procedure TestGIFFormatAutoDetection();
    procedure TestGIFAnimationDecode();
    procedure TestAPNGAnimationDecode();
    procedure TestStaticFallbackOnAnimatedGIF();
    procedure TestStaticFallbackOnAnimatedPNG();
    procedure TestPNGSubByteGrayscaleAndTrns();
    procedure TestPNG16BitAndTrns();
    procedure TestPNGInvalidBitDepthRejected();
  end;

implementation

function TFakeImageReader.CanRead(AStream: TInputStream): Boolean;
var
  B: array[0..3] of Byte;
  OldPos: Int64;
begin
  Result := False;
  if not Assigned(AStream) then Exit;

  OldPos := FloriaStreamGetPos(AStream);
  try
    if (FloriaStreamGetSize(AStream) - OldPos) >= 4 then
    begin
      FloriaStreamReadBuffer(AStream, @B[0], 4);
      Result := (B[0] = $AA) and (B[1] = $BB) and (B[2] = $CC) and (B[3] = $DD);
    end;
  finally
    FloriaStreamSeek(AStream, OldPos);
  end;
end;

function TFakeImageReader.Format(): TFloriaImageFormat;
begin
  Result := fifBMP;
end;

procedure TFakeImageReader.ReadImage(AStream: TInputStream; AImage: TFloriaImage);
begin
  // Detection-only test reader.
end;

procedure TFloriaImageTest.TestImageAllocationAndClear();
var
  Img: TFloriaImage;
  Pix: TBgraPixel;
  RBuf: TFloriaRasterBuffer;
begin
  Img := TFloriaImage.Create(100, 50, fpfBGRA32);
  try
    AssertEquals('Width', 100, Img.Width);
    AssertEquals('Height', 50, Img.Height);
    AssertEquals('Stride (100 * 4)', 400, Img.Stride);
    AssertNotNil('PixelBuffer allocated', Img.PixelBuffer);

    // Initial allocation is 0
    Pix := Img.GetPixel(0, 0);
    AssertEquals('Initial Alpha 0', 0, Pix.A);

    // Clear to Cornflower Blue with Alpha 200
    Img.Clear(100, 149, 237, 200);
    Pix := Img.GetPixel(50, 25);
    AssertEquals('Cleared Red', 100, Pix.R);
    AssertEquals('Cleared Green', 149, Pix.G);
    AssertEquals('Cleared Blue', 237, Pix.B);
    AssertEquals('Cleared Alpha', 200, Pix.A);

    // Scanline pointer check
    AssertNotNil('Scanline 0', Img.Scanline[0]);
    AssertNotNil('Scanline 49', Img.Scanline[49]);
    AssertTrue('Scanline 50 out of bounds', Img.Scanline[50] = nil);

    // Native raster buffer view check
    RBuf.AttachImage(Img);
    AssertTrue('Raster buffer valid', RBuf.IsValid());
    AssertEquals('Raster buffer width', 100, RBuf.Width);
    AssertEquals('Raster buffer height', 50, RBuf.Height);
    AssertNotNil('Raster buffer scanline 0', RBuf.Scanline(0));
  finally
    Img := nil;
  end;
end;

procedure TFloriaImageTest.TestPixelGetSet();
var
  Img: TFloriaImage;
  Pix: TBgraPixel;
begin
  Img := TFloriaImage.Create(20, 20);
  try
    Img.SetPixel(10, 15, TBgraPixel.Create(255, 128, 64, 250));
    Pix := Img.GetPixel(10, 15);

    AssertEquals('Pixel Red', 255, Pix.R);
    AssertEquals('Pixel Green', 128, Pix.G);
    AssertEquals('Pixel Blue', 64, Pix.B);
    AssertEquals('Pixel Alpha', 250, Pix.A);

    // Out of bounds get returns 0
    Pix := Img.GetPixel(99, 99);
    AssertEquals('Out of bounds Red', 0, Pix.R);
    AssertEquals('Out of bounds Alpha', 0, Pix.A);

    // Out of bounds set does not crash
    Img.SetPixel(-1, -1, TBgraPixel.Create(1, 2, 3, 4));
  finally
    Img := nil;
  end;
end;

procedure TFloriaImageTest.TestImageClone();
var
  Img1, Img2: TFloriaImage;
  Pix: TBgraPixel;
begin
  Img1 := TFloriaImage.Create(30, 30);
  try
    Img1.Clear(255, 0, 0, 255); // Red
    Img1.SetPixel(5, 5, TBgraPixel.Create(0, 255, 0, 255)); // Green pixel

    Img2 := Img1.Clone();
    try
      AssertEquals('Cloned Width', 30, Img2.Width);
      AssertEquals('Cloned Height', 30, Img2.Height);

      Pix := Img2.GetPixel(5, 5);
      AssertEquals('Cloned pixel is Green', 255, Pix.G);

      // Modify original, verify clone unchanged
      Img1.SetPixel(5, 5, TBgraPixel.Create(0, 0, 255, 255));
      Pix := Img2.GetPixel(5, 5);
      AssertEquals('Clone preserved Green pixel', 255, Pix.G);
    finally
      Img2 := nil;
    end;
  finally
    Img1 := nil;
  end;
end;

procedure TFloriaImageTest.TestImageCopyFrom();
var
  SrcImg, DstImg: TFloriaImage;
  Pix: TBgraPixel;
begin
  SrcImg := TFloriaImage.Create(10, 10);
  DstImg := TFloriaImage.Create(40, 40);
  try
    SrcImg.Clear(255, 255, 0, 255); // Yellow
    DstImg.Clear(0, 0, 0, 255);       // Black

    // Blit SrcImg into DstImg at (15, 15)
    DstImg.CopyFrom(SrcImg, 0, 0, 15, 15, 10, 10);

    // Outside blit region remains black
    Pix := DstImg.GetPixel(0, 0);
    AssertEquals('Outside blit Red', 0, Pix.R);

    // Inside blit region is yellow
    Pix := DstImg.GetPixel(15, 15);
    AssertEquals('Blitted Red', 255, Pix.R);
    AssertEquals('Blitted Green', 255, Pix.G);
    AssertEquals('Blitted Blue', 0, Pix.B);
  finally
    SrcImg := nil;
    DstImg := nil;
  end;
end;

procedure TFloriaImageTest.TestImageScaling();
var
  Img, ScaledSmall, ScaledLarge: TFloriaImage;
  Pix: TBgraPixel;
  dy: Int32;
begin
  Img := TFloriaImage.Create(4, 4);
  try
    Img.Clear(255, 0, 0, 255); // Red
    // Fill top-left 2x2 quadrant with Blue
    Img.SetPixel(0, 0, TBgraPixel.Create(0, 0, 255, 255));
    Img.SetPixel(1, 0, TBgraPixel.Create(0, 0, 255, 255));
    Img.SetPixel(0, 1, TBgraPixel.Create(0, 0, 255, 255));
    Img.SetPixel(1, 1, TBgraPixel.Create(0, 0, 255, 255));

    // Test nearest neighbor scaling
    ScaledSmall := Img.CreateScaled(2, 2, False);
    try
      AssertEquals('Downscaled Width', 2, ScaledSmall.Width);
      AssertEquals('Downscaled Height', 2, ScaledSmall.Height);
      Pix := ScaledSmall.GetPixel(0, 0);
      AssertEquals('Downscaled top-left Blue (Nearest)', 255, Pix.B);
    finally
      ScaledSmall := nil;
    end;

    // Test bilinear scaling
    ScaledSmall := Img.CreateScaled(2, 2, True);
    try
      AssertEquals('Downscaled Width', 2, ScaledSmall.Width);
      AssertEquals('Downscaled Height', 2, ScaledSmall.Height);
      Pix := ScaledSmall.GetPixel(0, 0);
      AssertTrue('Downscaled top-left Blue (Bilinear)', Pix.B > 240);
    finally
      ScaledSmall := nil;
    end;

    ScaledLarge := Img.CreateScaled(8, 8, False);
    try
      AssertEquals('Upscaled Width', 8, ScaledLarge.Width);
      AssertEquals('Upscaled Height', 8, ScaledLarge.Height);
      Pix := ScaledLarge.GetPixel(0, 0);
      AssertEquals('Upscaled top-left Blue', 255, Pix.B);
      Pix := ScaledLarge.GetPixel(4, 4);
      AssertEquals('Upscaled bottom-right Red', 255, Pix.R);
    finally
      ScaledLarge := nil;
    end;

    // Test symmetry when downscaling 24x24 to 20x20 (e.g. icon downscaling)
    Img := nil;
    Img := TFloriaImage.Create(24, 24);
    Img.Clear(0, 0, 0, 0);
    // Draw a symmetrical border at col 0 and col 23
    for dy := 0 to 23 do
    begin
      Img.SetPixel(0, dy, TBgraPixel.Create(100, 150, 200, 255));
      Img.SetPixel(23, dy, TBgraPixel.Create(100, 150, 200, 255));
    end;
    ScaledSmall := Img.CreateScaled(20, 20, True);
    try
      // Leftmost pixel (col 0) and rightmost pixel (col 19) should have symmetrical alpha/color
      AssertTrue('Symmetrical scaling left/right Alpha', Abs(ScaledSmall.GetPixel(0, 10).A - ScaledSmall.GetPixel(19, 10).A) <= 1);
      AssertTrue('Symmetrical scaling left/right Blue', Abs(ScaledSmall.GetPixel(0, 10).B - ScaledSmall.GetPixel(19, 10).B) <= 1);
      AssertTrue('Preserved edge alpha', ScaledSmall.GetPixel(19, 10).A > 200);
    finally
      ScaledSmall := nil;
    end;

    // Test large downscaling (e.g. 128x128 to 20x20) preserves high-frequency details smoothly
    Img := nil;
    Img := TFloriaImage.Create(128, 128);
    Img.Clear(0, 0, 0, 0);
    for dy := 32 to 95 do
    begin
      Img.SetPixel(32, dy, TBgraPixel.Create(255, 255, 255, 255));
      Img.SetPixel(95, dy, TBgraPixel.Create(255, 255, 255, 255));
      Img.SetPixel(dy, 32, TBgraPixel.Create(255, 255, 255, 255));
      Img.SetPixel(dy, 95, TBgraPixel.Create(255, 255, 255, 255));
    end;
    ScaledSmall := Img.CreateScaled(20, 20, True);
    try
      AssertEquals('Large downscale Width', 20, ScaledSmall.Width);
      AssertEquals('Large downscale Height', 20, ScaledSmall.Height);
      AssertTrue('Thin feature retained in downsampling', ScaledSmall.GetPixel(5, 10).A > 0);
    finally
      ScaledSmall := nil;
    end;
  finally
    Img := nil;
  end;
end;

procedure TFloriaImageTest.TestBMPRoundTrip();
var
  OrigImg, LoadedImg: TFloriaImage;
  MS: TMemoryOutputStream;
  InMS: TMemoryInputStream;
  Pix: TBgraPixel;
begin
  OrigImg := TFloriaImage.Create(16, 16);
  MS := TMemoryOutputStream.Create();
  LoadedImg := TFloriaImage.Create();
  try
    // Fill test quadrants: Top-Left Red, Top-Right Green, Bottom-Left Blue, Bottom-Right White
    OrigImg.Clear(0, 0, 0, 255);
    OrigImg.SetPixel(0, 0, TBgraPixel.Create(255, 0, 0, 255));
    OrigImg.SetPixel(15, 0, TBgraPixel.Create(0, 255, 0, 255));
    OrigImg.SetPixel(0, 15, TBgraPixel.Create(0, 0, 255, 255));
    OrigImg.SetPixel(15, 15, TBgraPixel.Create(255, 255, 255, 255));

    // Save to BMP
    OrigImg.SaveToStream(MS, fifBMP);
    AssertTrue('BMP stream size > 54', MS.FSize > 54);

    // Verify format detection
    InMS := TMemoryInputStream.Create(MS.ToString());
    AssertEquals('Detected BMP format', Int32(fifBMP), Int32(DetectImageFormat(InMS)));

    // Load back
    InMS.Seek(0, soBeginning);
    LoadedImg.LoadFromStream(InMS);

    AssertEquals('Loaded Width', 16, LoadedImg.Width);
    AssertEquals('Loaded Height', 16, LoadedImg.Height);

    // Verify pixel values
    Pix := LoadedImg.GetPixel(0, 0);
    AssertEquals('Top-Left Red', 255, Pix.R);
    AssertEquals('Top-Left Green', 0, Pix.G);

    Pix := LoadedImg.GetPixel(15, 0);
    AssertEquals('Top-Right Green', 255, Pix.G);
    AssertEquals('Top-Right Red', 0, Pix.R);

    Pix := LoadedImg.GetPixel(0, 15);
    AssertEquals('Bottom-Left Blue', 255, Pix.B);

    Pix := LoadedImg.GetPixel(15, 15);
    AssertEquals('Bottom-Right White Red', 255, Pix.R);
    AssertEquals('Bottom-Right White Green', 255, Pix.G);
    AssertEquals('Bottom-Right White Blue', 255, Pix.B);
  finally
    OrigImg := nil;
    LoadedImg := nil;
    MS := nil;
  end;
end;

procedure TFloriaImageTest.TestPNGRoundTrip();
var
  OrigImg, LoadedImg: TFloriaImage;
  MS: TMemoryOutputStream;
  InMS: TMemoryInputStream;
  Pix: TBgraPixel;
  Sig: array[0..7] of Byte;
begin
  OrigImg := TFloriaImage.Create(8, 8);
  MS := TMemoryOutputStream.Create();
  LoadedImg := TFloriaImage.Create();
  try
    // Semi-transparent colors
    OrigImg.Clear(0, 0, 0, 0); // Fully transparent background
    OrigImg.SetPixel(2, 2, TBgraPixel.Create(200, 100, 50, 128)); // 50% opacity
    OrigImg.SetPixel(5, 5, TBgraPixel.Create(255, 255, 255, 255)); // Opaque white

    // Save to PNG
    OrigImg.SaveToStream(MS, fifPNG);
    AssertTrue('PNG stream size > 8', MS.FSize > 8);

    // Verify PNG signature
    InMS := TMemoryInputStream.Create(MS.ToString());
    FloriaStreamReadBuffer(InMS, @Sig[0], 8);
    AssertEquals('PNG sig 0', $89, Sig[0]);
    AssertEquals('PNG sig 1', $50, Sig[1]); // 'P'
    AssertEquals('PNG sig 2', $4E, Sig[2]); // 'N'
    AssertEquals('PNG sig 3', $47, Sig[3]); // 'G'

    // Verify format detection
    InMS.Seek(0, soBeginning);
    AssertEquals('Detected PNG format', Int32(fifPNG), Int32(DetectImageFormat(InMS)));

    // Load back
    InMS.Seek(0, soBeginning);
    LoadedImg.LoadFromStream(InMS);

    AssertEquals('Loaded PNG Width', 8, LoadedImg.Width);
    AssertEquals('Loaded PNG Height', 8, LoadedImg.Height);

    // Verify transparent pixel
    Pix := LoadedImg.GetPixel(0, 0);
    AssertEquals('Background Alpha is 0', 0, Pix.A);

    // Verify semi-transparent pixel
    Pix := LoadedImg.GetPixel(2, 2);
    AssertEquals('Pixel Red', 200, Pix.R);
    AssertEquals('Pixel Green', 100, Pix.G);
    AssertEquals('Pixel Blue', 50, Pix.B);
    AssertEquals('Pixel Alpha is 128', 128, Pix.A);

    // Verify opaque white pixel
    Pix := LoadedImg.GetPixel(5, 5);
    AssertEquals('Opaque White Red', 255, Pix.R);
    AssertEquals('Opaque White Alpha', 255, Pix.A);
  finally
    OrigImg := nil;
    LoadedImg := nil;
    MS := nil;
  end;
end;

procedure TFloriaImageTest.TestPNGPalettedTransparency();
var
  Img: TFloriaImage;
  Pix: TBgraPixel;
  TestFile: string;
begin
  TestFile := '/usr/share/icons/Yaru/24x24/apps/atril.png';
  if not FileExists(TestFile) then Exit;

  Img := TFloriaImage.Create();
  try
    Img.LoadFromFile(TestFile);
    AssertEquals('Atril width', 24, Img.Width);
    AssertEquals('Atril height', 24, Img.Height);

    // Top-left pixel (0, 0) in atril.png must be transparent (Alpha = 0)
    Pix := Img.GetPixel(0, 0);
    AssertEquals('Paletted PNG transparent background Alpha', 0, Pix.A);
  finally
    Img := nil;
  end;
end;

procedure TFloriaImageTest.TestFormatAutoDetection();
var
  MS: TMemoryInputStream;
begin
  MS := TMemoryInputStream.Create(Chr($42) + Chr($4D));
  AssertEquals('Autodetect BMP', Int32(fifBMP), Int32(DetectImageFormat(MS)));

  MS := TMemoryInputStream.Create(Chr($89) + Chr($50) + Chr($4E) + Chr($47) + Chr($0D) + Chr($0A) + Chr($1A) + Chr($0A));
  AssertEquals('Autodetect PNG', Int32(fifPNG), Int32(DetectImageFormat(MS)));

  MS := TMemoryInputStream.Create(Chr($FF) + Chr($D8) + Chr($FF));
  AssertEquals('Autodetect JPEG', Int32(fifJPEG), Int32(DetectImageFormat(MS)));

  MS := TMemoryInputStream.Create(Chr($52) + Chr($49) + Chr($46) + Chr($46) + Chr($00) + Chr($00) + Chr($00) + Chr($00) + Chr($57) + Chr($45) + Chr($42) + Chr($50));
  AssertEquals('Autodetect WebP', Int32(fifWebP), Int32(DetectImageFormat(MS)));

  MS := TMemoryInputStream.Create(Chr($12) + Chr($34) + Chr($56) + Chr($78));
  AssertEquals('Autodetect Unknown', Int32(fifUnknown), Int32(DetectImageFormat(MS)));
end;

procedure TFloriaImageTest.TestCodecRegistryRegistration();
var
  MS: TMemoryInputStream;
begin
  RegisterImageReader(TFakeImageReader.Create());

  MS := TMemoryInputStream.Create(Chr($AA) + Chr($BB) + Chr($CC) + Chr($DD));
  AssertEquals('Custom reader participates in auto-detection',
    Int32(fifBMP), Int32(DetectImageFormat(MS)));
end;

procedure TFloriaImageTest.TestJPEGMarkerDetection();
var
  MS: TMemoryInputStream;
  JR: TFloriaJPEGReader;
begin
  MS := TMemoryInputStream.Create(Chr($FF) + Chr($D8) + Chr($FF) + Chr($E0));
  JR := TFloriaJPEGReader.Create();
  AssertTrue('JPEG Reader CanRead identifies SOI marker', JR.CanRead(MS));
end;

procedure TFloriaImageTest.TestInvalidStreamHandling();
var
  Img: TFloriaImage;
  MS: TMemoryInputStream;
  Failed: Boolean;
begin
  Img := TFloriaImage.Create();
  try
    // Empty stream creates 0x0 image
    MS := TMemoryInputStream.Create('');
    Img.LoadFromStream(MS);
    AssertEquals('Empty stream width 0', 0, Img.Width);
    AssertEquals('Empty stream height 0', 0, Img.Height);

    // Unrecognized data raises exception
    MS := TMemoryInputStream.Create(Chr($AA) + Chr($BB));
    Failed := False;
    try
      Img.LoadFromStream(MS);
    except
      on E: Exception do
        Failed := True;
    end;
    AssertTrue('Unrecognized image data raised exception', Failed);
  finally
    Img := nil;
  end;
end;

procedure TFloriaImageTest.TestPremultipliedAlpha();
var
  Img: TFloriaImage;
  Pix: TBgraPixel;
begin
  Img := TFloriaImage.Create(2, 2);
  try
    AssertFalse('Default IsPremultiplied is False', Img.IsPremultiplied);

    // Set a semi-transparent pixel (R=200, G=100, B=50, A=128)
    Img.SetPixel(0, 0, TBgraPixel.Create(200, 100, 50, 128));
    // Set a fully transparent pixel (R=255, G=255, B=255, A=0)
    Img.SetPixel(1, 0, TBgraPixel.Create(255, 255, 255, 0));
    // Set an opaque pixel (R=200, G=100, B=50, A=255)
    Img.SetPixel(0, 1, TBgraPixel.Create(200, 100, 50, 255));

    Img.PremultiplyAlpha();
    AssertTrue('IsPremultiplied after PremultiplyAlpha is True', Img.IsPremultiplied);

    // Semi-transparent pixel: color channels should be scaled by alpha / 256
    Pix := Img.GetPixel(0, 0);
    AssertEquals('Premultiplied Alpha channel', 128, Pix.A);
    AssertTrue('Premultiplied Red ~ 100', Abs(Pix.R - 100) <= 2);
    AssertTrue('Premultiplied Green ~ 50', Abs(Pix.G - 50) <= 2);
    AssertTrue('Premultiplied Blue ~ 25', Abs(Pix.B - 25) <= 2);

    // Fully transparent pixel: RGB must be 0
    Pix := Img.GetPixel(1, 0);
    AssertEquals('Transparent Red is 0', 0, Pix.R);
    AssertEquals('Transparent Green is 0', 0, Pix.G);
    AssertEquals('Transparent Blue is 0', 0, Pix.B);
    AssertEquals('Transparent Alpha is 0', 0, Pix.A);

    // Opaque pixel: unchanged
    Pix := Img.GetPixel(0, 1);
    AssertEquals('Opaque Red unchanged', 200, Pix.R);
    AssertEquals('Opaque Green unchanged', 100, Pix.G);
    AssertEquals('Opaque Blue unchanged', 50, Pix.B);
    AssertEquals('Opaque Alpha unchanged', 255, Pix.A);

    // Demultiply alpha
    Img.DemultiplyAlpha();
    AssertFalse('IsPremultiplied after DemultiplyAlpha is False', Img.IsPremultiplied);

    Pix := Img.GetPixel(0, 0);
    AssertTrue('Demultiplied Red restored ~ 200', Abs(Pix.R - 200) <= 2);
    AssertTrue('Demultiplied Green restored ~ 100', Abs(Pix.G - 100) <= 2);
    AssertTrue('Demultiplied Blue restored ~ 50', Abs(Pix.B - 50) <= 2);
    AssertEquals('Demultiplied Alpha', 128, Pix.A);
  finally
    Img := nil;
  end;
end;

procedure TFloriaImageTest.TestBaselineJPEGDecode();
var
  JpegPath: string;
  Img: TFloriaImage;
  Pix: TBgraPixel;
begin
  JpegPath := GetEnvironmentVariable('FLORIA_TEST_JPEG');
  if (JpegPath = '') or not FileExists(JpegPath) then Exit;

  Img := TFloriaImage.CreateFromFile(JpegPath);
  try
    AssertEquals('Decoded Width', 2560, Img.Width);
    AssertEquals('Decoded Height', 3840, Img.Height);
    AssertEquals('Decoded Stride', 2560 * 4, Img.Stride);
    AssertNotNil('PixelBuffer allocated', Img.PixelBuffer);

    Pix := Img.GetPixel(1280, 1920);
    AssertEquals('Decoded center pixel alpha is 255', 255, Pix.A);
  finally
    Img := nil;
  end;
end;

procedure TFloriaImageTest.TestProgressiveJPEGDecode();
var
  candidatePaths: array[0..2] of string;
  foundPath: string;
  i: Int32;
  img: TFloriaImage;
begin
  candidatePaths[0] := '/usr/share/backgrounds/ubuntu-mate-common/Grey-Jazz.jpg';
  candidatePaths[1] := '/usr/share/backgrounds/ubuntu-mate-common/Ubuntu-MATE-Splash.jpg';
  candidatePaths[2] := '/usr/share/backgrounds/afumi/wp5327130-winter-alps-wallpapers.jpg';

  foundPath := '';
  for i := 0 to High(candidatePaths) do
  begin
    if FileExists(candidatePaths[i]) then
    begin
      foundPath := candidatePaths[i];
      Break;
    end;
  end;

  if foundPath = '' then Exit;

  img := TFloriaImage.CreateFromFile(foundPath);
  try
    AssertTrue('Decoded width must be > 0', img.Width > 0);
    AssertTrue('Decoded height must be > 0', img.Height > 0);
    AssertNotNil('PixelBuffer must be allocated', img.PixelBuffer);
    AssertEquals('Stride matches 4 bytes per pixel', img.Width * 4, img.Stride);
  finally
    img := nil;
  end;
end;

procedure TFloriaImageTest.TestWebPDecode();
var
  TestPath: string;
  Img: TFloriaImage;
  Pix: TBgraPixel;
  FS: TFileInputStream;
begin
  if not IsWebPAvailable() then Exit;

  TestPath := '/home/afumi/Documents/projects/kirana/configsama/scratch/cfsettings.webp';
  if not FileExists(TestPath) then Exit;

  FS := TFileInputStream.Create(TestPath);
  try
    AssertEquals('DetectImageFormat identifies WebP', Int32(fifWebP), Int32(DetectImageFormat(FS)));
  finally
    FS.Close();
    FS := nil;
  end;

  Img := TFloriaImage.CreateFromFile(TestPath);
  try
    AssertEquals('WebP Decoded Width', 1200, Img.Width);
    AssertEquals('WebP Decoded Height', 675, Img.Height);
    AssertEquals('WebP Decoded Stride', 1200 * 4, Img.Stride);
    AssertNotNil('WebP PixelBuffer allocated', Img.PixelBuffer);

    Pix := Img.GetPixel(600, 337);
    AssertEquals('WebP center pixel alpha is 255', 255, Pix.A);
  finally
    Img := nil;
  end;
end;

procedure TFloriaImageTest.TestWebPRoundTrip();
var
  OrigImg, DecodedImg: TFloriaImage;
  MS: TMemoryOutputStream;
  InMS: TMemoryInputStream;
  Pix, DecPix: TBgraPixel;
  X, Y: Int32;
begin
  if not IsWebPAvailable() then Exit;

  OrigImg := TFloriaImage.Create(32, 32, fpfBGRA32);
  try
    for Y := 0 to 31 do
      for X := 0 to 31 do
        OrigImg.SetPixel(X, Y, TBgraPixel.Create(Byte(X * 8), Byte(Y * 8), Byte((X + Y) * 4), 255));

    MS := TMemoryOutputStream.Create();
    try
      OrigImg.SaveToStream(MS, fifWebP);
      AssertTrue('WebP stream size > 0', MS.FSize > 0);

      InMS := TMemoryInputStream.Create(MS.ToString());
      AssertEquals('DetectImageFormat on encoded WebP', Int32(fifWebP), Int32(DetectImageFormat(InMS)));

      InMS.Seek(0, soBeginning);
      DecodedImg := TFloriaImage.CreateFromStream(InMS);
      try
        AssertEquals('Roundtrip Width', 32, DecodedImg.Width);
        AssertEquals('Roundtrip Height', 32, DecodedImg.Height);
        AssertEquals('Roundtrip Stride', 32 * 4, DecodedImg.Stride);

        // Verify lossless reproduction
        for Y := 0 to 31 do
          for X := 0 to 31 do
          begin
            Pix := OrigImg.GetPixel(X, Y);
            DecPix := DecodedImg.GetPixel(X, Y);
            AssertEquals(Format('R at %d,%d', [X, Y]), Pix.R, DecPix.R);
            AssertEquals(Format('G at %d,%d', [X, Y]), Pix.G, DecPix.G);
            AssertEquals(Format('B at %d,%d', [X, Y]), Pix.B, DecPix.B);
            AssertEquals(Format('A at %d,%d', [X, Y]), Pix.A, DecPix.A);
          end;
      finally
        DecodedImg := nil;
      end;
    finally
      MS := nil;
    end;
  finally
    OrigImg := nil;
  end;
end;

const
  TEST_ANIM_GIF: array[0..422] of Byte = (
    $47, $49, $46, $38, $39, $61, $20, $00, $20, $00, $81, $00, $00, $FF, $FF, $FF,
    $FF, $00, $00, $00, $00, $00, $00, $00, $00, $21, $FF, $0B, $4E, $45, $54, $53,
    $43, $41, $50, $45, $32, $2E, $30, $03, $01, $00, $00, $00, $21, $F9, $04, $00,
    $0A, $00, $00, $00, $2C, $00, $00, $00, $00, $20, $00, $20, $00, $00, $08, $61,
    $00, $03, $08, $1C, $48, $B0, $A0, $40, $00, $08, $13, $2A, $5C, $68, $B0, $21,
    $C1, $85, $10, $15, $3A, $9C, $18, $B1, $E2, $44, $87, $15, $23, $5E, $6C, $98,
    $11, $E2, $46, $83, $1D, $19, $7E, $7C, $18, $32, $E1, $48, $92, $25, $01, $9C,
    $1C, $98, $12, $E1, $CA, $83, $2D, $5F, $06, $68, $A9, $F2, $25, $4D, $99, $37,
    $6D, $C6, $D4, $99, $12, $E7, $CE, $95, $34, $83, $0A, $1D, $4A, $B4, $A8, $D1,
    $A3, $48, $93, $2A, $5D, $CA, $B4, $A9, $D3, $A7, $50, $A3, $4A, $9D, $BA, $30,
    $20, $00, $21, $F9, $04, $01, $0F, $00, $02, $00, $2C, $00, $00, $00, $00, $19,
    $00, $19, $00, $81, $FF, $FF, $FF, $00, $FF, $00, $00, $00, $00, $00, $00, $00,
    $08, $62, $00, $01, $08, $1C, $48, $B0, $A0, $40, $01, $08, $13, $22, $34, $C8,
    $90, $A0, $42, $85, $0D, $23, $3E, $4C, $18, $B1, $E1, $C4, $85, $15, $0D, $5E,
    $14, $90, $51, $E3, $C5, $8E, $05, $37, $82, $74, $F8, $91, $61, $80, $93, $28,
    $53, $AA, $3C, $D9, $70, $A5, $CB, $94, $2D, $5F, $BE, $8C, $29, $73, $25, $CD,
    $9A, $30, $4D, $E2, $54, $79, $73, $67, $80, $9E, $3B, $81, $E2, $DC, $E8, $33,
    $25, $D1, $A2, $27, $8F, $22, $55, $5A, $94, $A9, $4F, $A7, $3B, $A1, $0E, $BD,
    $88, $F4, $64, $40, $00, $21, $F9, $04, $01, $14, $00, $02, $00, $2C, $08, $00,
    $08, $00, $18, $00, $18, $00, $81, $FF, $FF, $FF, $00, $00, $FF, $00, $00, $00,
    $00, $00, $00, $08, $60, $00, $01, $08, $1C, $48, $B0, $A0, $40, $01, $08, $13,
    $0A, $30, $C8, $90, $A0, $C2, $84, $0D, $23, $3E, $44, $18, $B1, $E1, $C4, $85,
    $15, $0D, $5E, $CC, $A8, $71, $22, $C7, $82, $1B, $3F, $0E, $0C, $69, $30, $80,
    $C9, $93, $28, $53, $06, $68, $A8, $B2, $E5, $49, $96, $2E, $5B, $C2, $8C, $99,
    $72, $26, $CD, $97, $0C, $6F, $D6, $CC, $A9, $13, $67, $C9, $9E, $26, $6D, $EA,
    $BC, $28, $00, $A8, $49, $A2, $46, $03, $20, $35, $BA, $14, $68, $D3, $9E, $4F,
    $87, $5E, $4C, $1A, $10, $00, $3B
  );

  TEST_ANIM_PNG: array[0..359] of Byte = (
    $89, $50, $4E, $47, $0D, $0A, $1A, $0A, $00, $00, $00, $0D, $49, $48, $44, $52,
    $00, $00, $00, $20, $00, $00, $00, $20, $08, $06, $00, $00, $00, $73, $7A, $7A,
    $F4, $00, $00, $00, $08, $61, $63, $54, $4C, $00, $00, $00, $03, $00, $00, $00,
    $00, $CE, $ED, $BA, $C0, $00, $00, $00, $1A, $66, $63, $54, $4C, $00, $00, $00,
    $00, $00, $00, $00, $20, $00, $00, $00, $20, $00, $00, $00, $00, $00, $00, $00,
    $00, $00, $01, $00, $0A, $00, $00, $9A, $27, $23, $EA, $00, $00, $00, $35, $49,
    $44, $41, $54, $78, $9C, $ED, $CE, $B1, $11, $00, $20, $0C, $03, $31, $87, $A9,
    $D8, $BF, $62, $2B, $D8, $81, $14, $69, $A4, $DE, $E7, $AF, $9B, $9C, $34, $55,
    $B2, $7F, $B7, $AB, $7B, $DE, $25, $40, $80, $00, $01, $02, $04, $08, $18, $0F,
    $00, $00, $C6, $3D, $C8, $FB, $02, $22, $8F, $83, $A3, $C5, $00, $00, $00, $1A,
    $66, $63, $54, $4C, $00, $00, $00, $01, $00, $00, $00, $19, $00, $00, $00, $19,
    $00, $00, $00, $00, $00, $00, $00, $00, $00, $03, $00, $14, $00, $00, $3C, $7C,
    $72, $59, $00, $00, $00, $30, $66, $64, $41, $54, $00, $00, $00, $02, $78, $9C,
    $ED, $CD, $31, $11, $00, $00, $08, $C3, $C0, $80, $7F, $61, $B8, $02, $09, $0C,
    $5D, $93, $B9, $D7, $07, $33, $FB, $AA, $77, $B1, $4C, $8A, $74, $7A, $20, $22,
    $22, $22, $22, $22, $02, $1C, $2A, $4B, $01, $E9, $8E, $EE, $66, $76, $00, $00,
    $00, $1A, $66, $63, $54, $4C, $00, $00, $00, $03, $00, $00, $00, $18, $00, $00,
    $00, $18, $00, $00, $00, $08, $00, $00, $00, $08, $00, $01, $00, $05, $00, $00,
    $51, $FB, $CF, $05, $00, $00, $00, $2C, $66, $64, $41, $54, $00, $00, $00, $04,
    $78, $9C, $63, $60, $18, $05, $A3, $60, $14, $30, $12, $56, $F2, $FF, $04, $25,
    $16, $30, $51, $A2, $79, $D4, $82, $51, $0B, $46, $2D, $18, $B5, $60, $D4, $02,
    $7A, $59, $00, $00, $F2, $21, $01, $E7, $97, $54, $63, $55, $00, $00, $00, $00,
    $49, $45, $4E, $44, $AE, $42, $60, $82
  );

procedure TFloriaImageTest.TestGIFFormatAutoDetection();
var
  MS: TMemoryInputStream;
begin
  MS := TMemoryInputStream.Create('GIF89a');
  AssertEquals('DetectImageFormat detects GIF89a', Int32(fifGIF), Int32(DetectImageFormat(MS)));

  MS := TMemoryInputStream.Create('GIF87a');
  AssertEquals('DetectImageFormat detects GIF87a', Int32(fifGIF), Int32(DetectImageFormat(MS)));
end;

procedure TFloriaImageTest.TestGIFAnimationDecode();
var
  Anim: TFloriaAnimatedImage;
  FrameImg: TFloriaImage;
begin
  Anim := TFloriaAnimatedImage.CreateFromMemory(@TEST_ANIM_GIF[0], Length(TEST_ANIM_GIF));
  try
    AssertEquals('GIF Width', 32, Anim.Width);
    AssertEquals('GIF Height', 32, Anim.Height);
    AssertEquals('GIF FrameCount', 3, Anim.FrameCount());
    AssertTrue('GIF TotalDurationMs > 0', Anim.TotalDurationMs > 0);

    FrameImg := Anim.GetCompositedFrame(0);
    AssertNotNull('Composited frame 0 not nil', FrameImg);
    AssertEquals('Frame 0 width', 32, FrameImg.Width);
    AssertEquals('Frame 0 height', 32, FrameImg.Height);

    FrameImg := Anim.GetCompositedFrame(1);
    AssertNotNull('Composited frame 1 not nil', FrameImg);

    FrameImg := Anim.GetCompositedFrame(2);
    AssertNotNull('Composited frame 2 not nil', FrameImg);

    AssertEquals('Frame index at t=0', 0, Anim.GetFrameAtTime(0));
  finally
    Anim := nil;
  end;
end;

procedure TFloriaImageTest.TestAPNGAnimationDecode();
var
  Anim: TFloriaAnimatedImage;
  FrameImg: TFloriaImage;
begin
  Anim := TFloriaAnimatedImage.CreateFromMemory(@TEST_ANIM_PNG[0], Length(TEST_ANIM_PNG));
  try
    AssertEquals('APNG Width', 32, Anim.Width);
    AssertEquals('APNG Height', 32, Anim.Height);
    AssertEquals('APNG FrameCount', 3, Anim.FrameCount());
    AssertTrue('APNG TotalDurationMs > 0', Anim.TotalDurationMs > 0);

    FrameImg := Anim.GetCompositedFrame(0);
    AssertNotNull('Composited frame 0 not nil', FrameImg);
    AssertEquals('Frame 0 width', 32, FrameImg.Width);
    AssertEquals('Frame 0 height', 32, FrameImg.Height);

    FrameImg := Anim.GetCompositedFrame(1);
    AssertNotNull('Composited frame 1 not nil', FrameImg);

    FrameImg := Anim.GetCompositedFrame(2);
    AssertNotNull('Composited frame 2 not nil', FrameImg);
  finally
    Anim := nil;
  end;
end;

procedure TFloriaImageTest.TestStaticFallbackOnAnimatedGIF();
var
  Img: TFloriaImage;
begin
  Img := TFloriaImage.CreateFromMemory(@TEST_ANIM_GIF[0], Length(TEST_ANIM_GIF));
  try
    AssertEquals('Static fallback GIF width', 32, Img.Width);
    AssertEquals('Static fallback GIF height', 32, Img.Height);
    AssertNotNil('Static fallback pixel buffer', Img.PixelBuffer);
  finally
    Img := nil;
  end;
end;

procedure TFloriaImageTest.TestStaticFallbackOnAnimatedPNG();
var
  Img: TFloriaImage;
begin
  Img := TFloriaImage.CreateFromMemory(@TEST_ANIM_PNG[0], Length(TEST_ANIM_PNG));
  try
    AssertEquals('Static fallback PNG width', 32, Img.Width);
    AssertEquals('Static fallback PNG height', 32, Img.Height);
    AssertNotNil('Static fallback pixel buffer', Img.PixelBuffer);
  finally
    Img := nil;
  end;
end;

function BuildSyntheticPNG(const AW, AH: Int32; const ABitDepth, AColorType: Byte;
  const ARawScanlines, ATrnsData: TBytes): TBytes;
var
  OutStr: TMemoryOutputStream;
  Sig: array[0..7] of Byte;
  IHDR: array[0..12] of Byte;
  IDAT: TBytes;

  procedure WriteBE32(const AVal: UInt32);
  var
    B: array[0..3] of Byte;
  begin
    B[0] := Byte((AVal shr 24) and $FF);
    B[1] := Byte((AVal shr 16) and $FF);
    B[2] := Byte((AVal shr 8) and $FF);
    B[3] := Byte(AVal and $FF);
    OutStr.Write(@B[0], 4);
  end;

  procedure WritePNGChunk(const ATag: string; const AData: Pointer; const ALen: Int32);
  var
    TagB: array[0..3] of Byte;
    CRC: UInt32;
  begin
    WriteBE32(UInt32(ALen));
    TagB[0] := Byte(Ord(ATag[0]));
    TagB[1] := Byte(Ord(ATag[1]));
    TagB[2] := Byte(Ord(ATag[2]));
    TagB[3] := Byte(Ord(ATag[3]));
    OutStr.Write(@TagB[0], 4);
    CRC := UpdateCRC32(0, @TagB[0], 4);
    if (ALen > 0) and (AData <> nil) then
    begin
      OutStr.Write(AData, ALen);
      CRC := UpdateCRC32(CRC, AData, ALen);
    end;
    WriteBE32(CRC);
  end;

begin
  OutStr := TMemoryOutputStream.Create();
  try
    Sig[0] := $89; Sig[1] := $50; Sig[2] := $4E; Sig[3] := $47;
    Sig[4] := $0D; Sig[5] := $0A; Sig[6] := $1A; Sig[7] := $0A;
    OutStr.Write(@Sig[0], 8);

    IHDR[0] := Byte((AW shr 24) and $FF);
    IHDR[1] := Byte((AW shr 16) and $FF);
    IHDR[2] := Byte((AW shr 8) and $FF);
    IHDR[3] := Byte(AW and $FF);
    IHDR[4] := Byte((AH shr 24) and $FF);
    IHDR[5] := Byte((AH shr 16) and $FF);
    IHDR[6] := Byte((AH shr 8) and $FF);
    IHDR[7] := Byte(AH and $FF);
    IHDR[8] := ABitDepth;
    IHDR[9] := AColorType;
    IHDR[10] := 0;
    IHDR[11] := 0;
    IHDR[12] := 0;
    WritePNGChunk('IHDR', @IHDR[0], 13);

    if Length(ATrnsData) > 0 then
      WritePNGChunk('tRNS', @ATrnsData[0], Length(ATrnsData));

    IDAT := ZlibCompress(@ARawScanlines[0], Length(ARawScanlines));
    if Length(IDAT) > 0 then
      WritePNGChunk('IDAT', @IDAT[0], Length(IDAT));

    WritePNGChunk('IEND', nil, 0);

    SetLength(Result, OutStr.FSize);
    if OutStr.FSize > 0 then
      Move(PByte(OutStr.FBuf)^, Result[0], OutStr.FSize);
  finally
    OutStr := nil;
  end;
end;

procedure TFloriaImageTest.TestPNGSubByteGrayscaleAndTrns();
var
  Raw, Trns, Png: TBytes;
  Img: TFloriaImage;
  Pix: TBgraPixel;
begin
  // 1-bit grayscale: 4x1 pixels [0, 1, 0, 1] -> packed byte %01010000 = $50, tRNS = 1
  SetLength(Raw, 2);
  Raw[0] := 0;
  Raw[1] := $50;
  SetLength(Trns, 2);
  Trns[0] := 0; Trns[1] := 1;
  Png := BuildSyntheticPNG(4, 1, 1, 0, Raw, Trns);
  Img := TFloriaImage.CreateFromMemory(@Png[0], Length(Png));
  try
    AssertEquals('1-bit PNG width', 4, Img.Width);
    AssertEquals('1-bit PNG height', 1, Img.Height);
    Pix := Img.GetPixel(0, 0);
    AssertEquals('1-bit pixel 0 R', 0, Pix.R);
    AssertEquals('1-bit pixel 0 A', 255, Pix.A);
    Pix := Img.GetPixel(1, 0);
    AssertEquals('1-bit pixel 1 R', 255, Pix.R);
    AssertEquals('1-bit pixel 1 A (tRNS)', 0, Pix.A);
    Pix := Img.GetPixel(2, 0);
    AssertEquals('1-bit pixel 2 A', 255, Pix.A);
    Pix := Img.GetPixel(3, 0);
    AssertEquals('1-bit pixel 3 A (tRNS)', 0, Pix.A);
  finally
    Img := nil;
  end;

  // 2-bit grayscale: 4x1 pixels [0, 1, 2, 3] -> packed byte %00011011 = $1B, tRNS = 2
  SetLength(Raw, 2);
  Raw[0] := 0;
  Raw[1] := $1B;
  SetLength(Trns, 2);
  Trns[0] := 0; Trns[1] := 2;
  Png := BuildSyntheticPNG(4, 1, 2, 0, Raw, Trns);
  Img := TFloriaImage.CreateFromMemory(@Png[0], Length(Png));
  try
    AssertEquals('2-bit PNG width', 4, Img.Width);
    AssertEquals('2-bit pixel 0 R', 0, Img.GetPixel(0, 0).R);
    AssertEquals('2-bit pixel 0 A', 255, Img.GetPixel(0, 0).A);
    AssertEquals('2-bit pixel 1 R', 85, Img.GetPixel(1, 0).R);
    AssertEquals('2-bit pixel 1 A', 255, Img.GetPixel(1, 0).A);
    AssertEquals('2-bit pixel 2 A (tRNS)', 0, Img.GetPixel(2, 0).A);
    AssertEquals('2-bit pixel 3 R', 255, Img.GetPixel(3, 0).R);
    AssertEquals('2-bit pixel 3 A', 255, Img.GetPixel(3, 0).A);
  finally
    Img := nil;
  end;

  // 4-bit grayscale: 2x1 pixels [3, 15] -> packed byte $3F, tRNS = 3
  SetLength(Raw, 2);
  Raw[0] := 0;
  Raw[1] := $3F;
  SetLength(Trns, 2);
  Trns[0] := 0; Trns[1] := 3;
  Png := BuildSyntheticPNG(2, 1, 4, 0, Raw, Trns);
  Img := TFloriaImage.CreateFromMemory(@Png[0], Length(Png));
  try
    AssertEquals('4-bit PNG width', 2, Img.Width);
    AssertEquals('4-bit pixel 0 A (tRNS)', 0, Img.GetPixel(0, 0).A);
    AssertEquals('4-bit pixel 1 R', 255, Img.GetPixel(1, 0).R);
    AssertEquals('4-bit pixel 1 A', 255, Img.GetPixel(1, 0).A);
  finally
    Img := nil;
  end;
end;

procedure TFloriaImageTest.TestPNG16BitAndTrns();
var
  Raw, Trns, Png: TBytes;
  Img: TFloriaImage;
  Pix: TBgraPixel;
begin
  // 16-bit grayscale: 2x1 pixels [$1234, $1256], tRNS = $1234
  SetLength(Raw, 5);
  Raw[0] := 0;
  Raw[1] := $12; Raw[2] := $34;
  Raw[3] := $12; Raw[4] := $56;
  SetLength(Trns, 2);
  Trns[0] := $12; Trns[1] := $34;
  Png := BuildSyntheticPNG(2, 1, 16, 0, Raw, Trns);
  Img := TFloriaImage.CreateFromMemory(@Png[0], Length(Png));
  try
    AssertEquals('16-bit gray PNG width', 2, Img.Width);
    Pix := Img.GetPixel(0, 0);
    AssertEquals('16-bit gray pixel 0 R', $12, Pix.R);
    AssertEquals('16-bit gray pixel 0 A (tRNS exact 16-bit match)', 0, Pix.A);
    Pix := Img.GetPixel(1, 0);
    AssertEquals('16-bit gray pixel 1 R', $12, Pix.R);
    AssertEquals('16-bit gray pixel 1 A (different low byte)', 255, Pix.A);
  finally
    Img := nil;
  end;

  // 16-bit RGB: 2x1 pixels [($1122,$3344,$5566), ($1199,$3344,$5566)], tRNS = ($1122,$3344,$5566)
  SetLength(Raw, 13);
  Raw[0] := 0;
  Raw[1] := $11; Raw[2] := $22; Raw[3] := $33; Raw[4] := $44; Raw[5] := $55; Raw[6] := $66;
  Raw[7] := $11; Raw[8] := $99; Raw[9] := $33; Raw[10] := $44; Raw[11] := $55; Raw[12] := $66;
  SetLength(Trns, 6);
  Trns[0] := $11; Trns[1] := $22;
  Trns[2] := $33; Trns[3] := $44;
  Trns[4] := $55; Trns[5] := $66;
  Png := BuildSyntheticPNG(2, 1, 16, 2, Raw, Trns);
  Img := TFloriaImage.CreateFromMemory(@Png[0], Length(Png));
  try
    AssertEquals('16-bit RGB PNG width', 2, Img.Width);
    Pix := Img.GetPixel(0, 0);
    AssertEquals('16-bit RGB pixel 0 R', $11, Pix.R);
    AssertEquals('16-bit RGB pixel 0 G', $33, Pix.G);
    AssertEquals('16-bit RGB pixel 0 B', $55, Pix.B);
    AssertEquals('16-bit RGB pixel 0 A (tRNS)', 0, Pix.A);
    Pix := Img.GetPixel(1, 0);
    AssertEquals('16-bit RGB pixel 1 R', $11, Pix.R);
    AssertEquals('16-bit RGB pixel 1 A (different low byte)', 255, Pix.A);
  finally
    Img := nil;
  end;
end;

procedure TFloriaImageTest.TestPNGInvalidBitDepthRejected();
var
  Raw, Trns, Png: TBytes;
  Img: TFloriaImage;
begin
  SetLength(Raw, 2);
  Raw[0] := 0;
  Raw[1] := 0;
  SetLength(Trns, 0);
  Png := BuildSyntheticPNG(2, 1, 3, 0, Raw, Trns);
  Img := TFloriaImage.CreateFromMemory(@Png[0], Length(Png));
  try
    AssertEquals('Invalid bit depth 3 rejected (Width=0)', 0, Img.Width);
    AssertEquals('Invalid bit depth 3 rejected (Height=0)', 0, Img.Height);
  finally
    Img := nil;
  end;
end;

initialization
  RegisterTest(TFloriaImageTest);

end.
