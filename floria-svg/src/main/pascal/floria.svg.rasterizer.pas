unit Floria.SVG.Rasterizer;

// Floria.SVG.Rasterizer
// =====================
// High-fidelity SVG DOM document rasterizer using Floria.Canvas.CPU.
// Translates TSVGDocument and TSVGElement trees into Floria.Raster vector paths,
// fill rules, stroke joins/caps, and linear/radial gradient spans.

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, Contnrs, Math,
  Floria.Geometry,
  Floria.Blend,
  Floria.CSS.Properties,
  Floria.SVG.Types,
  Floria.SVG.Path,
  Floria.SVG.DOM,
  Floria.SVG.Parser,
  Floria.Canvas,
  Floria.Canvas.CPU,
  Floria.Raster.Types,
  Floria.Raster.Path,
  Floria.Raster.Gradient,
  Floria.Image.Core;

type
  { TFloriaSVGRenderer }

  TFloriaSVGRenderer = class
  private
    class procedure RenderElement(ACanvas: TFloriaCanvas; ADoc: TSVGDocument; AElem: TSVGElement; const AMatrix: TSVGMatrix; Depth: Integer = 0); static;
    class procedure RenderContainer(ACanvas: TFloriaCanvas; ADoc: TSVGDocument; ACont: TSVGContainerElement; const AMatrix: TSVGMatrix; Depth: Integer); static;
    class procedure RenderShape(ACanvas: TFloriaCanvas; ADoc: TSVGDocument; AShape: TSVGShapeElement; const AMatrix: TSVGMatrix); static;
    class procedure RenderUse(ACanvas: TFloriaCanvas; ADoc: TSVGDocument; AUse: TSVGUseElement; const AMatrix: TSVGMatrix; Depth: Integer); static;
  public
    class procedure Render(ACanvas: TFloriaCanvas; ADoc: TSVGDocument; X, Y, W, H: Double); overload; static;
    class procedure Render(ACanvas: TFloriaCanvas; ADoc: TSVGDocument; X, Y: Double); overload; static;
    class procedure RenderString(ACanvas: TFloriaCanvas; const ASVGContent: string; X, Y, W, H: Double); static;
    class procedure RenderFile(ACanvas: TFloriaCanvas; const AFileName: string; X, Y, W, H: Double); static;

    class function RenderToImage(ADoc: TSVGDocument; AWidth: Integer = 0; AHeight: Integer = 0; ASupersample: Boolean = False): TFloriaImage; static;
    class function RenderStringToImage(const ASVGContent: string; AWidth: Integer = 0; AHeight: Integer = 0; ASupersample: Boolean = False): TFloriaImage; static;
    class function RenderFileToImage(const AFileName: string; AWidth: Integer = 0; AHeight: Integer = 0; ASupersample: Boolean = False): TFloriaImage; static;

    // Backward-compatibility aliases
    class function RenderToBitmap(ADoc: TSVGDocument; AWidth: Integer = 0; AHeight: Integer = 0; ASupersample: Boolean = False): TFloriaImage; static;
    class function RenderStringToBitmap(const ASVGContent: string; AWidth: Integer = 0; AHeight: Integer = 0; ASupersample: Boolean = False): TFloriaImage; static;
    class function RenderFileToBitmap(const AFileName: string; AWidth: Integer = 0; AHeight: Integer = 0; ASupersample: Boolean = False): TFloriaImage; static;
  end;

  // Backward-compatibility alias
  TFtSVGRenderer = TFloriaSVGRenderer;

  // Attaches DrawSVG* methods to any TFloriaCanvas without coupling Canvas to SVG.
  TFloriaCanvasSVGHelper = class helper for TFloriaCanvas
  public
    procedure DrawSVG(X, Y: Double; ADoc: TSVGDocument);
    procedure DrawSVGScaled(X, Y, W, H: Double; ADoc: TSVGDocument);
    procedure DrawSVGFile(X, Y, W, H: Double; const AFileName: string);
    procedure DrawSVGString(X, Y, W, H: Double; const ASVGContent: string);
  end;

implementation

function FloriaSVGToRasterMatrix(const M: TSVGMatrix): TFloriaRasterMatrix; inline;
begin
  Result.A := M.A; Result.B := M.B;
  Result.C := M.C; Result.D := M.D;
  Result.E := M.E; Result.F := M.F;
end;

