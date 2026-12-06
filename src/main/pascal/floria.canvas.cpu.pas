unit Floria.Canvas.CPU;

// Floria.Canvas.CPU
// =================
// First-party pure Object Pascal 2D anti-aliased CPU canvas implementing
// TFloriaCanvas on top of Floria.Raster.*, Floria.Font.FreeType,
// Floria.Image.Blur, and Floria.Canvas.Blend.

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Math, Contnrs,
  Floria.Geometry,
  Floria.SVG.Types,
  Floria.SVG.DOM,
  Floria.Path.Ops,
  Floria.Font,
  Floria.Font.FreeType,
  Floria.Image.Core,
  Floria.Image.Blur,
  Floria.Unicode.BiDi,
  Floria.Text.Emoji,
  Floria.Canvas,
  Floria.Canvas.Blend,
  Floria.Raster.Types,
  Floria.Raster.Scanline,
  Floria.Raster.Path,
  Floria.Raster.Stroke,
  Floria.Raster.Gradient,
  Floria.Raster.Span;

type
  TCpuCornerSnapshot = record
    X, Y, W, H : Integer;
    Pixels     : array of TBgraPixel;
  end;

  TCpuRoundedClip = record
    OrigX, OrigY, OrigW, OrigH : Double;
    Radius                     : Double;
    BottomRadius               : Double;
    HasCorners                 : Boolean;
    Corners                    : array[0..3] of TCpuCornerSnapshot;
  end;

  TFloriaCanvasCPU = class(TFloriaCanvas)
  private
    FBuffer                : Pointer;
    FStride                : Integer;
    FRasterBuf             : TFloriaRasterBuffer;
    FRasterizer            : TFloriaScanlineRasterizer;
    FClipStack             : array[0..63] of TFtClipRect;
    FClipStackCount        : Integer;
    FRoundedClipStack      : array[0..31] of TCpuRoundedClip;
    FRoundedClipStackCount : Integer;
    FAlphaStack            : array[0..63] of Double;
    FAlphaStackCount       : Integer;

    procedure SyncClipBox();
    procedure ActiveClipInclusive(out X1, Y1, X2, Y2: Integer);
    function MakeColor(R, G, B, A: Double): TBgraPixel; inline;
    procedure DrawTextStrokeFallback(X, Y: Double; const AText: string;
      ASize: Double; R, G, B: Double);
    procedure DrawTextCenteredStrokeFallback(X, Y, W, H: Integer; const AText: string;
      ASize: Double; R, G, B: Double);
  protected
    procedure SetBlendMode(AMode: TFloriaBlendMode); override;
  public
    constructor Create(ABuffer: Pointer; AWidth, AHeight: Integer); overload;
    constructor Create(AImage: TFloriaImage); overload;
    destructor Destroy(); override;

    procedure Resize(ABuffer: Pointer; AWidth, AHeight: Integer); overload;
    procedure Resize(AImage: TFloriaImage); overload;
    procedure Resize(AWidth, AHeight: Integer); override; overload;

    procedure Clear(R, G, B: Double); override;
    procedure DrawRect(X, Y, W, H: Integer; R, G, B: Double; A: Double = 1.0); override;
    procedure DrawRoundedRect(X, Y, W, H: Double; Radius: Double; R, G, B: Double; A: Double = 1.0); override;
    procedure DrawRoundedRectOutline(X, Y, W, H: Double; Radius: Double; BorderWidth: Double; R, G, B: Double; A: Double = 1.0); override;
    procedure DrawShadow(X, Y, W, H: Double; Radius: Double; OffsetX, OffsetY: Double; BlurRadius: Double; ShadowR, ShadowG, ShadowB, ShadowOpacity: Double); override;
    procedure BlurRoundedRect(X, Y, W, H: Double; Radius: Double; BlurRadius: Double); override;
    procedure BlurRect(X, Y, W, H: Double; BlurRadius: Double); override;

    procedure PushClipRect(X, Y, W, H: Integer); override;
    procedure PopClipRect(); override;
    procedure PushClipRoundedRect(X, Y, W, H: Double; Radius: Double); override; overload;
    procedure PushClipRoundedRect(X, Y, W, H: Double; TopRadius, BottomRadius: Double); override; overload;
    procedure PopClipRoundedRect(); override;
    procedure SetClipRect(X, Y, W, H: Integer); override;
    procedure ResetClipRect(); override;
    procedure ResetAllClipping(); override;
    function GetClipRect(out X, Y, W, H: Integer): Boolean; override;
    function IntersectsClip(X, Y, W, H: Integer): Boolean; override;

    procedure PushAlpha(AAlpha: Double); override;
    procedure PopAlpha(); override;
    procedure ResetAlpha(); override;

    procedure DrawText(X, Y: Double; const AText: string; AFont: TFloriaFont; R, G, B: Double); override; overload;
    procedure DrawTextCentered(X, Y, W, H: Integer; const AText: string; AFont: TFloriaFont; R, G, B: Double); override; overload;
    procedure DrawTextLeft(X, Y, W, H: Double; const AText: string; AFont: TFloriaFont; R, G, B: Double); override;
    procedure DrawTextRotated(X, Y: Double; const AText: string; AFont: TFloriaFont; AngleDeg: Double; R, G, B: Double); override; overload;
    procedure DrawTextRotated(X, Y: Double; const AText: string; ASize: Double; AngleDeg: Double; R, G, B: Double); override; overload;

    procedure DrawCheckMark(CX, CY: Double; R, G, B: Double; A: Double = 1.0); override;
    procedure DrawSubMenuArrow(CX, CY: Double; R, G, B: Double; A: Double = 1.0); override;
    procedure DrawCircle(CX, CY, Radius: Double; R, G, B: Double; A: Double = 1.0); override;
    procedure DrawCircleOutline(CX, CY, Radius, BorderWidth: Double; R, G, B: Double; A: Double = 1.0); override;
    procedure DrawLine(X1, Y1, X2, Y2, LineWidth: Double; R, G, B: Double; A: Double = 1.0); override;

    procedure DrawImage(X, Y: Double; AImage: TFloriaImage; AOpacity: Double = 1.0); override;
    procedure DrawImageScaled(X, Y, W, H: Double; AImage: TFloriaImage; AOpacity: Double = 1.0); override;
    procedure DrawImagePart(X, Y, W, H: Double; AImage: TFloriaImage; SrcX, SrcY, SrcW, SrcH: Integer; AOpacity: Double = 1.0); override;

    // Vector & Path Drawing
    procedure RenderPath(APath: TFloriaRasterPath; const AStyle: TSVGStyleRecord; Scale: Double = 1.0);
    procedure RenderFloriaPath(APath: TFloriaPath; const AStyle: TSVGStyleRecord; Scale: Double = 1.0);
    procedure RenderPathGradient(APath: TFloriaRasterPath; const AStyle: TSVGStyleRecord;
      AGradient: TSVGGradientElement; const ABounds: TSVGRect; const AMatrix: TSVGMatrix;
      IsStroke: Boolean = False; Scale: Double = 1.0);
    procedure DrawSVG(X, Y: Double; ADoc: TSVGDocument); override;
    procedure DrawSVGScaled(X, Y, W, H: Double; ADoc: TSVGDocument); override;
    procedure DrawSVGFile(X, Y, W, H: Double; const AFileName: string); override;
    procedure DrawSVGString(X, Y, W, H: Double; const ASVGContent: string); override;

    // Font size convenience overloads
    procedure DrawText(X, Y: Double; const AText: string; ASize: Double; R, G, B: Double); override; overload;
    procedure DrawTextCentered(X, Y, W, H: Integer; const AText: string; ASize: Double; R, G, B: Double); override; overload;

    property Buffer: Pointer read FBuffer;
    property RasterBuffer: TFloriaRasterBuffer read FRasterBuf;
  end;

  TFtCanvasCPU = TFloriaCanvasCPU;

