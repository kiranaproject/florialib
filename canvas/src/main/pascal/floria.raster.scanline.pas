unit Floria.Raster.Scanline;

// Floria.Raster.Scanline
// ======================
// Unpacked scanline coverage sweep, winding-rule alpha calculation, and
// span emission onto TFloriaRasterBuffer via Floria.Raster.Blend.


interface

uses
  SysUtils, Math,
  Floria.Geometry,
  Floria.Blend,
  Floria.Image.Core,
  Floria.Raster.Blend,
  Floria.Raster.Types,
  Floria.Raster.Cells;

type
  TFloriaRasterSpanCallback = procedure(
    ADst: PBlendPixel; const AY, AX, ALen: Int32; ACovers: PByte;
    AUserData: Pointer);

  TFloriaCoverageSpan = record
    X   : Int32;
    Len : Int32;
  end;

  // Accumulates coverage spans for a single scanline row.
  TFloriaScanline = class
  private
    FY       : Int32;
    FCovers  : array of Byte;
    FSpans   : array of TFloriaCoverageSpan;
    FSpanCount : Int32;
    FMinX      : Int32;
    FMaxX      : Int32;
    FOffsetX   : Int32;
    FLastX     : Int32;
    procedure EnsureWidth(const AMinX, AMaxX: Int32);
  public
    constructor Create();
    destructor Destroy(); override;

    procedure Reset(const AMinX, AMaxX: Int32);
    procedure ResetSpans();
    procedure AddCell(const X: Int32; const Cover: Byte);
    procedure AddSpan(const X, Len: Int32; const Cover: Byte);
    procedure Finalize(const AY: Int32);

    property Y: Int32 read FY;
    property SpanCount: Int32 read FSpanCount;
    function SpanX(const Index: Int32): Int32; inline;
    function SpanLen(const Index: Int32): Int32; inline;
    function SpanCovers(const Index: Int32): PByte; inline;
  end;

  // Sweeps sorted subpixel cells and renders solid or custom-span fills.
  TFloriaScanlineRasterizer = class
  private
    FCells      : TFloriaRasterizerCells;
    FScanline   : TFloriaScanline;
    FFillRule   : TFillRule;
    FGammaTable : TFloriaGammaTable;
    function CalculateAlpha(const AArea: Int32): Byte; inline;
    function SweepRow(const AY: Int32): Boolean;
  public
    constructor Create();
    destructor Destroy(); override;

    procedure Reset();
    procedure SetClipBox(const X1, Y1, X2, Y2: Int32);
    procedure ClearClipBox();
    procedure SetGamma(const AGamma: Float64);

    procedure MoveToD(const X, Y: Float64); inline;
    procedure LineToD(const X, Y: Float64); inline;
    procedure ClosePolygon(); inline;

    procedure RenderSolid(const ABuf: TFloriaRasterBuffer; const AColor: TBgraPixel;
      const ABlendMode: TFloriaBlendMode = fbmSrcOver);
    procedure RenderSpanCallback(const ABuf: TFloriaRasterBuffer;
      const ACallback: TFloriaRasterSpanCallback; AUserData: Pointer);

    property Cells: TFloriaRasterizerCells read FCells;
    property FillRule: TFillRule read FFillRule write FFillRule;
  end;

implementation

{ TFloriaScanline }

constructor TFloriaScanline.Create();
begin
  inherited Create();
  FSpanCount := 0;
  FMinX := 0;
  FMaxX := 0;
  FOffsetX := 0;
  FLastX := Low(Int32);
end;

destructor TFloriaScanline.Destroy();
begin
  SetLength(FCovers, 0);
  SetLength(FSpans, 0);
  inherited Destroy();
end;

procedure TFloriaScanline.EnsureWidth(const AMinX, AMaxX: Int32);
var
  SpanWidth: Int32;
begin
  SpanWidth := (AMaxX - AMinX) + 4;
  if SpanWidth < 64 then SpanWidth := 64;
  if Length(FCovers) < SpanWidth then
    SetLength(FCovers, SpanWidth);
  if Length(FSpans) < SpanWidth then
    SetLength(FSpans, SpanWidth);
  FMinX := AMinX;
  FMaxX := AMaxX;
  FOffsetX := -AMinX;
end;

procedure TFloriaScanline.Reset(const AMinX, AMaxX: Int32);
begin
  EnsureWidth(AMinX, AMaxX);
  ResetSpans();
end;

procedure TFloriaScanline.ResetSpans();
begin
  FSpanCount := 0;
  FLastX := Low(Int32);
end;

procedure TFloriaScanline.AddCell(const X: Int32; const Cover: Byte);
var
  Idx: Int32;
