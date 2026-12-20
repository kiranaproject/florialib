unit Floria.X11.Render.Pictures;

// Floria.X11.Render.Pictures
// ==========================
// Scaled RENDER compositing and pixmap readback built on Floria.X11.Render
// and Floria.X11.Core. Zero libxcb/libxcb-render dependencies.

interface

uses
  SysUtils, Math,
  Floria.X11.Wire,
  Floria.X11.Core,
  Floria.X11.Render,
  Floria.Image.Core;

function X11RenderGetCachedInfo(AConn: TX11Connection): TX11RenderInfo;
procedure X11RenderInvalidateCache();

function X11RenderPictFormatForDepth(AConn: TX11Connection; ADepth: Byte): UInt32;
function X11RenderPictFormatForVisual(AConn: TX11Connection; AVisualId: UInt32): UInt32;

procedure X11RenderFill(AConn: TX11Connection; ADestination: UInt32;
  AR, AG, AB, AA: Float64; AX, AY, AWidth, AHeight: Int32);

function X11RenderCompositeScaled(AConn: TX11Connection;
  ASrcPixmap, ASrcFormat: UInt32; ASrcWidth, ASrcHeight: Int32;
  ADstPixmap, ADstFormat: UInt32; ADstX, ADstY, ADstWidth, ADstHeight: Int32;
  AOp: Byte = X11_RENDER_OP_OVER): Boolean;

function X11RenderPixmapToImage(AConn: TX11Connection; APixmap: UInt32;
  AWidth, AHeight: Int32; AHasAlpha: Boolean): TFloriaImage;

function X11RenderReadPixmap(AConn: TX11Connection; APixmap: UInt32;
  AWidth, AHeight: Int32; ABuffer: Pointer; ABufferSize: Int32): Boolean;

procedure X11DemultiplyBgra(APixels: Pointer; AWidth, AHeight: Int32);

implementation

type
  PUInt32 = ^UInt32;

const
  FORMAT_CACHE_DEPTHS = 33;
  VISUAL_CACHE_SIZE   = 16;

var
  GCachedConnection : TX11Connection = nil;
  GCachedRenderInfo : TX11RenderInfo;
  GCachedFormats    : array[0..FORMAT_CACHE_DEPTHS - 1] of UInt32;
  GCachedKnown      : array[0..FORMAT_CACHE_DEPTHS - 1] of Boolean;
  GVisualIds        : array[0..VISUAL_CACHE_SIZE - 1] of UInt32;
  GVisualFormats    : array[0..VISUAL_CACHE_SIZE - 1] of UInt32;
  GVisualCount      : Int32 = 0;

procedure ResetRenderInfo(out AInfo: TX11RenderInfo);
begin
  AInfo.Available    := False;
  AInfo.MajorOpcode  := 0;
  AInfo.FirstEvent   := 0;
  AInfo.FirstError   := 0;
  AInfo.MajorVer     := 0;
  AInfo.MinorVer     := 0;
  SetLength(AInfo.Formats, 0);
  SetLength(AInfo.Visuals, 0);
  AInfo.Argb32Format := 0;
  AInfo.Rgb24Format  := 0;
  AInfo.Alpha8Format := 0;
  AInfo.Alpha1Format := 0;
end;

procedure ResetCachesForConn(AConn: TX11Connection);
begin
  GCachedConnection := AConn;
  ResetRenderInfo(GCachedRenderInfo);
  FillByte(GCachedFormats, SizeOf(GCachedFormats), 0);
  FillByte(GCachedKnown, SizeOf(GCachedKnown), 0);
  FillByte(GVisualIds, SizeOf(GVisualIds), 0);
  FillByte(GVisualFormats, SizeOf(GVisualFormats), 0);
  GVisualCount := 0;
  if (AConn <> nil) and AConn.Connected then
    GCachedRenderInfo := X11QueryRenderExtension(AConn);
end;

procedure X11RenderInvalidateCache();
begin
  ResetCachesForConn(nil);
end;

function X11RenderGetCachedInfo(AConn: TX11Connection): TX11RenderInfo;
begin
  if AConn = nil then
  begin
    ResetRenderInfo(Result);
    Exit;
  end;
  if (AConn <> GCachedConnection) or (not GCachedRenderInfo.Available) then
    ResetCachesForConn(AConn);
  Result := GCachedRenderInfo;
end;

