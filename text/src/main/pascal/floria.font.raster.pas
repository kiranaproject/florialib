unit Floria.Font.Raster;

// Floria.Font.Raster
// ==================
// Analytic anti-aliased grayscale glyph rasterizer. Converts a font-unit
// TFloriaFontPath (Y-up) into a 256-level coverage bitmap using a 24.8
// fixed-point edge cell accumulator. This unit is self-contained so the
// text module does not depend on the canvas rasterizer units.

interface

uses
  SysUtils, Math,
  Floria.Font.Outline;

type
  TFloriaGlyphBitmap = record
    OffsetX : Int32;
    OffsetY : Int32;
    Width   : Int32;
    Height  : Int32;
    Data    : array of Byte;
  end;

  TGlyphSeg = record
    X0, Y0, X1, Y1 : Float64;
  end;

  TGlyphCell = record
    X     : Int32;
    Y     : Int32;
    Cover : Int32;
    Area  : Int32;
  end;

  TGlyphRasterizer = class
  private
    FSegs       : array of TGlyphSeg;
    FSegCount   : Int32;
    FCells      : array of TGlyphCell;
    FCellCount  : Int32;
    FWidth      : Int32;
    FHeight     : Int32;
    FOffsetX    : Int32;
    FOffsetY    : Int32;
    FCoverage   : array of Byte;
    procedure AddSeg(const AX0, AY0, AX1, AY1: Float64);
    procedure FlattenQuad(const AX0, AY0, AX1, AY1, AX2, AY2: Float64;
      const ATolSq: Float64; const ADepth: Int32);
    procedure FlattenCubic(const AX0, AY0, AX1, AY1, AX2, AY2, AX3, AY3: Float64;
      const ATolSq: Float64; const ADepth: Int32);
    procedure AppendCell(const AX, AY, ACover, AArea: Int32);
    procedure RenderHLine(const AEY, AX1: Int32; AY1: Int32; const AX2, AY2: Int32);
    procedure RenderLine(AX1, AY1, AX2, AY2: Int32);
    procedure SortCells(ALow, AHigh: Int32);
    function CalculateAlpha(const AArea: Int32): Byte;
    function RasterizeInternal(const APath: TFloriaFontPath; const AScale: Float64): Boolean;
  public
    constructor Create();
    destructor Destroy(); override;
    function Rasterize(const APath: TFloriaFontPath; const AScale: Float64;
      out ABitmap: TFloriaGlyphBitmap): Boolean;
    function RasterizeRaw(const APath: TFloriaFontPath; const AScale: Float64;
      out AOffsetX, AOffsetY, AWidth, AHeight: Int32): PByte;
  end;

// Rasterizes APath (in font design units, Y-up) at AScale pixels per design
// unit. Data holds Width * Height anti-aliased coverage bytes (row-major).
function FloriaRasterizeGlyphPath(const APath: TFloriaFontPath; const AScale: Float64): TFloriaGlyphBitmap;

implementation

const
  SUBPIXEL_SHIFT = 8;
  SUBPIXEL_SCALE = 1 shl SUBPIXEL_SHIFT;
  MAX_CURVE_DEPTH = 14;

function SarInt(const AV, AShift: Int32): Int32; inline;
begin
  if AShift <= 0 then
    Exit(AV);
  if AV >= 0 then
    Result := AV shr AShift
  else
    Result := not ((not AV) shr AShift);
end;

function ToSubpixel(const AV: Float64): Int32; inline;
var
  Scaled: Float64;
begin
  Scaled := AV * SUBPIXEL_SCALE;
  if Scaled > 1.0e8 then
    Exit(100000000);
  if Scaled < -1.0e8 then
    Exit(-100000000);
  Result := Round(Scaled);
end;

constructor TGlyphRasterizer.Create();
begin
  inherited Create();
  SetLength(FSegs, 64);
  FSegCount := 0;
  SetLength(FCells, 1024);
  FCellCount := 0;
  FWidth := 0;
  FHeight := 0;
  FOffsetX := 0;
  FOffsetY := 0;
