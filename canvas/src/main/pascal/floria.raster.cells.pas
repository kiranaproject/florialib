unit Floria.Raster.Cells;

// Floria.Raster.Cells
// ===================
// 24.8 fixed-point subpixel edge cell accumulator and per-scanline sorter
// for 256-level analytic anti-aliased polygon rasterization.


interface

uses
  SysUtils, Math,
  Floria.Raster.Types;

type
  TFloriaRasterCell = record
    X     : Int32;
    Y     : Int32;
    Cover : Int32;
    Area  : Int32;
  end;
  PFloriaRasterCell = ^TFloriaRasterCell;
  PPFloriaRasterCell = ^PFloriaRasterCell;
  TFloriaRasterCellPtrArray = array of PFloriaRasterCell;

  // Stores subpixel coverage cells grouped and sorted by scanline.
  TFloriaRasterizerCells = class
  private
    FCells        : array of TFloriaRasterCell;
    FCellCount    : Int32;
    FMinX, FMaxX  : Int32;
    FMinY, FMaxY  : Int32;
    FClipEnabled  : Boolean;
    FClipX1       : Int32; // Inclusive pixel bounds
    FClipY1       : Int32;
    FClipX2       : Int32; // Exclusive pixel bounds
    FClipY2       : Int32;
    FStartX       : Int32; // Subpixel 24.8 cursor
    FStartY       : Int32;
    FCurX         : Int32;
    FCurY         : Int32;
    FHasSubpath   : Boolean;
    FSorted       : Boolean;
    FSortedCells  : array of PFloriaRasterCell;
    FRowOffsets   : array of Int32; // Start index in FSortedCells per (Y - FMinY)
    FRowCounts    : array of Int32;
    FWritePos     : array of Int32;

    procedure AppendCell(const AX, AY, ACover, AArea: Int32); inline;
    procedure RenderHLine(const EY, X1: Int32; Y1: Int32; const X2, Y2: Int32);
    procedure RenderLine(X1, Y1, X2, Y2: Int32);
    procedure SortCells();
    procedure SortCellSlice(ALow, AHigh: Int32);
  public
    constructor Create();
    destructor Destroy(); override;

    procedure Reset();
    procedure SetClipBox(const X1, Y1, X2, Y2: Int32);
    procedure ClearClipBox();

    procedure MoveTo(const SubX, SubY: Int32);
    procedure LineTo(const SubX, SubY: Int32);
    procedure ClosePolygon();

    procedure MoveToD(const X, Y: Float64); inline;
    procedure LineToD(const X, Y: Float64); inline;

    procedure EnsureSorted();
    function ScanlineCellCount(const Y: Int32): Int32; inline;
    function ScanlineCells(const Y: Int32): PPFloriaRasterCell; inline;

    property CellCount: Int32 read FCellCount;
    property MinX: Int32 read FMinX;
    property MaxX: Int32 read FMaxX;
    property MinY: Int32 read FMinY;
    property MaxY: Int32 read FMaxY;
    property ClipEnabled: Boolean read FClipEnabled;
    property ClipX1: Int32 read FClipX1;
    property ClipY1: Int32 read FClipY1;
    property ClipX2: Int32 read FClipX2;
    property ClipY2: Int32 read FClipY2;
  end;

implementation

constructor TFloriaRasterizerCells.Create();
begin
  inherited Create();
  SetLength(FCells, 1024);
  FCellCount := 0;
  FClipEnabled := False;
  FClipX1 := 0;
  FClipY1 := 0;
  FClipX2 := 0;
  FClipY2 := 0;
  Reset();
end;

destructor TFloriaRasterizerCells.Destroy();
begin
  SetLength(FCells, 0);
  SetLength(FSortedCells, 0);
  SetLength(FRowOffsets, 0);
  SetLength(FRowCounts, 0);
  SetLength(FWritePos, 0);
  inherited Destroy();
end;

