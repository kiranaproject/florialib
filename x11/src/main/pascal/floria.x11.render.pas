unit Floria.X11.Render;

// Floria.X11.Render
// =================
// Pure Pascal X11 RENDER Extension (v0.11) wire client: PictFormat discovery,
// Picture creation, transforms/filters, Composite, FillRectangles, CreateCursor,
// CreateAnimCursor, and CreateSolidFill. Zero dependency on libxcb-render.

interface

uses
  SysUtils, Floria.X11.Wire, Floria.X11.Core;

const
  X11_RENDER_PICT_TYPE_INDEXED = 0;
  X11_RENDER_PICT_TYPE_DIRECT  = 1;

  X11_RENDER_OP_CLEAR        = 0;
  X11_RENDER_OP_SRC          = 1;
  X11_RENDER_OP_DST          = 2;
  X11_RENDER_OP_OVER         = 3;
  X11_RENDER_OP_OVER_REVERSE = 4;
  X11_RENDER_OP_IN           = 5;
  X11_RENDER_OP_IN_REVERSE   = 6;
  X11_RENDER_OP_OUT          = 7;
  X11_RENDER_OP_OUT_REVERSE  = 8;
  X11_RENDER_OP_ATOP         = 9;
  X11_RENDER_OP_XOR          = 11;
  X11_RENDER_OP_ADD          = 12;

  X11_RENDER_CP_REPEAT           = $00000001;
  X11_RENDER_CP_ALPHA_MAP        = $00000002;
  X11_RENDER_CP_ALPHA_X_ORIGIN   = $00000004;
  X11_RENDER_CP_ALPHA_Y_ORIGIN   = $00000008;
  X11_RENDER_CP_CLIP_X_ORIGIN    = $00000010;
  X11_RENDER_CP_CLIP_Y_ORIGIN    = $00000020;
  X11_RENDER_CP_CLIP_MASK        = $00000040;
  X11_RENDER_CP_GRAPHICS_EXPOSE  = $00000080;
  X11_RENDER_CP_SUBWINDOW_MODE   = $00000100;
  X11_RENDER_CP_POLY_EDGE        = $00000200;
  X11_RENDER_CP_POLY_MODE        = $00000400;
  X11_RENDER_CP_DITHER           = $00000800;
  X11_RENDER_CP_COMPONENT_ALPHA  = $00001000;

  X11_RENDER_REPEAT_NONE    = 0;
  X11_RENDER_REPEAT_NORMAL  = 1;
  X11_RENDER_REPEAT_PAD     = 2;
  X11_RENDER_REPEAT_REFLECT = 3;

  X11_RENDER_SUBWINDOW_CLIP_BY_CHILDREN  = 0;
  X11_RENDER_SUBWINDOW_INCLUDE_INFERIORS = 1;

  X11_RENDER_FIXED_ONE = 65536;

type
  TX11RenderPictFormatInfo = record
    Id       : UInt32;
    PictType : Byte;
    Depth    : Byte;
    RedShift : UInt16;
    RedMask  : UInt16;
    GreenShift: UInt16;
    GreenMask: UInt16;
    BlueShift: UInt16;
    BlueMask : UInt16;
    AlphaShift: UInt16;
    AlphaMask: UInt16;
  end;

  TX11RenderPictVisual = record
    VisualId : UInt32;
    FormatId : UInt32;
  end;

  TX11RenderInfo = record
    Available   : Boolean;
    MajorOpcode : Byte;
    FirstEvent  : Byte;
    FirstError  : Byte;
    MajorVer    : UInt32;
    MinorVer    : UInt32;
    Formats     : array of TX11RenderPictFormatInfo;
    Visuals     : array of TX11RenderPictVisual;
    Argb32Format: UInt32;
    Rgb24Format : UInt32;
    Alpha8Format: UInt32;
    Alpha1Format: UInt32;
  end;

  TX11RenderTransform = record
    M: array[0..2, 0..2] of Int32; // 16.16 fixed point row-major
  end;

  TX11AnimCursorElt = record
    Cursor : UInt32;
    DelayMs: UInt32;
  end;

