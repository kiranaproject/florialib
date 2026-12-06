unit Floria.Raster.Path;

// Floria.Raster.Path
// ==================
// Lightweight CPU vector path container, primitive shape builders, adaptive
// Bezier curve flattening, and adapters for TFloriaPath and TSVGPathData.

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Math,
  Floria.Geometry,
  Floria.Path.Ops,
  Floria.SVG.Types,
  Floria.SVG.Path,
  Floria.Raster.Types,
  Floria.Raster.Scanline;

type
  TFloriaRasterVertex = record
    X   : Double;
    Y   : Double;
    Cmd : TFloriaRasterCmd;
  end;
  TFloriaRasterVertexArray = array of TFloriaRasterVertex;

  // Stores vector path commands and flattens Beziers into polylines.
  TFloriaRasterPath = class
  private
    FVertices : TFloriaRasterVertexArray;
    FCount    : Integer;
    procedure AppendVertex(const AX, AY: Double; const ACmd: TFloriaRasterCmd);
    procedure FlattenQuad(const X0, Y0, X1, Y1, X2, Y2, TolSq: Double; Depth: Integer);
    procedure FlattenCubic(const X0, Y0, X1, Y1, X2, Y2, X3, Y3, TolSq: Double; Depth: Integer);
  public
    constructor Create();
    destructor Destroy(); override;

    procedure Clear();
    procedure MoveTo(const X, Y: Double);
    procedure LineTo(const X, Y: Double);
    procedure Curve3(const Cx, Cy, X, Y: Double);
    procedure Curve4(const C1x, C1y, C2x, C2y, X, Y: Double);
    procedure ClosePolygon();

    procedure AddRect(const X, Y, W, H: Double);
    procedure AddRoundedRect(const X, Y, W, H, Radius: Double); overload;
    procedure AddRoundedRect(const X, Y, W, H, Rx, Ry: Double); overload;
    procedure AddEllipse(const CX, CY, Rx, Ry: Double; const Steps: Integer = 0);

    procedure ImportFloriaPath(APath: TFloriaPath);
    procedure ImportSVGPathData(APathData: TSVGPathData; const AMatrix: TFloriaRasterMatrix);
    procedure TransformBy(const AMatrix: TFloriaRasterMatrix);

    // Flattens all Curve3/Curve4 commands into straight MoveTo/LineTo/Close vertices.
    procedure FlattenInto(ADst: TFloriaRasterPath; const ATolerance: Double = 0.25);
    // Feeds vertices (flattening curves on the fly) directly into a scanline rasterizer.
    procedure FeedToRasterizer(ARast: TFloriaScanlineRasterizer; const ATolerance: Double = 0.25);

    property Count: Integer read FCount;
    function VertexAt(const Index: Integer): TFloriaRasterVertex; inline;
  end;

implementation

const
  MAX_CURVE_DEPTH = 14;
  KAPPA = 0.5522847498307933984;

constructor TFloriaRasterPath.Create();
begin
  inherited Create();
  SetLength(FVertices, 64);
  FCount := 0;
end;

destructor TFloriaRasterPath.Destroy();
begin
  SetLength(FVertices, 0);
  inherited Destroy();
end;

procedure TFloriaRasterPath.Clear();
begin
  FCount := 0;
end;

procedure TFloriaRasterPath.AppendVertex(const AX, AY: Double; const ACmd: TFloriaRasterCmd);
var
  NewCap: Integer;
begin
  if FCount >= Length(FVertices) then
  begin
    NewCap := Length(FVertices) * 2;
    if NewCap < 64 then NewCap := 64;
    SetLength(FVertices, NewCap);
  end;
  FVertices[FCount].X := AX;
  FVertices[FCount].Y := AY;
  FVertices[FCount].Cmd := ACmd;
  Inc(FCount);
end;

procedure TFloriaRasterPath.MoveTo(const X, Y: Double);
begin
  AppendVertex(X, Y, frcMoveTo);
end;

procedure TFloriaRasterPath.LineTo(const X, Y: Double);
begin
  AppendVertex(X, Y, frcLineTo);
end;

procedure TFloriaRasterPath.Curve3(const Cx, Cy, X, Y: Double);
begin
  AppendVertex(Cx, Cy, frcCurve3);
  AppendVertex(X, Y, frcCurve3);
end;

