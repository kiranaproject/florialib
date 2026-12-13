unit Floria.Toolkit.Widget.Images;


interface

uses
  SysUtils, Classes, Math, Streams,
  Floria.SVG.DOM,
  Floria.SVG.Parser,
  Floria.SVG.Rasterizer,
  Floria.Canvas.CPU,
  Floria.Toolkit.Canvas,
  Floria.Image.Core,
  Floria.Image.BMP,
  Floria.Image.PNG,
  Floria.Image.GIF,
  Floria.Image.JPEG,
  Floria.Image.WebP,
  Floria.Toolkit.Widget,
  Floria.Toolkit.Types,
  Floria.Toolkit.Animation,
  Floria.Toolkit.Theme,
  Floria.Toolkit.CSS;

type
  TFtImageScaleMode = Floria.Toolkit.Types.TFtImageScaleMode;

const
  ftismFit     = Floria.Toolkit.Types.ftismFit;
  ftismStretch = Floria.Toolkit.Types.ftismStretch;
  ftismCenter  = Floria.Toolkit.Types.ftismCenter;
  ftismNone    = Floria.Toolkit.Types.ftismNone;

type

  TFtImage = class(TFtWidget)
  private
    FBitmap: TFloriaImage;
    FOwnsBitmap: Boolean;
    FScaleMode: TFtImageScaleMode;
    FSVGDoc: TSVGDocument;
    FCachedSVG: TFloriaImage;
    FCachedSVGWidth: Int32;
    FCachedSVGHeight: Int32;
    FAnimatedImage: TFloriaAnimatedImage;
    FCurrentFrameIndex: Int32;
    FIsPlaying: Boolean;
    FAutoPlay: Boolean;
    FAnimStartTick: UInt64;
    FPausedOffset: UInt64;
    procedure SetScaleMode(AValue: TFtImageScaleMode);
    procedure SetCurrentFrame(AValue: Int32);
    procedure SetAutoPlay(AValue: Boolean);
    function GetBitmap(): TFloriaImage;
    function GetFrameCount(): Int32;
    procedure ClearImage();
  protected
    procedure SetVisible(AValue: Boolean); override;
  public
    constructor Create(AParent: TFtWidget); reintroduce;
    constructor CreateBoundsWithFile(AParent: TFtWidget; AX, AY, AW, AH: Int32; const AFilePath: string = ''); reintroduce;
    destructor Destroy(); override;

    procedure LoadFromFile(const AFilePath: string);
    procedure LoadFromMemory(AData: Pointer; ASize: Int32);
    procedure LoadAnimationFromFile(const AFilePath: string);
    procedure LoadAnimationFromMemory(AData: Pointer; ASize: Int32);
    procedure LoadSVGFromFile(const AFilePath: string);
    procedure LoadSVGFromString(const ASVGContent: string);
    procedure SetBitmap(ABitmap: TFloriaImage; AOwnsBitmap: Boolean = False);
    procedure InvalidateSVGCache();

    procedure Play();
    procedure Pause();
    procedure Stop();

    procedure Draw(ACanvas: TFtCanvas); override;
    function GetElementType(): string; override;

    property Bitmap: TFloriaImage read GetBitmap;
    property Image: TFloriaImage read GetBitmap;
    property AnimatedImage: TFloriaAnimatedImage read FAnimatedImage;
    property SVGDocument: TSVGDocument read FSVGDoc;
    property OwnsBitmap: Boolean read FOwnsBitmap write FOwnsBitmap;
    property ScaleMode: TFtImageScaleMode read FScaleMode write SetScaleMode;
    property IsPlaying: Boolean read FIsPlaying;
    property AutoPlay: Boolean read FAutoPlay write SetAutoPlay;
    property CurrentFrame: Int32 read FCurrentFrameIndex write SetCurrentFrame;
    property FrameCount: Int32 read GetFrameCount;
  end;

implementation

