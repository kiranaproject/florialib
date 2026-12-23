unit Floria.Toolkit.Widget.Meters;


interface

uses
  SysUtils, Classes, Math, Floria.Blend, Floria.Image.Core, Floria.Canvas.CPU, Floria.Toolkit.Canvas, Floria.Toolkit.Types, Floria.Font, Floria.Toolkit.Widget, Floria.Toolkit.Theme, Floria.Toolkit.CSS, Floria.Toolkit.Animation;

type
  TFtSliderChangeEvent = procedure(Sender: TObject; Value: Float64) of object;

  { TFtSlider }
  TFtSlider = class(TFtWidget)
  private
    FOrientation: TFtOrientation;
    FMin: Float64;
    FMax: Float64;
    FValue: Float64;
    FStep: Float64;
    FThumbSize: Float64;
    FIsDragging: Boolean;
    FState: TFtButtonState;
    FOnChange: TFtSliderChangeEvent;
    procedure SetOrientation(AValue: TFtOrientation);
    procedure SetMin(AValue: Float64);
    procedure SetMax(AValue: Float64);
    procedure SetValue(AValue: Float64);
    procedure SetStep(AValue: Float64);
    procedure SetThumbSize(AValue: Float64);
    procedure UpdateValueFromPos(AX, AY: Int32);
    function ClampValue(AValue: Float64): Float64;
  public
    constructor Create(AParent: TFtWidget); reintroduce;
    constructor CreateWithOrientation(AParent: TFtWidget; AOrientation: TFtOrientation = ftoHorizontal);
    constructor CreateBoundsWithOrientation(AParent: TFtWidget; AX, AY, AW, AH: Int32; AOrientation: TFtOrientation = ftoHorizontal);

    procedure Draw(Canvas: TFtCanvas); override;
    procedure MouseDown(AX, AY: Int32; AButton: Int32); override;
    procedure MouseMove(AX, AY: Int32); override;
    procedure MouseUp(AX, AY: Int32; AButton: Int32); override;
    procedure MouseEnter(); override;
    procedure MouseLeave(); override;
    procedure KeyDown(AKeySym: UInt32; AState: UInt32; const AChar: string); override;

    function GetElementType(): string; override;
    function GetStatePseudoClass(): string; override;

    property Orientation: TFtOrientation read FOrientation write SetOrientation;
    property Min: Float64 read FMin write SetMin;
    property Max: Float64 read FMax write SetMax;
    property Value: Float64 read FValue write SetValue;
    property Step: Float64 read FStep write SetStep;
    property ThumbSize: Float64 read FThumbSize write SetThumbSize;
    property OnChange: TFtSliderChangeEvent read FOnChange write FOnChange;
  end;

  { TFtProgressBar }
  TFtProgressBar = class(TFtWidget)
  private
    FOrientation: TFtOrientation;
    FMin: Float64;
    FMax: Float64;
    FValue: Float64;
    FIndeterminate: Boolean;
    FAnimated: Boolean;
    FShowText: Boolean;
    FTextFormat: string;
    FCornerRadius: Float64;
    FAnimStartTicks: UInt64;
    FAnimNowTicks: UInt64;
    FIsAnimRegistered: Boolean;
    FLastPulseActive: Boolean;
    FGlowH: TFloriaImage;
    FGlowV: TFloriaImage;
    FMarqueeH: TFloriaImage;
    FMarqueeV: TFloriaImage;
    FLastMarqueeR: Float64;
    FLastMarqueeG: Float64;
    FLastMarqueeB: Float64;
    FHasMarqueeColorH: Boolean;
    FHasMarqueeColorV: Boolean;
    procedure SetOrientation(AValue: TFtOrientation);
    procedure SetMin(AValue: Float64);
    procedure SetMax(AValue: Float64);
    procedure SetValue(AValue: Float64);
    procedure SetIndeterminate(AValue: Boolean);
    procedure SetAnimated(AValue: Boolean);
    procedure SetShowText(AValue: Boolean);
    procedure SetTextFormat(const AValue: string);
    procedure SetCornerRadius(AValue: Float64);
    function ClampValue(AValue: Float64): Float64;
    function ShouldAnimate(): Boolean;
    procedure UpdateAnimationState();
    procedure EnsureGlowImage(AOrientation: TFtOrientation);
    procedure EnsureMarqueeImage(AR, AG, AB: Float64; AOrientation: TFtOrientation);
  public
    constructor Create(AParent: TFtWidget); reintroduce;
    constructor CreateWithOrientation(AParent: TFtWidget; AOrientation: TFtOrientation = ftoHorizontal);
    constructor CreateBoundsWithOrientation(AParent: TFtWidget; AX, AY, AW, AH: Int32; AOrientation: TFtOrientation = ftoHorizontal);
    destructor Destroy(); override;

    procedure SetVisible(AValue: Boolean); override;
    procedure Draw(Canvas: TFtCanvas); override;
    procedure Invalidate(); override;
    function StepAnimation(NowMs: UInt64; out ANextDelayMs: Int32): Boolean;

    function GetElementType(): string; override;

    property Orientation: TFtOrientation read FOrientation write SetOrientation;
    property Min: Float64 read FMin write SetMin;
    property Max: Float64 read FMax write SetMax;
    property Value: Float64 read FValue write SetValue;
    property Indeterminate: Boolean read FIndeterminate write SetIndeterminate;
    property Animated: Boolean read FAnimated write SetAnimated;
    property ShowText: Boolean read FShowText write SetShowText;
    property TextFormat: string read FTextFormat write SetTextFormat;
    property CornerRadius: Float64 read FCornerRadius write SetCornerRadius;
  end;

