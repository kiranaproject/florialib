unit Floria.Image.PNG;

// Floria.Image.PNG
// ================
// Pure Object Pascal PNG image decoder and encoder.
// Uses Floria.Compression.Zlib, Floria.Hash.CRC, and Floria.Hash.Adler for RFC 1950/1951
// streaming compression. Zero external dependencies.
//
// Supports:
// - Reading RGBA (32-bit), RGB (24-bit), Grayscale+Alpha, Grayscale, and Indexed PNG.
// - All 5 standard PNG scanline reconstruction filters (None, Sub, Up, Average, Paeth).
// - Writing standard 32-bit RGBA PNG images with LZ77 Deflate compression.


interface

uses
  Classes, SysUtils, Streams,
  Floria.Blend,
  Floria.Image.Core,
  Floria.Hash.CRC,
  Floria.Compression.Deflate,
  Floria.Compression.Zlib;

type
  // PNG and APNG Reader Codec
  TFloriaPNGReader = class(TFloriaAnimatedReader)
  public
    function CanRead(AStream: TInputStream): Boolean; override;
    function CanReadAnimation(AStream: TInputStream): Boolean; override;
    function Format(): TFloriaImageFormat; override;
    procedure ReadImage(AStream: TInputStream; AImage: TFloriaImage); override;
    procedure ReadAnimation(AStream: TInputStream; AAnim: TFloriaAnimatedImage); override;
  end;

  // PNG Writer Codec
  TFloriaPNGWriter = class(TFloriaImageWriter)
  public
    function Format(): TFloriaImageFormat; override;
    procedure WriteImage(AStream: TOutputStream; AImage: TFloriaImage); override;
  end;

implementation

const
  PNG_SIGNATURE: array[0..7] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A);

function ChunkIs(const CT: array of Byte; const S: string): Boolean;
begin
  Result := (Length(CT) = 4) and (Length(S) = 4) and
            (CT[0] = Byte(Ord(S[0]))) and (CT[1] = Byte(Ord(S[1]))) and
            (CT[2] = Byte(Ord(S[2]))) and (CT[3] = Byte(Ord(S[3])));
end;

procedure CopyStreamBytes(ASrc: TInputStream; ADst: TMemoryOutputStream; ACount: Int64);
var
  Buf: array[0..4095] of Byte;
  Rem, Want: Int32;
begin
  Rem := Int32(ACount);
  while Rem > 0 do
  begin
    Want := Rem;
    if Want > 4096 then Want := 4096;
    FloriaStreamReadBuffer(ASrc, @Buf[0], Want);
    ADst.Write(@Buf[0], Want);
    Dec(Rem, Want);
  end;
end;

// ============================================================================
// Paeth Predictor & Scanline Unfiltering
// ============================================================================

function PaethPredictor(const A, B, C: Int32): Byte; inline;
var
  P, PA, PB, PC: Int32;
begin
  P := A + B - C;
  PA := Abs(P - A);
  PB := Abs(P - B);
  PC := Abs(P - C);
  if (PA <= PB) and (PA <= PC) then
    Result := Byte(A)
  else if PB <= PC then
    Result := Byte(B)
  else
    Result := Byte(C);
end;

// ============================================================================
// TFloriaPNGReader
// ============================================================================

function TFloriaPNGReader.CanRead(AStream: TInputStream): Boolean;
var
  Sig: array[0..7] of Byte;
  OldPos: Int64;
begin
  Result := False;
  if not Assigned(AStream) or (FloriaStreamGetSize(AStream) - FloriaStreamGetPos(AStream) < 8) then Exit;

  OldPos := FloriaStreamGetPos(AStream);
  try
    if FloriaStreamReadExact(AStream, @Sig[0], 8) then
      Result := FloriaCompareMem(@Sig[0], @PNG_SIGNATURE[0], 8);
  finally
    FloriaStreamSeek(AStream, OldPos);
  end;
end;

function TFloriaPNGReader.CanReadAnimation(AStream: TInputStream): Boolean;
var
  Sig: array[0..7] of Byte;
  ChunkLen: UInt32;
  ChunkType: array[0..3] of Byte;
  OldPos: Int64;
