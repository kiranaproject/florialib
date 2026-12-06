{ ************************************************************************** }
{                                                                          }
{   Floria Toolkit — Unified 2D Graphics Canvas & Bitmap                   }
{                                                                          }
{   Copyright (c) 2026 Dio Affriza                                         }
{   SPDX-License-Identifier: MPL-2.0                                       }
{                                                                          }
{ ************************************************************************** }

unit Floria.Toolkit.Canvas;

{$mode objfpc}{$H+}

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

  TFtBitmapHelper = class helper for TFloriaImage
  public
    class function CreateFromSVG(const ASVGContent: string; AWidth, AHeight: Integer): TFloriaImage; static;
    class function CreateFromSVGFile(const AFilePath: string; AWidth, AHeight: Integer): TFloriaImage; static;
  end;

  TFtCanvasHelper = class helper for TFloriaCanvas
  public
    procedure DrawRect(const ARect: TFtRect; const AColor: TFtColor); overload;
    procedure DrawRoundedRect(const ARect: TFtRect; Radius: Double; const AColor: TFtColor); overload;
    procedure DrawText(X, Y: Double; const AText: string; R, G, B: Double; AFont: Pointer = nil); overload;
    procedure DrawTextLeft(X, Y, W, H: Double; const AText: string; R, G, B: Double; AFont: Pointer = nil); overload;
    procedure DrawTextCentered(X, Y, W, H: Integer; const AText: string; R, G, B: Double; AFont: Pointer = nil); overload;
    procedure DrawSVG(X, Y, W, H: Double; const ASVGContent: string);
    procedure DrawSVGString(X, Y, W, H: Double; const ASVGContent: string);
  end;

// Draws intact AText once and overlays clip-masked selection highlights per BiDi run
procedure FtDrawSelectedTextLine(Canvas: TFtCanvas; AX, AY: Double; const AText: string;
                                 AFont: TFtFont; const ALayout: TFloriaTextLayout;
                                 ASelStart, ASelEnd: Integer;
                                 ABoxTop, ABoxHeight, ABoxRadius: Double;
                                 ATextR, ATextG, ATextB, AAccentR, AAccentG, AAccentB: Double);

implementation

class function TFtBitmapHelper.CreateFromSVG(const ASVGContent: string; AWidth, AHeight: Integer): TFloriaImage;
begin
  Result := TFloriaSVGRenderer.RenderStringToImage(ASVGContent, AWidth, AHeight);
end;

class function TFtBitmapHelper.CreateFromSVGFile(const AFilePath: string; AWidth, AHeight: Integer): TFloriaImage;
begin
  Result := TFloriaSVGRenderer.RenderFileToImage(AFilePath, AWidth, AHeight);
end;

procedure TFtCanvasHelper.DrawRect(const ARect: TFtRect; const AColor: TFtColor);
begin
  DrawRect(ARect.Left, ARect.Top, ARect.Width, ARect.Height, AColor.R, AColor.G, AColor.B, AColor.A);
end;

procedure TFtCanvasHelper.DrawRoundedRect(const ARect: TFtRect; Radius: Double; const AColor: TFtColor);
begin
  DrawRoundedRect(ARect.Left, ARect.Top, ARect.Width, ARect.Height, Radius, AColor.R, AColor.G, AColor.B, AColor.A);
end;

procedure TFtCanvasHelper.DrawText(X, Y: Double; const AText: string; R, G, B: Double; AFont: Pointer);
var
  f: TFtFont;
begin
  if Assigned(AFont) and (TObject(AFont) is TFtFont) then
    f := TFtFont(AFont)
  else
    f := FtGetSystemFont();
  DrawText(X, Y, AText, f, R, G, B);
end;

procedure TFtCanvasHelper.DrawTextLeft(X, Y, W, H: Double; const AText: string; R, G, B: Double; AFont: Pointer);
var
  f: TFtFont;
begin
  if Assigned(AFont) and (TObject(AFont) is TFtFont) then
    f := TFtFont(AFont)
  else
    f := FtGetSystemFont();
  DrawTextLeft(X, Y, W, H, AText, f, R, G, B);
end;

procedure TFtCanvasHelper.DrawTextCentered(X, Y, W, H: Integer; const AText: string; R, G, B: Double; AFont: Pointer);
var
  f: TFtFont;
begin
  if Assigned(AFont) and (TObject(AFont) is TFtFont) then
    f := TFtFont(AFont)
  else
    f := FtGetSystemFont();
  DrawTextCentered(X, Y, W, H, AText, f, R, G, B);
end;

procedure TFtCanvasHelper.DrawSVG(X, Y, W, H: Double; const ASVGContent: string);
begin
  TFloriaSVGRenderer.RenderString(Self, ASVGContent, X, Y, W, H);
end;

procedure TFtCanvasHelper.DrawSVGString(X, Y, W, H: Double; const ASVGContent: string);
begin
  TFloriaSVGRenderer.RenderString(Self, ASVGContent, X, Y, W, H);
end;

procedure FtDrawSelectedTextLine(Canvas: TFtCanvas; AX, AY: Double; const AText: string;
                                 AFont: TFtFont; const ALayout: TFloriaTextLayout;
                                 ASelStart, ASelEnd: Integer;
                                 ABoxTop, ABoxHeight, ABoxRadius: Double;
                                 ATextR, ATextG, ATextB, AAccentR, AAccentG, AAccentB: Double);
var
  Spans: TFloriaTextSpanArray;
  I: Integer;
  BoxX, BoxW: Double;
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
