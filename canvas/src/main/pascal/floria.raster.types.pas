unit Floria.Raster.Types;

// Floria.Raster.Types
// ===================
// Core fixed-point types, constants, fill/stroke enums, gamma tables, and
// lightweight 2D affine matrices shared across the first-party CPU rasterizer.


interface

uses
  SysUtils, Math,
  Floria.Geometry;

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

  // Re-export stroke/spread enums from Floria.Geometry for raster callers
  TFloriaStrokeCap = Floria.Geometry.TFloriaStrokeCap;
  TFloriaStrokeJoin = Floria.Geometry.TFloriaStrokeJoin;
  TFloriaSpreadMode = Floria.Geometry.TFloriaSpreadMode;

const
  fscButt   = Floria.Geometry.fscButt;
  fscRound  = Floria.Geometry.fscRound;
  fscSquare = Floria.Geometry.fscSquare;

  fsjMiter  = Floria.Geometry.fsjMiter;
  fsjRound  = Floria.Geometry.fsjRound;
  fsjBevel  = Floria.Geometry.fsjBevel;

  fsmPad     = Floria.Geometry.fsmPad;
  fsmReflect = Floria.Geometry.fsmReflect;
  fsmRepeat  = Floria.Geometry.fsmRepeat;

type
  TFloriaGammaTable = array[Byte] of Byte;
  PFloriaGammaTable = ^TFloriaGammaTable;

  // 2D affine transform matrix:
  //   X' = A * X + C * Y + E
  //   Y' = B * X + D * Y + F
  TFloriaRasterMatrix = record
    A, B, C, D, E, F: Float64;
    static function Identity(): TFloriaRasterMatrix;
    static function Translation(TX, TY: Float64): TFloriaRasterMatrix;
    static function Scaling(SX, SY: Float64): TFloriaRasterMatrix;
    static function Rotation(AngleRad: Float64): TFloriaRasterMatrix;
    function Multiply(const Other: TFloriaRasterMatrix): TFloriaRasterMatrix;
    function Invert(out Inv: TFloriaRasterMatrix): Boolean;
    procedure TransformPoint(const X, Y: Float64; out OutX, OutY: Float64); inline;
  end;

function SarLongint(const V, Shift: Int32): Int32; inline;
function Hypot(const X, Y: Float64): Float64;
function FloriaToSubpixel(const V: Float64): Int32; inline;
procedure FloriaGammaIdentity(out ATab: TFloriaGammaTable);
procedure FloriaGammaPower(out ATab: TFloriaGammaTable; const AGamma: Float64);

implementation

function SarLongint(const V, Shift: Int32): Int32;
begin
  if Shift <= 0 then
    Exit(V);
  if V >= 0 then
    Result := V shr Shift
  else
    Result := not ((not V) shr Shift);
end;

function Hypot(const X, Y: Float64): Float64;
var
  AX, AY: Float64;
begin
  AX := Abs(X);
  AY := Abs(Y);
  if AX = 0.0 then
    Exit(AY);
  if AY = 0.0 then
    Exit(AX);
  if AX > AY then
    Result := AX * Sqrt(1.0 + Sqr(AY / AX))
  else
    Result := AY * Sqrt(1.0 + Sqr(AX / AY));
end;

function FloriaToSubpixel(const V: Float64): Int32;
var
  Scaled: Float64;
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
  I: Int32;
begin
  for I := 0 to 255 do
    ATab[I] := Byte(I);
end;

procedure FloriaGammaPower(out ATab: TFloriaGammaTable; const AGamma: Float64);
var
  I, V: Int32;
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

{ TFloriaRasterMatrix }

static function TFloriaRasterMatrix.Identity(): TFloriaRasterMatrix;
begin
  Result.A := 1.0; Result.B := 0.0;
  Result.C := 0.0; Result.D := 1.0;
  Result.E := 0.0; Result.F := 0.0;
end;

static function TFloriaRasterMatrix.Translation(TX, TY: Float64): TFloriaRasterMatrix;
begin
  Result := Identity();
  Result.E := TX;
  Result.F := TY;
end;

static function TFloriaRasterMatrix.Scaling(SX, SY: Float64): TFloriaRasterMatrix;
begin
  Result.A := SX;  Result.B := 0.0;
  Result.C := 0.0; Result.D := SY;
  Result.E := 0.0; Result.F := 0.0;
end;

static function TFloriaRasterMatrix.Rotation(AngleRad: Float64): TFloriaRasterMatrix;
var
  CosA, SinA: Float64;
begin
  SinA := Sin(AngleRad);
  CosA := Cos(AngleRad);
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
  Det, InvDet: Float64;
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

procedure TFloriaRasterMatrix.TransformPoint(const X, Y: Float64; out OutX, OutY: Float64);
begin
  OutX := A * X + C * Y + E;
  OutY := B * X + D * Y + F;
end;

end.
