unit Floria.Raster.Span;

// Floria.Raster.Span
// ==================
// Bilinear BGRA image sampling and rectangle/sub-rectangle blitting onto
// TFloriaRasterBuffer with opacity modulation and blend-mode support.

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Math,
  Floria.Blend,
  Floria.Image.Core,
  Floria.Raster.Blend;

// Nearest/exact 1:1 blit with opacity and blend mode within destination clip box.
procedure FloriaBlitImageClipped(const ADst: TFloriaRasterBuffer; ASrc: TFloriaImage;
  const DstX, DstY, ClipX1, ClipY1, ClipX2, ClipY2: Integer;
  const AOpacity: Double; const ABlendMode: TFloriaBlendMode);

// Bilinear sub-rectangle blit mapping SrcRect -> (DstX, DstY, DstW, DstH).
procedure FloriaBlitImageBilinear(const ADst: TFloriaRasterBuffer; ASrc: TFloriaImage;
  const DstX, DstY, DstW, DstH: Double;
  const SrcX, SrcY, SrcW, SrcH: Integer;
  const ClipX1, ClipY1, ClipX2, ClipY2: Integer;
  const AOpacity: Double; const ABlendMode: TFloriaBlendMode);

implementation

function MulByteDiv255(const A, B: Integer): Byte; inline;
var
  T: Integer;
begin
  T := A * B + 128;
  Result := Byte((T + (T shr 8)) shr 8);
end;

function SampleSrcPremul(const Pix: PBgraPixel; const IsPremul: Boolean;
  const GlobalAlpha: Integer): TBlendPixel; inline;
var
  SA: Integer;
begin
  if IsPremul then
  begin
    if GlobalAlpha >= 255 then
    begin
      Result.B := Pix^.B;
      Result.G := Pix^.G;
      Result.R := Pix^.R;
      Result.A := Pix^.A;
    end
    else
    begin
      Result.B := MulByteDiv255(Pix^.B, GlobalAlpha);
      Result.G := MulByteDiv255(Pix^.G, GlobalAlpha);
      Result.R := MulByteDiv255(Pix^.R, GlobalAlpha);
      Result.A := MulByteDiv255(Pix^.A, GlobalAlpha);
    end;
  end
  else
  begin
    SA := Pix^.A;
    if GlobalAlpha < 255 then
      SA := (SA * GlobalAlpha + 127) div 255;
    if SA = 0 then
    begin
      Result.B := 0; Result.G := 0; Result.R := 0; Result.A := 0;
    end
    else
    begin
      Result.B := Byte((Integer(Pix^.B) * SA + 127) div 255);
      Result.G := Byte((Integer(Pix^.G) * SA + 127) div 255);
      Result.R := Byte((Integer(Pix^.R) * SA + 127) div 255);
      Result.A := Byte(SA);
    end;
  end;
end;

procedure FloriaBlitImageClipped(const ADst: TFloriaRasterBuffer; ASrc: TFloriaImage;
  const DstX, DstY, ClipX1, ClipY1, ClipX2, ClipY2: Integer;
  const AOpacity: Double; const ABlendMode: TFloriaBlendMode);
var
  MinX, MaxX, MinY, MaxY, X, Y, SrcX0, SrcY, GlobalAlpha: Integer;
  SrcRow, DstRow: PBgraPixel;
  SpanBuf: array of TBlendPixel;
  SpanW, I: Integer;
  SrcPremul: Boolean;
begin
  if not ADst.IsValid() or not Assigned(ASrc) or
     (ASrc.Width <= 0) or (ASrc.Height <= 0) or (ASrc.PixelBuffer = nil) then Exit;
  if AOpacity <= 0.0 then Exit;

  MinX := Max(DstX, Max(ClipX1, 0));
  MaxX := Min(DstX + ASrc.Width - 1, Min(ClipX2 - 1, ADst.Width - 1));
  MinY := Max(DstY, Max(ClipY1, 0));
  MaxY := Min(DstY + ASrc.Height - 1, Min(ClipY2 - 1, ADst.Height - 1));
  if (MinX > MaxX) or (MinY > MaxY) then Exit;

  GlobalAlpha := Round(EnsureRange(AOpacity, 0.0, 1.0) * 255.0);
  if GlobalAlpha = 0 then Exit;

  SrcX0 := MinX - DstX;
  SpanW := MaxX - MinX + 1;
  SetLength(SpanBuf, SpanW);
  SrcPremul := ASrc.IsPremultiplied;

  for Y := MinY to MaxY do
  begin
    SrcY := Y - DstY;
    SrcRow := PBgraPixel(PByte(ASrc.PixelBuffer) + (PtrInt(SrcY) * PtrInt(ASrc.Stride)) + (SrcX0 * 4));
    DstRow := PBgraPixel(PByte(ADst.Data) + (PtrInt(Y) * PtrInt(ADst.Stride)) + (MinX * 4));

    for I := 0 to SpanW - 1 do
    begin
      SpanBuf[I] := SampleSrcPremul(SrcRow, SrcPremul, GlobalAlpha);
      Inc(SrcRow);
    end;

    FloriaBlendScanline(PBlendPixel(DstRow), @SpanBuf[0], SpanW, ABlendMode, 255);
  end;
end;

