unit Floria.X11.Damage;

// Floria.X11.Damage
// =================
// Pure Pascal wire-protocol implementation of the X11 DAMAGE extension (1.1):
// QueryVersion, Create, Destroy, Subtract, Add, and DamageNotify decoding.

interface

uses
  SysUtils, Floria.X11.Wire;

const
  X11_DAMAGE_REPORT_RAW_RECTANGLES   = 0;
  X11_DAMAGE_REPORT_DELTA_RECTANGLES = 1;
  X11_DAMAGE_REPORT_BOUNDING_BOX     = 2;
  X11_DAMAGE_REPORT_NON_EMPTY        = 3;

  X11_DAMAGE_EV_NOTIFY               = 0;
  X11_DAMAGE_NOTIFY_MORE             = $80;

type
  TX11DamageInfo = record
    Available    : Boolean;
    MajorOpcode  : Byte;
    FirstEvent   : Byte;
    FirstError   : Byte;
    MajorVersion : UInt32;
    MinorVersion : UInt32;
  end;

  TX11DamageNotifyEvent = record
    Level      : Byte;
    More       : Boolean;
    Sequence   : UInt16;
    Drawable   : UInt32;
    Damage     : UInt32;
    Timestamp  : UInt32;
    AreaX      : Int16;
    AreaY      : Int16;
    AreaWidth  : UInt16;
    AreaHeight : UInt16;
    GeomX      : Int16;
    GeomY      : Int16;
    GeomWidth  : UInt16;
    GeomHeight : UInt16;
  end;

function X11QueryDamageExtension(AConn: TX11Connection; AReqMajor: UInt32 = 1;
  AReqMinor: UInt32 = 1): TX11DamageInfo;

function X11DamageCreate(AConn: TX11Connection; const ADmg: TX11DamageInfo;
  ADrawable: UInt32; ALevel: Byte = X11_DAMAGE_REPORT_NON_EMPTY): UInt32;
procedure X11DamageDestroy(AConn: TX11Connection; const ADmg: TX11DamageInfo;
  ADamage: UInt32);
procedure X11DamageSubtract(AConn: TX11Connection; const ADmg: TX11DamageInfo;
  ADamage: UInt32; ARepair: UInt32 = 0; AParts: UInt32 = 0);
procedure X11DamageAdd(AConn: TX11Connection; const ADmg: TX11DamageInfo;
  ADrawable, ARegion: UInt32);

function X11IsDamageNotify(const ADmg: TX11DamageInfo; const ARaw: TBytes): Boolean; overload;
function X11IsDamageNotify(const ADmg: TX11DamageInfo; ARawType: Byte): Boolean; overload;
function X11DecodeDamageNotify(const ADmg: TX11DamageInfo; const ARaw: TBytes;
  out AOut: TX11DamageNotifyEvent): Boolean;

implementation

const
  DAMAGE_OP_QUERY_VERSION = 0;
  DAMAGE_OP_CREATE        = 1;
  DAMAGE_OP_DESTROY       = 2;
  DAMAGE_OP_SUBTRACT      = 3;
  DAMAGE_OP_ADD           = 4;

function X11QueryDamageExtension(AConn: TX11Connection; AReqMajor: UInt32;
  AReqMinor: UInt32): TX11DamageInfo;
var
  Ext: TX11ExtensionInfo;
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
begin
  FillByte(Result, SizeOf(Result), 0);
  if (AConn = nil) or (not AConn.Connected) then Exit;

  Ext := AConn.QueryExtensionSync('DAMAGE');
  if not Ext.Present then Exit;

  W.Reset(12);
  W.WriteU32(AReqMajor);
  W.WriteU32(AReqMinor);
  if AConn.SendRequest(Ext.MajorOpcode, DAMAGE_OP_QUERY_VERSION, @W.Buf[0], W.Len, xrkReply, Cookie) and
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

function X11DamageCreate(AConn: TX11Connection; const ADmg: TX11DamageInfo;
  ADrawable: UInt32; ALevel: Byte): UInt32;