procedure TFloriaRasterPath.Curve4(const C1x, C1y, C2x, C2y, X, Y: Double);
begin
  AppendVertex(C1x, C1y, frcCurve4);
  AppendVertex(C2x, C2y, frcCurve4);
  AppendVertex(X, Y, frcCurve4);
end;

procedure TFloriaRasterPath.ClosePolygon();
begin
  if (FCount > 0) and (FVertices[FCount - 1].Cmd <> frcClose) then
    AppendVertex(0.0, 0.0, frcClose);
end;

procedure TFloriaRasterPath.AddRect(const X, Y, W, H: Double);
begin
  MoveTo(X, Y);
  LineTo(X + W, Y);
  LineTo(X + W, Y + H);
  LineTo(X, Y + H);
  ClosePolygon();
end;

procedure TFloriaRasterPath.AddRoundedRect(const X, Y, W, H, Radius: Double);
begin
  AddRoundedRect(X, Y, W, H, Radius, Radius);
end;

procedure TFloriaRasterPath.AddRoundedRect(const X, Y, W, H, Rx, Ry: Double);
var
  CRx, CRy, Kx, Ky: Double;
  X2, Y2: Double;
begin
  if (W <= 0.0) or (H <= 0.0) then Exit;
  CRx := Max(0.0, Min(Rx, W * 0.5));
  CRy := Max(0.0, Min(Ry, H * 0.5));
  if (CRx <= 0.001) or (CRy <= 0.001) then
  begin
    AddRect(X, Y, W, H);
    Exit;
  end;

  X2 := X + W;
  Y2 := Y + H;
  Kx := CRx * KAPPA;
  Ky := CRy * KAPPA;

  MoveTo(X + CRx, Y);
  LineTo(X2 - CRx, Y);
  Curve4(X2 - CRx + Kx, Y, X2, Y + CRy - Ky, X2, Y + CRy);
  LineTo(X2, Y2 - CRy);
  Curve4(X2, Y2 - CRy + Ky, X2 - CRx + Kx, Y2, X2 - CRx, Y2);
  LineTo(X + CRx, Y2);
  Curve4(X + CRx - Kx, Y2, X, Y2 - CRy + Ky, X, Y2 - CRy);
  LineTo(X, Y + CRy);
  Curve4(X, Y + CRy - Ky, X + CRx - Kx, Y, X + CRx, Y);
  ClosePolygon();
end;

procedure TFloriaRasterPath.AddEllipse(const CX, CY, Rx, Ry: Double; const Steps: Integer);
var
  Kx, Ky: Double;
  I: Integer;
begin
  if (Rx <= 0.0) or (Ry <= 0.0) then Exit;
  if Steps >= 4 then
  begin
    // Explicit polygon approximation when requested
    Kx := 2.0 * Pi / Steps;
    MoveTo(CX + Rx, CY);
    for I := 1 to Steps - 1 do
      LineTo(CX + Cos(I * Kx) * Rx, CY + Sin(I * Kx) * Ry);
    ClosePolygon();
    Exit;
  end;

  // Exact 4-cubic Bezier circle/ellipse approximation
  Kx := Rx * KAPPA;
  Ky := Ry * KAPPA;
  MoveTo(CX + Rx, CY);
  Curve4(CX + Rx, CY + Ky, CX + Kx, CY + Ry, CX, CY + Ry);
  Curve4(CX - Kx, CY + Ry, CX - Rx, CY + Ky, CX - Rx, CY);
  Curve4(CX - Rx, CY - Ky, CX - Kx, CY - Ry, CX, CY - Ry);
  Curve4(CX + Kx, CY - Ry, CX + Rx, CY - Ky, CX + Rx, CY);
  ClosePolygon();
end;

procedure TFloriaRasterPath.ImportFloriaPath(APath: TFloriaPath);
var
  Paths: TPathsD;
  I, J: Integer;
begin
  if not Assigned(APath) or APath.IsEmpty then Exit;
  Paths := APath.ToPathsD();
  for I := 0 to High(Paths) do
  begin
    if Length(Paths[I]) = 0 then Continue;
    MoveTo(Paths[I][0].X, Paths[I][0].Y);
    for J := 1 to High(Paths[I]) do
      LineTo(Paths[I][J].X, Paths[I][J].Y);
    if Length(Paths[I]) >= 3 then
      ClosePolygon();
  end;
end;

procedure TFloriaRasterPath.ImportSVGPathData(APathData: TSVGPathData; const AMatrix: TFloriaRasterMatrix);
var
  Segs: TSVGNormalizedSegmentArray;
  I: Integer;
  X0, Y0, X1, Y1, X2, Y2: Double;
