unit Floria.X11.RandR;

// Floria.X11.RandR
// ================
// Pure Pascal wire-protocol implementation of X11 RandR (1.5 GetMonitors,
// SelectInput, ScreenChangeNotify/RRNotify decoding) plus XINERAMA fallback
// queries for multi-monitor geometry detection.

interface

uses
  SysUtils, Floria.X11.Wire, Floria.X11.Core;

const
  X11_RANDR_EV_SCREEN_CHANGE = 0;
  X11_RANDR_EV_NOTIFY        = 1;

  X11_RANDR_NOTIFY_MASK_SCREEN_CHANGE = 1 shl 0;
  X11_RANDR_NOTIFY_MASK_CRTC_CHANGE   = 1 shl 1;
  X11_RANDR_NOTIFY_MASK_OUTPUT_CHANGE = 1 shl 2;
  X11_RANDR_NOTIFY_MASK_OUTPUT_PROP   = 1 shl 3;

  X11_RANDR_SUBCODE_CRTC_CHANGE       = 0;
  X11_RANDR_SUBCODE_OUTPUT_CHANGE     = 1;
  X11_RANDR_SUBCODE_OUTPUT_PROPERTY   = 2;
  X11_RANDR_SUBCODE_PROVIDER_CHANGE   = 3;

type
  TX11RandRInfo = record
    Available    : Boolean;
    MajorOpcode  : Byte;
    FirstEvent   : Byte;
    FirstError   : Byte;
    MajorVersion : UInt32;
    MinorVersion : UInt32;
  end;

  TX11MonitorGeometry = record
    NameAtom  : UInt32;
    Name      : string;
    Primary   : Boolean;
    Automatic : Boolean;
    X         : Int32;
    Y         : Int32;
    Width     : Int32;
    Height    : Int32;
    WidthMm   : UInt32;
    HeightMm  : UInt32;
  end;
  TX11MonitorGeometryArray = array of TX11MonitorGeometry;

  TX11RandRScreenChangeEvent = record
    Rotation        : Byte;
    Sequence        : UInt16;
    Timestamp       : UInt32;
    ConfigTimestamp : UInt32;
    Root            : UInt32;
    Window          : UInt32;
    SizeID          : UInt16;
    SubpixelOrder   : UInt16;
    WidthInPixels   : UInt16;
    HeightInPixels  : UInt16;
    WidthInMm       : UInt16;
    HeightInMm      : UInt16;
  end;

function X11QueryRandRExtension(AConn: TX11Connection; AReqMajor: UInt32 = 1;
  AReqMinor: UInt32 = 5): TX11RandRInfo;
procedure X11RandRSelectInput(AConn: TX11Connection; const ARandr: TX11RandRInfo;
  AWindow: UInt32; AEnableMask: UInt16);
function X11RandRGetMonitorsSync(AConn: TX11Connection; const ARandr: TX11RandRInfo;
  AWindow: UInt32; AGetActive: Boolean = True; AResolveNames: Boolean = True): TX11MonitorGeometryArray;

function X11QueryXineramaScreensSync(AConn: TX11Connection): TX11MonitorGeometryArray;

function X11IsRandRScreenChangeNotify(const ARandr: TX11RandRInfo; ARawType: Byte): Boolean;
function X11IsRandRNotify(const ARandr: TX11RandRInfo; ARawType: Byte): Boolean;
function X11IsRandREvent(const ARandr: TX11RandRInfo; ARawType: Byte): Boolean;
function X11DecodeRandRScreenChange(const ARandr: TX11RandRInfo; const ARaw: TBytes;
  out AOut: TX11RandRScreenChangeEvent): Boolean;

implementation

const
  RANDR_OP_QUERY_VERSION = 0;
  RANDR_OP_SELECT_INPUT  = 4;
  RANDR_OP_GET_MONITORS  = 42;

  XINERAMA_OP_IS_ACTIVE     = 4;
  XINERAMA_OP_QUERY_SCREENS = 5;