procedure FloriaBlitImageBilinear(const ADst: TFloriaRasterBuffer; ASrc: TFloriaImage;
  const DstX, DstY, DstW, DstH: Double;
  const SrcX, SrcY, SrcW, SrcH: Integer;
  const ClipX1, ClipY1, ClipX2, ClipY2: Integer;
  const AOpacity: Double; const ABlendMode: TFloriaBlendMode);
var
  MinX, MaxX, MinY, MaxY, X, Y, SpanW, I, GlobalAlpha: Integer;
  SX0, SY0, SX1, SY1, MaxSX, MaxSY: Integer;
  ScaleX, ScaleY, U, V, Fx, Fy: Double;
  W00, W10, W01, W11: Double;
  P00, P10, P01, P11: TBlendPixel;
  Raw00, Raw10, Raw01, Raw11: PBgraPixel;
  Row0, Row1: PByte;
  DstRow: PBlendPixel;
  SpanBuf: array of TBlendPixel;
  SrcPremul: Boolean;
  ImgStride: Integer;
  BR, BG, BB, BA: Integer;
begin
  if not ADst.IsValid() or not Assigned(ASrc) or
     (ASrc.Width <= 0) or (ASrc.Height <= 0) or (ASrc.PixelBuffer = nil) then Exit;
  if (DstW <= 0.0) or (DstH <= 0.0) or (SrcW <= 0) or (SrcH <= 0) or (AOpacity <= 0.0) then Exit;

  GlobalAlpha := Round(EnsureRange(AOpacity, 0.0, 1.0) * 255.0);
  if GlobalAlpha = 0 then Exit;

  MinX := Max(Floor(DstX), Max(ClipX1, 0));
  MaxX := Min(Ceil(DstX + DstW) - 1, Min(ClipX2 - 1, ADst.Width - 1));
  MinY := Max(Floor(DstY), Max(ClipY1, 0));
  MaxY := Min(Ceil(DstY + DstH) - 1, Min(ClipY2 - 1, ADst.Height - 1));
  if (MinX > MaxX) or (MinY > MaxY) then Exit;

  MaxSX := Min(SrcX + SrcW - 1, ASrc.Width - 1);
  MaxSY := Min(SrcY + SrcH - 1, ASrc.Height - 1);
  if (MaxSX < SrcX) or (MaxSY < SrcY) then Exit;

  ScaleX := SrcW / DstW;
  ScaleY := SrcH / DstH;
  SpanW := MaxX - MinX + 1;
  SetLength(SpanBuf, SpanW);
  SrcPremul := ASrc.IsPremultiplied;
  ImgStride := ASrc.Stride;

  for Y := MinY to MaxY do
  begin
    V := SrcY + (Y + 0.5 - DstY) * ScaleY - 0.5;
    SY0 := EnsureRange(Floor(V), SrcY, MaxSY);
    SY1 := Min(SY0 + 1, MaxSY);
    Fy := EnsureRange(V - Floor(V), 0.0, 1.0);

    Row0 := PByte(ASrc.PixelBuffer) + (PtrInt(SY0) * PtrInt(ImgStride));
    Row1 := PByte(ASrc.PixelBuffer) + (PtrInt(SY1) * PtrInt(ImgStride));

    for I := 0 to SpanW - 1 do
    begin
      X := MinX + I;
      U := SrcX + (X + 0.5 - DstX) * ScaleX - 0.5;
      SX0 := EnsureRange(Floor(U), SrcX, MaxSX);
      SX1 := Min(SX0 + 1, MaxSX);
      Fx := EnsureRange(U - Floor(U), 0.0, 1.0);

      Raw00 := PBgraPixel(Row0 + SX0 * 4);
      Raw10 := PBgraPixel(Row0 + SX1 * 4);
      Raw01 := PBgraPixel(Row1 + SX0 * 4);
      Raw11 := PBgraPixel(Row1 + SX1 * 4);

      P00 := SampleSrcPremul(Raw00, SrcPremul, GlobalAlpha);
      P10 := SampleSrcPremul(Raw10, SrcPremul, GlobalAlpha);
      P01 := SampleSrcPremul(Raw01, SrcPremul, GlobalAlpha);
      P11 := SampleSrcPremul(Raw11, SrcPremul, GlobalAlpha);

      W00 := (1.0 - Fx) * (1.0 - Fy);
      W10 := Fx * (1.0 - Fy);
      W01 := (1.0 - Fx) * Fy;
      W11 := Fx * Fy;

      BR := Round(P00.R * W00 + P10.R * W10 + P01.R * W01 + P11.R * W11);
      BG := Round(P00.G * W00 + P10.G * W10 + P01.G * W01 + P11.G * W11);
      BB := Round(P00.B * W00 + P10.B * W10 + P01.B * W01 + P11.B * W11);
      BA := Round(P00.A * W00 + P10.A * W10 + P01.A * W01 + P11.A * W11);

      SpanBuf[I].R := Byte(EnsureRange(BR, 0, 255));
      SpanBuf[I].G := Byte(EnsureRange(BG, 0, 255));
      SpanBuf[I].B := Byte(EnsureRange(BB, 0, 255));
      SpanBuf[I].A := Byte(EnsureRange(BA, 0, 255));
    end;

    DstRow := PBlendPixel(PByte(ADst.Data) + (PtrInt(Y) * PtrInt(ADst.Stride)) + (MinX * 4));
    FloriaBlendScanline(DstRow, @SpanBuf[0], SpanW, ABlendMode, 255);
  end;
end;

end.