function X11QueryRenderExtension(AConn: TX11Connection): TX11RenderInfo;
function X11RenderFindFormatForDepth(const ARender: TX11RenderInfo; ADepth: Byte; AWithAlpha: Boolean = True): UInt32;
function X11RenderFindFormatForVisual(const ARender: TX11RenderInfo; AVisualId: UInt32): UInt32;

function X11RenderCreatePicture(AConn: TX11Connection; const ARender: TX11RenderInfo;
  ADrawable, AFormatId, AValueMask: UInt32; const AValues: array of UInt32): UInt32;
procedure X11RenderChangePicture(AConn: TX11Connection; const ARender: TX11RenderInfo;
  APicture, AValueMask: UInt32; const AValues: array of UInt32);
procedure X11RenderSetPictureClipRectangles(AConn: TX11Connection; const ARender: TX11RenderInfo;
  APicture: UInt32; AXOrigin, AYOrigin: Int16; const ARects: array of TX11Rect);
procedure X11RenderFreePicture(AConn: TX11Connection; const ARender: TX11RenderInfo; APicture: UInt32);

procedure X11RenderComposite(AConn: TX11Connection; const ARender: TX11RenderInfo;
  AOp: Byte; ASrc, AMask, ADst: UInt32;
  ASrcX, ASrcY, AMaskX, AMaskY, ADstX, ADstY: Int16; AWidth, AHeight: UInt16);
procedure X11RenderFillRectangles(AConn: TX11Connection; const ARender: TX11RenderInfo;
  AOp: Byte; ADst: UInt32; AR, AG, AB, AA: UInt16; const ARects: array of TX11Rect);

procedure X11RenderSetPictureTransform(AConn: TX11Connection; const ARender: TX11RenderInfo;
  APicture: UInt32; const ATform: TX11RenderTransform);
procedure X11RenderSetPictureFilter(AConn: TX11Connection; const ARender: TX11RenderInfo;
  APicture: UInt32; const AFilter: string);

function X11RenderCreateCursor(AConn: TX11Connection; const ARender: TX11RenderInfo;
  ASourcePicture: UInt32; AXHot, AYHot: UInt16): UInt32;
function X11RenderCreateAnimCursor(AConn: TX11Connection; const ARender: TX11RenderInfo;
  const AElements: array of TX11AnimCursorElt): UInt32;
function X11RenderCreateSolidFill(AConn: TX11Connection; const ARender: TX11RenderInfo;
  AR, AG, AB, AA: UInt16): UInt32;

implementation

const
  RENDER_OP_QUERY_VERSION            = 0;
  RENDER_OP_QUERY_PICT_FORMATS       = 1;
  RENDER_OP_CREATE_PICTURE           = 4;
  RENDER_OP_CHANGE_PICTURE           = 5;
  RENDER_OP_SET_PICT_CLIP_RECTS      = 6;
  RENDER_OP_FREE_PICTURE             = 7;
  RENDER_OP_COMPOSITE                = 8;
  RENDER_OP_FILL_RECTANGLES          = 26;
  RENDER_OP_CREATE_CURSOR            = 27;
  RENDER_OP_SET_PICT_TRANSFORM       = 28;
  RENDER_OP_SET_PICT_FILTER          = 30;
  RENDER_OP_CREATE_ANIM_CURSOR       = 31;
  RENDER_OP_CREATE_SOLID_FILL        = 33;

function X11QueryRenderExtension(AConn: TX11Connection): TX11RenderInfo;
var
  Ext: TX11ExtensionInfo;
  W: TX11PacketWriter;
  VerCookie, FmtCookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
  NumFmt, NumScr, NumVis, Off, I, S, D, V: Int32;
  NumDepths, NumDepthVis: Int32;
  Fmt: TX11RenderPictFormatInfo;
  VisCount: Int32;