function X11RenderPictFormatForDepth(AConn: TX11Connection; ADepth: Byte): UInt32;
var
  Render: TX11RenderInfo;
  WithAlpha: Boolean;
begin
  Result := 0;
  if (AConn = nil) or (ADepth >= FORMAT_CACHE_DEPTHS) then Exit;
  Render := X11RenderGetCachedInfo(AConn);
  if not Render.Available then Exit;

  if GCachedKnown[ADepth] then
    Exit(GCachedFormats[ADepth]);

  WithAlpha := ADepth <> 24;
  Result := X11RenderFindFormatForDepth(Render, ADepth, WithAlpha);
  GCachedFormats[ADepth] := Result;
  GCachedKnown[ADepth] := True;
end;

function X11RenderPictFormatForVisual(AConn: TX11Connection; AVisualId: UInt32): UInt32;
var
  Render: TX11RenderInfo;
  I: Int32;
begin
  Result := 0;
  if (AConn = nil) or (AVisualId = 0) then Exit;
  Render := X11RenderGetCachedInfo(AConn);
  if not Render.Available then Exit;

  for I := 0 to GVisualCount - 1 do
    if GVisualIds[I] = AVisualId then
      Exit(GVisualFormats[I]);

  Result := X11RenderFindFormatForVisual(Render, AVisualId);
  if (Result <> 0) and (GVisualCount < VISUAL_CACHE_SIZE) then
  begin
    GVisualIds[GVisualCount] := AVisualId;
    GVisualFormats[GVisualCount] := Result;
    Inc(GVisualCount);
  end;
end;

procedure X11RenderFill(AConn: TX11Connection; ADestination: UInt32;
  AR, AG, AB, AA: Float64; AX, AY, AWidth, AHeight: Int32);
var
  Render: TX11RenderInfo;
  R16, G16, B16, A16: UInt16;
  Rects: array[0..0] of TX11Rect;
begin
  if (AConn = nil) or (ADestination = 0) or (AWidth <= 0) or (AHeight <= 0) then Exit;
  Render := X11RenderGetCachedInfo(AConn);
  if not Render.Available then Exit;

  R16 := Round(EnsureRange(AR, 0.0, 1.0) * 65535);
  G16 := Round(EnsureRange(AG, 0.0, 1.0) * 65535);
  B16 := Round(EnsureRange(AB, 0.0, 1.0) * 65535);
  A16 := Round(EnsureRange(AA, 0.0, 1.0) * 65535);

  Rects[0].X := Int16(AX);
  Rects[0].Y := Int16(AY);
  Rects[0].Width := UInt16(AWidth);
  Rects[0].Height := UInt16(AHeight);

  X11RenderFillRectangles(AConn, Render, X11_RENDER_OP_SRC, ADestination, R16, G16, B16, A16, Rects);
end;

function X11RenderCompositeScaled(AConn: TX11Connection;
  ASrcPixmap, ASrcFormat: UInt32; ASrcWidth, ASrcHeight: Int32;
  ADstPixmap, ADstFormat: UInt32; ADstX, ADstY, ADstWidth, ADstHeight: Int32;
  AOp: Byte): Boolean;
var
  Render: TX11RenderInfo;
  SrcPicture, DstPicture: UInt32;
  Transform: TX11RenderTransform;
  Vals: array[0..0] of UInt32;
  EmptyVals: array of UInt32;
begin
  Result := False;
  if (AConn = nil) or (ASrcPixmap = 0) or (ADstPixmap = 0) then Exit;
  if (ASrcWidth <= 0) or (ASrcHeight <= 0) then Exit;
  if (ADstWidth <= 0) or (ADstHeight <= 0) then Exit;
  if (ASrcFormat = 0) or (ADstFormat = 0) then Exit;

  Render := X11RenderGetCachedInfo(AConn);
  if not Render.Available then Exit;

  Vals[0] := X11_RENDER_REPEAT_PAD;
  SetLength(EmptyVals, 0);
  SrcPicture := X11RenderCreatePicture(AConn, Render, ASrcPixmap, ASrcFormat, X11_RENDER_CP_REPEAT, Vals);
  DstPicture := X11RenderCreatePicture(AConn, Render, ADstPixmap, ADstFormat, 0, EmptyVals);
  if (SrcPicture = 0) or (DstPicture = 0) then
  begin
    if SrcPicture <> 0 then X11RenderFreePicture(AConn, Render, SrcPicture);
    if DstPicture <> 0 then X11RenderFreePicture(AConn, Render, DstPicture);
    Exit;
  end;

  try
    X11RenderSetPictureFilter(AConn, Render, SrcPicture, 'good');

    FillByte(Transform, SizeOf(Transform), 0);
    Transform.M[0, 0] := Round((ASrcWidth / ADstWidth) * X11_RENDER_FIXED_ONE);
    Transform.M[1, 1] := Round((ASrcHeight / ADstHeight) * X11_RENDER_FIXED_ONE);
    Transform.M[2, 2] := X11_RENDER_FIXED_ONE;
    X11RenderSetPictureTransform(AConn, Render, SrcPicture, Transform);

    X11RenderComposite(AConn, Render, AOp, SrcPicture, 0, DstPicture,
      0, 0, 0, 0, Int16(ADstX), Int16(ADstY), UInt16(ADstWidth), UInt16(ADstHeight));
    Result := True;
  finally
    X11RenderFreePicture(AConn, Render, SrcPicture);
    X11RenderFreePicture(AConn, Render, DstPicture);
  end;
