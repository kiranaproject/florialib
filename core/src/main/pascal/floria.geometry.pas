unit Floria.Geometry;

// Floria.Geometry
// ===============
// First-party 2D geometry value types shared across the library: points,
// rectangles, polygon paths, and fill rules.
//
// These types used to live in the vendored Clipper2 port. They are declared
// here so that canvases, display lists, the GPU pipeline, and text layout do
// not depend on a clipping engine for their basic geometry.
//
// Layout compatibility note: TPointD and TRectD keep the same field names and
// order the clipping engine historically used, so existing construction code
// and FillChar zero-initialization continue to behave identically.


interface

uses
  SysUtils, Math;

type
  TPoint = record
    X, Y: Int32;
  end;

  TRect = record
    Left, Top, Right, Bottom: Int32;
  end;

  PPointD = ^TPointD;
  TPointD = record
    X, Y: Float64;
    static function Create(const AX, AY: Float64): TPointD;
  end;

  TPathD = array of TPointD;
  TPathsD = array of TPathD;
  TArrayOfPathsD = array of TPathsD;

  // The most commonly used filling rules for polygons are EvenOdd and NonZero.
  // https://en.wikipedia.org/wiki/Even-odd_rule
  // https://en.wikipedia.org/wiki/Nonzero-rule
  TFillRule = (frEvenOdd, frNonZero, frPositive, frNegative);

  TFloriaStrokeCap = (
    fscButt,
    fscRound,
    fscSquare
  );

  TFloriaStrokeJoin = (
    fsjMiter,
    fsjRound,
    fsjBevel
  );

  TFloriaSpreadMode = (
    fsmPad,
    fsmReflect,
    fsmRepeat
  );

  TFloriaPathPaintKind = (
    fpkNone,
    fpkSolid
  );

  TFloriaPathPaint = record
    Kind: TFloriaPathPaintKind;
    R, G, B, A: Byte;
  end;

  TFloriaPathStyle = record
    Fill             : TFloriaPathPaint;
    FillOpacity      : Float64;
    FillRule         : TFillRule;
    Stroke           : TFloriaPathPaint;
    StrokeWidth      : Float64;
    StrokeOpacity    : Float64;
    StrokeLineCap    : TFloriaStrokeCap;
    StrokeLineJoin   : TFloriaStrokeJoin;
    StrokeMiterLimit : Float64;
  end;

  TFloriaArcSegmentKind = (
    faskLineTo,
    faskCubicTo
  );

  TFloriaArcSegment = record
    Kind  : TFloriaArcSegmentKind;
    Params: array[0..5] of Float64;
  end;

  TFloriaArcSegmentArray = array of TFloriaArcSegment;

  TRectD = record
  private
    function GetWidth(): Float64;
    function GetHeight(): Float64;
    function GetIsEmpty(): Boolean;
    function GetIsValid(): Boolean;
    function GetMidPoint(): TPointD;
  public
    Left   : Float64;
    Top    : Float64;
    Right  : Float64;
    Bottom : Float64;

    static function Create(const ALeft, ATop, ARight, ABottom: Float64): TRectD;

    function Contains(const APt: TPointD): Boolean; overload;
    function Contains(const ARect: TRectD): Boolean; overload;
    function Intersects(const ARect: TRectD): Boolean;
    function AsPath(): TPathD;

    property Width   : Float64  read GetWidth;
    property Height  : Float64  read GetHeight;
    property IsEmpty : Boolean read GetIsEmpty;
    property IsValid : Boolean read GetIsValid;
    property MidPoint: TPointD read GetMidPoint;
  end;

const
  NullPointD  : TPointD = (X: 0; Y: 0);
  NullRectD   : TRectD = (Left: 0; Top: 0; Right: 0; Bottom: 0);
  MAX_DBL     = 1.7976931348623157e+308;

var
  invalidD    : Float64;
  InvalidPtD  : TPointD;
  InvalidRectD: TRectD;

// Constructors. The overloads exist so both styles compile:
//   RectD(l, t, r, b) and TRectD.Create(l, t, r, b).
function Point(const AX, AY: Int32): TPoint;
function Rect(const ALeft, ATop, ARight, ABottom: Int32): TRect;
function PtInRect(const ARect: TRect; const APt: TPoint): Boolean;
function IntersectRect(out ADest: TRect; const ASrc1, ASrc2: TRect): Boolean;
function PointD(const AX, AY: Float64): TPointD; overload;
function RectD(const ALeft, ATop, ARight, ABottom: Float64): TRectD; overload;
function Sqr(const X: Float64): Float64; inline;