begin
  if not Assigned(APathData) then Exit;
  Segs := APathData.ToNormalized(True);
  for I := 0 to High(Segs) do
  begin
    case Segs[I].Command of
      sncMoveTo:
        begin
          AMatrix.TransformPoint(Segs[I].Params[0], Segs[I].Params[1], X0, Y0);
          MoveTo(X0, Y0);
        end;
      sncLineTo:
        begin
          AMatrix.TransformPoint(Segs[I].Params[0], Segs[I].Params[1], X0, Y0);
          LineTo(X0, Y0);
        end;
      sncQuadTo:
        begin
          AMatrix.TransformPoint(Segs[I].Params[0], Segs[I].Params[1], X0, Y0);
          AMatrix.TransformPoint(Segs[I].Params[2], Segs[I].Params[3], X1, Y1);
          Curve3(X0, Y0, X1, Y1);
        end;
      sncCubicTo:
        begin
          AMatrix.TransformPoint(Segs[I].Params[0], Segs[I].Params[1], X0, Y0);
          AMatrix.TransformPoint(Segs[I].Params[2], Segs[I].Params[3], X1, Y1);
          AMatrix.TransformPoint(Segs[I].Params[4], Segs[I].Params[5], X2, Y2);
          Curve4(X0, Y0, X1, Y1, X2, Y2);
        end;
      sncClosePath:
        ClosePolygon();
    end;
  end;
end;

procedure TFloriaRasterPath.TransformBy(const AMatrix: TFloriaRasterMatrix);
var
  I: Integer;
  NX, NY: Double;
begin
  for I := 0 to FCount - 1 do
  begin
    if FVertices[I].Cmd <> frcClose then
    begin
      AMatrix.TransformPoint(FVertices[I].X, FVertices[I].Y, NX, NY);
      FVertices[I].X := NX;
      FVertices[I].Y := NY;
    end;
  end;
end;

procedure TFloriaRasterPath.FlattenQuad(const X0, Y0, X1, Y1, X2, Y2, TolSq: Double; Depth: Integer);
var
  DX, DY, D, X01, Y01, X12, Y12, X012, Y012: Double;
begin
  DX := X2 - X0;
  DY := Y2 - Y0;
  D := Abs((X1 - X2) * DY - (Y1 - Y2) * DX);
  if ((D * D) <= TolSq * (DX * DX + DY * DY)) or (Depth >= MAX_CURVE_DEPTH) then
  begin
    // Add midpoint on coarse tiny span before endpoint? Endpoint alone suffices under tolerance.
    AppendVertex(X2, Y2, frcLineTo);
    Exit;
  end;

  X01 := (X0 + X1) * 0.5; Y01 := (Y0 + Y1) * 0.5;
  X12 := (X1 + X2) * 0.5; Y12 := (Y1 + Y2) * 0.5;
  X012 := (X01 + X12) * 0.5; Y012 := (Y01 + Y12) * 0.5;

  FlattenQuad(X0, Y0, X01, Y01, X012, Y012, TolSq, Depth + 1);
  FlattenQuad(X012, Y012, X12, Y12, X2, Y2, TolSq, Depth + 1);
end;

procedure TFloriaRasterPath.FlattenCubic(const X0, Y0, X1, Y1, X2, Y2, X3, Y3, TolSq: Double; Depth: Integer);
var
  DX, DY, D2, D3, LenSq, DSum: Double;
  X01, Y01, X12, Y12, X23, Y23: Double;
  X012, Y012, X123, Y123, X0123, Y0123: Double;