var
  W: TX11PacketWriter;
begin
  Result := 0;
  if (AConn = nil) or (not ADmg.Available) or (ADrawable = 0) then Exit;
  Result := AConn.GenerateId();
  W.Reset(16);
  W.WriteU32(Result);
  W.WriteU32(ADrawable);
  W.WriteU8(ALevel);
  W.WriteU8(0);
  W.WriteU16(0);
  if not AConn.SendVoid(ADmg.MajorOpcode, DAMAGE_OP_CREATE, @W.Buf[0], W.Len) then
    Result := 0;
end;

procedure X11DamageDestroy(AConn: TX11Connection; const ADmg: TX11DamageInfo;
  ADamage: UInt32);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not ADmg.Available) or (ADamage = 0) then Exit;
  W.Reset(8);
  W.WriteU32(ADamage);
  AConn.SendVoid(ADmg.MajorOpcode, DAMAGE_OP_DESTROY, @W.Buf[0], W.Len);
end;

procedure X11DamageSubtract(AConn: TX11Connection; const ADmg: TX11DamageInfo;
  ADamage, ARepair, AParts: UInt32);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not ADmg.Available) or (ADamage = 0) then Exit;
  W.Reset(16);
  W.WriteU32(ADamage);
  W.WriteU32(ARepair);
  W.WriteU32(AParts);
  AConn.SendVoid(ADmg.MajorOpcode, DAMAGE_OP_SUBTRACT, @W.Buf[0], W.Len);
end;

procedure X11DamageAdd(AConn: TX11Connection; const ADmg: TX11DamageInfo;
  ADrawable, ARegion: UInt32);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not ADmg.Available) or (ADrawable = 0) then Exit;
  W.Reset(12);
  W.WriteU32(ADrawable);
  W.WriteU32(ARegion);
  AConn.SendVoid(ADmg.MajorOpcode, DAMAGE_OP_ADD, @W.Buf[0], W.Len);
end;

function X11IsDamageNotify(const ADmg: TX11DamageInfo; ARawType: Byte): Boolean;
begin
  Result := ADmg.Available and ((ARawType and $7F) = (ADmg.FirstEvent + X11_DAMAGE_EV_NOTIFY));
end;

function X11IsDamageNotify(const ADmg: TX11DamageInfo; const ARaw: TBytes): Boolean;
begin
  Result := (Length(ARaw) >= 32) and X11IsDamageNotify(ADmg, ARaw[0]);
end;

function X11DecodeDamageNotify(const ADmg: TX11DamageInfo; const ARaw: TBytes;
  out AOut: TX11DamageNotifyEvent): Boolean;
var
  RawLvl: Byte;
begin
  FillByte(AOut, SizeOf(AOut), 0);
  if not X11IsDamageNotify(ADmg, ARaw) then Exit(False);

  RawLvl          := ARaw[1];
  AOut.More       := (RawLvl and X11_DAMAGE_NOTIFY_MORE) <> 0;
  AOut.Level      := RawLvl and $7F;
  AOut.Sequence   := ReadU16LE(ARaw, 2);
  AOut.Drawable   := ReadU32LE(ARaw, 4);
  AOut.Damage     := ReadU32LE(ARaw, 8);
  AOut.Timestamp  := ReadU32LE(ARaw, 12);
  AOut.AreaX      := ReadI16LE(ARaw, 16);
  AOut.AreaY      := ReadI16LE(ARaw, 18);
  AOut.AreaWidth  := ReadU16LE(ARaw, 20);
  AOut.AreaHeight := ReadU16LE(ARaw, 22);
  AOut.GeomX      := ReadI16LE(ARaw, 24);
  AOut.GeomY      := ReadI16LE(ARaw, 26);
  AOut.GeomWidth  := ReadU16LE(ARaw, 28);
  AOut.GeomHeight := ReadU16LE(ARaw, 30);
  Result := True;
end;

end.