implementation

{ TFtSlider }

constructor TFtSlider.Create(AParent: TFtWidget);
begin
  CreateWithOrientation(AParent, ftoHorizontal);
end;

constructor TFtSlider.CreateWithOrientation(AParent: TFtWidget; AOrientation: TFtOrientation);
begin
  inherited Create(AParent);
  FFocusable := True;
  FOrientation := AOrientation;
  FMin := 0.0;
  FMax := 100.0;
  FValue := 0.0;
  FStep := 0.0;
  FThumbSize := 18.0;
  FIsDragging := False;
  FState := ftbsNormal;
  FOnChange := nil;

  if FOrientation = ftoHorizontal then
  begin
    Width := 160;
    Height := 24;
  end
  else
  begin
    Width := 24;
    Height := 160;
  end;
end;

constructor TFtSlider.CreateBoundsWithOrientation(AParent: TFtWidget; AX, AY, AW, AH: Int32; AOrientation: TFtOrientation);
begin
  CreateWithOrientation(AParent, AOrientation);
  SetBounds(AX, AY, AW, AH);
end;

function TFtSlider.ClampValue(AValue: Float64): Float64;
var
  clamped: Float64;
begin
  if AValue < FMin then
    clamped := FMin
  else if AValue > FMax then
    clamped := FMax
  else
    clamped := AValue;

  if FStep > 0.0 then
    clamped := FMin + Round((clamped - FMin) / FStep) * FStep;

  if clamped < FMin then clamped := FMin;
  if clamped > FMax then clamped := FMax;

  Result := clamped;
end;

procedure TFtSlider.SetOrientation(AValue: TFtOrientation);
begin
  if FOrientation <> AValue then
  begin
    FOrientation := AValue;
    Invalidate();
  end;
end;

procedure TFtSlider.SetMin(AValue: Float64);
begin
  if Abs(FMin - AValue) > 1e-6 then
  begin
    FMin := AValue;
    if FMax < FMin then FMax := FMin;
    Value := FValue;
    Invalidate();
  end;
end;

procedure TFtSlider.SetMax(AValue: Float64);
begin
  if Abs(FMax - AValue) > 1e-6 then
  begin
    FMax := AValue;
    if FMin > FMax then FMin := FMax;
    Value := FValue;
    Invalidate();
  end;
end;

procedure TFtSlider.SetValue(AValue: Float64);
var
  newVal: Float64;
begin
  newVal := ClampValue(AValue);
  if Abs(FValue - newVal) > 1e-6 then
  begin
    FValue := newVal;
    Invalidate();
    if Assigned(FOnChange) then
      FOnChange(Self, FValue);
  end;
end;

procedure TFtSlider.SetStep(AValue: Float64);
begin
  if Abs(FStep - AValue) > 1e-6 then
  begin
    FStep := Math.Max(0.0, AValue);
    Value := FValue;
  end;
end;

procedure TFtSlider.SetThumbSize(AValue: Float64);
begin
  if Abs(FThumbSize - AValue) > 1e-4 then
  begin
    FThumbSize := Math.Max(10.0, AValue);
    Invalidate();
  end;
end;

procedure TFtSlider.UpdateValueFromPos(AX, AY: Int32);
var
  trackLength, trackStart, pos, ratio, newVal: Float64;
