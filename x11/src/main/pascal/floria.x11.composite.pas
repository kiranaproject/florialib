unit Floria.X11.Composite;

// Floria.X11.Composite
// ====================
// Pure Pascal wire-protocol implementation of the X11 Composite extension (0.4):
// manual/automatic redirection, NameWindowPixmap, CreateRegionFromBorderClip,
// and GetOverlayWindow / ReleaseOverlayWindow.

interface

uses
  SysUtils, Floria.X11.Wire;

const
  X11_COMPOSITE_REDIRECT_AUTOMATIC = 0;
  X11_COMPOSITE_REDIRECT_MANUAL    = 1;

type
  TX11CompositeInfo = record
    Available    : Boolean;
    MajorOpcode  : Byte;
    FirstEvent   : Byte;
    FirstError   : Byte;
    MajorVersion : UInt32;
    MinorVersion : UInt32;
  end;

function X11QueryCompositeExtension(AConn: TX11Connection; AReqMajor: UInt32 = 0;
  AReqMinor: UInt32 = 4): TX11CompositeInfo;

procedure X11CompositeRedirectWindow(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32; AUpdate: Byte = X11_COMPOSITE_REDIRECT_MANUAL);
function X11CompositeRedirectWindowChecked(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32; AUpdate: Byte; out AErr: TX11RawError): Boolean;

procedure X11CompositeRedirectSubwindows(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32; AUpdate: Byte = X11_COMPOSITE_REDIRECT_MANUAL);
function X11CompositeRedirectSubwindowsChecked(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32; AUpdate: Byte; out AErr: TX11RawError): Boolean;

procedure X11CompositeUnredirectWindow(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32; AUpdate: Byte = X11_COMPOSITE_REDIRECT_MANUAL);
function X11CompositeUnredirectWindowChecked(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32; AUpdate: Byte; out AErr: TX11RawError): Boolean;

procedure X11CompositeUnredirectSubwindows(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32; AUpdate: Byte = X11_COMPOSITE_REDIRECT_MANUAL);

procedure X11CompositeCreateRegionFromBorderClip(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  ARegion, AWindow: UInt32);
function X11CompositeNameWindowPixmap(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32): UInt32;
function X11CompositeGetOverlayWindowSync(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32): UInt32;
procedure X11CompositeReleaseOverlayWindow(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32);

implementation

const
  COMP_OP_QUERY_VERSION                  = 0;
  COMP_OP_REDIRECT_WINDOW                = 1;
  COMP_OP_REDIRECT_SUBWINDOWS            = 2;
  COMP_OP_UNREDIRECT_WINDOW              = 3;
  COMP_OP_UNREDIRECT_SUBWINDOWS          = 4;
  COMP_OP_CREATE_REGION_FROM_BORDER_CLIP = 5;
  COMP_OP_NAME_WINDOW_PIXMAP             = 6;
  COMP_OP_GET_OVERLAY_WINDOW             = 7;
  COMP_OP_RELEASE_OVERLAY_WINDOW         = 8;

function X11QueryCompositeExtension(AConn: TX11Connection; AReqMajor: UInt32;
  AReqMinor: UInt32): TX11CompositeInfo;
var
  Ext: TX11ExtensionInfo;
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
begin
  FillByte(Result, SizeOf(Result), 0);
  if (AConn = nil) or (not AConn.Connected) then Exit;

  Ext := AConn.QueryExtensionSync('Composite');
  if not Ext.Present then Exit;

  W.Reset(12);
  W.WriteU32(AReqMajor);
  W.WriteU32(AReqMinor);
  if AConn.SendRequest(Ext.MajorOpcode, COMP_OP_QUERY_VERSION, @W.Buf[0], W.Len, xrkReply, Cookie) and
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

procedure SendRedirectReq(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AMinorOp: Byte; AWindow: UInt32; AUpdate: Byte);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not AComp.Available) or (AWindow = 0) then Exit;
  W.Reset(12);
  W.WriteU32(AWindow);
  W.WriteU8(AUpdate);
  W.WriteU8(0);
  W.WriteU16(0);
  AConn.SendVoid(AComp.MajorOpcode, AMinorOp, @W.Buf[0], W.Len);
end;

