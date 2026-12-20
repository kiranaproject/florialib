unit Floria.Toolkit.Backend.EGL;

// Floria.Toolkit.Backend.EGL
// ==============
// Hardware-accelerated presentation and compositing window backend for
// Floria Toolkit using Khronos EGL 1.4/1.5 and OpenGL ES 2.0 / OpenGL.
//
// Features:
// - Hardware VSync synchronization via eglSwapInterval(1) eliminating screen tearing.
// - Zero CPU-to-XServer socket transmission overhead: renders texture quads on the GPU.
// - Full backward-compatible fallback: if EGL/GPU is absent, gracefully falls back to XCB PutImage.
// - Support for custom OpenGL drawing hooks (OnGLDraw) inside any toolkit window.
// - Direct 32-bit BGRA texture streaming pipeline.


interface

{$IFNDEF WINDOWS}
uses
  Floria.DynLib, SysUtils, Classes, Floria.Geometry,
  Floria.EGL, Floria.GL, Floria.Canvas, Floria.Canvas.CPU, Floria.Canvas.GL,
  Floria.X11.Wire, Floria.X11.Core, Floria.X11.DRI3, Floria.X11.Present,
  Floria.Toolkit.Types, Floria.Toolkit.Canvas, Floria.Toolkit.Widget, Floria.Toolkit.Window, Floria.Toolkit.Backend.X11, Floria.Toolkit.Theme, Floria.Toolkit.CSS;

const
  GL_FALSE                = 0;
  GL_TRUE                 = 1;
  GL_TRIANGLES            = $0004;
  GL_NEAREST              = $2600;
  GL_LINEAR               = $2601;
  GL_TEXTURE_MAG_FILTER   = $2800;
  GL_TEXTURE_MIN_FILTER   = $2801;
  GL_TEXTURE_WRAP_S       = $2802;
  GL_TEXTURE_WRAP_T       = $2803;
  GL_CLAMP_TO_EDGE        = $812F;
  GL_TEXTURE_2D           = $0DE1;
  GL_UNSIGNED_BYTE        = $1401;
  GL_FLOAT                = $1406;
  GL_RGBA                 = $1908;
  GL_BGRA_EXT             = $80E1;
  GL_COLOR_BUFFER_BIT     = $00004000;
  GL_FRAGMENT_SHADER      = $8B30;
  GL_VERTEX_SHADER        = $8B31;
  GL_COMPILE_STATUS       = $8B81;
  GL_LINK_STATUS          = $8B82;
  GL_INFO_LOG_LENGTH      = $8B84;
  GL_UNPACK_ROW_LENGTH    = $0CF2;
  GL_UNPACK_SKIP_ROWS     = $0CF3;
  GL_UNPACK_SKIP_PIXELS   = $0CF4;
  GL_UNPACK_ALIGNMENT     = $0CF5;

type
  TFtGLDrawEvent = procedure(Sender: TObject; AWidth, AHeight: Int32) of object;

  TDRI3SwapSlot = record
    TexId    : UInt32;
    FboId    : UInt32;
    PixmapId : UInt32;
    Width    : Int32;
    Height   : Int32;
    Busy     : Boolean;
  end;

  // OpenGL ES 2.0 / GL Function pointer types
  TglViewport = procedure(x, y, width, height: cint); cdecl;
  TglClear = procedure(mask: cuint); cdecl;
  TglClearColor = procedure(red, green, blue, alpha: cfloat); cdecl;
  TglGenTextures = procedure(n: cint; textures: Pcuint); cdecl;
  TglBindTexture = procedure(target: cuint; texture: cuint); cdecl;
  TglTexParameteri = procedure(target, pname: cuint; param: cint); cdecl;
  TglTexImage2D = procedure(target: cuint; level, internalformat, width, height, border: cint; format, type_: cuint; pixels: Pointer); cdecl;
  TglTexSubImage2D = procedure(target: cuint; level, xoffset, yoffset, width, height: cint; format, type_: cuint; pixels: Pointer); cdecl;
  TglDeleteTextures = procedure(n: cint; textures: Pcuint); cdecl;
  TglCreateShader = function(type_: cuint): cuint; cdecl;
  TglShaderSource = procedure(shader: cuint; count: cint; const strings: PPChar; const length: Pcint); cdecl;
  TglCompileShader = procedure(shader: cuint); cdecl;
  TglGetShaderiv = procedure(shader, pname: cuint; params: Pcint); cdecl;
  TglGetShaderInfoLog = procedure(shader: cuint; bufsize: cint; length: Pcint; infolog: PChar); cdecl;
  TglCreateProgram = function(): cuint; cdecl;
  TglAttachShader = procedure(program_, shader: cuint); cdecl;
  TglLinkProgram = procedure(program_: cuint); cdecl;
  TglGetProgramiv = procedure(program_, pname: cuint; params: Pcint); cdecl;
  TglGetProgramInfoLog = procedure(program_: cuint; bufsize: cint; length: Pcint; infolog: PChar); cdecl;
  TglUseProgram = procedure(program_: cuint); cdecl;
  TglGetAttribLocation = function(program_: cuint; const name: PChar): cint; cdecl;
  TglGetUniformLocation = function(program_: cuint; const name: PChar): cint; cdecl;
  TglEnableVertexAttribArray = procedure(index: cuint); cdecl;
  TglDisableVertexAttribArray = procedure(index: cuint); cdecl;
  TglVertexAttribPointer = procedure(index: cuint; size: cint; type_: cuint; normalized: cbool; stride: cint; const pointer_: Pointer); cdecl;
  TglUniform1i = procedure(location: cint; v0: cint); cdecl;
  TglDrawArrays = procedure(mode: cuint; first: cint; count: cint); cdecl;
  TglDeleteProgram = procedure(program_: cuint); cdecl;
  TglDeleteShader = procedure(shader: cuint); cdecl;
  TglPixelStorei = procedure(pname: cuint; param: cint); cdecl;
  TglGetError = function(): cuint; cdecl;

  // TFtEGLWindow
  TFtEGLWindow = class(TFtX11Window)
  private
    FXDisplay           : Pointer;
    FEGLDisplay         : EGLDisplay;
    FEGLConfig          : EGLConfig;
    FEGLContext         : EGLContext;
    FEGLSurface         : EGLSurface;
    FHardwareAccelerated: Boolean;
    FTextureID          : UInt32;
    FTextureWidth       : Int32;
    FTextureHeight      : Int32;
    FProgramID          : UInt32;
    FVertShaderID       : UInt32;
    FFragShaderID       : UInt32;
    FPosLoc             : Int32;
    FTexLoc             : Int32;
    FTexUniformLoc      : Int32;
    FSwapInterval       : Int32;
    FDirectGPUMode      : Boolean;
    FGPURendererMode    : Boolean;
    FCanvasGL           : TFtCanvasGL;
    FOnGLDraw           : TFtGLDrawEvent;

    // Zero-libX11 DRI3 + Present + GBM/DMA-BUF presentation state
    FDRI3Active         : Boolean;
    FUseGBMContext      : Boolean;
    FPresentEventId     : UInt32;
    FPresentSerial      : UInt32;
    FDRI3Slots          : array[0..2] of TDRI3SwapSlot;
    FDRI3NextSlot       : Int32;
    FRenderFBO          : UInt32;
    FRenderTex          : UInt32;
    FRenderW            : Int32;
    FRenderH            : Int32;

    function InitEGL(): Boolean;
    function TryInitEGL_DRI3(): Boolean;
    function InitEGL_X11(): Boolean;
    procedure InitEGLState();
    procedure CleanupEGL();
    procedure CleanupDRI3Resources();
    function EnsureRenderTarget(AW, AH: Int32): Boolean;
    function AcquireDRI3Slot(AW, AH: Int32): Int32;
    procedure PresentDRI3Slot(ASlotIdx: Int32);
    procedure DrawTexturedQuad(ATexId: UInt32; AFlipForTopOriginFBO: Boolean;
      AW, AH, ASurfW, ASurfH: Int32);
    function InitGLPipeline(): Boolean;
    procedure CleanupGLPipeline();
    procedure UpdateTexture(dirtyX, dirtyY, dirtyW, dirtyH: Int32; isPartial: Boolean);
    procedure RenderQuad();
    procedure SetDirectGPUMode(AValue: Boolean);
  protected
    procedure PresentPixels(dirtyX, dirtyY, dirtyW, dirtyH: Int32; isPartial: Boolean); override;
  public
    procedure HandleRawEvent(const ARaw: TX11Bytes); override;
    constructor Create(W, H: Int32; const ATitle: string = ''); reintroduce;
    constructor CreateEGL(W, H: Int32; const ATitle: string = '');
    destructor Destroy(); override;

    procedure Resize(NewW, NewH: Int32; AApplyToBackend: Boolean = True); override;
    procedure Repaint(); override;

    function MakeCurrent(): Boolean;
    procedure ReleaseCurrent();
    procedure SetSwapInterval(AInterval: Int32);
    procedure SetHardwareAccelerated(AValue: Boolean); override;

    property IsHardwareAccelerated: Boolean read FHardwareAccelerated write SetHardwareAccelerated;
    property IsDRI3Active: Boolean read FDRI3Active;
    property DirectGPUMode: Boolean read FDirectGPUMode write SetDirectGPUMode;
    property GPURendererMode: Boolean read FGPURendererMode;
    property CanvasGL: TFtCanvasGL read FCanvasGL;
    property EGLDisplay: EGLDisplay read FEGLDisplay;
    property EGLContext: EGLContext read FEGLContext;
    property EGLSurface: EGLSurface read FEGLSurface;
    property EGLConfig: EGLConfig read FEGLConfig;
    property SwapInterval: Int32 read FSwapInterval write SetSwapInterval;
    property OnGLDraw: TFtGLDrawEvent read FOnGLDraw write FOnGLDraw;
  end;

  TFtWindow = TFtEGLWindow;

