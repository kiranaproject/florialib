unit Floria.Image.Core;

// Floria.Image.Core
// =================
// Core raster image model, pixel definitions, and extensible codec registry.
// Pure Object Pascal, zero dependencies on FCL-Image (FPImage).
//
// Pixel buffer is natively 32-bit BGRA (little-endian: B, G, R, A) for zero-copy
// compatibility with XCB Render, Cairo, and AggPas pixfmt_bgra32.

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}

interface

uses
  Classes, SysUtils;

type
  // 32-bit BGRA pixel (native XCB / compositor visual format in little-endian)
  TBgraPixel = packed record
    B : Byte;
    G : Byte;
    R : Byte;
    A : Byte;
    class function Create(const AR, AG, AB: Byte; const AA: Byte = 255): TBgraPixel; static;
  end;
  PBgraPixel = ^TBgraPixel;

  // 32-bit RGBA pixel
  TRgbaPixel = packed record
    R : Byte;
    G : Byte;
    B : Byte;
    A : Byte;
    class function Create(const AR, AG, AB: Byte; const AA: Byte = 255): TRgbaPixel; static;
  end;
  PRgbaPixel = ^TRgbaPixel;

  // Pixel format enumeration
  TFloriaPixelFormat = (
    fpfBGRA32,
    fpfRGBA32,
    fpfBGR24,
    fpfRGB24,
    fpfGray8
  );

  // Image file format enumeration
  TFloriaImageFormat = (
    fifUnknown,
    fifBMP,
    fifPNG,
    fifJPEG,
    fifWebP,
    fifGIF
  );

  // Multi-frame animation frame disposal methods
  TFloriaDisposalMethod = (
    fdmNone = 0,             // Unspecified / do not dispose
    fdmDoNotDispose = 1,     // Leave frame as is on canvas
    fdmRestoreBackground = 2,// Restore frame area to transparent / background
    fdmRestorePrevious = 3   // Restore frame area to previous state
  );

  // Forward declarations
  TFloriaImage = class;
  TFloriaAnimatedImage = class;

  // Single animation frame description
  TFloriaFrame = record
    Image: TFloriaImage;
    DelayMs: Cardinal;
    OffsetX: Integer;
    OffsetY: Integer;
    Disposal: TFloriaDisposalMethod;
    BlendOver: Boolean; // True = source-over (Porter-Duff), False = source-copy
  end;
  PFloriaFrame = ^TFloriaFrame;

  // Base image reader codec class
  TFloriaImageReader = class
  public
    class function CanRead(AStream: TStream): Boolean; virtual; abstract;
    class function Format(): TFloriaImageFormat; virtual;
    procedure ReadImage(AStream: TStream; AImage: TFloriaImage); virtual; abstract;
  end;
  TFloriaImageReaderClass = class of TFloriaImageReader;

  // Base animated image reader codec class
  TFloriaAnimatedReader = class(TFloriaImageReader)
  public
    class function CanReadAnimation(AStream: TStream): Boolean; virtual;
    procedure ReadAnimation(AStream: TStream; AAnim: TFloriaAnimatedImage); virtual; abstract;
  end;
  TFloriaAnimatedReaderClass = class of TFloriaAnimatedReader;

  // Base image writer codec class
  TFloriaImageWriter = class
  public
    constructor Create(); virtual;
    class function Format(): TFloriaImageFormat; virtual;
    procedure WriteImage(AStream: TStream; AImage: TFloriaImage); virtual; abstract;
  end;
  TFloriaImageWriterClass = class of TFloriaImageWriter;

  // TFloriaAnimatedImage
  // Multi-frame animation container with precomposed frame caching and temporal sampling
  TFloriaAnimatedImage = class
  private
    FWidth: Integer;
    FHeight: Integer;
    FLoopCount: Cardinal; // 0 = infinite loop
    FTotalDurationMs: Cardinal;
    FFrames: array of TFloriaFrame;
    FCompositedFrames: array of TFloriaImage;
    procedure ClearFrames();
    procedure ClearComposited();
  public
    constructor Create();
    constructor CreateFromFile(const AFileName: string);
    constructor CreateFromStream(AStream: TStream);
    constructor CreateFromMemory(const AData: Pointer; const ASize: Integer);
    destructor Destroy(); override;

    procedure AddFrame(AImage: TFloriaImage; const ADelayMs: Cardinal;
                       const AOffsetX: Integer = 0; const AOffsetY: Integer = 0;
                       const ADisposal: TFloriaDisposalMethod = fdmDoNotDispose;
                       const ABlendOver: Boolean = False);
    procedure Clear();
    function FrameCount(): Integer;
    function GetFrame(const AIndex: Integer): TFloriaFrame;
    function GetFrameDelay(const AIndex: Integer): Cardinal;
    function GetFrameAtTime(const ATimeMs: Cardinal): Integer;
    function GetCompositedFrame(const AIndex: Integer): TFloriaImage;
    procedure PrecomposeAllFrames();

    procedure LoadFromFile(const AFileName: string);
    procedure LoadFromStream(AStream: TStream);
    procedure LoadFromMemory(const AData: Pointer; const ASize: Integer);

    property Width: Integer read FWidth write FWidth;
    property Height: Integer read FHeight write FHeight;
    property LoopCount: Cardinal read FLoopCount write FLoopCount;
    property TotalDurationMs: Cardinal read FTotalDurationMs;
  end;

  // TFloriaImage
  // 2D raster image buffer with scanline memory management
  TFloriaImage = class
  private
    FWidth       : Integer;
    FHeight      : Integer;
    FStride      : Integer;
    FPixelBuffer : Pointer;
    FPixelFormat : TFloriaPixelFormat;
    FIsPremultiplied: Boolean;
    FTextureID   : Cardinal;
    FTextureDirty: Boolean;

    function GetPixel(const X, Y: Integer): TBgraPixel;
    procedure SetPixel(const X, Y: Integer; const AValue: TBgraPixel);
    function GetScanline(const Y: Integer): Pointer;
  public
    constructor Create();
    constructor Create(const AWidth, AHeight: Integer; const AFormat: TFloriaPixelFormat = fpfBGRA32);
    constructor CreateFromFile(const AFileName: string);
    constructor CreateFromStream(AStream: TStream);
    constructor CreateFromMemory(const AData: Pointer; const ASize: Integer);
    constructor CreateFromRGBA(const AData: Pointer; const AWidth, AHeight: Integer);
    constructor CreateFromBGRA(const AData: Pointer; const AWidth, AHeight: Integer);
    destructor Destroy(); override;

    procedure Allocate(const AWidth, AHeight: Integer; const AFormat: TFloriaPixelFormat = fpfBGRA32);
    procedure Clear(const R, G, B: Byte; const A: Byte = 255);
    // Fills one rectangle, clamped to the image bounds. Clear() always covers the
    // whole image and ignores any canvas clip, which makes it unusable for a
    // partially-recomposed scene: everything outside the region must keep its
    // previous pixels.
    procedure ClearRect(const AX, AY, AWidth, AHeight: Integer;
                        const R, G, B: Byte; const A: Byte = 255);
    function Clone(): TFloriaImage;
    function CreateScaled(const NewW, NewH: Integer; const ABilinear: Boolean = True): TFloriaImage;
    procedure CopyFrom(ASource: TFloriaImage; const SrcX, SrcY, DstX, DstY, W, H: Integer);
    procedure CopyMasked(ASource: TFloriaImage; const SrcX, SrcY, DstX, DstY, W, H: Integer);
    procedure BlendFrom(ASource: TFloriaImage; const SrcX, SrcY, DstX, DstY, W, H: Integer);
    procedure PremultiplyAlpha();
    procedure DemultiplyAlpha();
    procedure InvalidateTexture();

    procedure LoadFromFile(const AFileName: string);
    procedure LoadFromStream(AStream: TStream);
    procedure LoadFromMemory(const AData: Pointer; const ASize: Integer);
    procedure SaveToFile(const AFileName: string; const AFormat: TFloriaImageFormat = fifUnknown);
    procedure SaveToStream(AStream: TStream; const AFormat: TFloriaImageFormat);

    property Width       : Integer            read FWidth;
    property Height      : Integer            read FHeight;
    property Stride      : Integer            read FStride;
    property PixelBuffer : Pointer            read FPixelBuffer;
    property Data        : Pointer            read FPixelBuffer;
    property PixelFormat : TFloriaPixelFormat read FPixelFormat;
    property IsPremultiplied: Boolean         read FIsPremultiplied write FIsPremultiplied;
    property TextureID   : Cardinal           read FTextureID write FTextureID;
    property TextureDirty: Boolean            read FTextureDirty write FTextureDirty;
    property Pixels[const X, Y: Integer]: TBgraPixel read GetPixel write SetPixel;
    property Scanline[const Y: Integer]: Pointer     read GetScanline;
  end;

  // Lightweight non-owning view over a 32-bit BGRA scanline surface
  PFloriaRasterBuffer = ^TFloriaRasterBuffer;
  TFloriaRasterBuffer = record
    Data   : Pointer;
    Width  : Integer;
    Height : Integer;
    Stride : Integer; // Bytes per row
    function IsValid(): Boolean; inline;
    function Scanline(const Y: Integer): Pointer; inline;
    procedure Attach(AData: Pointer; const AWidth, AHeight, AStride: Integer);
    procedure AttachImage(AImage: TFloriaImage);
  end;