begin
  if (X < FMinX) or (X > FMaxX) or (Cover = 0) then Exit;
  Idx := X + FOffsetX;
  FCovers[Idx] := Cover;
  if X = FLastX + 1 then
    Inc(FSpans[FSpanCount - 1].Len)
  else
  begin
    FSpans[FSpanCount].X := X;
    FSpans[FSpanCount].Len := 1;
    Inc(FSpanCount);
  end;
  FLastX := X;
end;

procedure TFloriaScanline.AddSpan(const X, Len: Int32; const Cover: Byte);
var
  StartX, EndX, ClampedLen, Idx: Int32;
begin
  if (Len <= 0) or (Cover = 0) then Exit;
  StartX := X;
  EndX := X + Len - 1;
  if StartX < FMinX then StartX := FMinX;
  if EndX > FMaxX then EndX := FMaxX;
  ClampedLen := EndX - StartX + 1;
  if ClampedLen <= 0 then Exit;

  Idx := StartX + FOffsetX;
  FillByte(FCovers[Idx], ClampedLen, Cover);

  if (FSpanCount > 0) and (StartX = FLastX + 1) then
    Inc(FSpans[FSpanCount - 1].Len, ClampedLen)
  else
  begin
    FSpans[FSpanCount].X := StartX;
    FSpans[FSpanCount].Len := ClampedLen;
    Inc(FSpanCount);
  end;
  FLastX := EndX;
end;

procedure TFloriaScanline.Finalize(const AY: Int32);
begin
  FY := AY;
end;

function TFloriaScanline.SpanX(const Index: Int32): Int32;
begin
  Result := FSpans[Index].X;
end;

function TFloriaScanline.SpanLen(const Index: Int32): Int32;
begin
  Result := FSpans[Index].Len;
end;

function TFloriaScanline.SpanCovers(const Index: Int32): PByte;
begin
  Result := @FCovers[FSpans[Index].X + FOffsetX];
end;

{ TFloriaScanlineRasterizer }

constructor TFloriaScanlineRasterizer.Create();
begin
  inherited Create();
  FCells := TFloriaRasterizerCells.Create();
  FScanline := TFloriaScanline.Create();
  FFillRule := frNonZero;
  FloriaGammaIdentity(FGammaTable);
end;

destructor TFloriaScanlineRasterizer.Destroy();
begin
  FScanline := nil;
  FCells := nil;
  inherited Destroy();
end;

procedure TFloriaScanlineRasterizer.Reset();
begin
  FCells.Reset();
  FScanline.ResetSpans();
end;

procedure TFloriaScanlineRasterizer.SetClipBox(const X1, Y1, X2, Y2: Int32);
begin
  FCells.SetClipBox(X1, Y1, X2, Y2);
end;

procedure TFloriaScanlineRasterizer.ClearClipBox();
begin
  FCells.ClearClipBox();
end;

procedure TFloriaScanlineRasterizer.SetGamma(const AGamma: Float64);
begin
  FloriaGammaPower(FGammaTable, AGamma);
end;

procedure TFloriaScanlineRasterizer.MoveToD(const X, Y: Float64);
begin
  FCells.MoveToD(X, Y);
end;

procedure TFloriaScanlineRasterizer.LineToD(const X, Y: Float64);
begin
  FCells.LineToD(X, Y);
end;

procedure TFloriaScanlineRasterizer.ClosePolygon();
begin
  FCells.ClosePolygon();
end;

function TFloriaScanlineRasterizer.CalculateAlpha(const AArea: Int32): Byte;
var
  Cover: Int32;
begin
  Cover := SarLongint(AArea, POLY_SUBPIXEL_SHIFT * 2 + 1 - RASTER_AA_SHIFT);
  if Cover < 0 then Cover := -Cover;

  if FFillRule = frEvenOdd then
  begin
    Cover := Cover and RASTER_AA_MASK2;
    if Cover > RASTER_AA_SCALE then
      Cover := RASTER_AA_SCALE2 - Cover;
  end;

  if Cover > RASTER_AA_MASK then
    Cover := RASTER_AA_MASK;

  Result := FGammaTable[Byte(Cover)];
end;

function TFloriaScanlineRasterizer.SweepRow(const AY: Int32): Boolean;
var
  CellCount, I, X, NextX, Cover, Area, SumArea: Int32;
  CellsPtr: PPFloriaRasterCell;
  CurCell: PFloriaRasterCell;
  Alpha: Byte;
