unit Floria.Image.Core;

// Floria.Image.Core
// =================
// Core raster image model, pixel definitions, and extensible codec registry.
// Pure Object Pascal, zero dependencies on FCL-Image (FPImage).
//
// Pixel buffer is natively 32-bit BGRA (little-endian: B, G, R, A) for zero-copy
// compatibility with XCB Render, Cairo, and AggPas pixfmt_bgra32.


interface

uses
  Classes, SysUtils, Streams,
  Floria.Blend;

type
  // 32-bit RGBA pixel
  TRgbaPixel = packed record
    R : Byte;
    G : Byte;
    B : Byte;
    A : Byte;
    static function Create(const AR, AG, AB: Byte; const AA: Byte = 255): TRgbaPixel;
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

  // TFloriaImage
  // 2D raster image buffer with scanline memory management
  TFloriaImage = class
  private
    FWidth       : Int32;
    FHeight      : Int32;
    FStride      : Int32;
    FPixelBuffer : Pointer;
    FPixelFormat : TFloriaPixelFormat;
    FIsPremultiplied: Boolean;
    FTextureID   : UInt32;
    FTextureDirty: Boolean;

    function GetScanline(const Y: Int32): Pointer;
  public
    function GetPixel(const X, Y: Int32): TBgraPixel;
    procedure SetPixel(const X, Y: Int32; const AValue: TBgraPixel);
    constructor Create(); overload;
    constructor Create(const AWidth, AHeight: Int32; const AFormat: TFloriaPixelFormat = fpfBGRA32); overload;
    constructor CreateFromFile(const AFileName: string);
    constructor CreateFromStream(AStream: TInputStream);
    constructor CreateFromMemory(const AData: Pointer; const ASize: Int32);
    constructor CreateFromRGBA(const AData: Pointer; const AWidth, AHeight: Int32);
    constructor CreateFromBGRA(const AData: Pointer; const AWidth, AHeight: Int32);
    destructor Destroy(); override;

    procedure Allocate(const AWidth, AHeight: Int32; const AFormat: TFloriaPixelFormat = fpfBGRA32);
    procedure Clear(const R, G, B: Byte; const A: Byte = 255);
    // Fills one rectangle, clamped to the image bounds. Clear() always covers the
    // whole image and ignores any canvas clip, which makes it unusable for a
    // partially-recomposed scene: everything outside the region must keep its
    // previous pixels.
    procedure ClearRect(const AX, AY, AWidth, AHeight: Int32;
                        const R, G, B: Byte; const A: Byte = 255);
    function Clone(): TFloriaImage;
    function CreateScaled(const NewW, NewH: Int32; const ABilinear: Boolean = True): TFloriaImage;
    procedure CopyFrom(ASource: TFloriaImage; const SrcX, SrcY, DstX, DstY, W, H: Int32);
    procedure CopyMasked(ASource: TFloriaImage; const SrcX, SrcY, DstX, DstY, W, H: Int32);
    procedure BlendFrom(ASource: TFloriaImage; const SrcX, SrcY, DstX, DstY, W, H: Int32);
    procedure PremultiplyAlpha();
    procedure DemultiplyAlpha();
    procedure InvalidateTexture();

    procedure LoadFromFile(const AFileName: string);
    procedure LoadFromStream(AStream: TInputStream);
    procedure LoadFromMemory(const AData: Pointer; const ASize: Int32);
    procedure SaveToFile(const AFileName: string; const AFormat: TFloriaImageFormat = fifUnknown);
    procedure SaveToStream(AStream: TOutputStream; const AFormat: TFloriaImageFormat);

    property Width       : Int32            read FWidth;
    property Height      : Int32            read FHeight;
    property Stride      : Int32            read FStride;
    property PixelBuffer : Pointer            read FPixelBuffer;
    property Data        : Pointer            read FPixelBuffer;
    property PixelFormat : TFloriaPixelFormat read FPixelFormat;
    property IsPremultiplied: Boolean         read FIsPremultiplied write FIsPremultiplied;
    property TextureID   : UInt32           read FTextureID write FTextureID;
    property TextureDirty: Boolean            read FTextureDirty write FTextureDirty;
    property Scanline[Y: Int32]: Pointer     read GetScanline;
  end;

  // Single animation frame description
  TFloriaFrame = record
    Image: TFloriaImage;
    DelayMs: UInt32;
    OffsetX: Int32;
    OffsetY: Int32;
    Disposal: TFloriaDisposalMethod;
    BlendOver: Boolean; // True = source-over (Porter-Duff), False = source-copy
  end;
  PFloriaFrame = ^TFloriaFrame;

  // TFloriaAnimatedImage
  // Multi-frame animation container with precomposed frame caching and temporal sampling
  TFloriaAnimatedImage = class
  private
    FWidth: Int32;
    FHeight: Int32;
    FLoopCount: UInt32; // 0 = infinite loop
    FTotalDurationMs: UInt32;
    FFrames: array of TFloriaFrame;
    FCompositedFrames: array of TFloriaImage;
    procedure ClearFrames();
    procedure ClearComposited();
  public
    constructor Create();
    constructor CreateFromFile(const AFileName: string);
    constructor CreateFromStream(AStream: TInputStream);
    constructor CreateFromMemory(const AData: Pointer; const ASize: Int32);
    destructor Destroy(); override;

    procedure AddFrame(AImage: TFloriaImage; const ADelayMs: UInt32;
                       const AOffsetX: Int32 = 0; const AOffsetY: Int32 = 0;
                       const ADisposal: TFloriaDisposalMethod = fdmDoNotDispose;
                       const ABlendOver: Boolean = False);
    procedure Clear();
    function FrameCount(): Int32;
    function GetFrame(const AIndex: Int32): TFloriaFrame;
    function GetFrameDelay(const AIndex: Int32): UInt32;
    function GetFrameAtTime(const ATimeMs: UInt32): Int32;
    function GetCompositedFrame(const AIndex: Int32): TFloriaImage;
    procedure PrecomposeAllFrames();

    procedure LoadFromFile(const AFileName: string);
    procedure LoadFromStream(AStream: TInputStream);
    procedure LoadFromMemory(const AData: Pointer; const ASize: Int32);

    property Width: Int32 read FWidth write FWidth;
    property Height: Int32 read FHeight write FHeight;
    property LoopCount: UInt32 read FLoopCount write FLoopCount;
    property TotalDurationMs: UInt32 read FTotalDurationMs;
  end;

  // Base image reader codec class
  TFloriaImageReader = class
  public
    constructor Create(); virtual;
    function CanRead(AStream: TInputStream): Boolean; virtual; abstract;
    function Format(): TFloriaImageFormat; virtual;
    procedure ReadImage(AStream: TInputStream; AImage: TFloriaImage); virtual; abstract;
  end;

  // Base animated image reader codec class
  TFloriaAnimatedReader = class(TFloriaImageReader)
  public
    function CanReadAnimation(AStream: TInputStream): Boolean; virtual;
    procedure ReadAnimation(AStream: TInputStream; AAnim: TFloriaAnimatedImage); virtual; abstract;
  end;

  // Base image writer codec class
  TFloriaImageWriter = class
  public
    constructor Create(); virtual;
    function Format(): TFloriaImageFormat; virtual;
    procedure WriteImage(AStream: TOutputStream; AImage: TFloriaImage); virtual; abstract;
  end;

  // Lightweight non-owning view over a 32-bit BGRA scanline surface
  PFloriaRasterBuffer = ^TFloriaRasterBuffer;
  TFloriaRasterBuffer = record
    Data   : Pointer;
    Width  : Int32;
    Height : Int32;
    Stride : Int32; // Bytes per row
    function IsValid(): Boolean; inline;
    function Scanline(const Y: Int32): Pointer; inline;
    procedure Attach(AData: Pointer; const AWidth, AHeight, AStride: Int32);
    procedure AttachImage(AImage: TFloriaImage);
  end;