function X11QueryRandRExtension(AConn: TX11Connection; AReqMajor: UInt32;
  AReqMinor: UInt32): TX11RandRInfo;
var
  Ext: TX11ExtensionInfo;
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
begin
  FillByte(Result, SizeOf(Result), 0);
  if (AConn = nil) or (not AConn.Connected) then Exit;

  Ext := AConn.QueryExtensionSync('RANDR');
  if not Ext.Present then Exit;

  W.Reset(12);
  W.WriteU32(AReqMajor);
  W.WriteU32(AReqMinor);
  if AConn.SendRequest(Ext.MajorOpcode, RANDR_OP_QUERY_VERSION, @W.Buf[0], W.Len, xrkReply, Cookie) and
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

procedure X11RandRSelectInput(AConn: TX11Connection; const ARandr: TX11RandRInfo;
  AWindow: UInt32; AEnableMask: UInt16);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not ARandr.Available) or (AWindow = 0) then Exit;
  W.Reset(12);
  W.WriteU32(AWindow);
  W.WriteU16(AEnableMask);
  W.WriteU16(0);
  AConn.SendVoid(ARandr.MajorOpcode, RANDR_OP_SELECT_INPUT, @W.Buf[0], W.Len);
end;

function X11RandRGetMonitorsSync(AConn: TX11Connection; const ARandr: TX11RandRInfo;
  AWindow: UInt32; AGetActive: Boolean; AResolveNames: Boolean): TX11MonitorGeometryArray;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
  NMonitors, I: UInt32;
  NOut: UInt16;
  Off: Int32;
begin
  SetLength(Result, 0);
  if (AConn = nil) or (not ARandr.Available) or (AWindow = 0) then Exit;

  W.Reset(12);
  W.WriteU32(AWindow);
  if AGetActive then W.WriteU8(1) else W.WriteU8(0);
  W.WriteU8(0);
  W.WriteU16(0);
  if not (AConn.SendRequest(ARandr.MajorOpcode, RANDR_OP_GET_MONITORS, @W.Buf[0], W.Len, xrkReply, Cookie) and
          AConn.AwaitReply(Cookie, Reply, Err) and (Length(Reply) >= 32)) then
    Exit;

  NMonitors := ReadU32LE(Reply, 12);
  if NMonitors = 0 then Exit;

  SetLength(Result, Int32(NMonitors));
  Off := 32;
  for I := 0 to NMonitors - 1 do
  begin
    if Off + 24 > Length(Reply) then
    begin
      SetLength(Result, Int32(I));
      Break;
    end;
    Result[I].NameAtom  := ReadU32LE(Reply, Off + 0);
    Result[I].Primary   := Reply[Off + 4] <> 0;
    Result[I].Automatic := Reply[Off + 5] <> 0;
    NOut                := ReadU16LE(Reply, Off + 6);
    Result[I].X         := Int32(ReadI16LE(Reply, Off + 8));
    Result[I].Y         := Int32(ReadI16LE(Reply, Off + 10));
    Result[I].Width     := Int32(ReadU16LE(Reply, Off + 12));
    Result[I].Height    := Int32(ReadU16LE(Reply, Off + 14));
    Result[I].WidthMm   := ReadU32LE(Reply, Off + 16);
    Result[I].HeightMm  := ReadU32LE(Reply, Off + 20);
    Result[I].Name      := '';
    Inc(Off, 24 + Int32(NOut) * 4);
  end;

  if AResolveNames then
  begin
    for I := 0 to UInt32(Length(Result)) - 1 do
    begin
      if Result[I].NameAtom <> 0 then
        Result[I].Name := X11GetAtomNameSync(AConn, Result[I].NameAtom);
      if Result[I].Name = '' then
        Result[I].Name := 'Monitor-' + IntToStr(I);
    end;
  end;
end;

function X11QueryXineramaScreensSync(AConn: TX11Connection): TX11MonitorGeometryArray;
var
  Ext: TX11ExtensionInfo;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
  NumScreens, I: UInt32;
  Off: Int32;