begin
  Result := False;
  if not Assigned(AStream) or (FloriaStreamGetSize(AStream) - FloriaStreamGetPos(AStream) < 8) then Exit;

  OldPos := FloriaStreamGetPos(AStream);
  try
    if not FloriaStreamReadExact(AStream, @Sig[0], 8) then Exit;
    if not FloriaCompareMem(@Sig[0], @PNG_SIGNATURE[0], 8) then Exit;

    while FloriaStreamGetPos(AStream) < FloriaStreamGetSize(AStream) do
    begin
      if not FloriaStreamReadExact(AStream, @ChunkLen, 4) then Break;
      ChunkLen := BEtoN(ChunkLen);
      if not FloriaStreamReadExact(AStream, @ChunkType[0], 4) then Break;

      if ChunkIs(ChunkType, 'acTL') then
      begin
        Result := True;
        Exit;
      end;

      if ChunkIs(ChunkType, 'IDAT') or ChunkIs(ChunkType, 'IEND') then
        Break;

      FloriaStreamSeekRel(AStream, Int64(ChunkLen) + 4);
    end;
  finally
    FloriaStreamSeek(AStream, OldPos);
  end;
end;

function TFloriaPNGReader.Format(): TFloriaImageFormat;
begin
  Result := fifPNG;
end;

function DecodePNGScanlines(const CompressedData: Pointer; const CompressedSize: Int32;
                            const W, H: Int32;
                            const BitDepth, ColorType: Byte;
                            const HasPalette: Boolean;
                            const Palette: array of TRgbaPixel;
                            const HasTrnsKey: Boolean;
                            const TrnsGray, TrnsR, TrnsG, TrnsB: UInt16): TFloriaImage;
var
  Bpp: Int32;
  BitsPerPixel: Int32;
  RowBytes: Int32;
  Uncompressed: TBytes;
  PriorRow, CurrentRow: array of Byte;
  FilterType: Byte;
  Row, X, SrcIdx: Int32;
  A, B, C: Byte;
  DstPixel: PBgraPixel;
  PalIdx: Int32;
  Sample, MaxSample: Int32;
  RawGray, RawR, RawG, RawB: Int32;

  function SampleAt(const AX: Int32): Int32;
  var
    ByteIdx, BitShift: Int32;
  begin
    if BitDepth = 8 then
      Exit(CurrentRow[AX])
    else if BitDepth = 16 then
      Exit(CurrentRow[AX * 2]);
    ByteIdx := (AX * BitDepth) div 8;
    BitShift := 8 - BitDepth - ((AX * BitDepth) mod 8);
    Result := (Int32(CurrentRow[ByteIdx]) shr BitShift) and ((1 shl BitDepth) - 1);
  end;