// Polygon helpers used by the path facade.
function GetBounds(const APaths: TPathsD): TRectD; overload;
function GetBounds(const APath: TPathD): TRectD; overload;
function Area(const APath: TPathD): Float64; overload;
function Area(const APaths: TPathsD): Float64; overload;
function PointInPolygon(const APt: TPointD; const APolygon: TPathD;
  AFillRule: TFillRule = frNonZero): Boolean;
function IsPositivePath(const APath: TPathD): Boolean;

// W3C F.6 elliptical arc to cubic Bezier decomposition shared by Path.Ops and SVG.Path.
procedure FloriaDecomposeArcToCubics(
  StartX, StartY, Rx, Ry, AngleDeg: Float64;
  LargeArc, Sweep: Boolean;
  EndX, EndY: Float64;
  var Segments: TFloriaArcSegmentArray;
  var SegCount: Int32
);

implementation

// ---------------------------------------------------------------------------
// TPointD
// ---------------------------------------------------------------------------

function TPointD.Create(const AX, AY: Float64): TPointD;
begin
  Result.X := AX;
  Result.Y := AY;
end;

// ---------------------------------------------------------------------------
// TRectD
// ---------------------------------------------------------------------------

function TRectD.Create(const ALeft, ATop, ARight, ABottom: Float64): TRectD;
begin
  Result.Left   := ALeft;
  Result.Top    := ATop;
  Result.Right  := ARight;
  Result.Bottom := ABottom;
end;

function TRectD.GetWidth(): Float64;
begin
  Result := Right - Left;
end;

function TRectD.GetHeight(): Float64;
begin
  Result := Bottom - Top;
end;

function TRectD.GetIsEmpty(): Boolean;
begin
  Result := (Bottom <= Top) or (Right <= Left);
end;

function TRectD.GetIsValid(): Boolean;
begin
  Result := Left <> invalidD;
end;

function TRectD.GetMidPoint(): TPointD;
begin
  Result := PointD((Left + Right) * 0.5, (Top + Bottom) * 0.5);
end;

function TRectD.Contains(const APt: TPointD): Boolean;
begin
  Result := (APt.X > Left) and (APt.X < Right) and
            (APt.Y > Top) and (APt.Y < Bottom);
end;

function TRectD.Contains(const ARect: TRectD): Boolean;
begin
  Result := (ARect.Left >= Left) and (ARect.Right <= Right) and
            (ARect.Top >= Top) and (ARect.Bottom <= Bottom);
end;

function TRectD.Intersects(const ARect: TRectD): Boolean;
begin
  Result := (Max(Left, ARect.Left) <= Min(Right, ARect.Right)) and
            (Max(Top, ARect.Top) <= Min(Bottom, ARect.Bottom));
end;

function TRectD.AsPath(): TPathD;
begin
  SetLength(Result, 4);
  Result[0] := PointD(Left, Top);
  Result[1] := PointD(Right, Top);
  Result[2] := PointD(Right, Bottom);
  Result[3] := PointD(Left, Bottom);
end;

// ---------------------------------------------------------------------------
// Constructors
// ---------------------------------------------------------------------------

function Point(const AX, AY: Int32): TPoint;
begin
  Result.X := AX;
  Result.Y := AY;
end;

function Rect(const ALeft, ATop, ARight, ABottom: Int32): TRect;
begin
  Result.Left := ALeft;
  Result.Top := ATop;
  Result.Right := ARight;
  Result.Bottom := ABottom;
end;

function PtInRect(const ARect: TRect; const APt: TPoint): Boolean;
begin
  Result := (APt.X >= ARect.Left) and (APt.X < ARect.Right) and
            (APt.Y >= ARect.Top) and (APt.Y < ARect.Bottom);
end;

