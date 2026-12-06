unit Floria.Raster.Stroke;

// Floria.Raster.Stroke
// ====================
// Direct open and closed polyline stroke contour expander supporting Miter,
// Bevel, and Round joins and Butt, Square, and Round end caps.

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Math,
  Floria.Geometry,
  Floria.Raster.Types,
  Floria.Raster.Path;

// Expands ASrc (flattening curves internally) into closed fill contours in ADst
// representing the stroked outline of width AWidth.
procedure FloriaBuildStrokePath(const ASrc: TFloriaRasterPath; ADst: TFloriaRasterPath;
  const AWidth: Double; const ACap: TFloriaStrokeCap = fscButt;
  const AJoin: TFloriaStrokeJoin = fsjMiter; const AMiterLimit: Double = 4.0);

implementation

const
  EPS_DIST = 1.0e-7;

type
  TContourPts = array of TPointD;

procedure AppendPt(var Dst: TFloriaRasterPath; var HasStart: Boolean; const X, Y: Double); inline;
begin
  if not HasStart then
  begin
    Dst.MoveTo(X, Y);
    HasStart := True;
  end
  else
    Dst.LineTo(X, Y);
end;

procedure EmitArc(var Dst: TFloriaRasterPath; var HasStart: Boolean;
  const CX, CY, Radius, A1, A2: Double; const CCW: Boolean);
var
  Delta, StepAng, Ang: Double;
  Steps, I: Integer;
begin
  if Radius <= 0.001 then Exit;
  Delta := A2 - A1;
  if CCW then
  begin
    while Delta <= 0.0 do Delta := Delta + 2.0 * Pi;
    while Delta > 2.0 * Pi do Delta := Delta - 2.0 * Pi;
  end
  else
  begin
    while Delta >= 0.0 do Delta := Delta - 2.0 * Pi;
    while Delta < -2.0 * Pi do Delta := Delta + 2.0 * Pi;
  end;

  // Choose segment count from radius and sweep angle for <= 0.25px chord error
  StepAng := 0.25 / Max(Radius, 1.0);
  if StepAng > 0.25 then StepAng := 0.25;
  if StepAng < 0.05 then StepAng := 0.05;
  Steps := Max(2, Ceil(Abs(Delta) / StepAng));
  if Steps > 64 then Steps := 64;

  for I := 0 to Steps do
  begin
    Ang := A1 + (Delta * I) / Steps;
    AppendPt(Dst, HasStart, CX + Cos(Ang) * Radius, CY + Sin(Ang) * Radius);
  end;
end;

procedure EmitCap(var Dst: TFloriaRasterPath; var HasStart: Boolean;
  const P: TPointD; const DirX, DirY, HalfW: Double; const ACap: TFloriaStrokeCap);
var
  NX, NY, AngStart, AngEnd: Double;
begin
  // Outgoing normal on left side of Dir is (-DirY, DirX); right side is (DirY, -DirX)
  NX := -DirY;
  NY := DirX;

  case ACap of
    fscButt:
      begin
        AppendPt(Dst, HasStart, P.X + NX * HalfW, P.Y + NY * HalfW);
        AppendPt(Dst, HasStart, P.X - NX * HalfW, P.Y - NY * HalfW);
      end;
    fscSquare:
      begin
        AppendPt(Dst, HasStart, P.X + (NX + DirX) * HalfW, P.Y + (NY + DirY) * HalfW);
        AppendPt(Dst, HasStart, P.X + (-NX + DirX) * HalfW, P.Y + (-NY + DirY) * HalfW);
      end;
    fscRound:
      begin
        AngStart := ArcTan2(NY, NX);
        AngEnd := ArcTan2(-NY, -NX);
        // Sweep around +Dir side (clockwise from +N to -N through +Dir)
        EmitArc(Dst, HasStart, P.X, P.Y, HalfW, AngStart, AngEnd, False);
      end;
  end;
end;

procedure EmitJoin(var Dst: TFloriaRasterPath; var HasStart: Boolean;
  const P: TPointD; const Dir1X, Dir1Y, Dir2X, Dir2Y, HalfW: Double;
  const AJoin: TFloriaStrokeJoin; const AMiterLimit: Double);
var
  N1X, N1Y, N2X, N2Y: Double;
  Cross, Dot, CosHalf, MiterLen, MX, MY, Denom: Double;
  Ang1, Ang2: Double;