begin
  Result := nil;
  if (W <= 0) or (H <= 0) or (CompressedData = nil) or (CompressedSize <= 0) then Exit;

  case ColorType of
    0: if not (BitDepth in [1, 2, 4, 8, 16]) then Exit;
    2: if not (BitDepth in [8, 16]) then Exit;
    3: if not (BitDepth in [1, 2, 4, 8]) then Exit;
    4: if not (BitDepth in [8, 16]) then Exit;
    6: if not (BitDepth in [8, 16]) then Exit;
  else
    Exit;
  end;

  case ColorType of
    0: BitsPerPixel := BitDepth; // Gray
    2: BitsPerPixel := BitDepth * 3; // RGB
    3: BitsPerPixel := BitDepth; // Palette
    4: BitsPerPixel := BitDepth * 2; // Gray + Alpha
    6: BitsPerPixel := BitDepth * 4; // RGBA
  end;

  Bpp := (BitsPerPixel + 7) div 8;
  if Bpp < 1 then Bpp := 1;
  RowBytes := (W * BitsPerPixel + 7) div 8;
  Uncompressed := ZlibDecompress(CompressedData, CompressedSize, H * (RowBytes + 1));
  if Length(Uncompressed) < H * (RowBytes + 1) then Exit;
  MaxSample := (1 shl BitDepth) - 1;
  if BitDepth >= 8 then MaxSample := 255;

  Result := TFloriaImage.Create(W, H, fpfBGRA32);
  SetLength(PriorRow, RowBytes);
  SetLength(CurrentRow, RowBytes);
  FillByte(PriorRow[0], RowBytes, 0);

  SrcIdx := 0;
  for Row := 0 to H - 1 do
  begin
    if SrcIdx >= Length(Uncompressed) then Break;
    FilterType := Uncompressed[SrcIdx];
    Inc(SrcIdx);

    for X := 0 to RowBytes - 1 do
    begin
      if X >= Bpp then A := CurrentRow[X - Bpp] else A := 0;
      B := PriorRow[X];
      if X >= Bpp then C := PriorRow[X - Bpp] else C := 0;

      case FilterType of
        0: CurrentRow[X] := Uncompressed[SrcIdx];
        1: CurrentRow[X] := Byte(Uncompressed[SrcIdx] + A);
        2: CurrentRow[X] := Byte(Uncompressed[SrcIdx] + B);
        3: CurrentRow[X] := Byte(Uncompressed[SrcIdx] + ((A + B) div 2));
        4: CurrentRow[X] := Byte(Uncompressed[SrcIdx] + PaethPredictor(A, B, C));
      else
        CurrentRow[X] := Uncompressed[SrcIdx];
      end;
      Inc(SrcIdx);
    end;

    DstPixel := PBgraPixel(Result.Scanline[Row]);
    for X := 0 to W - 1 do
    begin
      case ColorType of
        0: // Grayscale
          begin
            if BitDepth = 16 then
            begin
              RawGray := (Int32(CurrentRow[X * 2]) shl 8) or Int32(CurrentRow[X * 2 + 1]);
              Sample := CurrentRow[X * 2];
            end
            else
            begin
              RawGray := SampleAt(X);
              if BitDepth < 8 then
                Sample := (RawGray * 255) div MaxSample
              else
                Sample := RawGray;
            end;
            DstPixel^.B := Byte(Sample);
            DstPixel^.G := Byte(Sample);
            DstPixel^.R := Byte(Sample);
            if HasTrnsKey and (RawGray = Int32(TrnsGray)) then
              DstPixel^.A := 0
            else
              DstPixel^.A := 255;
          end;
        2: // RGB
          begin
            if BitDepth = 8 then
            begin
              RawR := CurrentRow[X * 3 + 0];
              RawG := CurrentRow[X * 3 + 1];
              RawB := CurrentRow[X * 3 + 2];
              DstPixel^.R := Byte(RawR);
              DstPixel^.G := Byte(RawG);
              DstPixel^.B := Byte(RawB);
            end
            else
            begin
              RawR := (Int32(CurrentRow[X * 6 + 0]) shl 8) or Int32(CurrentRow[X * 6 + 1]);
              RawG := (Int32(CurrentRow[X * 6 + 2]) shl 8) or Int32(CurrentRow[X * 6 + 3]);
              RawB := (Int32(CurrentRow[X * 6 + 4]) shl 8) or Int32(CurrentRow[X * 6 + 5]);
              DstPixel^.R := CurrentRow[X * 6 + 0];
              DstPixel^.G := CurrentRow[X * 6 + 2];
              DstPixel^.B := CurrentRow[X * 6 + 4];
            end;
            if HasTrnsKey and (RawR = Int32(TrnsR)) and
                              (RawG = Int32(TrnsG)) and
                              (RawB = Int32(TrnsB)) then
              DstPixel^.A := 0
            else
              DstPixel^.A := 255;
          end;
        3: // Indexed Palette
          begin
            PalIdx := SampleAt(X);
            if HasPalette and (PalIdx < Length(Palette)) then
            begin
              DstPixel^.R := Palette[PalIdx].R;
              DstPixel^.G := Palette[PalIdx].G;
              DstPixel^.B := Palette[PalIdx].B;
              DstPixel^.A := Palette[PalIdx].A;
            end
            else
            begin
              DstPixel^.R := Byte(PalIdx);
              DstPixel^.G := Byte(PalIdx);
              DstPixel^.B := Byte(PalIdx);
              DstPixel^.A := 255;
            end;
          end;
        4: // Gray + Alpha
          begin
            if BitDepth = 8 then
            begin
              DstPixel^.B := CurrentRow[X * 2 + 0];
              DstPixel^.G := CurrentRow[X * 2 + 0];
              DstPixel^.R := CurrentRow[X * 2 + 0];
              DstPixel^.A := CurrentRow[X * 2 + 1];
            end
            else
            begin
              DstPixel^.B := CurrentRow[X * 4 + 0];
              DstPixel^.G := CurrentRow[X * 4 + 0];
              DstPixel^.R := CurrentRow[X * 4 + 0];
              DstPixel^.A := CurrentRow[X * 4 + 2];
            end;
          end;
        6: // RGBA
          begin
            if BitDepth = 8 then
            begin
              DstPixel^.R := CurrentRow[X * 4 + 0];
              DstPixel^.G := CurrentRow[X * 4 + 1];
              DstPixel^.B := CurrentRow[X * 4 + 2];
              DstPixel^.A := CurrentRow[X * 4 + 3];
            end
            else if BitDepth = 16 then
            begin
              DstPixel^.R := CurrentRow[X * 8 + 0];
              DstPixel^.G := CurrentRow[X * 8 + 2];
              DstPixel^.B := CurrentRow[X * 8 + 4];
              DstPixel^.A := CurrentRow[X * 8 + 6];
            end
            else
            begin
              DstPixel^.R := Byte((SampleAt(X * 4) * 255) div MaxSample);
              DstPixel^.G := Byte((SampleAt(X * 4 + 1) * 255) div MaxSample);
              DstPixel^.B := Byte((SampleAt(X * 4 + 2) * 255) div MaxSample);
              DstPixel^.A := Byte((SampleAt(X * 4 + 3) * 255) div MaxSample);
            end;
          end;
      end;
      Inc(DstPixel);
    end;

    Move(CurrentRow[0], PriorRow[0], RowBytes);
  end;