implementation

uses
  Floria.SVG.Rasterizer;

constructor TFloriaCanvasCPU.Create(ABuffer: Pointer; AWidth, AHeight: Integer);
begin
  inherited Create();
  FBuffer := ABuffer;
  FWidth := AWidth;
  FHeight := AHeight;
  if AWidth > 0 then FStride := AWidth * 4 else FStride := 0;
  FRasterBuf.Attach(FBuffer, FWidth, FHeight, FStride);
  FRasterizer := TFloriaScanlineRasterizer.Create();
  FClipStackCount := 0;
  FRoundedClipStackCount := 0;
  FAlphaStackCount := 0;
  FCurrentAlpha := 1.0;
  FBlendMode := fbmSrcOver;
  SyncClipBox();
end;

constructor TFloriaCanvasCPU.Create(AImage: TFloriaImage);
begin
  if Assigned(AImage) then
    Create(AImage.PixelBuffer, AImage.Width, AImage.Height)
  else
    Create(nil, 0, 0);
end;

destructor TFloriaCanvasCPU.Destroy();
begin
  ResetAllClipping();
  FRasterizer.Free();
  inherited Destroy();
end;

procedure TFloriaCanvasCPU.ActiveClipInclusive(out X1, Y1, X2, Y2: Integer);
var
  TopR: TFtClipRect;
begin
  if (FWidth <= 0) or (FHeight <= 0) then
  begin
    X1 := 0; Y1 := 0; X2 := -1; Y2 := -1;
    Exit;
  end;

  if FClipStackCount > 0 then
  begin
    TopR := FClipStack[FClipStackCount - 1];
    X1 := Max(0, TopR.X1);
    Y1 := Max(0, TopR.Y1);
    X2 := Min(FWidth - 1, TopR.X2);
    Y2 := Min(FHeight - 1, TopR.Y2);
  end
  else
  begin
    X1 := 0;
    Y1 := 0;
    X2 := FWidth - 1;
    Y2 := FHeight - 1;
  end;
end;

procedure TFloriaCanvasCPU.SyncClipBox();
var
  X1, Y1, X2, Y2: Integer;
begin
  ActiveClipInclusive(X1, Y1, X2, Y2);
  if (X2 < X1) or (Y2 < Y1) then
    FRasterizer.SetClipBox(0, 0, 0, 0)
  else
    FRasterizer.SetClipBox(X1, Y1, X2 + 1, Y2 + 1);
end;

function TFloriaCanvasCPU.MakeColor(R, G, B, A: Double): TBgraPixel;
begin
  Result.R := Byte(Round(EnsureRange(R, 0.0, 1.0) * 255.0));
  Result.G := Byte(Round(EnsureRange(G, 0.0, 1.0) * 255.0));
  Result.B := Byte(Round(EnsureRange(B, 0.0, 1.0) * 255.0));
  Result.A := Byte(Round(EnsureRange(A, 0.0, 1.0) * 255.0));
end;

procedure TFloriaCanvasCPU.SetBlendMode(AMode: TFloriaBlendMode);
begin
  FBlendMode := AMode;
end;

procedure TFloriaCanvasCPU.Resize(ABuffer: Pointer; AWidth, AHeight: Integer);
begin
  FBuffer := ABuffer;
  FWidth := AWidth;
  FHeight := AHeight;
  if AWidth > 0 then FStride := AWidth * 4 else FStride := 0;
  FRasterBuf.Attach(FBuffer, FWidth, FHeight, FStride);
  ResetAllClipping();
end;

procedure TFloriaCanvasCPU.Resize(AImage: TFloriaImage);
begin
  if Assigned(AImage) then
    Resize(AImage.PixelBuffer, AImage.Width, AImage.Height)
  else
    Resize(nil, 0, 0);
end;

procedure TFloriaCanvasCPU.Resize(AWidth, AHeight: Integer);
begin
  Resize(FBuffer, AWidth, AHeight);
end;

procedure TFloriaCanvasCPU.PushClipRect(X, Y, W, H: Integer);
var
  NewR, TopR: TFtClipRect;
begin
  if (W <= 0) or (H <= 0) then
  begin
    NewR.X1 := 0; NewR.Y1 := 0; NewR.X2 := -1; NewR.Y2 := -1;
  end
  else
  begin
    NewR.X1 := X; NewR.Y1 := Y; NewR.X2 := X + W - 1; NewR.Y2 := Y + H - 1;
  end;

  if FClipStackCount > 0 then
  begin
    TopR := FClipStack[FClipStackCount - 1];
    NewR.X1 := Max(NewR.X1, TopR.X1);
    NewR.Y1 := Max(NewR.Y1, TopR.Y1);
    NewR.X2 := Min(NewR.X2, TopR.X2);
    NewR.Y2 := Min(NewR.Y2, TopR.Y2);
  end;

  if FClipStackCount <= High(FClipStack) then
  begin
    FClipStack[FClipStackCount] := NewR;
    Inc(FClipStackCount);
  end;
  SyncClipBox();
end;

procedure TFloriaCanvasCPU.PopClipRect();
begin
  if FClipStackCount > 0 then
    Dec(FClipStackCount);
  SyncClipBox();
end;

procedure TFloriaCanvasCPU.PushClipRoundedRect(X, Y, W, H: Double; Radius: Double);
begin
  PushClipRoundedRect(X, Y, W, H, Radius, Radius);
end;

procedure TFloriaCanvasCPU.PushClipRoundedRect(X, Y, W, H: Double; TopRadius, BottomRadius: Double);
var
  RC: TCpuRoundedClip;
  IntX, IntY, IntW, IntH: Integer;
  TopRad, BotRad: Double;
  RadInt, CIdx, CX, CY, CW, CH, PX, PY, Idx: Integer;
  PSrc: PBgraPixel;