begin
  // Left normals
  N1X := -Dir1Y; N1Y := Dir1X;
  N2X := -Dir2Y; N2Y := Dir2X;

  Cross := Dir1X * Dir2Y - Dir1Y * Dir2X;
  Dot := Dir1X * Dir2X + Dir1Y * Dir2Y;

  // Inner corner (turn left onto left-offset side): simply intersect or bevel
  if Cross < -1.0e-5 then
  begin
    // Right turn when viewed along +Dir -> outer corner is on the LEFT normal side!
    case AJoin of
      fsjRound:
        begin
          Ang1 := ArcTan2(N1Y, N1X);
          Ang2 := ArcTan2(N2Y, N2X);
          EmitArc(Dst, HasStart, P.X, P.Y, HalfW, Ang1, Ang2, False);
        end;
      fsjBevel:
        begin
          AppendPt(Dst, HasStart, P.X + N1X * HalfW, P.Y + N1Y * HalfW);
          AppendPt(Dst, HasStart, P.X + N2X * HalfW, P.Y + N2Y * HalfW);
        end;
      fsjMiter:
        begin
          CosHalf := Sqrt(Max(0.0, (1.0 + Dot) * 0.5));
          if (CosHalf > 1.0e-5) and ((1.0 / CosHalf) <= AMiterLimit) then
          begin
            MX := (N1X + N2X);
            MY := (N1Y + N2Y);
            Denom := MX * N1X + MY * N1Y;
            if Abs(Denom) > 1.0e-9 then
            begin
              MiterLen := HalfW / Denom;
              AppendPt(Dst, HasStart, P.X + MX * MiterLen, P.Y + MY * MiterLen);
              Exit;
            end;
          end;
          AppendPt(Dst, HasStart, P.X + N1X * HalfW, P.Y + N1Y * HalfW);
          AppendPt(Dst, HasStart, P.X + N2X * HalfW, P.Y + N2Y * HalfW);
        end;
    end;
  end
  else
  begin
    // Inside or collinear corner on left side
    AppendPt(Dst, HasStart, P.X + N1X * HalfW, P.Y + N1Y * HalfW);
    if Dot < 0.999 then
      AppendPt(Dst, HasStart, P.X + N2X * HalfW, P.Y + N2Y * HalfW);
  end;
end;

procedure StrokeOpenContour(const Pts: TContourPts; ADst: TFloriaRasterPath;
  const HalfW: Double; const ACap: TFloriaStrokeCap; const AJoin: TFloriaStrokeJoin;
  const AMiterLimit: Double);
var
  N, I: Integer;
  HasStart: Boolean;
  DX, DY, Len: Double;
  DirsX, DirsY: array of Double;
begin
  N := Length(Pts);
  if N < 2 then Exit;

  SetLength(DirsX, N - 1);
  SetLength(DirsY, N - 1);
  for I := 0 to N - 2 do
  begin
    DX := Pts[I + 1].X - Pts[I].X;
    DY := Pts[I + 1].Y - Pts[I].Y;
    Len := Hypot(DX, DY);
    if Len > EPS_DIST then
    begin
      DirsX[I] := DX / Len;
      DirsY[I] := DY / Len;
    end
    else
    begin
      DirsX[I] := 1.0;
      DirsY[I] := 0.0;
    end;
  end;

  HasStart := False;

  // Forward pass along left-hand offset edge (+N)
  AppendPt(ADst, HasStart, Pts[0].X - DirsY[0] * HalfW, Pts[0].Y + DirsX[0] * HalfW);
  for I := 1 to N - 2 do
    EmitJoin(ADst, HasStart, Pts[I], DirsX[I - 1], DirsY[I - 1],
             DirsX[I], DirsY[I], HalfW, AJoin, AMiterLimit);

  // End cap around final vertex
  EmitCap(ADst, HasStart, Pts[N - 1], DirsX[N - 2], DirsY[N - 2], HalfW, ACap);

  // Backward pass along opposite side (-Dirs, same left-hand helper produces opposite side cleanly!)
  for I := N - 2 downto 1 do
    EmitJoin(ADst, HasStart, Pts[I], -DirsX[I], -DirsY[I],
             -DirsX[I - 1], -DirsY[I - 1], HalfW, AJoin, AMiterLimit);

  // Start cap around initial vertex facing backward (-Dirs[0])
  EmitCap(ADst, HasStart, Pts[0], -DirsX[0], -DirsY[0], HalfW, ACap);

  ADst.ClosePolygon();
end;

procedure StrokeClosedContour(const Pts: TContourPts; ADst: TFloriaRasterPath;
  const HalfW: Double; const AJoin: TFloriaStrokeJoin; const AMiterLimit: Double);
var
  N, I, NextI, PrevI: Integer;
  HasStart: Boolean;
  DX, DY, Len: Double;
  DirsX, DirsY: array of Double;