type
  TFloriaReleaseTextureProc = procedure(ATextureID: UInt32);

// GPU texture cleanup hook (registered by Floria.GL so Image.Core stays GL-free)
procedure RegisterImageTextureReleaser(const AProc: TFloriaReleaseTextureProc);

// Global codec registration and detection routines
procedure RegisterImageReader(const AReader: TFloriaImageReader);
procedure RegisterAnimatedReader(const AReader: TFloriaAnimatedReader);
procedure RegisterImageWriter(const AFormat: TFloriaImageFormat; const AWriter: TFloriaImageWriter);
function DetectImageFormat(AStream: TInputStream): TFloriaImageFormat;
function DetectAnimationFormat(AStream: TInputStream): TFloriaImageFormat;

// Stream helpers for Blaise Streams
function FloriaStreamGetPos(AStream: TInputStream): Int64;
function FloriaStreamGetSize(AStream: TInputStream): Int64;
procedure FloriaStreamSeek(AStream: TInputStream; APos: Int64);
procedure FloriaStreamSeekRel(AStream: TInputStream; AOffset: Int64);
function FloriaStreamReadExact(AStream: TInputStream; ABuf: Pointer; ACount: Int32): Boolean;
procedure FloriaStreamReadBuffer(AStream: TInputStream; ABuf: Pointer; ACount: Int32);
procedure FloriaStreamWriteBuffer(AStream: TOutputStream; const ABuf: Pointer; ACount: Int32);
function FloriaCreateMemoryInputStream(const AData: Pointer; ASize: Int32): TMemoryInputStream;
function FloriaCompareMem(PA, PB: Pointer; Len: Int32): Boolean;
function BEtoN(const V: UInt16): UInt16; overload; inline;
function BEtoN(const V: UInt32): UInt32; overload; inline;
function NtoBE(const V: UInt16): UInt16; overload; inline;
function NtoBE(const V: UInt32): UInt32; overload; inline;