begin
  IntX := Round(X);
  IntY := Round(Y);
  IntW := Round(W);
  IntH := Round(H);

  PushClipRect(IntX, IntY, IntW, IntH);

  TopRad := Max(0.0, TopRadius);
  BotRad := Max(0.0, BottomRadius);
  if IntW > 0 then
  begin
    if TopRad * 2.0 > IntW then TopRad := IntW * 0.5;
    if BotRad * 2.0 > IntW then BotRad := IntW * 0.5;
  end;
  if IntH > 0 then
  begin
    if TopRad * 2.0 > IntH then TopRad := IntH * 0.5;
    if BotRad * 2.0 > IntH then BotRad := IntH * 0.5;
  end;

  RC.OrigX := X; RC.OrigY := Y; RC.OrigW := W; RC.OrigH := H;
  RC.Radius := TopRad;
  RC.BottomRadius := BotRad;
  RC.HasCorners := False;

  if ((TopRad > 0.5) or (BotRad > 0.5)) and (IntW > 2) and (IntH > 2) and Assigned(FBuffer) then
  begin
    RC.HasCorners := True;
    PSrc := PBgraPixel(FBuffer);

    for CIdx := 0 to 3 do
    begin
      if CIdx in [0, 1] then RadInt := Ceil(TopRad)
      else RadInt := Ceil(BotRad);

      if RadInt < 1 then
      begin
        RC.Corners[CIdx].X := 0; RC.Corners[CIdx].Y := 0;
        RC.Corners[CIdx].W := 0; RC.Corners[CIdx].H := 0;
        SetLength(RC.Corners[CIdx].Pixels, 0);
        Continue;
      end;

      case CIdx of
        0: begin CX := IntX; CY := IntY; end;
        1: begin CX := IntX + IntW - RadInt; CY := IntY; end;
        2: begin CX := IntX; CY := IntY + IntH - RadInt; end;
        3: begin CX := IntX + IntW - RadInt; CY := IntY + IntH - RadInt; end;
      end;
      CW := RadInt;
      CH := RadInt;

      if CX < 0 then begin CW := CW + CX; CX := 0; end;
      if CY < 0 then begin CH := CH + CY; CY := 0; end;
      if CX + CW > FWidth then CW := FWidth - CX;
      if CY + CH > FHeight then CH := FHeight - CY;

      RC.Corners[CIdx].X := CX; RC.Corners[CIdx].Y := CY;
      RC.Corners[CIdx].W := CW; RC.Corners[CIdx].H := CH;

      if (CW > 0) and (CH > 0) then
      begin
        SetLength(RC.Corners[CIdx].Pixels, CW * CH);
        Idx := 0;
        for PY := CY to CY + CH - 1 do
          for PX := CX to CX + CW - 1 do
          begin
            RC.Corners[CIdx].Pixels[Idx] := PSrc[PY * FWidth + PX];
            Inc(Idx);
          end;
      end
      else
        SetLength(RC.Corners[CIdx].Pixels, 0);
    end;
  end;

  if FRoundedClipStackCount <= High(FRoundedClipStack) then
  begin
    FRoundedClipStack[FRoundedClipStackCount] := RC;
    Inc(FRoundedClipStackCount);
  end;
end;

procedure TFloriaCanvasCPU.PopClipRoundedRect();
var
  RC: TCpuRoundedClip;
  Rad, MaxDistSq, MinDistSq, ArcX, ArcY, DX, DY, DistSq, Dist, Cov: Double;
  CIdx, CX, CY, CW, CH, PX, PY, Idx: Integer;
  PDst: PBgraPixel;
  SavedPix, CurPix: TBgraPixel;
begin
  if FRoundedClipStackCount <= 0 then Exit;
  Dec(FRoundedClipStackCount);
  RC := FRoundedClipStack[FRoundedClipStackCount];

  PopClipRect();

  if RC.HasCorners and Assigned(FBuffer) then
  begin
    PDst := PBgraPixel(FBuffer);
    for CIdx := 0 to 3 do
    begin
      CX := RC.Corners[CIdx].X;
      CY := RC.Corners[CIdx].Y;
      CW := RC.Corners[CIdx].W;
      CH := RC.Corners[CIdx].H;
      if (CW <= 0) or (CH <= 0) or (Length(RC.Corners[CIdx].Pixels) = 0) then Continue;

      if CIdx in [0, 1] then Rad := RC.Radius else Rad := RC.BottomRadius;
      if Rad <= 0.5 then Continue;

      MaxDistSq := (Rad + 0.5) * (Rad + 0.5);
      MinDistSq := (Rad - 0.5) * (Rad - 0.5);

      case CIdx of
        0: begin ArcX := RC.OrigX + Rad; ArcY := RC.OrigY + Rad; end;
        1: begin ArcX := RC.OrigX + RC.OrigW - Rad; ArcY := RC.OrigY + Rad; end;
        2: begin ArcX := RC.OrigX + Rad; ArcY := RC.OrigY + RC.OrigH - Rad; end;
        3: begin ArcX := RC.OrigX + RC.OrigW - Rad; ArcY := RC.OrigY + RC.OrigH - Rad; end;
      end;

      Idx := 0;
      for PY := CY to CY + CH - 1 do
        for PX := CX to CX + CW - 1 do
        begin
          SavedPix := RC.Corners[CIdx].Pixels[Idx];
          Inc(Idx);

          DX := (PX + 0.5) - ArcX;
          DY := (PY + 0.5) - ArcY;

          case CIdx of
            0: if (DX > 0.0) or (DY > 0.0) then Continue;
            1: if (DX < 0.0) or (DY > 0.0) then Continue;
            2: if (DX > 0.0) or (DY < 0.0) then Continue;
            3: if (DX < 0.0) or (DY < 0.0) then Continue;
          end;

          DistSq := DX * DX + DY * DY;
          if DistSq > MaxDistSq then
            PDst[PY * FWidth + PX] := SavedPix
          else if DistSq > MinDistSq then
          begin
            Dist := Sqrt(DistSq);
            Cov := EnsureRange(Rad + 0.5 - Dist, 0.0, 1.0);
            CurPix := PDst[PY * FWidth + PX];
            PDst[PY * FWidth + PX].B := Round(CurPix.B * Cov + SavedPix.B * (1.0 - Cov));
            PDst[PY * FWidth + PX].G := Round(CurPix.G * Cov + SavedPix.G * (1.0 - Cov));
            PDst[PY * FWidth + PX].R := Round(CurPix.R * Cov + SavedPix.R * (1.0 - Cov));
            PDst[PY * FWidth + PX].A := Round(CurPix.A * Cov + SavedPix.A * (1.0 - Cov));
          end;
        end;
      SetLength(RC.Corners[CIdx].Pixels, 0);
    end;
  end;