end;

function X11RenderPixmapToImage(AConn: TX11Connection; APixmap: UInt32;
  AWidth, AHeight: Int32; AHasAlpha: Boolean): TFloriaImage;
var
  Pixels: TBytes;
  X, Y, RowBytes: Int32;
  SrcRow, DstRow: PByte;
begin
  Result := nil;
  if (AConn = nil) or (APixmap = 0) then Exit;
  if (AWidth <= 0) or (AHeight <= 0) then Exit;

  if not X11GetImageZPixmap(AConn, APixmap, 0, 0, UInt16(AWidth), UInt16(AHeight),
                            UInt32($FFFFFFFF), Pixels) then
    Exit;

  RowBytes := AWidth * 4;
  if Length(Pixels) < RowBytes * AHeight then Exit;

  Result := TFloriaImage.Create(AWidth, AHeight);
  Result.IsPremultiplied := AHasAlpha;

  for Y := 0 to AHeight - 1 do
  begin
    SrcRow := @Pixels[Y * RowBytes];
    DstRow := PByte(Result.Scanline[Y]);
    if AHasAlpha then
      Move(SrcRow^, DstRow^, RowBytes)
    else
      for X := 0 to AWidth - 1 do
        PUInt32(DstRow + (X * 4))^ := PUInt32(SrcRow + (X * 4))^ or UInt32($FF000000);
  end;
end;

function X11RenderReadPixmap(AConn: TX11Connection; APixmap: UInt32;
  AWidth, AHeight: Int32; ABuffer: Pointer; ABufferSize: Int32): Boolean;
var
  Pixels: TBytes;
  NeedBytes: Int32;
begin
  Result := False;
  if (AConn = nil) or (APixmap = 0) or (ABuffer = nil) then Exit;
  if (AWidth <= 0) or (AHeight <= 0) then Exit;

  NeedBytes := AWidth * 4 * AHeight;
  if ABufferSize < NeedBytes then Exit;

  if not X11GetImageZPixmap(AConn, APixmap, 0, 0, UInt16(AWidth), UInt16(AHeight),
                            UInt32($FFFFFFFF), Pixels) then
    Exit;
  if Length(Pixels) < NeedBytes then Exit;

  Move(Pixels[0], PByte(ABuffer)^, NeedBytes);
  Result := True;
end;

procedure X11DemultiplyBgra(APixels: Pointer; AWidth, AHeight: Int32);
var
  P: PByte;
  I, Count, A, V: Int32;
begin
  if (APixels = nil) or (AWidth <= 0) or (AHeight <= 0) then Exit;

  P := PByte(APixels);
  Count := AWidth * AHeight;
  for I := 0 to Count - 1 do
  begin
    A := (P + 3)^;
    if (A > 0) and (A < 255) then
    begin
      V := (P^ * 255 + A div 2) div A;
      if V > 255 then V := 255;
      P^ := Byte(V);
      V := ((P + 1)^ * 255 + A div 2) div A;
      if V > 255 then V := 255;
      (P + 1)^ := Byte(V);
      V := ((P + 2)^ * 255 + A div 2) div A;
      if V > 255 then V := 255;
      (P + 2)^ := Byte(V);
    end;
    P := P + 4;
  end;
end;

initialization
  GCachedConnection := nil;
  GVisualCount := 0;
  ResetRenderInfo(GCachedRenderInfo);
  FillByte(GCachedKnown, SizeOf(GCachedKnown), 0);

end.
