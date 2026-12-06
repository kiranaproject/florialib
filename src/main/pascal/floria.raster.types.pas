unit Floria.Raster.Types;

// Floria.Raster.Types
// ===================
// Core fixed-point types, constants, fill/stroke enums, gamma tables, and
// lightweight 2D affine matrices shared across the first-party CPU rasterizer.

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}

interface

uses
  SysUtils, Math,
  Floria.Geometry,
  Floria.SVG.Types;

const
  POLY_SUBPIXEL_SHIFT = 8;
  POLY_SUBPIXEL_SCALE = 1 shl POLY_SUBPIXEL_SHIFT; // 256
  POLY_SUBPIXEL_MASK  = POLY_SUBPIXEL_SCALE - 1;   // 255

  RASTER_AA_SHIFT     = 8;
  RASTER_AA_SCALE     = 1 shl RASTER_AA_SHIFT;     // 256
  RASTER_AA_MASK      = RASTER_AA_SCALE - 1;       // 255
  RASTER_AA_SCALE2    = RASTER_AA_SCALE * 2;       // 512
  RASTER_AA_MASK2     = RASTER_AA_SCALE2 - 1;      // 511

type
  TFloriaRasterCmd = (
    frcStop,
    frcMoveTo,
    frcLineTo,
    frcCurve3,
    frcCurve4,
    frcClose
  );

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

  TFloriaGammaTable = array[Byte] of Byte;
  PFloriaGammaTable = ^TFloriaGammaTable;

  // 2D affine transform matrix matching TSVGMatrix layout:
  //   X' = A * X + C * Y + E
  //   Y' = B * X + D * Y + F
  TFloriaRasterMatrix = record
    A, B, C, D, E, F: Double;
    class function Identity(): TFloriaRasterMatrix; static;
    class function FromSVGMatrix(const M: TSVGMatrix): TFloriaRasterMatrix; static;
    class function Translation(TX, TY: Double): TFloriaRasterMatrix; static;
    class function Scaling(SX, SY: Double): TFloriaRasterMatrix; static;
    class function Rotation(AngleRad: Double): TFloriaRasterMatrix; static;
    function Multiply(const Other: TFloriaRasterMatrix): TFloriaRasterMatrix;
    function Invert(out Inv: TFloriaRasterMatrix): Boolean;
    procedure TransformPoint(const X, Y: Double; out OutX, OutY: Double); inline;
  end;

function FloriaToSubpixel(const V: Double): Integer; inline;
procedure FloriaGammaIdentity(out ATab: TFloriaGammaTable);
procedure FloriaGammaPower(out ATab: TFloriaGammaTable; const AGamma: Double);
function FloriaMapSVGFillRule(const R: TSVGFillRule): TFillRule; inline;
function FloriaMapSVGLineCap(const C: TSVGLineCap): TFloriaStrokeCap; inline;
function FloriaMapSVGLineJoin(const J: TSVGLineJoin): TFloriaStrokeJoin; inline;

implementation

function FloriaToSubpixel(const V: Double): Integer;
var
  Scaled: Double;
begin
  Scaled := V * POLY_SUBPIXEL_SCALE;
  if Scaled > 1.0e8 then
    Exit(Round(1.0e8));
  if Scaled < -1.0e8 then
    Exit(Round(-1.0e8));
  Result := Round(Scaled);
end;

procedure FloriaGammaIdentity(out ATab: TFloriaGammaTable);
var
  I: Integer;
begin
  for I := 0 to 255 do
    ATab[I] := Byte(I);
end;

procedure FloriaGammaPower(out ATab: TFloriaGammaTable; const AGamma: Double);
var
  I, V: Integer;
begin
  if AGamma <= 0.0 then
  begin
    FloriaGammaIdentity(ATab);
    Exit;
  end;
  ATab[0] := 0;
  for I := 1 to 255 do
  begin
    V := Round(Power(I / 255.0, AGamma) * 255.0);
    if V < 0 then V := 0
    else if V > 255 then V := 255;
    ATab[I] := Byte(V);
  end;
end;

function FloriaMapSVGFillRule(const R: TSVGFillRule): TFillRule;
begin
  if R = sfrEvenOdd then
    Result := frEvenOdd
  else
    Result := frNonZero;
end;

function FloriaMapSVGLineCap(const C: TSVGLineCap): TFloriaStrokeCap;
begin
  case C of
    slcRound:  Result := fscRound;
    slcSquare: Result := fscSquare;
  else
    Result := fscButt;
  end;
end;

function FloriaMapSVGLineJoin(const J: TSVGLineJoin): TFloriaStrokeJoin;
begin
  case J of
    sljRound: Result := fsjRound;
    sljBevel: Result := fsjBevel;
  else
    Result := fsjMiter;
  end;
end;

{ TFloriaRasterMatrix }

class function TFloriaRasterMatrix.Identity(): TFloriaRasterMatrix;
begin
  Result.A := 1.0; Result.B := 0.0;
  Result.C := 0.0; Result.D := 1.0;
  Result.E := 0.0; Result.F := 0.0;
end;

class function TFloriaRasterMatrix.FromSVGMatrix(const M: TSVGMatrix): TFloriaRasterMatrix;
begin
  Result.A := M.A; Result.B := M.B;
  Result.C := M.C; Result.D := M.D;
  Result.E := M.E; Result.F := M.F;
end;

class function TFloriaRasterMatrix.Translation(TX, TY: Double): TFloriaRasterMatrix;
begin
  Result := Identity();
  Result.E := TX;
  Result.F := TY;
end;

class function TFloriaRasterMatrix.Scaling(SX, SY: Double): TFloriaRasterMatrix;
begin
  Result.A := SX;  Result.B := 0.0;
  Result.C := 0.0; Result.D := SY;
  Result.E := 0.0; Result.F := 0.0;
end;

class function TFloriaRasterMatrix.Rotation(AngleRad: Double): TFloriaRasterMatrix;
var
  CosA, SinA: Double;
begin
  SinCos(AngleRad, SinA, CosA);
  Result.A := CosA;  Result.B := SinA;
  Result.C := -SinA; Result.D := CosA;
  Result.E := 0.0;   Result.F := 0.0;
end;

function TFloriaRasterMatrix.Multiply(const Other: TFloriaRasterMatrix): TFloriaRasterMatrix;
begin
  Result.A := A * Other.A + C * Other.B;
  Result.B := B * Other.A + D * Other.B;
  Result.C := A * Other.C + C * Other.D;
  Result.D := B * Other.C + D * Other.D;
  Result.E := A * Other.E + C * Other.F + E;
  Result.F := B * Other.E + D * Other.F + F;
end;

function TFloriaRasterMatrix.Invert(out Inv: TFloriaRasterMatrix): Boolean;
var
  Det, InvDet: Double;
begin
  Det := A * D - B * C;
  if Abs(Det) < 1.0e-12 then
  begin
    Inv := Identity();
    Exit(False);
  end;
  InvDet := 1.0 / Det;
  Inv.A := D * InvDet;
  Inv.B := -B * InvDet;
  Inv.C := -C * InvDet;
  Inv.D := A * InvDet;
  Inv.E := (C * F - D * E) * InvDet;
  Inv.F := (B * E - A * F) * InvDet;
  Result := True;
end;

procedure TFloriaRasterMatrix.TransformPoint(const X, Y: Double; out OutX, OutY: Double);
begin
  OutX := A * X + C * Y + E;
  OutY := B * X + D * Y + F;
end;

end.