function FtEGLIsAvailable(): Boolean;
function FtEnableEGLBackend(AEnable: Boolean = True; AForce: Boolean = False): Boolean;
function FtIsEGLEnabled(): Boolean;
function FtEGLHasX11DisplayOpened(): Boolean;
{$ENDIF}

implementation

{$IFNDEF WINDOWS}
function FtCreateEGLWindow(W, H: Int32; const ATitle: string): TFtCustomWindow;
begin
  Result := TFtEGLWindow.Create(W, H, ATitle);
end;

type
  TXOpenDisplay = function(name: PChar): Pointer; cdecl;
  TXCloseDisplay = function(dpy: Pointer): cint; cdecl;
  TgbmCreateDevice = function(fd: cint): Pointer; cdecl;
  TgbmDeviceDestroy = procedure(gbm: Pointer); cdecl;
  TeglExportDMABUFImageQueryMESA = function(dpy: EGLDisplay; image: EGLImage;
    fourcc, num_planes: Pointer; modifiers: Pointer): EGLBoolean; cdecl;
  TeglExportDMABUFImageMESA = function(dpy: EGLDisplay; image: EGLImage;
    fds, strides, offsets: Pointer): EGLBoolean; cdecl;
  TglFinish = procedure(); cdecl;
  TglFlush = procedure(); cdecl;

const
  EGL_GL_TEXTURE_2D_KHR = $30B1;
  DRI3_SLOT_COUNT       = 3;

var
  GX11LibHandle    : TLibHandle = nil;
  GXOpenDisplay    : TXOpenDisplay = nil;
  GXCloseDisplay   : TXCloseDisplay = nil;
  GSharedXDisplay  : Pointer = nil;
  GSharedXRefCount : Int32 = 0;

  GSharedEGLDisplay: EGLDisplay = nil;
  GSharedEGLContext: EGLContext = nil;

  // Shared zero-libX11 DRI3/GBM presentation globals
  GGBMLibHandle        : TLibHandle = nil;
  GgbmCreateDevice     : TgbmCreateDevice = nil;
  GgbmDeviceDestroy    : TgbmDeviceDestroy = nil;
  GSharedDRMFd         : cint = -1;
  GSharedGBMDevice     : Pointer = nil;
  GSharedGBMEGLDisplay : EGLDisplay = nil;
  GSharedGBMEGLContext : EGLContext = nil;
  GSharedGBMConfig     : EGLConfig = nil;
  GSharedDRI3Conn      : TX11Connection = nil;
  GSharedDRI3Info      : TX11DRI3Info;
  GSharedPresentInfo   : TX11PresentInfo;
  GSharedGBMProbeDone  : Boolean = False;
  GSharedGBMAvailable  : Boolean = False;

  GeglExportDMABUFImageQueryMESA: TeglExportDMABUFImageQueryMESA = nil;
  GeglExportDMABUFImageMESA     : TeglExportDMABUFImageMESA = nil;

  GGLESLibHandle   : TLibHandle = nil;
  GGLInitialized   : Boolean = False;
  GEGLEnabled      : Boolean = False;

  // Dynamic GLES2 function pointers
  glViewport              : TglViewport = nil;
  glClear                 : TglClear = nil;
  glClearColor            : TglClearColor = nil;
  glGenTextures           : TglGenTextures = nil;
  glBindTexture           : TglBindTexture = nil;
  glTexParameteri         : TglTexParameteri = nil;
  glTexImage2D            : TglTexImage2D = nil;
  glTexSubImage2D         : TglTexSubImage2D = nil;
  glDeleteTextures        : TglDeleteTextures = nil;
  glCreateShader          : TglCreateShader = nil;
  glShaderSource          : TglShaderSource = nil;
  glCompileShader         : TglCompileShader = nil;
  glGetShaderiv           : TglGetShaderiv = nil;
  glGetShaderInfoLog      : TglGetShaderInfoLog = nil;
  glCreateProgram         : TglCreateProgram = nil;
  glAttachShader          : TglAttachShader = nil;
  glLinkProgram           : TglLinkProgram = nil;
  glGetProgramiv          : TglGetProgramiv = nil;
  glGetProgramInfoLog     : TglGetProgramInfoLog = nil;
  glUseProgram            : TglUseProgram = nil;
  glGetAttribLocation     : TglGetAttribLocation = nil;
  glGetUniformLocation    : TglGetUniformLocation = nil;
  glEnableVertexAttribArray : TglEnableVertexAttribArray = nil;
  glDisableVertexAttribArray: TglDisableVertexAttribArray = nil;
  glVertexAttribPointer   : TglVertexAttribPointer = nil;
  glUniform1i             : TglUniform1i = nil;
  glDrawArrays            : TglDrawArrays = nil;
  glDeleteProgram         : TglDeleteProgram = nil;
  glDeleteShader          : TglDeleteShader = nil;
  glPixelStorei           : TglPixelStorei = nil;
  glGetError              : TglGetError = nil;
  glFinish                : TglFinish = nil;
  glFlush                 : TglFlush = nil;

function AcquireXDisplay(): Pointer;
const
  X11_LIBS: array[0..2] of string = ('libX11.so.6', 'libX11.so', 'libX11.dylib');
var
  i: Int32;
begin
  if GSharedXDisplay = nil then
  begin
    if GX11LibHandle = nil then
    begin
      for i := Low(X11_LIBS) to High(X11_LIBS) do
      begin
        GX11LibHandle := SafeLoadLibrary(X11_LIBS[i]);
        if GX11LibHandle <> nil then Break;
      end;
      if GX11LibHandle <> nil then
      begin
        GXOpenDisplay  := TXOpenDisplay(GetProcAddress(GX11LibHandle, 'XOpenDisplay'));
        GXCloseDisplay := TXCloseDisplay(GetProcAddress(GX11LibHandle, 'XCloseDisplay'));
      end;
    end;

    if Assigned(GXOpenDisplay) then
      GSharedXDisplay := GXOpenDisplay(nil);
  end;

  Result := GSharedXDisplay;
end;

procedure ReleaseXDisplay();
begin
  // Keep GSharedXDisplay alive for the process lifetime; closed at finalization
end;

procedure CleanupSharedGBMState();
begin
  if GSharedGBMEGLDisplay <> EGL_NO_DISPLAY then
  begin
    if GSharedGBMEGLContext <> EGL_NO_CONTEXT then
    begin
      eglDestroyContext(GSharedGBMEGLDisplay, GSharedGBMEGLContext);
      GSharedGBMEGLContext := EGL_NO_CONTEXT;
    end;
    eglTerminate(GSharedGBMEGLDisplay);
    GSharedGBMEGLDisplay := EGL_NO_DISPLAY;
  end;
  GSharedGBMConfig := nil;

  if Assigned(GSharedGBMDevice) and Assigned(GgbmDeviceDestroy) then
  begin
    GgbmDeviceDestroy(GSharedGBMDevice);
    GSharedGBMDevice := nil;
  end;
  if GSharedDRMFd >= 0 then
  begin
    X11CloseFd(GSharedDRMFd);
    GSharedDRMFd := -1;
  end;
end;

function AcquireDRI3GBMDisplay(AConn: TX11Connection): Boolean;
const
  GBM_LIBS: array[0..1] of string = ('libgbm.so.1', 'libgbm.so');
var
  i: Int32;
  eglEng: TEGLEngine;
  drmFd: cint;
  major, minor, numConfigs: EGLint;
  extP: PChar;
  extStr: string;
  cfgAttribs: array[0..10] of EGLint;
  ctxAttribs: array[0..2] of EGLint;
