{ ************************************************************************** }
{                                                                          }
{   Floria Toolkit — Unified 2D Graphics Canvas & Bitmap                   }
{                                                                          }
{   Copyright (c) 2026 Dio Affriza                                         }
{   SPDX-License-Identifier: MPL-2.0                                       }
{                                                                          }
{ ************************************************************************** }

unit Floria.Toolkit.Canvas;


interface

uses
  Math, SysUtils,
  Floria.Font,
  Floria.Image.Core,
  Floria.Image.BMP, Floria.Image.PNG, Floria.Image.JPEG,
  Floria.Image.WebP, Floria.Image.GIF,
  Floria.SVG.Rasterizer,
  Floria.Canvas,
  Floria.Canvas.CPU,
  Floria.Canvas.GL,
  Floria.Toolkit.Types;

type
  TFtCanvas    = Floria.Canvas.TFloriaCanvas;
  TFtCanvasCPU = Floria.Canvas.CPU.TFloriaCanvasCPU;
  TFtCanvasGL  = Floria.Canvas.GL.TFloriaCanvasGL;
  TFtClipRect  = Floria.Canvas.TFtClipRect;
  TFtBitmap    = Floria.Image.Core.TFloriaImage;

function FtBitmapCreateFromSVG(const ASVGContent: string; AWidth, AHeight: Int32): TFloriaImage;
function FtBitmapCreateFromSVGFile(const AFilePath: string; AWidth, AHeight: Int32): TFloriaImage;
procedure FtCanvasDrawRect(ACanvas: TFloriaCanvas; const ARect: TFtRect; const AColor: TFtColor);
procedure FtCanvasDrawRoundedRect(ACanvas: TFloriaCanvas; const ARect: TFtRect; Radius: Float64; const AColor: TFtColor);
procedure FtCanvasDrawText(ACanvas: TFloriaCanvas; X, Y: Float64; const AText: string; R, G, B: Float64; AFont: Pointer = nil);
procedure FtCanvasDrawTextLeft(ACanvas: TFloriaCanvas; X, Y, W, H: Float64; const AText: string; R, G, B: Float64; AFont: Pointer = nil);
procedure FtCanvasDrawTextCentered(ACanvas: TFloriaCanvas; X, Y, W, H: Int32; const AText: string; R, G, B: Float64; AFont: Pointer = nil);
procedure FtCanvasDrawSVG(ACanvas: TFloriaCanvas; X, Y, W, H: Float64; const ASVGContent: string);
procedure FtCanvasDrawSVGString(ACanvas: TFloriaCanvas; X, Y, W, H: Float64; const ASVGContent: string);

// Draws intact AText once and overlays clip-masked selection highlights per BiDi run
procedure FtDrawSelectedTextLine(Canvas: TFtCanvas; AX, AY: Float64; const AText: string;
                                 AFont: TFtFont; const ALayout: TFloriaTextLayout;
                                 ASelStart, ASelEnd: Int32;
                                 ABoxTop, ABoxHeight, ABoxRadius: Float64;
                                 ATextR, ATextG, ATextB, AAccentR, AAccentG, AAccentB: Float64);

implementation

function FtBitmapCreateFromSVG(const ASVGContent: string; AWidth, AHeight: Int32): TFloriaImage;
begin
  Result := TFloriaSVGRenderer.RenderStringToImage(ASVGContent, AWidth, AHeight);
end;

function FtBitmapCreateFromSVGFile(const AFilePath: string; AWidth, AHeight: Int32): TFloriaImage;
begin
  Result := TFloriaSVGRenderer.RenderFileToImage(AFilePath, AWidth, AHeight);
end;

procedure FtCanvasDrawRect(ACanvas: TFloriaCanvas; const ARect: TFtRect; const AColor: TFtColor);
begin
  ACanvas.DrawRect(ARect.Left, ARect.Top, ARect.Width, ARect.Height, AColor.R, AColor.G, AColor.B, AColor.A);
