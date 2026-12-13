unit Floria.Compression.Test;

// Floria.Compression.Test
// =======================
// Comprehensive unit tests for Floria.Compression.*:
//   - CRC32 and Adler32 checksums (standard test vectors)
//   - TBitReaderLSB, TBitReaderMSB, and TBitWriterLSB
//   - Canonical Huffman tree generation and decoding
//   - RFC 1951 Deflate and Inflate roundtrip across all compression levels
//   - RFC 1950 Zlib container compression and decompression
//   - RFC 1952 Gzip container compression and decompression


interface

uses
  Classes, SysUtils, Streams, blaise.testing, Floria.Hash.CRC,
  Floria.Hash.Adler,
  Floria.Compression.BitStream,
  Floria.Compression.Huffman,
  Floria.Compression.Deflate,
  Floria.Compression.Zlib,
  Floria.Compression.Gzip;

type
  TFloriaCompressionTest = class(TTestCase)
  published
    // Checksum tests
    procedure TestCRC32TestVectors();
    procedure TestAdler32TestVectors();
    procedure TestChunkedChecksums();

    // Bitstream tests
    procedure TestBitStreamLSBRoundTrip();
    procedure TestBitStreamMSBReading();
    procedure TestBitReversal();

    // Huffman tests
    procedure TestCanonicalHuffmanTree();
    procedure TestFixedHuffmanTrees();

    // Deflate / Inflate tests
    procedure TestDeflateInflateEmpty();
    procedure TestDeflateInflateShortString();
    procedure TestDeflateInflateRepetitiveData();
    procedure TestDeflateInflateBinaryData();
    procedure TestDeflateStoredBlockLevelNone();
    procedure TestDeflateCompressionLevels();

    // Zlib container tests
    procedure TestZlibRoundTrip();
    procedure TestZlibHeaderValidation();
    procedure TestZlibStreamRoundTrip();

    // Gzip container tests
    procedure TestGzipDetection();
    procedure TestGzipRoundTrip();
    procedure TestGzipStreamRoundTrip();
  end;

implementation

function CompareMem(PA, PB: Pointer; Len: Int32): Boolean;
var
  A, B: PByte;
  I: Int32;
begin
  if Len <= 0 then
    Exit(True);
  A := PByte(PA);
  B := PByte(PB);
  for I := 0 to Len - 1 do
  begin
    if (A + I)^ <> (B + I)^ then
      Exit(False);
  end;
  Result := True;
end;

// ---------------------------------------------------------------------------
// Checksum tests
// ---------------------------------------------------------------------------

procedure TFloriaCompressionTest.TestCRC32TestVectors();
var
  S: string;
  CRC: UInt32;
begin
  // Empty data CRC is $00000000
  AssertEquals('CRC32 of empty is 0', UInt32(0), CRC32(nil, 0));

  // Standard test vector: "123456789" -> $CBF43926
  S := '123456789';
  CRC := CRC32(PChar(S), Length(S));
  AssertEquals('CRC32("123456789")', UInt32($CBF43926), CRC);
end;

procedure TFloriaCompressionTest.TestAdler32TestVectors();
var
  S: string;
  Adler: UInt32;
begin
  // Empty data Adler32 is 1
  AssertEquals('Adler32 of empty is 1', UInt32(1), Adler32(nil, 0));

  // Standard test vector: "123456789" -> $091E01DE
  S := '123456789';
  Adler := Adler32(PChar(S), Length(S));
  AssertEquals('Adler32("123456789")', UInt32($091E01DE), Adler);

  // Test vector: "Wikipedia" -> $11E60398
  S := 'Wikipedia';
  Adler := Adler32(PChar(S), Length(S));
  AssertEquals('Adler32("Wikipedia")', UInt32($11E60398), Adler);
end;

procedure TFloriaCompressionTest.TestChunkedChecksums();
var
  Data: array[0..9999] of Byte;
  I: Int32;
  FullCRC, ChunkedCRC: UInt32;
  FullAdler, ChunkedAdler: UInt32;
begin
  for I := 0 to High(Data) do
    Data[I] := Byte(I mod 251);

  FullCRC := CRC32(@Data[0], Length(Data));
  ChunkedCRC := UpdateCRC32(0, @Data[0], 5000);
  ChunkedCRC := UpdateCRC32(ChunkedCRC, @Data[5000], 5000);
  AssertEquals('Chunked CRC matches full CRC', FullCRC, ChunkedCRC);

  FullAdler := Adler32(@Data[0], Length(Data));
  ChunkedAdler := UpdateAdler32(1, @Data[0], 5000);
  ChunkedAdler := UpdateAdler32(ChunkedAdler, @Data[5000], 5000);
  AssertEquals('Chunked Adler matches full Adler', FullAdler, ChunkedAdler);
end;

