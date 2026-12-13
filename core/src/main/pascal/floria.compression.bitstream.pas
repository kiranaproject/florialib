unit Floria.Compression.BitStream;

// Floria.Compression.BitStream
// =============================
// Low-level bitstream reading and writing primitives:
//   - TBitReaderLSB: LSB-first bit reader (RFC 1951 Deflate / Inflate).
//   - TBitReaderMSB: MSB-first bit reader (JPEG / ISO 10918-1).
//   - TBitWriterLSB: LSB-first bit writer (RFC 1951 Deflate compression).


interface

uses
  SysUtils, Streams;

type
  TBytes = array of Byte;

  // Bit reader for LSB-first streams (Deflate / Gzip / Zlib)
  TBitReaderLSB = record
  private
    FData     : PByte;
    FSize     : Int32;
    FBytePos  : Int32;
    FBitBuf   : UInt32;
    FBitsInBuf: Int32;
  public
    procedure Init(const AData: Pointer; const ASize: Int32);
    function ReadBits(const ACount: Int32): Int32;
    function ReadBit(): Int32; inline;
    procedure AlignToByte();
    function HasMore(): Boolean;
    property BitsInBuf: Int32 read FBitsInBuf;
    property BytePosition: Int32 read FBytePos;
  end;

  // Bit reader for MSB-first streams (JPEG, etc.)
  TBitReaderMSB = record
  private
    FData     : PByte;
    FSize     : Int32;
    FBytePos  : Int32;
    FBitBuf   : UInt32;
    FBitsInBuf: Int32;
  public
    procedure Init(const AData: Pointer; const ASize: Int32);
    function ReadBits(const ACount: Int32): Int32;
    function ReadBit(): Int32; inline;
    procedure AlignToByte();
    function HasMore(): Boolean;
  end;

  // Bit writer for LSB-first streams (Deflate compression)
  TBitWriterLSB = record
  private
    FStream   : TMemoryOutputStream;
    FOwnStream: Boolean;
    FBitBuf   : UInt32;
    FBitsInBuf: Int32;
  public
    procedure Init();
    procedure InitWithStream(AStream: TMemoryOutputStream);
    procedure Done();
    procedure WriteBits(const AValue: UInt32; const ACount: Int32);
    procedure WriteBit(const ABit: Int32); inline;
    procedure AlignToByte();
    function ToBytes(): TBytes;
    property Stream: TMemoryOutputStream read FStream;
  end;

// Utility: stream read/write helpers shared across compression units
function StreamReadAllBytes(AInStream: TInputStream): TBytes;
procedure StreamWriteAllBytes(AOutStream: TOutputStream; const ABytes: TBytes);

// Utility: bit reversal for canonical Huffman code generation
function ReverseBits(const AValue: UInt32; const ALength: Int32): UInt32; inline;

implementation

function StreamReadAllBytes(AInStream: TInputStream): TBytes;
var
  Buf: array[0..16383] of Byte;
  Total, Got, NewCap: Int32;
begin
  Result := nil;
  if AInStream = nil then Exit;
  Total := 0;
  repeat
    Got := AInStream.Read(@Buf[0], SizeOf(Buf));
    if Got > 0 then
    begin
      if Total + Got > Length(Result) then
      begin
        NewCap := Length(Result) * 2;
        if NewCap < Total + Got then
          NewCap := Total + Got;
        SetLength(Result, NewCap);
      end;
      Move(Buf[0], Result[Total], Got);
      Inc(Total, Got);
    end;
  until Got <= 0;
  SetLength(Result, Total);
end;

procedure StreamWriteAllBytes(AOutStream: TOutputStream; const ABytes: TBytes);
begin
  if (AOutStream <> nil) and (Length(ABytes) > 0) then
    AOutStream.Write(@ABytes[0], Length(ABytes));
end;

function ReverseBits(const AValue: UInt32; const ALength: Int32): UInt32;
var
  Val: UInt32;
  I: Int32;
begin
  Result := 0;
  Val := AValue;
  for I := 0 to ALength - 1 do
  begin
    Result := (Result shl 1) or (Val and 1);
    Val := Val shr 1;
  end;
end;

// ---------------------------------------------------------------------------
// TBitReaderLSB
// ---------------------------------------------------------------------------

procedure TBitReaderLSB.Init(const AData: Pointer; const ASize: Int32);
begin
  FData := PByte(AData);
  FSize := ASize;
  FBytePos := 0;
  FBitBuf := 0;
  FBitsInBuf := 0;