begin
  if FMax <= FMin then Exit;

  if FOrientation = ftoHorizontal then
  begin
    trackStart := FThumbSize / 2.0;
    trackLength := Math.Max(1.0, Width - FThumbSize);
    pos := Math.Max(0.0, Math.Min(trackLength, Float64(AX - X) - trackStart));
    ratio := pos / trackLength;
  end
  else
  begin
    trackStart := FThumbSize / 2.0;
    trackLength := Math.Max(1.0, Height - FThumbSize);
    // Vertical slider: bottom is min, top is max
    pos := Math.Max(0.0, Math.Min(trackLength, Float64(Y + Height - AY) - trackStart));
    ratio := pos / trackLength;
  end;

  newVal := FMin + ratio * (FMax - FMin);
  SetValue(newVal);
end;

procedure TFtSlider.MouseDown(AX, AY: Int32; AButton: Int32);
begin
  if (AButton in [4, 5, 6, 7]) and Assigned(Parent) then
    Parent.MouseDown(AX, AY, AButton);
  if (AButton = 1) and FEnabled then
  begin
    FIsDragging := True;
    FState := ftbsPressed;
    UpdateValueFromPos(AX, AY);
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtSlider.MouseMove(AX, AY: Int32);
begin
  inherited MouseMove(AX, AY);
  if FIsDragging and FEnabled then
  begin
    UpdateValueFromPos(AX, AY);
  end;
end;

procedure TFtSlider.MouseUp(AX, AY: Int32; AButton: Int32);
begin
  inherited MouseUp(AX, AY, AButton);
  if (AButton = 1) and FIsDragging then
  begin
    FIsDragging := False;
    if (AX >= X) and (AX < X + Width) and (AY >= Y) and (AY < Y + Height) then
      FState := ftbsHovered
    else
      FState := ftbsNormal;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtSlider.MouseEnter();
begin
  inherited MouseEnter();
  if FState <> ftbsPressed then
  begin
    FState := ftbsHovered;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtSlider.MouseLeave();
begin
  inherited MouseLeave();
  if not FIsDragging and (FState <> ftbsNormal) then
  begin
    FState := ftbsNormal;
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtSlider.KeyDown(AKeySym: UInt32; AState: UInt32; const AChar: string);
var
  delta: Float64;
begin
  inherited KeyDown(AKeySym, AState, AChar);
  if not FEnabled then Exit;

  if FStep > 0.0 then
    delta := FStep
  else
    delta := Math.Max(0.01, (FMax - FMin) * 0.05);

  case AKeySym of
    $FF51, $FF54: // Left or Down arrow
      SetValue(FValue - delta);
    $FF53, $FF52: // Right or Up arrow
      SetValue(FValue + delta);
    $FF50: // Home
      SetValue(FMin);
    $FF57: // End
      SetValue(FMax);
  end;
end;

function TFtSlider.GetElementType(): string;
begin
  Result := 'slider';
end;

function TFtSlider.GetStatePseudoClass(): string;
begin
  if not FEnabled then
    Result := ':disabled'
  else if FState = ftbsPressed then
    Result := ':active'
  else if FState = ftbsHovered then
    Result := ':hover'
  else if FFocused then
    Result := ':focus'
  else
    Result := '';
end;

procedure TFtSlider.Draw(Canvas: TFtCanvas);
var
  st: TFtWidgetStyle;
  trackThick, trackRad, ratio: Float64;
  trackX, trackY, trackW, trackH: Float64;
  fillX, fillY, fillW, fillH: Float64;
  thumbX, thumbY, thumbRad: Float64;
  bgR, bgG, bgB, bgA: Float64;
  fillR, fillG, fillB: Float64;
  accent: TFtRgbColor;
