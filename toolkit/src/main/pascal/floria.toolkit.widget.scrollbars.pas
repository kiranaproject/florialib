unit Floria.Toolkit.Widget.ScrollBars;


interface

uses
  SysUtils, Classes, Math, Floria.Canvas.CPU, Floria.Toolkit.Types, Floria.Toolkit.Canvas,
  Floria.Toolkit.Widget, Floria.Toolkit.Theme, Floria.Toolkit.CSS, Floria.Toolkit.Animation;

type
  TFtScrollBarMode = Floria.Toolkit.Types.TFtScrollBarMode;
  TFtOrientation   = Floria.Toolkit.Types.TFtOrientation;

const
  ftsbmNone           = Floria.Toolkit.Types.ftsbmNone;
  ftsbmHorizontalOnly = Floria.Toolkit.Types.ftsbmHorizontalOnly;
  ftsbmVerticalOnly   = Floria.Toolkit.Types.ftsbmVerticalOnly;
  ftsbmAutoBoth       = Floria.Toolkit.Types.ftsbmAutoBoth;

  ftoHorizontal = Floria.Toolkit.Types.ftoHorizontal;
  ftoVertical   = Floria.Toolkit.Types.ftoVertical;

type

  TFtScrollEvent = procedure(Sender: TObject; Value: Float64) of object;

  TFtScrollBar = class(TFtWidget)
  private
    FOrientation: TFtOrientation;
    FMin: Float64;
    FMax: Float64;
    FValue: Float64;
    FPageSize: Float64;
    FStep: Float64;
    FCornerRadius: Float64;
    FDragging: Boolean;
    FHovered: Boolean;
    FDragStartMouse: Float64;
    FDragStartValue: Float64;
    FOnScroll: TFtScrollEvent;

    FAutoHide: Boolean;
    FOverlay: Boolean;
    FFadeOpacity: Float64;
    FTargetOpacity: Float64;
    FHoverProgress: Float64;
    FTargetHoverProgress: Float64;
    FHoldUntilMs: UInt64;
    FLastAnimMs: UInt64;

    procedure SetOrientation(AValue: TFtOrientation);
    procedure SetMin(AValue: Float64);
    procedure SetMax(AValue: Float64);
    procedure SetValue(AValue: Float64);
    procedure SetPageSize(AValue: Float64);
    procedure SetCornerRadius(AValue: Float64);
    procedure SetAutoHide(AValue: Boolean);
    procedure SetOverlay(AValue: Boolean);

    function IsPointInThumb(PX, PY: Float64): Boolean;
    procedure NotifyScroll();
  public
    constructor Create(AParent: TFtWidget); reintroduce;
    constructor CreateWithOrientation(AParent: TFtWidget; AOrientation: TFtOrientation = ftoVertical);
    constructor CreateBoundsWithOrientation(AParent: TFtWidget; AX, AY, AW, AH: Int32; AOrientation: TFtOrientation = ftoVertical);
    destructor Destroy(); override;

    procedure SetVisible(AValue: Boolean); override;
    procedure Draw(Canvas: TFtCanvas); override;
    function GetCursor(): Int32; override;
    procedure MouseEnter(); override;
    procedure MouseLeave(); override;
    procedure MouseDown(AX, AY: Int32; AButton: Int32); override;
    procedure MouseMove(AX, AY: Int32); override;
    procedure MouseUp(AX, AY: Int32; AButton: Int32); override;

    function GetElementType(): string; override;
    function GetStatePseudoClass(): string; override;

    procedure GetThumbRect(out AX, AY, AW, AH: Float64);
    procedure SetRange(AMin, AMax, APageSize: Float64);
    procedure NotifyActivity();
    function StepAnimation(NowMs: UInt64; out ANextDelayMs: Int32): Boolean;

    property Orientation: TFtOrientation read FOrientation write SetOrientation;
    property Min: Float64 read FMin write SetMin;
    property Max: Float64 read FMax write SetMax;
    property Value: Float64 read FValue write SetValue;
    property PageSize: Float64 read FPageSize write SetPageSize;
    property Step: Float64 read FStep write FStep;
    property CornerRadius: Float64 read FCornerRadius write SetCornerRadius;
    property AutoHide: Boolean read FAutoHide write SetAutoHide;
    property Overlay: Boolean read FOverlay write SetOverlay;
    property FadeOpacity: Float64 read FFadeOpacity;
    property HoverProgress: Float64 read FHoverProgress;
    property Dragging: Boolean read FDragging;
    property Hovered: Boolean read FHovered;
    property OnScroll: TFtScrollEvent read FOnScroll write FOnScroll;
  end;

