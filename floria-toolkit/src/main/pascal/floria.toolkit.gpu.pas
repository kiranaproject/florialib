{ ************************************************************************** }
{                                                                          }
{   Floria Toolkit — Object Pascal GPU Acceleration & Tessellator          }
{                                                                          }
{   Copyright (c) 2026 Dio Affriza                                         }
{   SPDX-License-Identifier: MPL-2.0                                       }
{                                                                          }
{ ************************************************************************** }

unit Floria.Toolkit.GPU;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math,
  Floria.Blend,
  Floria.ColorSpace,
  Floria.Geometry,
  Floria.Path.Ops,
  Floria.DisplayList,
  Floria.DisplayList.Clip,
  Floria.GL,
  Floria.GPU.Context,
  Floria.GPU.Batch,
  Floria.GPU.Tessellator,
  Floria.GPU.Shaders,
  Floria.GPU.Renderer;

type
  PFloriaTessMesh = ^TFloriaTessMesh;

  TFtPoint2D = record
    X, Y: Single;
  end;
  PFtPoint2D = ^TFtPoint2D;

  TFtBatchStats = record
    DrawCalls  : Cardinal;
    VertexCount: Cardinal;
  end;
  PFtBatchStats = ^TFtBatchStats;

  { TFtTessMesh — Geometry mesh holding tessellated vertices and indices }
  TFtTessMesh = class
  private
    FMesh: TFloriaTessMesh;
    function  GetVertexCount: Integer;
    function  GetIndexCount: Integer;
    function  GetNativeMesh: PFloriaTessMesh;
  public
    constructor Create();
    destructor Destroy(); override;

    procedure Clear();

    property NativeMesh: PFloriaTessMesh read GetNativeMesh;
    property VertexCount: Integer read GetVertexCount;
    property IndexCount: Integer read GetIndexCount;
  end;

  { TFtRenderBatch — 2D quad/mesh batch emitter }
  TFtRenderBatch = class
  private
    FBatch: TFloriaRenderBatch;
    FOwnsBatch: Boolean;
  public
    constructor Create();
    constructor Wrap(ABatch: TFloriaRenderBatch; AOwnsBatch: Boolean = False);
    destructor Destroy(); override;

    procedure Clear();
    function  GetStats(): TFtBatchStats;

    procedure EmitRect(AX, AY, AW, AH: Single; AColor: Cardinal; ABlendMode: Integer = 0);
    procedure EmitTexturedRect(AX, AY, AW, AH, AU0, AV0, AU1, AV1: Single;
                               ATexID: Cardinal; AOpacity: Single = 1.0; ABlendMode: Integer = 0);
    procedure EmitRoundedRect(AX, AY, AW, AH, ARadius: Single;
                              AFillColor, ABorderColor: Cardinal;
                              ABorderWidth: Single = 0.0; ABlendMode: Integer = 0);
    procedure EmitBoxShadow(AX, AY, AW, AH, ARadius, AOffsetX, AOffsetY,
                            ABlurRadius, ASpread: Single;
                            AShadowColor: Cardinal; ABlendMode: Integer = 0);
    procedure EmitLinearGradient(AX, AY, AW, AH: Single;
                                 AColorStart, AColorEnd: Cardinal;
                                 AAngleDeg: Single = 0.0; ABlendMode: Integer = 0);
    procedure EmitPathMesh(AMesh: TFtTessMesh; AColor: Cardinal; ABlendMode: Integer = 0);

    property NativeBatch: TFloriaRenderBatch read FBatch;
  end;

  { TFtGPUTessellator — GPU path/curve tessellator }
  TFtGPUTessellator = class
  private
    FTess: TFloriaGPUTessellator;
    FOwnsTess: Boolean;
  public
    constructor Create();
    constructor Wrap(ATess: TFloriaGPUTessellator; AOwnsTess: Boolean = False);
    destructor Destroy(); override;

    procedure StrokePolyline(AMesh: TFtTessMesh; const APoints: array of TFtPoint2D;
                             AClosed: Boolean = False; AStrokeWidth: Single = 1.0;
                             AJoinStyle: Integer = 0; ACapStyle: Integer = 0;
                             AMiterLimit: Single = 4.0; AAntiAliasFringe: Boolean = True);
    procedure StrokeBezier(AMesh: TFtTessMesh;
                           AP0, AP1, AP2, AP3: TFtPoint2D;
                           AStrokeWidth: Single = 1.0;
                           AJoinStyle: Integer = 0; ACapStyle: Integer = 0;
                           AMiterLimit: Single = 4.0; AAntiAliasFringe: Boolean = True);
    procedure FillPolygon(AMesh: TFtTessMesh; const APoints: array of TFtPoint2D;
                          AAntiAliasFringe: Boolean = True);

    property NativeTessellator: TFloriaGPUTessellator read FTess;
  end;

  { TFtGPURenderer — Hardware accelerated GPU renderer }
  TFtGPURenderer = class
  private
    FRenderer: TFloriaGPURenderer;
    FBatch: TFtRenderBatch;
    FTessellator: TFtGPUTessellator;

    function  GetBatch: TFtRenderBatch;
    function  GetTessellator: TFtGPUTessellator;
  public
    constructor Create();
    destructor Destroy(); override;

    procedure BeginFrame(AViewportW, AViewportH: Integer);
    procedure EndFrame();

    property Batch: TFtRenderBatch read GetBatch;
    property Tessellator: TFtGPUTessellator read GetTessellator;
    property NativeRenderer: TFloriaGPURenderer read FRenderer;
  end;