// Global codec registration and detection routines
procedure RegisterImageReader(const AReaderClass: TFloriaImageReaderClass);
procedure RegisterAnimatedReader(const AReaderClass: TFloriaAnimatedReaderClass);
procedure RegisterImageWriter(const AFormat: TFloriaImageFormat; const AWriterClass: TFloriaImageWriterClass);
function DetectImageFormat(AStream: TStream): TFloriaImageFormat;
function DetectAnimationFormat(AStream: TStream): TFloriaImageFormat;

implementation

uses
  Floria.GL;

type
  TReaderRegistry = array of TFloriaImageReaderClass;
  TAnimReaderRegistry = array of TFloriaAnimatedReaderClass;
  TWriterRegistry = array[TFloriaImageFormat] of TFloriaImageWriterClass;

var
  // Codec units self-register in their initialization sections. Do not reset
  // these registries in this unit's initialization: unit initialization order
  // is not guaranteed, and a reset could erase codec registrations that ran
  // before Floria.Image.Core initialized.
  GReaders: TReaderRegistry;
  GAnimReaders: TAnimReaderRegistry;
  GWriters: TWriterRegistry;

procedure RegisterImageReader(const AReaderClass: TFloriaImageReaderClass);
var
  Len: Integer;
begin
  if AReaderClass = nil then Exit;
  Len := Length(GReaders);
  SetLength(GReaders, Len + 1);
  GReaders[Len] := AReaderClass;
end;

procedure RegisterAnimatedReader(const AReaderClass: TFloriaAnimatedReaderClass);
var
  Len: Integer;
begin
  if AReaderClass = nil then Exit;
  Len := Length(GAnimReaders);
  SetLength(GAnimReaders, Len + 1);
  GAnimReaders[Len] := AReaderClass;
  // Also register as standard reader for static loading fallback
  RegisterImageReader(AReaderClass);
end;

procedure RegisterImageWriter(const AFormat: TFloriaImageFormat; const AWriterClass: TFloriaImageWriterClass);
begin
  GWriters[AFormat] := AWriterClass;
end;

function DetectImageFormat(AStream: TStream): TFloriaImageFormat;
var
  I: Integer;
  OldPos: Int64;
begin
  Result := fifUnknown;
  if not Assigned(AStream) or (AStream.Size <= 0) then Exit;

  OldPos := AStream.Position;
  try
    for I := 0 to Length(GReaders) - 1 do
    begin
      AStream.Position := OldPos;
      if GReaders[I].CanRead(AStream) then
      begin
        Result := GReaders[I].Format();
        Exit;
      end;
    end;
  finally
    AStream.Position := OldPos;
  end;
end;

function DetectAnimationFormat(AStream: TStream): TFloriaImageFormat;
var
  I: Integer;
  OldPos: Int64;
begin
  Result := fifUnknown;
  if not Assigned(AStream) or (AStream.Size <= 0) then Exit;

  OldPos := AStream.Position;
  try
    for I := 0 to Length(GAnimReaders) - 1 do
    begin
      AStream.Position := OldPos;
      if GAnimReaders[I].CanReadAnimation(AStream) then
      begin
        Result := GAnimReaders[I].Format();
        Exit;
      end;
    end;
  finally
    AStream.Position := OldPos;
  end;
end;

class function TFloriaAnimatedReader.CanReadAnimation(AStream: TStream): Boolean;
begin
  Result := CanRead(AStream);
end;

// ============================================================================
// TBgraPixel
// ============================================================================

class function TBgraPixel.Create(const AR, AG, AB: Byte; const AA: Byte = 255): TBgraPixel;
begin
  Result.B := AB;
  Result.G := AG;
  Result.R := AR;
  Result.A := AA;
end;

// ============================================================================
// TRgbaPixel
// ============================================================================