begin
  if not Visible then Exit;

  st := GetResolvedStyle();
  trackThick := 6.0;
  trackRad := trackThick / 2.0;
  thumbRad := FThumbSize / 2.0;

  if FMax > FMin then
    ratio := (FValue - FMin) / (FMax - FMin)
  else
    ratio := 0.0;

  accent := FtGetTheme().GetAccentColor();

  // Track Background color
  if st.HasBgColor then
  begin
    bgR := st.BgColor.R; bgG := st.BgColor.G; bgB := st.BgColor.B; bgA := st.BgColor.A;
  end
  else if FtGetDarkMode() then
  begin
    bgR := 0.22; bgG := 0.24; bgB := 0.28; bgA := 1.0;
  end
  else
  begin
    bgR := 0.85; bgG := 0.87; bgB := 0.90; bgA := 1.0;
  end;

  // Track Active Fill color
  if st.HasTextColor then
  begin
    fillR := st.TextColor.R; fillG := st.TextColor.G; fillB := st.TextColor.B;
  end
  else
  begin
    fillR := accent.R; fillG := accent.G; fillB := accent.B;
  end;

  if FOrientation = ftoHorizontal then
  begin
    trackX := X + thumbRad;
    trackY := Y + (Height - trackThick) / 2.0;
    trackW := Math.Max(1.0, Width - FThumbSize);
    trackH := trackThick;

    thumbX := trackX + ratio * trackW;
    thumbY := Y + Height / 2.0;

    // Draw Inactive Track
    Canvas.DrawRoundedRect(trackX, trackY, trackW, trackH, trackRad, bgR, bgG, bgB, bgA);

    // Draw Active Fill
    if ratio > 0.001 then
    begin
      fillW := ratio * trackW;
      Canvas.DrawRoundedRect(trackX, trackY, fillW, trackH, trackRad, fillR, fillG, fillB, 1.0);
    end;
  end
  else
  begin
    trackX := X + (Width - trackThick) / 2.0;
    trackY := Y + thumbRad;
    trackW := trackThick;
    trackH := Math.Max(1.0, Height - FThumbSize);

    thumbX := X + Width / 2.0;
    thumbY := (Y + Height - thumbRad) - ratio * trackH;

    // Draw Inactive Track
    Canvas.DrawRoundedRect(trackX, trackY, trackW, trackH, trackRad, bgR, bgG, bgB, bgA);

    // Draw Active Fill (from bottom up)
    if ratio > 0.001 then
    begin
      fillH := ratio * trackH;
      fillY := (Y + Height - thumbRad) - fillH;
      Canvas.DrawRoundedRect(trackX, fillY, trackW, fillH, trackRad, fillR, fillG, fillB, 1.0);
    end;
  end;

  // Draw Thumb Shadow
  Canvas.DrawShadow(thumbX - thumbRad, thumbY - thumbRad, FThumbSize, FThumbSize, thumbRad, 0.0, 1.5, 5.0, 0.0, 0.0, 0.0, 0.10);

  // Draw Thumb Plate (crisp white with accent or dark surface)
  if FtGetDarkMode() then
    Canvas.DrawCircle(thumbX, thumbY, thumbRad, 0.95, 0.96, 0.97, 1.0)
  else
    Canvas.DrawCircle(thumbX, thumbY, thumbRad, 1.0, 1.0, 1.0, 1.0);

  // Thumb outline
  Canvas.DrawCircleOutline(thumbX, thumbY, thumbRad, 1.2, fillR, fillG, fillB, 0.85);

  // Focus Ring
  if FFocused then
    FtGetTheme().DrawFocusRing(Canvas, thumbX - thumbRad - 1.0, thumbY - thumbRad - 1.0, FThumbSize + 2.0, FThumbSize + 2.0, thumbRad + 1.0);
end;

{ TFtProgressBar }

const
  PROGRESS_GLOW_SWEEP_MS    = 1250;
  PROGRESS_GLOW_PAUSE_MS    = 950;
  PROGRESS_GLOW_CYCLE_MS    = PROGRESS_GLOW_SWEEP_MS + PROGRESS_GLOW_PAUSE_MS;
  PROGRESS_MARQUEE_CYCLE_MS = 1600;
  PROGRESS_STRIP_SAMPLES    = 64;

function ProgressBarAnimTick(AWidget: Pointer; NowMs: UInt64; out ANextDelayMs: Int32): Boolean;
begin
  ANextDelayMs := -1;
  if not Assigned(AWidget) then Exit(False);
  Result := TFtProgressBar(AWidget).StepAnimation(NowMs, ANextDelayMs);
end;

constructor TFtProgressBar.Create(AParent: TFtWidget);
begin
  CreateWithOrientation(AParent, ftoHorizontal);
end;

constructor TFtProgressBar.CreateWithOrientation(AParent: TFtWidget; AOrientation: TFtOrientation);
begin
  inherited Create(AParent);
  FOrientation := AOrientation;
  FMin := 0.0;
  FMax := 100.0;
  FValue := 0.0;
  FIndeterminate := False;
  FAnimated := True;
  FShowText := False;
  FTextFormat := '%.0f%%';
  FCornerRadius := 5.0;
  FAnimStartTicks := 0;
  FAnimNowTicks := 0;
  FIsAnimRegistered := False;
  FLastPulseActive := False;
  FGlowH := nil;
  FGlowV := nil;
  FMarqueeH := nil;
  FMarqueeV := nil;
  FLastMarqueeR := -1.0;
  FLastMarqueeG := -1.0;
  FLastMarqueeB := -1.0;
  FHasMarqueeColorH := False;
  FHasMarqueeColorV := False;

  if FOrientation = ftoHorizontal then
  begin
    Width := 200;
    Height := 18;
  end
  else
  begin
    Width := 18;
    Height := 200;
  end;