function IntersectRect(out ADest: TRect; const ASrc1, ASrc2: TRect): Boolean;
begin
  ADest.Left := Max(ASrc1.Left, ASrc2.Left);
  ADest.Top := Max(ASrc1.Top, ASrc2.Top);
  ADest.Right := Min(ASrc1.Right, ASrc2.Right);
  ADest.Bottom := Min(ASrc1.Bottom, ASrc2.Bottom);
  Result := (ADest.Right > ADest.Left) and (ADest.Bottom > ADest.Top);
  if not Result then
  begin
    ADest.Left := 0; ADest.Top := 0; ADest.Right := 0; ADest.Bottom := 0;
  end;
end;

function PointD(const AX, AY: Float64): TPointD;
begin
  Result.X := AX;
  Result.Y := AY;
end;

function RectD(const ALeft, ATop, ARight, ABottom: Float64): TRectD;
begin
  Result.Left   := ALeft;
  Result.Top    := ATop;
  Result.Right  := ARight;
  Result.Bottom := ABottom;
end;

// ---------------------------------------------------------------------------
// Polygon helpers
// ---------------------------------------------------------------------------

function GetBounds(const APaths: TPathsD): TRectD;
var
  I, J: Int32;
begin
  Result := RectD(MAX_DBL, MAX_DBL, -MAX_DBL, -MAX_DBL);
  for I := 0 to High(APaths) do
  begin
    if Length(APaths[I]) = 0 then
      Continue;
    for J := 0 to High(APaths[I]) do
    begin
      if APaths[I][J].X < Result.Left then Result.Left := APaths[I][J].X;
      if APaths[I][J].X > Result.Right then Result.Right := APaths[I][J].X;
      if APaths[I][J].Y < Result.Top then Result.Top := APaths[I][J].Y;
      if APaths[I][J].Y > Result.Bottom then Result.Bottom := APaths[I][J].Y;
    end;
  end;
  if Result.Left = MAX_DBL then
    Result := NullRectD;
end;

function GetBounds(const APath: TPathD): TRectD;
var
  Paths: TPathsD;
begin
  SetLength(Paths, 1);
  Paths[0] := APath;
  Result := GetBounds(Paths);
end;

function Area(const APath: TPathD): Float64;
var
  I, HighI: Int32;
  P1, P2: PPointD;
begin
  // Shoelace formula, evaluated exactly as the clipping engine did so that
  // parity tests compare identical numbers.
  Result := 0.0;
  HighI := High(APath);
  if HighI < 2 then
    Exit;

  P1 := @APath[HighI];
  P2 := @APath[0];
  for I := 0 to HighI do
  begin
    Result := Result + (P1^.Y + P2^.Y) * (P1^.X - P2^.X);
    P1 := P2;
    Inc(P2);
  end;
  Result := Result * 0.5;
end;

function Area(const APaths: TPathsD): Float64;
var
  I: Int32;
begin
  Result := 0.0;
  for I := 0 to High(APaths) do
    Result := Result + Area(APaths[I]);
end;

function IsPositivePath(const APath: TPathD): Boolean;
begin
  Result := (Area(APath) >= 0);
end;

// Ray casting for even-odd, plus an independent signed-crossing winding number
// for the nonzero/positive/negative rules. Boundary points count as inside.
function PointInPolygon(const APt: TPointD; const APolygon: TPathD;
  AFillRule: TFillRule): Boolean;
var
  I, J, N: Int32;
  Winding, Crossings: Int32;
  P1, P2: TPointD;
  Cross, XIntersect: Float64;
begin
  Result := False;
  N := Length(APolygon);
  if N < 3 then
    Exit;

  Winding := 0;
  Crossings := 0;

  J := N - 1;
  for I := 0 to N - 1 do
  begin
    P1 := APolygon[J];
    P2 := APolygon[I];

    Cross := (P2.X - P1.X) * (APt.Y - P1.Y) - (P2.Y - P1.Y) * (APt.X - P1.X);

    // On-edge test: treat boundary points as inside.
    if Abs(Cross) < 1e-12 then
    begin
      if (APt.X >= Min(P1.X, P2.X)) and (APt.X <= Max(P1.X, P2.X)) and
         (APt.Y >= Min(P1.Y, P2.Y)) and (APt.Y <= Max(P1.Y, P2.Y)) then
      begin
        Result := True;
        Exit;
      end;
    end;

    // Even-odd crossing count: cast a ray towards +X.
    if ((P1.Y <= APt.Y) and (P2.Y > APt.Y)) or
       ((P2.Y <= APt.Y) and (P1.Y > APt.Y)) then
    begin
      XIntersect := P1.X + (APt.Y - P1.Y) * (P2.X - P1.X) / (P2.Y - P1.Y);
      if XIntersect > APt.X then
        Inc(Crossings);
    end;

    // Winding number: signed crossings, counted independently of the ray.
    if P1.Y <= APt.Y then
    begin
      if (P2.Y > APt.Y) and (Cross > 0) then
        Inc(Winding);
    end
    else
    begin
      if (P2.Y <= APt.Y) and (Cross < 0) then
        Dec(Winding);
    end;

    J := I;
  end;

  case AFillRule of
    frEvenOdd : Result := (Crossings mod 2) <> 0;
    frNonZero : Result := Winding <> 0;
    frPositive: Result := Winding > 0;
    frNegative: Result := Winding < 0;
  end;