begin
  CellCount := FCells.ScanlineCellCount(AY);
  if CellCount <= 0 then
    Exit(False);

  CellsPtr := FCells.ScanlineCells(AY);
  FScanline.ResetSpans();
  Cover := 0;
  I := 0;

  while I < CellCount do
  begin
    CurCell := (CellsPtr + I)^;
    X := CurCell^.X;
    SumArea := CurCell^.Area;
    Inc(Cover, CurCell^.Cover);
    Inc(I);

    while (I < CellCount) and ((CellsPtr + I)^^.X = X) do
    begin
      CurCell := (CellsPtr + I)^;
      Inc(SumArea, CurCell^.Area);
      Inc(Cover, CurCell^.Cover);
      Inc(I);
    end;

    if SumArea <> 0 then
    begin
      Area := (Cover shl (POLY_SUBPIXEL_SHIFT + 1)) - SumArea;
      Alpha := CalculateAlpha(Area);
      if Alpha > 0 then
        FScanline.AddCell(X, Alpha);
      Inc(X);
    end;

    // Emit the uniform winding run from X up to the next cell or right clip boundary.
    if I < CellCount then
      NextX := (CellsPtr + I)^^.X
    else
      NextX := FScanline.FMaxX + 1;

    if NextX > X then
    begin
      Alpha := CalculateAlpha(Cover shl (POLY_SUBPIXEL_SHIFT + 1));
      if Alpha > 0 then
        FScanline.AddSpan(X, NextX - X, Alpha);
    end;
  end;

  if FScanline.SpanCount > 0 then
  begin
    FScanline.Finalize(AY);
    Result := True;
  end
  else
    Result := False;
end;

procedure TFloriaScanlineRasterizer.RenderSolid(const ABuf: TFloriaRasterBuffer;
  const AColor: TBgraPixel; const ABlendMode: TFloriaBlendMode);
var
  YMin, YMax, XMin, XMax, Y, SIdx, SX, SLen: Int32;
  Src: TBlendPixel;
  RowPtr: PBlendPixel;
begin
  if not ABuf.IsValid() then Exit;
  FCells.EnsureSorted();
  if (FCells.CellCount = 0) or (FCells.MaxY < FCells.MinY) then Exit;

  YMin := Max(FCells.MinY, 0);
  YMax := Min(FCells.MaxY, ABuf.Height - 1);
  XMin := Max(FCells.MinX, 0);
  XMax := Min(FCells.MaxX, ABuf.Width - 1);
  if FCells.ClipEnabled then
  begin
    YMin := Max(YMin, FCells.ClipY1);
    YMax := Min(YMax, FCells.ClipY2 - 1);
    XMin := Max(XMin, FCells.ClipX1);
    XMax := Min(XMax, FCells.ClipX2 - 1);
  end;
  if (YMin > YMax) or (XMin > XMax) then Exit;

  // Premultiply source once per path
  Src.A := AColor.A;
  Src.R := Byte((Int32(AColor.R) * Int32(AColor.A) + 127) div 255);
  Src.G := Byte((Int32(AColor.G) * Int32(AColor.A) + 127) div 255);
  Src.B := Byte((Int32(AColor.B) * Int32(AColor.A) + 127) div 255);

  FScanline.Reset(XMin, XMax);
  for Y := YMin to YMax do
  begin
    if SweepRow(Y) then
    begin
      RowPtr := PBlendPixel(ABuf.Scanline(Y));
      for SIdx := 0 to FScanline.SpanCount - 1 do
      begin
        SX := FScanline.SpanX(SIdx);
        SLen := FScanline.SpanLen(SIdx);
        FloriaBlendSpanSolid(RowPtr + SX, SLen, Src, FScanline.SpanCovers(SIdx), ABlendMode);
      end;
    end;
  end;
end;

procedure TFloriaScanlineRasterizer.RenderSpanCallback(const ABuf: TFloriaRasterBuffer;
  const ACallback: TFloriaRasterSpanCallback; AUserData: Pointer);
var
  YMin, YMax, XMin, XMax, Y, SIdx, SX, SLen: Int32;
  RowPtr: PBlendPixel;
begin
  if not ABuf.IsValid() or not Assigned(ACallback) then Exit;
  FCells.EnsureSorted();
  if (FCells.CellCount = 0) or (FCells.MaxY < FCells.MinY) then Exit;

  YMin := Max(FCells.MinY, 0);
  YMax := Min(FCells.MaxY, ABuf.Height - 1);
  XMin := Max(FCells.MinX, 0);
  XMax := Min(FCells.MaxX, ABuf.Width - 1);
  if FCells.ClipEnabled then
  begin
    YMin := Max(YMin, FCells.ClipY1);
    YMax := Min(YMax, FCells.ClipY2 - 1);
    XMin := Max(XMin, FCells.ClipX1);
    XMax := Min(XMax, FCells.ClipX2 - 1);
  end;
  if (YMin > YMax) or (XMin > XMax) then Exit;

  FScanline.Reset(XMin, XMax);
  for Y := YMin to YMax do
  begin
    if SweepRow(Y) then
    begin
      RowPtr := PBlendPixel(ABuf.Scanline(Y));
      for SIdx := 0 to FScanline.SpanCount - 1 do
      begin
        SX := FScanline.SpanX(SIdx);
        SLen := FScanline.SpanLen(SIdx);
        ACallback(RowPtr + SX, Y, SX, SLen, FScanline.SpanCovers(SIdx), AUserData);
      end;
    end;
  end;
end;

end.