begin
  DX := X3 - X0;
  DY := Y3 - Y0;
  D2 := Abs((X1 - X3) * DY - (Y1 - Y3) * DX);
  D3 := Abs((X2 - X3) * DY - (Y2 - Y3) * DX);
  LenSq := DX * DX + DY * DY;
  DSum := D2 + D3;

  if (LenSq > 1.0e-12) then
  begin
    if ((DSum * DSum) <= TolSq * LenSq) or (Depth >= MAX_CURVE_DEPTH) then
    begin
      AppendVertex(X3, Y3, frcLineTo);
      Exit;
    end;
  end
  else
  begin
    // Coincident endpoints: test distance to control points explicitly
    if (Max(Sqr(X1 - X0) + Sqr(Y1 - Y0), Sqr(X2 - X0) + Sqr(Y2 - Y0)) <= TolSq) or
       (Depth >= MAX_CURVE_DEPTH) then
    begin
      AppendVertex(X3, Y3, frcLineTo);
      Exit;
    end;
  end;

  X01 := (X0 + X1) * 0.5; Y01 := (Y0 + Y1) * 0.5;
  X12 := (X1 + X2) * 0.5; Y12 := (Y1 + Y2) * 0.5;
  X23 := (X2 + X3) * 0.5; Y23 := (Y2 + Y3) * 0.5;
  X012 := (X01 + X12) * 0.5; Y012 := (Y01 + Y12) * 0.5;
  X123 := (X12 + X23) * 0.5; Y123 := (Y12 + Y23) * 0.5;
  X0123 := (X012 + X123) * 0.5; Y0123 := (Y012 + Y123) * 0.5;

  FlattenCubic(X0, Y0, X01, Y01, X012, Y012, X0123, Y0123, TolSq, Depth + 1);
  FlattenCubic(X0123, Y0123, X123, Y123, X23, Y23, X3, Y3, TolSq, Depth + 1);
end;

procedure TFloriaRasterPath.FlattenInto(ADst: TFloriaRasterPath; const ATolerance: Double);
var
  I, SrcCount: Integer;
  CurX, CurY, StartX, StartY, TolSq: Double;
  SrcVerts: TFloriaRasterVertexArray;
begin
  if not Assigned(ADst) then Exit;
  SrcVerts := Copy(FVertices, 0, FCount);
  SrcCount := FCount;

  TolSq := Max(ATolerance, 0.05);
  TolSq := TolSq * TolSq;
  CurX := 0.0; CurY := 0.0;
  StartX := 0.0; StartY := 0.0;

  ADst.Clear();
  I := 0;
  while I < SrcCount do
  begin
    case SrcVerts[I].Cmd of
      frcMoveTo:
        begin
          CurX := SrcVerts[I].X;
          CurY := SrcVerts[I].Y;
          StartX := CurX;
          StartY := CurY;
          ADst.MoveTo(CurX, CurY);
          Inc(I);
        end;
      frcLineTo:
        begin
          CurX := SrcVerts[I].X;
          CurY := SrcVerts[I].Y;
          ADst.LineTo(CurX, CurY);
          Inc(I);
        end;
      frcCurve3:
        begin
          if I + 1 < SrcCount then
          begin
            ADst.FlattenQuad(CurX, CurY,
                             SrcVerts[I].X, SrcVerts[I].Y,
                             SrcVerts[I + 1].X, SrcVerts[I + 1].Y,
                             TolSq, 0);
            CurX := SrcVerts[I + 1].X;
            CurY := SrcVerts[I + 1].Y;
          end;
          Inc(I, 2);
        end;
      frcCurve4:
        begin
          if I + 2 < SrcCount then
          begin
            ADst.FlattenCubic(CurX, CurY,
                              SrcVerts[I].X, SrcVerts[I].Y,
                              SrcVerts[I + 1].X, SrcVerts[I + 1].Y,
                              SrcVerts[I + 2].X, SrcVerts[I + 2].Y,
                              TolSq, 0);
            CurX := SrcVerts[I + 2].X;
            CurY := SrcVerts[I + 2].Y;
          end;
          Inc(I, 3);
        end;
      frcClose:
        begin
          ADst.ClosePolygon();
          CurX := StartX;
          CurY := StartY;
          Inc(I);
        end;
    else
      Inc(I);
    end;
  end;
end;