end;

constructor TFtProgressBar.CreateBoundsWithOrientation(AParent: TFtWidget; AX, AY, AW, AH: Int32; AOrientation: TFtOrientation);
begin
  CreateWithOrientation(AParent, AOrientation);
  SetBounds(AX, AY, AW, AH);
end;

destructor TFtProgressBar.Destroy();
begin
  FtGetAnimator().UnregisterTimedTick(Self);
  FtGetAnimator().UnregisterContinuous(Self);
  FIsAnimRegistered := False;
  FGlowH := nil;
  FGlowV := nil;
  FMarqueeH := nil;
  FMarqueeV := nil;
  inherited Destroy();
end;

function TFtProgressBar.ClampValue(AValue: Float64): Float64;
begin
  if AValue < FMin then
    Result := FMin
  else if AValue > FMax then
    Result := FMax
  else
    Result := AValue;
end;

function TFtProgressBar.ShouldAnimate(): Boolean;
begin
  if not Visible then Exit(False);
  if FIndeterminate then Exit(True);
  Result := FAnimated and (FMax > FMin) and (FValue > FMin + 1e-6) and (FValue < FMax - 1e-6);
end;

procedure TFtProgressBar.UpdateAnimationState();
begin
  if ShouldAnimate() then
  begin
    if not FIsAnimRegistered then
    begin
      FAnimStartTicks := GetTickCount64();
      FAnimNowTicks := FAnimStartTicks;
      FLastPulseActive := True;
      FIsAnimRegistered := True;
      FtGetAnimator().RegisterTimedTick(Self, @ProgressBarAnimTick);
    end;
  end
  else
  begin
    if FIsAnimRegistered then
    begin
      FIsAnimRegistered := False;
      FLastPulseActive := False;
      FtGetAnimator().UnregisterTimedTick(Self);
    end;
  end;
end;

function TFtProgressBar.StepAnimation(NowMs: UInt64; out ANextDelayMs: Int32): Boolean;
var
  elapsed, cycleOffset, remainPause: UInt64;
begin
  ANextDelayMs := -1;
  FAnimNowTicks := NowMs;

  if not ShouldAnimate() then
  begin
    FIsAnimRegistered := False;
    FLastPulseActive := False;
    Exit(False);
  end;

  if (FAnimStartTicks = 0) or (NowMs < FAnimStartTicks) then
    FAnimStartTicks := NowMs;

  if FIndeterminate then
  begin
    FLastPulseActive := True;
    Invalidate();
    Exit(True);
  end;

  elapsed := NowMs - FAnimStartTicks;
  cycleOffset := elapsed mod PROGRESS_GLOW_CYCLE_MS;

  if cycleOffset < PROGRESS_GLOW_SWEEP_MS then
  begin
    FLastPulseActive := True;
    Invalidate();
    Result := True;
  end
  else
  begin
    if FLastPulseActive then
    begin
      FLastPulseActive := False;
      Invalidate();
    end;
    remainPause := PROGRESS_GLOW_CYCLE_MS - cycleOffset;
    if remainPause < 16 then remainPause := 16;
    ANextDelayMs := Int32(remainPause);
    Result := False;
  end;
end;

procedure TFtProgressBar.EnsureGlowImage(AOrientation: TFtOrientation);
var
  img: TFloriaImage;
  i: Int32;
  u, d, env, intensity: Float64;
  pix: TBgraPixel;
begin
  if AOrientation = ftoHorizontal then
  begin
    if Assigned(FGlowH) then Exit;
    img := TFloriaImage.Create(PROGRESS_STRIP_SAMPLES, 1, fpfBGRA32);
  end
  else
  begin
    if Assigned(FGlowV) then Exit;
    img := TFloriaImage.Create(1, PROGRESS_STRIP_SAMPLES, fpfBGRA32);
  end;

  img.IsPremultiplied := False;
  for i := 0 to PROGRESS_STRIP_SAMPLES - 1 do
  begin
    u := Float64(i) / Float64(PROGRESS_STRIP_SAMPLES - 1);
    d := (u - 0.5) * 2.0; // -1 .. +1
    env := 1.0 - d * d;   // exact 0 at both endpoints
    intensity := env * (0.40 * Exp(-d * d * 3.2) + 0.28 * Exp(-d * d * 12.0));
    pix := TBgraPixel.Create(255, 255, 255, Byte(Round(EnsureRange(intensity, 0.0, 1.0) * 255.0)));

    if AOrientation = ftoHorizontal then
      img.SetPixel(i, 0, pix)
    else
      img.SetPixel(0, i, pix);
  end;

  if AOrientation = ftoHorizontal then
    FGlowH := img
  else
    FGlowV := img;