class function TRgbaPixel.Create(const AR, AG, AB: Byte; const AA: Byte = 255): TRgbaPixel;
begin
  Result.R := AR;
  Result.G := AG;
  Result.B := AB;
  Result.A := AA;
end;

// ============================================================================
// TFloriaImageReader / TFloriaImageWriter
// ============================================================================

class function TFloriaImageReader.Format(): TFloriaImageFormat;
begin
  Result := fifUnknown;
end;

constructor TFloriaImageWriter.Create();
begin
  inherited Create();
end;

class function TFloriaImageWriter.Format(): TFloriaImageFormat;
begin
  Result := fifUnknown;
end;

// ============================================================================
// TFloriaImage
// ============================================================================

constructor TFloriaImage.Create();
begin
  inherited Create();
  FWidth := 0;
  FHeight := 0;
  FStride := 0;
  FPixelBuffer := nil;
  FPixelFormat := fpfBGRA32;
  FIsPremultiplied := False;
  FTextureID := 0;
  FTextureDirty := True;
end;

constructor TFloriaImage.Create(const AWidth, AHeight: Integer; const AFormat: TFloriaPixelFormat = fpfBGRA32);
begin
  inherited Create();
  Allocate(AWidth, AHeight, AFormat);
  Clear(0, 0, 0, 0);
end;

constructor TFloriaImage.CreateFromFile(const AFileName: string);
begin
  inherited Create();
  LoadFromFile(AFileName);
end;

constructor TFloriaImage.CreateFromStream(AStream: TStream);
begin
  inherited Create();
  LoadFromStream(AStream);
end;

constructor TFloriaImage.CreateFromMemory(const AData: Pointer; const ASize: Integer);
begin
  inherited Create();
  LoadFromMemory(AData, ASize);
end;

constructor TFloriaImage.CreateFromRGBA(const AData: Pointer; const AWidth, AHeight: Integer);
var
  src, dst: PByte;
  i, count: Integer;
begin
  inherited Create();
  Allocate(AWidth, AHeight, fpfBGRA32);
  if (FPixelBuffer = nil) or (AData = nil) then Exit;

  src := PByte(AData);
  dst := PByte(FPixelBuffer);
  count := AWidth * AHeight;
  for i := 0 to count - 1 do
  begin
    dst[0] := src[2]; // B <- B(2)
    dst[1] := src[1]; // G <- G(1)
    dst[2] := src[0]; // R <- R(0)
    dst[3] := src[3]; // A <- A(3)
    Inc(src, 4);
    Inc(dst, 4);
  end;
end;

constructor TFloriaImage.CreateFromBGRA(const AData: Pointer; const AWidth, AHeight: Integer);
begin
  inherited Create();
  Allocate(AWidth, AHeight, fpfBGRA32);
  if (FPixelBuffer = nil) or (AData = nil) then Exit;
  Move(AData^, FPixelBuffer^, FHeight * FStride);
end;

destructor TFloriaImage.Destroy();
var
  gl: TGLEngine;
begin
  if FTextureID <> 0 then
  begin
    gl := FloriaGL();
    if gl.Available and Assigned(gl.DeleteTextures) then
      gl.DeleteTextures(1, @FTextureID);
    FTextureID := 0;
  end;
  if Assigned(FPixelBuffer) then
  begin
    FreeMem(FPixelBuffer);
    FPixelBuffer := nil;
  end;
  inherited Destroy();
end;

procedure TFloriaImage.Allocate(const AWidth, AHeight: Integer; const AFormat: TFloriaPixelFormat = fpfBGRA32);
var
  TotalBytes: Int64;
  gl: TGLEngine;
begin
  if FTextureID <> 0 then
  begin
    gl := FloriaGL();
    if gl.Available and Assigned(gl.DeleteTextures) then
      gl.DeleteTextures(1, @FTextureID);
    FTextureID := 0;
  end;
  FTextureDirty := True;

  if Assigned(FPixelBuffer) then
  begin
    FreeMem(FPixelBuffer);
    FPixelBuffer := nil;
  end;

  FWidth := AWidth;
  FHeight := AHeight;
  if FWidth < 0 then FWidth := 0;
  if FHeight < 0 then FHeight := 0;
  FPixelFormat := AFormat;
  FIsPremultiplied := False;

  case FPixelFormat of
    fpfBGRA32, fpfRGBA32:
      FStride := FWidth * 4;
    fpfBGR24, fpfRGB24:
      FStride := ((FWidth * 3 + 3) div 4) * 4; // 4-byte aligned
    fpfGray8:
      FStride := ((FWidth + 3) div 4) * 4;
  end;

  if (FWidth > 0) and (FHeight > 0) then
  begin
    TotalBytes := Int64(FHeight) * Int64(FStride);
    GetMem(FPixelBuffer, TotalBytes);
    FillChar(FPixelBuffer^, TotalBytes, 0);
  end
  else
  begin
    FStride := 0;
    FPixelBuffer := nil;
  end;
end;

function TFloriaRasterBuffer.IsValid(): Boolean;
begin
  Result := (Data <> nil) and (Width > 0) and (Height > 0) and (Stride >= Width * 4);
end;

function TFloriaRasterBuffer.Scanline(const Y: Integer): Pointer;
begin
  if (Data <> nil) and (Y >= 0) and (Y < Height) then
    Result := PByte(Data) + (PtrInt(Y) * PtrInt(Stride))
  else
    Result := nil;
end;

procedure TFloriaRasterBuffer.Attach(AData: Pointer; const AWidth, AHeight, AStride: Integer);
begin
  Data := AData;
  Width := AWidth;
  Height := AHeight;
  if AStride > 0 then
    Stride := AStride
  else if AWidth > 0 then
    Stride := AWidth * 4
  else
    Stride := 0;
end;

procedure TFloriaRasterBuffer.AttachImage(AImage: TFloriaImage);
begin
  if Assigned(AImage) then
    Attach(AImage.PixelBuffer, AImage.Width, AImage.Height, AImage.Stride)
  else
    Attach(nil, 0, 0, 0);
end;

procedure TFloriaImage.InvalidateTexture();
begin
  FTextureDirty := True;
end;

procedure TFloriaImage.ClearRect(const AX, AY, AWidth, AHeight: Integer;
                                 const R, G, B: Byte; const A: Byte = 255);
var
  x, y: Integer;
  x0, y0, x1, y1: Integer;
  row: PBgraPixel;
  val: TBgraPixel;