end;

procedure TFloriaPNGReader.ReadImage(AStream: TInputStream; AImage: TFloriaImage);
var
  Sig: array[0..7] of Byte;
  ChunkLen: UInt32;
  ChunkType: array[0..3] of Byte;
  ChunkCRC: UInt32;
  W, H: Int32;
  BitDepth, ColorType, CompMethod, FilterMethod, Interlace: Byte;
  IDATStream: TMemoryOutputStream;
  Palette: array of TRgbaPixel;
  HasPalette: Boolean;
  HasTrnsKey: Boolean;
  TrnsGray: UInt16;
  TrnsR, TrnsG, TrnsB: UInt16;
  NumAlpha: Int32;
  X: Int32;
  Decoded: TFloriaImage;
begin
  if not FloriaStreamReadExact(AStream, @Sig[0], 8) then
    raise Exception.Create('Premature end of PNG signature');

  if not FloriaCompareMem(@Sig[0], @PNG_SIGNATURE[0], 8) then
    raise Exception.Create('Invalid PNG signature');

  W := 0; H := 0;
  BitDepth := 8; ColorType := 6; CompMethod := 0; FilterMethod := 0; Interlace := 0;
  HasPalette := False;
  HasTrnsKey := False;
  TrnsGray := 0;
  TrnsR := 0; TrnsG := 0; TrnsB := 0;
  IDATStream := TMemoryOutputStream.Create();

  try
    while FloriaStreamGetPos(AStream) < FloriaStreamGetSize(AStream) do
    begin
      if not FloriaStreamReadExact(AStream, @ChunkLen, 4) then Break;
      ChunkLen := BEtoN(ChunkLen);

      if not FloriaStreamReadExact(AStream, @ChunkType[0], 4) then Break;

      if ChunkIs(ChunkType, 'IHDR') then
      begin
        FloriaStreamReadBuffer(AStream, @W, 4); W := Int32(BEtoN(UInt32(W)));
        FloriaStreamReadBuffer(AStream, @H, 4); H := Int32(BEtoN(UInt32(H)));
        FloriaStreamReadBuffer(AStream, @BitDepth, 1);
        FloriaStreamReadBuffer(AStream, @ColorType, 1);
        FloriaStreamReadBuffer(AStream, @CompMethod, 1);
        FloriaStreamReadBuffer(AStream, @FilterMethod, 1);
        FloriaStreamReadBuffer(AStream, @Interlace, 1);
      end
      else if ChunkIs(ChunkType, 'PLTE') then
      begin
        SetLength(Palette, ChunkLen div 3);
        HasPalette := True;
        for X := 0 to High(Palette) do
        begin
          FloriaStreamReadBuffer(AStream, @Palette[X].R, 1);
          FloriaStreamReadBuffer(AStream, @Palette[X].G, 1);
          FloriaStreamReadBuffer(AStream, @Palette[X].B, 1);
          Palette[X].A := 255;
        end;
      end
      else if ChunkIs(ChunkType, 'tRNS') then
      begin
        if ColorType = 3 then
        begin
          NumAlpha := ChunkLen;
          if NumAlpha > Length(Palette) then
            NumAlpha := Length(Palette);
          for X := 0 to NumAlpha - 1 do
            FloriaStreamReadBuffer(AStream, @Palette[X].A, 1);
          if ChunkLen > UInt32(NumAlpha) then
            FloriaStreamSeekRel(AStream, ChunkLen - UInt32(NumAlpha));
        end
        else if ColorType = 0 then
        begin
          if ChunkLen >= 2 then
          begin
            HasTrnsKey := True;
            FloriaStreamReadBuffer(AStream, @TrnsGray, 2);
            TrnsGray := BEtoN(TrnsGray);
            if ChunkLen > 2 then
              FloriaStreamSeekRel(AStream, ChunkLen - 2);
          end
          else
            FloriaStreamSeekRel(AStream, ChunkLen);
        end
        else if ColorType = 2 then
        begin
          if ChunkLen >= 6 then
          begin
            HasTrnsKey := True;
            FloriaStreamReadBuffer(AStream, @TrnsR, 2); TrnsR := BEtoN(TrnsR);
            FloriaStreamReadBuffer(AStream, @TrnsG, 2); TrnsG := BEtoN(TrnsG);
            FloriaStreamReadBuffer(AStream, @TrnsB, 2); TrnsB := BEtoN(TrnsB);
            if ChunkLen > 6 then
              FloriaStreamSeekRel(AStream, ChunkLen - 6);
          end
          else
            FloriaStreamSeekRel(AStream, ChunkLen);
        end
        else
          FloriaStreamSeekRel(AStream, ChunkLen);
      end
      else if ChunkIs(ChunkType, 'IDAT') then
      begin
        CopyStreamBytes(AStream, IDATStream, ChunkLen);
      end
      else if ChunkIs(ChunkType, 'IEND') then
      begin
        FloriaStreamReadBuffer(AStream, @ChunkCRC, 4);
        Break;
      end
      else
      begin
        FloriaStreamSeekRel(AStream, ChunkLen);
      end;

      FloriaStreamReadBuffer(AStream, @ChunkCRC, 4);
    end;

    if (W <= 0) or (H <= 0) or (IDATStream.FSize = 0) then
    begin
      AImage.Allocate(0, 0);
      Exit;
    end;

    Decoded := DecodePNGScanlines(IDATStream.FBuf, IDATStream.FSize, W, H,
                                  BitDepth, ColorType,
                                  HasPalette, Palette, HasTrnsKey, TrnsGray, TrnsR, TrnsG, TrnsB);
    if Assigned(Decoded) then
    begin
      AImage.Allocate(W, H, fpfBGRA32);
      AImage.CopyFrom(Decoded, 0, 0, 0, 0, W, H);
      Decoded := nil;
    end
    else
      AImage.Allocate(0, 0);

  finally
    IDATStream := nil;
  end;