end;

destructor TGlyphRasterizer.Destroy();
begin
  SetLength(FSegs, 0);
  SetLength(FCells, 0);
  SetLength(FCoverage, 0);
  inherited Destroy();
end;

procedure TGlyphRasterizer.AddSeg(const AX0, AY0, AX1, AY1: Float64);
var
  NewCap: Int32;
begin
  if (Abs(AX1 - AX0) < 1.0e-9) and (Abs(AY1 - AY0) < 1.0e-9) then Exit;
  if FSegCount >= Length(FSegs) then
  begin
    NewCap := Length(FSegs) * 2;
    if NewCap < 64 then NewCap := 64;
    SetLength(FSegs, NewCap);
  end;
  FSegs[FSegCount].X0 := AX0;
  FSegs[FSegCount].Y0 := AY0;
  FSegs[FSegCount].X1 := AX1;
  FSegs[FSegCount].Y1 := AY1;
  Inc(FSegCount);
end;

procedure TGlyphRasterizer.FlattenQuad(const AX0, AY0, AX1, AY1, AX2, AY2: Float64;
  const ATolSq: Float64; const ADepth: Int32);
var
  DX, DY, D, X01, Y01, X12, Y12, X012, Y012: Float64;
begin
  DX := AX2 - AX0;
  DY := AY2 - AY0;
  D := Abs((AX1 - AX2) * DY - (AY1 - AY2) * DX);
  if ((D * D) <= ATolSq * (DX * DX + DY * DY)) or (ADepth >= MAX_CURVE_DEPTH) then
  begin
    AddSeg(AX0, AY0, AX2, AY2);
    Exit;
  end;

  X01 := (AX0 + AX1) * 0.5;
  Y01 := (AY0 + AY1) * 0.5;
  X12 := (AX1 + AX2) * 0.5;
  Y12 := (AY1 + AY2) * 0.5;
  X012 := (X01 + X12) * 0.5;
  Y012 := (Y01 + Y12) * 0.5;

  FlattenQuad(AX0, AY0, X01, Y01, X012, Y012, ATolSq, ADepth + 1);
  FlattenQuad(X012, Y012, X12, Y12, AX2, AY2, ATolSq, ADepth + 1);
end;

procedure TGlyphRasterizer.FlattenCubic(const AX0, AY0, AX1, AY1, AX2, AY2, AX3, AY3: Float64;
  const ATolSq: Float64; const ADepth: Int32);
var
  DX, DY, D2, D3, LenSq, DSum: Float64;
  X01, Y01, X12, Y12, X23, Y23: Float64;
  X012, Y012, X123, Y123, X0123, Y0123: Float64;
begin
  DX := AX3 - AX0;
  DY := AY3 - AY0;
  D2 := Abs((AX1 - AX3) * DY - (AY1 - AY3) * DX);
  D3 := Abs((AX2 - AX3) * DY - (AY2 - AY3) * DX);
  LenSq := DX * DX + DY * DY;
  DSum := D2 + D3;

  if LenSq > 1.0e-12 then
  begin
    if ((DSum * DSum) <= ATolSq * LenSq) or (ADepth >= MAX_CURVE_DEPTH) then
    begin
      AddSeg(AX0, AY0, AX3, AY3);
      Exit;
    end;
  end
  else
  begin
    if (Max((AX1 - AX0) * (AX1 - AX0) + (AY1 - AY0) * (AY1 - AY0),
            (AX2 - AX0) * (AX2 - AX0) + (AY2 - AY0) * (AY2 - AY0)) <= ATolSq) or
       (ADepth >= MAX_CURVE_DEPTH) then
    begin
      AddSeg(AX0, AY0, AX3, AY3);
      Exit;
    end;
  end;

  X01 := (AX0 + AX1) * 0.5;
  Y01 := (AY0 + AY1) * 0.5;
  X12 := (AX1 + AX2) * 0.5;
  Y12 := (AY1 + AY2) * 0.5;
  X23 := (AX2 + AX3) * 0.5;
  Y23 := (AY2 + AY3) * 0.5;
  X012 := (X01 + X12) * 0.5;
  Y012 := (Y01 + Y12) * 0.5;
  X123 := (X12 + X23) * 0.5;
  Y123 := (Y12 + Y23) * 0.5;
  X0123 := (X012 + X123) * 0.5;
  Y0123 := (Y012 + Y123) * 0.5;

  FlattenCubic(AX0, AY0, X01, Y01, X012, Y012, X0123, Y0123, ATolSq, ADepth + 1);
  FlattenCubic(X0123, Y0123, X123, Y123, X23, Y23, AX3, AY3, ATolSq, ADepth + 1);