begin
  if (FPixelBuffer = nil) or (FWidth <= 0) or (FHeight <= 0) then Exit;

  x0 := AX;
  y0 := AY;
  x1 := AX + AWidth;
  y1 := AY + AHeight;

  if x0 < 0 then x0 := 0;
  if y0 < 0 then y0 := 0;
  if x1 > FWidth then x1 := FWidth;
  if y1 > FHeight then y1 := FHeight;
  if (x1 <= x0) or (y1 <= y0) then Exit;

  if FPixelFormat = fpfBGRA32 then
  begin
    val := TBgraPixel.Create(R, G, B, A);
    for y := y0 to y1 - 1 do
    begin
      row := PBgraPixel(Scanline[y]);
      for x := x0 to x1 - 1 do
        row[x] := val;
    end;
  end
  else
  begin
    for y := y0 to y1 - 1 do
      FillChar(PByte(Scanline[y])[x0 * 4], (x1 - x0) * 4, 0);
  end;
  FTextureDirty := True;
end;

procedure TFloriaImage.Clear(const R, G, B: Byte; const A: Byte = 255);
var
  P: PBgraPixel;
  TotalPixels, I: Integer;
  Val: TBgraPixel;
begin
  if (FPixelBuffer = nil) or (FWidth <= 0) or (FHeight <= 0) then Exit;

  if FPixelFormat = fpfBGRA32 then
  begin
    Val := TBgraPixel.Create(R, G, B, A);
    P := PBgraPixel(FPixelBuffer);
    TotalPixels := FWidth * FHeight;
    for I := 0 to TotalPixels - 1 do
    begin
      P^ := Val;
      Inc(P);
    end;
  end
  else
    FillChar(FPixelBuffer^, FHeight * FStride, 0);
  FTextureDirty := True;
end;

function TFloriaImage.GetPixel(const X, Y: Integer): TBgraPixel;
var
  Row: PByte;
  P: PBgraPixel;
begin
  if (FPixelBuffer = nil) or (X < 0) or (X >= FWidth) or (Y < 0) or (Y >= FHeight) then
  begin
    Result.B := 0; Result.G := 0; Result.R := 0; Result.A := 0;
    Exit;
  end;

  Row := PByte(FPixelBuffer) + Y * FStride;
  P := PBgraPixel(Row + X * 4);
  Result := P^;
end;

procedure TFloriaImage.SetPixel(const X, Y: Integer; const AValue: TBgraPixel);
var
  Row: PByte;
  P: PBgraPixel;
begin
  if (FPixelBuffer = nil) or (X < 0) or (X >= FWidth) or (Y < 0) or (Y >= FHeight) then Exit;

  Row := PByte(FPixelBuffer) + Y * FStride;
  P := PBgraPixel(Row + X * 4);
  P^ := AValue;
  FTextureDirty := True;
end;

function TFloriaImage.GetScanline(const Y: Integer): Pointer;
begin
  if (FPixelBuffer = nil) or (Y < 0) or (Y >= FHeight) then
    Result := nil
  else
    Result := PByte(FPixelBuffer) + Y * FStride;
end;

function TFloriaImage.Clone(): TFloriaImage;
begin
  Result := TFloriaImage.Create(FWidth, FHeight, FPixelFormat);
  if (FPixelBuffer <> nil) and (Result.PixelBuffer <> nil) then
    Move(FPixelBuffer^, Result.PixelBuffer^, FHeight * FStride);
  Result.IsPremultiplied := FIsPremultiplied;
end;

function Downsample2x(ASrc: TFloriaImage; ADownX, ADownY: Boolean): TFloriaImage;
var
  w, h, nw, nh, y, x: Integer;
  srcPixels, dstPixels: PByte;
  srcStride, dstStride: Integer;
  p00, p10, p01, p11, dstP: PByte;
  a00, a10, a01, a11, totalA, halfA: Integer;
  isPremul: Boolean;
begin
  w := ASrc.Width;
  h := ASrc.Height;
  if ADownX then nw := w div 2 else nw := w;
  if ADownY then nh := h div 2 else nh := h;
  if nw < 1 then nw := 1;
  if nh < 1 then nh := 1;

  Result := TFloriaImage.Create(nw, nh, ASrc.PixelFormat);
  Result.IsPremultiplied := ASrc.IsPremultiplied;
  if (Result.PixelBuffer = nil) or (ASrc.PixelBuffer = nil) then Exit;

  srcPixels := PByte(ASrc.PixelBuffer);
  dstPixels := PByte(Result.PixelBuffer);
  srcStride := ASrc.Stride;
  dstStride := Result.Stride;
  isPremul := ASrc.IsPremultiplied;

  if ADownX and ADownY then
  begin
    for y := 0 to nh - 1 do
    begin
      dstP := dstPixels + y * dstStride;
      for x := 0 to nw - 1 do
      begin
        p00 := srcPixels + (y * 2) * srcStride + (x * 2) * 4;
        p10 := srcPixels + (y * 2) * srcStride + (x * 2 + 1) * 4;
        p01 := srcPixels + (y * 2 + 1) * srcStride + (x * 2) * 4;
        p11 := srcPixels + (y * 2 + 1) * srcStride + (x * 2 + 1) * 4;

        a00 := p00[3]; a10 := p10[3]; a01 := p01[3]; a11 := p11[3];
        totalA := a00 + a10 + a01 + a11;

        if totalA = 0 then
        begin
          dstP[0] := 0; dstP[1] := 0; dstP[2] := 0; dstP[3] := 0;
        end
        else if isPremul then
        begin
          dstP[0] := (p00[0] + p10[0] + p01[0] + p11[0] + 2) div 4;
          dstP[1] := (p00[1] + p10[1] + p01[1] + p11[1] + 2) div 4;
          dstP[2] := (p00[2] + p10[2] + p01[2] + p11[2] + 2) div 4;
          dstP[3] := (totalA + 2) div 4;
        end
        else
        begin
          halfA := totalA div 2;
          dstP[0] := (p00[0] * a00 + p10[0] * a10 + p01[0] * a01 + p11[0] * a11 + halfA) div totalA;
          dstP[1] := (p00[1] * a00 + p10[1] * a10 + p01[1] * a01 + p11[1] * a11 + halfA) div totalA;
          dstP[2] := (p00[2] * a00 + p10[2] * a10 + p01[2] * a01 + p11[2] * a11 + halfA) div totalA;
          dstP[3] := (totalA + 2) div 4;
        end;
        Inc(dstP, 4);
      end;
    end;
  end
  else if ADownX then
  begin
    for y := 0 to nh - 1 do
    begin
      dstP := dstPixels + y * dstStride;
      for x := 0 to nw - 1 do
      begin
        p00 := srcPixels + y * srcStride + (x * 2) * 4;
        p10 := srcPixels + y * srcStride + (x * 2 + 1) * 4;

        a00 := p00[3]; a10 := p10[3];
        totalA := a00 + a10;

        if totalA = 0 then
        begin
          dstP[0] := 0; dstP[1] := 0; dstP[2] := 0; dstP[3] := 0;
        end
        else if isPremul then
        begin
          dstP[0] := (p00[0] + p10[0] + 1) div 2;
          dstP[1] := (p00[1] + p10[1] + 1) div 2;
          dstP[2] := (p00[2] + p10[2] + 1) div 2;
          dstP[3] := (totalA + 1) div 2;
        end
        else
        begin
          halfA := totalA div 2;
          dstP[0] := (p00[0] * a00 + p10[0] * a10 + halfA) div totalA;
          dstP[1] := (p00[1] * a00 + p10[1] * a10 + halfA) div totalA;
          dstP[2] := (p00[2] * a00 + p10[2] * a10 + halfA) div totalA;
          dstP[3] := (totalA + 1) div 2;
        end;
        Inc(dstP, 4);
      end;
    end;
  end
  else if ADownY then
  begin
    for y := 0 to nh - 1 do
    begin
      dstP := dstPixels + y * dstStride;
      for x := 0 to nw - 1 do
      begin
        p00 := srcPixels + (y * 2) * srcStride + x * 4;
        p01 := srcPixels + (y * 2 + 1) * srcStride + x * 4;

        a00 := p00[3]; a01 := p01[3];
        totalA := a00 + a01;

        if totalA = 0 then
        begin
          dstP[0] := 0; dstP[1] := 0; dstP[2] := 0; dstP[3] := 0;
        end
        else if isPremul then
        begin
          dstP[0] := (p00[0] + p01[0] + 1) div 2;
          dstP[1] := (p00[1] + p01[1] + 1) div 2;
          dstP[2] := (p00[2] + p01[2] + 1) div 2;
          dstP[3] := (totalA + 1) div 2;
        end
        else
        begin
          halfA := totalA div 2;
          dstP[0] := (p00[0] * a00 + p01[0] * a01 + halfA) div totalA;
          dstP[1] := (p00[1] * a00 + p01[1] * a01 + halfA) div totalA;
          dstP[2] := (p00[2] * a00 + p01[2] * a01 + halfA) div totalA;
          dstP[3] := (totalA + 1) div 2;
        end;
        Inc(dstP, 4);
      end;
    end;
  end;