end;

function ArcVectorAngle(Ux, Uy, Vx, Vy: Float64): Float64;
var
  Dot, LenU, LenV, CosVal, Sgn: Float64;
begin
  Dot := Ux * Vx + Uy * Vy;
  LenU := Sqrt(Ux * Ux + Uy * Uy);
  LenV := Sqrt(Vx * Vx + Vy * Vy);
  if (LenU * LenV) < 1e-12 then Exit(0.0);
  CosVal := Dot / (LenU * LenV);
  if CosVal > 1.0 then CosVal := 1.0
  else if CosVal < -1.0 then CosVal := -1.0;
  Sgn := 1.0;
  if (Ux * Vy - Uy * Vx) < 0.0 then Sgn := -1.0;
  Result := Sgn * ArcCos(CosVal);
end;

procedure FloriaDecomposeArcToCubics(
  StartX, StartY, Rx, Ry, AngleDeg: Float64;
  LargeArc, Sweep: Boolean;
  EndX, EndY: Float64;
  var Segments: TFloriaArcSegmentArray;
  var SegCount: Int32
);
var
  Phi, CosPhi, SinPhi: Float64;
  Dx2, Dy2, X1P, Y1P: Float64;
  RxSq, RySq, X1PSq, Y1PSq, Lambda, LambdaSqrt: Float64;
  SignCoeff, Numerator, Denominator, Coeff, CxP, CyP: Float64;
  Cx, Cy, Theta1, DeltaTheta, ThetaStep: Float64;
  NumSegments, J: Int32;
  ThetaStart, ThetaEnd, Alpha: Float64;
  CosStart, SinStart, CosEnd, SinEnd: Float64;
  Px0, Py0, Tx0, Ty0, Px3, Py3, Tx3, Ty3: Float64;
  Cp1x, Cp1y, Cp2x, Cp2y: Float64;