procedure TFloriaRasterizerCells.Reset();
begin
  FCellCount := 0;
  FMinX := High(Int32);
  FMinY := High(Int32);
  FMaxX := Low(Int32);
  FMaxY := Low(Int32);
  FStartX := 0;
  FStartY := 0;
  FCurX := 0;
  FCurY := 0;
  FHasSubpath := False;
  FSorted := False;
end;

procedure TFloriaRasterizerCells.SetClipBox(const X1, Y1, X2, Y2: Int32);
begin
  FClipEnabled := True;
  FClipX1 := X1;
  FClipY1 := Y1;
  FClipX2 := X2;
  FClipY2 := Y2;
end;

procedure TFloriaRasterizerCells.ClearClipBox();
begin
  FClipEnabled := False;
end;

procedure TFloriaRasterizerCells.AppendCell(const AX, AY, ACover, AArea: Int32);
var
  CellX, CellArea: Int32;
  NewCap: Int32;
  P: PFloriaRasterCell;
begin
  if (ACover = 0) and (AArea = 0) then Exit;

  if FClipEnabled then
  begin
    if (AY < FClipY1) or (AY >= FClipY2) then Exit;
    if AX >= FClipX2 then
    begin
      if (FClipX2 - 1) > FMaxX then FMaxX := FClipX2 - 1;
      Exit;
    end;
    if AX < FClipX1 then
    begin
      // Preserve winding accumulation on the left clip boundary without
      // distorting inside-cell partial area.
      CellX := FClipX1;
      CellArea := 0;
    end
    else
    begin
      CellX := AX;
      CellArea := AArea;
    end;
  end
  else
  begin
    CellX := AX;
    CellArea := AArea;
  end;

  if FCellCount >= Length(FCells) then
  begin
    NewCap := Length(FCells) * 2;
    if NewCap < 1024 then NewCap := 1024;
    SetLength(FCells, NewCap);
  end;

  P := @FCells[FCellCount];
  P^.X := CellX;
  P^.Y := AY;
  P^.Cover := ACover;
  P^.Area := CellArea;
  Inc(FCellCount);

  if CellX < FMinX then FMinX := CellX;
  if CellX > FMaxX then FMaxX := CellX;
  if AY < FMinY then FMinY := AY;
  if AY > FMaxY then FMaxY := AY;
  FSorted := False;
end;

procedure TFloriaRasterizerCells.RenderHLine(const EY, X1: Int32; Y1: Int32; const X2, Y2: Int32);
var
  EX1, EX2, FX1, FX2, Delta: Int32;
  First, P, DX, ModVal, Lift, Rem, Incr: Int32;
begin
  if FClipEnabled and ((EY < FClipY1) or (EY >= FClipY2)) then Exit;

  EX1 := SarLongint(X1, POLY_SUBPIXEL_SHIFT);
  EX2 := SarLongint(X2, POLY_SUBPIXEL_SHIFT);
  FX1 := X1 - (EX1 shl POLY_SUBPIXEL_SHIFT);
  FX2 := X2 - (EX2 shl POLY_SUBPIXEL_SHIFT);
  Delta := Y2 - Y1;

  if Delta = 0 then Exit;

  if EX1 = EX2 then
  begin
    AppendCell(EX1, EY, Delta, (FX1 + FX2) * Delta);
    Exit;
  end;

  P := (POLY_SUBPIXEL_SCALE - FX1) * Delta;
  First := POLY_SUBPIXEL_SCALE;
  Incr := 1;
  DX := X2 - X1;
  if DX < 0 then
  begin
    P := FX1 * Delta;
    First := 0;
    Incr := -1;
    DX := -DX;
  end;

  Lift := P div DX;
  ModVal := P mod DX;
  if ModVal < 0 then
  begin
    Dec(Lift);
    Inc(ModVal, DX);
  end;

  AppendCell(EX1, EY, Lift, (FX1 + First) * Lift);
  Inc(EX1, Incr);
  Inc(Y1, Lift);

  if EX1 <> EX2 then
  begin
    P := POLY_SUBPIXEL_SCALE * Delta;
    Lift := P div DX;
    Rem := P mod DX;
    if Rem < 0 then
    begin
      Dec(Lift);
      Inc(Rem, DX);
    end;
    Dec(ModVal, DX);

    while EX1 <> EX2 do
    begin
      Delta := Lift;
      Inc(ModVal, Rem);
      if ModVal >= 0 then
      begin
        Dec(ModVal, DX);
        Inc(Delta);
      end;
      AppendCell(EX1, EY, Delta, POLY_SUBPIXEL_SCALE * Delta);
      Inc(Y1, Delta);
      Inc(EX1, Incr);
    end;
  end;

  Delta := Y2 - Y1;
  AppendCell(EX1, EY, Delta, (FX2 + POLY_SUBPIXEL_SCALE - First) * Delta);
