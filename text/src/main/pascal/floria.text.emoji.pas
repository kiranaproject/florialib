unit Floria.Text.Emoji;

// Floria.Text.Emoji
// =================
// Full-color OpenType emoji rendering engine for Floria Toolkit and Florialib.
// Loads CBDT/CBLC PNG color bitmap strikes from Noto Color Emoji / system emoji
// fonts through the pure Object Pascal SFNT/PNG parsers, caches downscaled
// 32-bit BGRA images, and provides high-speed text measurement and rendering.


interface

uses
  SysUtils, Math, Generics.Collections, Streams,
  Floria.DynLib,
  Floria.Compression.BitStream,
  Floria.Blend,
  Floria.Image.Core,
  Floria.Image.PNG,
  Floria.Font.SFNT;

type
  { TEmojiCacheEntry }
  PEmojiCacheEntry = ^TEmojiCacheEntry;
  TEmojiCacheEntry = record
    CharCode: UInt32;
    TargetHeight: Int32;
    Image: TFloriaImage;
  end;

  { TFloriaEmojiEngine - Singleton manager for native color emoji rendering }
  TFloriaEmojiEngine = class
  private
    FFace         : TFloriaFontFace;
    FAvailable    : Boolean;
    FFontPath     : string;
    FCache        : TList<Pointer>;
    procedure InitEngine();
    function FindEmojiFontFile(): string;
    function RenderGlyphToImage(ACharCode: UInt32; ATargetHeight: Int32): TFloriaImage;
  public
    constructor Create();
    destructor Destroy(); override;

    function IsAvailable(): Boolean;
    function HasEmoji(ACharCode: UInt32): Boolean;
    function GetEmojiImage(ACharCode: UInt32; ATargetHeight: Int32): TFloriaImage;
    procedure ClearCache();

    property FontPath: string read FFontPath;
    property Available: Boolean read FAvailable;
  end;

function FloriaEmojiEngine(): TFloriaEmojiEngine;

implementation

var
  uEmojiEngine: TFloriaEmojiEngine = nil;

function FloriaEmojiEngine(): TFloriaEmojiEngine;
begin
  if uEmojiEngine = nil then
    uEmojiEngine := TFloriaEmojiEngine.Create();
  Result := uEmojiEngine;
end;

{ TFloriaEmojiEngine }

constructor TFloriaEmojiEngine.Create();
begin
  inherited Create();
  FFace := nil;
  FAvailable := False;
  FCache := TList<Pointer>.Create();
  InitEngine();
end;

destructor TFloriaEmojiEngine.Destroy();
begin
  ClearCache();
  FCache := nil;
  FFace := nil;
  inherited Destroy();
end;

procedure TFloriaEmojiEngine.ClearCache();
var
  i: Int32;
  entry: PEmojiCacheEntry;
begin
  if Assigned(FCache) then
  begin
    for i := 0 to FCache.Count - 1 do
    begin
      entry := PEmojiCacheEntry(FCache[i]);
      if Assigned(entry) then
      begin
        if Assigned(entry^.Image) then
          entry^.Image := nil;
        Dispose(entry);
      end;
    end;
    FCache.Clear();
  end;
end;

const
  StandardEmojiPaths: array[0..3] of string = (
    '/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf',
    '/usr/share/fonts/google-noto-color-emoji/NotoColorEmoji.ttf',
    '/usr/share/fonts/noto-color-emoji/NotoColorEmoji.ttf',
    '/usr/share/fonts/opentype/noto/NotoColorEmoji.otf'
  );

function TFloriaEmojiEngine.FindEmojiFontFile(): string;
{$IFDEF WINDOWS}
var
  winDir, localAppData, cand: string;
  i: Int32;
begin
  Result := '';
  winDir := GetEnvironmentVariable('WINDIR');
  if winDir = '' then winDir := GetEnvironmentVariable('SystemRoot');
  if winDir = '' then winDir := 'C:\Windows';

  cand := IncludeTrailingPathDelimiter(winDir) + 'Fonts\seguiemj.ttf';
  if FileExists(cand) then Exit(cand);

  localAppData := GetEnvironmentVariable('LOCALAPPDATA');
  if localAppData <> '' then
  begin
    cand := IncludeTrailingPathDelimiter(localAppData) + 'Microsoft\Windows\Fonts\seguiemj.ttf';
    if FileExists(cand) then Exit(cand);
  end;

  if DirectoryExists('Z:\usr\share\fonts') then
  begin
    for i := Low(StandardEmojiPaths) to High(StandardEmojiPaths) do
    begin
      cand := 'Z:' + StandardEmojiPaths[i];
      if FileExists(cand) then Exit(cand);
    end;
  end;
