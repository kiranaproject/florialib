unit Floria.Image.GIF;

// Floria.Image.GIF
// ================
// Pure Object Pascal GIF87a and GIF89a decoder with multi-frame animation support.
// Handles LZW decompression, interlacing, Global/Local Color Tables,
// Graphic Control Extensions (delays, transparency, disposal methods),
// and Netscape Application Extensions (loop counts).
//
// Zero external dependencies.


interface

uses
  Classes, SysUtils, Streams,
  Floria.Blend,
  Floria.Image.Core;

type
  TFloriaGIFReader = class(TFloriaAnimatedReader)
  public
    function CanRead(AStream: TInputStream): Boolean; override;
    function CanReadAnimation(AStream: TInputStream): Boolean; override;
    function Format(): TFloriaImageFormat; override;
    procedure ReadImage(AStream: TInputStream; AImage: TFloriaImage); override;
    procedure ReadAnimation(AStream: TInputStream; AAnim: TFloriaAnimatedImage); override;
  end;

implementation

const
  GIF_SIG_87A: array[0..5] of Byte = ($47, $49, $46, $38, $37, $61); // 'GIF87a'
  GIF_SIG_89A: array[0..5] of Byte = ($47, $49, $46, $38, $39, $61); // 'GIF89a'
  PASS_START: array[0..3] of Int32 = (0, 4, 2, 1);
  PASS_INC: array[0..3] of Int32   = (8, 8, 4, 2);

type
  TGIFColor = packed record
    R, G, B: Byte;
  end;
  TGIFPalette = array[0..255] of TGIFColor;

  TGIFBitReader = record
    Stream: TInputStream;
    BlockLen: Byte;
    BlockPos: Byte;
    BlockBuf: array[0..255] of Byte;
    BitBuf: UInt32;
    BitCount: Int32;
    EOFReached: Boolean;
    procedure Init(AStream: TInputStream);
    function ReadBits(NBits: Int32; out Value: Int32): Boolean;
    procedure SkipSubBlocks();
  end;

procedure TGIFBitReader.Init(AStream: TInputStream);
begin
  Stream := AStream;
  BlockLen := 0;
  BlockPos := 0;
  BitBuf := 0;
  BitCount := 0;
  EOFReached := False;
end;

function TGIFBitReader.ReadBits(NBits: Int32; out Value: Int32): Boolean;
var
  b: Byte;
begin
  Value := 0;
  while BitCount < NBits do
  begin
    if BlockPos >= BlockLen then
    begin
      if not FloriaStreamReadExact(Stream, @BlockLen, 1) then
      begin
        EOFReached := True;
        Exit(False);
      end;
      if BlockLen = 0 then
      begin
        EOFReached := True;
        Exit(False);
      end;
      if not FloriaStreamReadExact(Stream, @BlockBuf[0], BlockLen) then
      begin
        EOFReached := True;
        Exit(False);
      end;
      BlockPos := 0;
    end;
    b := BlockBuf[BlockPos];
    Inc(BlockPos);
    BitBuf := BitBuf or (UInt32(b) shl BitCount);
    Inc(BitCount, 8);
  end;

  Value := BitBuf and ((1 shl NBits) - 1);
  BitBuf := BitBuf shr NBits;
  Dec(BitCount, NBits);
  Result := True;
end;

procedure TGIFBitReader.SkipSubBlocks();
var
  subLen: Byte;
begin
  while FloriaStreamGetPos(Stream) < FloriaStreamGetSize(Stream) do
  begin
    if not FloriaStreamReadExact(Stream, @subLen, 1) then Break;
    if subLen = 0 then Break;
    FloriaStreamSeekRel(Stream, subLen);
  end;
end;

procedure SkipSubBlocksStream(AStream: TInputStream);
var
  subLen: Byte;
begin
  while FloriaStreamGetPos(AStream) < FloriaStreamGetSize(AStream) do
  begin
    if not FloriaStreamReadExact(AStream, @subLen, 1) then Break;
    if subLen = 0 then Break;
    FloriaStreamSeekRel(AStream, subLen);
  end;
end;

function DecodeGIFImage(AStream: TInputStream;
                        const GlobalPalette: TGIFPalette;
                        const HasGlobalPalette: Boolean;
                        const TransparentColorIndex: Int32;
                        const HasTransparency: Boolean;
                        out FrameLeft, FrameTop, FrameW, FrameH: Int32): TFloriaImage;