end;

procedure TGlyphRasterizer.AppendCell(const AX, AY, ACover, AArea: Int32);
var
  NewCap: Int32;
  CellX, CellArea: Int32;
  P: ^TGlyphCell;
begin
  if (ACover = 0) and (AArea = 0) then Exit;
  if (AY < 0) or (AY >= FHeight) then Exit;
  if AX >= FWidth then Exit;

  if AX < 0 then
  begin
    CellX := 0;
    CellArea := 0;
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
end;

procedure TGlyphRasterizer.RenderHLine(const AEY, AX1: Int32; AY1: Int32; const AX2, AY2: Int32);
var
  EX1, EX2, FX1, FX2, Delta: Int32;
  First, P, DX, ModVal, Lift, Rem, Incr: Int32;
begin
  EX1 := SarInt(AX1, SUBPIXEL_SHIFT);
  EX2 := SarInt(AX2, SUBPIXEL_SHIFT);
  FX1 := AX1 - (EX1 shl SUBPIXEL_SHIFT);
  FX2 := AX2 - (EX2 shl SUBPIXEL_SHIFT);
  Delta := AY2 - AY1;

  if Delta = 0 then Exit;

  if EX1 = EX2 then
  begin
    AppendCell(EX1, AEY, Delta, (FX1 + FX2) * Delta);
    Exit;
  end;

  P := (SUBPIXEL_SCALE - FX1) * Delta;
  First := SUBPIXEL_SCALE;
  Incr := 1;
  DX := AX2 - AX1;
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

  AppendCell(EX1, AEY, Lift, (FX1 + First) * Lift);
  Inc(EX1, Incr);
  Inc(AY1, Lift);

  if EX1 <> EX2 then
  begin
    P := SUBPIXEL_SCALE * Delta;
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
      AppendCell(EX1, AEY, Delta, SUBPIXEL_SCALE * Delta);
      Inc(AY1, Delta);
      Inc(EX1, Incr);
    end;
  end;

  Delta := AY2 - AY1;
  AppendCell(EX1, AEY, Delta, (FX2 + SUBPIXEL_SCALE - First) * Delta);
end;

procedure TGlyphRasterizer.RenderLine(AX1, AY1, AX2, AY2: Int32);
var
  EY1, EY2, FY1, FY2: Int32;
  DX, DY, XFrom, XTo: Int32;
  P, Rem, ModVal, Lift, Delta, First, Incr: Int32;
  TwoFx: Int32;