end;

function TFloriaImage.CreateScaled(const NewW, NewH: Integer; const ABilinear: Boolean = True): TFloriaImage;
var
  CurImg, NextImg: TFloriaImage;
  DownX, DownY: Boolean;
  DstX, DstY: Integer;
  SrcX, SrcY: Integer;
  PCol: TBgraPixel;
  stepX_fp, stepY_fp: Int64;
  curSrcY_fp, curSrcX_fp: Int64;
  dx, dy, sx0, sx1, sy0, sy1: Integer;
  fx, fy, invFx, invFy: Integer;
  maxSrcX_fp, maxSrcY_fp: Int64;
  srcStride, dstStride: Integer;
  srcPixels, dstPixels, dstRow: PByte;
  p00, p10, p01, p11: PByte;
  b, g, r, a: Integer;
begin
  if (NewW <= 0) or (NewH <= 0) or (FWidth <= 0) or (FHeight <= 0) or (FPixelBuffer = nil) then
    Exit(TFloriaImage.Create(0, 0, FPixelFormat));

  if (NewW = FWidth) and (NewH = FHeight) then
    Exit(Clone());

  // If bilinear downscaling by 2x or more in any dimension, iteratively downsample 2x first
  if ABilinear and (FPixelFormat = fpfBGRA32) and
     ((FWidth div 2 >= NewW) or (FHeight div 2 >= NewH)) then
  begin
    CurImg := Self;
    repeat
      DownX := (CurImg.Width div 2 >= NewW);
      DownY := (CurImg.Height div 2 >= NewH);
      if not DownX and not DownY then Break;

      NextImg := Downsample2x(CurImg, DownX, DownY);
      if CurImg <> Self then CurImg.Free();
      CurImg := NextImg;
    until False;

    if (CurImg.Width = NewW) and (CurImg.Height = NewH) then
    begin
      Result := CurImg;
      Exit;
    end;

    Result := CurImg.CreateScaled(NewW, NewH, True);
    if CurImg <> Self then CurImg.Free();
    Exit;
  end;

  Result := TFloriaImage.Create(NewW, NewH, FPixelFormat);
  if (Result.PixelBuffer = nil) then Exit;
  Result.IsPremultiplied := FIsPremultiplied;

  if ABilinear and (FPixelFormat = fpfBGRA32) and (NewW > 1) and (NewH > 1) and (FWidth > 1) and (FHeight > 1) then
  begin
    maxSrcX_fp := Int64(FWidth - 1) shl 16;
    maxSrcY_fp := Int64(FHeight - 1) shl 16;
    srcStride := FStride;
    dstStride := Result.Stride;
    srcPixels := PByte(FPixelBuffer);
    dstPixels := PByte(Result.PixelBuffer);

    for dy := 0 to NewH - 1 do
    begin
      curSrcY_fp := (((Int64(dy) * 2 + 1) * Int64(FHeight) shl 15) div NewH) - (1 shl 15);
      if curSrcY_fp < 0 then curSrcY_fp := 0;
      if curSrcY_fp > maxSrcY_fp then curSrcY_fp := maxSrcY_fp;
      sy0 := curSrcY_fp shr 16;
      fy := (curSrcY_fp shr 8) and $FF;
      invFy := 256 - fy;
      sy1 := sy0 + 1;
      if sy1 >= FHeight then
      begin
        sy1 := FHeight - 1;
        fy := 0;
        invFy := 256;
      end;
      if sy0 < 0 then sy0 := 0;
      if sy0 >= FHeight then sy0 := FHeight - 1;

      dstRow := dstPixels + dy * dstStride;

      for dx := 0 to NewW - 1 do
      begin
        curSrcX_fp := (((Int64(dx) * 2 + 1) * Int64(FWidth) shl 15) div NewW) - (1 shl 15);
        if curSrcX_fp < 0 then curSrcX_fp := 0;
        if curSrcX_fp > maxSrcX_fp then curSrcX_fp := maxSrcX_fp;
        sx0 := curSrcX_fp shr 16;
        fx := (curSrcX_fp shr 8) and $FF;
        invFx := 256 - fx;
        sx1 := sx0 + 1;
        if sx1 >= FWidth then
        begin
          sx1 := FWidth - 1;
          fx := 0;
          invFx := 256;
        end;
        if sx0 < 0 then sx0 := 0;
        if sx0 >= FWidth then sx0 := FWidth - 1;

        p00 := srcPixels + sy0 * srcStride + sx0 * 4;
        p10 := srcPixels + sy0 * srcStride + sx1 * 4;
        p01 := srcPixels + sy1 * srcStride + sx0 * 4;
        p11 := srcPixels + sy1 * srcStride + sx1 * 4;

        b := (p00[0] * invFx * invFy + p10[0] * fx * invFy + p01[0] * invFx * fy + p11[0] * fx * fy) shr 16;
        g := (p00[1] * invFx * invFy + p10[1] * fx * invFy + p01[1] * invFx * fy + p11[1] * fx * fy) shr 16;
        r := (p00[2] * invFx * invFy + p10[2] * fx * invFy + p01[2] * invFx * fy + p11[2] * fx * fy) shr 16;
        a := (p00[3] * invFx * invFy + p10[3] * fx * invFy + p01[3] * invFx * fy + p11[3] * fx * fy) shr 16;

        dstRow[0] := b;
        dstRow[1] := g;
        dstRow[2] := r;
        dstRow[3] := a;
        Inc(dstRow, 4);
      end;
    end;
  end
  else
  begin
    // Nearest neighbor sampling fallback (centered pixel mapping)
    for DstY := 0 to NewH - 1 do
    begin
      SrcY := ((Int64(DstY) * 2 + 1) * FHeight) div (NewH * 2);
      if SrcY < 0 then SrcY := 0;
      if SrcY >= FHeight then SrcY := FHeight - 1;

      for DstX := 0 to NewW - 1 do
      begin
        SrcX := ((Int64(DstX) * 2 + 1) * FWidth) div (NewW * 2);
        if SrcX < 0 then SrcX := 0;
        if SrcX >= FWidth then SrcX := FWidth - 1;

        PCol := GetPixel(SrcX, SrcY);
        Result.SetPixel(DstX, DstY, PCol);
      end;
    end;
  end;