procedure TFtImage.InvalidateSVGCache();
begin
  if Assigned(FCachedSVG) then
  begin
    FCachedSVG := nil;
    FCachedSVG := nil;
  end;
  FCachedSVGWidth := 0;
  FCachedSVGHeight := 0;
end;

procedure TFtImage.SetScaleMode(AValue: TFtImageScaleMode);
begin
  if FScaleMode <> AValue then
  begin
    FScaleMode := AValue;
    InvalidateSVGCache();
    Invalidate();
  end;
end;

procedure TFtImage.SetCurrentFrame(AValue: Int32);
begin
  if Assigned(FSVGDoc) and FSVGDoc.HasAnimation() then
  begin
    if AValue < 0 then AValue := 0;
    FCurrentFrameIndex := AValue;
    FSVGDoc.SetCurrentTime(AValue / 60.0);
    InvalidateSVGCache();
    Invalidate();
    Exit;
  end;

  if not Assigned(FAnimatedImage) or (FAnimatedImage.FrameCount() = 0) then Exit;
  if AValue < 0 then AValue := 0;
  if AValue >= FAnimatedImage.FrameCount() then AValue := FAnimatedImage.FrameCount() - 1;
  if FCurrentFrameIndex <> AValue then
  begin
    FCurrentFrameIndex := AValue;
    Invalidate();
  end;
end;

procedure TFtImage.SetAutoPlay(AValue: Boolean);
begin
  if FAutoPlay <> AValue then
  begin
    FAutoPlay := AValue;
    if (Assigned(FAnimatedImage) and (FAnimatedImage.FrameCount() > 1)) or
       (Assigned(FSVGDoc) and FSVGDoc.HasAnimation()) then
    begin
      if FAutoPlay and not FIsPlaying then
        Play()
      else if not FAutoPlay and FIsPlaying then
        Pause();
    end;
  end;
end;

function TFtImage.GetFrameCount(): Int32;
begin
  if Assigned(FAnimatedImage) then
    Result := FAnimatedImage.FrameCount()
  else if Assigned(FSVGDoc) and FSVGDoc.HasAnimation() then
  begin
    if FSVGDoc.GetAnimationDuration() > 0.0 then
      Result := Max(1, Round(FSVGDoc.GetAnimationDuration() * 60.0))
    else
      Result := 60;
  end
  else if Assigned(FBitmap) or Assigned(FSVGDoc) then
    Result := 1
  else
    Result := 0;
end;

procedure TFtImage.SetVisible(AValue: Boolean);
begin
  inherited SetVisible(AValue);
  if not AValue then
  begin
    if FIsPlaying then
      FtGetAnimator().UnregisterContinuous(Self);
  end
  else
  begin
    if FIsPlaying then
      FtGetAnimator().RegisterContinuous(Self);
  end;
end;

procedure TFtImage.ClearImage();
begin
  Stop();
  InvalidateSVGCache();
  if Assigned(FAnimatedImage) then
  begin
    FAnimatedImage := nil;
    FAnimatedImage := nil;
  end;
  FCurrentFrameIndex := 0;
  FAnimStartTick := 0;
  FPausedOffset := 0;

  if FOwnsBitmap and Assigned(FBitmap) then
  begin
    FBitmap := nil;
    FBitmap := nil;
  end
  else
    FBitmap := nil;

  if Assigned(FSVGDoc) then
  begin
    FSVGDoc := nil;
    FSVGDoc := nil;
  end;
end;

procedure TFtImage.Play();
begin
  if not ((Assigned(FAnimatedImage) and (FAnimatedImage.FrameCount() > 1)) or
          (Assigned(FSVGDoc) and FSVGDoc.HasAnimation())) then Exit;
  if FIsPlaying then Exit;

  FAnimStartTick := GetTickCount64() - FPausedOffset;
  FIsPlaying := True;
  if Showing then
    FtGetAnimator().RegisterContinuous(Self);
  Invalidate();
end;

procedure TFtImage.Pause();
begin
  if not FIsPlaying then Exit;
  FPausedOffset := GetTickCount64() - FAnimStartTick;
  FIsPlaying := False;
  FtGetAnimator().UnregisterContinuous(Self);
  Invalidate();