function FloriaMapSVGFillRule(const R: TSVGFillRule): TFillRule; inline;
begin
  if R = sfrEvenOdd then
    Result := frEvenOdd
  else
    Result := frNonZero;
end;

function FloriaMapSVGLineCap(const C: TSVGLineCap): TFloriaStrokeCap; inline;
begin
  case C of
    slcRound:  Result := fscRound;
    slcSquare: Result := fscSquare;
  else
    Result := fscButt;
  end;
end;

function FloriaMapSVGLineJoin(const J: TSVGLineJoin): TFloriaStrokeJoin; inline;
begin
  case J of
    sljRound: Result := fsjRound;
    sljBevel: Result := fsjBevel;
  else
    Result := fsjMiter;
  end;
end;

function FloriaMapSVGSpread(const S: TSVGGradientSpread): TFloriaSpreadMode; inline;
begin
  case S of
    sgsReflect: Result := fsmReflect;
    sgsRepeat:  Result := fsmRepeat;
  else
    Result := fsmPad;
  end;
end;

function FloriaSVGStyleToPathStyle(const AStyle: TSVGStyleRecord): TFloriaPathStyle;
begin
  FillChar(Result, SizeOf(Result), 0);
  if AStyle.Fill.Kind <> pkNone then
  begin
    Result.Fill.Kind := fpkSolid;
    Result.Fill.R := AStyle.Fill.Color.R;
    Result.Fill.G := AStyle.Fill.Color.G;
    Result.Fill.B := AStyle.Fill.Color.B;
    Result.Fill.A := AStyle.Fill.Color.A;
  end
  else
    Result.Fill.Kind := fpkNone;
  Result.FillOpacity := AStyle.FillOpacity;
  Result.FillRule := FloriaMapSVGFillRule(AStyle.FillRule);

  if AStyle.Stroke.Kind <> pkNone then
  begin
    Result.Stroke.Kind := fpkSolid;
    Result.Stroke.R := AStyle.Stroke.Color.R;
    Result.Stroke.G := AStyle.Stroke.Color.G;
    Result.Stroke.B := AStyle.Stroke.Color.B;
    Result.Stroke.A := AStyle.Stroke.Color.A;
  end
  else
    Result.Stroke.Kind := fpkNone;
  Result.StrokeWidth := AStyle.StrokeWidth;
  Result.StrokeOpacity := AStyle.StrokeOpacity;
  Result.StrokeLineCap := FloriaMapSVGLineCap(AStyle.StrokeLineCap);
  Result.StrokeLineJoin := FloriaMapSVGLineJoin(AStyle.StrokeLineJoin);
  Result.StrokeMiterLimit := AStyle.StrokeMiterLimit;
end;

procedure FloriaImportSVGPathData(ADst: TFloriaRasterPath; APathData: TSVGPathData;
  const AMatrix: TFloriaRasterMatrix);
var
  Segs: TSVGNormalizedSegmentArray;
  I: Integer;
  X0, Y0, X1, Y1, X2, Y2: Double;
begin
  if not Assigned(ADst) or not Assigned(APathData) then Exit;
  Segs := APathData.ToNormalized(True);
  for I := 0 to High(Segs) do
  begin
    case Segs[I].Command of
      sncMoveTo:
        begin
          AMatrix.TransformPoint(Segs[I].Params[0], Segs[I].Params[1], X0, Y0);
          ADst.MoveTo(X0, Y0);
        end;
      sncLineTo:
        begin
          AMatrix.TransformPoint(Segs[I].Params[0], Segs[I].Params[1], X0, Y0);
          ADst.LineTo(X0, Y0);
        end;
      sncQuadTo:
        begin
          AMatrix.TransformPoint(Segs[I].Params[0], Segs[I].Params[1], X0, Y0);
          AMatrix.TransformPoint(Segs[I].Params[2], Segs[I].Params[3], X1, Y1);
          ADst.Curve3(X0, Y0, X1, Y1);
        end;
      sncCubicTo:
        begin
          AMatrix.TransformPoint(Segs[I].Params[0], Segs[I].Params[1], X0, Y0);
          AMatrix.TransformPoint(Segs[I].Params[2], Segs[I].Params[3], X1, Y1);
          AMatrix.TransformPoint(Segs[I].Params[4], Segs[I].Params[5], X2, Y2);
          ADst.Curve4(X0, Y0, X1, Y1, X2, Y2);
        end;
      sncClosePath:
        ADst.ClosePolygon();
    end;
  end;