end;

procedure TFloriaImage.CopyFrom(ASource: TFloriaImage; const SrcX, SrcY, DstX, DstY, W, H: Integer);
var
  Row: Integer;
  ActualW, ActualH: Integer;
  SrcRow, DstRow: PByte;
begin
  if (ASource = nil) or (ASource.PixelBuffer = nil) or (FPixelBuffer = nil) then Exit;

  ActualW := W;
  ActualH := H;
  if DstX + ActualW > FWidth then ActualW := FWidth - DstX;
  if DstY + ActualH > FHeight then ActualH := FHeight - DstY;
  if SrcX + ActualW > ASource.Width then ActualW := ASource.Width - SrcX;
  if SrcY + ActualH > ASource.Height then ActualH := ASource.Height - SrcY;
  if (ActualW <= 0) or (ActualH <= 0) then Exit;

  for Row := 0 to ActualH - 1 do
  begin
    SrcRow := PByte(ASource.Scanline[SrcY + Row]) + SrcX * 4;
    DstRow := PByte(GetScanline(DstY + Row)) + DstX * 4;
    Move(SrcRow^, DstRow^, ActualW * 4);
  end;
  FTextureDirty := True;
end;

procedure TFloriaImage.CopyMasked(ASource: TFloriaImage; const SrcX, SrcY, DstX, DstY, W, H: Integer);
var
  Row, Col: Integer;
  ActualW, ActualH: Integer;
  SrcRow, DstRow: PBgraPixel;
  Sp: PBgraPixel;
begin
  if (ASource = nil) or (ASource.PixelBuffer = nil) or (FPixelBuffer = nil) then Exit;

  ActualW := W;
  ActualH := H;
  if DstX + ActualW > FWidth then ActualW := FWidth - DstX;
  if DstY + ActualH > FHeight then ActualH := FHeight - DstY;
  if SrcX + ActualW > ASource.Width then ActualW := ASource.Width - SrcX;
  if SrcY + ActualH > ASource.Height then ActualH := ASource.Height - SrcY;
  if (ActualW <= 0) or (ActualH <= 0) then Exit;

  for Row := 0 to ActualH - 1 do
  begin
    SrcRow := PBgraPixel(PByte(ASource.Scanline[SrcY + Row]) + SrcX * 4);
    DstRow := PBgraPixel(PByte(GetScanline(DstY + Row)) + DstX * 4);
    for Col := 0 to ActualW - 1 do
    begin
      Sp := @SrcRow[Col];
      if Sp^.A > 0 then
        DstRow[Col] := Sp^;
    end;
  end;
  FTextureDirty := True;
end;

procedure TFloriaImage.BlendFrom(ASource: TFloriaImage; const SrcX, SrcY, DstX, DstY, W, H: Integer);
var
  Row, Col: Integer;
  ActualW, ActualH: Integer;
  SrcRow, DstRow: PBgraPixel;
  sa, da, invSa, outA: Integer;
  sp, dp: PBgraPixel;
begin
  if (ASource = nil) or (ASource.PixelBuffer = nil) or (FPixelBuffer = nil) then Exit;

  ActualW := W;
  ActualH := H;
  if DstX + ActualW > FWidth then ActualW := FWidth - DstX;
  if DstY + ActualH > FHeight then ActualH := FHeight - DstY;
  if SrcX + ActualW > ASource.Width then ActualW := ASource.Width - SrcX;
  if SrcY + ActualH > ASource.Height then ActualH := ASource.Height - SrcY;
  if (ActualW <= 0) or (ActualH <= 0) then Exit;

  for Row := 0 to ActualH - 1 do
  begin
    SrcRow := PBgraPixel(PByte(ASource.Scanline[SrcY + Row]) + SrcX * 4);
    DstRow := PBgraPixel(PByte(GetScanline(DstY + Row)) + DstX * 4);
    for Col := 0 to ActualW - 1 do
    begin
      sp := @SrcRow[Col];
      sa := sp^.A;
      if sa = 255 then
        DstRow[Col] := sp^
      else if sa > 0 then
      begin
        dp := @DstRow[Col];
        da := dp^.A;
        if da = 0 then
          DstRow[Col] := sp^
        else
        begin
          invSa := 255 - sa;
          outA := sa + (da * invSa + 127) div 255;
          if outA > 0 then
          begin
            dp^.B := (sp^.B * sa + (dp^.B * da * invSa) div 255 + (outA div 2)) div outA;
            dp^.G := (sp^.G * sa + (dp^.G * da * invSa) div 255 + (outA div 2)) div outA;
            dp^.R := (sp^.R * sa + (dp^.R * da * invSa) div 255 + (outA div 2)) div outA;
            dp^.A := outA;
          end;
        end;
      end;
    end;
  end;
  FTextureDirty := True;
