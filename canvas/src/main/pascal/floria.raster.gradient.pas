unit Floria.Raster.Gradient;

// Floria.Raster.Gradient
// ======================
// Premultiplied BGRA color stop LUT builder and linear/radial/focal-radial
// SVG/UI gradient span evaluators with pad, reflect, and repeat spread modes.


interface

uses
  SysUtils, Math,
  Floria.Blend,
  Floria.Raster.Blend,
  Floria.Raster.Types;

const
  GRADIENT_LUT_SIZE = 256;

type
  TFloriaGradientStop = record
    Offset : Float64;
    R, G, B, A : Float64; // 0.0 .. 1.0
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
    procedure BuildFromStops(const AStops: array of TFloriaGradientStop; const AGlobalAlpha: Float64 = 1.0);
    function Sample(const T: Float64; const ASpread: TFloriaSpreadMode): TBlendPixel; inline;
  end;

  PFloriaGradientSpanContext = ^TFloriaGradientSpanContext;
  TFloriaGradientSpanContext = record
    Kind       : TFloriaGradientKind;
    LUT        : TFloriaGradientLUT;
    Spread     : TFloriaSpreadMode;
    BlendMode  : TFloriaBlendMode;
    InvMatrix  : TFloriaRasterMatrix; // Maps screen (X + 0.5, Y + 0.5) -> normalized gradient space
    LengthInv  : Float64;              // Linear gradient: 1.0 / length; Radial: radius
    FocusX     : Float64;              // Radial focal offset relative to center (user space before norm)
    FocusY     : Float64;
    HasFocus   : Boolean;
    SpanBuf    : array of TBlendPixel;
  end;

// Scanline callback consumed by TFloriaScanlineRasterizer.RenderSpanCallback.
procedure FloriaRenderGradientSpan(ADst: PBlendPixel; const AY, AX, ALen: Int32;
  ACovers: PByte; AUserData: Pointer);

// Initializes a TFloriaGradientSpanContext from resolved gradient geometry.
procedure FloriaInitGradientSpanContext(out ACtx: TFloriaGradientSpanContext);
function FloriaSetupLinearGradientContext(out ACtx: TFloriaGradientSpanContext;
  const X1, Y1, X2, Y2: Float64;
  const AGradTrans, AElemTrans: TFloriaRasterMatrix;
  const ASpread: TFloriaSpreadMode; const ABlendMode: TFloriaBlendMode): Boolean;

function FloriaSetupRadialGradientContext(out ACtx: TFloriaGradientSpanContext;
  const CX, CY, FX, FY, R: Float64;
  const AGradTrans, AElemTrans: TFloriaRasterMatrix;
  const ASpread: TFloriaSpreadMode; const ABlendMode: TFloriaBlendMode): Boolean;

implementation

function MulByteRound(const V, A: Float64): Byte; inline;
var
  IV: Int32;
begin
  IV := Round(V * A * 255.0);
  if IV < 0 then IV := 0
  else if IV > 255 then IV := 255;
  Result := Byte(IV);
end;

function MakePremulStopPixel(const R, G, B, A: Float64): TBlendPixel; inline;
var
  CA: Int32;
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
  FillByte(FEntries[0], SizeOf(FEntries), 0);
end;

procedure TFloriaGradientLUT.BuildFromStops(const AStops: array of TFloriaGradientStop;
  const AGlobalAlpha: Float64);
var
  I, SIdx, N: Int32;
  Sorted: array of TFloriaGradientStop;
  T, Span, F, R, G, B, A: Float64;
  P: TBlendPixel;
begin
  N := Length(AStops);
  if N = 0 then
  begin
    FillByte(FEntries[0], SizeOf(FEntries), 0);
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

function TFloriaGradientLUT.Sample(const T: Float64; const ASpread: TFloriaSpreadMode): TBlendPixel;
var
  U: Float64;
  Idx: Int32;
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