implementation

type
  TReaderRegistry = array of TFloriaImageReader;
  TAnimReaderRegistry = array of TFloriaAnimatedReader;
  TWriterRegistry = array[TFloriaImageFormat] of TFloriaImageWriter;

var
  // Codec units self-register in their initialization sections. Do not reset
  // these registries in this unit's initialization: unit initialization order
  // is not guaranteed, and a reset could erase codec registrations that ran
  // before Floria.Image.Core initialized.
  GReaders: TReaderRegistry;
  GAnimReaders: TAnimReaderRegistry;
  GWriters: TWriterRegistry;
  GTextureReleaser: TFloriaReleaseTextureProc = nil;

function FloriaStreamGetPos(AStream: TInputStream): Int64;
var
  Seek: ISeekable;
begin
  if (AStream <> nil) and Supports(AStream, ISeekable, Seek) then
    Result := Seek.Position()
  else
    Result := 0;
end;

function FloriaStreamGetSize(AStream: TInputStream): Int64;
var
  Seek: ISeekable;
begin
  if (AStream <> nil) and Supports(AStream, ISeekable, Seek) then
    Result := Seek.Size()
  else
    Result := 0;
end;

procedure FloriaStreamSeek(AStream: TInputStream; APos: Int64);
var
  Seek: ISeekable;
begin
  if (AStream <> nil) and Supports(AStream, ISeekable, Seek) then
    Seek.Seek(APos, soBeginning);
end;

procedure FloriaStreamSeekRel(AStream: TInputStream; AOffset: Int64);
var
  Seek: ISeekable;
begin
  if (AStream <> nil) and Supports(AStream, ISeekable, Seek) then
    Seek.Seek(AOffset, soCurrent);
end;

function FloriaCompareMem(PA, PB: Pointer; Len: Int32): Boolean;
var
  A, B: PByte;
  I: Int32;
begin
  if Len <= 0 then Exit(True);
  if (PA = nil) or (PB = nil) then Exit(False);
  A := PByte(PA);
  B := PByte(PB);
  for I := 0 to Len - 1 do
    if (A + I)^ <> (B + I)^ then
      Exit(False);
  Result := True;
end;

function BEtoN(const V: UInt16): UInt16;
begin
  Result := UInt16(((V and $FF) shl 8) or ((V shr 8) and $FF));
end;

function BEtoN(const V: UInt32): UInt32;
begin
  Result := ((V and $000000FF) shl 24) or
            ((V and $0000FF00) shl 8) or
            ((V and $00FF0000) shr 8) or
            ((V and $FF000000) shr 24);
end;

function NtoBE(const V: UInt16): UInt16;
begin
  Result := BEtoN(V);
end;

function NtoBE(const V: UInt32): UInt32;
begin
  Result := BEtoN(V);
end;

function FloriaStreamReadExact(AStream: TInputStream; ABuf: Pointer; ACount: Int32): Boolean;
var
  Total, Got: Int;
begin
  if ACount <= 0 then
    Exit(True);
  if (AStream = nil) or (ABuf = nil) then
    Exit(False);
  Total := 0;
  while Total < ACount do
  begin
    Got := AStream.Read(PByte(ABuf) + Total, ACount - Total);
    if Got <= 0 then
      Exit(False);
    Inc(Total, Got);
  end;
  Result := True;
end;

procedure FloriaStreamReadBuffer(AStream: TInputStream; ABuf: Pointer; ACount: Int32);
begin
  if not FloriaStreamReadExact(AStream, ABuf, ACount) then
    raise Exception.Create('Unexpected end of stream');