begin
  Result.Available := False;
  Result.MajorOpcode := 0;
  Result.FirstEvent := 0;
  Result.FirstError := 0;
  Result.MajorVer := 0;
  Result.MinorVer := 0;
  SetLength(Result.Formats, 0);
  SetLength(Result.Visuals, 0);
  Result.Argb32Format := 0;
  Result.Rgb24Format := 0;
  Result.Alpha8Format := 0;
  Result.Alpha1Format := 0;

  if AConn = nil then Exit;
  Ext := AConn.QueryExtensionSync('RENDER');
  if not Ext.Present then Exit;

  W.Reset(8);
  W.WriteU32(0);
  W.WriteU32(11);
  if not AConn.SendRequest(Ext.MajorOpcode, RENDER_OP_QUERY_VERSION, @W.Buf[0], W.Len, xrkReply, VerCookie) then Exit;
  if not AConn.SendRequest(Ext.MajorOpcode, RENDER_OP_QUERY_PICT_FORMATS, nil, 0, xrkReply, FmtCookie) then Exit;
  AConn.Flush();

  if (not AConn.AwaitReply(VerCookie, Reply, Err)) or (Length(Reply) < 16) then
  begin
    AConn.DiscardSlot(FmtCookie);
    Exit;
  end;

  Result.MajorOpcode := Ext.MajorOpcode;
  Result.FirstEvent  := Ext.FirstEvent;
  Result.FirstError  := Ext.FirstError;
  Result.MajorVer    := ReadU32LE(Reply, 8);
  Result.MinorVer    := ReadU32LE(Reply, 12);

  if (not AConn.AwaitReply(FmtCookie, Reply, Err)) or (Length(Reply) < 32) then Exit;

  NumFmt := Int32(ReadU32LE(Reply, 8));
  NumScr := Int32(ReadU32LE(Reply, 12));
  NumVis := Int32(ReadU32LE(Reply, 20));
  Off := 32;

  SetLength(Result.Formats, NumFmt);
  for I := 0 to NumFmt - 1 do
  begin
    if Off + 28 > Length(Reply) then Break;
    Fmt.Id         := ReadU32LE(Reply, Off + 0);
    Fmt.PictType   := Reply[Off + 4];
    Fmt.Depth      := Reply[Off + 5];
    Fmt.RedShift   := ReadU16LE(Reply, Off + 8);
    Fmt.RedMask    := ReadU16LE(Reply, Off + 10);
    Fmt.GreenShift := ReadU16LE(Reply, Off + 12);
    Fmt.GreenMask  := ReadU16LE(Reply, Off + 14);
    Fmt.BlueShift  := ReadU16LE(Reply, Off + 16);
    Fmt.BlueMask   := ReadU16LE(Reply, Off + 18);
    Fmt.AlphaShift := ReadU16LE(Reply, Off + 20);
    Fmt.AlphaMask  := ReadU16LE(Reply, Off + 22);
    Result.Formats[I] := Fmt;

    if Fmt.PictType = X11_RENDER_PICT_TYPE_DIRECT then
    begin
      if (Fmt.Depth = 32) and (Fmt.AlphaMask = $FF) and (Fmt.RedMask = $FF) and
         (Fmt.AlphaShift = 24) and (Fmt.RedShift = 16) and (Fmt.GreenShift = 8) and (Fmt.BlueShift = 0) then
        Result.Argb32Format := Fmt.Id
      else if (Fmt.Depth = 24) and (Fmt.AlphaMask = 0) and (Fmt.RedMask = $FF) and
              (Fmt.RedShift = 16) and (Fmt.GreenShift = 8) and (Fmt.BlueShift = 0) then
        Result.Rgb24Format := Fmt.Id
      else if (Fmt.Depth = 8) and (Fmt.AlphaMask = $FF) and (Fmt.RedMask = 0) then
        Result.Alpha8Format := Fmt.Id
      else if (Fmt.Depth = 1) and (Fmt.AlphaMask = 1) and (Fmt.RedMask = 0) then
        Result.Alpha1Format := Fmt.Id;
    end;
    Inc(Off, 28);
  end;

  if NumVis > 0 then SetLength(Result.Visuals, NumVis);
  VisCount := 0;
  for S := 0 to NumScr - 1 do
  begin
    if Off + 8 > Length(Reply) then Break;
    NumDepths := Int32(ReadU32LE(Reply, Off + 0));
    Inc(Off, 8);
    for D := 0 to NumDepths - 1 do
    begin
      if Off + 8 > Length(Reply) then Break;
      NumDepthVis := Int32(ReadU16LE(Reply, Off + 2));
      Inc(Off, 8);
      for V := 0 to NumDepthVis - 1 do
      begin
        if Off + 8 > Length(Reply) then Break;
        if VisCount < Length(Result.Visuals) then
        begin
          Result.Visuals[VisCount].VisualId := ReadU32LE(Reply, Off + 0);
          Result.Visuals[VisCount].FormatId := ReadU32LE(Reply, Off + 4);
          Inc(VisCount);
        end;
        Inc(Off, 8);
      end;
    end;
  end;
  if VisCount < Length(Result.Visuals) then
    SetLength(Result.Visuals, VisCount);

  Result.Available := True;