end;

procedure TFloriaImage.PremultiplyAlpha();
var
  P: PBgraPixel;
  TotalPixels, I: Integer;
  a: Byte;
begin
  if FIsPremultiplied or (FPixelFormat <> fpfBGRA32) or (FPixelBuffer = nil) then Exit;
  P := PBgraPixel(FPixelBuffer);
  TotalPixels := FWidth * FHeight;
  for I := 0 to TotalPixels - 1 do
  begin
    a := P^.A;
    if a = 0 then
    begin
      P^.B := 0;
      P^.G := 0;
      P^.R := 0;
    end
    else if a < 255 then
    begin
      P^.B := (P^.B * a + 128) shr 8;
      P^.G := (P^.G * a + 128) shr 8;
      P^.R := (P^.R * a + 128) shr 8;
    end;
    Inc(P);
  end;
  FIsPremultiplied := True;
  FTextureDirty := True;
end;

procedure TFloriaImage.DemultiplyAlpha();
var
  P: PBgraPixel;
  TotalPixels, I: Integer;
  a: Byte;
  b, g, r: Integer;
begin
  if not FIsPremultiplied or (FPixelFormat <> fpfBGRA32) or (FPixelBuffer = nil) then Exit;
  P := PBgraPixel(FPixelBuffer);
  TotalPixels := FWidth * FHeight;
  for I := 0 to TotalPixels - 1 do
  begin
    a := P^.A;
    if a = 0 then
    begin
      P^.B := 0;
      P^.G := 0;
      P^.R := 0;
    end
    else if a < 255 then
    begin
      b := (P^.B * 255) div a; if b > 255 then b := 255;
      g := (P^.G * 255) div a; if g > 255 then g := 255;
      r := (P^.R * 255) div a; if r > 255 then r := 255;
      P^.B := b;
      P^.G := g;
      P^.R := r;
    end;
    Inc(P);
  end;
  FIsPremultiplied := False;
  FTextureDirty := True;
end;

procedure TFloriaImage.LoadFromFile(const AFileName: string);
var
  FS: TFileStream;
begin
  if not FileExists(AFileName) then
    raise Exception.CreateFmt('Image file not found: %s', [AFileName]);

  FS := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  try
    LoadFromStream(FS);
  finally
    FS.Free();
  end;
end;

procedure TFloriaImage.LoadFromStream(AStream: TStream);
var
  I: Integer;
  OldPos: Int64;
  Reader: TFloriaImageReader;
begin
  if not Assigned(AStream) or (AStream.Size <= 0) then
  begin
    Allocate(0, 0);
    Exit;
  end;

  OldPos := AStream.Position;
  for I := 0 to Length(GReaders) - 1 do
  begin
    AStream.Position := OldPos;
    if GReaders[I].CanRead(AStream) then
    begin
      AStream.Position := OldPos;
      Reader := GReaders[I].Create();
      try
        Reader.ReadImage(AStream, Self);
        Exit;
      finally
        Reader.Free();
      end;
    end;
  end;

  AStream.Position := OldPos;
  raise Exception.Create('Unsupported or unrecognized image format');
end;

procedure TFloriaImage.LoadFromMemory(const AData: Pointer; const ASize: Integer);
var
  MS: TMemoryStream;
begin
  if (AData = nil) or (ASize <= 0) then
  begin
    Allocate(0, 0);
    Exit;
  end;

  MS := TMemoryStream.Create();
  try
    MS.WriteBuffer(AData^, ASize);
    MS.Position := 0;
    LoadFromStream(MS);
  finally
    MS.Free();
  end;
end;

procedure TFloriaImage.SaveToFile(const AFileName: string; const AFormat: TFloriaImageFormat = fifUnknown);
var
  FS: TFileStream;
  Fmt: TFloriaImageFormat;
  Ext: string;
begin
  Fmt := AFormat;
  if Fmt = fifUnknown then
  begin
    Ext := LowerCase(ExtractFileExt(AFileName));
    if (Ext = '.bmp') then Fmt := fifBMP
    else if (Ext = '.png') then Fmt := fifPNG
    else if (Ext = '.jpg') or (Ext = '.jpeg') then Fmt := fifJPEG
    else if (Ext = '.webp') then Fmt := fifWebP
    else Fmt := fifBMP;
  end;

  FS := TFileStream.Create(AFileName, fmCreate);
  try
    SaveToStream(FS, Fmt);
  finally
    FS.Free();
  end;
end;

procedure TFloriaImage.SaveToStream(AStream: TStream; const AFormat: TFloriaImageFormat);
var
  WriterClass: TFloriaImageWriterClass;
  Writer: TFloriaImageWriter;
begin
  WriterClass := GWriters[AFormat];
  if WriterClass = nil then
    raise Exception.CreateFmt('No image writer registered for format: %d', [Ord(AFormat)]);

  Writer := WriterClass.Create();
  try
    Writer.WriteImage(AStream, Self);
  finally
    Writer.Free();
  end;
end;

// ============================================================================
// TFloriaAnimatedImage
// ============================================================================

constructor TFloriaAnimatedImage.Create();
begin
  inherited Create();
  FWidth := 0;
  FHeight := 0;
  FLoopCount := 0;
  FTotalDurationMs := 0;
  SetLength(FFrames, 0);
  SetLength(FCompositedFrames, 0);
end;

constructor TFloriaAnimatedImage.CreateFromFile(const AFileName: string);
begin
  Create();
  LoadFromFile(AFileName);
end;

constructor TFloriaAnimatedImage.CreateFromStream(AStream: TStream);
begin
  Create();
  LoadFromStream(AStream);
end;

constructor TFloriaAnimatedImage.CreateFromMemory(const AData: Pointer; const ASize: Integer);
begin
  Create();
  LoadFromMemory(AData, ASize);
end;

destructor TFloriaAnimatedImage.Destroy();
begin
  Clear();
  inherited Destroy();
end;

procedure TFloriaAnimatedImage.ClearFrames();
var
  I: Integer;
begin
  for I := 0 to High(FFrames) do
  begin
    if Assigned(FFrames[I].Image) then
      FFrames[I].Image.Free();
  end;
  SetLength(FFrames, 0);
end;

procedure TFloriaAnimatedImage.ClearComposited();
var
  I: Integer;
begin
  for I := 0 to High(FCompositedFrames) do
  begin
    if Assigned(FCompositedFrames[I]) then
      FCompositedFrames[I].Free();
  end;
  SetLength(FCompositedFrames, 0);
end;