end;

procedure FloriaStreamWriteBuffer(AStream: TOutputStream; const ABuf: Pointer; ACount: Int32);
begin
  if (ACount > 0) and (AStream <> nil) and (ABuf <> nil) then
    AStream.Write(ABuf, ACount);
end;

function FloriaCreateMemoryInputStream(const AData: Pointer; ASize: Int32): TMemoryInputStream;
var
  S: string;
begin
  if (AData = nil) or (ASize <= 0) then
    Exit(TMemoryInputStream.Create(''));
  SetLength(S, ASize);
  Move(PByte(AData)^, PByte(PChar(S))^, ASize);
  Result := TMemoryInputStream.Create(S);
end;

procedure RegisterImageTextureReleaser(const AProc: TFloriaReleaseTextureProc);
begin
  GTextureReleaser := AProc;
end;

procedure ReleaseImageTextureId(var ATextureID: UInt32); inline;
begin
  if ATextureID <> 0 then
  begin
    if Assigned(GTextureReleaser) then
      GTextureReleaser(ATextureID);
    ATextureID := 0;
  end;
end;

procedure RegisterImageReader(const AReader: TFloriaImageReader);
var
  Len: Int32;
begin
  if AReader = nil then Exit;
  Len := Length(GReaders);
  SetLength(GReaders, Len + 1);
  GReaders[Len] := AReader;
end;

procedure RegisterAnimatedReader(const AReader: TFloriaAnimatedReader);
var
  Len: Int32;
begin
  if AReader = nil then Exit;
  Len := Length(GAnimReaders);
  SetLength(GAnimReaders, Len + 1);
  GAnimReaders[Len] := AReader;
  // Also register as standard reader for static loading fallback
  RegisterImageReader(AReader);
end;

procedure RegisterImageWriter(const AFormat: TFloriaImageFormat; const AWriter: TFloriaImageWriter);
begin
  GWriters[AFormat] := AWriter;
end;

function DetectImageFormat(AStream: TInputStream): TFloriaImageFormat;
var
  I: Int32;
  OldPos: Int64;
begin
  Result := fifUnknown;
  if not Assigned(AStream) or (FloriaStreamGetSize(AStream) <= 0) then Exit;

  OldPos := FloriaStreamGetPos(AStream);
  try
    for I := 0 to Length(GReaders) - 1 do
    begin
      FloriaStreamSeek(AStream, OldPos);
      if GReaders[I].CanRead(AStream) then
      begin
        Result := GReaders[I].Format();
        Exit;
      end;
    end;
  finally
    FloriaStreamSeek(AStream, OldPos);
  end;
end;

function DetectAnimationFormat(AStream: TInputStream): TFloriaImageFormat;
var
  I: Int32;
  OldPos: Int64;
begin
  Result := fifUnknown;
  if not Assigned(AStream) or (FloriaStreamGetSize(AStream) <= 0) then Exit;

  OldPos := FloriaStreamGetPos(AStream);
  try
    for I := 0 to Length(GAnimReaders) - 1 do
    begin
      FloriaStreamSeek(AStream, OldPos);
      if GAnimReaders[I].CanReadAnimation(AStream) then
      begin
        Result := GAnimReaders[I].Format();
        Exit;
      end;
    end;
  finally
    FloriaStreamSeek(AStream, OldPos);
  end;
end;

function TFloriaAnimatedReader.CanReadAnimation(AStream: TInputStream): Boolean;
begin
  Result := CanRead(AStream);
end;

// ============================================================================
// TRgbaPixel
// ============================================================================

function TRgbaPixel.Create(const AR, AG, AB: Byte; const AA: Byte = 255): TRgbaPixel;
begin
  Result.R := AR;
  Result.G := AG;
  Result.B := AB;
  Result.A := AA;
end;

// ============================================================================
// TFloriaImageReader / TFloriaImageWriter
// ============================================================================

constructor TFloriaImageReader.Create();
begin
  inherited Create();
end;

function TFloriaImageReader.Format(): TFloriaImageFormat;
begin
  Result := fifUnknown;
end;

constructor TFloriaImageWriter.Create();
begin
  inherited Create();
end;

function TFloriaImageWriter.Format(): TFloriaImageFormat;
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

constructor TFloriaImage.Create(const AWidth, AHeight: Int32; const AFormat: TFloriaPixelFormat = fpfBGRA32);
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

constructor TFloriaImage.CreateFromStream(AStream: TInputStream);
begin
  inherited Create();
  LoadFromStream(AStream);