begin
  DX := AX2 - AX1;
  DY := AY2 - AY1;
  if DY = 0 then Exit;

  EY1 := SarInt(AY1, SUBPIXEL_SHIFT);
  EY2 := SarInt(AY2, SUBPIXEL_SHIFT);
  FY1 := AY1 - (EY1 shl SUBPIXEL_SHIFT);
  FY2 := AY2 - (EY2 shl SUBPIXEL_SHIFT);

  if EY1 = EY2 then
  begin
    RenderHLine(EY1, AX1, FY1, AX2, FY2);
    Exit;
  end;

  if DX = 0 then
  begin
    XFrom := SarInt(AX1, SUBPIXEL_SHIFT);
    TwoFx := (AX1 - (XFrom shl SUBPIXEL_SHIFT)) shl 1;
    if DY > 0 then
    begin
      First := SUBPIXEL_SCALE;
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

    Delta := First + First - SUBPIXEL_SCALE;
    while EY1 <> EY2 do
    begin
      AppendCell(XFrom, EY1, Delta, TwoFx * Delta);
      Inc(EY1, Incr);
    end;

    Delta := FY2 - SUBPIXEL_SCALE + First;
    AppendCell(XFrom, EY1, Delta, TwoFx * Delta);
    Exit;
  end;

  P := (SUBPIXEL_SCALE - FY1) * DX;
  First := SUBPIXEL_SCALE;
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

  XTo := AX1 + Lift;
  RenderHLine(EY1, AX1, FY1, XTo, First);
  Inc(EY1, Incr);

  if EY1 <> EY2 then
  begin
    P := SUBPIXEL_SCALE * DX;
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
      RenderHLine(EY1, XFrom, SUBPIXEL_SCALE - First, XTo, First);
      Inc(EY1, Incr);
    end;
  end;

  RenderHLine(EY1, XTo, SUBPIXEL_SCALE - First, AX2, FY2);
end;

procedure TGlyphRasterizer.SortCells(ALow, AHigh: Int32);
var
  I, J: Int32;
  PivotY, PivotX: Int32;
  Tmp: TGlyphCell;
begin
  while ALow < AHigh do
  begin
    if AHigh - ALow < 16 then
    begin
      for I := ALow + 1 to AHigh do
      begin
        Tmp := FCells[I];
        PivotY := Tmp.Y;
        PivotX := Tmp.X;
        J := I - 1;
        while (J >= ALow) and
              ((FCells[J].Y > PivotY) or
               ((FCells[J].Y = PivotY) and (FCells[J].X > PivotX))) do
        begin
          FCells[J + 1] := FCells[J];
          Dec(J);
        end;
        FCells[J + 1] := Tmp;
      end;
      Exit;
    end;

    I := ALow;
    J := AHigh;
    PivotY := FCells[(ALow + AHigh) shr 1].Y;
    PivotX := FCells[(ALow + AHigh) shr 1].X;
    repeat
      while (FCells[I].Y < PivotY) or
            ((FCells[I].Y = PivotY) and (FCells[I].X < PivotX)) do
        Inc(I);
      while (FCells[J].Y > PivotY) or
            ((FCells[J].Y = PivotY) and (FCells[J].X > PivotX)) do
        Dec(J);
      if I <= J then
      begin
        Tmp := FCells[I];
        FCells[I] := FCells[J];
        FCells[J] := Tmp;
        Inc(I);
        Dec(J);
      end;
    until I > J;

    // Recurse on smaller partition, loop on larger partition for O(log N) stack depth.
    if (J - ALow) < (AHigh - I) then
    begin
      if ALow < J then
        SortCells(ALow, J);
      ALow := I;
    end
    else
    begin
      if I < AHigh then
        SortCells(I, AHigh);
      AHigh := J;
    end;
  end;
end;

function TGlyphRasterizer.CalculateAlpha(const AArea: Int32): Byte;
var
  V: Int32;
begin
  V := SarInt(AArea, 9);
  if V < 0 then V := -V;
  if V > 255 then V := 255;
  Result := Byte(V);
end;

function TGlyphRasterizer.RasterizeInternal(const APath: TFloriaFontPath;
  const AScale: Float64): Boolean;
var
  I, VCount: Int32;
  Cmd: TFloriaFontPathCmd;
  PX, PY, CX, CY, SX, SY: Float64;
  HasSubpath: Boolean;
  MinX, MinY, MaxX, MaxY, TolSq: Float64;
  XMin, YMin, XMax, YMax, W, H: Int32;
  SegIdx: Int32;
  Row, Cover, SumArea, X, NextX, Area: Int32;
  Alpha: Byte;
  V: TFloriaFontPathVertex;
  V2, V3: TFloriaFontPathVertex;

  procedure CloseIfOpen();
  begin
    if HasSubpath and ((Abs(CX - SX) > 1.0e-9) or (Abs(CY - SY) > 1.0e-9)) then
      AddSeg(CX, CY, SX, SY);
    HasSubpath := False;
  end;