end;

procedure TFloriaCanvasCPU.SetClipRect(X, Y, W, H: Integer);
begin
  ResetClipRect();
  PushClipRect(X, Y, W, H);
end;

procedure TFloriaCanvasCPU.ResetClipRect();
begin
  FClipStackCount := 0;
  SyncClipBox();
end;

procedure TFloriaCanvasCPU.ResetAllClipping();
var
  I, J: Integer;
begin
  for I := 0 to FRoundedClipStackCount - 1 do
    for J := 0 to 3 do
      SetLength(FRoundedClipStack[I].Corners[J].Pixels, 0);
  FRoundedClipStackCount := 0;
  FClipStackCount := 0;
  SyncClipBox();
end;

procedure TFloriaCanvasCPU.PushAlpha(AAlpha: Double);
begin
  if FAlphaStackCount <= High(FAlphaStack) then
  begin
    FAlphaStack[FAlphaStackCount] := FCurrentAlpha;
    Inc(FAlphaStackCount);
  end;
  FCurrentAlpha := FCurrentAlpha * EnsureRange(AAlpha, 0.0, 1.0);
end;

procedure TFloriaCanvasCPU.PopAlpha();
begin
  if FAlphaStackCount > 0 then
  begin
    Dec(FAlphaStackCount);
    FCurrentAlpha := FAlphaStack[FAlphaStackCount];
  end
  else
    FCurrentAlpha := 1.0;
end;

procedure TFloriaCanvasCPU.ResetAlpha();
begin
  FAlphaStackCount := 0;
  FCurrentAlpha := 1.0;
end;

function TFloriaCanvasCPU.GetClipRect(out X, Y, W, H: Integer): Boolean;
var
  X1, Y1, X2, Y2: Integer;
begin
  ActiveClipInclusive(X1, Y1, X2, Y2);
  X := X1;
  Y := Y1;
  if (X2 < X1) or (Y2 < Y1) then
  begin
    W := 0; H := 0;
    Exit(False);
  end;
  W := X2 - X1 + 1;
  H := Y2 - Y1 + 1;
  Result := (FClipStackCount > 0);
end;

function TFloriaCanvasCPU.IntersectsClip(X, Y, W, H: Integer): Boolean;
var
  CX, CY, CW, CH, RX2, RY2: Integer;
begin
  if (W <= 0) or (H <= 0) then Exit(False);
  GetClipRect(CX, CY, CW, CH);
  if (CW <= 0) or (CH <= 0) then Exit(False);
  RX2 := X + W;
  RY2 := Y + H;
  Result := not ((RX2 <= CX) or (RY2 <= CY) or (X >= CX + CW) or (Y >= CY + CH));
end;

procedure TFloriaCanvasCPU.Clear(R, G, B: Double);
var
  Pix: TBgraPixel;
  Row: PBgraPixel;
  Y, X: Integer;
begin
  if not FRasterBuf.IsValid() then Exit;
  Pix := MakeColor(R, G, B, 1.0);
  for Y := 0 to FHeight - 1 do
  begin
    Row := PBgraPixel(FRasterBuf.Scanline(Y));
    for X := 0 to FWidth - 1 do
      Row[X] := Pix;
  end;
end;

procedure TFloriaCanvasCPU.DrawRect(X, Y, W, H: Integer; R, G, B: Double; A: Double = 1.0);
var
  EffA: Double;
begin
  EffA := A * FCurrentAlpha;
  if (W <= 0) or (H <= 0) or (EffA <= 0.0) or not FRasterBuf.IsValid() then Exit;
  FRasterizer.Reset();
  FRasterizer.FillRule := frNonZero;
  FRasterizer.MoveToD(X, Y);
  FRasterizer.LineToD(X + W, Y);
  FRasterizer.LineToD(X + W, Y + H);
  FRasterizer.LineToD(X, Y + H);
  FRasterizer.ClosePolygon();
  FRasterizer.RenderSolid(FRasterBuf, MakeColor(R, G, B, EffA), FBlendMode);
end;

procedure TFloriaCanvasCPU.DrawRoundedRect(X, Y, W, H: Double; Radius: Double; R, G, B: Double; A: Double = 1.0);
var
  EffA: Double;
  P: TFloriaRasterPath;
begin
  if (W <= 0.0) or (H <= 0.0) or not FRasterBuf.IsValid() then Exit;
  EffA := A * FCurrentAlpha;
  if EffA <= 0.0 then Exit;

  P := TFloriaRasterPath.Create();
  try
    if Radius <= 0.5 then
      P.AddRect(X, Y, W, H)
    else
      P.AddRoundedRect(X, Y, W, H, Radius);
    FRasterizer.Reset();
    FRasterizer.FillRule := frNonZero;
    P.FeedToRasterizer(FRasterizer);
    FRasterizer.RenderSolid(FRasterBuf, MakeColor(R, G, B, EffA), FBlendMode);
  finally
    P.Free();
  end;
end;

procedure TFloriaCanvasCPU.DrawRoundedRectOutline(X, Y, W, H: Double; Radius: Double; BorderWidth: Double; R, G, B: Double; A: Double = 1.0);
var
  EffA, HalfW: Double;
  Src, Stroked: TFloriaRasterPath;
begin
  if (W <= 0.0) or (H <= 0.0) or (BorderWidth <= 0.0) or not FRasterBuf.IsValid() then Exit;
  EffA := A * FCurrentAlpha;
  if EffA <= 0.0 then Exit;

  if Radius <= 0.5 then
  begin
    DrawRect(Round(X), Round(Y), Round(W), Round(BorderWidth), R, G, B, A);
    DrawRect(Round(X), Round(Y + H - BorderWidth), Round(W), Round(BorderWidth), R, G, B, A);
    DrawRect(Round(X), Round(Y), Round(BorderWidth), Round(H), R, G, B, A);
    DrawRect(Round(X + W - BorderWidth), Round(Y), Round(BorderWidth), Round(H), R, G, B, A);
    Exit;
  end;

  HalfW := BorderWidth * 0.5;
  Src := TFloriaRasterPath.Create();
  Stroked := TFloriaRasterPath.Create();
  try
    Src.AddRoundedRect(X + HalfW, Y + HalfW, W - BorderWidth, H - BorderWidth, Radius);
    FloriaBuildStrokePath(Src, Stroked, BorderWidth, fscButt, fsjMiter, 4.0);
    FRasterizer.Reset();
    FRasterizer.FillRule := frNonZero;
    Stroked.FeedToRasterizer(FRasterizer);
    FRasterizer.RenderSolid(FRasterBuf, MakeColor(R, G, B, EffA), FBlendMode);
  finally
    Stroked.Free();
    Src.Free();
  end;