end;

constructor TFloriaImage.CreateFromMemory(const AData: Pointer; const ASize: Int32);
begin
  inherited Create();
  LoadFromMemory(AData, ASize);
end;

constructor TFloriaImage.CreateFromRGBA(const AData: Pointer; const AWidth, AHeight: Int32);
var
  src, dst: PByte;
  i, count: Int32;
begin
  inherited Create();
  Allocate(AWidth, AHeight, fpfBGRA32);
  if (FPixelBuffer = nil) or (AData = nil) then Exit;

  src := PByte(AData);
  dst := PByte(FPixelBuffer);
  count := AWidth * AHeight;
  for i := 0 to count - 1 do
  begin
    (dst + 0)^ := (src + 2)^; // B <- B(2)
    (dst + 1)^ := (src + 1)^; // G <- G(1)
    (dst + 2)^ := (src + 0)^; // R <- R(0)
    (dst + 3)^ := (src + 3)^; // A <- A(3)
    Inc(src, 4);
    Inc(dst, 4);
  end;
end;

constructor TFloriaImage.CreateFromBGRA(const AData: Pointer; const AWidth, AHeight: Int32);
begin
  inherited Create();
  Allocate(AWidth, AHeight, fpfBGRA32);
  if (FPixelBuffer = nil) or (AData = nil) then Exit;
  Move(PByte(AData)^, PByte(FPixelBuffer)^, FHeight * FStride);
end;

destructor TFloriaImage.Destroy();
begin
  ReleaseImageTextureId(FTextureID);
  if Assigned(FPixelBuffer) then
  begin
    FreeMem(FPixelBuffer);
    FPixelBuffer := nil;
  end;
  inherited Destroy();
end;

procedure TFloriaImage.Allocate(const AWidth, AHeight: Int32; const AFormat: TFloriaPixelFormat = fpfBGRA32);
var
  TotalBytes: Int64;
begin
  ReleaseImageTextureId(FTextureID);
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
    FPixelBuffer := GetMem(TotalBytes);
    FillByte(PByte(FPixelBuffer)^, TotalBytes, 0);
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

function TFloriaRasterBuffer.Scanline(const Y: Int32): Pointer;
begin
  if (Data <> nil) and (Y >= 0) and (Y < Height) then
    Result := PByte(Data) + (Int(Y) * Int(Stride))
  else
    Result := nil;
end;

procedure TFloriaRasterBuffer.Attach(AData: Pointer; const AWidth, AHeight, AStride: Int32);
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

procedure TFloriaImage.ClearRect(const AX, AY, AWidth, AHeight: Int32;
                                 const R, G, B: Byte; const A: Byte = 255);
var
  x, y: Int32;
  x0, y0, x1, y1: Int32;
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
        (row + x)^ := val;
    end;
  end
  else
  begin
    for y := y0 to y1 - 1 do
      FillByte((PByte(Scanline[y]) + x0 * 4)^, (x1 - x0) * 4, 0);
  end;
  FTextureDirty := True;
end;

procedure TFloriaImage.Clear(const R, G, B: Byte; const A: Byte = 255);
var
  P: PBgraPixel;
  TotalPixels, I: Int32;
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
    FillByte(PByte(FPixelBuffer)^, FHeight * FStride, 0);
  FTextureDirty := True;
end;

function TFloriaImage.GetPixel(const X, Y: Int32): TBgraPixel;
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

procedure TFloriaImage.SetPixel(const X, Y: Int32; const AValue: TBgraPixel);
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

function TFloriaImage.GetScanline(const Y: Int32): Pointer;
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
    Move(PByte(FPixelBuffer)^, PByte(Result.PixelBuffer)^, FHeight * FStride);
  Result.IsPremultiplied := FIsPremultiplied;
end;

