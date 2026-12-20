unit Floria.Toolkit.Backend;

// Floria.Toolkit.Backend
// ======================
// Compile-time platform backend dispatcher for Floria Toolkit.
// Selects Floria.Toolkit.Backend.Win32 on windows-x86_64 and
// Floria.Toolkit.Backend.X11 + Floria.Toolkit.Backend.EGL on Linux/Unix.

interface

uses
  {$IFDEF WINDOWS}
  Floria.Toolkit.Backend.Win32,
  Floria.Toolkit.Backend.WGL,
  {$ELSE}
  Floria.Toolkit.Backend.X11,
  Floria.Toolkit.Backend.EGL,
  {$ENDIF}
  Floria.Toolkit.Window;

type
  {$IFDEF WINDOWS}
  TFtWindow           = Floria.Toolkit.Backend.Win32.TFtWindow;
  TFtWin32Window      = Floria.Toolkit.Backend.Win32.TFtWin32Window;
  TFtWGLWindow        = Floria.Toolkit.Backend.WGL.TFtWGLWindow;
  TFtHintWindow       = Floria.Toolkit.Backend.Win32.TFtHintWindow;
  TFtEventFilterFunc  = Floria.Toolkit.Backend.Win32.TFtEventFilterFunc;
  TFtEventFilterEvent = Floria.Toolkit.Backend.Win32.TFtEventFilterEvent;
  TFtTickProc         = Floria.Toolkit.Backend.Win32.TFtTickProc;
  TFtTickEvent        = Floria.Toolkit.Backend.Win32.TFtTickEvent;
  TFtRuntimeTickEvent = Floria.Toolkit.Backend.Win32.TFtRuntimeTickEvent;
  {$ELSE}
  TFtWindow           = Floria.Toolkit.Backend.EGL.TFtWindow;
  TFtX11Window        = Floria.Toolkit.Backend.X11.TFtX11Window;
  TFtEGLWindow        = Floria.Toolkit.Backend.EGL.TFtEGLWindow;
  TFtHintWindow       = Floria.Toolkit.Backend.X11.TFtHintWindow;
  TFtEventFilterFunc  = Floria.Toolkit.Backend.X11.TFtEventFilterFunc;
  TFtEventFilterEvent = Floria.Toolkit.Backend.X11.TFtEventFilterEvent;
  TFtTickProc         = Floria.Toolkit.Backend.X11.TFtTickProc;
  TFtTickEvent        = Floria.Toolkit.Backend.X11.TFtTickEvent;
  TFtRuntimeTickEvent = Floria.Toolkit.Backend.X11.TFtRuntimeTickEvent;
  {$ENDIF}

procedure FtBackendInit();
procedure FtBackendMainLoop();
procedure FtBackendProcessEvents();
procedure FtBackendQuit();
procedure FtBackendCleanup();
function  FtBackendCanAutoInit(): Boolean;
function  FtBackendIsReady(): Boolean;

function  FtGetScreenWidth(): Int32;
function  FtGetScreenHeight(): Int32;

procedure FtRegisterEventFilter(AFilter: TFtEventFilterFunc); overload;
procedure FtRegisterEventFilter(AFilter: TFtEventFilterEvent); overload;
procedure FtClearEventFilter();
procedure FtSetTickCallback(ACallback: TFtTickProc); overload;
procedure FtSetTickCallback(ACallback: TFtTickEvent); overload;
procedure FtClearTickCallback();
procedure FtRegisterRuntimeTick(ACallback: TFtRuntimeTickEvent);
procedure FtUnregisterRuntimeTick(ACallback: TFtRuntimeTickEvent);
procedure FtSetTimer(AIntervalMs: Int32; ACallback: TFtTickProc); overload;
procedure FtSetTimer(AIntervalMs: Int32; ACallback: TFtTickEvent); overload;
procedure FtClearTimer();

function  FtEGLIsAvailable(): Boolean;
function  FtIsEGLEnabled(): Boolean;
function  FtEnableEGLBackend(AEnable: Boolean = True; AForce: Boolean = False): Boolean;

function  FtWGLIsAvailable(): Boolean;
function  FtIsWGLEnabled(): Boolean;
function  FtEnableWGLBackend(AEnable: Boolean = True; AForce: Boolean = False): Boolean;