begin
  N := Length(Pts);
  if N < 2 then Exit;
  if N = 2 then
  begin
    StrokeOpenContour(Pts, ADst, HalfW, fscButt, AJoin, AMiterLimit);
    Exit;
  end;

  SetLength(DirsX, N);
  SetLength(DirsY, N);
  for I := 0 to N - 1 do
  begin
    NextI := (I + 1) mod N;
    DX := Pts[NextI].X - Pts[I].X;
    DY := Pts[NextI].Y - Pts[I].Y;
    Len := Hypot(DX, DY);
    if Len > EPS_DIST then
    begin
      DirsX[I] := DX / Len;
      DirsY[I] := DY / Len;
    end
    else
    begin
      DirsX[I] := 1.0;
      DirsY[I] := 0.0;
    end;
  end;

  // Outer contour loop (+N side forward)
  HasStart := False;
  for I := 0 to N - 1 do
  begin
    PrevI := (I + N - 1) mod N;
    EmitJoin(ADst, HasStart, Pts[I], DirsX[PrevI], DirsY[PrevI],
             DirsX[I], DirsY[I], HalfW, AJoin, AMiterLimit);
  end;
  ADst.ClosePolygon();

  // Inner contour loop (walked in reverse with reversed tangents -> opposite winding)
  HasStart := False;
  for I := N - 1 downto 0 do
  begin
    PrevI := (I + N - 1) mod N;
    EmitJoin(ADst, HasStart, Pts[I], -DirsX[I], -DirsY[I],
             -DirsX[PrevI], -DirsY[PrevI], HalfW, AJoin, AMiterLimit);
  end;
  ADst.ClosePolygon();
end;

procedure FloriaBuildStrokePath(const ASrc: TFloriaRasterPath; ADst: TFloriaRasterPath;
  const AWidth: Double; const ACap: TFloriaStrokeCap;
  const AJoin: TFloriaStrokeJoin; const AMiterLimit: Double);
var
  Flat: TFloriaRasterPath;
  Pts: TContourPts;
  PtCount, I: Integer;
  HalfW, Limit: Double;
  V: TFloriaRasterVertex;
  HasContour: Boolean;

  procedure PushUnique(const AX, AY: Double);
  begin
    if (PtCount > 0) and (Hypot(AX - Pts[PtCount - 1].X, AY - Pts[PtCount - 1].Y) <= EPS_DIST) then
      Exit;
    if PtCount >= Length(Pts) then
      SetLength(Pts, Max(16, Length(Pts) * 2));
    Pts[PtCount].X := AX;
    Pts[PtCount].Y := AY;
    Inc(PtCount);
  end;

  procedure FlushContour(const Closed: Boolean);
  var
    Trimmed: TContourPts;
  begin
    if not HasContour or (PtCount = 0) then
    begin
      PtCount := 0;
      HasContour := False;
      Exit;
    end;
    if Closed and (PtCount > 1) and
       (Hypot(Pts[PtCount - 1].X - Pts[0].X, Pts[PtCount - 1].Y - Pts[0].Y) <= EPS_DIST) then
      Dec(PtCount);
    if PtCount >= 2 then
    begin
      Trimmed := Copy(Pts, 0, PtCount);
      if Closed then
        StrokeClosedContour(Trimmed, ADst, HalfW, AJoin, Limit)
      else
        StrokeOpenContour(Trimmed, ADst, HalfW, ACap, AJoin, Limit);
    end;
    PtCount := 0;
    HasContour := False;
  end;

begin
  if not Assigned(ASrc) or not Assigned(ADst) or (AWidth <= 0.0) or (ASrc.Count = 0) then
  begin
    if Assigned(ADst) then ADst.Clear();
    Exit;
  end;

  HalfW := AWidth * 0.5;
  Limit := AMiterLimit;
  if Limit < 1.0 then Limit := 1.0;

  Flat := TFloriaRasterPath.Create();
  try
    ASrc.FlattenInto(Flat, 0.25);
    ADst.Clear();
    SetLength(Pts, 32);
    PtCount := 0;
    HasContour := False;

    for I := 0 to Flat.Count - 1 do
    begin
      V := Flat.VertexAt(I);
      case V.Cmd of
        frcMoveTo:
          begin
            FlushContour(False);
            HasContour := True;
            PushUnique(V.X, V.Y);
          end;
        frcLineTo:
          begin
            if not HasContour then HasContour := True;
            PushUnique(V.X, V.Y);
          end;
        frcClose:
          FlushContour(True);
      end;
    end;
    FlushContour(False);
  finally
    Flat.Free();
  end;
end;

end.