end;

procedure TFloriaPNGReader.ReadAnimation(AStream: TInputStream; AAnim: TFloriaAnimatedImage);
var
  Sig: array[0..7] of Byte;
  ChunkLen: UInt32;
  ChunkType: array[0..3] of Byte;
  ChunkCRC: UInt32;
  W, H: Int32;
  BitDepth, ColorType, CompMethod, FilterMethod, Interlace: Byte;
  Palette: array of TRgbaPixel;
  HasPalette: Boolean;
  HasTrnsKey: Boolean;
  TrnsGray: UInt16;
  TrnsR, TrnsG, TrnsB: UInt16;
  NumAlpha: Int32;
  X: Int32;

  HasAnimation: Boolean;
  NumFrames, NumPlays: UInt32;

  HasFcTL: Boolean;
  FrameW, FrameH, FrameX, FrameY: UInt32;
  DelayNum, DelayDen: UInt16;
  DisposeOp, BlendOp: Byte;
  FrameDelayMs: UInt32;
  FrameDisposal: TFloriaDisposalMethod;
  FrameBlendOver: Boolean;

  FrameDataStream: TMemoryOutputStream;
  FrameImg: TFloriaImage;

  procedure FlushCurrentFrame();
  begin
    if HasFcTL and (FrameDataStream.FSize > 0) then
    begin
      FrameImg := DecodePNGScanlines(FrameDataStream.FBuf, FrameDataStream.FSize,
                                     FrameW, FrameH, BitDepth, ColorType, HasPalette, Palette,
                                     HasTrnsKey, TrnsGray, TrnsR, TrnsG, TrnsB);
      if Assigned(FrameImg) then
        AAnim.AddFrame(FrameImg, FrameDelayMs, FrameX, FrameY, FrameDisposal, FrameBlendOver);
      FrameDataStream := TMemoryOutputStream.Create();
      HasFcTL := False;
    end;
  end;