function Downsample2x(ASrc: TFloriaImage; ADownX, ADownY: Boolean): TFloriaImage;
var
  w, h, nw, nh, y, x: Int32;
  srcPixels, dstPixels: PByte;
  srcStride, dstStride: Int32;
  p00, p10, p01, p11, dstP: PByte;
  a00, a10, a01, a11, totalA, halfA: Int32;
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

        a00 := (p00 + 3)^; a10 := (p10 + 3)^; a01 := (p01 + 3)^; a11 := (p11 + 3)^;
        totalA := a00 + a10 + a01 + a11;

        if totalA = 0 then
        begin
          (dstP + 0)^ := 0; (dstP + 1)^ := 0; (dstP + 2)^ := 0; (dstP + 3)^ := 0;
        end
        else if isPremul then
        begin
          (dstP + 0)^ := ((p00 + 0)^ + (p10 + 0)^ + (p01 + 0)^ + (p11 + 0)^ + 2) div 4;
          (dstP + 1)^ := ((p00 + 1)^ + (p10 + 1)^ + (p01 + 1)^ + (p11 + 1)^ + 2) div 4;
          (dstP + 2)^ := ((p00 + 2)^ + (p10 + 2)^ + (p01 + 2)^ + (p11 + 2)^ + 2) div 4;
          (dstP + 3)^ := (totalA + 2) div 4;
        end
        else
        begin
          halfA := totalA div 2;
          (dstP + 0)^ := ((p00 + 0)^ * a00 + (p10 + 0)^ * a10 + (p01 + 0)^ * a01 + (p11 + 0)^ * a11 + halfA) div totalA;
          (dstP + 1)^ := ((p00 + 1)^ * a00 + (p10 + 1)^ * a10 + (p01 + 1)^ * a01 + (p11 + 1)^ * a11 + halfA) div totalA;
          (dstP + 2)^ := ((p00 + 2)^ * a00 + (p10 + 2)^ * a10 + (p01 + 2)^ * a01 + (p11 + 2)^ * a11 + halfA) div totalA;
          (dstP + 3)^ := (totalA + 2) div 4;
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

        a00 := (p00 + 3)^; a10 := (p10 + 3)^;
        totalA := a00 + a10;

        if totalA = 0 then
        begin
          (dstP + 0)^ := 0; (dstP + 1)^ := 0; (dstP + 2)^ := 0; (dstP + 3)^ := 0;
        end
        else if isPremul then
        begin
          (dstP + 0)^ := ((p00 + 0)^ + (p10 + 0)^ + 1) div 2;
          (dstP + 1)^ := ((p00 + 1)^ + (p10 + 1)^ + 1) div 2;
          (dstP + 2)^ := ((p00 + 2)^ + (p10 + 2)^ + 1) div 2;
          (dstP + 3)^ := (totalA + 1) div 2;
        end
        else
        begin
          halfA := totalA div 2;
          (dstP + 0)^ := ((p00 + 0)^ * a00 + (p10 + 0)^ * a10 + halfA) div totalA;
          (dstP + 1)^ := ((p00 + 1)^ * a00 + (p10 + 1)^ * a10 + halfA) div totalA;
          (dstP + 2)^ := ((p00 + 2)^ * a00 + (p10 + 2)^ * a10 + halfA) div totalA;
          (dstP + 3)^ := (totalA + 1) div 2;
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

        a00 := (p00 + 3)^; a01 := (p01 + 3)^;
        totalA := a00 + a01;

        if totalA = 0 then
        begin
          (dstP + 0)^ := 0; (dstP + 1)^ := 0; (dstP + 2)^ := 0; (dstP + 3)^ := 0;
        end
        else if isPremul then
        begin
          (dstP + 0)^ := ((p00 + 0)^ + (p01 + 0)^ + 1) div 2;
          (dstP + 1)^ := ((p00 + 1)^ + (p01 + 1)^ + 1) div 2;
          (dstP + 2)^ := ((p00 + 2)^ + (p01 + 2)^ + 1) div 2;
          (dstP + 3)^ := (totalA + 1) div 2;
        end
        else
        begin
          halfA := totalA div 2;
          (dstP + 0)^ := ((p00 + 0)^ * a00 + (p01 + 0)^ * a01 + halfA) div totalA;
          (dstP + 1)^ := ((p00 + 1)^ * a00 + (p01 + 1)^ * a01 + halfA) div totalA;
          (dstP + 2)^ := ((p00 + 2)^ * a00 + (p01 + 2)^ * a01 + halfA) div totalA;
          (dstP + 3)^ := (totalA + 1) div 2;
        end;
        Inc(dstP, 4);
      end;
    end;
  end;
end;

