unit Floria.Raster.Gradient;

// Floria.Raster.Gradient
// ======================
// Premultiplied BGRA color stop LUT builder and linear/radial/focal-radial
// SVG/UI gradient span evaluators with pad, reflect, and repeat spread modes.

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, Contnrs, Math,
  Floria.Image.Core,
  Floria.Canvas.Blend,
  Floria.SVG.Types,
  Floria.SVG.DOM,
  Floria.Raster.Types;

const
  GRADIENT_LUT_SIZE = 256;

type
  TFloriaGradientStop = record
    Offset : Double;
    R, G, B, A : Double; // 0.0 .. 1.0
  end;

  TFloriaGradientKind = (
    fgkLinear,
    fgkRadial
  );

  // Lookup table holding 256 premultiplied BGRA entries for a 0..1 gradient ramp.
  TFloriaGradientLUT = class
  private
    FEntries: array[0..GRADIENT_LUT_SIZE - 1] of TBlendPixel;
  public
    constructor Create();
    procedure BuildFromStops(const AStops: array of TFloriaGradientStop; const AGlobalAlpha: Double = 1.0);
    procedure BuildFromSVGGradient(AGradient: TSVGGradientElement; const AGlobalAlpha: Double = 1.0);
    function Sample(const T: Double; const ASpread: TFloriaSpreadMode): TBlendPixel; inline;
  end;

  PFloriaGradientSpanContext = ^TFloriaGradientSpanContext;
  TFloriaGradientSpanContext = record
    Kind       : TFloriaGradientKind;
    LUT        : TFloriaGradientLUT;
    Spread     : TFloriaSpreadMode;
    BlendMode  : TFloriaBlendMode;
    InvMatrix  : TFloriaRasterMatrix; // Maps screen (X + 0.5, Y + 0.5) -> normalized gradient space
    LengthInv  : Double;              // Linear gradient: 1.0 / length; Radial: radius
    FocusX     : Double;              // Radial focal offset relative to center (user space before norm)
    FocusY     : Double;
    HasFocus   : Boolean;
    SpanBuf    : array of TBlendPixel;
  end;

// Scanline callback consumed by TFloriaScanlineRasterizer.RenderSpanCallback.
procedure FloriaRenderGradientSpan(ADst: PBlendPixel; const AY, AX, ALen: Integer;
  ACovers: PByte; AUserData: Pointer);

// Initializes a TFloriaGradientSpanContext from an SVG linear or radial gradient element.
function FloriaSetupSVGGradientContext(out ACtx: TFloriaGradientSpanContext;
  AGradient: TSVGGradientElement; const ABounds: TSVGRect; const AMatrix: TSVGMatrix;
  const AGlobalAlpha: Double; const ABlendMode: TFloriaBlendMode): Boolean;

implementation

function FloriaMapSVGSpread(const S: TSVGGradientSpread): TFloriaSpreadMode; inline;
begin
  case S of
    sgsReflect: Result := fsmReflect;
    sgsRepeat:  Result := fsmRepeat;
  else
    Result := fsmPad;
  end;
end;

function MulByteRound(const V, A: Double): Byte; inline;
var
  IV: Integer;
begin
  IV := Round(V * A * 255.0);
  if IV < 0 then IV := 0
  else if IV > 255 then IV := 255;
  Result := Byte(IV);
end;

function MakePremulStopPixel(const R, G, B, A: Double): TBlendPixel; inline;
var
  CA: Integer;
begin
  CA := Round(EnsureRange(A, 0.0, 1.0) * 255.0);
  Result.A := Byte(CA);
  Result.R := MulByteRound(EnsureRange(R, 0.0, 1.0), Result.A / 255.0);
  Result.G := MulByteRound(EnsureRange(G, 0.0, 1.0), Result.A / 255.0);
  Result.B := MulByteRound(EnsureRange(B, 0.0, 1.0), Result.A / 255.0);
end;

{ TFloriaGradientLUT }

constructor TFloriaGradientLUT.Create();
begin
  inherited Create();
  FillChar(FEntries[0], SizeOf(FEntries), 0);
end;

procedure TFloriaGradientLUT.BuildFromStops(const AStops: array of TFloriaGradientStop;
  const AGlobalAlpha: Double);
