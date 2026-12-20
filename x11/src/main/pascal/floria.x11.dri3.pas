unit Floria.X11.DRI3;

// Floria.X11.DRI3
// ===============
// Pure Pascal wire-protocol implementation of the X11 DRI3 extension (1.0 / 1.2):
// QueryVersion, Open (returns DRM render node FD via SCM_RIGHTS), PixmapFromBuffer,
// BufferFromPixmap, PixmapFromBuffers, BuffersFromPixmap, and GetSupportedModifiers.

interface

uses
  SysUtils, Floria.DynLib, Floria.X11.Wire;

type
  TX11DRI3Info = record
    Available    : Boolean;
    MajorOpcode  : Byte;
    FirstEvent   : Byte;
    FirstError   : Byte;
    MajorVersion : UInt32;
    MinorVersion : UInt32;
  end;

  TX11DRI3BufferResult = record
    Success  : Boolean;
    Fd       : cint;
    Size     : UInt32;
    Width    : UInt16;
    Height   : UInt16;
    Stride   : UInt16;
    Depth    : Byte;
    Bpp      : Byte;
  end;

  TX11DRI3BuffersResult = record
    Success  : Boolean;
    Width    : UInt16;
    Height   : UInt16;
    Modifier : UInt64;
    Depth    : Byte;
    Bpp      : Byte;
    Strides  : array[0..3] of UInt32;
    Offsets  : array[0..3] of UInt32;
    Fds      : TX11FdArray;
  end;

  TX11DRI3Modifiers = record
    WindowModifiers : array of UInt64;
    ScreenModifiers : array of UInt64;
  end;

function X11QueryDRI3Extension(AConn: TX11Connection; AReqMajor: UInt32 = 1;
  AReqMinor: UInt32 = 2): TX11DRI3Info;

function X11DRI3OpenSync(AConn: TX11Connection; const ADri3: TX11DRI3Info;
  ADrawable: UInt32; out ADrmFd: cint; AProvider: UInt32 = 0): Boolean;

function X11DRI3PixmapFromBuffer(AConn: TX11Connection; const ADri3: TX11DRI3Info;
  APixmap, ADrawable, ASize: UInt32; AWidth, AHeight, AStride: UInt16;
  ADepth, ABpp: Byte; AFd: cint): Boolean;

function X11DRI3BufferFromPixmapSync(AConn: TX11Connection; const ADri3: TX11DRI3Info;
  APixmap: UInt32): TX11DRI3BufferResult;

function X11DRI3PixmapFromBuffers(AConn: TX11Connection; const ADri3: TX11DRI3Info;
  APixmap, AWindow: UInt32; AWidth, AHeight: UInt16;
  const AStrides, AOffsets: array of UInt32; ADepth, ABpp: Byte;
  AModifier: UInt64; const AFds: array of cint): Boolean;

function X11DRI3BuffersFromPixmapSync(AConn: TX11Connection; const ADri3: TX11DRI3Info;
  APixmap: UInt32): TX11DRI3BuffersResult;

function X11DRI3GetSupportedModifiersSync(AConn: TX11Connection; const ADri3: TX11DRI3Info;
  AWindow: UInt32; ADepth, ABpp: Byte): TX11DRI3Modifiers;

implementation

const
  DRI3_OP_QUERY_VERSION           = 0;
  DRI3_OP_OPEN                    = 1;
  DRI3_OP_PIXMAP_FROM_BUFFER      = 2;
  DRI3_OP_BUFFER_FROM_PIXMAP      = 3;
  DRI3_OP_GET_SUPPORTED_MODIFIERS = 6;
  DRI3_OP_PIXMAP_FROM_BUFFERS     = 7;
  DRI3_OP_BUFFERS_FROM_PIXMAP     = 8;

function X11QueryDRI3Extension(AConn: TX11Connection; AReqMajor: UInt32;
  AReqMinor: UInt32): TX11DRI3Info;
var
  Ext: TX11ExtensionInfo;
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
begin
  FillByte(Result, SizeOf(Result), 0);
  if (AConn = nil) or (not AConn.Connected) then Exit;

  Ext := AConn.QueryExtensionSync('DRI3');
  if not Ext.Present then Exit;

  W.Reset(12);
  W.WriteU32(AReqMajor);
  W.WriteU32(AReqMinor);
  if AConn.SendRequest(Ext.MajorOpcode, DRI3_OP_QUERY_VERSION, @W.Buf[0], W.Len, xrkReply, Cookie) and
     AConn.AwaitReply(Cookie, Reply, Err) and (Length(Reply) >= 16) then
  begin
    Result.Available    := True;
    Result.MajorOpcode  := Ext.MajorOpcode;
    Result.FirstEvent   := Ext.FirstEvent;
    Result.FirstError   := Ext.FirstError;
    Result.MajorVersion := ReadU32LE(Reply, 8);
    Result.MinorVersion := ReadU32LE(Reply, 12);
  end;
