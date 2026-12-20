unit Floria.Toolkit.Backend.WGL;

// Floria.Toolkit.Backend.WGL
// ==========================
// Optional OpenGL (WGL) hardware-accelerated window backend for Floria Toolkit
// on windows-x86_64. Reuses TFtCanvasGL and Floria.GL, and falls back
// automatically to TFtWin32Window CPU GDI presentation when WGL or OpenGL 2.0+
// shader support is unavailable.

interface

{$IFDEF WINDOWS}
uses
  SysUtils, Classes, Math,
  Floria.GL, Floria.Canvas, Floria.Canvas.GL,
  Floria.Win32.User32, Floria.Win32.Wgl,
  Floria.Toolkit.Types, Floria.Toolkit.Canvas, Floria.Toolkit.Window,
  Floria.Toolkit.Theme, Floria.Toolkit.CSS,
  Floria.Toolkit.Backend.Win32;

type
  TFtWGLDrawEvent = procedure(Sender: TObject; AWidth, AHeight: Int32) of object;

  TFtWGLWindow = class(TFtWin32Window)
  private
    FWglDC: Pointer;
    FWglContext: Pointer;
    FHardwareAccelerated: Boolean;
    FGPURendererMode: Boolean;
    FCanvasGL: TFtCanvasGL;
    FSwapInterval: Int32;
    FOnGLDraw: TFtWGLDrawEvent;

    function InitWGL(): Boolean;
    procedure CleanupWGL();
  public
    constructor Create(W, H: Int32; const ATitle: string = ''); reintroduce;
    destructor Destroy(); override;

    function MakeCurrent(): Boolean;
    procedure ReleaseCurrent();
    procedure SetSwapInterval(AInterval: Int32);
    procedure SetHardwareAccelerated(AValue: Boolean); override;
    procedure Repaint(); override;
    procedure Resize(NewW, NewH: Int32; AApplyToBackend: Boolean = True); override;

    property IsHardwareAccelerated: Boolean read FHardwareAccelerated write SetHardwareAccelerated;
    property GPURendererMode: Boolean read FGPURendererMode;
    property CanvasGL: TFtCanvasGL read FCanvasGL;
    property WglContext: Pointer read FWglContext;
    property SwapInterval: Int32 read FSwapInterval write SetSwapInterval;
    property OnGLDraw: TFtWGLDrawEvent read FOnGLDraw write FOnGLDraw;
  end;

function FtWGLIsAvailable(): Boolean;
function FtIsWGLEnabled(): Boolean;
function FtEnableWGLBackend(AEnable: Boolean = True; AForce: Boolean = False): Boolean;
{$ENDIF}

implementation

{$IFDEF WINDOWS}
var
  GWGLEnabled: Boolean = False;

function FtCreateWGLWindow(W, H: Int32; const ATitle: string): TFtCustomWindow;
begin
  Result := TFtWGLWindow.Create(W, H, ATitle);
end;

function FtCreateWin32SoftwareWindow(W, H: Int32; const ATitle: string): TFtCustomWindow;
begin
  Result := TFtWin32Window.Create(W, H, ATitle);
end;

function FtWGLIsAvailable(): Boolean;
begin
  if GetEnvironmentVariable('FT_FORCE_CPU') = '1' then
    Exit(False);
  Result := Win32WglIsAvailable();
end;

function FtIsWGLEnabled(): Boolean;
begin
  Result := GWGLEnabled;
end;

function FtEnableWGLBackend(AEnable: Boolean; AForce: Boolean): Boolean;
begin
  if not AEnable then
  begin
    GWGLEnabled := False;
    FtRegisterWindowFactory(@FtCreateWin32SoftwareWindow);
    Exit(True);
  end;

  if (not AForce) and (not FtWGLIsAvailable()) then
    Exit(False);

  GWGLEnabled := True;
  FtRegisterWindowFactory(@FtCreateWGLWindow);
  Result := True;
end;

{ TFtWGLWindow }

constructor TFtWGLWindow.Create(W, H: Int32; const ATitle: string);
begin
  FWglDC := nil;
  FWglContext := nil;
  FHardwareAccelerated := False;
  FGPURendererMode := False;
  FCanvasGL := nil;
  FSwapInterval := 1;
  FOnGLDraw := nil;

  inherited Create(W, H, ATitle);

  if FtWGLIsAvailable() then
    InitWGL();
end;

destructor TFtWGLWindow.Destroy();
begin
  CleanupWGL();
  inherited Destroy();
end;

function TFtWGLWindow.InitWGL(): Boolean;
var
  gl: TGLEngine;
begin
  Result := False;
  if Hwnd = nil then Exit;
  if not Win32WglIsAvailable() then Exit;

  FWglDC := GetDC(Hwnd);
  if FWglDC = nil then Exit;

  if not Win32WglSetupPixelFormat(FWglDC) then
  begin
    ReleaseDC(Hwnd, FWglDC);
    FWglDC := nil;
    Exit;
  end;

  FWglContext := Win32WglCreateContext(FWglDC);
  if FWglContext = nil then
  begin
    ReleaseDC(Hwnd, FWglDC);
    FWglDC := nil;
    Exit;
  end;

  if not Win32WglMakeCurrent(FWglDC, FWglContext) then
  begin
    CleanupWGL();
    Exit;
  end;

  gl := FloriaGL();
  gl.ReloadSymbols();

  // Require OpenGL 2.0+ shader pipeline for TFtCanvasGL
  if not (gl.Available and Assigned(gl.CreateShader) and Assigned(gl.CreateProgram) and
          Assigned(gl.GenBuffers) and Assigned(gl.UseProgram)) then
  begin
    Win32WglMakeCurrent(nil, nil);
    CleanupWGL();
    Exit;
  end;

  Win32WglSetSwapInterval(FSwapInterval);
  FHardwareAccelerated := True;

  FCanvasGL := TFtCanvasGL.Create(Max(1, Width), Max(1, Height));
  if Assigned(FCanvasGL) then
    FGPURendererMode := True;

  Win32WglMakeCurrent(nil, nil);
  Result := True;