var
  I, SIdx, N: Integer;
  Sorted: array of TFloriaGradientStop;
  T, Span, F, R, G, B, A: Double;
  P: TBlendPixel;
begin
  N := Length(AStops);
  if N = 0 then
  begin
    FillChar(FEntries[0], SizeOf(FEntries), 0);
    Exit;
  end;

  SetLength(Sorted, N);
  for I := 0 to N - 1 do
  begin
    Sorted[I] := AStops[I];
    Sorted[I].Offset := EnsureRange(Sorted[I].Offset, 0.0, 1.0);
    if (I > 0) and (Sorted[I].Offset < Sorted[I - 1].Offset) then
      Sorted[I].Offset := Sorted[I - 1].Offset;
  end;

  if N = 1 then
  begin
    P := MakePremulStopPixel(Sorted[0].R, Sorted[0].G, Sorted[0].B, Sorted[0].A * AGlobalAlpha);
    for I := 0 to GRADIENT_LUT_SIZE - 1 do
      FEntries[I] := P;
    Exit;
  end;

  SIdx := 0;
  for I := 0 to GRADIENT_LUT_SIZE - 1 do
  begin
    T := I / (GRADIENT_LUT_SIZE - 1);
    while (SIdx < N - 2) and (T > Sorted[SIdx + 1].Offset) do
      Inc(SIdx);

    if T <= Sorted[0].Offset then
    begin
      FEntries[I] := MakePremulStopPixel(Sorted[0].R, Sorted[0].G, Sorted[0].B, Sorted[0].A * AGlobalAlpha);
    end
    else if T >= Sorted[N - 1].Offset then
    begin
      FEntries[I] := MakePremulStopPixel(Sorted[N - 1].R, Sorted[N - 1].G, Sorted[N - 1].B, Sorted[N - 1].A * AGlobalAlpha);
    end
    else
    begin
      Span := Sorted[SIdx + 1].Offset - Sorted[SIdx].Offset;
      if Span <= 1.0e-7 then
        F := 1.0
      else
        F := (T - Sorted[SIdx].Offset) / Span;
      R := Sorted[SIdx].R + (Sorted[SIdx + 1].R - Sorted[SIdx].R) * F;
      G := Sorted[SIdx].G + (Sorted[SIdx + 1].G - Sorted[SIdx].G) * F;
      B := Sorted[SIdx].B + (Sorted[SIdx + 1].B - Sorted[SIdx].B) * F;
      A := (Sorted[SIdx].A + (Sorted[SIdx + 1].A - Sorted[SIdx].A) * F) * AGlobalAlpha;
      FEntries[I] := MakePremulStopPixel(R, G, B, A);
    end;
  end;
end;

procedure TFloriaGradientLUT.BuildFromSVGGradient(AGradient: TSVGGradientElement; const AGlobalAlpha: Double);
var
  EffStops: TObjectList;
  Arr: array of TFloriaGradientStop;
  I: Integer;
  S: TSVGStopElement;
begin
  if not Assigned(AGradient) then
  begin
    BuildFromStops([], AGlobalAlpha);
    Exit;
  end;
  EffStops := AGradient.GetEffectiveStops();
  if not Assigned(EffStops) or (EffStops.Count = 0) then
  begin
    BuildFromStops([], AGlobalAlpha);
    Exit;
  end;
  SetLength(Arr, EffStops.Count);
  for I := 0 to EffStops.Count - 1 do
  begin
    S := TSVGStopElement(EffStops[I]);
    Arr[I].Offset := S.Offset;
    Arr[I].R := S.Color.R / 255.0;
    Arr[I].G := S.Color.G / 255.0;
    Arr[I].B := S.Color.B / 255.0;
    Arr[I].A := S.Color.A / 255.0;
  end;
  BuildFromStops(Arr, AGlobalAlpha);
end;

function TFloriaGradientLUT.Sample(const T: Double; const ASpread: TFloriaSpreadMode): TBlendPixel;
var
  U: Double;
  Idx: Integer;
begin
  U := T;
  case ASpread of
    fsmPad:
      begin
        if U < 0.0 then U := 0.0
        else if U > 1.0 then U := 1.0;
      end;
    fsmRepeat:
      begin
        U := U - Floor(U);
      end;
    fsmReflect:
      begin
        U := Abs(U);
        Idx := Floor(U);
        U := U - Idx;
        if (Idx and 1) <> 0 then
          U := 1.0 - U;
      end;
  end;
  Idx := Round(U * (GRADIENT_LUT_SIZE - 1));
  if Idx < 0 then Idx := 0
  else if Idx >= GRADIENT_LUT_SIZE then Idx := GRADIENT_LUT_SIZE - 1;
  Result := FEntries[Idx];