end;

procedure FloriaBuildGradientLUTFromSVG(ALUT: TFloriaGradientLUT; AGradient: TSVGGradientElement;
  const AGlobalAlpha: Double);
var
  EffStops: TObjectList;
  Arr: array of TFloriaGradientStop;
  I: Integer;
  S: TSVGStopElement;
begin
  if not Assigned(ALUT) then Exit;
  if not Assigned(AGradient) then
  begin
    ALUT.BuildFromStops([], AGlobalAlpha);
    Exit;
  end;
  EffStops := AGradient.GetEffectiveStops();
  if not Assigned(EffStops) or (EffStops.Count = 0) then
  begin
    ALUT.BuildFromStops([], AGlobalAlpha);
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
  ALUT.BuildFromStops(Arr, AGlobalAlpha);
end;

function ResolveSVGGradCoord(const L: TSVGLength; const Origin, Dim: Double; const BBoxMode: Boolean): Double; inline;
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
  const ABlendMode: TFloriaBlendMode): Boolean;
var
  BBoxW, BBoxH: Double;
  LinElem: TSVGLinearGradientElement;
  RadElem: TSVGRadialGradientElement;
  X1, Y1, X2, Y2: Double;
  CX, CY, R, FX, FY, Diag: Double;
  GradTrans, ElemTrans: TFloriaRasterMatrix;
  Spread: TFloriaSpreadMode;
begin
  Result := False;
  if not Assigned(AGradient) then Exit;

  BBoxW := Max(ABounds.Width, 0.0001);
  BBoxH := Max(ABounds.Height, 0.0001);
  Spread := FloriaMapSVGSpread(AGradient.SpreadMethod);
  GradTrans := FloriaSVGToRasterMatrix(AGradient.GradientTransform);
  ElemTrans := FloriaSVGToRasterMatrix(AMatrix);

  if AGradient is TSVGLinearGradientElement then
  begin
    LinElem := TSVGLinearGradientElement(AGradient);
    X1 := ResolveSVGGradCoord(LinElem.X1, ABounds.X, BBoxW, LinElem.GradientUnits = sguObjectBoundingBox);
    Y1 := ResolveSVGGradCoord(LinElem.Y1, ABounds.Y, BBoxH, LinElem.GradientUnits = sguObjectBoundingBox);
    X2 := ResolveSVGGradCoord(LinElem.X2, ABounds.X, BBoxW, LinElem.GradientUnits = sguObjectBoundingBox);
    Y2 := ResolveSVGGradCoord(LinElem.Y2, ABounds.Y, BBoxH, LinElem.GradientUnits = sguObjectBoundingBox);
    Result := FloriaSetupLinearGradientContext(ACtx, X1, Y1, X2, Y2, GradTrans, ElemTrans, Spread, ABlendMode);
  end
  else if AGradient is TSVGRadialGradientElement then
  begin
    RadElem := TSVGRadialGradientElement(AGradient);
    CX := ResolveSVGGradCoord(RadElem.Cx, ABounds.X, BBoxW, RadElem.GradientUnits = sguObjectBoundingBox);
    CY := ResolveSVGGradCoord(RadElem.Cy, ABounds.Y, BBoxH, RadElem.GradientUnits = sguObjectBoundingBox);
    FX := ResolveSVGGradCoord(RadElem.Fx, ABounds.X, BBoxW, RadElem.GradientUnits = sguObjectBoundingBox);
    FY := ResolveSVGGradCoord(RadElem.Fy, ABounds.Y, BBoxH, RadElem.GradientUnits = sguObjectBoundingBox);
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
    Result := FloriaSetupRadialGradientContext(ACtx, CX, CY, FX, FY, R, GradTrans, ElemTrans, Spread, ABlendMode);
  end;
end;

class procedure TFloriaSVGRenderer.Render(ACanvas: TFloriaCanvas; ADoc: TSVGDocument; X, Y, W, H: Double);
var
  rootSvg: TSVGSvgElement;
  targetW, targetH: Double;
  translateMat, effectiveMat: TSVGMatrix;
