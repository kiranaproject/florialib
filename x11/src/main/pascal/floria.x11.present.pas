unit Floria.X11.Present;

// Floria.X11.Present
// ==================
// Pure Pascal wire-protocol implementation of the X11 Present extension (1.2):
// QueryVersion, QueryCapabilities, SelectInput, Pixmap, NotifyMSC, and
// X GenericEvent (type 35) decoding for ConfigureNotify, CompleteNotify, and IdleNotify.

interface

uses
  SysUtils, Floria.X11.Wire;

const
  X11_PRESENT_OPTION_NONE           = 0;
  X11_PRESENT_OPTION_ASYNC          = 1 shl 0;
  X11_PRESENT_OPTION_COPY           = 1 shl 1;
  X11_PRESENT_OPTION_UST            = 1 shl 2;
  X11_PRESENT_OPTION_SUBOPTIMAL     = 1 shl 3;
  X11_PRESENT_OPTION_ASYNC_MAY_TEAR = 1 shl 4;

  X11_PRESENT_CAP_NONE              = 0;
  X11_PRESENT_CAP_ASYNC             = 1 shl 0;
  X11_PRESENT_CAP_FENCE             = 1 shl 1;
  X11_PRESENT_CAP_UST               = 1 shl 2;
  X11_PRESENT_CAP_ASYNC_MAY_TEAR    = 1 shl 3;

  X11_PRESENT_EV_CONFIGURE_NOTIFY   = 0;
  X11_PRESENT_EV_COMPLETE_NOTIFY    = 1;
  X11_PRESENT_EV_IDLE_NOTIFY        = 2;

  X11_PRESENT_MASK_CONFIGURE_NOTIFY = 1 shl 0;
  X11_PRESENT_MASK_COMPLETE_NOTIFY  = 1 shl 1;
  X11_PRESENT_MASK_IDLE_NOTIFY      = 1 shl 2;

  X11_PRESENT_COMPLETE_KIND_PIXMAP  = 0;
  X11_PRESENT_COMPLETE_KIND_MSC     = 1;

  X11_PRESENT_COMPLETE_MODE_COPY            = 0;
  X11_PRESENT_COMPLETE_MODE_FLIP            = 1;
  X11_PRESENT_COMPLETE_MODE_SKIP            = 2;
  X11_PRESENT_COMPLETE_MODE_SUBOPTIMAL_COPY = 3;

type
  TX11PresentInfo = record
    Available    : Boolean;
    MajorOpcode  : Byte;
    FirstEvent   : Byte;
    FirstError   : Byte;
    MajorVersion : UInt32;
    MinorVersion : UInt32;
  end;

  TX11PresentEventKind = (
    pekUnknown,
    pekConfigureNotify,
    pekCompleteNotify,
    pekIdleNotify
  );

  TX11PresentEvent = record
    Kind         : TX11PresentEventKind;
    EventId      : UInt32;
    Window       : UInt32;
    Serial       : UInt32;
    Pixmap       : UInt32;
    IdleFence    : UInt32;
    CompleteKind : Byte;
    CompleteMode : Byte;
    Ust          : UInt64;
    Msc          : UInt64;
    X            : Int16;
    Y            : Int16;
    Width        : UInt16;
    Height       : UInt16;
    OffX         : Int16;
    OffY         : Int16;
    PixmapWidth  : UInt16;
    PixmapHeight : UInt16;
    PixmapFlags  : UInt32;
  end;

function X11QueryPresentExtension(AConn: TX11Connection; AReqMajor: UInt32 = 1;
  AReqMinor: UInt32 = 2): TX11PresentInfo;

function X11PresentQueryCapabilitiesSync(AConn: TX11Connection; const APresent: TX11PresentInfo;
  ATarget: UInt32): UInt32;

function X11PresentSelectInput(AConn: TX11Connection; const APresent: TX11PresentInfo;
  AWindow, AEventMask: UInt32): UInt32;

function X11PresentPixmap(AConn: TX11Connection; const APresent: TX11PresentInfo;
  AWindow, APixmap, ASerial: UInt32; AValidRegion: UInt32 = 0; AUpdateRegion: UInt32 = 0;
  AXOff: Int16 = 0; AYOff: Int16 = 0; ATargetCrtc: UInt32 = 0;
  AWaitFence: UInt32 = 0; AIdleFence: UInt32 = 0; AOptions: UInt32 = X11_PRESENT_OPTION_NONE;
  ATargetMsc: UInt64 = 0; ADivisor: UInt64 = 0; ARemainder: UInt64 = 0): Boolean;