procedure TFloriaRasterPath.FeedToRasterizer(ARast: TFloriaScanlineRasterizer; const ATolerance: Double);
var
  I: Integer;
  CurX, CurY, StartX, StartY, TolSq: Double;

  procedure StreamQuad(const X0, Y0, X1, Y1, X2, Y2: Double; Depth: Integer);
  var
    DX, DY, D, X01, Y01, X12, Y12, X012, Y012: Double;
  begin
    DX := X2 - X0;
    DY := Y2 - Y0;
    D := Abs((X1 - X2) * DY - (Y1 - Y2) * DX);
    if ((D * D) <= TolSq * (DX * DX + DY * DY)) or (Depth >= MAX_CURVE_DEPTH) then
    begin
      ARast.LineToD(X2, Y2);
      Exit;
    end;
    X01 := (X0 + X1) * 0.5; Y01 := (Y0 + Y1) * 0.5;
    X12 := (X1 + X2) * 0.5; Y12 := (Y1 + Y2) * 0.5;
    X012 := (X01 + X12) * 0.5; Y012 := (Y01 + Y12) * 0.5;
    StreamQuad(X0, Y0, X01, Y01, X012, Y012, Depth + 1);
    StreamQuad(X012, Y012, X12, Y12, X2, Y2, Depth + 1);
  end;

  procedure StreamCubic(const X0, Y0, X1, Y1, X2, Y2, X3, Y3: Double; Depth: Integer);
  var
    DX, DY, D2, D3, LenSq, DSum: Double;
    X01, Y01, X12, Y12, X23, Y23, X012, Y012, X123, Y123, X0123, Y0123: Double;
  begin
    DX := X3 - X0;
    DY := Y3 - Y0;
    D2 := Abs((X1 - X3) * DY - (Y1 - Y3) * DX);
    D3 := Abs((X2 - X3) * DY - (Y2 - Y3) * DX);
    LenSq := DX * DX + DY * DY;
    DSum := D2 + D3;
    if ((LenSq > 1.0e-12) and ((DSum * DSum) <= TolSq * LenSq)) or
       ((LenSq <= 1.0e-12) and (Max(Sqr(X1 - X0) + Sqr(Y1 - Y0), Sqr(X2 - X0) + Sqr(Y2 - Y0)) <= TolSq)) or
       (Depth >= MAX_CURVE_DEPTH) then
    begin
      ARast.LineToD(X3, Y3);
      Exit;
    end;
    X01 := (X0 + X1) * 0.5; Y01 := (Y0 + Y1) * 0.5;
    X12 := (X1 + X2) * 0.5; Y12 := (Y1 + Y2) * 0.5;
    X23 := (X2 + X3) * 0.5; Y23 := (Y2 + Y3) * 0.5;
    X012 := (X01 + X12) * 0.5; Y012 := (Y01 + Y12) * 0.5;
    X123 := (X12 + X23) * 0.5; Y123 := (Y12 + Y23) * 0.5;
    X0123 := (X012 + X123) * 0.5; Y0123 := (Y012 + Y123) * 0.5;
    StreamCubic(X0, Y0, X01, Y01, X012, Y012, X0123, Y0123, Depth + 1);
    StreamCubic(X0123, Y0123, X123, Y123, X23, Y23, X3, Y3, Depth + 1);
  end;

begin
  if not Assigned(ARast) or (FCount = 0) then Exit;
  TolSq := Max(ATolerance, 0.05);
  TolSq := TolSq * TolSq;
  CurX := 0.0; CurY := 0.0;
  StartX := 0.0; StartY := 0.0;

  I := 0;
  while I < FCount do
  begin
    case FVertices[I].Cmd of
      frcMoveTo:
        begin
          CurX := FVertices[I].X;
          CurY := FVertices[I].Y;
          StartX := CurX;
          StartY := CurY;
          ARast.MoveToD(CurX, CurY);
          Inc(I);
        end;
      frcLineTo:
        begin
          CurX := FVertices[I].X;
          CurY := FVertices[I].Y;
          ARast.LineToD(CurX, CurY);
          Inc(I);
        end;
      frcCurve3:
        begin
          if I + 1 < FCount then
          begin
            StreamQuad(CurX, CurY, FVertices[I].X, FVertices[I].Y, FVertices[I + 1].X, FVertices[I + 1].Y, 0);
            CurX := FVertices[I + 1].X;
            CurY := FVertices[I + 1].Y;
          end;
          Inc(I, 2);
        end;
      frcCurve4:
        begin
          if I + 2 < FCount then
          begin
            StreamCubic(CurX, CurY, FVertices[I].X, FVertices[I].Y,
                        FVertices[I + 1].X, FVertices[I + 1].Y,
                        FVertices[I + 2].X, FVertices[I + 2].Y, 0);
            CurX := FVertices[I + 2].X;
            CurY := FVertices[I + 2].Y;
          end;
          Inc(I, 3);
        end;
      frcClose:
        begin
          ARast.ClosePolygon();
          CurX := StartX;
          CurY := StartY;
          Inc(I);
        end;
    else
      Inc(I);
    end;
  end;
end;

function TFloriaRasterPath.VertexAt(const Index: Integer): TFloriaRasterVertex;
begin
  Result := FVertices[Index];
end;

end.