function FtPoint2D(AX, AY: Single): TFtPoint2D; inline;
function FtGpuIsAvailable(): Boolean;
function ARGBToBgraPixel(AColor: Cardinal): TBgraPixel; inline;
function MapBlendMode(AMode: Integer): TFloriaBlendMode; inline;
function MapJoinStyle(AJoin: Integer): TFloriaPathJoinType; inline;
function MapCapStyle(ACap: Integer): TFloriaPathEndType; inline;

implementation

function FtPoint2D(AX, AY: Single): TFtPoint2D;
begin
  Result.X := AX;
  Result.Y := AY;
end;

function FtGpuIsAvailable(): Boolean;
begin
  Result := FloriaGPUIsBackendAvailable(gbeEGL);
end;

function ARGBToBgraPixel(AColor: Cardinal): TBgraPixel; inline;
begin
  Result.A := Byte((AColor shr 24) and $FF);
  Result.R := Byte((AColor shr 16) and $FF);
  Result.G := Byte((AColor shr 8) and $FF);
  Result.B := Byte(AColor and $FF);
end;

function MapBlendMode(AMode: Integer): TFloriaBlendMode; inline;
begin
  case AMode of
    1: Result := fbmPlus;
    2: Result := fbmMultiply;
    3: Result := fbmScreen;
    4: Result := fbmSrc;
    else Result := fbmSrcOver;
  end;
end;

function MapJoinStyle(AJoin: Integer): TFloriaPathJoinType; inline;
begin
  case AJoin of
    1: Result := fpjtRound;
    2: Result := fpjtBevel;
    else Result := fpjtMiter;
  end;
end;

function MapCapStyle(ACap: Integer): TFloriaPathEndType; inline;
begin
  case ACap of
    1: Result := fpetRound;
    2: Result := fpetSquare;
    else Result := fpetButt;
  end;
end;

{ TFtTessMesh }

constructor TFtTessMesh.Create();
begin
  inherited Create();
  FMesh.Clear();
end;

destructor TFtTessMesh.Destroy();
begin
  SetLength(FMesh.Vertices, 0);
  SetLength(FMesh.Indices, 0);
  inherited Destroy();
end;

function TFtTessMesh.GetNativeMesh: PFloriaTessMesh;
begin
  Result := @FMesh;
end;

function TFtTessMesh.GetVertexCount: Integer;
begin
  Result := FMesh.VertexCount;
end;

function TFtTessMesh.GetIndexCount: Integer;
begin
  Result := FMesh.IndexCount;
end;

procedure TFtTessMesh.Clear();
begin
  FMesh.Clear();
end;

{ TFtRenderBatch }

constructor TFtRenderBatch.Create();
begin
  inherited Create();
  FBatch := TFloriaRenderBatch.Create();
  FOwnsBatch := True;
end;

constructor TFtRenderBatch.Wrap(ABatch: TFloriaRenderBatch; AOwnsBatch: Boolean);
begin
  inherited Create();
  FBatch := ABatch;
  FOwnsBatch := AOwnsBatch;