begin
  Result := False;
  FWidth := 0;
  FHeight := 0;
  FOffsetX := 0;
  FOffsetY := 0;
  if (not Assigned(APath)) or (APath.Count = 0) or (AScale <= 0.0) then Exit;

  FSegCount := 0;
  FCellCount := 0;
  VCount := APath.Count;
  TolSq := 0.125 * 0.125;
  CX := 0.0; CY := 0.0;
  SX := 0.0; SY := 0.0;
  HasSubpath := False;

  I := 0;
  while I < VCount do
  begin
    V := APath.VertexAt(I);
    Cmd := V.Cmd;
    case Cmd of
      fpcMoveTo:
        begin
          CloseIfOpen();
          CX := V.X * AScale;
          CY := -V.Y * AScale;
          SX := CX;
          SY := CY;
          HasSubpath := True;
          Inc(I);
        end;
      fpcLineTo:
        begin
          PX := V.X * AScale;
          PY := -V.Y * AScale;
          if HasSubpath then
            AddSeg(CX, CY, PX, PY);
          CX := PX;
          CY := PY;
          Inc(I);
        end;
      fpcCurve3:
        begin
          if I + 1 < VCount then
          begin
            V2 := APath.VertexAt(I + 1);
            if HasSubpath then
              FlattenQuad(CX, CY, V.X * AScale, -V.Y * AScale,
                V2.X * AScale, -V2.Y * AScale, TolSq, 0);
            CX := V2.X * AScale;
            CY := -V2.Y * AScale;
          end;
          Inc(I, 2);
        end;
      fpcCurve4:
        begin
          if I + 2 < VCount then
          begin
            V2 := APath.VertexAt(I + 1);
            V3 := APath.VertexAt(I + 2);
            if HasSubpath then
              FlattenCubic(CX, CY, V.X * AScale, -V.Y * AScale,
                V2.X * AScale, -V2.Y * AScale,
                V3.X * AScale, -V3.Y * AScale, TolSq, 0);
            CX := V3.X * AScale;
            CY := -V3.Y * AScale;
          end;
          Inc(I, 3);
        end;
      fpcClose:
        begin
          CloseIfOpen();
          CX := SX;
          CY := SY;
          Inc(I);
        end;
    else
      Inc(I);
    end;
  end;
  CloseIfOpen();

  if FSegCount = 0 then Exit;

  MinX := FSegs[0].X0;
  MaxX := FSegs[0].X0;
  MinY := FSegs[0].Y0;
  MaxY := FSegs[0].Y0;
  for I := 0 to FSegCount - 1 do
  begin
    if FSegs[I].X0 < MinX then MinX := FSegs[I].X0;
    if FSegs[I].X0 > MaxX then MaxX := FSegs[I].X0;
    if FSegs[I].X1 < MinX then MinX := FSegs[I].X1;
    if FSegs[I].X1 > MaxX then MaxX := FSegs[I].X1;
    if FSegs[I].Y0 < MinY then MinY := FSegs[I].Y0;
    if FSegs[I].Y0 > MaxY then MaxY := FSegs[I].Y0;
    if FSegs[I].Y1 < MinY then MinY := FSegs[I].Y1;
    if FSegs[I].Y1 > MaxY then MaxY := FSegs[I].Y1;
  end;

  XMin := Floor(MinX);
  YMin := Floor(MinY);
  XMax := Ceil(MaxX);
  YMax := Ceil(MaxY);
  W := XMax - XMin;
  H := YMax - YMin;
  if (W <= 0) or (H <= 0) then Exit;
  if (W > 8192) or (H > 8192) then Exit;

  FWidth := W;
  FHeight := H;
  FOffsetX := XMin;
  FOffsetY := YMin;
  if Length(FCoverage) < W * H then
    SetLength(FCoverage, W * H);
  FillByte(FCoverage[0], W * H, 0);

  for SegIdx := 0 to FSegCount - 1 do
  begin
    RenderLine(
      ToSubpixel(FSegs[SegIdx].X0 - XMin),
      ToSubpixel(FSegs[SegIdx].Y0 - YMin),
      ToSubpixel(FSegs[SegIdx].X1 - XMin),
      ToSubpixel(FSegs[SegIdx].Y1 - YMin));
  end;

  if FCellCount = 0 then Exit;
  SortCells(0, FCellCount - 1);

  I := 0;
  while I < FCellCount do
  begin
    Row := FCells[I].Y;
    Cover := 0;
    while (I < FCellCount) and (FCells[I].Y = Row) do
    begin
      X := FCells[I].X;
      SumArea := 0;
      while (I < FCellCount) and (FCells[I].Y = Row) and (FCells[I].X = X) do
      begin
        Inc(SumArea, FCells[I].Area);
        Inc(Cover, FCells[I].Cover);
        Inc(I);
      end;

      if SumArea <> 0 then
      begin
        Area := (Cover shl (SUBPIXEL_SHIFT + 1)) - SumArea;
        Alpha := CalculateAlpha(Area);
        if (X >= 0) and (X < W) and (Alpha > 0) then
          FCoverage[Row * W + X] := Alpha;
        Inc(X);
      end;

      if (I < FCellCount) and (FCells[I].Y = Row) then
        NextX := FCells[I].X
      else
        NextX := W;

      if NextX > X then
      begin
        Alpha := CalculateAlpha(Cover shl (SUBPIXEL_SHIFT + 1));
        if Alpha > 0 then
        begin
          if X < 0 then X := 0;
          if NextX > W then NextX := W;
          while X < NextX do
          begin
            FCoverage[Row * W + X] := Alpha;
            Inc(X);
          end;
        end;
      end;
    end;
  end;

  Result := True;