implementation

const
  SCROLLBAR_HOLD_MS         = 1000;
  SCROLLBAR_FADE_IN_MS      = 120;
  SCROLLBAR_FADE_OUT_MS     = 280;
  SCROLLBAR_HOVER_MS        = 140;
  SCROLLBAR_THIN_THICKNESS  = 3.5;
  SCROLLBAR_THICK_THICKNESS = 8.0;

function ScrollBarAnimTick(AWidget: Pointer; NowMs: UInt64; out ANextDelayMs: Int32): Boolean;
begin
  if Assigned(AWidget) and (TObject(AWidget) is TFtScrollBar) then
    Result := TFtScrollBar(AWidget).StepAnimation(NowMs, ANextDelayMs)
  else
  begin
    ANextDelayMs := -1;
    Result := False;
  end;
end;

{ TFtScrollBar }

constructor TFtScrollBar.Create(AParent: TFtWidget);
begin
  CreateWithOrientation(AParent, ftoVertical);
end;

constructor TFtScrollBar.CreateWithOrientation(AParent: TFtWidget; AOrientation: TFtOrientation);
begin
  inherited Create(AParent);
  FFocusable := False;
  FOrientation := AOrientation;
  FMin := 0.0;
  FMax := 100.0;
  FValue := 0.0;
  FPageSize := 20.0;
  FStep := 10.0;
  FCornerRadius := -1.0;
  FDragging := False;
  FHovered := False;
  FDragStartMouse := 0.0;
  FDragStartValue := 0.0;
  FOnScroll := nil;

  FAutoHide := True;
  FOverlay := True;
  FFadeOpacity := 1.0;
  FTargetOpacity := 1.0;
  FHoverProgress := 0.0;
  FTargetHoverProgress := 0.0;
  FHoldUntilMs := GetTickCount64() + SCROLLBAR_HOLD_MS;
  FLastAnimMs := 0;

  if FOrientation = ftoVertical then
  begin
    Width := 10;
    Height := 100;
  end
  else
  begin
    Width := 100;
    Height := 10;
  end;
end;

constructor TFtScrollBar.CreateBoundsWithOrientation(AParent: TFtWidget; AX, AY, AW, AH: Int32; AOrientation: TFtOrientation);
begin
  CreateWithOrientation(AParent, AOrientation);
  SetBounds(AX, AY, AW, AH);
end;

destructor TFtScrollBar.Destroy();
begin
  FtGetAnimator().UnregisterTimedTick(Self);
  inherited Destroy();
end;

procedure TFtScrollBar.SetVisible(AValue: Boolean);
var
  wasVisible: Boolean;
begin
  wasVisible := Visible;
  inherited SetVisible(AValue);
  if wasVisible <> AValue then
  begin
    if not AValue then
    begin
      FHovered := False;
      FDragging := False;
      FFadeOpacity := 0.0;
      FTargetOpacity := 0.0;
      FHoverProgress := 0.0;
      FTargetHoverProgress := 0.0;
      FLastAnimMs := 0;
      FtGetAnimator().UnregisterTimedTick(Self);
    end
    else
    begin
      FFadeOpacity := 1.0;
      FTargetOpacity := 1.0;
      FHoverProgress := 0.0;
      FTargetHoverProgress := 0.0;
      NotifyActivity();
    end;
  end;
end;

procedure TFtScrollBar.SetAutoHide(AValue: Boolean);
begin
  if FAutoHide <> AValue then
  begin
    FAutoHide := AValue;
    if not FAutoHide then
    begin
      FFadeOpacity := 1.0;
      FTargetOpacity := 1.0;
      Invalidate();
    end
    else
      NotifyActivity();
  end;
end;