begin
  if not FloriaStreamReadExact(AStream, @Sig[0], 8) then
    raise Exception.Create('Premature end of PNG signature');

  if not FloriaCompareMem(@Sig[0], @PNG_SIGNATURE[0], 8) then
    raise Exception.Create('Invalid PNG signature');

  W := 0; H := 0;
  BitDepth := 8; ColorType := 6; CompMethod := 0; FilterMethod := 0; Interlace := 0;
  HasPalette := False;
  HasTrnsKey := False;
  TrnsGray := 0; TrnsR := 0; TrnsG := 0; TrnsB := 0;
  HasAnimation := False;
  HasFcTL := False;
  FrameW := 0; FrameH := 0; FrameX := 0; FrameY := 0;
  DelayNum := 0; DelayDen := 0;
  DisposeOp := 0; BlendOp := 0;
  FrameDelayMs := 100;
  FrameDisposal := fdmDoNotDispose;
  FrameBlendOver := False;

  FrameDataStream := TMemoryOutputStream.Create();
  try
    while FloriaStreamGetPos(AStream) < FloriaStreamGetSize(AStream) do
    begin
      if not FloriaStreamReadExact(AStream, @ChunkLen, 4) then Break;
      ChunkLen := BEtoN(ChunkLen);
      if not FloriaStreamReadExact(AStream, @ChunkType[0], 4) then Break;

      if ChunkIs(ChunkType, 'IHDR') then
      begin
        FloriaStreamReadBuffer(AStream, @W, 4); W := Int32(BEtoN(UInt32(W)));
        FloriaStreamReadBuffer(AStream, @H, 4); H := Int32(BEtoN(UInt32(H)));
        FloriaStreamReadBuffer(AStream, @BitDepth, 1);
        FloriaStreamReadBuffer(AStream, @ColorType, 1);
        FloriaStreamReadBuffer(AStream, @CompMethod, 1);
        FloriaStreamReadBuffer(AStream, @FilterMethod, 1);
        FloriaStreamReadBuffer(AStream, @Interlace, 1);

        AAnim.Width := W;
        AAnim.Height := H;
      end
      else if ChunkIs(ChunkType, 'acTL') then
      begin
        HasAnimation := True;
        FloriaStreamReadBuffer(AStream, @NumFrames, 4); NumFrames := BEtoN(NumFrames);
        FloriaStreamReadBuffer(AStream, @NumPlays, 4); NumPlays := BEtoN(NumPlays);
        AAnim.LoopCount := NumPlays;
      end
      else if ChunkIs(ChunkType, 'PLTE') then
      begin
        SetLength(Palette, ChunkLen div 3);
        HasPalette := True;
        for X := 0 to High(Palette) do
        begin
          FloriaStreamReadBuffer(AStream, @Palette[X].R, 1);
          FloriaStreamReadBuffer(AStream, @Palette[X].G, 1);
          FloriaStreamReadBuffer(AStream, @Palette[X].B, 1);
          Palette[X].A := 255;
        end;
      end
      else if ChunkIs(ChunkType, 'tRNS') then
      begin
        if ColorType = 3 then
        begin
          NumAlpha := ChunkLen;
          if NumAlpha > Length(Palette) then NumAlpha := Length(Palette);
          for X := 0 to NumAlpha - 1 do
            FloriaStreamReadBuffer(AStream, @Palette[X].A, 1);
          if ChunkLen > UInt32(NumAlpha) then
            FloriaStreamSeekRel(AStream, ChunkLen - UInt32(NumAlpha));
        end
        else if ColorType = 0 then
        begin
          if ChunkLen >= 2 then
          begin
            HasTrnsKey := True;
            FloriaStreamReadBuffer(AStream, @TrnsGray, 2); TrnsGray := BEtoN(TrnsGray);
            if ChunkLen > 2 then FloriaStreamSeekRel(AStream, ChunkLen - 2);
          end
          else FloriaStreamSeekRel(AStream, ChunkLen);
        end
        else if ColorType = 2 then
        begin
          if ChunkLen >= 6 then
          begin
            HasTrnsKey := True;
            FloriaStreamReadBuffer(AStream, @TrnsR, 2); TrnsR := BEtoN(TrnsR);
            FloriaStreamReadBuffer(AStream, @TrnsG, 2); TrnsG := BEtoN(TrnsG);
            FloriaStreamReadBuffer(AStream, @TrnsB, 2); TrnsB := BEtoN(TrnsB);
            if ChunkLen > 6 then FloriaStreamSeekRel(AStream, ChunkLen - 6);
          end
          else FloriaStreamSeekRel(AStream, ChunkLen);
        end
        else
          FloriaStreamSeekRel(AStream, ChunkLen);
      end
      else if ChunkIs(ChunkType, 'fcTL') then
      begin
        FlushCurrentFrame();

        FloriaStreamSeekRel(AStream, 4); // Sequence number
        FloriaStreamReadBuffer(AStream, @FrameW, 4); FrameW := BEtoN(FrameW);
        FloriaStreamReadBuffer(AStream, @FrameH, 4); FrameH := BEtoN(FrameH);
        FloriaStreamReadBuffer(AStream, @FrameX, 4); FrameX := BEtoN(FrameX);
        FloriaStreamReadBuffer(AStream, @FrameY, 4); FrameY := BEtoN(FrameY);
        FloriaStreamReadBuffer(AStream, @DelayNum, 2); DelayNum := BEtoN(DelayNum);
        FloriaStreamReadBuffer(AStream, @DelayDen, 2); DelayDen := BEtoN(DelayDen);
        FloriaStreamReadBuffer(AStream, @DisposeOp, 1);
        FloriaStreamReadBuffer(AStream, @BlendOp, 1);

        if DelayDen = 0 then DelayDen := 100;
        FrameDelayMs := (UInt32(DelayNum) * 1000) div DelayDen;
        if FrameDelayMs <= 10 then FrameDelayMs := 100;

        case DisposeOp of
          0: FrameDisposal := fdmDoNotDispose;
          1: FrameDisposal := fdmRestoreBackground;
          2: FrameDisposal := fdmRestorePrevious;
        else
          FrameDisposal := fdmDoNotDispose;
        end;

        FrameBlendOver := (BlendOp = 1);
        HasFcTL := True;
      end
      else if ChunkIs(ChunkType, 'IDAT') then
      begin
        if HasAnimation then
        begin
          if HasFcTL then
            CopyStreamBytes(AStream, FrameDataStream, ChunkLen)
          else
            FloriaStreamSeekRel(AStream, ChunkLen);
        end
        else
          CopyStreamBytes(AStream, FrameDataStream, ChunkLen);
      end
      else if ChunkIs(ChunkType, 'fdAT') then
      begin
        if ChunkLen >= 4 then
        begin
          FloriaStreamSeekRel(AStream, 4); // Skip 4-byte sequence number
          CopyStreamBytes(AStream, FrameDataStream, ChunkLen - 4);
        end
        else
          FloriaStreamSeekRel(AStream, ChunkLen);
      end
      else if ChunkIs(ChunkType, 'IEND') then
      begin
        FlushCurrentFrame();
        FloriaStreamReadBuffer(AStream, @ChunkCRC, 4);
        Break;
      end
      else
        FloriaStreamSeekRel(AStream, ChunkLen);

      FloriaStreamReadBuffer(AStream, @ChunkCRC, 4);
    end;

    if not HasAnimation and (FrameDataStream.FSize > 0) and (W > 0) and (H > 0) then
    begin
      FrameImg := DecodePNGScanlines(FrameDataStream.FBuf, FrameDataStream.FSize,
                                     W, H, BitDepth, ColorType, HasPalette, Palette,
                                     HasTrnsKey, TrnsGray, TrnsR, TrnsG, TrnsB);
      if Assigned(FrameImg) then
        AAnim.AddFrame(FrameImg, 100, 0, 0, fdmDoNotDispose, False);
    end;
  finally
    FrameDataStream := nil;
  end;