begin
  if (Abs(StartX - EndX) < 1e-9) and (Abs(StartY - EndY) < 1e-9) then Exit;

  if (Abs(Rx) < 1e-9) or (Abs(Ry) < 1e-9) then
  begin
    if SegCount >= Length(Segments) then
      SetLength(Segments, SegCount + 8);
    Segments[SegCount].Kind := faskLineTo;
    Segments[SegCount].Params[0] := EndX;
    Segments[SegCount].Params[1] := EndY;
    Inc(SegCount);
    Exit;
  end;

  Rx := Abs(Rx);
  Ry := Abs(Ry);

  Phi := DegToRad(AngleDeg);
  CosPhi := Cos(Phi);
  SinPhi := Sin(Phi);

  Dx2 := (StartX - EndX) / 2.0;
  Dy2 := (StartY - EndY) / 2.0;
  X1P :=  CosPhi * Dx2 + SinPhi * Dy2;
  Y1P := -SinPhi * Dx2 + CosPhi * Dy2;

  RxSq := Rx * Rx;
  RySq := Ry * Ry;
  X1PSq := X1P * X1P;
  Y1PSq := Y1P * Y1P;

  Lambda := X1PSq / RxSq + Y1PSq / RySq;
  if Lambda > 1.0 then
  begin
    LambdaSqrt := Sqrt(Lambda);
    Rx := Rx * LambdaSqrt;
    Ry := Ry * LambdaSqrt;
    RxSq := Rx * Rx;
    RySq := Ry * Ry;
  end;

  if LargeArc = Sweep then
    SignCoeff := -1.0
  else
    SignCoeff := 1.0;

  Numerator := RxSq * RySq - RxSq * Y1PSq - RySq * X1PSq;
  Denominator := RxSq * Y1PSq + RySq * X1PSq;
  if Numerator < 0.0 then Numerator := 0.0;
  if Denominator < 1e-12 then Denominator := 1e-12;

  Coeff := SignCoeff * Sqrt(Numerator / Denominator);
  CxP :=  Coeff * ((Rx * Y1P) / Ry);
  CyP := -Coeff * ((Ry * X1P) / Rx);

  Cx := CosPhi * CxP - SinPhi * CyP + (StartX + EndX) / 2.0;
  Cy := SinPhi * CxP + CosPhi * CyP + (StartY + EndY) / 2.0;

  Theta1 := ArcVectorAngle(1.0, 0.0, (X1P - CxP) / Rx, (Y1P - CyP) / Ry);
  DeltaTheta := ArcVectorAngle((X1P - CxP) / Rx, (Y1P - CyP) / Ry, (-X1P - CxP) / Rx, (-Y1P - CyP) / Ry);

  if (not Sweep) and (DeltaTheta > 0.0) then
    DeltaTheta := DeltaTheta - 2.0 * Pi;
  if Sweep and (DeltaTheta < 0.0) then
    DeltaTheta := DeltaTheta + 2.0 * Pi;

  NumSegments := Ceil((Abs(DeltaTheta) - 1e-9) / (Pi / 2.0));
  if NumSegments < 1 then NumSegments := 1;
  ThetaStep := DeltaTheta / NumSegments;

  for J := 0 to NumSegments - 1 do
  begin
    ThetaStart := Theta1 + J * ThetaStep;
    ThetaEnd := ThetaStart + ThetaStep;
    Alpha := (4.0 / 3.0) * Tan(ThetaStep / 4.0);

    CosStart := Cos(ThetaStart);
    SinStart := Sin(ThetaStart);
    CosEnd := Cos(ThetaEnd);
    SinEnd := Sin(ThetaEnd);

    Px0 := Cx + Rx * CosStart * CosPhi - Ry * SinStart * SinPhi;
    Py0 := Cy + Rx * CosStart * SinPhi + Ry * SinStart * CosPhi;
    Tx0 := -Rx * SinStart * CosPhi - Ry * CosStart * SinPhi;
    Ty0 := -Rx * SinStart * SinPhi + Ry * CosStart * CosPhi;

    Px3 := Cx + Rx * CosEnd * CosPhi - Ry * SinEnd * SinPhi;
    Py3 := Cy + Rx * CosEnd * SinPhi + Ry * SinEnd * CosPhi;
    Tx3 := -Rx * SinEnd * CosPhi - Ry * CosEnd * SinPhi;
    Ty3 := -Rx * SinEnd * SinPhi + Ry * CosEnd * CosPhi;

    Cp1x := Px0 + Alpha * Tx0;
    Cp1y := Py0 + Alpha * Ty0;
    Cp2x := Px3 - Alpha * Tx3;
    Cp2y := Py3 - Alpha * Ty3;

    if J = NumSegments - 1 then
    begin
      Px3 := EndX;
      Py3 := EndY;
    end;

    if SegCount >= Length(Segments) then
      SetLength(Segments, SegCount + 8);

    Segments[SegCount].Kind := faskCubicTo;
    Segments[SegCount].Params[0] := Cp1x;
    Segments[SegCount].Params[1] := Cp1y;
    Segments[SegCount].Params[2] := Cp2x;
    Segments[SegCount].Params[3] := Cp2y;
    Segments[SegCount].Params[4] := Px3;
    Segments[SegCount].Params[5] := Py3;
    Inc(SegCount);
  end;
end;

function Sqr(const X: Float64): Float64;
begin
  Result := X * X;
end;

procedure InitInvalidGeometry();
type
  PFloat64 = ^Float64;
var
  InfBits: UInt64;
begin
  InfBits := $7FF0000000000000;
  invalidD := PFloat64(@InfBits)^;
  InvalidPtD.X := invalidD;
  InvalidPtD.Y := invalidD;
  InvalidRectD.Left := invalidD;
  InvalidRectD.Top := invalidD;
  InvalidRectD.Right := invalidD;
  InvalidRectD.Bottom := invalidD;
end;

initialization
  InitInvalidGeometry();
end.