begin
  Result := False;
  if (AConn = nil) or (not AConn.Connected) then Exit;
  if (GetEnvironmentVariable('FT_EGL_FORCE_X11') = '1') or
     (GetEnvironmentVariable('FT_EGL_DRI3') = '0') then
    Exit;

  if GSharedGBMProbeDone then
  begin
    if GSharedGBMAvailable and (GSharedDRI3Conn = AConn) and
       (GSharedGBMEGLDisplay <> EGL_NO_DISPLAY) and (GSharedGBMEGLContext <> EGL_NO_CONTEXT) then
      Exit(True);
    if not GSharedGBMAvailable then
      Exit(False);
    // Re-probe only if the X connection object changed
    CleanupSharedGBMState();
  end;

  GSharedGBMProbeDone := True;
  GSharedGBMAvailable := False;
  GSharedDRI3Conn := AConn;

  if not FloriaEGLIsAvailable() then Exit;
  eglEng := FloriaEGL();
  if (not Assigned(eglEng.eglGetPlatformDisplay)) or
     (not Assigned(eglEng.eglCreateImage)) or
     (not Assigned(eglEng.eglDestroyImage)) then
    Exit;

  GeglExportDMABUFImageQueryMESA := TeglExportDMABUFImageQueryMESA(
    eglEng.GetProc('eglExportDMABUFImageQueryMESA'));
  GeglExportDMABUFImageMESA := TeglExportDMABUFImageMESA(
    eglEng.GetProc('eglExportDMABUFImageMESA'));
  if (not Assigned(GeglExportDMABUFImageQueryMESA)) or
     (not Assigned(GeglExportDMABUFImageMESA)) then
    Exit;

  if GGBMLibHandle = nil then
  begin
    for i := Low(GBM_LIBS) to High(GBM_LIBS) do
    begin
      GGBMLibHandle := SafeLoadLibrary(GBM_LIBS[i]);
      if GGBMLibHandle <> nil then Break;
    end;
    if GGBMLibHandle <> nil then
    begin
      GgbmCreateDevice  := TgbmCreateDevice(GetProcAddress(GGBMLibHandle, 'gbm_create_device'));
      GgbmDeviceDestroy := TgbmDeviceDestroy(GetProcAddress(GGBMLibHandle, 'gbm_device_destroy'));
    end;
  end;
  if (not Assigned(GgbmCreateDevice)) or (not Assigned(GgbmDeviceDestroy)) then Exit;

  GSharedDRI3Info := X11QueryDRI3Extension(AConn, 1, 2);
  GSharedPresentInfo := X11QueryPresentExtension(AConn, 1, 2);
  if (not GSharedDRI3Info.Available) or (not GSharedPresentInfo.Available) then Exit;

  drmFd := -1;
  if (not X11DRI3OpenSync(AConn, GSharedDRI3Info, AConn.RootWindow, drmFd, 0)) or (drmFd < 0) then
    Exit;

  GSharedDRMFd := drmFd;
  GSharedGBMDevice := GgbmCreateDevice(drmFd);
  if GSharedGBMDevice = nil then
  begin
    CleanupSharedGBMState();
    Exit;
  end;

  GSharedGBMEGLDisplay := eglEng.eglGetPlatformDisplay(EGL_PLATFORM_GBM_KHR, GSharedGBMDevice, nil);
  if GSharedGBMEGLDisplay = EGL_NO_DISPLAY then
  begin
    CleanupSharedGBMState();
    Exit;
  end;

  major := 0;
  minor := 0;
  if eglInitialize(GSharedGBMEGLDisplay, @major, @minor) = EGL_FALSE then
  begin
    GSharedGBMEGLDisplay := EGL_NO_DISPLAY;
    CleanupSharedGBMState();
    Exit;
  end;

  extP := eglQueryString(GSharedGBMEGLDisplay, EGL_EXTENSIONS);
  extStr := '';
  if extP <> nil then
    extStr := string(extP);
  if (Pos('EGL_KHR_surfaceless_context', extStr) = 0) or
     (Pos('EGL_MESA_image_dma_buf_export', extStr) = 0) then
  begin
    CleanupSharedGBMState();
    Exit;
  end;

  cfgAttribs[0] := EGL_RENDERABLE_TYPE;
  cfgAttribs[1] := EGL_OPENGL_ES2_BIT;
  cfgAttribs[2] := EGL_RED_SIZE;
  cfgAttribs[3] := 8;
  cfgAttribs[4] := EGL_GREEN_SIZE;
  cfgAttribs[5] := 8;
  cfgAttribs[6] := EGL_BLUE_SIZE;
  cfgAttribs[7] := 8;
  cfgAttribs[8] := EGL_ALPHA_SIZE;
  cfgAttribs[9] := 8;
  cfgAttribs[10] := EGL_NONE;

  numConfigs := 0;
  GSharedGBMConfig := nil;
  if (eglChooseConfig(GSharedGBMEGLDisplay, @cfgAttribs[0], @GSharedGBMConfig, 1, @numConfigs) <> EGL_TRUE) or
     (numConfigs = 0) or (GSharedGBMConfig = nil) then
  begin
    CleanupSharedGBMState();
    Exit;
  end;

  eglBindAPI(EGL_OPENGL_ES_API);
  ctxAttribs[0] := EGL_CONTEXT_CLIENT_VERSION;
  ctxAttribs[1] := 2;
  ctxAttribs[2] := EGL_NONE;
  GSharedGBMEGLContext := eglCreateContext(GSharedGBMEGLDisplay, GSharedGBMConfig, EGL_NO_CONTEXT, @ctxAttribs[0]);
  if GSharedGBMEGLContext = EGL_NO_CONTEXT then
  begin
    CleanupSharedGBMState();
    Exit;
  end;

  // Smoke-test surfaceless context capability
  if eglMakeCurrent(GSharedGBMEGLDisplay, EGL_NO_SURFACE, EGL_NO_SURFACE, GSharedGBMEGLContext) <> EGL_TRUE then
  begin
    CleanupSharedGBMState();
    Exit;
  end;
  eglMakeCurrent(GSharedGBMEGLDisplay, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);

  GSharedGBMAvailable := True;
  Result := True;
end;

function LoadGLSymbols(): Boolean;
const
  GLES_LIBS: array[0..3] of string = (
    'libGLESv2.so.2',
    'libGLESv2.so',
    'libGL.so.1',
    'libGL.so'
  );

  function Resolve(const AName: string): Pointer;
  begin
    Result := nil;
    if FloriaEGLIsAvailable() then
      Result := FloriaEGL().GetProc(AName);
    if (Result = nil) and (GGLESLibHandle <> nil) then
      Result := GetProcAddress(GGLESLibHandle, AName);
  end;

var
  i: Int32;
begin
  if GGLInitialized then
    Exit(True);

  for i := Low(GLES_LIBS) to High(GLES_LIBS) do
  begin
    GGLESLibHandle := SafeLoadLibrary(GLES_LIBS[i]);
    if GGLESLibHandle <> nil then Break;
  end;

  glViewport              := TglViewport(Resolve('glViewport'));
  glClear                 := TglClear(Resolve('glClear'));
  glClearColor            := TglClearColor(Resolve('glClearColor'));
  glGenTextures           := TglGenTextures(Resolve('glGenTextures'));
  glBindTexture           := TglBindTexture(Resolve('glBindTexture'));
  glTexParameteri         := TglTexParameteri(Resolve('glTexParameteri'));
  glTexImage2D            := TglTexImage2D(Resolve('glTexImage2D'));
  glTexSubImage2D         := TglTexSubImage2D(Resolve('glTexSubImage2D'));
  glDeleteTextures        := TglDeleteTextures(Resolve('glDeleteTextures'));
  glCreateShader          := TglCreateShader(Resolve('glCreateShader'));
  glShaderSource          := TglShaderSource(Resolve('glShaderSource'));
  glCompileShader         := TglCompileShader(Resolve('glCompileShader'));
  glGetShaderiv           := TglGetShaderiv(Resolve('glGetShaderiv'));
  glGetShaderInfoLog      := TglGetShaderInfoLog(Resolve('glGetShaderInfoLog'));
  glCreateProgram         := TglCreateProgram(Resolve('glCreateProgram'));
  glAttachShader          := TglAttachShader(Resolve('glAttachShader'));
  glLinkProgram           := TglLinkProgram(Resolve('glLinkProgram'));
  glGetProgramiv          := TglGetProgramiv(Resolve('glGetProgramiv'));
  glGetProgramInfoLog     := TglGetProgramInfoLog(Resolve('glGetProgramInfoLog'));
  glUseProgram            := TglUseProgram(Resolve('glUseProgram'));
  glGetAttribLocation     := TglGetAttribLocation(Resolve('glGetAttribLocation'));
  glGetUniformLocation    := TglGetUniformLocation(Resolve('glGetUniformLocation'));
  glEnableVertexAttribArray := TglEnableVertexAttribArray(Resolve('glEnableVertexAttribArray'));
  glDisableVertexAttribArray:= TglDisableVertexAttribArray(Resolve('glDisableVertexAttribArray'));
  glVertexAttribPointer   := TglVertexAttribPointer(Resolve('glVertexAttribPointer'));
  glUniform1i             := TglUniform1i(Resolve('glUniform1i'));
  glDrawArrays            := TglDrawArrays(Resolve('glDrawArrays'));
  glDeleteProgram         := TglDeleteProgram(Resolve('glDeleteProgram'));
  glDeleteShader          := TglDeleteShader(Resolve('glDeleteShader'));
  glPixelStorei           := TglPixelStorei(Resolve('glPixelStorei'));
  glGetError              := TglGetError(Resolve('glGetError'));
  glFinish                := TglFinish(Resolve('glFinish'));
  glFlush                 := TglFlush(Resolve('glFlush'));

  GGLInitialized := Assigned(glViewport) and
                    Assigned(glGenTextures) and
                    Assigned(glBindTexture) and
                    Assigned(glTexImage2D) and
                    Assigned(glCreateProgram) and
                    Assigned(glDrawArrays);

  Result := GGLInitialized;
end;

// True when the X server offers a DRI3 device, which is what EGL needs to accelerate.
//
// Measured, and the reason this exists: on a server without DRI3 (a nested Xephyr, a
// remote display, a VM without passthrough) Mesa still loads, still initialises, still
// accepts a context, and silently renders with llvmpipe. So `ft_init` enabled the EGL
// backend on a machine that could not accelerate, and every repaint went through
// gallium's software path -- which grows the process without bound: 66MB per 30s of
// preview refresh, against a flat 156kB on the toolkit's own CPU canvas.
//
// The vendor string cannot tell the cases apart (it is "Mesa Project" either way), but
// the server names the condition itself: with no DRI3 device, Mesa prints "Could not get
// DRI3 device" and falls back. Asking the server whether DRI3 is present is the same
// question, asked before the cost is paid.
//
// A false negative here costs only the CPU path, which is the safe direction.
function FtEGLHasHardwareDevice(): Boolean;
begin
  Result := False;
  if (GConnection = nil) or not FtEGLIsAvailable() then Exit;
  Result := GConnection.QueryExtensionSync('DRI3').Present;