end;

// ============================================================================
// TFloriaPNGWriter
// ============================================================================

function TFloriaPNGWriter.Format(): TFloriaImageFormat;
begin
  Result := fifPNG;
end;

procedure WriteChunk(AStream: TOutputStream; const AType: string; const AData: Pointer; const ALength: UInt32);
var
  LenBE, CRCVal: UInt32;
  TypeBytes: array[0..3] of Byte;
begin
  LenBE := NtoBE(ALength);
  FloriaStreamWriteBuffer(AStream, @LenBE, 4);

  TypeBytes[0] := Ord(AType[0]);
  TypeBytes[1] := Ord(AType[1]);
  TypeBytes[2] := Ord(AType[2]);
  TypeBytes[3] := Ord(AType[3]);
  FloriaStreamWriteBuffer(AStream, @TypeBytes[0], 4);

  CRCVal := UpdateCRC32(0, @TypeBytes[0], 4);
  if ALength > 0 then
  begin
    FloriaStreamWriteBuffer(AStream, AData, ALength);
    CRCVal := UpdateCRC32(CRCVal, AData, ALength);
  end;

  CRCVal := NtoBE(CRCVal);
  FloriaStreamWriteBuffer(AStream, @CRCVal, 4);
end;

procedure TFloriaPNGWriter.WriteImage(AStream: TOutputStream; AImage: TFloriaImage);
type
  PUInt32 = ^UInt32;