end;

function X11RenderFindFormatForDepth(const ARender: TX11RenderInfo; ADepth: Byte; AWithAlpha: Boolean): UInt32;
var
  I: Int32;
begin
  Result := 0;
  if (ADepth = 32) and AWithAlpha and (ARender.Argb32Format <> 0) then Exit(ARender.Argb32Format);
  if (ADepth = 24) and (not AWithAlpha) and (ARender.Rgb24Format <> 0) then Exit(ARender.Rgb24Format);
  if (ADepth = 8) and (ARender.Alpha8Format <> 0) then Exit(ARender.Alpha8Format);
  if (ADepth = 1) and (ARender.Alpha1Format <> 0) then Exit(ARender.Alpha1Format);

  for I := 0 to High(ARender.Formats) do
  begin
    if (ARender.Formats[I].PictType = X11_RENDER_PICT_TYPE_DIRECT) and
       (ARender.Formats[I].Depth = ADepth) then
    begin
      if (not AWithAlpha) or (ARender.Formats[I].AlphaMask <> 0) then
        Exit(ARender.Formats[I].Id);
      if Result = 0 then Result := ARender.Formats[I].Id;
    end;
  end;
end;

function X11RenderFindFormatForVisual(const ARender: TX11RenderInfo; AVisualId: UInt32): UInt32;
var
  I: Int32;
begin
  Result := 0;
  for I := 0 to High(ARender.Visuals) do
    if ARender.Visuals[I].VisualId = AVisualId then
      Exit(ARender.Visuals[I].FormatId);
end;

function X11RenderCreatePicture(AConn: TX11Connection; const ARender: TX11RenderInfo;
  ADrawable, AFormatId, AValueMask: UInt32; const AValues: array of UInt32): UInt32;
var
  W: TX11PacketWriter;
  I: Int32;
begin
  Result := 0;
  if (AConn = nil) or (not ARender.Available) or (AFormatId = 0) then Exit;
  Result := AConn.GenerateId();
  W.Reset(20 + Length(AValues) * 4);
  W.WriteU32(Result);
  W.WriteU32(ADrawable);
  W.WriteU32(AFormatId);
  W.WriteU32(AValueMask);
  for I := 0 to High(AValues) do
    W.WriteU32(AValues[I]);
  AConn.SendVoid(ARender.MajorOpcode, RENDER_OP_CREATE_PICTURE, @W.Buf[0], W.Len);