procedure TFtScrollBar.SetOverlay(AValue: Boolean);
begin
  if FOverlay <> AValue then
  begin
    FOverlay := AValue;
    if Assigned(Parent) then
      Parent.UpdateLayout();
    Invalidate();
  end;
end;

procedure TFtScrollBar.NotifyActivity();
begin
  if not Visible then Exit;
  FHoldUntilMs := GetTickCount64() + SCROLLBAR_HOLD_MS;
  FTargetOpacity := 1.0;
  if FAutoHide or (FFadeOpacity < 0.999) or (Abs(FHoverProgress - FTargetHoverProgress) > 1e-4) then
  begin
    if FFadeOpacity < 0.999 then
      FLastAnimMs := 0;
    FtGetAnimator().RegisterTimedTick(Self, @ScrollBarAnimTick);
  end;
end;

function TFtScrollBar.StepAnimation(NowMs: UInt64; out ANextDelayMs: Int32): Boolean;
var
  dtMs, prevFade, prevHover, deltaStep: Float64;
  changed: Boolean;
begin
  if FLastAnimMs = 0 then
    dtMs := 16.0
  else if NowMs > FLastAnimMs then
    dtMs := Math.Min(100.0, Float64(NowMs - FLastAnimMs))
  else
    dtMs := 0.0;
  FLastAnimMs := NowMs;

  prevFade := FFadeOpacity;
  prevHover := FHoverProgress;

  if FHovered or FDragging then
    FTargetHoverProgress := 1.0
  else
    FTargetHoverProgress := 0.0;

  if (not FAutoHide) or FHovered or FDragging or (NowMs < FHoldUntilMs) then
    FTargetOpacity := 1.0
  else
    FTargetOpacity := 0.0;

  if dtMs > 0.0 then
  begin
    if FHoverProgress < FTargetHoverProgress then
    begin
      deltaStep := dtMs / SCROLLBAR_HOVER_MS;
      FHoverProgress := Math.Min(FTargetHoverProgress, FHoverProgress + deltaStep);
    end
    else if FHoverProgress > FTargetHoverProgress then
    begin
      deltaStep := dtMs / SCROLLBAR_HOVER_MS;
      FHoverProgress := Math.Max(FTargetHoverProgress, FHoverProgress - deltaStep);
    end;

    if FFadeOpacity < FTargetOpacity then
    begin
      deltaStep := dtMs / SCROLLBAR_FADE_IN_MS;
      FFadeOpacity := Math.Min(FTargetOpacity, FFadeOpacity + deltaStep);
    end
    else if FFadeOpacity > FTargetOpacity then
    begin
      deltaStep := dtMs / SCROLLBAR_FADE_OUT_MS;
      FFadeOpacity := Math.Max(FTargetOpacity, FFadeOpacity - deltaStep);
    end;
  end;

  changed := (Abs(FFadeOpacity - prevFade) > 1e-4) or (Abs(FHoverProgress - prevHover) > 1e-4);
  if changed then
    Invalidate();

  if (Abs(FFadeOpacity - FTargetOpacity) > 1e-4) or (Abs(FHoverProgress - FTargetHoverProgress) > 1e-4) then
  begin
    ANextDelayMs := 0;
    Result := True;
  end
  else if FAutoHide and (FTargetOpacity >= 0.999) and (not FHovered) and (not FDragging) then
  begin
    FLastAnimMs := 0;
    if NowMs < FHoldUntilMs then
      ANextDelayMs := Int32(Math.Min(Int64(FHoldUntilMs - NowMs), 60000))
    else
      ANextDelayMs := 0;
    Result := False;
  end
  else
  begin
    FLastAnimMs := 0;
    ANextDelayMs := -1;
    Result := False;
  end;
end;

procedure TFtScrollBar.SetOrientation(AValue: TFtOrientation);
begin
  if FOrientation <> AValue then
  begin
    FOrientation := AValue;
    Invalidate();
  end;
end;

procedure TFtScrollBar.SetMin(AValue: Float64);
begin
  if Abs(FMin - AValue) > 1e-6 then
  begin
    FMin := AValue;
    if FMax < FMin then FMax := FMin;
    SetValue(FValue);
    Invalidate();
  end;
