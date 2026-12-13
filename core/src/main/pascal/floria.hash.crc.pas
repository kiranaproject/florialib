unit Floria.Hash.CRC;

// Floria.Hash.CRC
// ===============
// Fast cyclic redundancy check algorithms:
//   - CRC32: Standard IEEE 802.3 / ISO 3309 / PNG / Gzip polynomial ($EDB88320).
//   - CRC16: Standard IBM / ANSI polynomial ($A001 reversed).
//   - CRC64: ECMA-182 polynomial ($C96C5795D7870F42 reversed).
//
// Pure Object Pascal, zero dependencies.


interface

uses
  SysUtils, Streams;

// CRC32
function CRC32(const ABuffer: Pointer; const ALength: UInt32; const AInitCRC: UInt32 = 0): UInt32;
function UpdateCRC32(const ACurrentCRC: UInt32; const ABuffer: Pointer; const ALength: UInt32): UInt32;
function CRC32Stream(AStream: TInputStream; const ACount: Int64 = -1): UInt32;
function CRC32Str(const S: string): UInt32; inline;

// CRC16
function CRC16(const ABuffer: Pointer; const ALength: UInt32; const AInitCRC: UInt16 = 0): UInt16;
function UpdateCRC16(const ACurrentCRC: UInt16; const ABuffer: Pointer; const ALength: UInt32): UInt16;

// CRC64 (ECMA-182)
function CRC64(const ABuffer: Pointer; const ALength: UInt32; const AInitCRC: UInt64 = 0): UInt64;
function UpdateCRC64(const ACurrentCRC: UInt64; const ABuffer: Pointer; const ALength: UInt32): UInt64;

implementation

var
  GCRC32Table: array[0..255] of UInt32;
  GCRC32TableReady: Boolean = False;

  GCRC16Table: array[0..255] of UInt16;
  GCRC16TableReady: Boolean = False;

  GCRC64Table: array[0..255] of UInt64;
  GCRC64TableReady: Boolean = False;

procedure InitCRC32Table();
var
  C: UInt32;
  N, K: Int32;
begin
  if GCRC32TableReady then Exit;
  for N := 0 to 255 do
  begin
    C := UInt32(N);
    for K := 0 to 7 do
    begin
      if (C and 1) <> 0 then
        C := $EDB88320 xor (C shr 1)
      else
        C := C shr 1;
    end;
    GCRC32Table[N] := C;
  end;
  GCRC32TableReady := True;
end;

procedure InitCRC16Table();
var
  C: UInt16;
  N, K: Int32;
begin
  if GCRC16TableReady then Exit;
  for N := 0 to 255 do
  begin
    C := UInt16(N);
    for K := 0 to 7 do
    begin
      if (C and 1) <> 0 then
        C := $A001 xor (C shr 1)
      else
        C := C shr 1;
    end;
    GCRC16Table[N] := C;
  end;
  GCRC16TableReady := True;
end;

procedure InitCRC64Table();
const
  POLY64_ECMA: UInt64 = $C96C5795D7870F42;
var
  C: UInt64;
  N, K: Int32;
begin
  if GCRC64TableReady then Exit;
  for N := 0 to 255 do
  begin
    C := UInt64(N);
    for K := 0 to 7 do
    begin
      if (C and 1) <> 0 then
        C := POLY64_ECMA xor (C shr 1)
      else
        C := C shr 1;
    end;
    GCRC64Table[N] := C;
  end;
  GCRC64TableReady := True;
end;

function UpdateCRC32(const ACurrentCRC: UInt32; const ABuffer: Pointer; const ALength: UInt32): UInt32;
var
  P: PByte;
  I: UInt32;
begin
  if not GCRC32TableReady then InitCRC32Table();
  if (ABuffer = nil) or (ALength = 0) then Exit(ACurrentCRC);

  Result := ACurrentCRC xor $FFFFFFFF;
  P := PByte(ABuffer);
  for I := 0 to ALength - 1 do
  begin
    Result := GCRC32Table[(Result xor P^) and $FF] xor (Result shr 8);
    Inc(P);
  end;
  Result := Result xor $FFFFFFFF;
end;

function CRC32(const ABuffer: Pointer; const ALength: UInt32; const AInitCRC: UInt32 = 0): UInt32;
begin
  Result := UpdateCRC32(AInitCRC, ABuffer, ALength);
end;

function CRC32Str(const S: string): UInt32;
begin
  if Length(S) = 0 then
    Result := 0
  else
    Result := CRC32(PChar(S), Length(S));
end;

function CRC32Stream(AStream: TInputStream; const ACount: Int64 = -1): UInt32;
var
  Buffer: array[0..65535] of Byte;
  ToRead, ReadBytes: Int32;
  Remaining: Int64;
begin
  Result := 0;
  if AStream = nil then Exit;

  if ACount < 0 then
  begin
    repeat
      ReadBytes := AStream.Read(@Buffer[0], SizeOf(Buffer));
      if ReadBytes <= 0 then Break;
      Result := UpdateCRC32(Result, @Buffer[0], ReadBytes);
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
    Result := UpdateCRC32(Result, @Buffer[0], ReadBytes);
    Dec(Remaining, ReadBytes);
  end;
end;

function UpdateCRC16(const ACurrentCRC: UInt16; const ABuffer: Pointer; const ALength: UInt32): UInt16;
var
  P: PByte;
  I: UInt32;
begin
  if not GCRC16TableReady then InitCRC16Table();
  if (ABuffer = nil) or (ALength = 0) then Exit(ACurrentCRC);

  Result := ACurrentCRC;
  P := PByte(ABuffer);
  for I := 0 to ALength - 1 do
  begin
    Result := GCRC16Table[(Result xor P^) and $FF] xor (Result shr 8);
    Inc(P);
  end;
end;

function CRC16(const ABuffer: Pointer; const ALength: UInt32; const AInitCRC: UInt16 = 0): UInt16;
begin
  Result := UpdateCRC16(AInitCRC, ABuffer, ALength);
end;

function UpdateCRC64(const ACurrentCRC: UInt64; const ABuffer: Pointer; const ALength: UInt32): UInt64;
var
  P: PByte;
  I: UInt32;
begin
  if not GCRC64TableReady then InitCRC64Table();
  if (ABuffer = nil) or (ALength = 0) then Exit(ACurrentCRC);

  Result := ACurrentCRC xor $FFFFFFFFFFFFFFFF;
  P := PByte(ABuffer);
  for I := 0 to ALength - 1 do
  begin
    Result := GCRC64Table[(Result xor P^) and $FF] xor (Result shr 8);
    Inc(P);
  end;
  Result := Result xor $FFFFFFFFFFFFFFFF;
end;

function CRC64(const ABuffer: Pointer; const ALength: UInt32; const AInitCRC: UInt64 = 0): UInt64;
begin
  Result := UpdateCRC64(AInitCRC, ABuffer, ALength);
end;

initialization
  InitCRC32Table();
  InitCRC16Table();
  InitCRC64Table();

end.