end;

procedure TFloriaCanvasCPU.DrawShadow(X, Y, W, H: Double; Radius: Double; OffsetX, OffsetY: Double; BlurRadius: Double; ShadowR, ShadowG, ShadowB, ShadowOpacity: Double);
var
  Steps, I: Integer;
  StepAlpha, EffOpacity, Expand, CurR: Double;
  P: TFloriaRasterPath;
begin
  EffOpacity := ShadowOpacity * FCurrentAlpha;
  if (W <= 0.0) or (H <= 0.0) or (BlurRadius <= 0.0) or (EffOpacity <= 0.0) or not FRasterBuf.IsValid() then Exit;

  Steps := EnsureRange(Round(BlurRadius), 1, 8);
  P := TFloriaRasterPath.Create();
  try
    for I := Steps downto 1 do
    begin
      Expand := I * (BlurRadius / Steps);
      CurR := Radius + (Expand * 0.5);
      StepAlpha := (EffOpacity / Steps) * (1.0 - (I - 1) / (Steps + 1));
      if StepAlpha <= 0.0 then Continue;

      P.Clear();
      P.AddRoundedRect(X + OffsetX - Expand * 0.5, Y + OffsetY - Expand * 0.5,
                       W + Expand, H + Expand, CurR);
      FRasterizer.Reset();
      FRasterizer.FillRule := frNonZero;
      P.FeedToRasterizer(FRasterizer);
      FRasterizer.RenderSolid(FRasterBuf, MakeColor(ShadowR, ShadowG, ShadowB, StepAlpha), FBlendMode);
    end;
  finally
    P.Free();
  end;
end;

procedure TFloriaCanvasCPU.BlurRoundedRect(X, Y, W, H: Double; Radius: Double; BlurRadius: Double);
begin
  if (BlurRadius <= 0.0) or (W <= 0.0) or (H <= 0.0) or not Assigned(FBuffer) then Exit;
  FloriaFastBlurRoundedRect(FBuffer, FWidth, FHeight, Round(X), Round(Y), Round(W), Round(H), Radius, BlurRadius);
end;

procedure TFloriaCanvasCPU.BlurRect(X, Y, W, H: Double; BlurRadius: Double);
begin
  BlurRoundedRect(X, Y, W, H, 0.0, BlurRadius);
end;

procedure TFloriaCanvasCPU.DrawCheckMark(CX, CY: Double; R, G, B: Double; A: Double = 1.0);
var
  EffA: Double;
  Src, Stroked: TFloriaRasterPath;
begin
  EffA := A * FCurrentAlpha;
  if (EffA <= 0.0) or not FRasterBuf.IsValid() then Exit;
  Src := TFloriaRasterPath.Create();
  Stroked := TFloriaRasterPath.Create();
  try
    Src.MoveTo(CX - 4.5, CY);
    Src.LineTo(CX - 1.5, CY + 3.2);
    Src.LineTo(CX + 4.5, CY - 3.8);
    FloriaBuildStrokePath(Src, Stroked, 1.8, fscRound, fsjRound, 4.0);
    FRasterizer.Reset();
    FRasterizer.FillRule := frNonZero;
    Stroked.FeedToRasterizer(FRasterizer);
    FRasterizer.RenderSolid(FRasterBuf, MakeColor(R, G, B, EffA), FBlendMode);
  finally
    Stroked.Free();
    Src.Free();
  end;
end;

procedure TFloriaCanvasCPU.DrawSubMenuArrow(CX, CY: Double; R, G, B: Double; A: Double = 1.0);
var
  EffA: Double;
  Src, Stroked: TFloriaRasterPath;
begin
  EffA := A * FCurrentAlpha;
  if (EffA <= 0.0) or not FRasterBuf.IsValid() then Exit;
  Src := TFloriaRasterPath.Create();
  Stroked := TFloriaRasterPath.Create();
  try
    Src.MoveTo(CX - 1.8, CY - 3.5);
    Src.LineTo(CX + 1.8, CY);
    Src.LineTo(CX - 1.8, CY + 3.5);
    FloriaBuildStrokePath(Src, Stroked, 1.3, fscRound, fsjRound, 4.0);
    FRasterizer.Reset();
    FRasterizer.FillRule := frNonZero;
    Stroked.FeedToRasterizer(FRasterizer);
    FRasterizer.RenderSolid(FRasterBuf, MakeColor(R, G, B, EffA), FBlendMode);
  finally
    Stroked.Free();
    Src.Free();
  end;
end;

procedure TFloriaCanvasCPU.DrawCircle(CX, CY, Radius: Double; R, G, B: Double; A: Double = 1.0);
begin
  DrawRoundedRect(CX - Radius, CY - Radius, Radius * 2.0, Radius * 2.0, Radius, R, G, B, A);
end;

procedure TFloriaCanvasCPU.DrawCircleOutline(CX, CY, Radius, BorderWidth: Double; R, G, B: Double; A: Double = 1.0);
begin
  DrawRoundedRectOutline(CX - Radius, CY - Radius, Radius * 2.0, Radius * 2.0, Radius, BorderWidth, R, G, B, A);
end;

procedure TFloriaCanvasCPU.DrawLine(X1, Y1, X2, Y2, LineWidth: Double; R, G, B: Double; A: Double = 1.0);
var
  EffA: Double;
  Src, Stroked: TFloriaRasterPath;
begin
  EffA := A * FCurrentAlpha;
  if (EffA <= 0.0) or (LineWidth <= 0.0) or not FRasterBuf.IsValid() then Exit;
  Src := TFloriaRasterPath.Create();
  Stroked := TFloriaRasterPath.Create();
  try
    Src.MoveTo(X1, Y1);
    Src.LineTo(X2, Y2);
    FloriaBuildStrokePath(Src, Stroked, LineWidth, fscRound, fsjRound, 4.0);
    FRasterizer.Reset();
    FRasterizer.FillRule := frNonZero;
    Stroked.FeedToRasterizer(FRasterizer);
    FRasterizer.RenderSolid(FRasterBuf, MakeColor(R, G, B, EffA), FBlendMode);
  finally
    Stroked.Free();
    Src.Free();
  end;
end;

procedure TFloriaCanvasCPU.DrawTextStrokeFallback(X, Y: Double; const AText: string;
  ASize: Double; R, G, B: Double);
var
  I: Integer;
  CW, CH, CurX, TopY: Double;
  Src, Stroked: TFloriaRasterPath;