// ---------------------------------------------------------------------------
// Bitstream tests
// ---------------------------------------------------------------------------

procedure TFloriaCompressionTest.TestBitStreamLSBRoundTrip();
var
  BW: TBitWriterLSB;
  BR: TBitReaderLSB;
  Bytes: TBytes;
begin
  BW.Init();
  try
    BW.WriteBits(5, 3);    // 101_2
    BW.WriteBits(12, 4);   // 1100_2
    BW.WriteBit(1);        // 1_2 (total 8 bits = 1 byte)
    BW.WriteBits($A5, 8);  // 10100101_2
    BW.WriteBits(7, 3);    // 111_2
    Bytes := BW.ToBytes();
  finally
    BW.Done();
  end;

  BR.Init(@Bytes[0], Length(Bytes));
  AssertEquals('Read 3 bits', 5, BR.ReadBits(3));
  AssertEquals('Read 4 bits', 12, BR.ReadBits(4));
  AssertEquals('Read 1 bit', 1, BR.ReadBit());
  AssertEquals('Read 8 bits', $A5, BR.ReadBits(8));
  AssertEquals('Read 3 bits', 7, BR.ReadBits(3));
end;

procedure TFloriaCompressionTest.TestBitStreamMSBReading();
var
  Data: array[0..1] of Byte;
  BR: TBitReaderMSB;
begin
  Data[0] := %10110000;
  Data[1] := %11110001;

  BR.Init(@Data[0], 2);
  AssertEquals('Read top 4 bits', %1011, BR.ReadBits(4));
  AssertEquals('Read next 4 bits', %0000, BR.ReadBits(4));
  AssertEquals('Read next 8 bits', %11110001, BR.ReadBits(8));
end;

procedure TFloriaCompressionTest.TestBitReversal();
begin
  AssertEquals('Reverse 3 bits: 100 -> 001', UInt32(1), ReverseBits(4, 3));
  AssertEquals('Reverse 4 bits: 1100 -> 0011', UInt32(3), ReverseBits(12, 4));
  AssertEquals('Reverse 8 bits: $80 -> $01', UInt32(1), ReverseBits($80, 8));
  AssertEquals('Reverse 8 bits: $01 -> $80', UInt32($80), ReverseBits($01, 8));
end;

// ---------------------------------------------------------------------------
// Huffman tests
// ---------------------------------------------------------------------------

procedure TFloriaCompressionTest.TestCanonicalHuffmanTree();
var
  Tree: THuffmanTree;
  Lengths: array[0..3] of Int32;
  BW: TBitWriterLSB;
  BR: TBitReaderLSB;
  Bytes: TBytes;
  Sym: Int32;
begin
  // 4 symbols with lengths: A=1, B=2, C=3, D=3
  Lengths[0] := 1;
  Lengths[1] := 2;
  Lengths[2] := 3;
  Lengths[3] := 3;

  Tree.Build(Lengths, 4);

  // Encode symbols 0, 1, 2, 3
  BW.Init();
  try
    BW.WriteBits(Tree.Codes[0], Tree.Lengths[0]);
    BW.WriteBits(Tree.Codes[1], Tree.Lengths[1]);
    BW.WriteBits(Tree.Codes[2], Tree.Lengths[2]);
    BW.WriteBits(Tree.Codes[3], Tree.Lengths[3]);
    Bytes := BW.ToBytes();
  finally
    BW.Done();
  end;

  // Decode back
  BR.Init(@Bytes[0], Length(Bytes));
  Sym := Tree.DecodeLSB(BR);
  AssertEquals('Decoded symbol 0', 0, Sym);
  Sym := Tree.DecodeLSB(BR);
  AssertEquals('Decoded symbol 1', 1, Sym);
  Sym := Tree.DecodeLSB(BR);
  AssertEquals('Decoded symbol 2', 2, Sym);
  Sym := Tree.DecodeLSB(BR);
  AssertEquals('Decoded symbol 3', 3, Sym);
end;

procedure TFloriaCompressionTest.TestFixedHuffmanTrees();
var
  LitTree, DistTree: THuffmanTree;
begin
  LitTree := GetFixedLiteralTree();
  DistTree := GetFixedDistanceTree();

  AssertEquals('Lit tree symbol 0 length', 8, LitTree.Lengths[0]);
  AssertEquals('Lit tree symbol 144 length', 9, LitTree.Lengths[144]);
  AssertEquals('Lit tree symbol 256 length', 7, LitTree.Lengths[256]);
  AssertEquals('Lit tree symbol 280 length', 8, LitTree.Lengths[280]);

  AssertEquals('Dist tree symbol 0 length', 5, DistTree.Lengths[0]);
  AssertEquals('Dist tree symbol 31 length', 5, DistTree.Lengths[31]);
end;