end;

procedure TFtScrollBar.SetMax(AValue: Float64);
begin
  if Abs(FMax - AValue) > 1e-6 then
  begin
    FMax := AValue;
    if FMin > FMax then FMin := FMax;
    SetValue(FValue);
    Invalidate();
  end;
end;

procedure TFtScrollBar.SetValue(AValue: Float64);
var
  clamped: Float64;
begin
  clamped := AValue;
  if clamped < FMin then clamped := FMin;
  if clamped > FMax then clamped := FMax;

  if Abs(FValue - clamped) > 1e-6 then
  begin
    FValue := clamped;
    NotifyActivity();
    Invalidate();
    NotifyScroll();
  end;
end;

procedure TFtScrollBar.SetPageSize(AValue: Float64);
begin
  if Abs(FPageSize - AValue) > 1e-6 then
  begin
    FPageSize := Math.Max(0.0, AValue);
    Invalidate();
  end;
end;

procedure TFtScrollBar.SetCornerRadius(AValue: Float64);
begin
  if Abs(FCornerRadius - AValue) > 1e-6 then
  begin
    FCornerRadius := AValue;
    Invalidate();
  end;
end;

procedure TFtScrollBar.SetRange(AMin, AMax, APageSize: Float64);
var
  newMax, newPage: Float64;
  changed: Boolean;
begin
  if AMax < AMin then
    newMax := AMin
  else
    newMax := AMax;
  newPage := Math.Max(0.0, APageSize);

  changed := (Abs(FMin - AMin) > 1e-6) or
             (Abs(FMax - newMax) > 1e-6) or
             (Abs(FPageSize - newPage) > 1e-6);

  if not changed then Exit;

  FMin := AMin;
  FMax := newMax;
  FPageSize := newPage;
  SetValue(FValue);
  Invalidate();
end;

procedure TFtScrollBar.GetThumbRect(out AX, AY, AW, AH: Float64);
var
  trackLength, rangeVal, thumbLength, travel, normVal: Float64;
  easeHover, maxThick, visThick: Float64;
begin
  rangeVal := FMax - FMin;
  easeHover := FHoverProgress * (2.0 - FHoverProgress);

  if FOrientation = ftoVertical then
  begin
    trackLength := Height;
    if (rangeVal <= 0.0) or (FPageSize <= 0.0) then
      thumbLength := trackLength
    else
      thumbLength := Math.Max(16.0, trackLength * (FPageSize / (rangeVal + FPageSize)));

    if thumbLength > trackLength then
      thumbLength := trackLength;

    travel := trackLength - thumbLength;
    if (rangeVal > 0.0) and (travel > 0.0) then
    begin
      normVal := (FValue - FMin) / rangeVal;
      if normVal < 0.0 then normVal := 0.0;
      if normVal > 1.0 then normVal := 1.0;
      AY := Y + (normVal * travel);
    end
    else
      AY := Y;

    maxThick := Math.Min(SCROLLBAR_THICK_THICKNESS, Math.Max(2.0, Width - 2.0));
    visThick := Math.Min(maxThick, SCROLLBAR_THIN_THICKNESS + (maxThick - SCROLLBAR_THIN_THICKNESS) * easeHover);
    AX := X + Width - 1.0 - visThick;
    AW := visThick;
    AH := thumbLength;
  end
  else
  begin
    trackLength := Width;
    if (rangeVal <= 0.0) or (FPageSize <= 0.0) then
      thumbLength := trackLength
    else
      thumbLength := Math.Max(16.0, trackLength * (FPageSize / (rangeVal + FPageSize)));

    if thumbLength > trackLength then
      thumbLength := trackLength;

    travel := trackLength - thumbLength;
    if (rangeVal > 0.0) and (travel > 0.0) then
    begin
      normVal := (FValue - FMin) / rangeVal;
      if normVal < 0.0 then normVal := 0.0;
      if normVal > 1.0 then normVal := 1.0;
      AX := X + (normVal * travel);
    end
    else
      AX := X;

    maxThick := Math.Min(SCROLLBAR_THICK_THICKNESS, Math.Max(2.0, Height - 2.0));
    visThick := Math.Min(maxThick, SCROLLBAR_THIN_THICKNESS + (maxThick - SCROLLBAR_THIN_THICKNESS) * easeHover);
    AY := Y + Height - 1.0 - visThick;
    AW := thumbLength;
    AH := visThick;
  end;