end;

function FtEGLIsAvailable(): Boolean;
begin
  // Only asks whether Mesa can be loaded. Whether it can actually accelerate is a
  // different question, answered by FtEGLHasHardwareDevice below.
  Result := FloriaEGLIsAvailable() and LoadGLSymbols();
end;

function FtEnableEGLBackend(AEnable: Boolean; AForce: Boolean = False): Boolean;
begin
  if AEnable then
  begin
    // AForce skips the hardware probe. It exists for FT_RENDERER=gpu, so a user who knows
    // their machine can accelerate is not blocked by a probe that guessed wrong.
    if FtEGLIsAvailable() and (AForce or FtEGLHasHardwareDevice()) then
    begin
      GEGLEnabled := True;
      FtRegisterWindowFactory(@FtCreateEGLWindow);
      Result := True;
    end
    else
    begin
      GEGLEnabled := False;
      FtRegisterWindowFactory(@FtCreateX11BackendWindow);
      Result := False;
    end;
  end
  else
  begin
    GEGLEnabled := False;
    FtRegisterWindowFactory(@FtCreateX11BackendWindow);
    Result := True;
  end;
end;

function FtIsEGLEnabled(): Boolean;
begin
  Result := GEGLEnabled;
end;

function FtEGLHasX11DisplayOpened(): Boolean;
begin
  Result := (GSharedXDisplay <> nil) or (GX11LibHandle <> nil);
end;

// ============================================================================
// TFtEGLWindow Implementation
// ============================================================================

constructor TFtEGLWindow.CreateEGL(W, H: Int32; const ATitle: string);
begin
  inherited Create(W, H, ATitle);
  InitEGLState();
end;

constructor TFtEGLWindow.Create(W, H: Int32; const ATitle: string);
begin
  inherited Create(W, H, ATitle);
  InitEGLState();
end;

procedure TFtEGLWindow.InitEGLState();
var
  k: Int32;
begin
  FXDisplay            := nil;
  FEGLDisplay          := EGL_NO_DISPLAY;
  FEGLConfig           := nil;
  FEGLContext          := EGL_NO_CONTEXT;
  FEGLSurface          := EGL_NO_SURFACE;
  FHardwareAccelerated := False;
  FTextureID           := 0;
  FTextureWidth        := 0;
  FTextureHeight       := 0;
  FProgramID           := 0;
  FVertShaderID        := 0;
  FFragShaderID        := 0;
  FPosLoc              := -1;
  FTexLoc              := -1;
  FTexUniformLoc       := -1;
  FSwapInterval        := 1;
  FDirectGPUMode       := False;
  FGPURendererMode     := False;
  FCanvasGL            := nil;
  FOnGLDraw            := nil;

  FDRI3Active          := False;
  FUseGBMContext       := False;
  FPresentEventId      := 0;
  FPresentSerial       := 0;
  FDRI3NextSlot        := 0;
  FRenderFBO           := 0;
  FRenderTex           := 0;
  FRenderW             := 0;
  FRenderH             := 0;
  for k := 0 to DRI3_SLOT_COUNT - 1 do
  begin
    FDRI3Slots[k].TexId := 0;
    FDRI3Slots[k].FboId := 0;
    FDRI3Slots[k].PixmapId := 0;
    FDRI3Slots[k].Width := 0;
    FDRI3Slots[k].Height := 0;
    FDRI3Slots[k].Busy := False;
  end;

  if FloriaEGLIsAvailable() and LoadGLSymbols() then
  begin
    FHardwareAccelerated := InitEGL();
  end;

  if FHardwareAccelerated and (LowerCase(GetEnvironmentVariable('FT_RENDERER')) <> 'software') then
  begin
    if MakeCurrent() then
    begin
      try
        FCanvasGL := TFtCanvasGL.Create(Width, Height, FloriaGL());
        if Assigned(FCanvas) then
          FCanvas := nil;
        FCanvas := FCanvasGL;
        FGPURendererMode := True;
      finally
        ReleaseCurrent();
      end;
    end;
  end;
end;

destructor TFtEGLWindow.Destroy();
begin
  CleanupEGL();
  inherited Destroy();
end;

function TFtEGLWindow.TryInitEGL_DRI3(): Boolean;
var
  Conn: TX11Connection;
  gl: TGLEngine;
  ctxAttribs: array[0..2] of EGLint;
begin
  Result := False;
  Conn := FConnection;
  if (Conn = nil) or (not Conn.Connected) or (FWindow = 0) then Exit;
  if not AcquireDRI3GBMDisplay(Conn) then Exit;

  gl := FloriaGL();
  if (not gl.Available) or
     (not Assigned(gl.GenFramebuffers)) or
     (not Assigned(gl.BindFramebuffer)) or
     (not Assigned(gl.FramebufferTexture2D)) or
     (not Assigned(gl.CheckFramebufferStatus)) or
     (not Assigned(gl.DeleteFramebuffers)) then
    Exit;

  FEGLDisplay := GSharedGBMEGLDisplay;
  FEGLConfig  := GSharedGBMConfig;
  FEGLSurface := EGL_NO_SURFACE;

  eglBindAPI(EGL_OPENGL_ES_API);
  ctxAttribs[0] := EGL_CONTEXT_CLIENT_VERSION;
  ctxAttribs[1] := 2;
  ctxAttribs[2] := EGL_NONE;
  FEGLContext := eglCreateContext(FEGLDisplay, FEGLConfig, GSharedGBMEGLContext, @ctxAttribs[0]);
  if FEGLContext = EGL_NO_CONTEXT then
    FEGLContext := eglCreateContext(FEGLDisplay, FEGLConfig, EGL_NO_CONTEXT, @ctxAttribs[0]);
  if FEGLContext = EGL_NO_CONTEXT then
  begin
    FEGLDisplay := EGL_NO_DISPLAY;
    FEGLConfig := nil;
    Exit(False);
  end;

  FUseGBMContext := True;
  if not MakeCurrent() then
  begin
    FUseGBMContext := False;
    if FEGLContext <> GSharedGBMEGLContext then
      eglDestroyContext(FEGLDisplay, FEGLContext);
    FEGLContext := EGL_NO_CONTEXT;
    FEGLDisplay := EGL_NO_DISPLAY;
    FEGLConfig := nil;
    Exit(False);
  end;

  if not InitGLPipeline() then
  begin
    CleanupGLPipeline();
    ReleaseCurrent();
    FUseGBMContext := False;
    if FEGLContext <> GSharedGBMEGLContext then
      eglDestroyContext(FEGLDisplay, FEGLContext);
    FEGLContext := EGL_NO_CONTEXT;
    FEGLDisplay := EGL_NO_DISPLAY;
    FEGLConfig := nil;
    Exit(False);
  end;

  ReleaseCurrent();
  FPresentEventId := X11PresentSelectInput(Conn, GSharedPresentInfo, FWindow,
    X11_PRESENT_MASK_IDLE_NOTIFY or X11_PRESENT_MASK_COMPLETE_NOTIFY);
  Conn.Flush();
  FDRI3Active := True;
  Result := True;
end;

function TFtEGLWindow.InitEGL(): Boolean;
begin
  if TryInitEGL_DRI3() then
    Exit(True);
  Result := InitEGL_X11();
end;

function TFtEGLWindow.InitEGL_X11(): Boolean;
var
  attribs: array[0..12] of EGLint;
  ctxAttribs: array[0..2] of EGLint;
  major, minor: EGLint;
  numConfigs: EGLint;
  configs: array of EGLConfig;
  i: Int32;
  visId: EGLint;
  targetVis: UInt32;
  chosenConfig: EGLConfig;
  surfType: EGLint;