function TFloriaImage.CreateScaled(const NewW, NewH: Int32; const ABilinear: Boolean = True): TFloriaImage;
var
  CurImg, NextImg: TFloriaImage;
  DownX, DownY: Boolean;
  DstX, DstY: Int32;
  SrcX, SrcY: Int32;
  PCol: TBgraPixel;
  stepX_fp, stepY_fp: Int64;
  curSrcY_fp, curSrcX_fp: Int64;
  dx, dy, sx0, sx1, sy0, sy1: Int32;
  fx, fy, invFx, invFy: Int32;
  maxSrcX_fp, maxSrcY_fp: Int64;
  srcStride, dstStride: Int32;
  srcPixels, dstPixels, dstRow: PByte;
  p00, p10, p01, p11: PByte;
  b, g, r, a: Int32;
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
      if CurImg <> Self then CurImg := nil;
      CurImg := NextImg;
    until False;

    if (CurImg.Width = NewW) and (CurImg.Height = NewH) then
    begin
      Result := CurImg;
      Exit;
    end;

    Result := CurImg.CreateScaled(NewW, NewH, True);
    if CurImg <> Self then CurImg := nil;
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

        b := ((p00 + 0)^ * invFx * invFy + (p10 + 0)^ * fx * invFy + (p01 + 0)^ * invFx * fy + (p11 + 0)^ * fx * fy) shr 16;
        g := ((p00 + 1)^ * invFx * invFy + (p10 + 1)^ * fx * invFy + (p01 + 1)^ * invFx * fy + (p11 + 1)^ * fx * fy) shr 16;
        r := ((p00 + 2)^ * invFx * invFy + (p10 + 2)^ * fx * invFy + (p01 + 2)^ * invFx * fy + (p11 + 2)^ * fx * fy) shr 16;
        a := ((p00 + 3)^ * invFx * invFy + (p10 + 3)^ * fx * invFy + (p01 + 3)^ * invFx * fy + (p11 + 3)^ * fx * fy) shr 16;

        (dstRow + 0)^ := b;
        (dstRow + 1)^ := g;
        (dstRow + 2)^ := r;
        (dstRow + 3)^ := a;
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

procedure TFloriaImage.CopyFrom(ASource: TFloriaImage; const SrcX, SrcY, DstX, DstY, W, H: Int32);
var
  Row: Int32;
  ActualW, ActualH: Int32;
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

procedure TFloriaImage.CopyMasked(ASource: TFloriaImage; const SrcX, SrcY, DstX, DstY, W, H: Int32);
var
  Row, Col: Int32;
  ActualW, ActualH: Int32;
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
      Sp := SrcRow + Col;
      if Sp^.A > 0 then
        (DstRow + Col)^ := Sp^;
    end;
  end;
  FTextureDirty := True;
end;

procedure TFloriaImage.BlendFrom(ASource: TFloriaImage; const SrcX, SrcY, DstX, DstY, W, H: Int32);
var
  Row, Col: Int32;
  ActualW, ActualH: Int32;
  SrcRow, DstRow: PBgraPixel;
  sa, da, invSa, outA: Int32;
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
      sp := SrcRow + Col;
      sa := sp^.A;
      if sa = 255 then
        (DstRow + Col)^ := sp^
      else if sa > 0 then
      begin
        dp := DstRow + Col;
        da := dp^.A;
        if da = 0 then
          (DstRow + Col)^ := sp^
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
  TotalPixels, I: Int32;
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
  TotalPixels, I: Int32;
  a: Byte;
  b, g, r: Int32;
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
  FS: TFileInputStream;
begin
  if not FileExists(AFileName) then
    raise Exception.CreateFmt('Image file not found: %s', [AFileName]);

  FS := TFileInputStream.Create(AFileName);
  try
    LoadFromStream(FS);
  finally
    FS.Close();
    FS := nil;
  end;
end;

procedure TFloriaImage.LoadFromStream(AStream: TInputStream);
var
  I: Int32;
  OldPos: Int64;
begin
  if not Assigned(AStream) or (FloriaStreamGetSize(AStream) <= 0) then
  begin
    Allocate(0, 0);
    Exit;
  end;

  OldPos := FloriaStreamGetPos(AStream);
  for I := 0 to Length(GReaders) - 1 do
  begin
    FloriaStreamSeek(AStream, OldPos);
    if GReaders[I].CanRead(AStream) then
    begin
      FloriaStreamSeek(AStream, OldPos);
      GReaders[I].ReadImage(AStream, Self);
      Exit;
    end;
  end;

  FloriaStreamSeek(AStream, OldPos);
  raise Exception.Create('Unsupported or unrecognized image format');
end;

procedure TFloriaImage.LoadFromMemory(const AData: Pointer; const ASize: Int32);
var
  MS: TMemoryInputStream;
begin
  if (AData = nil) or (ASize <= 0) then
  begin
    Allocate(0, 0);
    Exit;
  end;

  MS := FloriaCreateMemoryInputStream(AData, ASize);
  try
    LoadFromStream(MS);
  finally
    MS := nil;
  end;