procedure X11PresentNotifyMSC(AConn: TX11Connection; const APresent: TX11PresentInfo;
  AWindow, ASerial: UInt32; ATargetMsc, ADivisor, ARemainder: UInt64);

function X11IsPresentEvent(const APresent: TX11PresentInfo; const ARaw: TBytes): Boolean;
function X11DecodePresentEvent(const APresent: TX11PresentInfo; const ARaw: TBytes;
  out AOut: TX11PresentEvent): Boolean;

implementation

const
  PRESENT_OP_QUERY_VERSION      = 0;
  PRESENT_OP_PIXMAP             = 1;
  PRESENT_OP_NOTIFY_MSC         = 2;
  PRESENT_OP_SELECT_INPUT       = 3;
  PRESENT_OP_QUERY_CAPABILITIES = 4;

  X11_GENERIC_EVENT_TYPE        = 35;

procedure WriteU64LE(var W: TX11PacketWriter; V: UInt64); inline;
begin
  W.WriteU32(UInt32(V and $FFFFFFFF));
  W.WriteU32(UInt32((V shr 32) and $FFFFFFFF));
end;

function ReadU64LE(const B: TBytes; Off: Int32): UInt64; inline;
begin
  Result := UInt64(ReadU32LE(B, Off)) or (UInt64(ReadU32LE(B, Off + 4)) shl 32);
end;

function X11QueryPresentExtension(AConn: TX11Connection; AReqMajor: UInt32;
  AReqMinor: UInt32): TX11PresentInfo;
var
  Ext: TX11ExtensionInfo;
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
begin
  FillByte(Result, SizeOf(Result), 0);
  if (AConn = nil) or (not AConn.Connected) then Exit;

  Ext := AConn.QueryExtensionSync('Present');
  if not Ext.Present then Exit;

  W.Reset(12);
  W.WriteU32(AReqMajor);
  W.WriteU32(AReqMinor);
  if AConn.SendRequest(Ext.MajorOpcode, PRESENT_OP_QUERY_VERSION, @W.Buf[0], W.Len, xrkReply, Cookie) and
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

function X11PresentQueryCapabilitiesSync(AConn: TX11Connection; const APresent: TX11PresentInfo;
  ATarget: UInt32): UInt32;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
begin
  Result := 0;
  if (AConn = nil) or (not AConn.Connected) or (not APresent.Available) or (ATarget = 0) then Exit;

  W.Reset(8);
  W.WriteU32(ATarget);
  if AConn.SendRequest(APresent.MajorOpcode, PRESENT_OP_QUERY_CAPABILITIES, @W.Buf[0], W.Len, xrkReply, Cookie) and
     AConn.AwaitReply(Cookie, Reply, Err) and (Length(Reply) >= 12) then
    Result := ReadU32LE(Reply, 8);
end;

function X11PresentSelectInput(AConn: TX11Connection; const APresent: TX11PresentInfo;
  AWindow, AEventMask: UInt32): UInt32;
var
  W: TX11PacketWriter;
begin
  Result := 0;
  if (AConn = nil) or (not AConn.Connected) or (not APresent.Available) or (AWindow = 0) then Exit;
  Result := AConn.GenerateId();
  W.Reset(16);
  W.WriteU32(Result);
  W.WriteU32(AWindow);
  W.WriteU32(AEventMask);
  if not AConn.SendVoid(APresent.MajorOpcode, PRESENT_OP_SELECT_INPUT, @W.Buf[0], W.Len) then
    Result := 0;
end;

function X11PresentPixmap(AConn: TX11Connection; const APresent: TX11PresentInfo;
  AWindow, APixmap, ASerial: UInt32; AValidRegion: UInt32; AUpdateRegion: UInt32;
  AXOff: Int16; AYOff: Int16; ATargetCrtc: UInt32;
  AWaitFence: UInt32; AIdleFence: UInt32; AOptions: UInt32;
  ATargetMsc: UInt64; ADivisor: UInt64; ARemainder: UInt64): Boolean;
var
  W: TX11PacketWriter;