function EvalFocalRadialT(const X, Y, R, FX, FY: Float64): Float64;
var
  DX, DY, R2, R2MinF2, C1, C2, Disc: Float64;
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

procedure FloriaRenderGradientSpan(ADst: PBlendPixel; const AY, AX, ALen: Int32;
  ACovers: PByte; AUserData: Pointer);
var
  Ctx: PFloriaGradientSpanContext;
  I: Int32;
  SX, SY, StepX, StepY, GX, GY, T: Float64;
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

procedure FloriaInitGradientSpanContext(out ACtx: TFloriaGradientSpanContext);
begin
  ACtx.Kind := fgkLinear;
  ACtx.LUT := nil;
  ACtx.Spread := fsmPad;
  ACtx.BlendMode := fbmSrcOver;
  ACtx.InvMatrix := TFloriaRasterMatrix.Identity();
  ACtx.LengthInv := 0.0;
  ACtx.FocusX := 0.0;
  ACtx.FocusY := 0.0;
  ACtx.HasFocus := False;
  SetLength(ACtx.SpanBuf, 0);
end;

function FloriaSetupLinearGradientContext(out ACtx: TFloriaGradientSpanContext;
  const X1, Y1, X2, Y2: Float64;
  const AGradTrans, AElemTrans: TFloriaRasterMatrix;
  const ASpread: TFloriaSpreadMode; const ABlendMode: TFloriaBlendMode): Boolean;
var
  DX, DY, Len, Angle: Float64;
  FullM, RotM, TransM: TFloriaRasterMatrix;
begin
  FloriaInitGradientSpanContext(ACtx);
  ACtx.Kind := fgkLinear;
  ACtx.Spread := ASpread;
  ACtx.BlendMode := ABlendMode;

  DX := X2 - X1;
  DY := Y2 - Y1;
  Len := Sqrt(DX * DX + DY * DY);
  if Len < 0.0001 then Len := 0.0001;
  Angle := ArcTan2(DY, DX);

  RotM := TFloriaRasterMatrix.Rotation(Angle);
  TransM := TFloriaRasterMatrix.Translation(X1, Y1);
  FullM := AElemTrans.Multiply(AGradTrans).Multiply(TransM).Multiply(RotM);
  if not FullM.Invert(ACtx.InvMatrix) then
    Exit(False);
  ACtx.LengthInv := 1.0 / Len;
  Result := True;
end;

function FloriaSetupRadialGradientContext(out ACtx: TFloriaGradientSpanContext;
  const CX, CY, FX, FY, R: Float64;
  const AGradTrans, AElemTrans: TFloriaRasterMatrix;
  const ASpread: TFloriaSpreadMode; const ABlendMode: TFloriaBlendMode): Boolean;
var
  EffR, DX, DY, Len: Float64;
  FullM, TransM: TFloriaRasterMatrix;
begin
  FloriaInitGradientSpanContext(ACtx);
  ACtx.Kind := fgkRadial;
  ACtx.Spread := ASpread;
  ACtx.BlendMode := ABlendMode;

  EffR := R;
  if EffR < 0.0001 then EffR := 0.0001;

  TransM := TFloriaRasterMatrix.Translation(CX, CY);
  FullM := AElemTrans.Multiply(AGradTrans).Multiply(TransM);
  if not FullM.Invert(ACtx.InvMatrix) then
    Exit(False);

  ACtx.LengthInv := 1.0 / EffR;
  if (Abs(FX - CX) >= 0.001) or (Abs(FY - CY) >= 0.001) then
  begin
    ACtx.HasFocus := True;
    DX := FX - CX;
    DY := FY - CY;
    Len := Hypot(DX, DY);
    if Len >= EffR * 0.99 then
    begin
      DX := DX * ((EffR * 0.99) / Len);
      DY := DY * ((EffR * 0.99) / Len);
    end;
    ACtx.FocusX := DX;
    ACtx.FocusY := DY;
  end;
  Result := True;
end;

end.