end;
{$ELSE}
var
  outPath: string;
  i: Int32;
begin
  Result := '';

  // 1. Check known Linux filesystem paths
  for i := Low(StandardEmojiPaths) to High(StandardEmojiPaths) do
  begin
    if FileExists(StandardEmojiPaths[i]) then
      Exit(StandardEmojiPaths[i]);
  end;

  // 2. Query fontconfig for Noto Color Emoji
  if RunCommand('fc-match', ['-f', '%{file}', 'Noto Color Emoji'], outPath) then
  begin
    outPath := Trim(outPath);
    if (outPath <> '') and FileExists(outPath) and (Pos('Emoji', outPath) >= 0) then
      Exit(outPath);
  end;

  // 3. Fallback fontconfig query for emoji category
  if RunCommand('fc-match', ['-f', '%{file}', ':family=emoji'], outPath) then
  begin
    outPath := Trim(outPath);
    if (outPath <> '') and FileExists(outPath) then
      Exit(outPath);
  end;
end;
{$ENDIF}

procedure TFloriaEmojiEngine.InitEngine();
var
  NewFace: TFloriaFontFace;
begin
  FFontPath := FindEmojiFontFile();
  if FFontPath = '' then Exit;

  NewFace := TFloriaFontFace.Create();
  if not NewFace.LoadFromFile(FFontPath, 0) then
  begin
    NewFace := nil;
    Exit;
  end;
  if not NewFace.HasColorBitmaps then
  begin
    NewFace := nil;
    Exit;
  end;
  FFace := NewFace;
  FAvailable := True;
end;

function TFloriaEmojiEngine.IsAvailable(): Boolean;
begin
  Result := FAvailable and (FFace <> nil);
end;

function TFloriaEmojiEngine.HasEmoji(ACharCode: UInt32): Boolean;
var
  glyphIdx: UInt32;
begin
  if not IsAvailable() then Exit(False);

  // Fast check: standard ASCII, Latin, Cyrillic, Greek, etc. are not emojis
  if ACharCode < $2000 then Exit(False);

  // Check known emoji ranges
  case ACharCode of
    $203C, $2049, $2122, $2139,
    $2194..$2199, $21A9..$21AA,
    $231A..$231B, $2328, $23CF,
    $23E9..$23F3, $23F8..$23FA,
    $24C2, $25AA..$25AB, $25FB..$25FE,
    $2600..$27BF, // Misc Symbols and Dingbats
    $2934..$2935, $2B05..$2B07, $2B1B..$2B1C,
    $2B50, $2B55, $3030, $303D, $3297, $3299,
    $1F000..$1FAFF: // Supplementary Multilingual Plane Emojis and Pictographs
    begin
      glyphIdx := FFace.GetGlyphIndex(ACharCode);
      Result := (glyphIdx > 0);
    end;
  else
    Result := False;
  end;
end;

function TFloriaEmojiEngine.RenderGlyphToImage(ACharCode: UInt32; ATargetHeight: Int32): TFloriaImage;
var
  glyphIdx: UInt32;
  bmpW, bmpH, bmpAdvance: Int32;
  pngData: TBytes;
  pngStr: string;
  pngStream: TMemoryInputStream;
  pngReader: TFloriaPNGReader;
  srcImg: TFloriaImage;
  srcW, srcH, srcPitch: Int32;
  srcBuf: PByte;
  dstW, dstH: Int32;
  dstImg: TFloriaImage;
  dstPixels: PByte;
  dstStride: Int32;
  dx, dy: Int32;
  dstPixel, pPixel: PBgraPixel;
  scaleX, scaleY: Float64;
  x0, x1, y0, y1: Float64;
  sx0, sx1, sy0, sy1: Int32;
  sx, sy: Int32;
  xWeight, yWeight, weight: Float64;
  sumB, sumG, sumR, sumA, totalWeight, invWeight: Float64;
  b, g, r, a: Int32;
  // Bilinear variables for upscaling fallback
  srcX_fp, srcY_fp: Int64;
  invFx, invFy, fx, fy: Int32;
  row0, row1: PByte;
  p00, p10, p01, p11: PBgraPixel;
  w00, w10, w01, w11: Int32;