function SendRedirectReqChecked(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AMinorOp: Byte; AWindow: UInt32; AUpdate: Byte; out AErr: TX11RawError): Boolean;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
begin
  FillByte(AErr, SizeOf(AErr), 0);
  if (AConn = nil) or (not AComp.Available) or (AWindow = 0) then Exit(False);
  W.Reset(12);
  W.WriteU32(AWindow);
  W.WriteU8(AUpdate);
  W.WriteU8(0);
  W.WriteU16(0);
  Result := AConn.SendRequest(AComp.MajorOpcode, AMinorOp, @W.Buf[0], W.Len, xrkCheckedVoid, Cookie) and
            AConn.CheckRequest(Cookie, AErr);
end;

procedure X11CompositeRedirectWindow(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32; AUpdate: Byte);
begin
  SendRedirectReq(AConn, AComp, COMP_OP_REDIRECT_WINDOW, AWindow, AUpdate);
end;

function X11CompositeRedirectWindowChecked(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32; AUpdate: Byte; out AErr: TX11RawError): Boolean;
begin
  Result := SendRedirectReqChecked(AConn, AComp, COMP_OP_REDIRECT_WINDOW, AWindow, AUpdate, AErr);
end;

procedure X11CompositeRedirectSubwindows(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32; AUpdate: Byte);
begin
  SendRedirectReq(AConn, AComp, COMP_OP_REDIRECT_SUBWINDOWS, AWindow, AUpdate);
end;

function X11CompositeRedirectSubwindowsChecked(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32; AUpdate: Byte; out AErr: TX11RawError): Boolean;
begin
  Result := SendRedirectReqChecked(AConn, AComp, COMP_OP_REDIRECT_SUBWINDOWS, AWindow, AUpdate, AErr);
end;

procedure X11CompositeUnredirectWindow(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32; AUpdate: Byte);
begin
  SendRedirectReq(AConn, AComp, COMP_OP_UNREDIRECT_WINDOW, AWindow, AUpdate);
end;

function X11CompositeUnredirectWindowChecked(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32; AUpdate: Byte; out AErr: TX11RawError): Boolean;
begin
  Result := SendRedirectReqChecked(AConn, AComp, COMP_OP_UNREDIRECT_WINDOW, AWindow, AUpdate, AErr);
end;

procedure X11CompositeUnredirectSubwindows(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32; AUpdate: Byte);
begin
  SendRedirectReq(AConn, AComp, COMP_OP_UNREDIRECT_SUBWINDOWS, AWindow, AUpdate);
end;

procedure X11CompositeCreateRegionFromBorderClip(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  ARegion, AWindow: UInt32);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not AComp.Available) then Exit;
  W.Reset(12);
  W.WriteU32(ARegion);
  W.WriteU32(AWindow);
  AConn.SendVoid(AComp.MajorOpcode, COMP_OP_CREATE_REGION_FROM_BORDER_CLIP, @W.Buf[0], W.Len);
end;

function X11CompositeNameWindowPixmap(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32): UInt32;
var
  W: TX11PacketWriter;
begin
  Result := 0;
  if (AConn = nil) or (not AComp.Available) or (AWindow = 0) then Exit;
  Result := AConn.GenerateId();
  W.Reset(12);
  W.WriteU32(AWindow);
  W.WriteU32(Result);
  if not AConn.SendVoid(AComp.MajorOpcode, COMP_OP_NAME_WINDOW_PIXMAP, @W.Buf[0], W.Len) then
    Result := 0;
end;

function X11CompositeGetOverlayWindowSync(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32): UInt32;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
begin
  Result := 0;
  if (AConn = nil) or (not AComp.Available) or (AWindow = 0) then Exit;
  W.Reset(8);
  W.WriteU32(AWindow);
  if AConn.SendRequest(AComp.MajorOpcode, COMP_OP_GET_OVERLAY_WINDOW, @W.Buf[0], W.Len, xrkReply, Cookie) and
     AConn.AwaitReply(Cookie, Reply, Err) and (Length(Reply) >= 12) then
    Result := ReadU32LE(Reply, 8);
end;

procedure X11CompositeReleaseOverlayWindow(AConn: TX11Connection; const AComp: TX11CompositeInfo;
  AWindow: UInt32);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not AComp.Available) or (AWindow = 0) then Exit;
  W.Reset(8);
  W.WriteU32(AWindow);
  AConn.SendVoid(AComp.MajorOpcode, COMP_OP_RELEASE_OVERLAY_WINDOW, @W.Buf[0], W.Len);
end;

end.