end;

procedure TFtImage.Stop();
begin
  if FIsPlaying then
  begin
    FIsPlaying := False;
    FtGetAnimator().UnregisterContinuous(Self);
  end;
  FPausedOffset := 0;
  FCurrentFrameIndex := 0;
  if Assigned(FSVGDoc) and FSVGDoc.HasAnimation() then
  begin
    FSVGDoc.ResetAnimation();
    InvalidateSVGCache();
  end;
  Invalidate();
end;

function TFtImage.GetBitmap(): TFloriaImage;
begin
  if Assigned(FAnimatedImage) and (FAnimatedImage.FrameCount() > 0) then
    Exit(FAnimatedImage.GetCompositedFrame(FCurrentFrameIndex));

  if (FBitmap = nil) and Assigned(FSVGDoc) then
  begin
    if Assigned(FCachedSVG) then
      Exit(FCachedSVG);
    FBitmap := TFloriaSVGRenderer.RenderToImage(FSVGDoc, Width, Height);
    FOwnsBitmap := True;
  end;
  Result := FBitmap;
end;

constructor TFtImage.Create(AParent: TFtWidget);
begin
  CreateBoundsWithFile(AParent, 0, 0, 0, 0, '');
end;

constructor TFtImage.CreateBoundsWithFile(AParent: TFtWidget; AX, AY, AW, AH: Int32; const AFilePath: string = '');
begin
  inherited Create(AParent);
  X := AX;
  Y := AY;
  Width := AW;
  Height := AH;
  FBitmap := nil;
  FOwnsBitmap := False;
  FSVGDoc := nil;
  FCachedSVG := nil;
  FCachedSVGWidth := 0;
  FCachedSVGHeight := 0;
  FAnimatedImage := nil;
  FCurrentFrameIndex := 0;
  FIsPlaying := False;
  FAutoPlay := True;
  FAnimStartTick := 0;
  FPausedOffset := 0;
  FScaleMode := ftismFit;

  if AFilePath <> '' then
    LoadFromFile(AFilePath);
end;

destructor TFtImage.Destroy();
begin
  ClearImage();
  inherited Destroy();
end;

procedure TFtImage.LoadFromFile(const AFilePath: string);
var
  FS: TFileInputStream;
  AnimFmt: TFloriaImageFormat;
begin
  ClearImage();
  if not FileExists(AFilePath) then Exit;

  if LowerCase(ExtractFileExt(AFilePath)) = '.svg' then
  begin
    LoadSVGFromFile(AFilePath);
    Exit;
  end;

  AnimFmt := fifUnknown;
  try
    FS := TFileInputStream.Create(AFilePath);
    try
      AnimFmt := DetectAnimationFormat(FS);
    finally
      FS.Close();
      FS := nil;
    end;
  except
    AnimFmt := fifUnknown;
  end;

  if AnimFmt in [fifGIF, fifPNG] then
  begin
    try
      FAnimatedImage := TFloriaAnimatedImage.CreateFromFile(AFilePath);
      if FAnimatedImage.FrameCount() > 1 then
      begin
        FCurrentFrameIndex := 0;
        if FAutoPlay then
          Play()
        else
          Invalidate();
        Exit;
      end
      else if FAnimatedImage.FrameCount() = 1 then
      begin
        FBitmap := FAnimatedImage.GetCompositedFrame(0).Clone();
        FOwnsBitmap := True;
        FAnimatedImage := nil;
        FAnimatedImage := nil;
        Invalidate();
        Exit;
      end
      else
      begin
        FAnimatedImage := nil;
        FAnimatedImage := nil;
      end;
    except
      if Assigned(FAnimatedImage) then
      begin
        FAnimatedImage := nil;
        FAnimatedImage := nil;
      end;
    end;
  end;

  FBitmap := TFloriaImage.CreateFromFile(AFilePath);
  FOwnsBitmap := True;
  Invalidate();
end;

