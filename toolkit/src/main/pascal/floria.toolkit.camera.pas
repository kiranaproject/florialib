unit Floria.Toolkit.Camera;

// Floria.Toolkit.Camera
// =========
// Pure 2D affine camera math helper for creative and document viewports.
// Provides bidirectional World <-> Screen coordinate transformations,
// cursor-pivot anchored exponential zoom, panning, and view fitting.


interface

uses
  SysUtils, Math;

type
  { 2D Camera for infinite or bounded viewports }
  TFtCamera2D = class
    PanX: Float64;       { Horizontal pan offset in screen coordinates }
    PanY: Float64;       { Vertical pan offset in screen coordinates }
    Zoom: Float64;       { Zoom scale factor (1.0 = 100%) }
    MinZoom: Float64;    { Minimum zoom threshold (e.g. 0.02 = 2%) }
    MaxZoom: Float64;    { Maximum zoom threshold (e.g. 64.0 = 6400%) }
    Rotation: Float64;   { Viewport rotation in degrees (default 0.0) }

    procedure Init(AMinZoom: Float64 = 0.02; AMaxZoom: Float64 = 64.0);
    procedure Reset();
    procedure WorldToScreen(AWldX, AWldY: Float64; out AScrX, AScrY: Float64);
    procedure ScreenToWorld(AScrX, AScrY: Float64; out AWldX, AWldY: Float64);
    procedure ZoomAt(AScreenPivotX, AScreenPivotY: Float64; ADeltaFactor: Float64);
    procedure SetZoomAt(AScreenPivotX, AScreenPivotY: Float64; ANewZoom: Float64);
    procedure PanBy(ADeltaScrX, ADeltaScrY: Float64);
    procedure FitRect(AWldX, AWldY, AWldW, AWldH: Float64; AViewW, AViewH: Float64; AMargin: Float64 = 30.0);
  end;

function FtCameraCreate(AMinZoom: Float64 = 0.02; AMaxZoom: Float64 = 64.0): TFtCamera2D;

implementation

function FtCameraCreate(AMinZoom: Float64; AMaxZoom: Float64): TFtCamera2D;
begin
  Result := TFtCamera2D.Create();
  Result.Init(AMinZoom, AMaxZoom);
end;

procedure TFtCamera2D.Init(AMinZoom: Float64; AMaxZoom: Float64);
begin
  PanX := 0.0;
  PanY := 0.0;
  Zoom := 1.0;
  MinZoom := AMinZoom;
  MaxZoom := AMaxZoom;
  Rotation := 0.0;
end;

procedure TFtCamera2D.Reset();
begin
  PanX := 0.0;
  PanY := 0.0;
  Zoom := 1.0;
  Rotation := 0.0;
end;

procedure TFtCamera2D.WorldToScreen(AWldX, AWldY: Float64; out AScrX, AScrY: Float64);
var
  rad, cosA, sinA: Float64;
  rx, ry: Float64;
begin
  if Abs(Rotation) > 0.0001 then
  begin
    rad := DegToRad(Rotation);
    cosA := Cos(rad);
    sinA := Sin(rad);
    rx := AWldX * cosA - AWldY * sinA;
    ry := AWldX * sinA + AWldY * cosA;
    AScrX := rx * Zoom + PanX;
    AScrY := ry * Zoom + PanY;
  end
  else
  begin
    AScrX := AWldX * Zoom + PanX;
    AScrY := AWldY * Zoom + PanY;
  end;
end;

procedure TFtCamera2D.ScreenToWorld(AScrX, AScrY: Float64; out AWldX, AWldY: Float64);
var
  effZoom: Float64;
  dx, dy: Float64;
  rad, cosA, sinA: Float64;
begin
  effZoom := Zoom;
  if effZoom < 0.00001 then effZoom := 0.00001;

  dx := (AScrX - PanX) / effZoom;
  dy := (AScrY - PanY) / effZoom;

  if Abs(Rotation) > 0.0001 then
  begin
    rad := DegToRad(-Rotation);
    cosA := Cos(rad);
    sinA := Sin(rad);
    AWldX := dx * cosA - dy * sinA;
    AWldY := dx * sinA + dy * cosA;
  end
  else
  begin
    AWldX := dx;
    AWldY := dy;
  end;
end;

procedure TFtCamera2D.ZoomAt(AScreenPivotX, AScreenPivotY: Float64; ADeltaFactor: Float64);
begin
  SetZoomAt(AScreenPivotX, AScreenPivotY, Zoom * ADeltaFactor);
end;

procedure TFtCamera2D.SetZoomAt(AScreenPivotX, AScreenPivotY: Float64; ANewZoom: Float64);
var
  clampedZoom: Float64;
  wPivotX, wPivotY: Float64;
begin
  clampedZoom := EnsureRange(ANewZoom, MinZoom, MaxZoom);
  if Abs(clampedZoom - Zoom) < 0.000001 then Exit;

  // 1. Convert pivot screen point to world coordinates using current transform
  ScreenToWorld(AScreenPivotX, AScreenPivotY, wPivotX, wPivotY);

  // 2. Apply new zoom
  Zoom := clampedZoom;

  // 3. Adjust Pan so that wPivot still projects to AScreenPivotX, AScreenPivotY
  // When Rotation is 0: AScreenPivotX = wPivotX * Zoom + PanX  =>  PanX = AScreenPivotX - wPivotX * Zoom
  if Abs(Rotation) <= 0.0001 then
  begin
    PanX := AScreenPivotX - (wPivotX * Zoom);
    PanY := AScreenPivotY - (wPivotY * Zoom);
  end
  else
  begin
    // For rotated views:
    PanX := 0.0;
    PanY := 0.0;
    WorldToScreen(wPivotX, wPivotY, PanX, PanY);
    PanX := AScreenPivotX - PanX;
    PanY := AScreenPivotY - PanY;
  end;
end;

procedure TFtCamera2D.PanBy(ADeltaScrX, ADeltaScrY: Float64);
begin
  PanX := PanX + ADeltaScrX;
  PanY := PanY + ADeltaScrY;
end;

procedure TFtCamera2D.FitRect(AWldX, AWldY, AWldW, AWldH: Float64; AViewW, AViewH: Float64; AMargin: Float64);
var
  availW, availH: Float64;
  scaleX, scaleY, newZoom: Float64;
  centerWldX, centerWldY: Float64;
begin
  if (AWldW <= 0) or (AWldH <= 0) or (AViewW <= 0) or (AViewH <= 0) then Exit;

  availW := AViewW - (AMargin * 2.0);
  availH := AViewH - (AMargin * 2.0);
  if availW < 10.0 then availW := 10.0;
  if availH < 10.0 then availH := 10.0;

  scaleX := availW / AWldW;
  scaleY := availH / AWldH;
  newZoom := EnsureRange(Min(scaleX, scaleY), MinZoom, MaxZoom);

  Zoom := newZoom;
  Rotation := 0.0;

  centerWldX := AWldX + (AWldW * 0.5);
  centerWldY := AWldY + (AWldH * 0.5);

  PanX := (AViewW * 0.5) - (centerWldX * Zoom);
  PanY := (AViewH * 0.5) - (centerWldY * Zoom);
end;

end.
