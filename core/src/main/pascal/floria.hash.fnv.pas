unit Floria.Hash.FNV;

// Floria.Hash.FNV
// ===============
// Fowler-Noll-Vo FNV-1a non-cryptographic hash functions (32-bit and 64-bit).
// Ideal for fast string interning, CSS property hashing, and dictionary keys.
//
// Pure Object Pascal, zero dependencies.


interface

uses
  SysUtils, Streams;

const
  FNV1A_32_INIT: UInt32 = $811C9DC5;
  FNV1A_32_PRIME: UInt32 = $01000193;

  FNV1A_64_INIT: UInt64 = $CBF29CE484222325;
  FNV1A_64_PRIME: UInt64 = $00000100000001B3;

// 32-bit FNV-1a
function FNV1a_32(const ABuffer: Pointer; const ALength: UInt32; const AInitHash: UInt32 = FNV1A_32_INIT): UInt32;
function FNV1a_32Str(const S: string): UInt32; inline;
function FNV1a_32Stream(AStream: TInputStream; const ACount: Int64 = -1): UInt32;

// 64-bit FNV-1a
function FNV1a_64(const ABuffer: Pointer; const ALength: UInt32; const AInitHash: UInt64 = FNV1A_64_INIT): UInt64;
function FNV1a_64Str(const S: string): UInt64; inline;
function FNV1a_64Stream(AStream: TInputStream; const ACount: Int64 = -1): UInt64;

implementation

function FNV1a_32(const ABuffer: Pointer; const ALength: UInt32; const AInitHash: UInt32 = FNV1A_32_INIT): UInt32;
var
  P: PByte;
  I: UInt32;
begin
  Result := AInitHash;
  if (ABuffer = nil) or (ALength = 0) then Exit;

  P := PByte(ABuffer);
  for I := 0 to ALength - 1 do
  begin
    Result := (Result xor P^) * FNV1A_32_PRIME;
    Inc(P);
  end;
end;

function FNV1a_32Str(const S: string): UInt32;
begin
  if Length(S) = 0 then
    Result := FNV1A_32_INIT
  else
    Result := FNV1a_32(PChar(S), Length(S));
end;

function FNV1a_32Stream(AStream: TInputStream; const ACount: Int64 = -1): UInt32;
var
  Buffer: array[0..65535] of Byte;
  ToRead, ReadBytes: Int32;
  Remaining: Int64;
begin
  Result := FNV1A_32_INIT;
  if AStream = nil then Exit;

  if ACount < 0 then
  begin
    repeat
      ReadBytes := AStream.Read(@Buffer[0], SizeOf(Buffer));
      if ReadBytes <= 0 then Break;
      Result := FNV1a_32(@Buffer[0], ReadBytes, Result);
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
    Result := FNV1a_32(@Buffer[0], ReadBytes, Result);
    Dec(Remaining, ReadBytes);
  end;
end;

function FNV1a_64(const ABuffer: Pointer; const ALength: UInt32; const AInitHash: UInt64 = FNV1A_64_INIT): UInt64;
var
  P: PByte;
  I: UInt32;
begin
  Result := AInitHash;
  if (ABuffer = nil) or (ALength = 0) then Exit;

  P := PByte(ABuffer);
  for I := 0 to ALength - 1 do
  begin
    Result := (Result xor P^) * FNV1A_64_PRIME;
    Inc(P);
  end;
end;

function FNV1a_64Str(const S: string): UInt64;
begin
  if Length(S) = 0 then
    Result := FNV1A_64_INIT
  else
    Result := FNV1a_64(PChar(S), Length(S));
end;

function FNV1a_64Stream(AStream: TInputStream; const ACount: Int64 = -1): UInt64;
var
  Buffer: array[0..65535] of Byte;
  ToRead, ReadBytes: Int32;
  Remaining: Int64;
begin
  Result := FNV1A_64_INIT;
  if AStream = nil then Exit;

  if ACount < 0 then
  begin
    repeat
      ReadBytes := AStream.Read(@Buffer[0], SizeOf(Buffer));
      if ReadBytes <= 0 then Break;
      Result := FNV1a_64(@Buffer[0], ReadBytes, Result);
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
    Result := FNV1a_64(@Buffer[0], ReadBytes, Result);
    Dec(Remaining, ReadBytes);
  end;
end;

end.