begin
  SetLength(Result, 0);
  if (AConn = nil) or (not AConn.Connected) then Exit;

  Ext := AConn.QueryExtensionSync('XINERAMA');
  if not Ext.Present then Exit;

  if not (AConn.SendRequest(Ext.MajorOpcode, XINERAMA_OP_IS_ACTIVE, nil, 0, xrkReply, Cookie) and
          AConn.AwaitReply(Cookie, Reply, Err) and (Length(Reply) >= 12)) then
    Exit;

  if ReadU32LE(Reply, 8) = 0 then Exit;

  if not (AConn.SendRequest(Ext.MajorOpcode, XINERAMA_OP_QUERY_SCREENS, nil, 0, xrkReply, Cookie) and
          AConn.AwaitReply(Cookie, Reply, Err) and (Length(Reply) >= 32)) then
    Exit;

  NumScreens := ReadU32LE(Reply, 8);
  if NumScreens = 0 then Exit;

  SetLength(Result, Int32(NumScreens));
  Off := 32;
  for I := 0 to NumScreens - 1 do
  begin
    if Off + 8 > Length(Reply) then
    begin
      SetLength(Result, Int32(I));
      Break;
    end;
    Result[I].NameAtom  := 0;
    Result[I].Name      := 'Xinerama-' + IntToStr(I);
    Result[I].Primary   := I = 0;
    Result[I].Automatic := True;
    Result[I].X         := Int32(ReadI16LE(Reply, Off + 0));
    Result[I].Y         := Int32(ReadI16LE(Reply, Off + 2));
    Result[I].Width     := Int32(ReadU16LE(Reply, Off + 4));
    Result[I].Height    := Int32(ReadU16LE(Reply, Off + 6));
    Result[I].WidthMm   := 0;
    Result[I].HeightMm  := 0;
    Inc(Off, 8);
  end;
end;

function X11IsRandRScreenChangeNotify(const ARandr: TX11RandRInfo; ARawType: Byte): Boolean;
begin
  Result := ARandr.Available and ((ARawType and $7F) = (ARandr.FirstEvent + X11_RANDR_EV_SCREEN_CHANGE));
end;

function X11IsRandRNotify(const ARandr: TX11RandRInfo; ARawType: Byte): Boolean;
begin
  Result := ARandr.Available and ((ARawType and $7F) = (ARandr.FirstEvent + X11_RANDR_EV_NOTIFY));
end;

function X11IsRandREvent(const ARandr: TX11RandRInfo; ARawType: Byte): Boolean;
begin
  Result := X11IsRandRScreenChangeNotify(ARandr, ARawType) or
            X11IsRandRNotify(ARandr, ARawType);
end;

function X11DecodeRandRScreenChange(const ARandr: TX11RandRInfo; const ARaw: TBytes;
  out AOut: TX11RandRScreenChangeEvent): Boolean;
begin
  FillByte(AOut, SizeOf(AOut), 0);
  if (Length(ARaw) < 32) or (not X11IsRandRScreenChangeNotify(ARandr, ARaw[0])) then
    Exit(False);

  AOut.Rotation        := ARaw[1];
  AOut.Sequence        := ReadU16LE(ARaw, 2);
  AOut.Timestamp       := ReadU32LE(ARaw, 4);
  AOut.ConfigTimestamp := ReadU32LE(ARaw, 8);
  AOut.Root            := ReadU32LE(ARaw, 12);
  AOut.Window          := ReadU32LE(ARaw, 16);
  AOut.SizeID          := ReadU16LE(ARaw, 20);
  AOut.SubpixelOrder   := ReadU16LE(ARaw, 22);
  AOut.WidthInPixels   := ReadU16LE(ARaw, 24);
  AOut.HeightInPixels  := ReadU16LE(ARaw, 26);
  AOut.WidthInMm       := ReadU16LE(ARaw, 28);
  AOut.HeightInMm      := ReadU16LE(ARaw, 30);
  Result := True;
end;

end.