begin
  Result := False;
  FXDisplay := AcquireXDisplay();
  if FXDisplay = nil then
    Exit(False);

  FEGLDisplay := eglGetDisplay(EGLNativeDisplayType(FXDisplay));
  if FEGLDisplay = EGL_NO_DISPLAY then
    Exit(False);

  major := 0;
  minor := 0;
  if eglInitialize(FEGLDisplay, @major, @minor) = EGL_FALSE then
    Exit(False);

  // Match native visual of X11 window
  targetVis := FVisual;
  chosenConfig := nil;

  attribs[0] := EGL_SURFACE_TYPE;
  attribs[1] := EGL_WINDOW_BIT;
  attribs[2] := EGL_RED_SIZE;
  attribs[3] := 8;
  attribs[4] := EGL_GREEN_SIZE;
  attribs[5] := 8;
  attribs[6] := EGL_BLUE_SIZE;
  attribs[7] := 8;
  attribs[8] := EGL_RENDERABLE_TYPE;
  attribs[9] := EGL_OPENGL_ES2_BIT;
  attribs[10] := EGL_NONE;

  numConfigs := 0;
  if (eglGetConfigs(FEGLDisplay, nil, 0, @numConfigs) = EGL_TRUE) and (numConfigs > 0) then
  begin
    SetLength(configs, numConfigs);
    eglGetConfigs(FEGLDisplay, @configs[0], numConfigs, @numConfigs);

    for i := 0 to numConfigs - 1 do
    begin
      surfType := 0;
      eglGetConfigAttrib(FEGLDisplay, configs[i], EGL_SURFACE_TYPE, @surfType);
      if (surfType and EGL_WINDOW_BIT) <> 0 then
      begin
        visId := 0;
        eglGetConfigAttrib(FEGLDisplay, configs[i], EGL_NATIVE_VISUAL_ID, @visId);
        if visId = EGLint(targetVis) then
        begin
          chosenConfig := configs[i];
          Break;
        end;
      end;
    end;
  end;

  if chosenConfig = nil then
  begin
    // Fallback: request matching config via chooseConfig
    numConfigs := 0;
    if eglChooseConfig(FEGLDisplay, @attribs[0], @chosenConfig, 1, @numConfigs) <> EGL_TRUE then
      Exit(False);
    if (numConfigs = 0) or (chosenConfig = nil) then
      Exit(False);
  end;

  FEGLConfig := chosenConfig;

  // Bind OpenGL ES API
  eglBindAPI(EGL_OPENGL_ES_API);

  ctxAttribs[0] := EGL_CONTEXT_CLIENT_VERSION;
  ctxAttribs[1] := 2;
  ctxAttribs[2] := EGL_NONE;

  if (GSharedEGLContext = EGL_NO_CONTEXT) or (GSharedEGLDisplay <> FEGLDisplay) then
  begin
    GSharedEGLDisplay := FEGLDisplay;
    GSharedEGLContext := eglCreateContext(FEGLDisplay, FEGLConfig, EGL_NO_CONTEXT, @ctxAttribs[0]);
  end;

  if GSharedEGLContext <> EGL_NO_CONTEXT then
    FEGLContext := eglCreateContext(FEGLDisplay, FEGLConfig, GSharedEGLContext, @ctxAttribs[0])
  else
    FEGLContext := EGL_NO_CONTEXT;

  if FEGLContext = EGL_NO_CONTEXT then
    FEGLContext := eglCreateContext(FEGLDisplay, FEGLConfig, EGL_NO_CONTEXT, @ctxAttribs[0]);

  if FEGLContext = EGL_NO_CONTEXT then
    Exit(False);

  FEGLSurface := eglCreateWindowSurface(FEGLDisplay, FEGLConfig, EGLNativeWindowType(FWindow), nil);
  if FEGLSurface = EGL_NO_SURFACE then
  begin
    eglDestroyContext(FEGLDisplay, FEGLContext);
    FEGLContext := EGL_NO_CONTEXT;
    Exit(False);
  end;

  if not MakeCurrent() then
  begin
    eglDestroySurface(FEGLDisplay, FEGLSurface);
    FEGLSurface := EGL_NO_SURFACE;
    eglDestroyContext(FEGLDisplay, FEGLContext);
    FEGLContext := EGL_NO_CONTEXT;
    Exit(False);
  end;

  eglSwapInterval(FEGLDisplay, FSwapInterval);

  if not InitGLPipeline() then
  begin
    ReleaseCurrent();
    eglDestroySurface(FEGLDisplay, FEGLSurface);
    FEGLSurface := EGL_NO_SURFACE;
    eglDestroyContext(FEGLDisplay, FEGLContext);
    FEGLContext := EGL_NO_CONTEXT;
    Exit(False);
  end;

  ReleaseCurrent();
  Result := True;
end;

procedure TFtEGLWindow.CleanupDRI3Resources();
var
  k: Int32;
  Conn: TX11Connection;
  gl: TGLEngine;
begin
  Conn := FConnection;
  gl := FloriaGL();

  for k := 0 to DRI3_SLOT_COUNT - 1 do
  begin
    if (FDRI3Slots[k].PixmapId <> 0) and (Conn <> nil) and Conn.Connected then
      X11FreePixmap(Conn, FDRI3Slots[k].PixmapId);
    FDRI3Slots[k].PixmapId := 0;

    if (FDRI3Slots[k].FboId <> 0) and Assigned(gl.DeleteFramebuffers) then
      gl.DeleteFramebuffers(1, @FDRI3Slots[k].FboId);
    FDRI3Slots[k].FboId := 0;

    if (FDRI3Slots[k].TexId <> 0) and Assigned(glDeleteTextures) then
      glDeleteTextures(1, @FDRI3Slots[k].TexId);
    FDRI3Slots[k].TexId := 0;

    FDRI3Slots[k].Width := 0;
    FDRI3Slots[k].Height := 0;
    FDRI3Slots[k].Busy := False;
  end;

  if (FRenderFBO <> 0) and Assigned(gl.DeleteFramebuffers) then
  begin
    gl.DeleteFramebuffers(1, @FRenderFBO);
    FRenderFBO := 0;
  end;
  if (FRenderTex <> 0) and Assigned(glDeleteTextures) then
  begin
    glDeleteTextures(1, @FRenderTex);
    FRenderTex := 0;
  end;
  FRenderW := 0;
  FRenderH := 0;

  if (FPresentEventId <> 0) and (Conn <> nil) and Conn.Connected then
  begin
    // Deselect Present events on window before destruction
    X11PresentSelectInput(Conn, GSharedPresentInfo, FWindow, 0);
    FPresentEventId := 0;
  end;
  FDRI3Active := False;
end;

procedure TFtEGLWindow.CleanupEGL();
begin
  if FHardwareAccelerated then
  begin
    MakeCurrent();
    CleanupDRI3Resources();
    if Assigned(FCanvasGL) then
    begin
      if FCanvas = FCanvasGL then
        FCanvas := nil;
      FCanvasGL := nil;
      FGPURendererMode := False;
    end;
    CleanupGLPipeline();
    ReleaseCurrent();
  end
  else
  begin
    CleanupDRI3Resources();
    if Assigned(FCanvasGL) then
    begin
      if FCanvas = FCanvasGL then
        FCanvas := nil;
      FCanvasGL := nil;
      FGPURendererMode := False;
    end;
  end;

  if (FEGLDisplay <> EGL_NO_DISPLAY) then
  begin
    if FEGLSurface <> EGL_NO_SURFACE then
    begin
      eglDestroySurface(FEGLDisplay, FEGLSurface);
      FEGLSurface := EGL_NO_SURFACE;
    end;
    if (FEGLContext <> EGL_NO_CONTEXT) and
       (FEGLContext <> GSharedEGLContext) and
       (FEGLContext <> GSharedGBMEGLContext) then
    begin
      eglDestroyContext(FEGLDisplay, FEGLContext);
      FEGLContext := EGL_NO_CONTEXT;
    end;
    FEGLDisplay := EGL_NO_DISPLAY;
  end;
  FUseGBMContext := False;

  if Assigned(FXDisplay) then
  begin
    ReleaseXDisplay();
    FXDisplay := nil;
  end;

  FHardwareAccelerated := False;
end;

function TFtEGLWindow.InitGLPipeline(): Boolean;
const
  VERTEX_SRC =
    'attribute vec2 aPos;'#10 +
    'attribute vec2 aTex;'#10 +
    'varying vec2 vTex;'#10 +
    'void main() {'#10 +
    '    vTex = aTex;'#10 +
    '    gl_Position = vec4(aPos, 0.0, 1.0);'#10 +
    '}'#10;

  FRAGMENT_SRC =
    'precision mediump float;'#10 +
    'varying vec2 vTex;'#10 +
    'uniform sampler2D uTex;'#10 +
    'void main() {'#10 +
    '    gl_FragColor = texture2D(uTex, vTex);'#10 +
    '}'#10;
var
  status: cint;
  psrc: PChar;
begin
  Result := False;

  FVertShaderID := glCreateShader(GL_VERTEX_SHADER);
  psrc := PChar(VERTEX_SRC);
  glShaderSource(FVertShaderID, 1, @psrc, nil);
  glCompileShader(FVertShaderID);
  status := 0;
  glGetShaderiv(FVertShaderID, GL_COMPILE_STATUS, @status);
  if status = GL_FALSE then Exit(False);

  FFragShaderID := glCreateShader(GL_FRAGMENT_SHADER);
  psrc := PChar(FRAGMENT_SRC);
  glShaderSource(FFragShaderID, 1, @psrc, nil);
  glCompileShader(FFragShaderID);
  status := 0;
  glGetShaderiv(FFragShaderID, GL_COMPILE_STATUS, @status);
  if status = GL_FALSE then Exit(False);

  FProgramID := glCreateProgram();
  glAttachShader(FProgramID, FVertShaderID);
  glAttachShader(FProgramID, FFragShaderID);
  glLinkProgram(FProgramID);
  status := 0;
  glGetProgramiv(FProgramID, GL_LINK_STATUS, @status);
  if status = GL_FALSE then Exit(False);

  FPosLoc        := glGetAttribLocation(FProgramID, PChar('aPos'));
  FTexLoc        := glGetAttribLocation(FProgramID, PChar('aTex'));
  FTexUniformLoc := glGetUniformLocation(FProgramID, PChar('uTex'));

  // Allocate GPU Texture
  glGenTextures(1, @FTextureID);
  glBindTexture(GL_TEXTURE_2D, FTextureID);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);

  FTextureWidth  := Width;
  FTextureHeight := Height;
  if (FTextureWidth > 0) and (FTextureHeight > 0) then
  begin
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, FTextureWidth, FTextureHeight, 0,
                 GL_BGRA_EXT, GL_UNSIGNED_BYTE, FPixelBuffer);
  end;

  Result := True;