end;

procedure FtCanvasDrawRoundedRect(ACanvas: TFloriaCanvas; const ARect: TFtRect; Radius: Float64; const AColor: TFtColor);
begin
  ACanvas.DrawRoundedRect(ARect.Left, ARect.Top, ARect.Width, ARect.Height, Radius, AColor.R, AColor.G, AColor.B, AColor.A);
end;

procedure FtCanvasDrawText(ACanvas: TFloriaCanvas; X, Y: Float64; const AText: string; R, G, B: Float64; AFont: Pointer);
var
  f: TFtFont;
begin
  if Assigned(AFont) and (TObject(AFont) is TFtFont) then
    f := TFtFont(AFont)
  else
    f := FtGetSystemFont();
  ACanvas.DrawText(X, Y, AText, f, R, G, B);
end;

procedure FtCanvasDrawTextLeft(ACanvas: TFloriaCanvas; X, Y, W, H: Float64; const AText: string; R, G, B: Float64; AFont: Pointer);
var
  f: TFtFont;
begin
  if Assigned(AFont) and (TObject(AFont) is TFtFont) then
    f := TFtFont(AFont)
  else
    f := FtGetSystemFont();
  ACanvas.DrawTextLeft(X, Y, W, H, AText, f, R, G, B);
end;

procedure FtCanvasDrawTextCentered(ACanvas: TFloriaCanvas; X, Y, W, H: Int32; const AText: string; R, G, B: Float64; AFont: Pointer);
var
  f: TFtFont;
begin
  if Assigned(AFont) and (TObject(AFont) is TFtFont) then
    f := TFtFont(AFont)
  else
    f := FtGetSystemFont();
  ACanvas.DrawTextCentered(X, Y, W, H, AText, f, R, G, B);
end;

procedure FtCanvasDrawSVG(ACanvas: TFloriaCanvas; X, Y, W, H: Float64; const ASVGContent: string);
begin
  TFloriaSVGRenderer.RenderString(ACanvas, ASVGContent, X, Y, W, H);
end;

procedure FtCanvasDrawSVGString(ACanvas: TFloriaCanvas; X, Y, W, H: Float64; const ASVGContent: string);
begin
  TFloriaSVGRenderer.RenderString(ACanvas, ASVGContent, X, Y, W, H);
end;

procedure FtDrawSelectedTextLine(Canvas: TFtCanvas; AX, AY: Float64; const AText: string;
                                 AFont: TFtFont; const ALayout: TFloriaTextLayout;
                                 ASelStart, ASelEnd: Int32;
                                 ABoxTop, ABoxHeight, ABoxRadius: Float64;
                                 ATextR, ATextG, ATextB, AAccentR, AAccentG, AAccentB: Float64);
var
  Spans: TFloriaTextSpanArray;
  I: Int32;
  BoxX, BoxW: Float64;
begin
  if AText = '' then Exit;
  Canvas.DrawText(AX, AY, AText, AFont, ATextR, ATextG, ATextB);
  if ASelEnd <= ASelStart then Exit;

  Spans := FloriaLayoutGetSelectionSpans(ALayout, ASelStart, ASelEnd);
  for I := 0 to High(Spans) do
  begin
    BoxX := AX + Spans[I].Left;
    BoxW := Spans[I].Right - Spans[I].Left;
    if BoxW <= 0.0 then Continue;

    Canvas.DrawRoundedRect(BoxX, ABoxTop, BoxW, ABoxHeight, ABoxRadius,
                           AAccentR, AAccentG, AAccentB, 0.85);

    Canvas.PushClipRect(Round(BoxX), Round(ABoxTop), Math.Max(1, Ceil(BoxW)), Ceil(ABoxHeight));
    try
      Canvas.DrawText(AX, AY, AText, AFont, 1.0, 1.0, 1.0);
    finally
      Canvas.PopClipRect();
    end;
  end;
end;

end.