begin
  Result := nil;
  if not IsAvailable() then Exit;
  if ATargetHeight < 8 then ATargetHeight := 8;
  if ATargetHeight > 256 then ATargetHeight := 256;

  glyphIdx := FFace.GetGlyphIndex(ACharCode);
  if glyphIdx = 0 then Exit;
  if not FFace.GetColorBitmapPng(glyphIdx, bmpW, bmpH, bmpAdvance, pngData, ATargetHeight) then Exit;
  if Length(pngData) <= 0 then Exit;

  SetLength(pngStr, Length(pngData));
  Move(pngData[0], PByte(PChar(pngStr))^, Length(pngData));

  pngStream := TMemoryInputStream.Create(pngStr);
  pngReader := TFloriaPNGReader.Create();
  srcImg := TFloriaImage.Create();
  try
    pngReader.ReadImage(pngStream, srcImg);
  except
    srcImg := nil;
    pngReader := nil;
    pngStream := nil;
    Exit;
  end;
  pngReader := nil;
  pngStream := nil;

  // Decode PNG stores straight-alpha BGRA; premultiply before area-averaging
  // because dstImg is marked premultiplied for blending.
  srcImg.PremultiplyAlpha();

  srcW := srcImg.Width;
  srcH := srcImg.Height;
  srcPitch := srcImg.Stride;
  srcBuf := PByte(srcImg.PixelBuffer);

  if (srcW <= 0) or (srcH <= 0) or (srcBuf = nil) then
  begin
    srcImg := nil;
    Exit;
  end;

  dstH := ATargetHeight;
  dstW := Round(Float64(srcW) * dstH / Float64(srcH));
  if dstW < 8 then dstW := 8;

  dstImg := TFloriaImage.Create(dstW, dstH, fpfBGRA32);
  dstImg.IsPremultiplied := True;
  dstPixels := PByte(dstImg.PixelBuffer);
  dstStride := dstImg.Stride;

  if (dstW <= srcW) and (dstH <= srcH) then
  begin
    // Area-Averaging Box Integration: Integrates 100% of the native high-res glyph pixels
    // for continuous subpixel anti-aliased curves and smooth alpha transitions
    scaleX := Float64(srcW) / Float64(dstW);
    scaleY := Float64(srcH) / Float64(dstH);

    for dy := 0 to dstH - 1 do
    begin
      y0 := dy * scaleY;
      y1 := (dy + 1) * scaleY;
      sy0 := Floor(y0);
      sy1 := Ceil(y1) - 1;
      if sy0 < 0 then sy0 := 0;
      if sy1 >= srcH then sy1 := srcH - 1;

      for dx := 0 to dstW - 1 do
      begin
        x0 := dx * scaleX;
        x1 := (dx + 1) * scaleX;
        sx0 := Floor(x0);
        sx1 := Ceil(x1) - 1;
        if sx0 < 0 then sx0 := 0;
        if sx1 >= srcW then sx1 := srcW - 1;

        sumB := 0.0;
        sumG := 0.0;
        sumR := 0.0;
        sumA := 0.0;
        totalWeight := 0.0;

        for sy := sy0 to sy1 do
        begin
          yWeight := Min(Float64(sy + 1), y1) - Max(Float64(sy), y0);
          if yWeight <= 0.0 then Continue;

          for sx := sx0 to sx1 do
          begin
            xWeight := Min(Float64(sx + 1), x1) - Max(Float64(sx), x0);
            if xWeight <= 0.0 then Continue;

            weight := xWeight * yWeight;
            pPixel := PBgraPixel(srcBuf + (sy * srcPitch) + (sx * 4));

            sumB := sumB + Float64(pPixel^.B) * weight;
            sumG := sumG + Float64(pPixel^.G) * weight;
            sumR := sumR + Float64(pPixel^.R) * weight;
            sumA := sumA + Float64(pPixel^.A) * weight;
            totalWeight := totalWeight + weight;
          end;
        end;

        dstPixel := PBgraPixel(dstPixels + (dy * dstStride) + (dx * 4));
        if totalWeight > 0.0001 then
        begin
          invWeight := 1.0 / totalWeight;
          b := Round(sumB * invWeight);
          g := Round(sumG * invWeight);
          r := Round(sumR * invWeight);
          a := Round(sumA * invWeight);

          if b > 255 then b := 255 else if b < 0 then b := 0;
          if g > 255 then g := 255 else if g < 0 then g := 0;
          if r > 255 then r := 255 else if r < 0 then r := 0;
          if a > 255 then a := 255 else if a < 0 then a := 0;

          dstPixel^.B := Byte(b);
          dstPixel^.G := Byte(g);
          dstPixel^.R := Byte(r);
          dstPixel^.A := Byte(a);
        end
        else
        begin
          dstPixel^.B := 0;
          dstPixel^.G := 0;
          dstPixel^.R := 0;
          dstPixel^.A := 0;
        end;
      end;
    end;
  end
  else
  begin
    // Bilinear interpolation fallback for magnification (dstW > srcW or dstH > srcH)
    for dy := 0 to dstH - 1 do
    begin
      srcY_fp := (Int64(dy) * srcH shl 16) div dstH;
      sy0 := srcY_fp shr 16;
      if sy0 >= srcH then sy0 := srcH - 1;
      sy1 := sy0 + 1;
      if sy1 >= srcH then sy1 := srcH - 1;

      fy := (srcY_fp shr 8) and $FF;
      invFy := 255 - fy;

      row0 := srcBuf + (sy0 * srcPitch);
      row1 := srcBuf + (sy1 * srcPitch);

      for dx := 0 to dstW - 1 do
      begin
        srcX_fp := (Int64(dx) * srcW shl 16) div dstW;
        sx0 := srcX_fp shr 16;
        if sx0 >= srcW then sx0 := srcW - 1;
        sx1 := sx0 + 1;
        if sx1 >= srcW then sx1 := srcW - 1;

        fx := (srcX_fp shr 8) and $FF;
        invFx := 255 - fx;

        p00 := PBgraPixel(row0 + sx0 * 4);
        p10 := PBgraPixel(row0 + sx1 * 4);
        p01 := PBgraPixel(row1 + sx0 * 4);
        p11 := PBgraPixel(row1 + sx1 * 4);

        w00 := (invFx * invFy) shr 8;
        w10 := (fx * invFy) shr 8;
        w01 := (invFx * fy) shr 8;
        w11 := (fx * fy) shr 8;

        b := (p00^.B * w00 + p10^.B * w10 + p01^.B * w01 + p11^.B * w11 + 128) shr 8;
        g := (p00^.G * w00 + p10^.G * w10 + p01^.G * w01 + p11^.G * w11 + 128) shr 8;
        r := (p00^.R * w00 + p10^.R * w10 + p01^.R * w01 + p11^.R * w11 + 128) shr 8;
        a := (p00^.A * w00 + p10^.A * w10 + p01^.A * w01 + p11^.A * w11 + 128) shr 8;

        if b > 255 then b := 255;
        if g > 255 then g := 255;
        if r > 255 then r := 255;
        if a > 255 then a := 255;

        dstPixel := PBgraPixel(dstPixels + (dy * dstStride) + (dx * 4));
        dstPixel^.B := Byte(b);
        dstPixel^.G := Byte(g);
        dstPixel^.R := Byte(r);
        dstPixel^.A := Byte(a);
      end;
    end;
  end;

  Result := dstImg;
  srcImg := nil;
end;

function TFloriaEmojiEngine.GetEmojiImage(ACharCode: UInt32; ATargetHeight: Int32): TFloriaImage;
var
  i: Int32;
  entry: PEmojiCacheEntry;
  newImg: TFloriaImage;
begin
  Result := nil;
  if not HasEmoji(ACharCode) then Exit;
  if ATargetHeight < 8 then ATargetHeight := 8;

  // Search cache
  for i := 0 to FCache.Count - 1 do
  begin
    entry := PEmojiCacheEntry(FCache[i]);
    if (entry^.CharCode = ACharCode) and (entry^.TargetHeight = ATargetHeight) then
      Exit(entry^.Image);
  end;

  // Render and cache
  newImg := RenderGlyphToImage(ACharCode, ATargetHeight);
  if Assigned(newImg) then
  begin
    New(entry);
    entry^.CharCode := ACharCode;
    entry^.TargetHeight := ATargetHeight;
    entry^.Image := newImg;
    FCache.Add(entry);
    Result := newImg;
  end;
end;

initialization

finalization
  uEmojiEngine := nil;

end.