end;

procedure X11RenderChangePicture(AConn: TX11Connection; const ARender: TX11RenderInfo;
  APicture, AValueMask: UInt32; const AValues: array of UInt32);
var
  W: TX11PacketWriter;
  I: Int32;
begin
  if (AConn = nil) or (not ARender.Available) or (APicture = 0) then Exit;
  W.Reset(12 + Length(AValues) * 4);
  W.WriteU32(APicture);
  W.WriteU32(AValueMask);
  for I := 0 to High(AValues) do
    W.WriteU32(AValues[I]);
  AConn.SendVoid(ARender.MajorOpcode, RENDER_OP_CHANGE_PICTURE, @W.Buf[0], W.Len);
end;

procedure X11RenderSetPictureClipRectangles(AConn: TX11Connection; const ARender: TX11RenderInfo;
  APicture: UInt32; AXOrigin, AYOrigin: Int16; const ARects: array of TX11Rect);
var
  W: TX11PacketWriter;
  I: Int32;
begin
  if (AConn = nil) or (not ARender.Available) or (APicture = 0) then Exit;
  W.Reset(12 + Length(ARects) * 8);
  W.WriteU32(APicture);
  W.WriteI16(AXOrigin);
  W.WriteI16(AYOrigin);
  for I := 0 to High(ARects) do
  begin
    W.WriteI16(ARects[I].X);
    W.WriteI16(ARects[I].Y);
    W.WriteU16(ARects[I].Width);
    W.WriteU16(ARects[I].Height);
  end;
  AConn.SendVoid(ARender.MajorOpcode, RENDER_OP_SET_PICT_CLIP_RECTS, @W.Buf[0], W.Len);
end;

procedure X11RenderFreePicture(AConn: TX11Connection; const ARender: TX11RenderInfo; APicture: UInt32);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not ARender.Available) or (APicture = 0) then Exit;
  W.Reset(8);
  W.WriteU32(APicture);
  AConn.SendVoid(ARender.MajorOpcode, RENDER_OP_FREE_PICTURE, @W.Buf[0], W.Len);
end;

procedure X11RenderComposite(AConn: TX11Connection; const ARender: TX11RenderInfo;
  AOp: Byte; ASrc, AMask, ADst: UInt32;
  ASrcX, ASrcY, AMaskX, AMaskY, ADstX, ADstY: Int16; AWidth, AHeight: UInt16);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not ARender.Available) then Exit;
  W.Reset(36);
  W.WriteU8(AOp);
  W.WriteU8(0);
  W.WriteU16(0);
  W.WriteU32(ASrc);
  W.WriteU32(AMask);
  W.WriteU32(ADst);
  W.WriteI16(ASrcX);
  W.WriteI16(ASrcY);
  W.WriteI16(AMaskX);
  W.WriteI16(AMaskY);
  W.WriteI16(ADstX);
  W.WriteI16(ADstY);
  W.WriteU16(AWidth);
  W.WriteU16(AHeight);
  AConn.SendVoid(ARender.MajorOpcode, RENDER_OP_COMPOSITE, @W.Buf[0], W.Len);
end;

procedure X11RenderFillRectangles(AConn: TX11Connection; const ARender: TX11RenderInfo;
  AOp: Byte; ADst: UInt32; AR, AG, AB, AA: UInt16; const ARects: array of TX11Rect);
var
  W: TX11PacketWriter;
  I: Int32;
begin
  if (AConn = nil) or (not ARender.Available) or (Length(ARects) = 0) then Exit;
  W.Reset(20 + Length(ARects) * 8);
  W.WriteU8(AOp);
  W.WriteU8(0);
  W.WriteU16(0);
  W.WriteU32(ADst);
  W.WriteU16(AR);
  W.WriteU16(AG);
  W.WriteU16(AB);
  W.WriteU16(AA);
  for I := 0 to High(ARects) do
  begin
    W.WriteI16(ARects[I].X);
    W.WriteI16(ARects[I].Y);
    W.WriteU16(ARects[I].Width);
    W.WriteU16(ARects[I].Height);
  end;
  AConn.SendVoid(ARender.MajorOpcode, RENDER_OP_FILL_RECTANGLES, @W.Buf[0], W.Len);