begin
  if not Assigned(ACanvas) or not Assigned(ADoc) or not Assigned(ADoc.Root) then Exit;

  rootSvg := ADoc.Root;
  targetW := W;
  targetH := H;
  if targetW <= 0.0 then targetW := ADoc.GetIntrinsicWidth();
  if targetH <= 0.0 then targetH := ADoc.GetIntrinsicHeight();
  if (targetW <= 0.0) or (targetH <= 0.0) then Exit;

  // Recompute document styles & viewBox transform for target dimensions
  ADoc.ComputeStyles(targetW, targetH);

  translateMat := SVGMatrixTranslate(X, Y);
  effectiveMat := SVGMatrixMultiply(translateMat, rootSvg.ViewBoxTransform);
  effectiveMat := SVGMatrixMultiply(effectiveMat, rootSvg.GetEffectiveTransform());

  RenderElement(ACanvas, ADoc, rootSvg, effectiveMat, 0);
end;

class procedure TFloriaSVGRenderer.Render(ACanvas: TFloriaCanvas; ADoc: TSVGDocument; X, Y: Double);
var
  w, h: Double;
begin
  if not Assigned(ADoc) then Exit;
  w := ADoc.GetIntrinsicWidth();
  h := ADoc.GetIntrinsicHeight();
  Render(ACanvas, ADoc, X, Y, w, h);
end;

class procedure TFloriaSVGRenderer.RenderString(ACanvas: TFloriaCanvas; const ASVGContent: string; X, Y, W, H: Double);
var
  doc: TSVGDocument;
begin
  doc := TSVGParser.ParseString(ASVGContent);
  try
    Render(ACanvas, doc, X, Y, W, H);
  finally
    doc.Free();
  end;
end;

class procedure TFloriaSVGRenderer.RenderFile(ACanvas: TFloriaCanvas; const AFileName: string; X, Y, W, H: Double);
var
  doc: TSVGDocument;
begin
  doc := TSVGParser.ParseFile(AFileName);
  try
    Render(ACanvas, doc, X, Y, W, H);
  finally
    doc.Free();
  end;
end;

class function TFloriaSVGRenderer.RenderToImage(ADoc: TSVGDocument; AWidth: Integer; AHeight: Integer; ASupersample: Boolean): TFloriaImage;
var
  targetW, targetH: Integer;
  canvas: TFloriaCanvasCPU;
  hiW, hiH: Integer;
  hiImg, scaledImg: TFloriaImage;
begin
  if not Assigned(ADoc) or not Assigned(ADoc.Root) then
    Exit(TFloriaImage.Create(0, 0));

  targetW := AWidth;
  targetH := AHeight;
  if targetW <= 0 then targetW := Round(ADoc.GetIntrinsicWidth());
  if targetH <= 0 then targetH := Round(ADoc.GetIntrinsicHeight());
  if (targetW <= 0) or (targetH <= 0) then
  begin
    targetW := 100;
    targetH := 100;
  end;

  if ASupersample and Assigned(ADoc.Root) and
     (ADoc.Root.ViewBox.HasValue or (ADoc.Root.Width.Specified and (ADoc.Root.Width.Value > 0.0)) or (ADoc.GetIntrinsicWidth() > 0.0)) and
     (targetW <= 64) and (targetH <= 64) then
  begin
    hiW := targetW * 2;
    hiH := targetH * 2;
    hiImg := TFloriaImage.Create(hiW, hiH);
    hiImg.Clear(0, 0, 0, 0);
    canvas := TFloriaCanvasCPU.Create(hiImg.PixelBuffer, hiImg.Width, hiImg.Height);
    try
      Render(canvas, ADoc, 0.0, 0.0, hiW, hiH);
    finally
      canvas.Free();
    end;
    hiImg.IsPremultiplied := True;

    scaledImg := hiImg.CreateScaled(targetW, targetH, True);
    scaledImg.IsPremultiplied := True;
    hiImg.Free();
    Result := scaledImg;
    Exit;
  end;

  Result := TFloriaImage.Create(targetW, targetH);
  Result.Clear(0, 0, 0, 0);

  canvas := TFloriaCanvasCPU.Create(Result.PixelBuffer, Result.Width, Result.Height);
  try
    Render(canvas, ADoc, 0.0, 0.0, targetW, targetH);
  finally
    canvas.Free();
  end;
  Result.IsPremultiplied := True;
end;

class function TFloriaSVGRenderer.RenderStringToImage(const ASVGContent: string; AWidth: Integer; AHeight: Integer; ASupersample: Boolean): TFloriaImage;
var
  doc: TSVGDocument;