begin
  // Minimal rectangle-frame stroke fallback when FreeType font face is unloaded
  if (AText = '') or (FCurrentAlpha <= 0.0) or not FRasterBuf.IsValid() then Exit;
  CH := Max(6.0, ASize);
  CW := CH * 0.55;
  CurX := X;
  TopY := Y - CH * 0.8;

  Src := TFloriaRasterPath.Create();
  Stroked := TFloriaRasterPath.Create();
  try
    for I := 1 to Length(AText) do
    begin
      if AText[I] <> ' ' then
      begin
        Src.AddRect(CurX + 1.0, TopY + 1.0, CW - 2.0, CH - 2.0);
        Src.MoveTo(CurX + 1.0, TopY + 1.0);
        Src.LineTo(CurX + CW - 1.0, TopY + CH - 1.0);
      end;
      CurX := CurX + CW + 1.0;
    end;
    FloriaBuildStrokePath(Src, Stroked, Max(1.0, CH * 0.1), fscRound, fsjRound, 4.0);
    FRasterizer.Reset();
    FRasterizer.FillRule := frNonZero;
    Stroked.FeedToRasterizer(FRasterizer);
    FRasterizer.RenderSolid(FRasterBuf, MakeColor(R, G, B, FCurrentAlpha), FBlendMode);
  finally
    Stroked.Free();
    Src.Free();
  end;
end;

procedure TFloriaCanvasCPU.DrawTextCenteredStrokeFallback(X, Y, W, H: Integer; const AText: string;
  ASize: Double; R, G, B: Double);
var
  TW, TH, TX, TY: Double;
begin
  if AText = '' then Exit;
  TH := Max(6.0, ASize);
  TW := Length(AText) * (TH * 0.55 + 1.0);
  TX := X + (W - TW) * 0.5;
  TY := Y + (H + TH * 0.6) * 0.5;
  DrawTextStrokeFallback(TX, TY, AText, ASize, R, G, B);
end;

procedure TFloriaCanvasCPU.DrawText(X, Y: Double; const AText: string; AFont: TFloriaFont; R, G, B: Double);
var
  SrcPix: TBlendPixel;
  Str_: PChar;
  CharLen: LongInt;
  CharId: Cardinal;
  Glyph: PFloriaCachedGlyph;
  CurX, CurY, EmojiY: Double;
  First: Boolean;
  CurEngine, PrevEngine: TFloriaFreeTypeFont;
  PrevGlyphIdx: Cardinal;
  RenderText: string;
  TargetH: Integer;
  EmojiImg: TFloriaImage;
  ClipX1, ClipY1, ClipX2, ClipY2: Integer;
  GX, GY, GX2, GY2, RowStart, ColStart, ColEnd, RowIdx, SpanLen: Integer;
  DstRow: PBlendPixel;
begin
  if (AText = '') or (FCurrentAlpha <= 0.0) or not FRasterBuf.IsValid() then Exit;
  if not Assigned(AFont) then AFont := FloriaGetSystemFont();

  if TFloriaBiDi.HasRTL(AText) then
    RenderText := AFont.GetTextLayout(AText, fbbAuto).VisualText
  else
    RenderText := AText;

  if not AFont.Loaded then
  begin
    DrawTextStrokeFallback(X, Y, RenderText, AFont.Size, R, G, B);
    Exit;
  end;

  SrcPix.A := Byte(Round(EnsureRange(FCurrentAlpha, 0.0, 1.0) * 255.0));
  if SrcPix.A = 0 then Exit;
  SrcPix.R := Byte(Round(EnsureRange(R, 0.0, 1.0) * SrcPix.A));
  SrcPix.G := Byte(Round(EnsureRange(G, 0.0, 1.0) * SrcPix.A));
  SrcPix.B := Byte(Round(EnsureRange(B, 0.0, 1.0) * SrcPix.A));

  ActiveClipInclusive(ClipX1, ClipY1, ClipX2, ClipY2);
  if (ClipX1 > ClipX2) or (ClipY1 > ClipY2) then Exit;

  CurX := X;
  CurY := Y;
  Str_ := PChar(RenderText);
  First := True;
  PrevEngine := nil;
  PrevGlyphIdx := 0;

  TargetH := Max(8, Round(AFont.Height * 0.95));

  while Str_^ <> #0 do
  begin
    CharId := UTF8CharToUnicode(Str_, CharLen);
    if CharLen <= 0 then Break;
    Inc(Str_, CharLen);

    if FloriaEmojiEngine.HasEmoji(CharId) then
    begin
      EmojiImg := FloriaEmojiEngine.GetEmojiImage(CharId, TargetH);
      if Assigned(EmojiImg) then
      begin
        EmojiY := CurY - AFont.Ascent + (AFont.Height - EmojiImg.Height) * 0.5;
        DrawImage(CurX, EmojiY, EmojiImg, 1.0);
        CurX := CurX + EmojiImg.Width + 2.0;
      end
      else
        CurX := CurX + TargetH * 1.05 + 2.0;
      First := True;
      PrevEngine := nil;
      PrevGlyphIdx := 0;
      Continue;
    end;

    Glyph := AFont.ResolveGlyph(CharId, CurEngine);
    if Glyph <> nil then
    begin
      if (not First) and (PrevEngine = CurEngine) and Assigned(CurEngine) then
        CurEngine.AddKerning(PrevGlyphIdx, Glyph^.GlyphIndex, CurX, CurY);
      First := False;
      PrevEngine := CurEngine;
      PrevGlyphIdx := Glyph^.GlyphIndex;

      if (Glyph^.Width > 0) and (Glyph^.Height > 0) then
      begin
        GX := Round(CurX) + Glyph^.OffsetX;
        GY := Round(CurY) + Glyph^.OffsetY;
        GX2 := GX + Glyph^.Width - 1;
        GY2 := GY + Glyph^.Height - 1;

        ColStart := Max(GX, ClipX1);
        ColEnd := Min(GX2, ClipX2);
        if ColStart <= ColEnd then
        begin
          SpanLen := ColEnd - ColStart + 1;
          for RowIdx := Max(GY, ClipY1) to Min(GY2, ClipY2) do
          begin
            RowStart := (RowIdx - GY) * Glyph^.Width + (ColStart - GX);
            DstRow := PBlendPixel(PByte(FBuffer) + (PtrInt(RowIdx) * PtrInt(FStride) + ColStart * 4));
            FloriaBlendSpanSolid(DstRow, SpanLen, SrcPix, @Glyph^.GrayData[RowStart], FBlendMode);
          end;
        end;
      end;

      CurX := CurX + Glyph^.AdvanceX;
      CurY := CurY + Glyph^.AdvanceY;
    end;
  end;
end;

procedure TFloriaCanvasCPU.DrawTextLeft(X, Y, W, H: Double; const AText: string; AFont: TFloriaFont; R, G, B: Double);
var
  ActualFont: TFloriaFont;
  TY: Double;
  NeedClip: Boolean;
