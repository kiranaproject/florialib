unit Floria.X11.XFixes;

// Floria.X11.XFixes
// =================
// Pure Pascal XFixes Extension wire client (QueryVersion, Regions, ShapeRegion,
// Cursor visibility/naming, and SelectionNotify events). Zero dependency on libxcb-xfixes.

interface

uses
  SysUtils, Floria.X11.Wire, Floria.X11.Core;

const
  X11_XFIXES_SEL_MASK_SET_OWNER      = 1;
  X11_XFIXES_SEL_MASK_WIN_DESTROY    = 2;
  X11_XFIXES_SEL_MASK_CLIENT_CLOSE   = 4;

type
  TX11XFixesInfo = record
    Available  : Boolean;
    MajorOpcode: Byte;
    FirstEvent : Byte;
    FirstError : Byte;
    MajorVer   : UInt32;
    MinorVer   : UInt32;
  end;

function X11QueryXFixesExtension(AConn: TX11Connection; AReqMajor: UInt32 = 5; AReqMinor: UInt32 = 0): TX11XFixesInfo;

function X11XFixesCreateRegion(AConn: TX11Connection; const AXFixes: TX11XFixesInfo;
  const ARects: array of TX11Rect): UInt32;
procedure X11XFixesDestroyRegion(AConn: TX11Connection; const AXFixes: TX11XFixesInfo; ARegion: UInt32);
procedure X11XFixesSetWindowShapeRegion(AConn: TX11Connection; const AXFixes: TX11XFixesInfo;
  ADestWin: UInt32; ADestKind: Byte; AXOff, AYOff: Int16; ARegion: UInt32);
procedure X11XFixesSetPictureClipRegion(AConn: TX11Connection; const AXFixes: TX11XFixesInfo;
  APicture, ARegion: UInt32; AXOrigin, AYOrigin: Int16);
procedure X11XFixesHideCursor(AConn: TX11Connection; const AXFixes: TX11XFixesInfo; AWindow: UInt32);
procedure X11XFixesShowCursor(AConn: TX11Connection; const AXFixes: TX11XFixesInfo; AWindow: UInt32);
procedure X11XFixesSetCursorName(AConn: TX11Connection; const AXFixes: TX11XFixesInfo;
  ACursor: UInt32; const AName: string);
procedure X11XFixesSelectSelectionInput(AConn: TX11Connection; const AXFixes: TX11XFixesInfo;
  AWindow, ASelection, AEventMask: UInt32);

implementation

const
  XFIXES_OP_QUERY_VERSION         = 0;
  XFIXES_OP_SELECT_SELECTION      = 2;
  XFIXES_OP_CREATE_REGION         = 5;
  XFIXES_OP_DESTROY_REGION        = 10;
  XFIXES_OP_SET_WIN_SHAPE_REGION  = 21;
  XFIXES_OP_SET_PICT_CLIP_REGION  = 22;
  XFIXES_OP_SET_CURSOR_NAME       = 23;
  XFIXES_OP_HIDE_CURSOR           = 29;
  XFIXES_OP_SHOW_CURSOR           = 30;

function X11QueryXFixesExtension(AConn: TX11Connection; AReqMajor, AReqMinor: UInt32): TX11XFixesInfo;
var
  Ext: TX11ExtensionInfo;
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
begin
  FillByte(Result, SizeOf(Result), 0);
  if AConn = nil then Exit;
  Ext := AConn.QueryExtensionSync('XFIXES');
  if not Ext.Present then Exit;

  W.Reset(8);
  W.WriteU32(AReqMajor);
  W.WriteU32(AReqMinor);
  if AConn.SendRequest(Ext.MajorOpcode, XFIXES_OP_QUERY_VERSION, @W.Buf[0], W.Len, xrkReply, Cookie) and
     AConn.AwaitReply(Cookie, Reply, Err) and (Length(Reply) >= 16) then
  begin
    Result.MajorOpcode := Ext.MajorOpcode;
    Result.FirstEvent  := Ext.FirstEvent;
    Result.FirstError  := Ext.FirstError;
    Result.MajorVer    := ReadU32LE(Reply, 8);
    Result.MinorVer    := ReadU32LE(Reply, 12);
    Result.Available   := True;
  end;
end;

function X11XFixesCreateRegion(AConn: TX11Connection; const AXFixes: TX11XFixesInfo;
  const ARects: array of TX11Rect): UInt32;