implementation

uses
  SysUtils;

procedure FtBackendInit();
begin
  {$IFDEF WINDOWS}
  Floria.Toolkit.Backend.Win32.FtBackendInit();
  {$ELSE}
  Floria.Toolkit.Backend.X11.FtBackendInit();
  {$ENDIF}
end;

procedure FtBackendMainLoop();
begin
  {$IFDEF WINDOWS}
  Floria.Toolkit.Backend.Win32.FtBackendMainLoop();
  {$ELSE}
  Floria.Toolkit.Backend.X11.FtBackendMainLoop();
  {$ENDIF}
end;

procedure FtBackendProcessEvents();
begin
  {$IFDEF WINDOWS}
  Floria.Toolkit.Backend.Win32.FtBackendProcessEvents();
  {$ELSE}
  Floria.Toolkit.Backend.X11.FtBackendProcessEvents();
  {$ENDIF}
end;

procedure FtBackendQuit();
begin
  {$IFDEF WINDOWS}
  Floria.Toolkit.Backend.Win32.FtBackendQuit();
  {$ELSE}
  Floria.Toolkit.Backend.X11.FtBackendQuit();
  {$ENDIF}
end;

procedure FtBackendCleanup();
begin
  {$IFDEF WINDOWS}
  Floria.Toolkit.Backend.Win32.FtBackendCleanup();
  {$ELSE}
  Floria.Toolkit.Backend.X11.FtBackendCleanup();
  {$ENDIF}
end;

function FtBackendCanAutoInit(): Boolean;
begin
  {$IFDEF WINDOWS}
  Result := True;
  {$ELSE}
  Result := GetEnvironmentVariable('DISPLAY') <> '';
  {$ENDIF}
end;

function FtBackendIsReady(): Boolean;
begin
  {$IFDEF WINDOWS}
  Result := Floria.Toolkit.Backend.Win32.FtBackendIsInitialized();
  {$ELSE}
  Result := Assigned(Floria.Toolkit.Backend.X11.GConnection);
  {$ENDIF}
end;

function FtGetScreenWidth(): Int32;
begin
  {$IFDEF WINDOWS}
  Result := Floria.Toolkit.Backend.Win32.FtGetScreenWidth();
  {$ELSE}
  Result := Floria.Toolkit.Backend.X11.FtGetScreenWidth();
  {$ENDIF}
end;

function FtGetScreenHeight(): Int32;
begin
  {$IFDEF WINDOWS}
  Result := Floria.Toolkit.Backend.Win32.FtGetScreenHeight();
  {$ELSE}
  Result := Floria.Toolkit.Backend.X11.FtGetScreenHeight();
  {$ENDIF}
end;

procedure FtRegisterEventFilter(AFilter: TFtEventFilterFunc);
begin
  {$IFDEF WINDOWS}
  Floria.Toolkit.Backend.Win32.FtRegisterEventFilter(AFilter);
  {$ELSE}
  Floria.Toolkit.Backend.X11.FtRegisterEventFilter(AFilter);
  {$ENDIF}
end;

procedure FtRegisterEventFilter(AFilter: TFtEventFilterEvent);
begin
  {$IFDEF WINDOWS}
  Floria.Toolkit.Backend.Win32.FtRegisterEventFilter(AFilter);
  {$ELSE}
  Floria.Toolkit.Backend.X11.FtRegisterEventFilter(AFilter);
  {$ENDIF}
end;

procedure FtClearEventFilter();
begin
  {$IFDEF WINDOWS}
  Floria.Toolkit.Backend.Win32.FtClearEventFilter();
  {$ELSE}
  Floria.Toolkit.Backend.X11.FtClearEventFilter();
  {$ENDIF}
end;

procedure FtSetTickCallback(ACallback: TFtTickProc);
begin
  {$IFDEF WINDOWS}
  Floria.Toolkit.Backend.Win32.FtSetTickCallback(ACallback);
  {$ELSE}
  Floria.Toolkit.Backend.X11.FtSetTickCallback(ACallback);
  {$ENDIF}
end;