var
  W, H: Int32;
  IHDRData: array[0..12] of Byte;
  RawScanlines: TMemoryOutputStream;
  FilterByte: Byte;
  Y, X: Int32;
  SrcPixel: PBgraPixel;
  PixelRGBA: array[0..3] of Byte;
  IDATData: TBytes;
begin
  if (AImage = nil) or (AImage.Width <= 0) or (AImage.Height <= 0) then Exit;

  W := AImage.Width;
  H := AImage.Height;

  // 1. Write PNG Signature
  FloriaStreamWriteBuffer(AStream, @PNG_SIGNATURE[0], 8);

  // 2. Write IHDR Chunk
  PUInt32(@IHDRData[0])^ := NtoBE(UInt32(W));
  PUInt32(@IHDRData[4])^ := NtoBE(UInt32(H));
  IHDRData[8] := 8;  // 8-bit depth
  IHDRData[9] := 6;  // ColorType 6 (RGBA)
  IHDRData[10] := 0; // Compression (Deflate)
  IHDRData[11] := 0; // Filter method
  IHDRData[12] := 0; // Interlace (None)
  WriteChunk(AStream, 'IHDR', @IHDRData[0], 13);

  // 3. Prepare Raw Filtered Scanlines
  RawScanlines := TMemoryOutputStream.Create();
  try
    FilterByte := 0; // Filter 0: None
    for Y := 0 to H - 1 do
    begin
      RawScanlines.Write(@FilterByte, 1);
      SrcPixel := PBgraPixel(AImage.Scanline[Y]);
      for X := 0 to W - 1 do
      begin
        if AImage.IsPremultiplied and (SrcPixel^.A > 0) and (SrcPixel^.A < 255) then
        begin
          PixelRGBA[0] := (SrcPixel^.R * 255) div SrcPixel^.A;
          if PixelRGBA[0] > 255 then PixelRGBA[0] := 255;
          PixelRGBA[1] := (SrcPixel^.G * 255) div SrcPixel^.A;
          if PixelRGBA[1] > 255 then PixelRGBA[1] := 255;
          PixelRGBA[2] := (SrcPixel^.B * 255) div SrcPixel^.A;
          if PixelRGBA[2] > 255 then PixelRGBA[2] := 255;
        end
        else
        begin
          PixelRGBA[0] := SrcPixel^.R;
          PixelRGBA[1] := SrcPixel^.G;
          PixelRGBA[2] := SrcPixel^.B;
        end;
        PixelRGBA[3] := SrcPixel^.A;
        RawScanlines.Write(@PixelRGBA[0], 4);
        Inc(SrcPixel);
      end;
    end;

    // 4. Compress IDAT with Zlib LZ77 Deflate
    IDATData := ZlibCompress(RawScanlines.FBuf, RawScanlines.FSize, fclDefault);
    if Length(IDATData) > 0 then
      WriteChunk(AStream, 'IDAT', @IDATData[0], Length(IDATData))
    else
      WriteChunk(AStream, 'IDAT', nil, 0);

  finally
    RawScanlines := nil;
  end;

  // 5. Write IEND Chunk
  WriteChunk(AStream, 'IEND', nil, 0);
end;

initialization
  RegisterImageReader(TFloriaPNGReader.Create());
  RegisterAnimatedReader(TFloriaPNGReader.Create());
  RegisterImageWriter(fifPNG, TFloriaPNGWriter.Create());

end.