end;

destructor TFtRenderBatch.Destroy();
begin
  if FOwnsBatch and Assigned(FBatch) then
    FBatch.Free();
  inherited Destroy();
end;

procedure TFtRenderBatch.Clear();
begin
  if Assigned(FBatch) then
    FBatch.Clear();
end;

function TFtRenderBatch.GetStats(): TFtBatchStats;
begin
  Result.DrawCalls := 0;
  Result.VertexCount := 0;
  if Assigned(FBatch) then
  begin
    Result.DrawCalls := FBatch.DrawCallCount;
    Result.VertexCount := FBatch.VertexCount;
  end;
end;

procedure TFtRenderBatch.EmitRect(AX, AY, AW, AH: Single; AColor: Cardinal; ABlendMode: Integer);
begin
  if Assigned(FBatch) then
    FBatch.EmitSolidRect(RectD(AX, AY, AX + AW, AY + AH),
                         ARGBToBgraPixel(AColor),
                         MapBlendMode(ABlendMode));
end;

procedure TFtRenderBatch.EmitTexturedRect(AX, AY, AW, AH, AU0, AV0, AU1, AV1: Single;
  ATexID: Cardinal; AOpacity: Single; ABlendMode: Integer);
begin
  if Assigned(FBatch) then
    FBatch.EmitTexturedRect(RectD(AX, AY, AX + AW, AY + AH),
                            RectD(AU0, AV0, AU1, AV1),
                            ATexID, AOpacity,
                            MapBlendMode(ABlendMode));
end;

procedure TFtRenderBatch.EmitRoundedRect(AX, AY, AW, AH, ARadius: Single;
  AFillColor, ABorderColor: Cardinal; ABorderWidth: Single; ABlendMode: Integer);
var
  radii: TFloriaClipCornerRadii;
begin
  if Assigned(FBatch) then
  begin
    radii := TFloriaClipCornerRadii.Uniform(ARadius);
    FBatch.EmitRoundedRect(RectD(AX, AY, AX + AW, AY + AH), radii,
                           ARGBToBgraPixel(AFillColor),
                           ARGBToBgraPixel(ABorderColor),
                           ABorderWidth,
                           MapBlendMode(ABlendMode));
  end;
end;

procedure TFtRenderBatch.EmitBoxShadow(AX, AY, AW, AH, ARadius, AOffsetX, AOffsetY,
  ABlurRadius, ASpread: Single; AShadowColor: Cardinal; ABlendMode: Integer);
var
  params: TFloriaShadowParams;
begin
  if Assigned(FBatch) then
  begin
    params.OffsetX := AOffsetX;
    params.OffsetY := AOffsetY;
    params.BlurRadius := ABlurRadius;
    params.SpreadRadius := ASpread;
    params.Color := ARGBToBgraPixel(AShadowColor);
    FBatch.EmitBoxShadow(RectD(AX, AY, AX + AW, AY + AH), ARadius,
                         params, MapBlendMode(ABlendMode));
  end;
end;

procedure TFtRenderBatch.EmitLinearGradient(AX, AY, AW, AH: Single;
  AColorStart, AColorEnd: Cardinal; AAngleDeg: Single; ABlendMode: Integer);
begin
  if Assigned(FBatch) then
    FBatch.EmitLinearGradient(RectD(AX, AY, AX + AW, AY + AH),
                              ARGBToBgraPixel(AColorStart),
                              ARGBToBgraPixel(AColorEnd),
                              AAngleDeg,
                              MapBlendMode(ABlendMode));
end;

procedure TFtRenderBatch.EmitPathMesh(AMesh: TFtTessMesh; AColor: Cardinal; ABlendMode: Integer);
begin
  if Assigned(FBatch) and Assigned(AMesh) then
    FBatch.EmitPathMesh(AMesh.FMesh, ARGBToBgraPixel(AColor), MapBlendMode(ABlendMode));
end;

{ TFtGPUTessellator }

constructor TFtGPUTessellator.Create();
begin
  inherited Create();
  FTess := TFloriaGPUTessellator.Create();
  FOwnsTess := True;
end;

constructor TFtGPUTessellator.Wrap(ATess: TFloriaGPUTessellator; AOwnsTess: Boolean);
begin
  inherited Create();
  FTess := ATess;
  FOwnsTess := AOwnsTess;