begin
  doc := TSVGParser.ParseString(ASVGContent);
  try
    Result := RenderToImage(doc, AWidth, AHeight, ASupersample);
  finally
    doc.Free();
  end;
end;

class function TFloriaSVGRenderer.RenderFileToImage(const AFileName: string; AWidth: Integer; AHeight: Integer; ASupersample: Boolean): TFloriaImage;
var
  doc: TSVGDocument;
begin
  doc := TSVGParser.ParseFile(AFileName);
  try
    Result := RenderToImage(doc, AWidth, AHeight, ASupersample);
  finally
    doc.Free();
  end;
end;

class function TFloriaSVGRenderer.RenderToBitmap(ADoc: TSVGDocument; AWidth: Integer; AHeight: Integer; ASupersample: Boolean): TFloriaImage;
begin
  Result := RenderToImage(ADoc, AWidth, AHeight, ASupersample);
end;

class function TFloriaSVGRenderer.RenderStringToBitmap(const ASVGContent: string; AWidth: Integer; AHeight: Integer; ASupersample: Boolean): TFloriaImage;
begin
  Result := RenderStringToImage(ASVGContent, AWidth, AHeight, ASupersample);
end;

class function TFloriaSVGRenderer.RenderFileToBitmap(const AFileName: string; AWidth: Integer; AHeight: Integer; ASupersample: Boolean): TFloriaImage;
begin
  Result := RenderFileToImage(AFileName, AWidth, AHeight, ASupersample);
end;

class procedure TFloriaSVGRenderer.RenderElement(ACanvas: TFloriaCanvas; ADoc: TSVGDocument; AElem: TSVGElement; const AMatrix: TSVGMatrix; Depth: Integer = 0);
var
  elemMatrix: TSVGMatrix;
  pushOpacity: Boolean;
  nestedSvg: TSVGSvgElement;
  nestedW, nestedH: Double;
begin
  if not Assigned(AElem) or (Depth > 32) then Exit;

  if (AElem.ComputedStyle.Display = sdNone) or
     (AElem.ComputedStyle.Visibility = svHidden) or
     (AElem.ComputedStyle.Visibility = svCollapse) then
    Exit;

  if (AElem is TSVGDefsElement) or (AElem is TSVGAnimationElement) then
    Exit;

  pushOpacity := (AElem.ComputedStyle.Opacity < 0.9999);
  if pushOpacity then
    ACanvas.PushAlpha(AElem.ComputedStyle.Opacity);

  try
    if AElem is TSVGSvgElement then
    begin
      nestedSvg := TSVGSvgElement(AElem);
      if nestedSvg = ADoc.Root then
      begin
        RenderContainer(ACanvas, ADoc, nestedSvg, AMatrix, Depth + 1);
      end
      else
      begin
        nestedW := SVGLengthToPixels(nestedSvg.Width);
        nestedH := SVGLengthToPixels(nestedSvg.Height);
        nestedSvg.ComputeViewBox(nestedW, nestedH);
        elemMatrix := SVGMatrixMultiply(AMatrix, SVGMatrixTranslate(SVGLengthToPixels(nestedSvg.X), SVGLengthToPixels(nestedSvg.Y)));
        elemMatrix := SVGMatrixMultiply(elemMatrix, nestedSvg.ViewBoxTransform);
        elemMatrix := SVGMatrixMultiply(elemMatrix, nestedSvg.GetEffectiveTransform());
        RenderContainer(ACanvas, ADoc, nestedSvg, elemMatrix, Depth + 1);
      end;
    end
    else if AElem is TSVGGroupElement then
    begin
      elemMatrix := SVGMatrixMultiply(AMatrix, AElem.GetEffectiveTransform());
      RenderContainer(ACanvas, ADoc, TSVGContainerElement(AElem), elemMatrix, Depth + 1);
    end
    else if AElem is TSVGUseElement then
    begin
      RenderUse(ACanvas, ADoc, TSVGUseElement(AElem), AMatrix, Depth + 1);
    end
    else if AElem is TSVGShapeElement then
    begin
      elemMatrix := SVGMatrixMultiply(AMatrix, AElem.GetEffectiveTransform());
      RenderShape(ACanvas, ADoc, TSVGShapeElement(AElem), elemMatrix);
    end
    else if AElem is TSVGContainerElement then
    begin
      elemMatrix := SVGMatrixMultiply(AMatrix, AElem.GetEffectiveTransform());
      RenderContainer(ACanvas, ADoc, TSVGContainerElement(AElem), elemMatrix, Depth + 1);
    end;
  finally
    if pushOpacity then
      ACanvas.PopAlpha();
  end;