procedure TFtImage.LoadFromMemory(AData: Pointer; ASize: Int32);
var
  MS: TMemoryInputStream;
  AnimFmt: TFloriaImageFormat;
  HeaderStr, MemStr: string;
begin
  ClearImage();
  if (AData = nil) or (ASize <= 0) then Exit;

  if ASize >= 4 then
  begin
    SetLength(HeaderStr, Min(ASize, 512));
    Move(PByte(AData)^, PByte(PChar(HeaderStr))^, Length(HeaderStr));
    if (Pos('<svg', LowerCase(HeaderStr)) >= 0) or (Pos('<?xml', LowerCase(HeaderStr)) >= 0) then
    begin
      SetLength(MemStr, ASize);
      Move(PByte(AData)^, PByte(PChar(MemStr))^, ASize);
      LoadSVGFromString(MemStr);
      Exit;
    end;
  end;

  AnimFmt := fifUnknown;
  try
    SetLength(MemStr, ASize);
    Move(PByte(AData)^, PByte(PChar(MemStr))^, ASize);
    MS := TMemoryInputStream.Create(MemStr);
    try
      AnimFmt := DetectAnimationFormat(MS);
    finally
      MS.Close();
      MS := nil;
    end;
  except
    AnimFmt := fifUnknown;
  end;

  if AnimFmt in [fifGIF, fifPNG] then
  begin
    try
      FAnimatedImage := TFloriaAnimatedImage.CreateFromMemory(AData, ASize);
      if FAnimatedImage.FrameCount() > 1 then
      begin
        FCurrentFrameIndex := 0;
        if FAutoPlay then
          Play()
        else
          Invalidate();
        Exit;
      end
      else if FAnimatedImage.FrameCount() = 1 then
      begin
        FBitmap := FAnimatedImage.GetCompositedFrame(0).Clone();
        FOwnsBitmap := True;
        FAnimatedImage := nil;
        FAnimatedImage := nil;
        Invalidate();
        Exit;
      end
      else
      begin
        FAnimatedImage := nil;
        FAnimatedImage := nil;
      end;
    except
      if Assigned(FAnimatedImage) then
      begin
        FAnimatedImage := nil;
        FAnimatedImage := nil;
      end;
    end;
  end;

  FBitmap := TFloriaImage.CreateFromMemory(AData, ASize);
  FOwnsBitmap := True;
  Invalidate();
end;

procedure TFtImage.LoadAnimationFromFile(const AFilePath: string);
begin
  ClearImage();
  if not FileExists(AFilePath) then Exit;

  FAnimatedImage := TFloriaAnimatedImage.CreateFromFile(AFilePath);
  FCurrentFrameIndex := 0;
  if FAutoPlay then
    Play()
  else
    Invalidate();
end;

procedure TFtImage.LoadAnimationFromMemory(AData: Pointer; ASize: Int32);
begin
  ClearImage();
  if (AData = nil) or (ASize <= 0) then Exit;

  FAnimatedImage := TFloriaAnimatedImage.CreateFromMemory(AData, ASize);
  FCurrentFrameIndex := 0;
  if FAutoPlay then
    Play()
  else
    Invalidate();
end;

procedure TFtImage.LoadSVGFromFile(const AFilePath: string);
begin
  ClearImage();
  try
    FSVGDoc := TSVGParser.ParseFile(AFilePath);
  except
    FSVGDoc := nil;
  end;
  if Assigned(FSVGDoc) and FSVGDoc.HasAnimation() and FAutoPlay then
    Play()
  else
    Invalidate();
end;

procedure TFtImage.LoadSVGFromString(const ASVGContent: string);
begin
  ClearImage();
  try
    FSVGDoc := TSVGParser.ParseString(ASVGContent);
  except
    FSVGDoc := nil;
  end;
  if Assigned(FSVGDoc) and FSVGDoc.HasAnimation() and FAutoPlay then
    Play()
  else
    Invalidate();
end;