end;

destructor TFtGPUTessellator.Destroy();
begin
  if FOwnsTess and Assigned(FTess) then
    FTess.Free();
  inherited Destroy();
end;

procedure TFtGPUTessellator.StrokePolyline(AMesh: TFtTessMesh; const APoints: array of TFtPoint2D;
  AClosed: Boolean; AStrokeWidth: Single; AJoinStyle: Integer; ACapStyle: Integer;
  AMiterLimit: Single; AAntiAliasFringe: Boolean);
var
  pts: TPathD;
  i: Integer;
begin
  if not Assigned(FTess) or not Assigned(AMesh) or (Length(APoints) < 2) then Exit;
  SetLength(pts, Length(APoints));
  for i := 0 to High(APoints) do
  begin
    pts[i].X := APoints[i].X;
    pts[i].Y := APoints[i].Y;
  end;
  FTess.TessellatePolyline(pts, AClosed, AStrokeWidth,
                           MapJoinStyle(AJoinStyle),
                           MapCapStyle(ACapStyle),
                           AMiterLimit, AAntiAliasFringe,
                           AMesh.FMesh);
end;

procedure TFtGPUTessellator.StrokeBezier(AMesh: TFtTessMesh;
  AP0, AP1, AP2, AP3: TFtPoint2D; AStrokeWidth: Single; AJoinStyle: Integer;
  ACapStyle: Integer; AMiterLimit: Single; AAntiAliasFringe: Boolean);
var
  pts: TPathD;
begin
  if not Assigned(FTess) or not Assigned(AMesh) then Exit;
  SetLength(pts, 0);
  FTess.SubdivideCubic(PointD(AP0.X, AP0.Y), PointD(AP1.X, AP1.Y),
                       PointD(AP2.X, AP2.Y), PointD(AP3.X, AP3.Y), pts);
  if Length(pts) >= 2 then
    FTess.TessellatePolyline(pts, False, AStrokeWidth,
                             MapJoinStyle(AJoinStyle),
                             MapCapStyle(ACapStyle),
                             AMiterLimit, AAntiAliasFringe,
                             AMesh.FMesh);
end;

procedure TFtGPUTessellator.FillPolygon(AMesh: TFtTessMesh; const APoints: array of TFtPoint2D;
  AAntiAliasFringe: Boolean);
var
  pts: TPathD;
  i: Integer;
begin
  if not Assigned(FTess) or not Assigned(AMesh) or (Length(APoints) < 3) then Exit;
  SetLength(pts, Length(APoints));
  for i := 0 to High(APoints) do
  begin
    pts[i].X := APoints[i].X;
    pts[i].Y := APoints[i].Y;
  end;
  FTess.TessellatePolygonFill(pts, AAntiAliasFringe, AMesh.FMesh);
end;

{ TFtGPURenderer }

constructor TFtGPURenderer.Create();
begin
  inherited Create();
  FRenderer := TFloriaGPURenderer.Create(FloriaGL());
  if Assigned(FRenderer) then
    FRenderer.AutoSwapBuffers := False;
  FBatch := nil;
  FTessellator := nil;
end;

destructor TFtGPURenderer.Destroy();
begin
  FBatch.Free();
  FTessellator.Free();
  FRenderer.Free();
  inherited Destroy();
end;

function TFtGPURenderer.GetBatch: TFtRenderBatch;
begin
  if (FBatch = nil) and Assigned(FRenderer) and Assigned(FRenderer.Batch) then
    FBatch := TFtRenderBatch.Wrap(FRenderer.Batch, False);
  Result := FBatch;
end;

function TFtGPURenderer.GetTessellator: TFtGPUTessellator;
begin
  if (FTessellator = nil) and Assigned(FRenderer) and Assigned(FRenderer.Tessellator) then
    FTessellator := TFtGPUTessellator.Wrap(FRenderer.Tessellator, False);
  Result := FTessellator;
end;

procedure TFtGPURenderer.BeginFrame(AViewportW, AViewportH: Integer);
begin
  if Assigned(FRenderer) then
    FRenderer.BeginFrame(AViewportW, AViewportH);
end;

procedure TFtGPURenderer.EndFrame();
begin
  if Assigned(FRenderer) then
    FRenderer.EndFrame();
end;

end.
