unit Floria.Image.BMP;

// Floria.Image.BMP
// ================
// Pure Object Pascal BMP image decoder and encoder.
// Zero external dependencies; no FCL-Image required.
//
// Supports:
// - Reading 24-bit BGR, 32-bit BGRA, and 8-bit indexed BMP.
// - Top-down and bottom-up row orientations.
// - Writing 32-bit BGRA and 24-bit BGR BMP images.


interface

uses
  Classes, SysUtils, Streams,
  Floria.Blend,
  Floria.Image.Core;

type
  // Standard BMP headers
  TBitmapFileHeader = packed record
    bfType      : UInt16;      // 'BM' ($4D42)
    bfSize      : UInt32;  // Total file size
    bfReserved1 : UInt16;      // 0
    bfReserved2 : UInt16;      // 0
    bfOffBits   : UInt32;  // Offset from beginning to pixel bits
  end;

  TBitmapInfoHeader = packed record
    biSize          : UInt32; // 40
    biWidth         : Int32;
    biHeight        : Int32;  // Positive = bottom-up, negative = top-down
    biPlanes        : UInt16;     // 1
    biBitCount      : UInt16;     // 1, 4, 8, 16, 24, 32
    biCompression   : UInt32; // 0 = BI_RGB
    biSizeImage     : UInt32;
    biXPelsPerMeter : Int32;
    biYPelsPerMeter : Int32;
    biClrUsed       : UInt32;
    biClrImportant  : UInt32;
  end;

  TRgbQuad = packed record
    b : Byte;
    g : Byte;
    r : Byte;
    reserved : Byte;
  end;

  // BMP Reader Codec
  TFloriaBMPReader = class(TFloriaImageReader)
  public
    function CanRead(AStream: TInputStream): Boolean; override;
    function Format(): TFloriaImageFormat; override;
    procedure ReadImage(AStream: TInputStream; AImage: TFloriaImage); override;
  end;

  // BMP Writer Codec
  TFloriaBMPWriter = class(TFloriaImageWriter)
  public
    function Format(): TFloriaImageFormat; override;
    procedure WriteImage(AStream: TOutputStream; AImage: TFloriaImage); override;
  end;

implementation

// ============================================================================
// TFloriaBMPReader
// ============================================================================

function TFloriaBMPReader.CanRead(AStream: TInputStream): Boolean;
var
  Magic: UInt16;
  OldPos: Int64;
begin
  Result := False;
  if not Assigned(AStream) or (FloriaStreamGetSize(AStream) - FloriaStreamGetPos(AStream) < 2) then Exit;

  OldPos := FloriaStreamGetPos(AStream);
  try
    Magic := 0;
    if FloriaStreamReadExact(AStream, @Magic, 2) then
      Result := (Magic = $4D42); // 'BM'
  finally
    FloriaStreamSeek(AStream, OldPos);
  end;
end;

function TFloriaBMPReader.Format(): TFloriaImageFormat;
begin
  Result := fifBMP;
end;

procedure TFloriaBMPReader.ReadImage(AStream: TInputStream; AImage: TFloriaImage);
var
  FileHdr: TBitmapFileHeader;
  InfoHdr: TBitmapInfoHeader;
  StartPos: Int64;
  W, H: Int32;
  IsTopDown: Boolean;
  Row, X: Int32;
  DstRow: PBgraPixel;
  RowBytes, PadBytes: Int32;
  Buf24: array of Byte;
  Palette: array[0..255] of TRgbQuad;
  NumColors: Int32;
  PalIdx: Byte;
  RowBuf: array of Byte;