end;

procedure TFtProgressBar.EnsureMarqueeImage(AR, AG, AB: Float64; AOrientation: TFtOrientation);
var
  img: TFloriaImage;
  colorChanged: Boolean;
  i: Int32;
  u, d, edge, t, edgeAlpha, glow, rr, gg, bb: Float64;
  pix: TBgraPixel;
begin
  colorChanged := (Abs(FLastMarqueeR - AR) > 1e-4) or
                  (Abs(FLastMarqueeG - AG) > 1e-4) or
                  (Abs(FLastMarqueeB - AB) > 1e-4);

  if AOrientation = ftoHorizontal then
  begin
    if Assigned(FMarqueeH) and FHasMarqueeColorH and (not colorChanged) then Exit;
    if not Assigned(FMarqueeH) then
      FMarqueeH := TFloriaImage.Create(PROGRESS_STRIP_SAMPLES, 1, fpfBGRA32);
    img := FMarqueeH;
    FHasMarqueeColorH := True;
    if colorChanged then FHasMarqueeColorV := False;
  end
  else
  begin
    if Assigned(FMarqueeV) and FHasMarqueeColorV and (not colorChanged) then Exit;
    if not Assigned(FMarqueeV) then
      FMarqueeV := TFloriaImage.Create(1, PROGRESS_STRIP_SAMPLES, fpfBGRA32);
    img := FMarqueeV;
    FHasMarqueeColorV := True;
    if colorChanged then FHasMarqueeColorH := False;
  end;

  FLastMarqueeR := AR;
  FLastMarqueeG := AG;
  FLastMarqueeB := AB;

  img.IsPremultiplied := False;
  for i := 0 to PROGRESS_STRIP_SAMPLES - 1 do
  begin
    u := Float64(i) / Float64(PROGRESS_STRIP_SAMPLES - 1);
    d := (u - 0.5) * 2.0; // -1 .. +1
    edge := 1.0 - Abs(d); // 0 at ends, 1 at center
    t := EnsureRange(edge / 0.40, 0.0, 1.0);
    edgeAlpha := t * t * (3.0 - 2.0 * t); // smooth feathered ends
    glow := (1.0 - d * d) * (0.28 * Exp(-d * d * 4.0) + 0.28 * Exp(-d * d * 14.0));

    rr := EnsureRange(AR + (1.0 - AR) * glow, 0.0, 1.0);
    gg := EnsureRange(AG + (1.0 - AG) * glow, 0.0, 1.0);
    bb := EnsureRange(AB + (1.0 - AB) * glow, 0.0, 1.0);
    pix := TBgraPixel.Create(
      Byte(Round(rr * 255.0)),
      Byte(Round(gg * 255.0)),
      Byte(Round(bb * 255.0)),
      Byte(Round(EnsureRange(edgeAlpha, 0.0, 1.0) * 255.0))
    );

    if AOrientation = ftoHorizontal then
      img.SetPixel(i, 0, pix)
    else
      img.SetPixel(0, i, pix);
  end;
  img.InvalidateTexture();
end;

procedure TFtProgressBar.SetVisible(AValue: Boolean);
begin
  inherited SetVisible(AValue);
  UpdateAnimationState();
end;

procedure TFtProgressBar.SetOrientation(AValue: TFtOrientation);
begin
  if FOrientation <> AValue then
  begin
    FOrientation := AValue;
    Invalidate();
  end;
end;

procedure TFtProgressBar.SetMin(AValue: Float64);
begin
  if Abs(FMin - AValue) > 1e-6 then
  begin
    FMin := AValue;
    if FMax < FMin then FMax := FMin;
    Value := FValue;
    UpdateAnimationState();
    Invalidate();
  end;
end;

procedure TFtProgressBar.SetMax(AValue: Float64);
begin
  if Abs(FMax - AValue) > 1e-6 then
  begin
    FMax := AValue;
    if FMin > FMax then FMin := FMax;
    Value := FValue;
    UpdateAnimationState();
    Invalidate();
  end;
end;

procedure TFtProgressBar.SetValue(AValue: Float64);
var
  newVal: Float64;