var
  PackedByte, MinCodeSize: Byte;
  LocalPalette: TGIFPalette;
  ActivePalette: TGIFPalette;
  HasLocalPalette, IsInterlaced: Boolean;
  LCTCount, i: Int32;
  BitReader: TGIFBitReader;
  Prefix: array[0..4095] of Int32;
  Suffix: array[0..4095] of Byte;
  Stack: array[0..4095] of Byte;
  StackPtr: Int32;
  ClearCode, EOICode, AvailCode, CodeSize, CodeMask: Int32;
  Code, OldCode, CurCode, FirstChar: Int32;
  PixelCount, TotalPixels: Int32;
  CurX, CurY, Pass: Int32;
  W16, H16, L16, T16: UInt16;

  procedure OutputPixel(const ColorIdx: Byte);
  var
    PixelCol: TBgraPixel;
  begin
    if (CurX >= 0) and (CurX < FrameW) and (CurY >= 0) and (CurY < FrameH) then
    begin
      if HasTransparency and (ColorIdx = TransparentColorIndex) then
        PixelCol := TBgraPixel.Create(0, 0, 0, 0)
      else
        PixelCol := TBgraPixel.Create(ActivePalette[ColorIdx].R, ActivePalette[ColorIdx].G, ActivePalette[ColorIdx].B, 255);
      Result.SetPixel(CurX, CurY, PixelCol);
    end;

    Inc(PixelCount);
    Inc(CurX);
    if CurX >= FrameW then
    begin
      CurX := 0;
      if IsInterlaced then
      begin
        CurY := CurY + PASS_INC[Pass];
        if (CurY >= FrameH) and (Pass < 3) then
        begin
          Inc(Pass);
          CurY := PASS_START[Pass];
        end;
      end
      else
        Inc(CurY);
    end;
  end;

begin
  Result := nil;
  FrameLeft := 0;
  FrameTop := 0;
  FrameW := 0;
  FrameH := 0;

  if not FloriaStreamReadExact(AStream, @L16, 2) then Exit;
  if not FloriaStreamReadExact(AStream, @T16, 2) then Exit;
  if not FloriaStreamReadExact(AStream, @W16, 2) then Exit;
  if not FloriaStreamReadExact(AStream, @H16, 2) then Exit;
  if not FloriaStreamReadExact(AStream, @PackedByte, 1) then Exit;

  FrameLeft := L16;
  FrameTop := T16;
  FrameW := W16;
  FrameH := H16;

  HasLocalPalette := (PackedByte and $80) <> 0;
  IsInterlaced := (PackedByte and $40) <> 0;

  if HasLocalPalette then
  begin
    LCTCount := 1 shl ((PackedByte and 7) + 1);
    FillByte(LocalPalette, SizeOf(LocalPalette), 0);
    FloriaStreamReadBuffer(AStream, @LocalPalette[0], LCTCount * 3);
    ActivePalette := LocalPalette;
  end
  else if HasGlobalPalette then
    ActivePalette := GlobalPalette
  else
    FillByte(ActivePalette, SizeOf(ActivePalette), 0);

  if not FloriaStreamReadExact(AStream, @MinCodeSize, 1) then Exit;
  if (MinCodeSize < 2) or (MinCodeSize > 11) or (FrameW <= 0) or (FrameH <= 0) then
  begin
    SkipSubBlocksStream(AStream);
    Exit;
  end;

  Result := TFloriaImage.Create(FrameW, FrameH, fpfBGRA32);
  Result.Clear(0, 0, 0, 0);

  ClearCode := 1 shl MinCodeSize;
  EOICode := ClearCode + 1;
  AvailCode := ClearCode + 2;
  CodeSize := MinCodeSize + 1;
  CodeMask := (1 shl CodeSize) - 1;
  OldCode := -1;
  FirstChar := 0;

  for i := 0 to ClearCode - 1 do
  begin
    Prefix[i] := -1;
    Suffix[i] := Byte(i);
  end;

  BitReader.Init(AStream);
  TotalPixels := FrameW * FrameH;
  PixelCount := 0;
  CurX := 0;
  CurY := 0;
  Pass := 0;
  StackPtr := 0;

  while PixelCount < TotalPixels do
  begin
    if not BitReader.ReadBits(CodeSize, Code) then Break;
    if Code = EOICode then Break;

    if Code = ClearCode then
    begin
      CodeSize := MinCodeSize + 1;
      CodeMask := (1 shl CodeSize) - 1;
      AvailCode := ClearCode + 2;
      OldCode := -1;
      Continue;
    end;

    if OldCode = -1 then
    begin
      if Code < 4096 then
      begin
        FirstChar := Suffix[Code];
        OutputPixel(Byte(FirstChar));
        OldCode := Code;
      end;
      Continue;
    end;

    CurCode := Code;
    if CurCode >= AvailCode then
    begin
      Stack[StackPtr] := Byte(FirstChar);
      Inc(StackPtr);
      CurCode := OldCode;
    end;

    while (CurCode >= ClearCode) and (CurCode < 4096) do
    begin
      Stack[StackPtr] := Suffix[CurCode];
      Inc(StackPtr);
      CurCode := Prefix[CurCode];
    end;

    if CurCode < 4096 then
    begin
      FirstChar := Suffix[CurCode];
      Stack[StackPtr] := Byte(FirstChar);
      Inc(StackPtr);
    end;

    if AvailCode < 4096 then
    begin
      Prefix[AvailCode] := OldCode;
      Suffix[AvailCode] := Byte(FirstChar);
      Inc(AvailCode);
      if (AvailCode > CodeMask) and (CodeSize < 12) then
      begin
        Inc(CodeSize);
        CodeMask := (1 shl CodeSize) - 1;
      end;
    end;
    OldCode := Code;

    while StackPtr > 0 do
    begin
      Dec(StackPtr);
      OutputPixel(Stack[StackPtr]);
      if PixelCount >= TotalPixels then Break;
    end;
  end;

  BitReader.SkipSubBlocks();