end;

function TFtScrollBar.IsPointInThumb(PX, PY: Float64): Boolean;
var
  tx, ty, tw, th: Float64;
begin
  GetThumbRect(tx, ty, tw, th);
  if FOrientation = ftoVertical then
    Result := (PX >= X) and (PX <= X + Width) and (PY >= ty) and (PY <= ty + th)
  else
    Result := (PY >= Y) and (PY <= Y + Height) and (PX >= tx) and (PX <= tx + tw);
end;

procedure TFtScrollBar.NotifyScroll();
begin
  if Assigned(FOnScroll) then
    FOnScroll(Self, FValue);
end;

function TFtScrollBar.GetElementType(): string;
begin
  Result := 'scrollbar';
end;

function TFtScrollBar.GetStatePseudoClass(): string;
begin
  if not FEnabled then
    Result := ':disabled'
  else if FDragging then
    Result := ':active'
  else if FHovered then
    Result := ':hover'
  else
    Result := '';
end;

function TFtScrollBar.GetCursor(): Int32;
begin
  Result := 0; { Arrow pointer }
end;

procedure TFtScrollBar.MouseEnter();
begin
  inherited MouseEnter();
  FHovered := True;
  FTargetHoverProgress := 1.0;
  FTargetOpacity := 1.0;
  FHoldUntilMs := GetTickCount64() + SCROLLBAR_HOLD_MS;
  FLastAnimMs := 0;
  FtGetAnimator().RegisterTimedTick(Self, @ScrollBarAnimTick);
  InvalidateStyle();
  Invalidate();
end;

procedure TFtScrollBar.MouseLeave();
begin
  inherited MouseLeave();
  FHovered := False;
  if not FDragging then
  begin
    FTargetHoverProgress := 0.0;
    FHoldUntilMs := GetTickCount64() + SCROLLBAR_HOLD_MS;
    FLastAnimMs := 0;
    FtGetAnimator().RegisterTimedTick(Self, @ScrollBarAnimTick);
  end;
  InvalidateStyle();
  Invalidate();
end;

procedure TFtScrollBar.MouseDown(AX, AY: Int32; AButton: Int32);
var
  tx, ty, tw, th: Float64;
begin
  { Consume button 1/3/4/5 so scrollbar clicks and wheel events do not bubble
    to parent containers (e.g. starting text selection in TFtTextArea). }
  if AButton in [6, 7] then
  begin
    inherited MouseDown(AX, AY, AButton);
    Exit;
  end;

  // Mouse wheel
  if AButton = 4 then
  begin
    NotifyActivity();
    SetValue(FValue - FStep);
    Exit;
  end;
  if AButton = 5 then
  begin
    NotifyActivity();
    SetValue(FValue + FStep);
    Exit;
  end;

  if AButton = 1 then
  begin
    NotifyActivity();
    GetThumbRect(tx, ty, tw, th);
    if IsPointInThumb(AX, AY) then
    begin
      FDragging := True;
      FTargetHoverProgress := 1.0;
      FTargetOpacity := 1.0;
      FtGetAnimator().RegisterTimedTick(Self, @ScrollBarAnimTick);
      if FOrientation = ftoVertical then
        FDragStartMouse := AY
      else
        FDragStartMouse := AX;
      FDragStartValue := FValue;
      InvalidateStyle();
      Invalidate();
    end
    else
    begin
      // Clicked on track: page up/left or page down/right
      if FOrientation = ftoVertical then
      begin
        if AY < ty then
          SetValue(FValue - FPageSize)
        else
          SetValue(FValue + FPageSize);
      end
      else
      begin
        if AX < tx then
          SetValue(FValue - FPageSize)
        else
          SetValue(FValue + FPageSize);
      end;
    end;
  end;
end;

procedure TFtScrollBar.MouseMove(AX, AY: Int32);
var
  tx, ty, tw, th: Float64;
  delta, travel, rangeVal, newVal: Float64;