begin
  StartPos := FloriaStreamGetPos(AStream);
  if not FloriaStreamReadExact(AStream, @FileHdr, SizeOf(FileHdr)) then
    raise Exception.Create('Malformed BMP: premature end of file header');

  if FileHdr.bfType <> $4D42 then
    raise Exception.Create('Invalid BMP signature');

  if not FloriaStreamReadExact(AStream, @InfoHdr, SizeOf(InfoHdr)) then
    raise Exception.Create('Malformed BMP: premature end of info header');

  W := InfoHdr.biWidth;
  H := Abs(InfoHdr.biHeight);
  IsTopDown := (InfoHdr.biHeight < 0);

  if (W <= 0) or (H <= 0) then
  begin
    AImage.Allocate(0, 0);
    Exit;
  end;

  // Read palette if 8-bit
  if InfoHdr.biBitCount = 8 then
  begin
    NumColors := InfoHdr.biClrUsed;
    if NumColors = 0 then NumColors := 256;
    if NumColors > 256 then NumColors := 256;
    FillByte(Palette, SizeOf(Palette), 0);
    FloriaStreamReadExact(AStream, @Palette[0], NumColors * SizeOf(TRgbQuad));
  end;

  // Seek to pixel bits offset
  if FileHdr.bfOffBits > 0 then
    FloriaStreamSeek(AStream, StartPos + FileHdr.bfOffBits);

  AImage.Allocate(W, H, fpfBGRA32);

  case InfoHdr.biBitCount of
    32:
    begin
      // 32-bit BGRA: directly read row by row
      for Row := 0 to H - 1 do
      begin
        if IsTopDown then
          DstRow := PBgraPixel(AImage.Scanline[Row])
        else
          DstRow := PBgraPixel(AImage.Scanline[H - 1 - Row]);

        FloriaStreamReadBuffer(AStream, DstRow, W * 4);
      end;
    end;

    24:
    begin
      // 24-bit BGR: padded to 4-byte boundary
      RowBytes := W * 3;
      PadBytes := ((RowBytes + 3) div 4) * 4 - RowBytes;
      SetLength(Buf24, RowBytes + PadBytes);

      for Row := 0 to H - 1 do
      begin
        if IsTopDown then
          DstRow := PBgraPixel(AImage.Scanline[Row])
        else
          DstRow := PBgraPixel(AImage.Scanline[H - 1 - Row]);

        FloriaStreamReadBuffer(AStream, @Buf24[0], Length(Buf24));

        for X := 0 to W - 1 do
        begin
          DstRow^.B := Buf24[X * 3 + 0];
          DstRow^.G := Buf24[X * 3 + 1];
          DstRow^.R := Buf24[X * 3 + 2];
          DstRow^.A := 255;
          Inc(DstRow);
        end;
      end;
    end;

    8:
    begin
      // 8-bit indexed: padded to 4-byte boundary
      RowBytes := W;
      PadBytes := ((RowBytes + 3) div 4) * 4 - RowBytes;
      SetLength(RowBuf, RowBytes + PadBytes);

      for Row := 0 to H - 1 do
      begin
        if IsTopDown then
          DstRow := PBgraPixel(AImage.Scanline[Row])
        else
          DstRow := PBgraPixel(AImage.Scanline[H - 1 - Row]);

        FloriaStreamReadBuffer(AStream, @RowBuf[0], Length(RowBuf));

        for X := 0 to W - 1 do
        begin
          PalIdx := RowBuf[X];
          DstRow^.B := Palette[PalIdx].b;
          DstRow^.G := Palette[PalIdx].g;
          DstRow^.R := Palette[PalIdx].r;
          DstRow^.A := 255;
          Inc(DstRow);
        end;
      end;
    end;
  else
    raise Exception.CreateFmt('Unsupported BMP bit depth: %d bits per pixel', [InfoHdr.biBitCount]);
  end;
end;

// ============================================================================
// TFloriaBMPWriter
// ============================================================================

function TFloriaBMPWriter.Format(): TFloriaImageFormat;
begin
  Result := fifBMP;
end;

procedure TFloriaBMPWriter.WriteImage(AStream: TOutputStream; AImage: TFloriaImage);
var
  FileHdr: TBitmapFileHeader;
  InfoHdr: TBitmapInfoHeader;
  W, H: Int32;
  Row: Int32;
  SrcRow: Pointer;
begin
  if (AImage = nil) or (AImage.Width <= 0) or (AImage.Height <= 0) then Exit;

  W := AImage.Width;
  H := AImage.Height;

  FillByte(FileHdr, SizeOf(FileHdr), 0);
  FileHdr.bfType := $4D42; // 'BM'
  FileHdr.bfOffBits := SizeOf(TBitmapFileHeader) + SizeOf(TBitmapInfoHeader); // 54
  FileHdr.bfSize := FileHdr.bfOffBits + UInt32(W * H * 4);

  FillByte(InfoHdr, SizeOf(InfoHdr), 0);
  InfoHdr.biSize := SizeOf(TBitmapInfoHeader); // 40
  InfoHdr.biWidth := W;
  InfoHdr.biHeight := H; // Standard bottom-up
  InfoHdr.biPlanes := 1;
  InfoHdr.biBitCount := 32; // 32-bit BGRA
  InfoHdr.biCompression := 0; // BI_RGB
  InfoHdr.biSizeImage := W * H * 4;

  FloriaStreamWriteBuffer(AStream, @FileHdr, SizeOf(FileHdr));
  FloriaStreamWriteBuffer(AStream, @InfoHdr, SizeOf(InfoHdr));

  // Write pixels bottom-up
  for Row := H - 1 downto 0 do
  begin
    SrcRow := AImage.Scanline[Row];
    FloriaStreamWriteBuffer(AStream, SrcRow, W * 4);
  end;
end;

initialization
  RegisterImageReader(TFloriaBMPReader.Create());
  RegisterImageWriter(fifBMP, TFloriaBMPWriter.Create());

end.