end;

class procedure TFloriaSVGRenderer.RenderContainer(ACanvas: TFloriaCanvas; ADoc: TSVGDocument; ACont: TSVGContainerElement; const AMatrix: TSVGMatrix; Depth: Integer);
var
  i: Integer;
begin
  for i := 0 to ACont.ChildCount() - 1 do
    RenderElement(ACanvas, ADoc, ACont.GetChild(i), AMatrix, Depth);
end;

class procedure TFloriaSVGRenderer.RenderUse(ACanvas: TFloriaCanvas; ADoc: TSVGDocument; AUse: TSVGUseElement; const AMatrix: TSVGMatrix; Depth: Integer);
var
  useMat: TSVGMatrix;
  offsetX, offsetY: Double;
  targetId: string;
  refElem: TSVGElement;
begin
  refElem := AUse.ReferencedElement;
  if not Assigned(refElem) and Assigned(ADoc) and (AUse.Href <> '') then
  begin
    targetId := AUse.Href;
    if (Length(targetId) > 0) and (targetId[1] = '#') then
      Delete(targetId, 1, 1);
    refElem := ADoc.FindElementById(targetId);
  end;

  if not Assigned(refElem) then Exit;

  offsetX := SVGLengthToPixels(AUse.X);
  offsetY := SVGLengthToPixels(AUse.Y);
  useMat := SVGMatrixMultiply(AMatrix, AUse.Transform);
  useMat := SVGMatrixMultiply(useMat, SVGMatrixTranslate(offsetX, offsetY));

  RenderElement(ACanvas, ADoc, refElem, useMat, Depth + 1);
end;

class procedure TFloriaSVGRenderer.RenderShape(ACanvas: TFloriaCanvas; ADoc: TSVGDocument; AShape: TSVGShapeElement; const AMatrix: TSVGMatrix);
var
  pathData: TSVGPathData;
  rasterPath: TFloriaRasterPath;
  cpuCanvas: TFloriaCanvasCPU;
  scaleX, scaleY, avgScale: Double;
  style: TSVGStyleRecord;
  pathStyle, fillPathStyle, strokePathStyle: TFloriaPathStyle;
  serverId: string;
  gradElem: TSVGElement;
  fillGrad, strokeGrad: TSVGGradientElement;
  localBBox: TSVGRect;
  effAlpha: Double;
  gradCtx: TFloriaGradientSpanContext;
  lut: TFloriaGradientLUT;
