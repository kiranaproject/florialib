unit Floria.Hash.Adler;

// Floria.Hash.Adler
// =================
// Fast Adler32 checksum implementation according to RFC 1950.
// Pure Object Pascal, zero dependencies.


interface

uses
  SysUtils, Streams;

function Adler32(const ABuffer: Pointer; const ALength: UInt32; const AInitAdler: UInt32 = 1): UInt32;
function UpdateAdler32(const ACurrentAdler: UInt32; const ABuffer: Pointer; const ALength: UInt32): UInt32;
function Adler32Stream(AStream: TInputStream; const ACount: Int64 = -1): UInt32;
function Adler32Str(const S: string): UInt32; inline;

implementation

const
  ADLER_BASE = 65521;
  // Maximum number of bytes that can be accumulated before 32-bit overflow
  ADLER_NMAX = 5552;

function UpdateAdler32(const ACurrentAdler: UInt32; const ABuffer: Pointer; const ALength: UInt32): UInt32;
var
  S1, S2: UInt32;
  P: PByte;
  Remaining, Chunk, I: UInt32;
begin
  if (ABuffer = nil) or (ALength = 0) then Exit(ACurrentAdler);

  S1 := ACurrentAdler and $FFFF;
  S2 := (ACurrentAdler shr 16) and $FFFF;
  P := PByte(ABuffer);
  Remaining := ALength;

  while Remaining > 0 do
  begin
    Chunk := Remaining;
    if Chunk > ADLER_NMAX then Chunk := ADLER_NMAX;

    for I := 0 to Chunk - 1 do
    begin
      Inc(S1, P^);
      Inc(S2, S1);
      Inc(P);
    end;

    S1 := S1 mod ADLER_BASE;
    S2 := S2 mod ADLER_BASE;
    Dec(Remaining, Chunk);
  end;

  Result := (S2 shl 16) or S1;
end;

function Adler32(const ABuffer: Pointer; const ALength: UInt32; const AInitAdler: UInt32 = 1): UInt32;
begin
  Result := UpdateAdler32(AInitAdler, ABuffer, ALength);
end;

function Adler32Str(const S: string): UInt32;
begin
  if Length(S) = 0 then
    Result := 1
  else
    Result := Adler32(PChar(S), Length(S));
end;

function Adler32Stream(AStream: TInputStream; const ACount: Int64 = -1): UInt32;
var
  Buffer: array[0..65535] of Byte;
  ToRead, ReadBytes: Int32;
  Remaining: Int64;
begin
  Result := 1;
  if AStream = nil then Exit;

  if ACount < 0 then
  begin
    repeat
      ReadBytes := AStream.Read(@Buffer[0], SizeOf(Buffer));
      if ReadBytes <= 0 then Break;
      Result := UpdateAdler32(Result, @Buffer[0], ReadBytes);
    until False;
    Exit;
  end;

  Remaining := ACount;
  while Remaining > 0 do
  begin
    ToRead := SizeOf(Buffer);
    if Remaining < ToRead then
      ToRead := Int32(Remaining);
    ReadBytes := AStream.Read(@Buffer[0], ToRead);
    if ReadBytes <= 0 then Break;
    Result := UpdateAdler32(Result, @Buffer[0], ReadBytes);
    Dec(Remaining, ReadBytes);
  end;
end;

end.