end;

procedure TFtEGLWindow.CleanupGLPipeline();
begin
  if FTextureID <> 0 then
  begin
    glDeleteTextures(1, @FTextureID);
    FTextureID := 0;
  end;
  if FProgramID <> 0 then
  begin
    glDeleteProgram(FProgramID);
    FProgramID := 0;
  end;
  if FVertShaderID <> 0 then
  begin
    glDeleteShader(FVertShaderID);
    FVertShaderID := 0;
  end;
  if FFragShaderID <> 0 then
  begin
    glDeleteShader(FFragShaderID);
    FFragShaderID := 0;
  end;
end;

function TFtEGLWindow.MakeCurrent(): Boolean;
begin
  if (FEGLDisplay = EGL_NO_DISPLAY) or (FEGLContext = EGL_NO_CONTEXT) then
    Exit(False);

  if FUseGBMContext then
  begin
    if eglGetCurrentContext() = FEGLContext then
      Result := True
    else
      Result := (eglMakeCurrent(FEGLDisplay, EGL_NO_SURFACE, EGL_NO_SURFACE, FEGLContext) = EGL_TRUE);
  end
  else if FEGLSurface <> EGL_NO_SURFACE then
  begin
    if eglGetCurrentContext() = FEGLContext then
      Result := True
    else
      Result := (eglMakeCurrent(FEGLDisplay, FEGLSurface, FEGLSurface, FEGLContext) = EGL_TRUE);
  end
  else
    Result := False;
end;

procedure TFtEGLWindow.ReleaseCurrent();
begin
  if (FEGLDisplay <> EGL_NO_DISPLAY) then
    eglMakeCurrent(FEGLDisplay, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
end;

procedure TFtEGLWindow.SetSwapInterval(AInterval: Int32);
begin
  FSwapInterval := AInterval;
  if FUseGBMContext then Exit;
  if FHardwareAccelerated and MakeCurrent() then
  begin
    eglSwapInterval(FEGLDisplay, FSwapInterval);
    ReleaseCurrent();
  end;
end;

procedure TFtEGLWindow.SetHardwareAccelerated(AValue: Boolean);
var
  envRenderer: string;
begin
  if FHardwareAccelerated = AValue then Exit;

  if AValue then
  begin
    if (FEGLDisplay = EGL_NO_DISPLAY) then
      FHardwareAccelerated := InitEGL()
    else
      FHardwareAccelerated := True;

    envRenderer := LowerCase(GetEnvironmentVariable('FT_RENDERER'));
    if FHardwareAccelerated and (envRenderer <> 'software') and not Assigned(FCanvasGL) then
    begin
      if MakeCurrent() then
      begin
        try
          FCanvasGL := TFtCanvasGL.Create(Width, Height, FloriaGL());
          if Assigned(FCanvas) then
            FCanvas := nil;
          FCanvas := FCanvasGL;
          FGPURendererMode := True;
        finally
          ReleaseCurrent();
        end;
      end;
    end;
  end
  else
  begin
    if Assigned(FCanvasGL) then
    begin
      if FCanvas = FCanvasGL then
        FCanvas := nil;
      FCanvasGL := nil;
      FGPURendererMode := False;
      if (Width > 0) and (Height > 0) then
      begin
        if FPixelBuffer = nil then
          FPixelBuffer := GetMem(Width * Height * 4);
        FCanvas := TFtCanvasCPU.Create(FPixelBuffer, Width, Height);
      end;
    end;
    FHardwareAccelerated := False;
  end;

  Invalidate();
end;

procedure TFtEGLWindow.SetDirectGPUMode(AValue: Boolean);
begin
  FDirectGPUMode := AValue;
end;

procedure TFtEGLWindow.Repaint();
var
  st: TFtWidgetStyle;
  isTranslucent: Boolean;
  effBgA: Float64;
  bgRadius: Float64;
  curTheme: TFtTheme;
  themeBg: TFtRgbColor;
  slotIdx: Int32;
begin
  // This class overrides Repaint, so the base class's hook never runs here. Without
  // this the input shape is applied once at creation and then stays at the original
  // size: after a resize, everything beyond the old width is click-through and the
  // window looks half dead. Both paint paths must shape.
  ApplyInputShape();

  if FDirectGPUMode and FHardwareAccelerated then
  begin
    FNeedsRepaint := False;
    FFullRepaint := False;
    FHasDirtyRect := False;
    PresentPixels(0, 0, Width, Height, False);
  end
  else if FGPURendererMode and FHardwareAccelerated and Assigned(FCanvasGL) then
  begin
    FNeedsRepaint := False;
    FFullRepaint := False;
    FHasDirtyRect := False;
    if MakeCurrent() then
    begin
      try
        if FDRI3Active then
        begin
          if (Width <= 0) or (Height <= 0) or (not EnsureRenderTarget(Width, Height)) then
          begin
            ReleaseCurrent();
            Exit;
          end;
          slotIdx := AcquireDRI3Slot(Width, Height);
          if slotIdx < 0 then
          begin
            ReleaseCurrent();
            Exit;
          end;
          FloriaGL().BindFramebuffer(GL_FRAMEBUFFER, FRenderFBO);
        end
        else
          slotIdx := -1;

        st := GetResolvedStyle();
        bgRadius := 0.0;
        if st.HasBorderRadius and (st.BorderRadius > 0.0) then
          bgRadius := st.BorderRadius;
        // Same rule as the software path: a rounded background needs a transparent
        // clear, or the corners keep the previous frame.
        isTranslucent := ((FBackgroundOpacity < 0.999) or (st.HasBgColor and (st.BgColor.A < 0.999)) or
                          (bgRadius > 0.0) or
                          (FWindowType in [ftwtPopupMenu, ftwtDropdownMenu, ftwtTooltip]));
        curTheme := FtGetTheme();
        themeBg := curTheme.GetWindowBgColor();

        // 1. Begin frame & reset clipping (ensures viewport and state are set before clear)
        FCanvasGL.BeginFrame(Width, Height);
        FCanvasGL.ResetAllClipping();

        // 2. Clear OpenGL buffer
        if isTranslucent then
        begin
          if Assigned(glClearColor) and Assigned(glClear) then
          begin
            glClearColor(0.0, 0.0, 0.0, 0.0);
            glClear(GL_COLOR_BUFFER_BIT);
          end;
        end
        else
        begin
          if Assigned(glClearColor) and Assigned(glClear) then
          begin
            if st.HasBgColor then
              glClearColor(st.BgColor.R, st.BgColor.G, st.BgColor.B, 1.0)
            else
              glClearColor(themeBg.R / 255.0, themeBg.G / 255.0, themeBg.B / 255.0, 1.0);
            glClear(GL_COLOR_BUFFER_BIT);
          end;
        end;

        // 3. Draw solid window background unless translucent popup/tooltip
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

        // 4. Draw widgets hierarchy
        Self.Draw(FCanvasGL);
        FCanvasGL.EndFrame();

        // Custom OpenGL rendering overlay if registered
        if Assigned(FOnGLDraw) then
          FOnGLDraw(Self, Width, Height);

        if FDRI3Active then
        begin
          FloriaGL().BindFramebuffer(GL_FRAMEBUFFER, FDRI3Slots[slotIdx].FboId);
          DrawTexturedQuad(FRenderTex, False, Width, Height, Width, Height);
          PresentDRI3Slot(slotIdx);
          ReleaseCurrent();
        end
        else
          eglSwapBuffers(FEGLDisplay, FEGLSurface);
      except
        if FDRI3Active then
          FloriaGL().BindFramebuffer(GL_FRAMEBUFFER, 0);
        ReleaseCurrent();
        raise;
      end;
    end
    else
      inherited Repaint();
  end
  else
    inherited Repaint();
end;

procedure TFtEGLWindow.Resize(NewW, NewH: Int32; AApplyToBackend: Boolean);
begin
  if FGPURendererMode and (FCanvas = FCanvasGL) then
    FCanvas := nil;

  inherited Resize(NewW, NewH, AApplyToBackend);

  if FGPURendererMode and FHardwareAccelerated then
  begin
    if Assigned(FCanvas) and (FCanvas <> FCanvasGL) then
      FCanvas := nil;

    if Assigned(FCanvasGL) then
      FCanvasGL.Resize(Width, Height)
    else if MakeCurrent() then
    begin
      try
        FCanvasGL := TFtCanvasGL.Create(Width, Height, FloriaGL());
      finally
        ReleaseCurrent();
      end;
    end;
    FCanvas := FCanvasGL;
  end;
end;

procedure TFtEGLWindow.UpdateTexture(dirtyX, dirtyY, dirtyW, dirtyH: Int32; isPartial: Boolean);
begin
  glBindTexture(GL_TEXTURE_2D, FTextureID);

  if (FTextureWidth <> Width) or (FTextureHeight <> Height) then
  begin
    FTextureWidth  := Width;
    FTextureHeight := Height;
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, Width, Height, 0,
                 GL_BGRA_EXT, GL_UNSIGNED_BYTE, FPixelBuffer);
    Exit;
  end;

  if isPartial and Assigned(glPixelStorei) and (dirtyW > 0) and (dirtyH > 0) then
  begin
    glPixelStorei(GL_UNPACK_ROW_LENGTH, Width);
    glPixelStorei(GL_UNPACK_SKIP_PIXELS, dirtyX);
    glPixelStorei(GL_UNPACK_SKIP_ROWS, dirtyY);
    glTexSubImage2D(GL_TEXTURE_2D, 0, dirtyX, dirtyY, dirtyW, dirtyH,
                    GL_BGRA_EXT, GL_UNSIGNED_BYTE, FPixelBuffer);
    glPixelStorei(GL_UNPACK_ROW_LENGTH, 0);
    glPixelStorei(GL_UNPACK_SKIP_PIXELS, 0);
    glPixelStorei(GL_UNPACK_SKIP_ROWS, 0);
  end
  else
  begin
    glTexSubImage2D(GL_TEXTURE_2D, 0, 0, 0, Width, Height,
                    GL_BGRA_EXT, GL_UNSIGNED_BYTE, FPixelBuffer);
  end;