begin
  if AText = '' then Exit;
  if not Assigned(AFont) then ActualFont := FloriaGetSystemFont() else ActualFont := AFont;
  TY := Round(Y + (H * 0.5) + (ActualFont.Ascent - ActualFont.Descent) * 0.5);
  NeedClip := (W > 0.0) and (H > 0.0);
  if NeedClip then PushClipRect(Round(X), Round(Y), Round(W), Round(H));
  try
    DrawText(X, TY, AText, ActualFont, R, G, B);
  finally
    if NeedClip then PopClipRect();
  end;
end;

procedure TFloriaCanvasCPU.DrawTextCentered(X, Y, W, H: Integer; const AText: string; AFont: TFloriaFont; R, G, B: Double);
var
  TW, TX, TY: Double;
  NeedClip: Boolean;
begin
  if AText = '' then Exit;
  if not Assigned(AFont) then AFont := FloriaGetSystemFont();
  if not AFont.Loaded then
  begin
    DrawTextCenteredStrokeFallback(X, Y, W, H, AText, AFont.Size, R, G, B);
    Exit;
  end;
  TW := AFont.GetTextWidth(AText);
  if (W > 0) and (TW > W) then TX := X else TX := X + (W - TW) * 0.5;
  TY := Round(Y + (H * 0.5) + (AFont.Ascent - AFont.Descent) * 0.5);
  NeedClip := (W > 0) and (H > 0);
  if NeedClip then PushClipRect(X, Y, W, H);
  try
    DrawText(TX, TY, AText, AFont, R, G, B);
  finally
    if NeedClip then PopClipRect();
  end;
end;

procedure TFloriaCanvasCPU.DrawText(X, Y: Double; const AText: string; ASize: Double; R, G, B: Double);
var
  F: TFloriaFont;
begin
  F := FloriaGetSystemFont();
  if Assigned(F) and (Abs(F.Size - ASize) > 0.5) then
    F := FloriaFontManager().GetFont(Format('%s-%.1f', [F.FamilyName, ASize]));
  DrawText(X, Y, AText, F, R, G, B);
end;

procedure TFloriaCanvasCPU.DrawTextCentered(X, Y, W, H: Integer; const AText: string; ASize: Double; R, G, B: Double);
var
  F: TFloriaFont;
begin
  F := FloriaGetSystemFont();
  if Assigned(F) and (Abs(F.Size - ASize) > 0.5) then
    F := FloriaFontManager().GetFont(Format('%s-%.1f', [F.FamilyName, ASize]));
  DrawTextCentered(X, Y, W, H, AText, F, R, G, B);
end;

procedure TFloriaCanvasCPU.DrawTextRotated(X, Y: Double; const AText: string; AFont: TFloriaFont; AngleDeg: Double; R, G, B: Double);
var
  ActualFont: TFloriaFont;
  TW, TH, SX, SY, DX, DY, DstX, DstY: Integer;
  TempImg, RotImg: TFloriaImage;
  TempCanvas: TFloriaCanvasCPU;
  SrcPix, DstPix: PBgraPixel;
  Ascent: Double;
begin
  if (AText = '') or (FCurrentAlpha <= 0.0) then Exit;
  if Abs(AngleDeg) < 0.001 then
  begin
    DrawText(X, Y, AText, AFont, R, G, B);
    Exit;
  end;

  ActualFont := AFont;
  if not Assigned(ActualFont) then ActualFont := FloriaGetSystemFont();
  if not Assigned(ActualFont) then Exit;

  TW := Ceil(ActualFont.GetTextWidth(AText)) + 4;
  TH := Ceil(ActualFont.Height) + 4;
  if (TW <= 4) or (TH <= 4) then Exit;
  Ascent := ActualFont.Ascent;

  TempImg := TFloriaImage.Create(TW, TH, fpfBGRA32);
  try
    TempImg.Clear(0, 0, 0, 0);
    TempCanvas := TFloriaCanvasCPU.Create(TempImg);
    try
      TempCanvas.DrawText(2.0, Round(Ascent) + 2.0, AText, ActualFont, R, G, B);
    finally
      TempCanvas.Free();
    end;

    RotImg := TFloriaImage.Create(TH, TW, fpfBGRA32);
    try
      RotImg.Clear(0, 0, 0, 0);
      RotImg.IsPremultiplied := True;
      for SY := 0 to TH - 1 do
        for SX := 0 to TW - 1 do
        begin
          SrcPix := PBgraPixel(PByte(TempImg.PixelBuffer) + (SY * TempImg.Stride) + (SX * 4));
          if SrcPix^.A > 0 then
          begin
            DX := SY;
            DY := (TW - 1) - SX;
            DstPix := PBgraPixel(PByte(RotImg.PixelBuffer) + (DY * RotImg.Stride) + (DX * 4));
            DstPix^ := SrcPix^;
          end;
        end;
      DstX := Round(X - (Round(Ascent) + 2.0));
      DstY := Round(Y - (TW - 3));
      DrawImage(DstX, DstY, RotImg, 1.0);
    finally
      RotImg.Free();
    end;
  finally
    TempImg.Free();
  end;
end;

procedure TFloriaCanvasCPU.DrawTextRotated(X, Y: Double; const AText: string; ASize: Double; AngleDeg: Double; R, G, B: Double);
var
  F: TFloriaFont;
begin
  F := FloriaGetSystemFont();
  if Assigned(F) and (Abs(F.Size - ASize) > 0.5) then
    F := FloriaFontManager().GetFont(Format('%s-%.1f', [F.FamilyName, ASize]));
  DrawTextRotated(X, Y, AText, F, AngleDeg, R, G, B);
end;

procedure TFloriaCanvasCPU.DrawImage(X, Y: Double; AImage: TFloriaImage; AOpacity: Double = 1.0);
var
  CX1, CY1, CX2, CY2: Integer;
begin
  if not FRasterBuf.IsValid() then Exit;
  ActiveClipInclusive(CX1, CY1, CX2, CY2);
  if (CX1 > CX2) or (CY1 > CY2) then Exit;
  FloriaBlitImageClipped(FRasterBuf, AImage, Round(X), Round(Y),
    CX1, CY1, CX2 + 1, CY2 + 1, AOpacity * FCurrentAlpha, FBlendMode);
end;

procedure TFloriaCanvasCPU.DrawImageScaled(X, Y, W, H: Double; AImage: TFloriaImage; AOpacity: Double = 1.0);
begin
  if not Assigned(AImage) then Exit;
  DrawImagePart(X, Y, W, H, AImage, 0, 0, AImage.Width, AImage.Height, AOpacity);
end;