begin
  inherited MouseMove(AX, AY);
  NotifyActivity();

  if FDragging then
  begin
    GetThumbRect(tx, ty, tw, th);
    rangeVal := FMax - FMin;
    if FOrientation = ftoVertical then
    begin
      travel := Height - th;
      delta := AY - FDragStartMouse;
    end
    else
    begin
      travel := Width - tw;
      delta := AX - FDragStartMouse;
    end;

    if (travel > 0.0) and (rangeVal > 0.0) then
    begin
      newVal := FDragStartValue + (delta / travel) * rangeVal;
      SetValue(newVal);
    end;
  end;
end;

procedure TFtScrollBar.MouseUp(AX, AY: Int32; AButton: Int32);
begin
  inherited MouseUp(AX, AY, AButton);
  if AButton = 1 then
  begin
    FDragging := False;
    if not FHovered then
      FTargetHoverProgress := 0.0;
    NotifyActivity();
    InvalidateStyle();
    Invalidate();
  end;
end;

procedure TFtScrollBar.Draw(Canvas: TFtCanvas);
var
  curTheme: TFtTheme;
  tx, ty, tw, th: Float64;
  st: TFtWidgetStyle;
  trackRad, thumbRad, easeFade, easeHover, hoverAlphaBoost: Float64;
  trackR, trackG, trackB, trackA, effTrackA: Float64;
  thumbR, thumbG, thumbB, thumbA, effThumbA: Float64;
begin
  if not Visible then Exit;

  if FAutoHide then
    easeFade := FFadeOpacity * FFadeOpacity * (3.0 - 2.0 * FFadeOpacity)
  else
    easeFade := 1.0;

  if easeFade <= 0.005 then Exit;

  easeHover := FHoverProgress * (2.0 - FHoverProgress);
  st := GetResolvedStyle();
  GetThumbRect(tx, ty, tw, th);

  if st.HasBgColor or st.HasTextColor or st.HasBorderRadius then
  begin
    trackRad := Math.Min(Width, Height) * 0.5;
    thumbRad := Math.Min(tw, th) * 0.5;
    if st.HasBorderRadius and (st.BorderRadius < thumbRad) then
      thumbRad := st.BorderRadius
    else if (FCornerRadius >= 0.0) and (FCornerRadius < thumbRad) then
      thumbRad := FCornerRadius;

    if st.HasBgColor then
    begin
      trackR := st.BgColor.R; trackG := st.BgColor.G; trackB := st.BgColor.B; trackA := st.BgColor.A;
    end
    else
    begin
      trackR := 0.50; trackG := 0.54; trackB := 0.60; trackA := 0.12;
    end;

    if st.HasTextColor then
    begin
      thumbR := st.TextColor.R; thumbG := st.TextColor.G; thumbB := st.TextColor.B; thumbA := st.TextColor.A;
    end
    else
    begin
      thumbR := 0.50; thumbG := 0.54; thumbB := 0.60; thumbA := 0.45;
    end;

    if FAutoHide then
      effTrackA := trackA * 0.50 * easeHover * easeFade
    else
      effTrackA := trackA;

    if FDragging then
      hoverAlphaBoost := 1.0
    else
      hoverAlphaBoost := 0.78 + (0.22 * easeHover);
    effThumbA := EnsureRange(thumbA * hoverAlphaBoost * easeFade, 0.0, 1.0);

    if effTrackA > 0.005 then
      Canvas.DrawRoundedRect(X, Y, Width, Height, trackRad, trackR, trackG, trackB, effTrackA);
    if effThumbA > 0.005 then
      Canvas.DrawRoundedRect(tx, ty, tw, th, thumbRad, thumbR, thumbG, thumbB, effThumbA);
  end
  else
  begin
    curTheme := FtGetTheme();
    Canvas.PushAlpha(easeFade);
    try
      curTheme.DrawScrollBar(Canvas, X, Y, Width, Height, FOrientation, tx, ty, tw, th, FHovered, FDragging, FCornerRadius);
    finally
      Canvas.PopAlpha();
    end;
  end;

  inherited Draw(Canvas);
end;

end.