end;

function TGlyphRasterizer.RasterizeRaw(const APath: TFloriaFontPath; const AScale: Float64;
  out AOffsetX, AOffsetY, AWidth, AHeight: Int32): PByte;
begin
  AOffsetX := 0;
  AOffsetY := 0;
  AWidth := 0;
  AHeight := 0;
  Result := nil;
  if not RasterizeInternal(APath, AScale) then Exit;
  AOffsetX := FOffsetX;
  AOffsetY := FOffsetY;
  AWidth := FWidth;
  AHeight := FHeight;
  if (FWidth > 0) and (FHeight > 0) then
    Result := @FCoverage[0];
end;

function TGlyphRasterizer.Rasterize(const APath: TFloriaFontPath; const AScale: Float64;
  out ABitmap: TFloriaGlyphBitmap): Boolean;
begin
  Result := False;
  ABitmap.OffsetX := 0;
  ABitmap.OffsetY := 0;
  ABitmap.Width := 0;
  ABitmap.Height := 0;
  SetLength(ABitmap.Data, 0);
  if not RasterizeInternal(APath, AScale) then Exit;

  ABitmap.OffsetX := FOffsetX;
  ABitmap.OffsetY := FOffsetY;
  ABitmap.Width := FWidth;
  ABitmap.Height := FHeight;
  SetLength(ABitmap.Data, FWidth * FHeight);
  Move(FCoverage[0], ABitmap.Data[0], FWidth * FHeight);
  Result := True;
end;

function FloriaRasterizeGlyphPath(const APath: TFloriaFontPath; const AScale: Float64): TFloriaGlyphBitmap;
var
  R: TGlyphRasterizer;
begin
  R := TGlyphRasterizer.Create();
  try
    R.Rasterize(APath, AScale, Result);
  finally
    R := nil;
  end;
end;

end.