procedure TFloriaAnimatedImage.Clear();
begin
  ClearComposited();
  ClearFrames();
  FWidth := 0;
  FHeight := 0;
  FLoopCount := 0;
  FTotalDurationMs := 0;
end;

procedure TFloriaAnimatedImage.AddFrame(AImage: TFloriaImage; const ADelayMs: Cardinal;
                                       const AOffsetX: Integer; const AOffsetY: Integer;
                                       const ADisposal: TFloriaDisposalMethod;
                                       const ABlendOver: Boolean);
var
  Len: Integer;
  DelayVal: Cardinal;
begin
  if AImage = nil then Exit;
  ClearComposited();

  Len := Length(FFrames);
  SetLength(FFrames, Len + 1);
  FFrames[Len].Image := AImage;

  DelayVal := ADelayMs;
  if DelayVal <= 10 then
    DelayVal := 100;

  FFrames[Len].DelayMs := DelayVal;
  FFrames[Len].OffsetX := AOffsetX;
  FFrames[Len].OffsetY := AOffsetY;
  FFrames[Len].Disposal := ADisposal;
  FFrames[Len].BlendOver := ABlendOver;

  if (FWidth = 0) or (AOffsetX + AImage.Width > FWidth) then
    FWidth := AOffsetX + AImage.Width;
  if (FHeight = 0) or (AOffsetY + AImage.Height > FHeight) then
    FHeight := AOffsetY + AImage.Height;

  Inc(FTotalDurationMs, DelayVal);
end;

function TFloriaAnimatedImage.FrameCount(): Integer;
begin
  Result := Length(FFrames);
end;

function TFloriaAnimatedImage.GetFrame(const AIndex: Integer): TFloriaFrame;
begin
  if (AIndex >= 0) and (AIndex < Length(FFrames)) then
    Result := FFrames[AIndex]
  else
    FillChar(Result, SizeOf(Result), 0);
end;

function TFloriaAnimatedImage.GetFrameDelay(const AIndex: Integer): Cardinal;
begin
  if (AIndex >= 0) and (AIndex < Length(FFrames)) then
    Result := FFrames[AIndex].DelayMs
  else
    Result := 100;
end;

function TFloriaAnimatedImage.GetFrameAtTime(const ATimeMs: Cardinal): Integer;
var
  NormTime, Acc: Cardinal;
  I: Integer;
begin
  if Length(FFrames) <= 1 then
    Exit(0);

  if FTotalDurationMs = 0 then
    Exit(0);

  NormTime := ATimeMs mod FTotalDurationMs;
  Acc := 0;
  for I := 0 to High(FFrames) do
  begin
    Inc(Acc, FFrames[I].DelayMs);
    if NormTime < Acc then
      Exit(I);
  end;
  Result := High(FFrames);
end;

procedure TFloriaAnimatedImage.PrecomposeAllFrames();
var
  N, I: Integer;
  canvas, prevCanvas: TFloriaImage;
  frame: TFloriaFrame;
begin
  ClearComposited();
  N := Length(FFrames);
  if (N = 0) or (FWidth <= 0) or (FHeight <= 0) then Exit;

  SetLength(FCompositedFrames, N);
  canvas := TFloriaImage.Create(FWidth, FHeight, fpfBGRA32);
  prevCanvas := TFloriaImage.Create(FWidth, FHeight, fpfBGRA32);
  try
    canvas.Clear(0, 0, 0, 0);
    prevCanvas.Clear(0, 0, 0, 0);

    for I := 0 to N - 1 do
    begin
      frame := FFrames[I];
      if frame.Disposal = fdmRestorePrevious then
        prevCanvas.CopyFrom(canvas, 0, 0, 0, 0, FWidth, FHeight);

      if frame.BlendOver then
        canvas.BlendFrom(frame.Image, 0, 0, frame.OffsetX, frame.OffsetY, frame.Image.Width, frame.Image.Height)
      else
        canvas.CopyMasked(frame.Image, 0, 0, frame.OffsetX, frame.OffsetY, frame.Image.Width, frame.Image.Height);

      FCompositedFrames[I] := canvas.Clone();

      case frame.Disposal of
        fdmDoNotDispose, fdmNone:
          ; // leave canvas
        fdmRestoreBackground:
          canvas.ClearRect(frame.OffsetX, frame.OffsetY, frame.Image.Width, frame.Image.Height, 0, 0, 0, 0);
        fdmRestorePrevious:
          canvas.CopyFrom(prevCanvas, 0, 0, 0, 0, FWidth, FHeight);
      end;
    end;
  finally
    canvas.Free();
    prevCanvas.Free();
  end;
end;

function TFloriaAnimatedImage.GetCompositedFrame(const AIndex: Integer): TFloriaImage;
begin
  if Length(FFrames) = 0 then Exit(nil);

  if Length(FCompositedFrames) <> Length(FFrames) then
    PrecomposeAllFrames();

  if (AIndex >= 0) and (AIndex < Length(FCompositedFrames)) then
    Result := FCompositedFrames[AIndex]
  else if Length(FCompositedFrames) > 0 then
    Result := FCompositedFrames[0]
  else
    Result := nil;
end;

procedure TFloriaAnimatedImage.LoadFromFile(const AFileName: string);
var
  FS: TFileStream;
begin
  FS := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    LoadFromStream(FS);
  finally
    FS.Free();
  end;
end;

procedure TFloriaAnimatedImage.LoadFromMemory(const AData: Pointer; const ASize: Integer);
var
  MS: TMemoryStream;
begin
  if (AData = nil) or (ASize <= 0) then Exit;
  MS := TMemoryStream.Create();
  try
    MS.WriteBuffer(AData^, ASize);
    MS.Position := 0;
    LoadFromStream(MS);
  finally
    MS.Free();
  end;
end;

procedure TFloriaAnimatedImage.LoadFromStream(AStream: TStream);
var
  I: Integer;
  OldPos: Int64;
  Reader: TFloriaAnimatedReader;
begin
  if not Assigned(AStream) or (AStream.Size <= 0) then Exit;
  Clear();

  OldPos := AStream.Position;
  for I := 0 to Length(GAnimReaders) - 1 do
  begin
    AStream.Position := OldPos;
    if GAnimReaders[I].CanReadAnimation(AStream) then
    begin
      AStream.Position := OldPos;
      Reader := GAnimReaders[I].Create();
      try
        Reader.ReadAnimation(AStream, Self);
        PrecomposeAllFrames();
        Exit;
      finally
        Reader.Free();
      end;
    end;
  end;

  AStream.Position := OldPos;
  raise Exception.Create('Unsupported animated image format');
end;

end.