begin
  if not (ACanvas is TFloriaCanvasCPU) then Exit;
  pathData := AShape.GetPath();
  if not Assigned(pathData) then Exit;

  scaleX := Sqrt(AMatrix.A * AMatrix.A + AMatrix.B * AMatrix.B);
  scaleY := Sqrt(AMatrix.C * AMatrix.C + AMatrix.D * AMatrix.D);
  avgScale := (scaleX + scaleY) * 0.5;

  localBBox := AShape.GetLocalBoundingBox();
  style := AShape.ComputedStyle;
  fillGrad := nil;
  strokeGrad := nil;

  if (style.Fill.Kind = pkUri) and Assigned(ADoc) then
  begin
    serverId := style.Fill.UriId;
    if (Length(serverId) > 0) and (serverId[1] = '#') then
      Delete(serverId, 1, 1);
    gradElem := ADoc.FindElementById(serverId);
    if Assigned(gradElem) and (gradElem is TSVGGradientElement) then
      fillGrad := TSVGGradientElement(gradElem);
  end;

  if (style.Stroke.Kind = pkUri) and Assigned(ADoc) then
  begin
    serverId := style.Stroke.UriId;
    if (Length(serverId) > 0) and (serverId[1] = '#') then
      Delete(serverId, 1, 1);
    gradElem := ADoc.FindElementById(serverId);
    if Assigned(gradElem) and (gradElem is TSVGGradientElement) then
      strokeGrad := TSVGGradientElement(gradElem);
  end;

  cpuCanvas := TFloriaCanvasCPU(ACanvas);
  pathStyle := FloriaSVGStyleToPathStyle(style);
  rasterPath := TFloriaRasterPath.Create();
  try
    FloriaImportSVGPathData(rasterPath, pathData, FloriaSVGToRasterMatrix(AMatrix));
    if rasterPath.Count = 0 then Exit;

    if Assigned(fillGrad) then
    begin
      effAlpha := style.FillOpacity * cpuCanvas.CurrentAlpha;
      if (effAlpha > 0.0) and FloriaSetupSVGGradientContext(gradCtx, fillGrad, localBBox, AMatrix, cpuCanvas.BlendMode) then
      begin
        lut := TFloriaGradientLUT.Create();
        try
          FloriaBuildGradientLUTFromSVG(lut, fillGrad, effAlpha);
          cpuCanvas.RenderRasterPathGradient(rasterPath, pathStyle, gradCtx, lut, False, avgScale);
        finally
          lut.Free();
        end;
      end;
    end
    else if (pathStyle.Fill.Kind <> fpkNone) and (pathStyle.FillOpacity > 0.0) then
    begin
      fillPathStyle := pathStyle;
      fillPathStyle.Stroke.Kind := fpkNone;
      cpuCanvas.RenderPath(rasterPath, fillPathStyle, avgScale);
    end;

    if Assigned(strokeGrad) and (style.StrokeWidth > 0.0) and (style.StrokeOpacity > 0.0) then
    begin
      effAlpha := style.StrokeOpacity * cpuCanvas.CurrentAlpha;
      if (effAlpha > 0.0) and FloriaSetupSVGGradientContext(gradCtx, strokeGrad, localBBox, AMatrix, cpuCanvas.BlendMode) then
      begin
        lut := TFloriaGradientLUT.Create();
        try
          FloriaBuildGradientLUTFromSVG(lut, strokeGrad, effAlpha);
          cpuCanvas.RenderRasterPathGradient(rasterPath, pathStyle, gradCtx, lut, True, avgScale);
        finally
          lut.Free();
        end;
      end;
    end
    else if (pathStyle.Stroke.Kind <> fpkNone) and (pathStyle.StrokeWidth > 0.0) and (pathStyle.StrokeOpacity > 0.0) then
    begin
      strokePathStyle := pathStyle;
      strokePathStyle.Fill.Kind := fpkNone;
      cpuCanvas.RenderPath(rasterPath, strokePathStyle, avgScale);
    end;
  finally
    rasterPath.Free();
  end;
end;

{ TFloriaCanvasSVGHelper }

procedure TFloriaCanvasSVGHelper.DrawSVG(X, Y: Double; ADoc: TSVGDocument);
var
  W, H: Double;
begin
  if not Assigned(ADoc) then Exit;
  if Self is TFloriaCanvasCPU then
    TFloriaSVGRenderer.Render(Self, ADoc, X, Y)
  else
  begin
    W := ADoc.GetIntrinsicWidth();
    H := ADoc.GetIntrinsicHeight();
    if (W <= 0.0) then W := Width;
    if (H <= 0.0) then H := Height;
    if (W <= 0.0) or (H <= 0.0) then Exit;
    DrawSVGScaled(X, Y, W, H, ADoc);
  end;
end;

procedure TFloriaCanvasSVGHelper.DrawSVGScaled(X, Y, W, H: Double; ADoc: TSVGDocument);
var
  Img: TFloriaImage;
begin
  if not Assigned(ADoc) then Exit;
  if Self is TFloriaCanvasCPU then
    TFloriaSVGRenderer.Render(Self, ADoc, X, Y, W, H)
  else if (W > 0.0) and (H > 0.0) then
  begin
    Img := TFloriaSVGRenderer.RenderToImage(ADoc, Max(1, Round(W)), Max(1, Round(H)), True);
    try
      DrawImageScaled(X, Y, W, H, Img, 1.0);
    finally
      Img.Free();
    end;
  end;
end;

procedure TFloriaCanvasSVGHelper.DrawSVGFile(X, Y, W, H: Double; const AFileName: string);
var
  Doc: TSVGDocument;
begin
  Doc := TSVGParser.ParseFile(AFileName);
  try
    DrawSVGScaled(X, Y, W, H, Doc);
  finally
    Doc.Free();
  end;
end;

procedure TFloriaCanvasSVGHelper.DrawSVGString(X, Y, W, H: Double; const ASVGContent: string);
var
  Doc: TSVGDocument;
begin
  Doc := TSVGParser.ParseString(ASVGContent);
  try
    DrawSVGScaled(X, Y, W, H, Doc);
  finally
    Doc.Free();
  end;
end;

end.