end;

function EvalFocalRadialT(const X, Y, R, FX, FY: Double): Double;
var
  DX, DY, R2, R2MinF2, C1, C2, Disc: Double;
begin
  // Standard AGG / SVG two-point focal radial parameterization
  R2 := R * R;
  R2MinF2 := R2 - (FX * FX + FY * FY);
  if Abs(R2MinF2) < 1.0e-6 then R2MinF2 := 1.0e-6;
  DX := X - FX;
  DY := Y - FY;
  C1 := FX * DX + FY * DY;
  C2 := DX * DX + DY * DY;
  Disc := C1 * C1 + R2MinF2 * C2;
  if Disc < 0.0 then Disc := 0.0;
  Result := (R * Sqrt(C2)) / (C1 + Sqrt(Disc) + 1.0e-12);
end;

procedure FloriaRenderGradientSpan(ADst: PBlendPixel; const AY, AX, ALen: Integer;
  ACovers: PByte; AUserData: Pointer);
var
  Ctx: PFloriaGradientSpanContext;
  I: Integer;
  SX, SY, StepX, StepY, GX, GY, T: Double;
begin
  Ctx := PFloriaGradientSpanContext(AUserData);
  if (Ctx = nil) or (Ctx^.LUT = nil) or (ALen <= 0) then Exit;

  if Length(Ctx^.SpanBuf) < ALen then
    SetLength(Ctx^.SpanBuf, ALen);

  SX := AX + 0.5;
  SY := AY + 0.5;
  Ctx^.InvMatrix.TransformPoint(SX, SY, GX, GY);
  StepX := Ctx^.InvMatrix.A;
  StepY := Ctx^.InvMatrix.B;

  if Ctx^.Kind = fgkLinear then
  begin
    for I := 0 to ALen - 1 do
    begin
      T := GX * Ctx^.LengthInv;
      Ctx^.SpanBuf[I] := Ctx^.LUT.Sample(T, Ctx^.Spread);
      GX := GX + StepX;
    end;
  end
  else if not Ctx^.HasFocus then
  begin
    for I := 0 to ALen - 1 do
    begin
      T := Sqrt(GX * GX + GY * GY) * Ctx^.LengthInv;
      Ctx^.SpanBuf[I] := Ctx^.LUT.Sample(T, Ctx^.Spread);
      GX := GX + StepX;
      GY := GY + StepY;
    end;
  end
  else
  begin
    for I := 0 to ALen - 1 do
    begin
      T := EvalFocalRadialT(GX, GY, 1.0 / Ctx^.LengthInv, Ctx^.FocusX, Ctx^.FocusY);
      Ctx^.SpanBuf[I] := Ctx^.LUT.Sample(T, Ctx^.Spread);
      GX := GX + StepX;
      GY := GY + StepY;
    end;
  end;

  FloriaBlendSpanColors(ADst, @Ctx^.SpanBuf[0], ALen, ACovers, Ctx^.BlendMode);
end;

function ResolveCoord(const L: TSVGLength; const Origin, Dim: Double; const BBoxMode: Boolean): Double; inline;
begin
  if BBoxMode then
  begin
    if L.UnitType = suPercent then
      Result := Origin + (L.Value * 0.01) * Dim
    else
      Result := Origin + L.Value * Dim;
  end
  else
    Result := SVGLengthToPixels(L);
end;

function FloriaSetupSVGGradientContext(out ACtx: TFloriaGradientSpanContext;
  AGradient: TSVGGradientElement; const ABounds: TSVGRect; const AMatrix: TSVGMatrix;
  const AGlobalAlpha: Double; const ABlendMode: TFloriaBlendMode): Boolean;
var
  BBoxW, BBoxH: Double;
  LinElem: TSVGLinearGradientElement;
  RadElem: TSVGRadialGradientElement;
  X1, Y1, X2, Y2, DX, DY, Len, Angle: Double;
  CX, CY, R, FX, FY, Diag: Double;
  GradTrans, ElemTrans, FullM, RotM, TransM: TFloriaRasterMatrix;