begin
  newVal := ClampValue(AValue);
  if Abs(FValue - newVal) > 1e-6 then
  begin
    FValue := newVal;
    UpdateAnimationState();
    Invalidate();
  end;
end;

procedure TFtProgressBar.SetIndeterminate(AValue: Boolean);
begin
  if FIndeterminate <> AValue then
  begin
    FIndeterminate := AValue;
    UpdateAnimationState();
    Invalidate();
  end;
end;

procedure TFtProgressBar.SetAnimated(AValue: Boolean);
begin
  if FAnimated <> AValue then
  begin
    FAnimated := AValue;
    UpdateAnimationState();
    Invalidate();
  end;
end;

procedure TFtProgressBar.SetShowText(AValue: Boolean);
begin
  if FShowText <> AValue then
  begin
    FShowText := AValue;
    Invalidate();
  end;
end;

procedure TFtProgressBar.SetTextFormat(const AValue: string);
begin
  if FTextFormat <> AValue then
  begin
    FTextFormat := AValue;
    Invalidate();
  end;
end;

procedure TFtProgressBar.SetCornerRadius(AValue: Float64);
begin
  if Abs(FCornerRadius - AValue) > 1e-4 then
  begin
    FCornerRadius := AValue;
    Invalidate();
  end;
end;

function TFtProgressBar.GetElementType(): string;
begin
  Result := 'progressbar';
end;

procedure TFtProgressBar.Invalidate();
begin
  if not Visible then Exit;
  InvalidateRect(X - 2, Y - 2, Width + 4, Height + 4);
end;

procedure TFtProgressBar.Draw(Canvas: TFtCanvas);
var
  st: TFtWidgetStyle;
  rad, innerRad, bw, ratio: Float64;
  bgR, bgG, bgB, bgA: Float64;
  bdR, bdG, bdB, bdA: Float64;
  fillR, fillG, fillB: Float64;
  trackX, trackY, trackW, trackH: Float64;
  fillX, fillY, fillW, fillH: Float64;
  blockLen, cyclePos, pulsePhase, glowW, glowH, glowX, glowY: Float64;
  accent: TFtRgbColor;
  txt: string;
  fnt: TFtFont;
  nowTicks, cycleOffset: UInt64;