end;

procedure TFloriaImage.SaveToFile(const AFileName: string; const AFormat: TFloriaImageFormat = fifUnknown);
var
  FS: TFileOutputStream;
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

  FS := TFileOutputStream.Create(AFileName);
  try
    SaveToStream(FS, Fmt);
  finally
    FS.Close();
    FS := nil;
  end;
end;

procedure TFloriaImage.SaveToStream(AStream: TOutputStream; const AFormat: TFloriaImageFormat);
var
  Writer: TFloriaImageWriter;
begin
  Writer := GWriters[AFormat];
  if Writer = nil then
    raise Exception.CreateFmt('No image writer registered for format: %d', [Ord(AFormat)]);

  Writer.WriteImage(AStream, Self);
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

constructor TFloriaAnimatedImage.CreateFromStream(AStream: TInputStream);
begin
  Create();
  LoadFromStream(AStream);
end;

constructor TFloriaAnimatedImage.CreateFromMemory(const AData: Pointer; const ASize: Int32);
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
  I: Int32;
begin
  for I := 0 to High(FFrames) do
    FFrames[I].Image := nil;
  SetLength(FFrames, 0);
end;

procedure TFloriaAnimatedImage.ClearComposited();
var
  I: Int32;
begin
  for I := 0 to High(FCompositedFrames) do
    FCompositedFrames[I] := nil;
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

procedure TFloriaAnimatedImage.AddFrame(AImage: TFloriaImage; const ADelayMs: UInt32;
                                       const AOffsetX: Int32; const AOffsetY: Int32;
                                       const ADisposal: TFloriaDisposalMethod;
                                       const ABlendOver: Boolean);
var
  Len: Int32;
  DelayVal: UInt32;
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

function TFloriaAnimatedImage.FrameCount(): Int32;
begin
  Result := Length(FFrames);
end;

function TFloriaAnimatedImage.GetFrame(const AIndex: Int32): TFloriaFrame;
begin
  if (AIndex >= 0) and (AIndex < Length(FFrames)) then
    Result := FFrames[AIndex]
  else
  begin
    Result.Image := nil;
    Result.DelayMs := 0;
    Result.OffsetX := 0;
    Result.OffsetY := 0;
    Result.Disposal := fdmNone;
    Result.BlendOver := False;
  end;
end;

function TFloriaAnimatedImage.GetFrameDelay(const AIndex: Int32): UInt32;
begin
  if (AIndex >= 0) and (AIndex < Length(FFrames)) then
    Result := FFrames[AIndex].DelayMs
  else
    Result := 100;
end;

function TFloriaAnimatedImage.GetFrameAtTime(const ATimeMs: UInt32): Int32;
var
  NormTime, Acc: UInt32;
  I: Int32;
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
  N, I: Int32;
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
    canvas := nil;
    prevCanvas := nil;
  end;
end;

function TFloriaAnimatedImage.GetCompositedFrame(const AIndex: Int32): TFloriaImage;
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
  FS: TFileInputStream;
begin
  FS := TFileInputStream.Create(AFileName);
  try
    LoadFromStream(FS);
  finally
    FS.Close();
    FS := nil;
  end;
end;

procedure TFloriaAnimatedImage.LoadFromMemory(const AData: Pointer; const ASize: Int32);
var
  MS: TMemoryInputStream;
begin
  if (AData = nil) or (ASize <= 0) then Exit;
  MS := FloriaCreateMemoryInputStream(AData, ASize);
  try
    LoadFromStream(MS);
  finally
    MS := nil;
  end;
end;

procedure TFloriaAnimatedImage.LoadFromStream(AStream: TInputStream);
var
  I: Int32;
  OldPos: Int64;
begin
  if not Assigned(AStream) or (FloriaStreamGetSize(AStream) <= 0) then Exit;
  Clear();

  OldPos := FloriaStreamGetPos(AStream);
  for I := 0 to Length(GAnimReaders) - 1 do
  begin
    FloriaStreamSeek(AStream, OldPos);
    if GAnimReaders[I].CanReadAnimation(AStream) then
    begin
      FloriaStreamSeek(AStream, OldPos);
      GAnimReaders[I].ReadAnimation(AStream, Self);
      PrecomposeAllFrames();
      Exit;
    end;
  end;

  FloriaStreamSeek(AStream, OldPos);
  raise Exception.Create('Unsupported animated image format');
end;

end.