begin
  Result := False;
  if (AConn = nil) or (not AConn.Connected) or (not APresent.Available) then Exit;
  if (AWindow = 0) or (APixmap = 0) then Exit;

  W.Reset(72);
  W.WriteU32(AWindow);
  W.WriteU32(APixmap);
  W.WriteU32(ASerial);
  W.WriteU32(AValidRegion);
  W.WriteU32(AUpdateRegion);
  W.WriteI16(AXOff);
  W.WriteI16(AYOff);
  W.WriteU32(ATargetCrtc);
  W.WriteU32(AWaitFence);
  W.WriteU32(AIdleFence);
  W.WriteU32(AOptions);
  W.WriteU32(0); // pad1 before 64-bit MSC fields
  WriteU64LE(W, ATargetMsc);
  WriteU64LE(W, ADivisor);
  WriteU64LE(W, ARemainder);
  Result := AConn.SendVoid(APresent.MajorOpcode, PRESENT_OP_PIXMAP, @W.Buf[0], W.Len);
end;

procedure X11PresentNotifyMSC(AConn: TX11Connection; const APresent: TX11PresentInfo;
  AWindow, ASerial: UInt32; ATargetMsc, ADivisor, ARemainder: UInt64);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not AConn.Connected) or (not APresent.Available) or (AWindow = 0) then Exit;
  W.Reset(40);
  W.WriteU32(AWindow);
  W.WriteU32(ASerial);
  W.WriteU32(0);
  WriteU64LE(W, ATargetMsc);
  WriteU64LE(W, ADivisor);
  WriteU64LE(W, ARemainder);
  AConn.SendVoid(APresent.MajorOpcode, PRESENT_OP_NOTIFY_MSC, @W.Buf[0], W.Len);
end;

function X11IsPresentEvent(const APresent: TX11PresentInfo; const ARaw: TBytes): Boolean;
begin
  Result := APresent.Available and
            (Length(ARaw) >= 32) and
            ((ARaw[0] and $7F) = X11_GENERIC_EVENT_TYPE) and
            (ARaw[1] = APresent.MajorOpcode);
end;

function X11DecodePresentEvent(const APresent: TX11PresentInfo; const ARaw: TBytes;
  out AOut: TX11PresentEvent): Boolean;
var
  EvType: UInt16;
begin
  FillByte(AOut, SizeOf(AOut), 0);
  if not X11IsPresentEvent(APresent, ARaw) then Exit(False);

  EvType := ReadU16LE(ARaw, 8);
  case EvType of
    X11_PRESENT_EV_CONFIGURE_NOTIFY:
      begin
        if Length(ARaw) < 40 then Exit(False);
        AOut.Kind         := pekConfigureNotify;
        AOut.EventId      := ReadU32LE(ARaw, 12);
        AOut.Window       := ReadU32LE(ARaw, 16);
        AOut.X            := ReadI16LE(ARaw, 20);
        AOut.Y            := ReadI16LE(ARaw, 22);
        AOut.Width        := ReadU16LE(ARaw, 24);
        AOut.Height       := ReadU16LE(ARaw, 26);
        AOut.OffX         := ReadI16LE(ARaw, 28);
        AOut.OffY         := ReadI16LE(ARaw, 30);
        AOut.PixmapWidth  := ReadU16LE(ARaw, 32);
        AOut.PixmapHeight := ReadU16LE(ARaw, 34);
        AOut.PixmapFlags  := ReadU32LE(ARaw, 36);
        Result := True;
      end;
    X11_PRESENT_EV_COMPLETE_NOTIFY:
      begin
        if Length(ARaw) < 40 then Exit(False);
        AOut.Kind         := pekCompleteNotify;
        AOut.CompleteKind := ARaw[10];
        AOut.CompleteMode := ARaw[11];
        AOut.EventId      := ReadU32LE(ARaw, 12);
        AOut.Window       := ReadU32LE(ARaw, 16);
        AOut.Serial       := ReadU32LE(ARaw, 20);
        AOut.Ust          := ReadU64LE(ARaw, 24);
        AOut.Msc          := ReadU64LE(ARaw, 32);
        Result := True;
      end;
    X11_PRESENT_EV_IDLE_NOTIFY:
      begin
        if Length(ARaw) < 32 then Exit(False);
        AOut.Kind      := pekIdleNotify;
        AOut.EventId   := ReadU32LE(ARaw, 12);
        AOut.Window    := ReadU32LE(ARaw, 16);
        AOut.Serial    := ReadU32LE(ARaw, 20);
        AOut.Pixmap    := ReadU32LE(ARaw, 24);
        AOut.IdleFence := ReadU32LE(ARaw, 28);
        Result := True;
      end;
  else
    AOut.Kind := pekUnknown;
    Result := False;
  end;
end;

end.