begin
  if not Visible then Exit;

  st := GetResolvedStyle();

  if FCornerRadius >= 0.0 then
    rad := FCornerRadius
  else if st.HasBorderRadius then
    rad := st.BorderRadius
  else
    rad := 5.0;

  accent := FtGetTheme().GetAccentColor();

  // Background
  if st.HasBgColor then
  begin
    bgR := st.BgColor.R; bgG := st.BgColor.G; bgB := st.BgColor.B; bgA := st.BgColor.A;
  end
  else if FtGetDarkMode() then
  begin
    bgR := 0.18; bgG := 0.20; bgB := 0.23; bgA := 1.0;
  end
  else
  begin
    bgR := 0.88; bgG := 0.90; bgB := 0.93; bgA := 1.0;
  end;

  // Border
  if st.HasBorderColor then
  begin
    bdR := st.BorderColor.R; bdG := st.BorderColor.G; bdB := st.BorderColor.B; bdA := st.BorderColor.A;
  end
  else if FtGetDarkMode() then
  begin
    bdR := 0.28; bdG := 0.31; bdB := 0.35; bdA := 1.0;
  end
  else
  begin
    bdR := 0.78; bdG := 0.80; bdB := 0.84; bdA := 1.0;
  end;

  // Fill Color
  if st.HasTextColor then
  begin
    fillR := st.TextColor.R; fillG := st.TextColor.G; fillB := st.TextColor.B;
  end
  else
  begin
    fillR := accent.R; fillG := accent.G; fillB := accent.B;
  end;

  bw := 1.0;
  if st.HasBorderWidth then bw := st.BorderWidth;

  // Draw Background Track
  Canvas.DrawRoundedRect(X, Y, Width, Height, rad, bgR, bgG, bgB, bgA);
  Canvas.DrawRoundedRectOutline(X, Y, Width, Height, rad, bw, bdR, bdG, bdB, bdA);

  trackX := X + 1.0;
  trackY := Y + 1.0;
  trackW := Width - 2.0;
  trackH := Height - 2.0;
  innerRad := Math.Max(2.0, rad - 1.0);

  if FAnimNowTicks > 0 then
    nowTicks := FAnimNowTicks
  else
    nowTicks := GetTickCount64();
  if (FAnimStartTicks = 0) or (nowTicks < FAnimStartTicks) then
    FAnimStartTicks := nowTicks;

  // Draw Fill
  if FIndeterminate then
  begin
    if (trackW >= 2.0) and (trackH >= 2.0) then
    begin
      cyclePos := Float64((nowTicks - FAnimStartTicks) mod PROGRESS_MARQUEE_CYCLE_MS) / Float64(PROGRESS_MARQUEE_CYCLE_MS);
      EnsureMarqueeImage(fillR, fillG, fillB, FOrientation);

      Canvas.PushClipRoundedRect(trackX, trackY, trackW, trackH, innerRad);
      try
        if FOrientation = ftoHorizontal then
        begin
          blockLen := Math.Max(48.0, trackW * 0.38);
          fillX := trackX - blockLen + cyclePos * (trackW + blockLen);
          Canvas.DrawImageScaled(fillX, trackY, blockLen, trackH, FMarqueeH, 1.0);
        end
        else
        begin
          blockLen := Math.Max(48.0, trackH * 0.38);
          fillY := (trackY + trackH) - cyclePos * (trackH + blockLen);
          Canvas.DrawImageScaled(trackX, fillY, trackW, blockLen, FMarqueeV, 1.0);
        end;
      finally
        Canvas.PopClipRoundedRect();
      end;
    end;
  end
  else
  begin
    if FMax > FMin then
      ratio := (FValue - FMin) / (FMax - FMin)
    else
      ratio := 0.0;

    if ratio > 0.001 then
    begin
      if FOrientation = ftoHorizontal then
      begin
        fillW := Math.Max(rad * 2.0, ratio * Width);
        if fillW > Width then fillW := Width;
        fillX := X + 1.0;
        fillY := Y + 1.0;
        fillW := fillW - 2.0;
        fillH := Height - 2.0;
      end
      else
      begin
        fillH := Math.Max(rad * 2.0, ratio * Height);
        if fillH > Height then fillH := Height;
        fillX := X + 1.0;
        fillY := (Y + Height) - fillH + 1.0;
        fillW := Width - 2.0;
        fillH := fillH - 2.0;
      end;

      if (fillW >= 1.0) and (fillH >= 1.0) then
      begin
        Canvas.DrawRoundedRect(fillX, fillY, fillW, fillH, innerRad, fillR, fillG, fillB, 1.0);

        // Windows Vista/7/10/11 running luminous glow pulse while in progress (0 < ratio < 1)
        if FAnimated and (ratio < 0.999) and (fillW >= 2.0) and (fillH >= 2.0) then
        begin
          cycleOffset := (nowTicks - FAnimStartTicks) mod PROGRESS_GLOW_CYCLE_MS;
          if cycleOffset < PROGRESS_GLOW_SWEEP_MS then
          begin
            pulsePhase := Float64(cycleOffset) / Float64(PROGRESS_GLOW_SWEEP_MS);
            EnsureGlowImage(FOrientation);
            Canvas.PushClipRoundedRect(fillX, fillY, fillW, fillH, innerRad);
            try
              if FOrientation = ftoHorizontal then
              begin
                glowW := Math.Max(48.0, Math.Min(120.0, Math.Max(fillW * 0.65, Width * 0.30)));
                glowX := (fillX - glowW) + pulsePhase * (fillW + glowW);
                Canvas.DrawImageScaled(glowX, fillY, glowW, fillH, FGlowH, 1.0);
              end
              else
              begin
                glowH := Math.Max(48.0, Math.Min(120.0, Math.Max(fillH * 0.65, Height * 0.30)));
                glowY := (fillY + fillH) - pulsePhase * (fillH + glowH);
                Canvas.DrawImageScaled(fillX, glowY, fillW, glowH, FGlowV, 1.0);
              end;
            finally
              Canvas.PopClipRoundedRect();
            end;
          end;
        end;
      end;
    end;
  end;

  // Draw Percentage Text
  if FShowText and not FIndeterminate and (FOrientation = ftoHorizontal) then
  begin
    if FMax > FMin then
      ratio := (FValue - FMin) / (FMax - FMin) * 100.0
    else
      ratio := 0.0;

    try
      txt := Format(FTextFormat, [ratio]);
    except
      txt := Format('%.0f%%', [ratio]);
    end;

    fnt := GetFont();
    // High contrast centered text
    if FtGetDarkMode() or (ratio > 52.0) then
      Canvas.DrawTextCentered(X, Y, Width, Height, txt, fnt, 1.0, 1.0, 1.0)
    else
      Canvas.DrawTextCentered(X, Y, Width, Height, txt, fnt, 0.2, 0.2, 0.2);
  end;
end;

end.