procedure FtSetTickCallback(ACallback: TFtTickEvent);
begin
  {$IFDEF WINDOWS}
  Floria.Toolkit.Backend.Win32.FtSetTickCallback(ACallback);
  {$ELSE}
  Floria.Toolkit.Backend.X11.FtSetTickCallback(ACallback);
  {$ENDIF}
end;

procedure FtClearTickCallback();
begin
  {$IFDEF WINDOWS}
  Floria.Toolkit.Backend.Win32.FtClearTickCallback();
  {$ELSE}
  Floria.Toolkit.Backend.X11.FtClearTickCallback();
  {$ENDIF}
end;

procedure FtRegisterRuntimeTick(ACallback: TFtRuntimeTickEvent);
begin
  {$IFDEF WINDOWS}
  Floria.Toolkit.Backend.Win32.FtRegisterRuntimeTick(ACallback);
  {$ELSE}
  Floria.Toolkit.Backend.X11.FtRegisterRuntimeTick(ACallback);
  {$ENDIF}
end;

procedure FtUnregisterRuntimeTick(ACallback: TFtRuntimeTickEvent);
begin
  {$IFDEF WINDOWS}
  Floria.Toolkit.Backend.Win32.FtUnregisterRuntimeTick(ACallback);
  {$ELSE}
  Floria.Toolkit.Backend.X11.FtUnregisterRuntimeTick(ACallback);
  {$ENDIF}
end;

procedure FtSetTimer(AIntervalMs: Int32; ACallback: TFtTickProc);
begin
  {$IFDEF WINDOWS}
  Floria.Toolkit.Backend.Win32.FtSetTimer(AIntervalMs, ACallback);
  {$ELSE}
  Floria.Toolkit.Backend.X11.FtSetTimer(AIntervalMs, ACallback);
  {$ENDIF}
end;

procedure FtSetTimer(AIntervalMs: Int32; ACallback: TFtTickEvent);
begin
  {$IFDEF WINDOWS}
  Floria.Toolkit.Backend.Win32.FtSetTimer(AIntervalMs, ACallback);
  {$ELSE}
  Floria.Toolkit.Backend.X11.FtSetTimer(AIntervalMs, ACallback);
  {$ENDIF}
end;

procedure FtClearTimer();
begin
  {$IFDEF WINDOWS}
  Floria.Toolkit.Backend.Win32.FtClearTimer();
  {$ELSE}
  Floria.Toolkit.Backend.X11.FtClearTimer();
  {$ENDIF}
end;

function FtEGLIsAvailable(): Boolean;
begin
  {$IFDEF WINDOWS}
  Result := Floria.Toolkit.Backend.Win32.FtEGLIsAvailable();
  {$ELSE}
  Result := Floria.Toolkit.Backend.EGL.FtEGLIsAvailable();
  {$ENDIF}
end;

function FtIsEGLEnabled(): Boolean;
begin
  {$IFDEF WINDOWS}
  Result := Floria.Toolkit.Backend.Win32.FtIsEGLEnabled();
  {$ELSE}
  Result := Floria.Toolkit.Backend.EGL.FtIsEGLEnabled();
  {$ENDIF}
end;

function FtEnableEGLBackend(AEnable: Boolean; AForce: Boolean): Boolean;
begin
  {$IFDEF WINDOWS}
  Result := Floria.Toolkit.Backend.Win32.FtEnableEGLBackend(AEnable, AForce);
  {$ELSE}
  Result := Floria.Toolkit.Backend.EGL.FtEnableEGLBackend(AEnable, AForce);
  {$ENDIF}
end;

function FtWGLIsAvailable(): Boolean;
begin
  {$IFDEF WINDOWS}
  Result := Floria.Toolkit.Backend.WGL.FtWGLIsAvailable();
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

function FtIsWGLEnabled(): Boolean;
begin
  {$IFDEF WINDOWS}
  Result := Floria.Toolkit.Backend.WGL.FtIsWGLEnabled();
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

function FtEnableWGLBackend(AEnable: Boolean; AForce: Boolean): Boolean;
begin
  {$IFDEF WINDOWS}
  Result := Floria.Toolkit.Backend.WGL.FtEnableWGLBackend(AEnable, AForce);
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

end.
