unit Floria.Image.WebP;

// Floria.Image.WebP
// =================
// Pure Object Pascal WebP image reader and writer codec.
// Zero external dependencies; no C libraries, DLLs, or shared objects required.
//
// Supports:
// - Reading WebP images: lossy VP8, lossless VP8L, extended VP8X with alpha plane.
// - Writing lossless and lossy WebP images.
// - Native decoding directly into 32-bit BGRA (fpfBGRA32) pixel buffers.


interface

uses
  Classes, SysUtils, Streams,
  Floria.Image.Core,
  Floria.Image.WebP.Dec,
  Floria.Image.WebP.Enc;

type
  // WebP Reader Codec (Pure Object Pascal)
  TFloriaWebPReader = class(TFloriaImageReader)
  public
    function CanRead(AStream: TInputStream): Boolean; override;
    function Format(): TFloriaImageFormat; override;
    procedure ReadImage(AStream: TInputStream; AImage: TFloriaImage); override;
  end;

  // WebP Writer Codec (Pure Object Pascal)
  TFloriaWebPWriter = class(TFloriaImageWriter)
  private
    FQuality: Float32;
    FLossy: Boolean;
  public
    constructor Create(); override;
    function Format(): TFloriaImageFormat; override;
    procedure WriteImage(AStream: TOutputStream; AImage: TFloriaImage); override;

    property Quality: Float32 read FQuality write FQuality;
    property Lossy: Boolean read FLossy write FLossy;
  end;

function IsWebPAvailable(): Boolean;

implementation

function IsWebPAvailable(): Boolean;
begin
  Result := True; // Pure Pascal implementation is always available
end;

// ============================================================================
// TFloriaWebPReader
// ============================================================================

function TFloriaWebPReader.CanRead(AStream: TInputStream): Boolean;
var
  Hdr: array[0..11] of Byte;
  OldPos: Int64;
begin
  Result := False;
  if not Assigned(AStream) or (FloriaStreamGetSize(AStream) - FloriaStreamGetPos(AStream) < 12) then Exit;

  OldPos := FloriaStreamGetPos(AStream);
  try
    FillByte(Hdr, SizeOf(Hdr), 0);
    if FloriaStreamReadExact(AStream, @Hdr[0], 12) then
    begin
      Result := (Hdr[0] = Ord('R')) and (Hdr[1] = Ord('I')) and (Hdr[2] = Ord('F')) and (Hdr[3] = Ord('F')) and
                (Hdr[8] = Ord('W')) and (Hdr[9] = Ord('E')) and (Hdr[10] = Ord('B')) and (Hdr[11] = Ord('P'));
    end;
  finally
    FloriaStreamSeek(AStream, OldPos);
  end;
end;

function TFloriaWebPReader.Format(): TFloriaImageFormat;
begin
  Result := fifWebP;
end;

procedure TFloriaWebPReader.ReadImage(AStream: TInputStream; AImage: TFloriaImage);
var
  DataSize: Int64;
  Buffer: PByte;
  W, H: Int32;
  Pixels: PByte;
begin
  if not Assigned(AStream) or (FloriaStreamGetSize(AStream) <= 0) then
  begin
    AImage.Allocate(0, 0);
    Exit;
  end;

  DataSize := FloriaStreamGetSize(AStream) - FloriaStreamGetPos(AStream);
  if DataSize < 12 then
  begin
    AImage.Allocate(0, 0);
    Exit;
  end;

  Buffer := GetMem(DataSize);
  try
    FloriaStreamReadBuffer(AStream, Buffer, DataSize);
    W := 0;
    H := 0;
    Pixels := Floria.Image.WebP.Dec.WebPDecodeBGRA(Buffer, UInt(DataSize), W, H);
    if (Pixels = nil) or (W <= 0) or (H <= 0) then
      raise Exception.Create('Failed to decode WebP image stream');

    try
      AImage.Allocate(W, H, fpfBGRA32);
      if AImage.PixelBuffer <> nil then
        Move(Pixels^, PByte(AImage.PixelBuffer)^, W * H * 4);
      AImage.IsPremultiplied := False;
    finally
      Floria.Image.WebP.Dec.WebPFree(Pixels);
    end;
  finally
    if Buffer <> nil then
      FreeMem(Buffer);
  end;
end;

// ============================================================================
// TFloriaWebPWriter
// ============================================================================

constructor TFloriaWebPWriter.Create();
begin
  inherited Create();
  FQuality := 85.0;
  FLossy := False;
end;

function TFloriaWebPWriter.Format(): TFloriaImageFormat;
begin
  Result := fifWebP;
end;

procedure TFloriaWebPWriter.WriteImage(AStream: TOutputStream; AImage: TFloriaImage);
var
  OutData: PByte;
  OutSize: Int32;
  Ok: Boolean;
  SrcImg: TFloriaImage;
begin
  if not Assigned(AStream) or not Assigned(AImage) then Exit;
  if (AImage.Width <= 0) or (AImage.Height <= 0) or (AImage.PixelBuffer = nil) then Exit;

  SrcImg := AImage;
  if AImage.IsPremultiplied then
  begin
    SrcImg := AImage.Clone();
    SrcImg.DemultiplyAlpha();
  end;

  try
    OutData := nil;
    OutSize := 0;

    if not FLossy then
      Ok := Floria.Image.WebP.Enc.WebPEncodeLosslessBGRA(
        PByte(SrcImg.PixelBuffer),
        SrcImg.Width,
        SrcImg.Height,
        SrcImg.Stride,
        OutData,
        OutSize
      )
    else
    begin
      if FQuality <= 0.0 then
        FQuality := 85.0;
      Ok := Floria.Image.WebP.Enc.WebPEncodeBGRA(
        PByte(SrcImg.PixelBuffer),
        SrcImg.Width,
        SrcImg.Height,
        SrcImg.Stride,
        FQuality,
        OutData,
        OutSize
      );
    end;

    if not Ok or (OutSize <= 0) or (OutData = nil) then
      raise Exception.Create('Failed to encode WebP image');

    try
      FloriaStreamWriteBuffer(AStream, OutData, OutSize);
    finally
      FreeMem(OutData);
    end;
  finally
    SrcImg := nil;
  end;
end;

initialization
  RegisterImageReader(TFloriaWebPReader.Create());
  RegisterImageWriter(fifWebP, TFloriaWebPWriter.Create());

end.