end;

procedure X11RenderSetPictureTransform(AConn: TX11Connection; const ARender: TX11RenderInfo;
  APicture: UInt32; const ATform: TX11RenderTransform);
var
  W: TX11PacketWriter;
  R, C: Int32;
begin
  if (AConn = nil) or (not ARender.Available) or (APicture = 0) then Exit;
  W.Reset(44);
  W.WriteU32(APicture);
  for R := 0 to 2 do
    for C := 0 to 2 do
      W.WriteI32(ATform.M[R, C]);
  AConn.SendVoid(ARender.MajorOpcode, RENDER_OP_SET_PICT_TRANSFORM, @W.Buf[0], W.Len);
end;

procedure X11RenderSetPictureFilter(AConn: TX11Connection; const ARender: TX11RenderInfo;
  APicture: UInt32; const AFilter: string);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (not ARender.Available) or (APicture = 0) then Exit;
  W.Reset(16 + Length(AFilter));
  W.WriteU32(APicture);
  W.WriteU16(UInt16(Length(AFilter)));
  W.WriteU16(0);
  W.WriteStr(AFilter);
  W.Pad4();
  AConn.SendVoid(ARender.MajorOpcode, RENDER_OP_SET_PICT_FILTER, @W.Buf[0], W.Len);
end;

function X11RenderCreateCursor(AConn: TX11Connection; const ARender: TX11RenderInfo;
  ASourcePicture: UInt32; AXHot, AYHot: UInt16): UInt32;
var
  W: TX11PacketWriter;
begin
  Result := 0;
  if (AConn = nil) or (not ARender.Available) or (ASourcePicture = 0) then Exit;
  Result := AConn.GenerateId();
  W.Reset(16);
  W.WriteU32(Result);
  W.WriteU32(ASourcePicture);
  W.WriteU16(AXHot);
  W.WriteU16(AYHot);
  AConn.SendVoid(ARender.MajorOpcode, RENDER_OP_CREATE_CURSOR, @W.Buf[0], W.Len);
end;

function X11RenderCreateAnimCursor(AConn: TX11Connection; const ARender: TX11RenderInfo;
  const AElements: array of TX11AnimCursorElt): UInt32;
var
  W: TX11PacketWriter;
  I: Int32;
begin
  Result := 0;
  if (AConn = nil) or (not ARender.Available) or (Length(AElements) = 0) then Exit;
  Result := AConn.GenerateId();
  W.Reset(8 + Length(AElements) * 8);
  W.WriteU32(Result);
  for I := 0 to High(AElements) do
  begin
    W.WriteU32(AElements[I].Cursor);
    W.WriteU32(AElements[I].DelayMs);
  end;
  AConn.SendVoid(ARender.MajorOpcode, RENDER_OP_CREATE_ANIM_CURSOR, @W.Buf[0], W.Len);
end;

function X11RenderCreateSolidFill(AConn: TX11Connection; const ARender: TX11RenderInfo;
  AR, AG, AB, AA: UInt16): UInt32;
var
  W: TX11PacketWriter;
begin
  Result := 0;
  if (AConn = nil) or (not ARender.Available) then Exit;
  Result := AConn.GenerateId();
  W.Reset(16);
  W.WriteU32(Result);
  W.WriteU16(AR);
  W.WriteU16(AG);
  W.WriteU16(AB);
  W.WriteU16(AA);
  AConn.SendVoid(ARender.MajorOpcode, RENDER_OP_CREATE_SOLID_FILL, @W.Buf[0], W.Len);
end;

end.