// ---------------------------------------------------------------------------
// Deflate / Inflate tests
// ---------------------------------------------------------------------------

procedure TFloriaCompressionTest.TestDeflateInflateEmpty();
var
  Compressed, Decompressed: TBytes;
begin
  Compressed := Deflate(nil, 0);
  AssertTrue('Empty deflate produces valid block', Length(Compressed) > 0);

  Decompressed := Inflate(@Compressed[0], Length(Compressed));
  AssertEquals('Empty decompressed length is 0', 0, Length(Decompressed));
end;

procedure TFloriaCompressionTest.TestDeflateInflateShortString();
var
  Original: string;
  Compressed, Decompressed: TBytes;
  ResultStr: string;
begin
  Original := 'Hello, Floria Graphics Engine!';
  Compressed := Deflate(PChar(Original), Length(Original), fclDefault);
  Decompressed := Inflate(@Compressed[0], Length(Compressed));

  SetLength(ResultStr, Length(Decompressed));
  if Length(Decompressed) > 0 then
    Move(Decompressed[0], PByte(PChar(ResultStr))^, Length(Decompressed));
  AssertEquals('Decompressed string matches original', Original, ResultStr);
end;

procedure TFloriaCompressionTest.TestDeflateInflateRepetitiveData();
var
  RepPattern: string;
  InputData: string;
  Compressed, Decompressed: TBytes;
  I: Int32;
begin
  RepPattern := 'Pure Object Pascal Floria Graphics Pipeline WebRender Impeller Skia Parity. ';
  InputData := '';
  for I := 1 to 50 do
    InputData := InputData + RepPattern;

  Compressed := Deflate(PChar(InputData), Length(InputData), fclDefault);

  // Highly repetitive data should achieve significant compression (< 25% of original size)
  AssertTrue(Format('Repetitive data compressed: %d bytes -> %d bytes', [Length(InputData), Length(Compressed)]),
    Length(Compressed) < (Length(InputData) div 4));

  Decompressed := Inflate(@Compressed[0], Length(Compressed));
  AssertEquals('Decompressed size matches', Length(InputData), Length(Decompressed));
  AssertTrue('Decompressed bytes match original',
    CompareMem(PChar(InputData), @Decompressed[0], Length(InputData)));
end;

procedure TFloriaCompressionTest.TestDeflateInflateBinaryData();
var
  Data: array[0..4095] of Byte;
  I: Int32;
  Compressed, Decompressed: TBytes;
begin
  for I := 0 to High(Data) do
    Data[I] := Byte((I * 17 + 31) and $FF);

  Compressed := Deflate(@Data[0], Length(Data), fclDefault);
  Decompressed := Inflate(@Compressed[0], Length(Compressed));

  AssertEquals('Binary decompressed length', Length(Data), Length(Decompressed));
  AssertTrue('Binary content matches', CompareMem(@Data[0], @Decompressed[0], Length(Data)));
end;

procedure TFloriaCompressionTest.TestDeflateStoredBlockLevelNone();
var
  Data: array[0..255] of Byte;
  I: Int32;
  Compressed, Decompressed: TBytes;
begin
  for I := 0 to High(Data) do Data[I] := Byte(I);

  Compressed := Deflate(@Data[0], Length(Data), fclNone);
  Decompressed := Inflate(@Compressed[0], Length(Compressed));

  AssertEquals('Stored block decompressed length', Length(Data), Length(Decompressed));
  AssertTrue('Stored block content matches', CompareMem(@Data[0], @Decompressed[0], Length(Data)));
end;

procedure TFloriaCompressionTest.TestDeflateCompressionLevels();
var
  Original: string;
  CompFast, CompDef, CompMax: TBytes;
  DecFast, DecDef, DecMax: TBytes;
  I: Int32;
begin
  Original := '';
  for I := 1 to 100 do
    Original := Original + Format('Line %d: The quick brown fox jumps over the lazy dog. ', [I]);

  CompFast := Deflate(PChar(Original), Length(Original), fclFast);
  CompDef := Deflate(PChar(Original), Length(Original), fclDefault);
  CompMax := Deflate(PChar(Original), Length(Original), fclMax);

  AssertTrue('Fast produces compressed output', Length(CompFast) < Length(Original));
  AssertTrue('Default produces compressed output', Length(CompDef) < Length(Original));
  AssertTrue('Max produces compressed output', Length(CompMax) < Length(Original));

  DecFast := Inflate(@CompFast[0], Length(CompFast));
  DecDef := Inflate(@CompDef[0], Length(CompDef));
  DecMax := Inflate(@CompMax[0], Length(CompMax));

  AssertTrue('DecFast matches', CompareMem(PChar(Original), @DecFast[0], Length(Original)));
  AssertTrue('DecDef matches', CompareMem(PChar(Original), @DecDef[0], Length(Original)));
  AssertTrue('DecMax matches', CompareMem(PChar(Original), @DecMax[0], Length(Original)));