end;

procedure InternalReadGIF(AStream: TInputStream; AAnim: TFloriaAnimatedImage; AImageOnly: TFloriaImage);
var
  Header: array[0..5] of Byte;
  W16, H16: UInt16;
  ScreenW, ScreenH: Int32;
  PackedByte, BgColorIdx, AspectRatio: Byte;
  HasGCT: Boolean;
  GCTCount: Int32;
  GlobalPalette: TGIFPalette;
  BlockType, ExtType, BlockSize, GCEPacked, GCETransIdx, SubLen, SubCode: Byte;
  GCEDelay: UInt16;
  CurDelayMs: UInt32;
  CurDisposal: TFloriaDisposalMethod;
  HasTransparency: Boolean;
  TransparentIdx: Int32;
  FrameLeft, FrameTop, FrameW, FrameH: Int32;
  FrameImg: TFloriaImage;
  AppID: array[0..10] of Byte;
  LoopCnt: UInt16;
begin
  if not FloriaStreamReadExact(AStream, @Header[0], 6) then Exit;
  if not ((FloriaCompareMem(@Header[0], @GIF_SIG_87A[0], 6)) or (FloriaCompareMem(@Header[0], @GIF_SIG_89A[0], 6))) then
    Exit;

  if not FloriaStreamReadExact(AStream, @W16, 2) then Exit;
  if not FloriaStreamReadExact(AStream, @H16, 2) then Exit;
  if not FloriaStreamReadExact(AStream, @PackedByte, 1) then Exit;
  if not FloriaStreamReadExact(AStream, @BgColorIdx, 1) then Exit;
  if not FloriaStreamReadExact(AStream, @AspectRatio, 1) then Exit;

  ScreenW := W16;
  ScreenH := H16;
  HasGCT := (PackedByte and $80) <> 0;

  FillByte(GlobalPalette, SizeOf(GlobalPalette), 0);
  if HasGCT then
  begin
    GCTCount := 1 shl ((PackedByte and 7) + 1);
    FloriaStreamReadBuffer(AStream, @GlobalPalette[0], GCTCount * 3);
  end;

  if Assigned(AAnim) then
  begin
    AAnim.Width := ScreenW;
    AAnim.Height := ScreenH;
    AAnim.LoopCount := 0;
  end;

  CurDelayMs := 100;
  CurDisposal := fdmDoNotDispose;
  HasTransparency := False;
  TransparentIdx := -1;

  while FloriaStreamGetPos(AStream) < FloriaStreamGetSize(AStream) do
  begin
    if not FloriaStreamReadExact(AStream, @BlockType, 1) then Break;

    if BlockType = $21 then // Extension
    begin
      if not FloriaStreamReadExact(AStream, @ExtType, 1) then Break;

      if ExtType = $F9 then // Graphic Control Extension
      begin
        if not FloriaStreamReadExact(AStream, @BlockSize, 1) then Break;
        if BlockSize >= 4 then
        begin
          FloriaStreamReadBuffer(AStream, @GCEPacked, 1);
          FloriaStreamReadBuffer(AStream, @GCEDelay, 2);
          FloriaStreamReadBuffer(AStream, @GCETransIdx, 1);
          if BlockSize > 4 then
            FloriaStreamSeekRel(AStream, BlockSize - 4);

          CurDelayMs := UInt32(GCEDelay) * 10;
          if CurDelayMs <= 10 then
            CurDelayMs := 100;

          HasTransparency := (GCEPacked and 1) <> 0;
          if HasTransparency then
            TransparentIdx := GCETransIdx
          else
            TransparentIdx := -1;

          case (GCEPacked shr 2) and 7 of
            0, 1: CurDisposal := fdmDoNotDispose;
            2: CurDisposal := fdmRestoreBackground;
            3: CurDisposal := fdmRestorePrevious;
          else
            CurDisposal := fdmDoNotDispose;
          end;
        end
        else
          FloriaStreamSeekRel(AStream, BlockSize);

        // Consume terminator
        SkipSubBlocksStream(AStream);
      end
      else if ExtType = $FF then // Application Extension
      begin
        if not FloriaStreamReadExact(AStream, @BlockSize, 1) then Break;
        if BlockSize = 11 then
        begin
          FloriaStreamReadBuffer(AStream, @AppID[0], 11);
          if FloriaCompareMem(@AppID[0], PChar('NETSCAPE2.0'), 11) or FloriaCompareMem(@AppID[0], PChar('ANIMEXTS1.0'), 11) then
          begin
            if FloriaStreamReadExact(AStream, @SubLen, 1) and (SubLen >= 3) then
            begin
              FloriaStreamReadBuffer(AStream, @SubCode, 1);
              FloriaStreamReadBuffer(AStream, @LoopCnt, 2);
              if Assigned(AAnim) and (SubCode = 1) then
                AAnim.LoopCount := LoopCnt;
              if SubLen > 3 then
                FloriaStreamSeekRel(AStream, SubLen - 3);
            end;
          end;
        end
        else
          FloriaStreamSeekRel(AStream, BlockSize);

        SkipSubBlocksStream(AStream);
      end
      else
      begin
        // Generic extension, skip sub-blocks
        if not FloriaStreamReadExact(AStream, @BlockSize, 1) then Break;
        FloriaStreamSeekRel(AStream, BlockSize);
        SkipSubBlocksStream(AStream);
      end;
    end
    else if BlockType = $2C then // Image Descriptor
    begin
      FrameImg := DecodeGIFImage(AStream, GlobalPalette, HasGCT, TransparentIdx, HasTransparency,
                                 FrameLeft, FrameTop, FrameW, FrameH);

      if Assigned(FrameImg) then
      begin
        if Assigned(AImageOnly) then
        begin
          // For static load, copy first frame directly
          AImageOnly.Allocate(ScreenW, ScreenH, fpfBGRA32);
          AImageOnly.Clear(0, 0, 0, 0);
          AImageOnly.CopyFrom(FrameImg, 0, 0, FrameLeft, FrameTop, FrameW, FrameH);
          FrameImg := nil;
          Exit;
        end;

        if Assigned(AAnim) then
          AAnim.AddFrame(FrameImg, CurDelayMs, FrameLeft, FrameTop, CurDisposal, False);
      end;

      // Reset GCE state for next frame
      CurDelayMs := 100;
      CurDisposal := fdmDoNotDispose;
      HasTransparency := False;
      TransparentIdx := -1;
    end
    else if BlockType = $3B then // Trailer
      Break
    else
      Break;
  end;