end;

function TBitReaderLSB.ReadBits(const ACount: Int32): Int32;
begin
  while FBitsInBuf < ACount do
  begin
    if FBytePos < FSize then
    begin
      FBitBuf := FBitBuf or (UInt32((FData + FBytePos)^) shl FBitsInBuf);
      Inc(FBitsInBuf, 8);
      Inc(FBytePos);
    end
    else
      Break;
  end;

  Result := FBitBuf and ((1 shl ACount) - 1);
  FBitBuf := FBitBuf shr ACount;
  Dec(FBitsInBuf, ACount);
  if FBitsInBuf < 0 then FBitsInBuf := 0;
end;

function TBitReaderLSB.ReadBit(): Int32;
begin
  Result := ReadBits(1);
end;

procedure TBitReaderLSB.AlignToByte();
begin
  FBitBuf := 0;
  FBitsInBuf := 0;
end;

function TBitReaderLSB.HasMore(): Boolean;
begin
  Result := (FBytePos < FSize) or (FBitsInBuf > 0);
end;

// ---------------------------------------------------------------------------
// TBitReaderMSB
// ---------------------------------------------------------------------------

procedure TBitReaderMSB.Init(const AData: Pointer; const ASize: Int32);
begin
  FData := PByte(AData);
  FSize := ASize;
  FBytePos := 0;
  FBitBuf := 0;
  FBitsInBuf := 0;
end;

function TBitReaderMSB.ReadBits(const ACount: Int32): Int32;
begin
  while FBitsInBuf < ACount do
  begin
    if FBytePos < FSize then
    begin
      FBitBuf := (FBitBuf shl 8) or UInt32((FData + FBytePos)^);
      Inc(FBitsInBuf, 8);
      Inc(FBytePos);
    end
    else
      Break;
  end;

  Result := (FBitBuf shr (FBitsInBuf - ACount)) and ((1 shl ACount) - 1);
  Dec(FBitsInBuf, ACount);
  if FBitsInBuf < 0 then FBitsInBuf := 0;
end;

function TBitReaderMSB.ReadBit(): Int32;
begin
  Result := ReadBits(1);
end;

procedure TBitReaderMSB.AlignToByte();
begin
  FBitBuf := 0;
  FBitsInBuf := 0;
end;

function TBitReaderMSB.HasMore(): Boolean;
begin
  Result := (FBytePos < FSize) or (FBitsInBuf > 0);
end;

// ---------------------------------------------------------------------------
// TBitWriterLSB
// ---------------------------------------------------------------------------

procedure TBitWriterLSB.Init();
begin
  FStream := TMemoryOutputStream.Create();
  FOwnStream := True;
  FBitBuf := 0;
  FBitsInBuf := 0;
end;

procedure TBitWriterLSB.InitWithStream(AStream: TMemoryOutputStream);
begin
  FStream := AStream;
  FOwnStream := False;
  FBitBuf := 0;
  FBitsInBuf := 0;
end;

procedure TBitWriterLSB.Done();
begin
  AlignToByte();
  if FOwnStream then
    FStream := nil;
end;

procedure TBitWriterLSB.WriteBits(const AValue: UInt32; const ACount: Int32);
var
  B: Byte;
begin
  FBitBuf := FBitBuf or ((AValue and ((1 shl ACount) - 1)) shl FBitsInBuf);
  Inc(FBitsInBuf, ACount);

  while FBitsInBuf >= 8 do
  begin
    B := Byte(FBitBuf and $FF);
    FStream.Write(@B, 1);
    FBitBuf := FBitBuf shr 8;
    Dec(FBitsInBuf, 8);
  end;
end;

procedure TBitWriterLSB.WriteBit(const ABit: Int32);
begin
  WriteBits(UInt32(ABit and 1), 1);
end;

procedure TBitWriterLSB.AlignToByte();
var
  B: Byte;
begin
  if FBitsInBuf > 0 then
  begin
    B := Byte(FBitBuf and $FF);
    FStream.Write(@B, 1);
    FBitBuf := 0;
    FBitsInBuf := 0;
  end;
end;

function TBitWriterLSB.ToBytes(): TBytes;
begin
  AlignToByte();
  SetLength(Result, FStream.FSize);
  if FStream.FSize > 0 then
    Move(PByte(FStream.FBuf)^, Result[0], FStream.FSize);
end;

end.