var
  W: TX11PacketWriter;
  I: Int32;
begin
  Result := 0;
  if (AConn = nil) or (not AXFixes.Available) then Exit;
  Result := AConn.GenerateId();
  W.Reset(8 + Length(ARects) * 8);
  W.WriteU32(Result);
  for I := 0 to High(ARects) do
  begin
    W.WriteI16(ARects[I].X);
    W.WriteI16(ARects[I].Y);
    W.WriteU16(ARects[I].Width);
    W.WriteU16(ARects[I].Height);
  end;
  AConn.SendVoid(AXFixes.MajorOpcode, XFIXES_OP_CREATE_REGION, @W.Buf[0], W.Len);
end;

procedure X11XFixesDestroyRegion(AConn: TX11Connection; const AXFixes: TX11XFixesInfo; ARegion: UInt32);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not AXFixes.Available) or (ARegion = 0) then Exit;
  W.Reset(4);
  W.WriteU32(ARegion);
  AConn.SendVoid(AXFixes.MajorOpcode, XFIXES_OP_DESTROY_REGION, @W.Buf[0], W.Len);
end;

procedure X11XFixesSetWindowShapeRegion(AConn: TX11Connection; const AXFixes: TX11XFixesInfo;
  ADestWin: UInt32; ADestKind: Byte; AXOff, AYOff: Int16; ARegion: UInt32);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not AXFixes.Available) then Exit;
  W.Reset(16);
  W.WriteU32(ADestWin);
  W.WriteU8(ADestKind);
  W.WriteU8(0);
  W.WriteU16(0);
  W.WriteI16(AXOff);
  W.WriteI16(AYOff);
  W.WriteU32(ARegion);
  AConn.SendVoid(AXFixes.MajorOpcode, XFIXES_OP_SET_WIN_SHAPE_REGION, @W.Buf[0], W.Len);
end;

procedure X11XFixesSetPictureClipRegion(AConn: TX11Connection; const AXFixes: TX11XFixesInfo;
  APicture, ARegion: UInt32; AXOrigin, AYOrigin: Int16);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not AXFixes.Available) then Exit;
  W.Reset(12);
  W.WriteU32(APicture);
  W.WriteU32(ARegion);
  W.WriteI16(AXOrigin);
  W.WriteI16(AYOrigin);
  AConn.SendVoid(AXFixes.MajorOpcode, XFIXES_OP_SET_PICT_CLIP_REGION, @W.Buf[0], W.Len);
end;

procedure X11XFixesHideCursor(AConn: TX11Connection; const AXFixes: TX11XFixesInfo; AWindow: UInt32);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not AXFixes.Available) then Exit;
  W.Reset(4);
  W.WriteU32(AWindow);
  AConn.SendVoid(AXFixes.MajorOpcode, XFIXES_OP_HIDE_CURSOR, @W.Buf[0], W.Len);
end;

procedure X11XFixesShowCursor(AConn: TX11Connection; const AXFixes: TX11XFixesInfo; AWindow: UInt32);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not AXFixes.Available) then Exit;
  W.Reset(4);
  W.WriteU32(AWindow);
  AConn.SendVoid(AXFixes.MajorOpcode, XFIXES_OP_SHOW_CURSOR, @W.Buf[0], W.Len);
end;

procedure X11XFixesSetCursorName(AConn: TX11Connection; const AXFixes: TX11XFixesInfo;
  ACursor: UInt32; const AName: string);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not AXFixes.Available) or (ACursor = 0) then Exit;
  W.Reset(12 + Length(AName));
  W.WriteU32(ACursor);
  W.WriteU16(UInt16(Length(AName)));
  W.WriteU16(0);
  W.WriteStr(AName);
  W.Pad4();
  AConn.SendVoid(AXFixes.MajorOpcode, XFIXES_OP_SET_CURSOR_NAME, @W.Buf[0], W.Len);
end;

procedure X11XFixesSelectSelectionInput(AConn: TX11Connection; const AXFixes: TX11XFixesInfo;
  AWindow, ASelection, AEventMask: UInt32);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not AXFixes.Available) then Exit;
  W.Reset(12);
  W.WriteU32(AWindow);
  W.WriteU32(ASelection);
  W.WriteU32(AEventMask);
  AConn.SendVoid(AXFixes.MajorOpcode, XFIXES_OP_SELECT_SELECTION, @W.Buf[0], W.Len);
end;

end.