end;

procedure TFtEGLWindow.HandleRawEvent(const ARaw: TX11Bytes);
var
  pev: TX11PresentEvent;
  k: Int32;
begin
  inherited HandleRawEvent(ARaw);
  if FDRI3Active and X11DecodePresentEvent(GSharedPresentInfo, ARaw, pev) then
  begin
    if pev.Kind = pekIdleNotify then
    begin
      for k := 0 to DRI3_SLOT_COUNT - 1 do
      begin
        if FDRI3Slots[k].PixmapId = pev.Pixmap then
        begin
          FDRI3Slots[k].Busy := False;
          Break;
        end;
      end;
    end;
  end;
end;

function TFtEGLWindow.EnsureRenderTarget(AW, AH: Int32): Boolean;
var
  gl: TGLEngine;
begin
  Result := False;
  if (AW <= 0) or (AH <= 0) then Exit;
  if (FRenderFBO <> 0) and (FRenderTex <> 0) and (FRenderW = AW) and (FRenderH = AH) then
    Exit(True);

  gl := FloriaGL();
  if not gl.Available then Exit;

  if FRenderFBO <> 0 then
  begin
    gl.DeleteFramebuffers(1, @FRenderFBO);
    FRenderFBO := 0;
  end;
  if FRenderTex <> 0 then
  begin
    glDeleteTextures(1, @FRenderTex);
    FRenderTex := 0;
  end;

  glGenTextures(1, @FRenderTex);
  glBindTexture(GL_TEXTURE_2D, FRenderTex);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
  glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, AW, AH, 0, GL_BGRA_EXT, GL_UNSIGNED_BYTE, nil);

  gl.GenFramebuffers(1, @FRenderFBO);
  gl.BindFramebuffer(GL_FRAMEBUFFER, FRenderFBO);
  gl.FramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, FRenderTex, 0);
  Result := (gl.CheckFramebufferStatus(GL_FRAMEBUFFER) = GL_FRAMEBUFFER_COMPLETE);
  gl.BindFramebuffer(GL_FRAMEBUFFER, 0);

  if Result then
  begin
    FRenderW := AW;
    FRenderH := AH;
  end
  else
  begin
    gl.DeleteFramebuffers(1, @FRenderFBO);
    FRenderFBO := 0;
    glDeleteTextures(1, @FRenderTex);
    FRenderTex := 0;
    FRenderW := 0;
    FRenderH := 0;
  end;
end;

function TFtEGLWindow.AcquireDRI3Slot(AW, AH: Int32): Int32;
var
  k, chosen: Int32;
  Conn: TX11Connection;
  gl: TGLEngine;
  eglEng: TEGLEngine;
  texId, fboId, pixId: UInt32;
  img: EGLImage;
  fourcc, numPlanes: cint;
  mods: array[0..3] of UInt64;
  fds, strides, offsets: array[0..3] of cint;
  stridesU, offsetsU: array of UInt32;
  fdsArr: array of cint;
  depth, bpp: Byte;
  ok: Boolean;
begin
  Result := -1;
  Conn := FConnection;
  if (AW <= 0) or (AH <= 0) or (Conn = nil) or (not Conn.Connected) then Exit;

  chosen := -1;
  for k := 0 to DRI3_SLOT_COUNT - 1 do
  begin
    if not FDRI3Slots[(FDRI3NextSlot + k) mod DRI3_SLOT_COUNT].Busy then
    begin
      chosen := (FDRI3NextSlot + k) mod DRI3_SLOT_COUNT;
      Break;
    end;
  end;
  if chosen < 0 then
    chosen := FDRI3NextSlot;
  FDRI3NextSlot := (chosen + 1) mod DRI3_SLOT_COUNT;

  if (FDRI3Slots[chosen].PixmapId <> 0) and
     (FDRI3Slots[chosen].Width = AW) and
     (FDRI3Slots[chosen].Height = AH) then
    Exit(chosen);

  gl := FloriaGL();
  eglEng := FloriaEGL();

  if FDRI3Slots[chosen].PixmapId <> 0 then
  begin
    X11FreePixmap(Conn, FDRI3Slots[chosen].PixmapId);
    FDRI3Slots[chosen].PixmapId := 0;
  end;
  if FDRI3Slots[chosen].FboId <> 0 then
  begin
    gl.DeleteFramebuffers(1, @FDRI3Slots[chosen].FboId);
    FDRI3Slots[chosen].FboId := 0;
  end;
  if FDRI3Slots[chosen].TexId <> 0 then
  begin
    glDeleteTextures(1, @FDRI3Slots[chosen].TexId);
    FDRI3Slots[chosen].TexId := 0;
  end;

  texId := 0;
  fboId := 0;
  glGenTextures(1, @texId);
  glBindTexture(GL_TEXTURE_2D, texId);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
  glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, AW, AH, 0, GL_BGRA_EXT, GL_UNSIGNED_BYTE, nil);

  gl.GenFramebuffers(1, @fboId);
  gl.BindFramebuffer(GL_FRAMEBUFFER, fboId);
  gl.FramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, texId, 0);
  ok := (gl.CheckFramebufferStatus(GL_FRAMEBUFFER) = GL_FRAMEBUFFER_COMPLETE);
  gl.BindFramebuffer(GL_FRAMEBUFFER, 0);
  if not ok then
  begin
    gl.DeleteFramebuffers(1, @fboId);
    glDeleteTextures(1, @texId);
    Exit(-1);
  end;

  img := eglEng.eglCreateImage(FEGLDisplay, FEGLContext, EGL_GL_TEXTURE_2D_KHR,
    EGLClientBuffer(Pointer(UInt64(texId))), nil);
  if img = EGL_NO_IMAGE then
  begin
    gl.DeleteFramebuffers(1, @fboId);
    glDeleteTextures(1, @texId);
    Exit(-1);
  end;

  fourcc := 0;
  numPlanes := 0;
  for k := 0 to 3 do
  begin
    mods[k] := 0;
    fds[k] := -1;
    strides[k] := 0;
    offsets[k] := 0;
  end;

  ok := (GeglExportDMABUFImageQueryMESA(FEGLDisplay, img, @fourcc, @numPlanes, @mods[0]) = EGL_TRUE) and
        (numPlanes >= 1) and (numPlanes <= 4) and
        (GeglExportDMABUFImageMESA(FEGLDisplay, img, @fds[0], @strides[0], @offsets[0]) = EGL_TRUE);
  eglEng.eglDestroyImage(FEGLDisplay, img);

  if not ok then
  begin
    for k := 0 to 3 do
      if fds[k] >= 0 then X11CloseFd(fds[k]);
    gl.DeleteFramebuffers(1, @fboId);
    glDeleteTextures(1, @texId);
    Exit(-1);
  end;

  SetLength(stridesU, numPlanes);
  SetLength(offsetsU, numPlanes);
  SetLength(fdsArr, numPlanes);
  for k := 0 to numPlanes - 1 do
  begin
    stridesU[k] := UInt32(strides[k]);
    offsetsU[k] := UInt32(offsets[k]);
    fdsArr[k] := fds[k];
  end;

  depth := FDepth;
  if depth = 0 then depth := 24;
  bpp := 32;
  pixId := Conn.GenerateId();

  if (GSharedDRI3Info.MajorVersion > 1) or (GSharedDRI3Info.MinorVersion >= 2) then
    ok := X11DRI3PixmapFromBuffers(Conn, GSharedDRI3Info, pixId, FWindow,
      UInt16(AW), UInt16(AH), stridesU, offsetsU, depth, bpp, mods[0], fdsArr)
  else if numPlanes = 1 then
    ok := X11DRI3PixmapFromBuffer(Conn, GSharedDRI3Info, pixId, FWindow,
      stridesU[0] * UInt32(AH), UInt16(AW), UInt16(AH), UInt16(stridesU[0]),
      depth, bpp, fdsArr[0])
  else
    ok := False;

  for k := 0 to numPlanes - 1 do
    if fdsArr[k] >= 0 then
      X11CloseFd(fdsArr[k]);

  if not ok then
  begin
    gl.DeleteFramebuffers(1, @fboId);
    glDeleteTextures(1, @texId);
    Exit(-1);
  end;

  FDRI3Slots[chosen].TexId := texId;
  FDRI3Slots[chosen].FboId := fboId;
  FDRI3Slots[chosen].PixmapId := pixId;
  FDRI3Slots[chosen].Width := AW;
  FDRI3Slots[chosen].Height := AH;
  FDRI3Slots[chosen].Busy := False;
  Result := chosen;