procedure TFloriaCanvasCPU.DrawImagePart(X, Y, W, H: Double; AImage: TFloriaImage; SrcX, SrcY, SrcW, SrcH: Integer; AOpacity: Double = 1.0);
var
  CX1, CY1, CX2, CY2: Integer;
begin
  if not FRasterBuf.IsValid() then Exit;
  ActiveClipInclusive(CX1, CY1, CX2, CY2);
  if (CX1 > CX2) or (CY1 > CY2) then Exit;
  FloriaBlitImageBilinear(FRasterBuf, AImage, X, Y, W, H, SrcX, SrcY, SrcW, SrcH,
    CX1, CY1, CX2 + 1, CY2 + 1, AOpacity * FCurrentAlpha, FBlendMode);
end;

procedure TFloriaCanvasCPU.RenderPath(APath: TFloriaRasterPath; const AStyle: TSVGStyleRecord; Scale: Double = 1.0);
var
  EffA, MiterLim: Double;
  Stroked: TFloriaRasterPath;
begin
  if not Assigned(APath) or (APath.Count = 0) or not FRasterBuf.IsValid() then Exit;

  // 1. Fill pass
  if (AStyle.Fill.Kind <> pkNone) and (AStyle.FillOpacity > 0.0) then
  begin
    EffA := AStyle.FillOpacity * FCurrentAlpha;
    if EffA > 0.0 then
    begin
      FRasterizer.Reset();
      FRasterizer.FillRule := FloriaMapSVGFillRule(AStyle.FillRule);
      APath.FeedToRasterizer(FRasterizer);
      FRasterizer.RenderSolid(FRasterBuf,
        MakeColor(AStyle.Fill.Color.R / 255.0, AStyle.Fill.Color.G / 255.0,
                  AStyle.Fill.Color.B / 255.0, EffA),
        FBlendMode);
    end;
  end;

  // 2. Stroke pass
  if (AStyle.Stroke.Kind <> pkNone) and (AStyle.StrokeWidth > 0.0) and (AStyle.StrokeOpacity > 0.0) then
  begin
    EffA := AStyle.StrokeOpacity * FCurrentAlpha;
    if EffA > 0.0 then
    begin
      MiterLim := AStyle.StrokeMiterLimit;
      if MiterLim <= 0.0 then MiterLim := 4.0;
      Stroked := TFloriaRasterPath.Create();
      try
        FloriaBuildStrokePath(APath, Stroked, AStyle.StrokeWidth * Scale,
          FloriaMapSVGLineCap(AStyle.StrokeLineCap),
          FloriaMapSVGLineJoin(AStyle.StrokeLineJoin),
          MiterLim);
        FRasterizer.Reset();
        FRasterizer.FillRule := frNonZero;
        Stroked.FeedToRasterizer(FRasterizer);
        FRasterizer.RenderSolid(FRasterBuf,
          MakeColor(AStyle.Stroke.Color.R / 255.0, AStyle.Stroke.Color.G / 255.0,
                    AStyle.Stroke.Color.B / 255.0, EffA),
          FBlendMode);
      finally
        Stroked.Free();
      end;
    end;
  end;
end;

procedure TFloriaCanvasCPU.RenderFloriaPath(APath: TFloriaPath; const AStyle: TSVGStyleRecord; Scale: Double = 1.0);
var
  RPath: TFloriaRasterPath;
begin
  if not Assigned(APath) or APath.IsEmpty then Exit;
  RPath := TFloriaRasterPath.Create();
  try
    RPath.ImportFloriaPath(APath);
    RenderPath(RPath, AStyle, Scale);
  finally
    RPath.Free();
  end;
end;

procedure TFloriaCanvasCPU.RenderPathGradient(APath: TFloriaRasterPath; const AStyle: TSVGStyleRecord;
  AGradient: TSVGGradientElement; const ABounds: TSVGRect; const AMatrix: TSVGMatrix;
  IsStroke: Boolean = False; Scale: Double = 1.0);
var
  EffAlpha, MiterLim: Double;
  LUT: TFloriaGradientLUT;
  Ctx: TFloriaGradientSpanContext;
  Stroked: TFloriaRasterPath;
begin
  if not Assigned(APath) or (APath.Count = 0) or not Assigned(AGradient) or not FRasterBuf.IsValid() then Exit;

  if IsStroke then
    EffAlpha := AStyle.StrokeOpacity * FCurrentAlpha
  else
    EffAlpha := AStyle.FillOpacity * FCurrentAlpha;
  if EffAlpha <= 0.0 then Exit;

  if not FloriaSetupSVGGradientContext(Ctx, AGradient, ABounds, AMatrix, EffAlpha, FBlendMode) then
    Exit;

  LUT := TFloriaGradientLUT.Create();
  try
    LUT.BuildFromSVGGradient(AGradient, EffAlpha);
    Ctx.LUT := LUT;

    FRasterizer.Reset();
    if IsStroke then
    begin
      MiterLim := AStyle.StrokeMiterLimit;
      if MiterLim <= 0.0 then MiterLim := 4.0;
      Stroked := TFloriaRasterPath.Create();
      try
        FloriaBuildStrokePath(APath, Stroked, AStyle.StrokeWidth * Scale,
          FloriaMapSVGLineCap(AStyle.StrokeLineCap),
          FloriaMapSVGLineJoin(AStyle.StrokeLineJoin),
          MiterLim);
        FRasterizer.FillRule := frNonZero;
        Stroked.FeedToRasterizer(FRasterizer);
        FRasterizer.RenderSpanCallback(FRasterBuf, @FloriaRenderGradientSpan, @Ctx);
      finally
        Stroked.Free();
      end;
    end
    else
    begin
      FRasterizer.FillRule := FloriaMapSVGFillRule(AStyle.FillRule);
      APath.FeedToRasterizer(FRasterizer);
      FRasterizer.RenderSpanCallback(FRasterBuf, @FloriaRenderGradientSpan, @Ctx);
    end;
  finally
    LUT.Free();
  end;
end;

procedure TFloriaCanvasCPU.DrawSVG(X, Y: Double; ADoc: TSVGDocument);
begin
  TFloriaSVGRenderer.Render(Self, ADoc, X, Y);
end;

procedure TFloriaCanvasCPU.DrawSVGScaled(X, Y, W, H: Double; ADoc: TSVGDocument);
begin
  TFloriaSVGRenderer.Render(Self, ADoc, X, Y, W, H);
end;

procedure TFloriaCanvasCPU.DrawSVGFile(X, Y, W, H: Double; const AFileName: string);
begin
  TFloriaSVGRenderer.RenderFile(Self, AFileName, X, Y, W, H);
end;

procedure TFloriaCanvasCPU.DrawSVGString(X, Y, W, H: Double; const ASVGContent: string);
begin
  TFloriaSVGRenderer.RenderString(Self, ASVGContent, X, Y, W, H);
end;

end.