end;

// ============================================================================
// TFloriaGIFReader
// ============================================================================

function TFloriaGIFReader.CanRead(AStream: TInputStream): Boolean;
var
  Header: array[0..5] of Byte;
  OldPos: Int64;
begin
  Result := False;
  if not Assigned(AStream) or (FloriaStreamGetSize(AStream) - FloriaStreamGetPos(AStream) < 6) then Exit;

  OldPos := FloriaStreamGetPos(AStream);
  try
    if FloriaStreamReadExact(AStream, @Header[0], 6) then
      Result := (FloriaCompareMem(@Header[0], @GIF_SIG_87A[0], 6)) or
                (FloriaCompareMem(@Header[0], @GIF_SIG_89A[0], 6));
  finally
    FloriaStreamSeek(AStream, OldPos);
  end;
end;

function TFloriaGIFReader.CanReadAnimation(AStream: TInputStream): Boolean;
begin
  Result := CanRead(AStream);
end;

function TFloriaGIFReader.Format(): TFloriaImageFormat;
begin
  Result := fifGIF;
end;

procedure TFloriaGIFReader.ReadImage(AStream: TInputStream; AImage: TFloriaImage);
begin
  InternalReadGIF(AStream, nil, AImage);
end;

procedure TFloriaGIFReader.ReadAnimation(AStream: TInputStream; AAnim: TFloriaAnimatedImage);
begin
  InternalReadGIF(AStream, AAnim, nil);
end;

initialization
  RegisterAnimatedReader(TFloriaGIFReader.Create());

end.