end;

procedure TFloriaRasterizerCells.RenderLine(X1, Y1, X2, Y2: Int32);
var
  EY1, EY2, FY1, FY2: Int32;
  DX, DY, XFrom, XTo: Int32;
  P, Rem, ModVal, Lift, Delta, First, Incr: Int32;
  TwoFx: Int32;
  ClipSubY1, ClipSubY2: Int32;
  T: Float64;
begin
  // Coarse vertical clip rejection before entering DDA
  if FClipEnabled then
  begin
    if FClipY2 <= FClipY1 then Exit;
    ClipSubY1 := FClipY1 shl POLY_SUBPIXEL_SHIFT;
    ClipSubY2 := FClipY2 shl POLY_SUBPIXEL_SHIFT;
    if (Y1 < ClipSubY1) and (Y2 < ClipSubY1) then Exit;
    if (Y1 >= ClipSubY2) and (Y2 >= ClipSubY2) then Exit;

    if Y1 < ClipSubY1 then
    begin
      T := (ClipSubY1 - Y1) / (Y2 - Y1);
      X1 := X1 + Round((X2 - X1) * T);
      Y1 := ClipSubY1;
    end
    else if Y1 > ClipSubY2 then
    begin
      T := (ClipSubY2 - Y1) / (Y2 - Y1);
      X1 := X1 + Round((X2 - X1) * T);
      Y1 := ClipSubY2;
    end;

    if Y2 < ClipSubY1 then
    begin
      T := (ClipSubY1 - Y2) / (Y1 - Y2);
      X2 := X2 + Round((X1 - X2) * T);
      Y2 := ClipSubY1;
    end
    else if Y2 > ClipSubY2 then
    begin
      T := (ClipSubY2 - Y2) / (Y1 - Y2);
      X2 := X2 + Round((X1 - X2) * T);
      Y2 := ClipSubY2;
    end;
  end;

  DX := X2 - X1;
  DY := Y2 - Y1;
  if DY = 0 then Exit;

  EY1 := SarLongint(Y1, POLY_SUBPIXEL_SHIFT);
  EY2 := SarLongint(Y2, POLY_SUBPIXEL_SHIFT);
  FY1 := Y1 - (EY1 shl POLY_SUBPIXEL_SHIFT);
  FY2 := Y2 - (EY2 shl POLY_SUBPIXEL_SHIFT);

  if EY1 = EY2 then
  begin
    RenderHLine(EY1, X1, FY1, X2, FY2);
    Exit;
  end;

  // Vertical or near-vertical fast path
  if DX = 0 then
  begin
    XFrom := SarLongint(X1, POLY_SUBPIXEL_SHIFT);
    TwoFx := (X1 - (XFrom shl POLY_SUBPIXEL_SHIFT)) shl 1;
    if DY > 0 then
    begin
      First := POLY_SUBPIXEL_SCALE;
      Incr := 1;
    end
    else
    begin
      First := 0;
      Incr := -1;
    end;

    Delta := First - FY1;
    AppendCell(XFrom, EY1, Delta, TwoFx * Delta);
    Inc(EY1, Incr);

    Delta := First + First - POLY_SUBPIXEL_SCALE;
    while EY1 <> EY2 do
    begin
      AppendCell(XFrom, EY1, Delta, TwoFx * Delta);
      Inc(EY1, Incr);
    end;

    Delta := FY2 - POLY_SUBPIXEL_SCALE + First;
    AppendCell(XFrom, EY1, Delta, TwoFx * Delta);
    Exit;
  end;

  // General diagonal DDA across scanlines
  P := (POLY_SUBPIXEL_SCALE - FY1) * DX;
  First := POLY_SUBPIXEL_SCALE;
  Incr := 1;
  if DY < 0 then
  begin
    P := FY1 * DX;
    First := 0;
    Incr := -1;
    DY := -DY;
  end;

  Lift := P div DY;
  ModVal := P mod DY;
  if ModVal < 0 then
  begin
    Dec(Lift);
    Inc(ModVal, DY);
  end;

  XTo := X1 + Lift;
  RenderHLine(EY1, X1, FY1, XTo, First);
  Inc(EY1, Incr);

  if EY1 <> EY2 then
  begin
    P := POLY_SUBPIXEL_SCALE * DX;
    Lift := P div DY;
    Rem := P mod DY;
    if Rem < 0 then
    begin
      Dec(Lift);
      Inc(Rem, DY);
    end;
    Dec(ModVal, DY);

    while EY1 <> EY2 do
    begin
      Delta := Lift;
      Inc(ModVal, Rem);
      if ModVal >= 0 then
      begin
        Dec(ModVal, DY);
        Inc(Delta);
      end;
      XFrom := XTo;
      Inc(XTo, Delta);
      RenderHLine(EY1, XFrom, POLY_SUBPIXEL_SCALE - First, XTo, First);
      Inc(EY1, Incr);
    end;
  end;

  RenderHLine(EY1, XTo, POLY_SUBPIXEL_SCALE - First, X2, FY2);
