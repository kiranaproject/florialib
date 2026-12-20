unit Floria.X11.Shape;

// Floria.X11.Shape
// ================
// Pure Pascal X11 Nonrectangular Window Shape Extension (SHAPE v1.1).
// Zero dependency on libxcb-shape.

interface

uses
  SysUtils, Floria.X11.Wire, Floria.X11.Core;

const
  X11_SHAPE_SO_SET       = 0;
  X11_SHAPE_SO_UNION     = 1;
  X11_SHAPE_SO_INTERSECT = 2;
  X11_SHAPE_SO_SUBTRACT  = 3;
  X11_SHAPE_SO_INVERT    = 4;

  X11_SHAPE_SK_BOUNDING  = 0;
  X11_SHAPE_SK_CLIP      = 1;
  X11_SHAPE_SK_INPUT     = 2;

  X11_SHAPE_ORDER_UNSORTED = 0;
  X11_SHAPE_ORDER_YSORTED  = 1;
  X11_SHAPE_ORDER_YXSORTED = 2;
  X11_SHAPE_ORDER_YXBANDED = 3;

type
  TX11ShapeInfo = record
    Available  : Boolean;
    MajorOpcode: Byte;
    FirstEvent : Byte;
    MajorVer   : UInt16;
    MinorVer   : UInt16;
  end;

function X11QueryShapeExtension(AConn: TX11Connection): TX11ShapeInfo;
procedure X11ShapeRectangles(AConn: TX11Connection; const AShape: TX11ShapeInfo;
  AOp, ADestKind, AOrdering: Byte; ADestWin: UInt32; AXOff, AYOff: Int16;
  const ARects: array of TX11Rect);
procedure X11ShapeMask(AConn: TX11Connection; const AShape: TX11ShapeInfo;
  AOp, ADestKind: Byte; ADestWin: UInt32; AXOff, AYOff: Int16; ASrcBitmap: UInt32);
procedure X11ShapeCombine(AConn: TX11Connection; const AShape: TX11ShapeInfo;
  AOp, ADestKind, ASrcKind: Byte; ADestWin: UInt32; AXOff, AYOff: Int16; ASrcWin: UInt32);
procedure X11ShapeSelectInput(AConn: TX11Connection; const AShape: TX11ShapeInfo;
  AWindow: UInt32; AEnable: Boolean);

implementation

const
  SHAPE_OP_QUERY_VERSION = 0;
  SHAPE_OP_RECTANGLES    = 1;
  SHAPE_OP_MASK          = 2;
  SHAPE_OP_COMBINE       = 3;
  SHAPE_OP_SELECT_INPUT  = 6;

function X11QueryShapeExtension(AConn: TX11Connection): TX11ShapeInfo;
var
  Ext: TX11ExtensionInfo;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
begin
  FillByte(Result, SizeOf(Result), 0);
  if AConn = nil then Exit;
  Ext := AConn.QueryExtensionSync('SHAPE');
  if not Ext.Present then Exit;

  if AConn.SendRequest(Ext.MajorOpcode, SHAPE_OP_QUERY_VERSION, nil, 0, xrkReply, Cookie) and
     AConn.AwaitReply(Cookie, Reply, Err) and (Length(Reply) >= 12) then
  begin
    Result.MajorOpcode := Ext.MajorOpcode;
    Result.FirstEvent  := Ext.FirstEvent;
    Result.MajorVer    := ReadU16LE(Reply, 8);
    Result.MinorVer    := ReadU16LE(Reply, 10);
    Result.Available   := True;
  end;
end;

procedure X11ShapeRectangles(AConn: TX11Connection; const AShape: TX11ShapeInfo;
  AOp, ADestKind, AOrdering: Byte; ADestWin: UInt32; AXOff, AYOff: Int16;
  const ARects: array of TX11Rect);
var
  W: TX11PacketWriter;
  I: Int32;
begin
  if (AConn = nil) or (not AShape.Available) then Exit;
  W.Reset(16 + Length(ARects) * 8);
  W.WriteU8(AOp);
  W.WriteU8(ADestKind);
  W.WriteU8(AOrdering);
  W.WriteU8(0);
  W.WriteU32(ADestWin);
  W.WriteI16(AXOff);
  W.WriteI16(AYOff);
  for I := 0 to High(ARects) do
  begin
    W.WriteI16(ARects[I].X);
    W.WriteI16(ARects[I].Y);
    W.WriteU16(ARects[I].Width);
    W.WriteU16(ARects[I].Height);
  end;
  AConn.SendVoid(AShape.MajorOpcode, SHAPE_OP_RECTANGLES, @W.Buf[0], W.Len);
end;

procedure X11ShapeMask(AConn: TX11Connection; const AShape: TX11ShapeInfo;
  AOp, ADestKind: Byte; ADestWin: UInt32; AXOff, AYOff: Int16; ASrcBitmap: UInt32);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not AShape.Available) then Exit;
  W.Reset(16);
  W.WriteU8(AOp);
  W.WriteU8(ADestKind);
  W.WriteU16(0);
  W.WriteU32(ADestWin);
  W.WriteI16(AXOff);
  W.WriteI16(AYOff);
  W.WriteU32(ASrcBitmap);
  AConn.SendVoid(AShape.MajorOpcode, SHAPE_OP_MASK, @W.Buf[0], W.Len);
end;

procedure X11ShapeCombine(AConn: TX11Connection; const AShape: TX11ShapeInfo;
  AOp, ADestKind, ASrcKind: Byte; ADestWin: UInt32; AXOff, AYOff: Int16; ASrcWin: UInt32);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not AShape.Available) then Exit;
  W.Reset(16);
  W.WriteU8(AOp);
  W.WriteU8(ADestKind);
  W.WriteU8(ASrcKind);
  W.WriteU8(0);
  W.WriteU32(ADestWin);
  W.WriteI16(AXOff);
  W.WriteI16(AYOff);
  W.WriteU32(ASrcWin);
  AConn.SendVoid(AShape.MajorOpcode, SHAPE_OP_COMBINE, @W.Buf[0], W.Len);
end;

procedure X11ShapeSelectInput(AConn: TX11Connection; const AShape: TX11ShapeInfo;
  AWindow: UInt32; AEnable: Boolean);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not AShape.Available) then Exit;
  W.Reset(8);
  W.WriteU32(AWindow);
  if AEnable then W.WriteU8(1) else W.WriteU8(0);
  W.WriteU8(0);
  W.WriteU16(0);
  AConn.SendVoid(AShape.MajorOpcode, SHAPE_OP_SELECT_INPUT, @W.Buf[0], W.Len);
end;

end.