end;

// ---------------------------------------------------------------------------
// Zlib container tests
// ---------------------------------------------------------------------------

procedure TFloriaCompressionTest.TestZlibRoundTrip();
var
  Data: string;
  Compressed, Decompressed: TBytes;
begin
  Data := 'Testing RFC 1950 Zlib container with Floria.Compression.Zlib!';
  Compressed := ZlibCompress(PChar(Data), Length(Data), fclDefault);

  // Check CMF ($78) and FLG checksum
  AssertEquals('Zlib CMF is $78', Byte($78), Compressed[0]);
  AssertTrue('Zlib header checksum (CMF*256 + FLG) mod 31 = 0',
    ((Int32(Compressed[0]) * 256 + Int32(Compressed[1])) mod 31) = 0);

  Decompressed := ZlibDecompress(@Compressed[0], Length(Compressed));
  AssertEquals('Zlib decompressed length', Length(Data), Length(Decompressed));
  AssertTrue('Zlib decompressed content matches',
    CompareMem(PChar(Data), @Decompressed[0], Length(Data)));
end;

procedure TFloriaCompressionTest.TestZlibHeaderValidation();
var
  BogusData: array[0..7] of Byte;
  Caught: Boolean;
begin
  // Corrupt header checksum
  BogusData[0] := $78;
  BogusData[1] := $99; // Invalid FLG checksum
  FillByte(BogusData[2], 6, 0);

  Caught := False;
  try
    ZlibDecompress(@BogusData[0], 8);
  except
    Caught := True;
  end;
  AssertTrue('Invalid Zlib header throws exception', Caught);
end;

procedure TFloriaCompressionTest.TestZlibStreamRoundTrip();
var
  InStream, CompIn: TMemoryInputStream;
  CompStream, OutStream: TMemoryOutputStream;
  TestData: string;
  ResultData: string;
begin
  TestData := 'Stream-based Zlib compression test payload with multiple repeated words words words.';
  InStream := TMemoryInputStream.Create(TestData);
  CompStream := TMemoryOutputStream.Create();
  OutStream := TMemoryOutputStream.Create();

  ZlibCompressStream(InStream, CompStream);
  CompIn := TMemoryInputStream.Create(CompStream.ToString());

  ZlibDecompressStream(CompIn, OutStream);

  ResultData := OutStream.ToString();
  AssertEquals('Stream Zlib result matches', TestData, ResultData);
end;

// ---------------------------------------------------------------------------
// Gzip container tests
// ---------------------------------------------------------------------------

procedure TFloriaCompressionTest.TestGzipDetection();
var
  Data: string;
  GzBytes: TBytes;
begin
  Data := 'Sample XML content <svg width="100" height="100"></svg>';
  GzBytes := GzipCompress(PChar(Data), Length(Data));

  AssertTrue('IsGzip detects valid Gzip buffer', IsGzip(@GzBytes[0], Length(GzBytes)));
  AssertFalse('IsGzip rejects raw text', IsGzip(PChar(Data), Length(Data)));
end;

procedure TFloriaCompressionTest.TestGzipRoundTrip();
var
  Original: string;
  Compressed, Decompressed: TBytes;
begin
  Original := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><circle cx="50" cy="50" r="40"/></svg>';
  Compressed := GzipCompress(PChar(Original), Length(Original), fclDefault);

  AssertTrue('Gzip compressed has valid header', IsGzip(@Compressed[0], Length(Compressed)));

  Decompressed := GzipDecompress(@Compressed[0], Length(Compressed));
  AssertEquals('Gzip decompressed size matches', Length(Original), Length(Decompressed));
  AssertTrue('Gzip decompressed content matches',
    CompareMem(PChar(Original), @Decompressed[0], Length(Original)));
end;

procedure TFloriaCompressionTest.TestGzipStreamRoundTrip();
var
  InStream, CompIn: TMemoryInputStream;
  CompStream, OutStream: TMemoryOutputStream;
  TestData: string;
  ResultData: string;
begin
  TestData := '<svg><rect x="0" y="0" width="200" height="100" fill="red"/></svg>';
  InStream := TMemoryInputStream.Create(TestData);
  CompStream := TMemoryOutputStream.Create();
  OutStream := TMemoryOutputStream.Create();

  GzipCompressStream(InStream, CompStream);
  CompIn := TMemoryInputStream.Create(CompStream.ToString());

  AssertTrue('IsGzipStream detects stream', IsGzipStream(CompIn));

  GzipDecompressStream(CompIn, OutStream);

  ResultData := OutStream.ToString();
  AssertEquals('Stream Gzip result matches', TestData, ResultData);
end;

initialization
  RegisterTest(TFloriaCompressionTest);

end.