end;

procedure TFloriaRasterizerCells.MoveTo(const SubX, SubY: Int32);
begin
  if FHasSubpath then
    ClosePolygon();
  FStartX := SubX;
  FStartY := SubY;
  FCurX := SubX;
  FCurY := SubY;
  FHasSubpath := True;
end;

procedure TFloriaRasterizerCells.LineTo(const SubX, SubY: Int32);
begin
  if not FHasSubpath then
  begin
    MoveTo(SubX, SubY);
    Exit;
  end;
  if (SubX <> FCurX) or (SubY <> FCurY) then
  begin
    RenderLine(FCurX, FCurY, SubX, SubY);
    FCurX := SubX;
    FCurY := SubY;
  end;
end;

procedure TFloriaRasterizerCells.ClosePolygon();
begin
  if FHasSubpath then
  begin
    if (FCurX <> FStartX) or (FCurY <> FStartY) then
      RenderLine(FCurX, FCurY, FStartX, FStartY);
    FHasSubpath := False;
    FCurX := FStartX;
    FCurY := FStartY;
  end;
end;

procedure TFloriaRasterizerCells.MoveToD(const X, Y: Float64);
begin
  MoveTo(FloriaToSubpixel(X), FloriaToSubpixel(Y));
end;

procedure TFloriaRasterizerCells.LineToD(const X, Y: Float64);
begin
  LineTo(FloriaToSubpixel(X), FloriaToSubpixel(Y));
end;

procedure TFloriaRasterizerCells.SortCellSlice(ALow, AHigh: Int32);
var
  I, J, PivotX: Int32;
  Tmp: PFloriaRasterCell;