end;

function X11DRI3OpenSync(AConn: TX11Connection; const ADri3: TX11DRI3Info;
  ADrawable: UInt32; out ADrmFd: cint; AProvider: UInt32): Boolean;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Fds: TX11FdArray;
  Err: TX11RawError;
begin
  Result := False;
  ADrmFd := -1;
  if (AConn = nil) or (not AConn.Connected) or (not ADri3.Available) or (ADrawable = 0) then Exit;

  W.Reset(8);
  W.WriteU32(ADrawable);
  W.WriteU32(AProvider);
  if AConn.SendRequest(ADri3.MajorOpcode, DRI3_OP_OPEN, @W.Buf[0], W.Len, xrkReply, Cookie) and
     AConn.AwaitReplyWithFds(Cookie, Reply, Fds, Err) and (Length(Fds) >= 1) then
  begin
    ADrmFd := Fds[0];
    Result := ADrmFd >= 0;
  end;
end;

function X11DRI3PixmapFromBuffer(AConn: TX11Connection; const ADri3: TX11DRI3Info;
  APixmap, ADrawable, ASize: UInt32; AWidth, AHeight, AStride: UInt16;
  ADepth, ABpp: Byte; AFd: cint): Boolean;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
begin
  Result := False;
  if (AConn = nil) or (not AConn.Connected) or (not ADri3.Available) then Exit;
  if (APixmap = 0) or (ADrawable = 0) or (AFd < 0) then Exit;

  W.Reset(24);
  W.WriteU32(APixmap);
  W.WriteU32(ADrawable);
  W.WriteU32(ASize);
  W.WriteU16(AWidth);
  W.WriteU16(AHeight);
  W.WriteU16(AStride);
  W.WriteU8(ADepth);
  W.WriteU8(ABpp);
  Result := AConn.SendRequestWithFd(ADri3.MajorOpcode, DRI3_OP_PIXMAP_FROM_BUFFER, @W.Buf[0], W.Len, AFd, Cookie);
end;

function X11DRI3BufferFromPixmapSync(AConn: TX11Connection; const ADri3: TX11DRI3Info;
  APixmap: UInt32): TX11DRI3BufferResult;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Fds: TX11FdArray;
  Err: TX11RawError;
begin
  FillByte(Result, SizeOf(Result), 0);
  Result.Fd := -1;
  if (AConn = nil) or (not AConn.Connected) or (not ADri3.Available) or (APixmap = 0) then Exit;

  W.Reset(8);
  W.WriteU32(APixmap);
  if AConn.SendRequest(ADri3.MajorOpcode, DRI3_OP_BUFFER_FROM_PIXMAP, @W.Buf[0], W.Len, xrkReply, Cookie) and
     AConn.AwaitReplyWithFds(Cookie, Reply, Fds, Err) and (Length(Reply) >= 20) and (Length(Fds) >= 1) then
  begin
    Result.Success := True;
    Result.Fd      := Fds[0];
    Result.Size    := ReadU32LE(Reply, 8);
    Result.Width   := ReadU16LE(Reply, 12);
    Result.Height  := ReadU16LE(Reply, 14);
    Result.Stride  := ReadU16LE(Reply, 16);
    Result.Depth   := Reply[18];
    Result.Bpp     := Reply[19];
  end;
end;

function X11DRI3PixmapFromBuffers(AConn: TX11Connection; const ADri3: TX11DRI3Info;
  APixmap, AWindow: UInt32; AWidth, AHeight: UInt16;
  const AStrides, AOffsets: array of UInt32; ADepth, ABpp: Byte;
  AModifier: UInt64; const AFds: array of cint): Boolean;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  NumBufs, I: Int32;
begin
  Result := False;
  if (AConn = nil) or (not AConn.Connected) or (not ADri3.Available) then Exit;
  NumBufs := Length(AFds);
  if (APixmap = 0) or (AWindow = 0) or (NumBufs <= 0) or (NumBufs > 4) then Exit;

  W.Reset(64);
  W.WriteU32(APixmap);
  W.WriteU32(AWindow);
  W.WriteU8(Byte(NumBufs));
  W.WriteU8(0);
  W.WriteU16(0);
  W.WriteU16(AWidth);
  W.WriteU16(AHeight);
  for I := 0 to 3 do
  begin
    if I < Length(AStrides) then W.WriteU32(AStrides[I]) else W.WriteU32(0);
    if I < Length(AOffsets) then W.WriteU32(AOffsets[I]) else W.WriteU32(0);
  end;
  W.WriteU8(ADepth);
  W.WriteU8(ABpp);
  W.WriteU16(0);
  W.WriteU32(UInt32(AModifier and $FFFFFFFF));
  W.WriteU32(UInt32((AModifier shr 32) and $FFFFFFFF));

  Result := AConn.SendRequestWithFds(ADri3.MajorOpcode, DRI3_OP_PIXMAP_FROM_BUFFERS,
                                     @W.Buf[0], W.Len, AFds, xrkVoid, Cookie);
