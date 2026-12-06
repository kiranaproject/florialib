unit Floria.SVG.Rasterizer;

// Floria.SVG.Rasterizer
// =====================
// High-fidelity SVG DOM document rasterizer using Floria.Canvas.CPU.
// Translates TSVGDocument and TSVGElement trees into Floria.Raster vector paths,
// fill rules, stroke joins/caps, and linear/radial gradient spans.

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, Math,
  Floria.CSS.Properties,
  Floria.SVG.Types,
  Floria.SVG.Path,
  Floria.SVG.DOM,
  Floria.SVG.Parser,
  Floria.Canvas,
  Floria.Canvas.CPU,
  Floria.Raster.Types,
  Floria.Raster.Path,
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

implementation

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
  style, fillStyle, strokeStyle: TSVGStyleRecord;
  serverId: string;
  gradElem: TSVGElement;
  fillGrad, strokeGrad: TSVGGradientElement;
  localBBox: TSVGRect;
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
  rasterPath := TFloriaRasterPath.Create();
  try
    rasterPath.ImportSVGPathData(pathData, TFloriaRasterMatrix.FromSVGMatrix(AMatrix));
    if rasterPath.Count = 0 then Exit;

    if Assigned(fillGrad) then
      cpuCanvas.RenderPathGradient(rasterPath, style, fillGrad, localBBox, AMatrix, False, avgScale)
    else if (style.Fill.Kind <> pkNone) and (style.FillOpacity > 0.0) then
    begin
      fillStyle := style;
      fillStyle.Stroke.Kind := pkNone;
      cpuCanvas.RenderPath(rasterPath, fillStyle, avgScale);
    end;

    if Assigned(strokeGrad) and (style.StrokeWidth > 0.0) and (style.StrokeOpacity > 0.0) then
      cpuCanvas.RenderPathGradient(rasterPath, style, strokeGrad, localBBox, AMatrix, True, avgScale)
    else if (style.Stroke.Kind <> pkNone) and (style.StrokeWidth > 0.0) and (style.StrokeOpacity > 0.0) then
    begin
      strokeStyle := style;
      strokeStyle.Fill.Kind := pkNone;
      cpuCanvas.RenderPath(rasterPath, strokeStyle, avgScale);
    end;
  finally
    rasterPath.Free();
  end;
end;

end.