begin
  Result := False;
  if not Assigned(AGradient) then Exit;

  BBoxW := Max(ABounds.Width, 0.0001);
  BBoxH := Max(ABounds.Height, 0.0001);

  ACtx.BlendMode := ABlendMode;
  ACtx.Spread := FloriaMapSVGSpread(AGradient.SpreadMethod);
  ACtx.HasFocus := False;
  ACtx.FocusX := 0.0;
  ACtx.FocusY := 0.0;

  GradTrans := TFloriaRasterMatrix.FromSVGMatrix(AGradient.GradientTransform);
  ElemTrans := TFloriaRasterMatrix.FromSVGMatrix(AMatrix);

  if AGradient is TSVGLinearGradientElement then
  begin
    LinElem := TSVGLinearGradientElement(AGradient);
    ACtx.Kind := fgkLinear;

    X1 := ResolveCoord(LinElem.X1, ABounds.X, BBoxW, LinElem.GradientUnits = sguObjectBoundingBox);
    Y1 := ResolveCoord(LinElem.Y1, ABounds.Y, BBoxH, LinElem.GradientUnits = sguObjectBoundingBox);
    X2 := ResolveCoord(LinElem.X2, ABounds.X, BBoxW, LinElem.GradientUnits = sguObjectBoundingBox);
    Y2 := ResolveCoord(LinElem.Y2, ABounds.Y, BBoxH, LinElem.GradientUnits = sguObjectBoundingBox);

    DX := X2 - X1;
    DY := Y2 - Y1;
    Len := Sqrt(DX * DX + DY * DY);
    if Len < 0.0001 then Len := 0.0001;
    Angle := ArcTan2(DY, DX);

    RotM := TFloriaRasterMatrix.Rotation(Angle);
    TransM := TFloriaRasterMatrix.Translation(X1, Y1);
    FullM := ElemTrans.Multiply(GradTrans).Multiply(TransM).Multiply(RotM);
    if not FullM.Invert(ACtx.InvMatrix) then
      Exit(False);
    ACtx.LengthInv := 1.0 / Len;
    Result := True;
  end
  else if AGradient is TSVGRadialGradientElement then
  begin
    RadElem := TSVGRadialGradientElement(AGradient);
    ACtx.Kind := fgkRadial;

    CX := ResolveCoord(RadElem.Cx, ABounds.X, BBoxW, RadElem.GradientUnits = sguObjectBoundingBox);
    CY := ResolveCoord(RadElem.Cy, ABounds.Y, BBoxH, RadElem.GradientUnits = sguObjectBoundingBox);
    FX := ResolveCoord(RadElem.Fx, ABounds.X, BBoxW, RadElem.GradientUnits = sguObjectBoundingBox);
    FY := ResolveCoord(RadElem.Fy, ABounds.Y, BBoxH, RadElem.GradientUnits = sguObjectBoundingBox);

    if RadElem.GradientUnits = sguObjectBoundingBox then
    begin
      Diag := Sqrt((BBoxW * BBoxW + BBoxH * BBoxH) * 0.5);
      if RadElem.R.UnitType = suPercent then
        R := (RadElem.R.Value * 0.01) * Diag
      else
        R := RadElem.R.Value * Diag;
    end
    else
      R := SVGLengthToPixels(RadElem.R);

    if R < 0.0001 then R := 0.0001;

    TransM := TFloriaRasterMatrix.Translation(CX, CY);
    FullM := ElemTrans.Multiply(GradTrans).Multiply(TransM);
    if not FullM.Invert(ACtx.InvMatrix) then
      Exit(False);

    ACtx.LengthInv := 1.0 / R;
    if (Abs(FX - CX) >= 0.001) or (Abs(FY - CY) >= 0.001) then
    begin
      ACtx.HasFocus := True;
      // Clamp focus slightly inside radius to prevent numerical division blowup
      DX := FX - CX;
      DY := FY - CY;
      Len := Hypot(DX, DY);
      if Len >= R * 0.99 then
      begin
        DX := DX * ((R * 0.99) / Len);
        DY := DY * ((R * 0.99) / Len);
      end;
      ACtx.FocusX := DX;
      ACtx.FocusY := DY;
    end;
    Result := True;
  end;
end;

end.