end;

procedure TFtEGLWindow.PresentDRI3Slot(ASlotIdx: Int32);
var
  Conn: TX11Connection;
begin
  Conn := FConnection;
  if (ASlotIdx < 0) or (ASlotIdx >= DRI3_SLOT_COUNT) then Exit;
  if (Conn = nil) or (not Conn.Connected) or (FWindow = 0) then Exit;

  if Assigned(glFinish) then
    glFinish()
  else if Assigned(glFlush) then
    glFlush();

  FloriaGL().BindFramebuffer(GL_FRAMEBUFFER, 0);

  Inc(FPresentSerial);
  if FPresentSerial = 0 then FPresentSerial := 1;
  FDRI3Slots[ASlotIdx].Busy := True;

  X11PresentPixmap(Conn, GSharedPresentInfo, FWindow,
    FDRI3Slots[ASlotIdx].PixmapId, FPresentSerial);
  Conn.Flush();
end;

procedure TFtEGLWindow.DrawTexturedQuad(ATexId: UInt32; AFlipForTopOriginFBO: Boolean;
  AW, AH, ASurfW, ASurfH: Int32);
const
  QUAD_DATA_NORMAL: array[0..23] of Float32 = (
    // X,     Y,   U,   V
    -1.0,  1.0, 0.0, 0.0,
    -1.0, -1.0, 0.0, 1.0,
     1.0, -1.0, 1.0, 1.0,

    -1.0,  1.0, 0.0, 0.0,
     1.0, -1.0, 1.0, 1.0,
     1.0,  1.0, 1.0, 0.0
  );
  QUAD_DATA_FBO_FLIP: array[0..23] of Float32 = (
    // Y=-1 maps to DMA-BUF top row (V=0.0); Y=+1 maps to bottom row (V=1.0)
    -1.0, -1.0, 0.0, 0.0,
    -1.0,  1.0, 0.0, 1.0,
     1.0,  1.0, 1.0, 1.0,

    -1.0, -1.0, 0.0, 0.0,
     1.0,  1.0, 1.0, 1.0,
     1.0, -1.0, 1.0, 0.0
  );
var
  gl: TGLEngine;
  vpY: Int32;
  posPtr, texPtr: Pointer;
begin
  gl := FloriaGL();
  if gl.Available then
  begin
    if Assigned(gl.Disable) then
    begin
      gl.Disable(GL_BLEND);
      gl.Disable(GL_SCISSOR_TEST);
    end;
    if Assigned(gl.BindBuffer) then
      gl.BindBuffer(GL_ARRAY_BUFFER, 0);
    if Assigned(gl.ActiveTexture) then
      gl.ActiveTexture(GL_TEXTURE0);
  end;

  vpY := ASurfH - AH;
  if (ASurfW <> AW) or (ASurfH <> AH) then
  begin
    glViewport(0, 0, ASurfW, ASurfH);
    glClearColor(0.0, 0.0, 0.0, 1.0);
    glClear(GL_COLOR_BUFFER_BIT);
  end;

  glViewport(0, vpY, AW, AH);
  glBindTexture(GL_TEXTURE_2D, ATexId);
  glUseProgram(FProgramID);

  if AFlipForTopOriginFBO then
  begin
    posPtr := @QUAD_DATA_FBO_FLIP[0];
    texPtr := @QUAD_DATA_FBO_FLIP[2];
  end
  else
  begin
    posPtr := @QUAD_DATA_NORMAL[0];
    texPtr := @QUAD_DATA_NORMAL[2];
  end;

  if FPosLoc >= 0 then
  begin
    glEnableVertexAttribArray(FPosLoc);
    glVertexAttribPointer(FPosLoc, 2, GL_FLOAT, False, 16, posPtr);
  end;

  if FTexLoc >= 0 then
  begin
    glEnableVertexAttribArray(FTexLoc);
    glVertexAttribPointer(FTexLoc, 2, GL_FLOAT, False, 16, texPtr);
  end;

  if FTexUniformLoc >= 0 then
    glUniform1i(FTexUniformLoc, 0);

  glDrawArrays(GL_TRIANGLES, 0, 6);

  if FPosLoc >= 0 then
    glDisableVertexAttribArray(FPosLoc);
  if FTexLoc >= 0 then
    glDisableVertexAttribArray(FTexLoc);
end;

procedure TFtEGLWindow.RenderQuad();
var
  surfW, surfH: EGLint;
begin
  surfW := Width;
  surfH := Height;
  if (not FDRI3Active) and (FEGLDisplay <> EGL_NO_DISPLAY) and (FEGLSurface <> EGL_NO_SURFACE) then
  begin
    eglQuerySurface(FEGLDisplay, FEGLSurface, EGL_WIDTH, @surfW);
    eglQuerySurface(FEGLDisplay, FEGLSurface, EGL_HEIGHT, @surfH);
  end;
  DrawTexturedQuad(FTextureID, FDRI3Active, Width, Height, surfW, surfH);
end;

procedure TFtEGLWindow.PresentPixels(dirtyX, dirtyY, dirtyW, dirtyH: Int32; isPartial: Boolean);
var
  surfW, surfH: EGLint;
  slotIdx: Int32;
begin
  if not FHardwareAccelerated then
  begin
    inherited PresentPixels(dirtyX, dirtyY, dirtyW, dirtyH, isPartial);
    Exit;
  end;

  if MakeCurrent() then
  begin
    if FDRI3Active then
    begin
      if (Width <= 0) or (Height <= 0) then
      begin
        ReleaseCurrent();
        Exit;
      end;
      slotIdx := AcquireDRI3Slot(Width, Height);
      if slotIdx < 0 then
      begin
        ReleaseCurrent();
        inherited PresentPixels(dirtyX, dirtyY, dirtyW, dirtyH, isPartial);
        Exit;
      end;

      if FDirectGPUMode then
      begin
        if not EnsureRenderTarget(Width, Height) then
        begin
          ReleaseCurrent();
          Exit;
        end;
        FloriaGL().BindFramebuffer(GL_FRAMEBUFFER, FRenderFBO);
        glViewport(0, 0, Width, Height);
        if Assigned(FOnGLDraw) then
          FOnGLDraw(Self, Width, Height);
        FloriaGL().BindFramebuffer(GL_FRAMEBUFFER, FDRI3Slots[slotIdx].FboId);
        DrawTexturedQuad(FRenderTex, False, Width, Height, Width, Height);
      end
      else
      begin
        UpdateTexture(dirtyX, dirtyY, dirtyW, dirtyH, isPartial);
        FloriaGL().BindFramebuffer(GL_FRAMEBUFFER, FDRI3Slots[slotIdx].FboId);
        DrawTexturedQuad(FTextureID, True, Width, Height, Width, Height);
      end;

      PresentDRI3Slot(slotIdx);
      ReleaseCurrent();
      Exit;
    end;

    if FDirectGPUMode then
    begin
      surfW := Width;
      surfH := Height;
      if (FEGLDisplay <> EGL_NO_DISPLAY) and (FEGLSurface <> EGL_NO_SURFACE) then
      begin
        eglQuerySurface(FEGLDisplay, FEGLSurface, EGL_WIDTH, @surfW);
        eglQuerySurface(FEGLDisplay, FEGLSurface, EGL_HEIGHT, @surfH);
      end;
      glViewport(0, 0, surfW, surfH);

      // Custom OpenGL rendering if registered
      if Assigned(FOnGLDraw) then
        FOnGLDraw(Self, surfW, surfH);

      eglSwapBuffers(FEGLDisplay, FEGLSurface);
    end
    else
    begin
      UpdateTexture(dirtyX, dirtyY, dirtyW, dirtyH, isPartial);
      RenderQuad();

      // Custom OpenGL rendering overlay if registered
      if Assigned(FOnGLDraw) then
        FOnGLDraw(Self, Width, Height);

      eglSwapBuffers(FEGLDisplay, FEGLSurface);
    end;
  end
  else
    inherited PresentPixels(dirtyX, dirtyY, dirtyW, dirtyH, isPartial);
end;

initialization

finalization
  CleanupSharedGBMState();
  if GGBMLibHandle <> nil then
  begin
    UnloadLibrary(GGBMLibHandle);
    GGBMLibHandle := nil;
  end;

  if (GSharedEGLDisplay <> EGL_NO_DISPLAY) and (GSharedEGLContext <> EGL_NO_CONTEXT) then
  begin
    eglDestroyContext(GSharedEGLDisplay, GSharedEGLContext);
    GSharedEGLContext := EGL_NO_CONTEXT;
    GSharedEGLDisplay := EGL_NO_DISPLAY;
  end;

  if GGLESLibHandle <> nil then
  begin
    UnloadLibrary(GGLESLibHandle);
    GGLESLibHandle := nil;
  end;

  if Assigned(GSharedXDisplay) and Assigned(GXCloseDisplay) then
  begin
    GXCloseDisplay(GSharedXDisplay);
    GSharedXDisplay := nil;
    GSharedXRefCount := 0;
  end;

  if GX11LibHandle <> nil then
  begin
    UnloadLibrary(GX11LibHandle);
    GX11LibHandle := nil;
  end;
{$ENDIF}

end.