end;

procedure TFtWGLWindow.CleanupWGL();
begin
  if Assigned(FCanvasGL) then
  begin
    if (FWglDC <> nil) and (FWglContext <> nil) then
      Win32WglMakeCurrent(FWglDC, FWglContext);
    FCanvasGL := nil;
  end;
  FGPURendererMode := False;
  FHardwareAccelerated := False;

  if FWglContext <> nil then
  begin
    if Win32WglGetCurrentContext() = FWglContext then
      Win32WglMakeCurrent(nil, nil);
    Win32WglDeleteContext(FWglContext);
    FWglContext := nil;
  end;

  if (FWglDC <> nil) and (Hwnd <> nil) then
  begin
    ReleaseDC(Hwnd, FWglDC);
    FWglDC := nil;
  end;
end;

function TFtWGLWindow.MakeCurrent(): Boolean;
begin
  if (not FHardwareAccelerated) or (FWglDC = nil) or (FWglContext = nil) then
    Exit(False);
  Result := Win32WglMakeCurrent(FWglDC, FWglContext);
end;

procedure TFtWGLWindow.ReleaseCurrent();
begin
  if FHardwareAccelerated then
    Win32WglMakeCurrent(nil, nil);
end;

procedure TFtWGLWindow.SetSwapInterval(AInterval: Int32);
begin
  FSwapInterval := AInterval;
  if MakeCurrent() then
  begin
    Win32WglSetSwapInterval(AInterval);
    ReleaseCurrent();
  end;
end;

procedure TFtWGLWindow.SetHardwareAccelerated(AValue: Boolean);
begin
  if AValue = FHardwareAccelerated then Exit;
  if AValue then
    InitWGL()
  else
    CleanupWGL();
end;

procedure TFtWGLWindow.Resize(NewW, NewH: Int32; AApplyToBackend: Boolean);
begin
  inherited Resize(NewW, NewH, AApplyToBackend);
  if FGPURendererMode and Assigned(FCanvasGL) then
    FCanvasGL.Resize(Max(1, NewW), Max(1, NewH));
end;

procedure TFtWGLWindow.Repaint();
var
  gl: TGLEngine;
  st: TFtWidgetStyle;
  curTheme: TFtTheme;
  themeBg: TFtRgbColor;
  bgRadius, effBgA: Float64;
begin
  if (not FHardwareAccelerated) or (not MakeCurrent()) then
  begin
    inherited Repaint();
    Exit;
  end;

  try
    gl := FloriaGL();
    gl.Viewport(0, 0, Max(1, Width), Max(1, Height));

    if FGPURendererMode and Assigned(FCanvasGL) then
    begin
      st := GetResolvedStyle();
      bgRadius := 0.0;
      if st.HasBorderRadius and (st.BorderRadius > 0.0) then
        bgRadius := st.BorderRadius;
      curTheme := FtGetTheme();
      themeBg := curTheme.GetWindowBgColor();

      FCanvasGL.BeginFrame(Max(1, Width), Max(1, Height));
      FCanvasGL.ResetAllClipping();

      if Assigned(gl.ClearColor) and Assigned(gl.Clear) then
      begin
        if st.HasBgColor then
          gl.ClearColor(st.BgColor.R, st.BgColor.G, st.BgColor.B, 1.0)
        else
          gl.ClearColor(themeBg.R / 255.0, themeBg.G / 255.0, themeBg.B / 255.0, 1.0);
        gl.Clear(GL_COLOR_BUFFER_BIT);
      end;

      if not (FWindowType in [ftwtPopupMenu, ftwtDropdownMenu, ftwtTooltip]) then
      begin
        if st.HasBgColor then
        begin
          effBgA := st.BgColor.A * FBackgroundOpacity;
          if bgRadius > 0.0 then
            FCanvasGL.DrawRoundedRect(0, 0, Width, Height, bgRadius,
              st.BgColor.R, st.BgColor.G, st.BgColor.B, effBgA)
          else
            FCanvasGL.DrawRect(0, 0, Width, Height, st.BgColor.R, st.BgColor.G, st.BgColor.B, effBgA);
        end
        else
          curTheme.DrawWindowBackground(FCanvasGL, Width, Height, FBackgroundOpacity, bgRadius);
      end;

      Self.Draw(FCanvasGL);
      FCanvasGL.EndFrame();
    end
    else if Assigned(gl.ClearColor) and Assigned(gl.Clear) then
    begin
      gl.ClearColor(0.0, 0.0, 0.0, 1.0);
      gl.Clear(GL_COLOR_BUFFER_BIT);
    end;

    if Assigned(FOnGLDraw) then
      FOnGLDraw(Self, Width, Height);

    Win32WglSwapBuffers(FWglDC);
    FNeedsRepaint := False;
    FHasDirtyRect := False;
    FFullRepaint := False;
  finally
    ReleaseCurrent();
  end;
end;
{$ENDIF}

end.