end;

function X11DRI3BuffersFromPixmapSync(AConn: TX11Connection; const ADri3: TX11DRI3Info;
  APixmap: UInt32): TX11DRI3BuffersResult;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Fds: TX11FdArray;
  Err: TX11RawError;
  NumBufs, I, Off: Int32;
  ModLo, ModHi: UInt32;
begin
  Result.Success := False;
  Result.Width := 0; Result.Height := 0; Result.Modifier := 0;
  Result.Depth := 0; Result.Bpp := 0;
  FillByte(Result.Strides, SizeOf(Result.Strides), 0);
  FillByte(Result.Offsets, SizeOf(Result.Offsets), 0);
  SetLength(Result.Fds, 0);

  if (AConn = nil) or (not AConn.Connected) or (not ADri3.Available) or (APixmap = 0) then Exit;

  W.Reset(8);
  W.WriteU32(APixmap);
  if AConn.SendRequest(ADri3.MajorOpcode, DRI3_OP_BUFFERS_FROM_PIXMAP, @W.Buf[0], W.Len, xrkReply, Cookie) and
     AConn.AwaitReplyWithFds(Cookie, Reply, Fds, Err) and (Length(Reply) >= 32) then
  begin
    Result.Width    := ReadU16LE(Reply, 8);
    Result.Height   := ReadU16LE(Reply, 10);
    ModLo           := ReadU32LE(Reply, 16);
    ModHi           := ReadU32LE(Reply, 20);
    Result.Modifier := UInt64(ModLo) or (UInt64(ModHi) shl 32);
    Result.Depth    := Reply[24];
    Result.Bpp      := Reply[25];
    Result.Fds      := Fds;
    NumBufs := Int32(Reply[1]);
    if NumBufs > 4 then NumBufs := 4;
    Off := 32;
    for I := 0 to NumBufs - 1 do
    begin
      if Off + 4 <= Length(Reply) then
        Result.Strides[I] := ReadU32LE(Reply, Off);
      Inc(Off, 4);
    end;
    for I := 0 to NumBufs - 1 do
    begin
      if Off + 4 <= Length(Reply) then
        Result.Offsets[I] := ReadU32LE(Reply, Off);
      Inc(Off, 4);
    end;
    Result.Success := Length(Fds) > 0;
  end;
end;

function X11DRI3GetSupportedModifiersSync(AConn: TX11Connection; const ADri3: TX11DRI3Info;
  AWindow: UInt32; ADepth, ABpp: Byte): TX11DRI3Modifiers;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
  NumWin, NumScr, I, Off: Int32;
  Lo, Hi: UInt32;
begin
  SetLength(Result.WindowModifiers, 0);
  SetLength(Result.ScreenModifiers, 0);
  if (AConn = nil) or (not AConn.Connected) or (not ADri3.Available) or (AWindow = 0) then Exit;

  W.Reset(12);
  W.WriteU32(AWindow);
  W.WriteU8(ADepth);
  W.WriteU8(ABpp);
  W.WriteU16(0);
  if AConn.SendRequest(ADri3.MajorOpcode, DRI3_OP_GET_SUPPORTED_MODIFIERS, @W.Buf[0], W.Len, xrkReply, Cookie) and
     AConn.AwaitReply(Cookie, Reply, Err) and (Length(Reply) >= 32) then
  begin
    NumWin := Int32(ReadU32LE(Reply, 8));
    NumScr := Int32(ReadU32LE(Reply, 12));
    SetLength(Result.WindowModifiers, NumWin);
    SetLength(Result.ScreenModifiers, NumScr);
    Off := 32;
    for I := 0 to NumWin - 1 do
    begin
      if Off + 8 > Length(Reply) then Break;
      Lo := ReadU32LE(Reply, Off);
      Hi := ReadU32LE(Reply, Off + 4);
      Result.WindowModifiers[I] := UInt64(Lo) or (UInt64(Hi) shl 32);
      Inc(Off, 8);
    end;
    for I := 0 to NumScr - 1 do
    begin
      if Off + 8 > Length(Reply) then Break;
      Lo := ReadU32LE(Reply, Off);
      Hi := ReadU32LE(Reply, Off + 4);
      Result.ScreenModifiers[I] := UInt64(Lo) or (UInt64(Hi) shl 32);
      Inc(Off, 8);
    end;
  end;
end;

end.