begin
  while ALow < AHigh do
  begin
    if AHigh - ALow < 16 then
    begin
      for I := ALow + 1 to AHigh do
      begin
        Tmp := FSortedCells[I];
        PivotX := Tmp^.X;
        J := I - 1;
        while (J >= ALow) and (FSortedCells[J]^.X > PivotX) do
        begin
          FSortedCells[J + 1] := FSortedCells[J];
          Dec(J);
        end;
        FSortedCells[J + 1] := Tmp;
      end;
      Exit;
    end;

    I := ALow;
    J := AHigh;
    PivotX := FSortedCells[(ALow + AHigh) shr 1]^.X;
    repeat
      while FSortedCells[I]^.X < PivotX do Inc(I);
      while FSortedCells[J]^.X > PivotX do Dec(J);
      if I <= J then
      begin
        Tmp := FSortedCells[I];
        FSortedCells[I] := FSortedCells[J];
        FSortedCells[J] := Tmp;
        Inc(I);
        Dec(J);
      end;
    until I > J;

    if ALow < J then SortCellSlice(ALow, J);
    ALow := I;
  end;
end;

procedure TFloriaRasterizerCells.SortCells();
var
  RowCount, I, RowIdx, Offset, StartIdx, Count, NewCap: Int32;
begin
  if FSorted then Exit;
  if FHasSubpath then ClosePolygon();

  if (FCellCount = 0) or (FMaxY < FMinY) then
  begin
    FSorted := True;
    Exit;
  end;

  RowCount := FMaxY - FMinY + 1;
  if RowCount > Length(FRowCounts) then
  begin
    NewCap := Length(FRowCounts) * 2;
    if NewCap < RowCount then NewCap := RowCount;
    SetLength(FRowCounts, NewCap);
    SetLength(FRowOffsets, NewCap);
    SetLength(FWritePos, NewCap);
  end;
  if FCellCount > Length(FSortedCells) then
  begin
    NewCap := Length(FSortedCells) * 2;
    if NewCap < FCellCount then NewCap := FCellCount;
    SetLength(FSortedCells, NewCap);
  end;

  FillByte(FRowCounts[0], RowCount * SizeOf(Int32), 0);
  for I := 0 to FCellCount - 1 do
    Inc(FRowCounts[FCells[I].Y - FMinY]);

  Offset := 0;
  for RowIdx := 0 to RowCount - 1 do
  begin
    FRowOffsets[RowIdx] := Offset;
    FWritePos[RowIdx] := Offset;
    Inc(Offset, FRowCounts[RowIdx]);
  end;

  for I := 0 to FCellCount - 1 do
  begin
    RowIdx := FCells[I].Y - FMinY;
    FSortedCells[FWritePos[RowIdx]] := @FCells[I];
    Inc(FWritePos[RowIdx]);
  end;

  for RowIdx := 0 to RowCount - 1 do
  begin
    Count := FRowCounts[RowIdx];
    if Count > 1 then
    begin
      StartIdx := FRowOffsets[RowIdx];
      SortCellSlice(StartIdx, StartIdx + Count - 1);
    end;
  end;

  FSorted := True;
end;

procedure TFloriaRasterizerCells.EnsureSorted();
begin
  if not FSorted then
    SortCells();
end;

function TFloriaRasterizerCells.ScanlineCellCount(const Y: Int32): Int32;
var
  RowIdx: Int32;
begin
  if not FSorted or (Y < FMinY) or (Y > FMaxY) then
    Exit(0);
  RowIdx := Y - FMinY;
  Result := FRowCounts[RowIdx];
end;

function TFloriaRasterizerCells.ScanlineCells(const Y: Int32): PPFloriaRasterCell;
var
  RowIdx: Int32;
begin
  if not FSorted or (Y < FMinY) or (Y > FMaxY) then
    Exit(nil);
  RowIdx := Y - FMinY;
  if FRowCounts[RowIdx] <= 0 then
    Exit(nil);
  Result := @FSortedCells[FRowOffsets[RowIdx]];
end;

end.