procedure TFtImage.SetBitmap(ABitmap: TFloriaImage; AOwnsBitmap: Boolean = False);
begin
  ClearImage();
  FBitmap := ABitmap;
  FOwnsBitmap := AOwnsBitmap;
  Invalidate();
end;

function TFtImage.GetElementType(): string;
begin
  Result := 'image';
end;

procedure TFtImage.Draw(ACanvas: TFtCanvas);
var
  st: TFtWidgetStyle;
  drawX, drawY, drawW, drawH: Float64;
  scale, scaleX, scaleY: Float64;
  r: Float64;
  targetW, targetH: Int32;
  imgToDraw: TFloriaImage;
  NowMs, Elapsed: UInt64;
  canvasCPU: TFloriaCanvasCPU;
  animTicked: Boolean;
begin
  if not Visible then Exit;

  st := GetResolvedStyle();
  r := st.BorderRadius;

  // Background if styled
  if st.HasBgColor then
  begin
    if r > 0.0 then
      ACanvas.DrawRoundedRect(X, Y, Width, Height, r, st.BgColor.R, st.BgColor.G, st.BgColor.B, 1.0)
    else
      ACanvas.DrawRect(X, Y, Width, Height, st.BgColor.R, st.BgColor.G, st.BgColor.B);
  end;

  if Assigned(FSVGDoc) then
  begin
    case FScaleMode of
      ftismStretch:
      begin
        drawX := X;
        drawY := Y;
        drawW := Width;
        drawH := Height;
      end;
      ftismCenter:
      begin
        drawW := FSVGDoc.GetIntrinsicWidth();
        drawH := FSVGDoc.GetIntrinsicHeight();
        drawX := X + (Width - drawW) / 2.0;
        drawY := Y + (Height - drawH) / 2.0;
      end;
      ftismNone:
      begin
        drawX := X;
        drawY := Y;
        drawW := FSVGDoc.GetIntrinsicWidth();
        drawH := FSVGDoc.GetIntrinsicHeight();
      end;
      else // ftismFit
      begin
        if (FSVGDoc.GetIntrinsicWidth() > 0.0) and (FSVGDoc.GetIntrinsicHeight() > 0.0) then
        begin
          scaleX := Width / FSVGDoc.GetIntrinsicWidth();
          scaleY := Height / FSVGDoc.GetIntrinsicHeight();
          if scaleX < scaleY then
            scale := scaleX
          else
            scale := scaleY;
          drawW := FSVGDoc.GetIntrinsicWidth() * scale;
          drawH := FSVGDoc.GetIntrinsicHeight() * scale;
        end
        else
        begin
          drawW := Width;
          drawH := Height;
        end;
        drawX := X + (Width - drawW) / 2.0;
        drawY := Y + (Height - drawH) / 2.0;
      end;
    end;

    targetW := Round(drawW);
    targetH := Round(drawH);
    if (targetW > 0) and (targetH > 0) then
    begin
      animTicked := False;
      if Assigned(FSVGDoc) and FSVGDoc.HasAnimation() and FIsPlaying then
      begin
        NowMs := GetTickCount64();
        Elapsed := NowMs - FAnimStartTick;
        if (FSVGDoc.GetAnimationDuration() > 0.0) and (Elapsed >= UInt64(Round(FSVGDoc.GetAnimationDuration() * 1000.0))) then
        begin
          FSVGDoc.SetCurrentTime(FSVGDoc.GetAnimationDuration());
          FIsPlaying := False;
          FtGetAnimator().UnregisterContinuous(Self);
        end
        else
        begin
          FSVGDoc.SetCurrentTime(Elapsed / 1000.0);
        end;
        animTicked := True;
      end;

      if (FCachedSVG = nil) or (FCachedSVGWidth <> targetW) or (FCachedSVGHeight <> targetH) then
      begin
        InvalidateSVGCache();
        FCachedSVG := TFloriaSVGRenderer.RenderToImage(FSVGDoc, targetW, targetH);
        FCachedSVGWidth := targetW;
        FCachedSVGHeight := targetH;
      end
      else if animTicked then
      begin
        FCachedSVG.Clear(0, 0, 0, 0);
        canvasCPU := TFloriaCanvasCPU.Create(FCachedSVG.PixelBuffer, FCachedSVG.Width, FCachedSVG.Height);
        try
          TFloriaSVGRenderer.Render(canvasCPU, FSVGDoc, 0.0, 0.0, targetW, targetH);
        finally
          canvasCPU := nil;
        end;
        FCachedSVG.InvalidateTexture();
      end;

      if Assigned(FCachedSVG) and (FCachedSVG.Width > 0) and (FCachedSVG.Height > 0) then
      begin
        ACanvas.PushClipRect(Round(X), Round(Y), Round(Width), Round(Height));
        try
          ACanvas.DrawImage(drawX, drawY, FCachedSVG, 1.0);
        finally
          ACanvas.PopClipRect();
        end;
      end;
    end;
  end
  else
  begin
    imgToDraw := nil;
    if Assigned(FAnimatedImage) and (FAnimatedImage.FrameCount() > 0) then
    begin
      if FIsPlaying then
      begin
        NowMs := GetTickCount64();
        Elapsed := NowMs - FAnimStartTick;
        if (FAnimatedImage.LoopCount > 0) and (FAnimatedImage.TotalDurationMs > 0) and
           (Elapsed >= UInt64(FAnimatedImage.LoopCount) * FAnimatedImage.TotalDurationMs) then
        begin
          FIsPlaying := False;
          FCurrentFrameIndex := FAnimatedImage.FrameCount() - 1;
          FtGetAnimator().UnregisterContinuous(Self);
        end
        else
        begin
          FCurrentFrameIndex := FAnimatedImage.GetFrameAtTime(Elapsed);
        end;
      end;
      imgToDraw := FAnimatedImage.GetCompositedFrame(FCurrentFrameIndex);
    end
    else if Assigned(FBitmap) and (FBitmap.Width > 0) and (FBitmap.Height > 0) then
      imgToDraw := FBitmap;

    if Assigned(imgToDraw) and (imgToDraw.Width > 0) and (imgToDraw.Height > 0) then
    begin
      case FScaleMode of
        ftismStretch:
        begin
          drawX := X;
          drawY := Y;
          drawW := Width;
          drawH := Height;
        end;
        ftismCenter:
        begin
          drawW := imgToDraw.Width;
          drawH := imgToDraw.Height;
          drawX := X + (Width - drawW) / 2.0;
          drawY := Y + (Height - drawH) / 2.0;
        end;
        ftismNone:
        begin
          drawX := X;
          drawY := Y;
          drawW := imgToDraw.Width;
          drawH := imgToDraw.Height;
        end;
        else // ftismFit
        begin
          scaleX := Width / imgToDraw.Width;
          scaleY := Height / imgToDraw.Height;
          if scaleX < scaleY then
            scale := scaleX
          else
            scale := scaleY;
          drawW := imgToDraw.Width * scale;
          drawH := imgToDraw.Height * scale;
          drawX := Round(X + (Width - drawW) / 2.0);
          drawY := Round(Y + (Height - drawH) / 2.0);
        end;
      end;

      if (Round(drawW) = imgToDraw.Width) and (Round(drawH) = imgToDraw.Height) then
        ACanvas.DrawImage(drawX, drawY, imgToDraw, 1.0)
      else
        ACanvas.DrawImageScaled(drawX, drawY, drawW, drawH, imgToDraw, 1.0);
    end;
  end;

  // Border outline if styled
  if (st.BorderWidth > 0.0) and st.HasBorderColor then
  begin
    if r > 0.0 then
      ACanvas.DrawRoundedRectOutline(X, Y, Width, Height, r, st.BorderWidth, st.BorderColor.R, st.BorderColor.G, st.BorderColor.B, 1.0)
    else
      ACanvas.DrawRect(Round(X), Round(Y), Width, Round(st.BorderWidth), st.BorderColor.R, st.BorderColor.G, st.BorderColor.B);
  end;

  inherited Draw(ACanvas);
end;

end.
