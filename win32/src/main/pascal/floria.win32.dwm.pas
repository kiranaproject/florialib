unit Floria.Win32.Dwm;

// Floria.Win32.Dwm
// ================
// Dynamic loaders for Windows Desktop Window Manager (dwmapi.dll) and
// Per-Monitor DPI v2 helpers (user32.dll). Zero hard link-time dependencies
// so executables remain portable across Windows 10, Windows 11, and Wine.

interface

uses
  Floria.Win32.Types;

const
  DWMWA_USE_IMMERSIVE_DARK_MODE_OLD = 19;
  DWMWA_USE_IMMERSIVE_DARK_MODE     = 20;
  DWMWA_WINDOW_CORNER_PREFERENCE    = 33;

  DWMWCP_DEFAULT    = 0;
  DWMWCP_DONOTROUND = 1;
  DWMWCP_ROUND      = 2;
  DWMWCP_ROUNDSMALL = 3;

function Win32DwmIsAvailable(): Boolean;
function Win32DwmSetDarkTitleBar(AHwnd: Pointer; ADark: Boolean): Boolean;
function Win32DwmSetCornerPreference(AHwnd: Pointer; APreference: UInt32): Boolean;
function Win32DwmExtendFrameIntoClientArea(AHwnd: Pointer; ALeft, ARight, ATop, ABottom: Int32): Boolean;

function Win32EnablePerMonitorDpiAwareness(): Boolean;
function Win32GetWindowDpi(AHwnd: Pointer): UInt32;
function Win32GetSystemDpi(): UInt32;

implementation

{$IFDEF WINDOWS}
uses
  Floria.DynLib;

type
  TDwmExtendFrameIntoClientArea = function(AHwnd: Pointer; const AMargins: TWinMargins): Int32; cdecl;
  TDwmSetWindowAttribute = function(AHwnd: Pointer; ADwAttribute: UInt32; APvAttribute: Pointer; ACbAttribute: UInt32): Int32; cdecl;
  TSetProcessDpiAwarenessContext = function(AValue: Pointer): Int32; cdecl;
  TGetDpiForWindow = function(AHwnd: Pointer): UInt32; cdecl;
  TGetDpiForSystem = function(): UInt32; cdecl;

var
  GDwmLoaded: Boolean = False;
  GDwmLib: TLibHandle = nil;
  GDwmExtendFrame: TDwmExtendFrameIntoClientArea = nil;
  GDwmSetAttr: TDwmSetWindowAttribute = nil;

  GDpiLoaded: Boolean = False;
  GUser32Lib: TLibHandle = nil;
  GSetDpiContext: TSetProcessDpiAwarenessContext = nil;
  GGetDpiForWindow: TGetDpiForWindow = nil;
  GGetDpiForSystem: TGetDpiForSystem = nil;

procedure EnsureDwmLoaded();
begin
  if GDwmLoaded then Exit;
  GDwmLoaded := True;
  GDwmLib := LoadLibrary('dwmapi.dll');
  if GDwmLib <> NilHandle then
  begin
    GDwmExtendFrame := TDwmExtendFrameIntoClientArea(GetProcedureAddress(GDwmLib, 'DwmExtendFrameIntoClientArea'));
    GDwmSetAttr := TDwmSetWindowAttribute(GetProcedureAddress(GDwmLib, 'DwmSetWindowAttribute'));
  end;
end;

procedure EnsureDpiLoaded();
begin
  if GDpiLoaded then Exit;
  GDpiLoaded := True;
  GUser32Lib := LoadLibrary('user32.dll');
  if GUser32Lib <> NilHandle then
  begin
    GSetDpiContext := TSetProcessDpiAwarenessContext(GetProcedureAddress(GUser32Lib, 'SetProcessDpiAwarenessContext'));
    GGetDpiForWindow := TGetDpiForWindow(GetProcedureAddress(GUser32Lib, 'GetDpiForWindow'));
    GGetDpiForSystem := TGetDpiForSystem(GetProcedureAddress(GUser32Lib, 'GetDpiForSystem'));
  end;
end;

function Win32DwmIsAvailable(): Boolean;
begin
  EnsureDwmLoaded();
  Result := Assigned(GDwmSetAttr) or Assigned(GDwmExtendFrame);
end;

function Win32DwmSetDarkTitleBar(AHwnd: Pointer; ADark: Boolean): Boolean;
var
  val: Int32;
  hr: Int32;
begin
  Result := False;
  if AHwnd = nil then Exit;
  EnsureDwmLoaded();
  if not Assigned(GDwmSetAttr) then Exit;

  if ADark then val := 1 else val := 0;
  hr := GDwmSetAttr(AHwnd, DWMWA_USE_IMMERSIVE_DARK_MODE, @val, SizeOf(val));
  if hr <> 0 then
    hr := GDwmSetAttr(AHwnd, DWMWA_USE_IMMERSIVE_DARK_MODE_OLD, @val, SizeOf(val));
  Result := hr = 0;
end;

function Win32DwmSetCornerPreference(AHwnd: Pointer; APreference: UInt32): Boolean;
var
  pref: UInt32;
begin
  Result := False;
  if AHwnd = nil then Exit;
  EnsureDwmLoaded();
  if not Assigned(GDwmSetAttr) then Exit;

  pref := APreference;
  Result := GDwmSetAttr(AHwnd, DWMWA_WINDOW_CORNER_PREFERENCE, @pref, SizeOf(pref)) = 0;
end;

function Win32DwmExtendFrameIntoClientArea(AHwnd: Pointer; ALeft, ARight, ATop, ABottom: Int32): Boolean;
var
  m: TWinMargins;
begin
  Result := False;
  if AHwnd = nil then Exit;
  EnsureDwmLoaded();
  if not Assigned(GDwmExtendFrame) then Exit;

  m.CxLeftWidth := ALeft;
  m.CxRightWidth := ARight;
  m.CyTopHeight := ATop;
  m.CyBottomHeight := ABottom;
  Result := GDwmExtendFrame(AHwnd, m) = 0;
end;

function Win32EnablePerMonitorDpiAwareness(): Boolean;
begin
  EnsureDpiLoaded();
  if Assigned(GSetDpiContext) then
    Result := GSetDpiContext(Pointer(Int64(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2))) <> 0
  else
    Result := False;
end;

function Win32GetWindowDpi(AHwnd: Pointer): UInt32;
begin
  EnsureDpiLoaded();
  if (AHwnd <> nil) and Assigned(GGetDpiForWindow) then
  begin
    Result := GGetDpiForWindow(AHwnd);
    if Result >= 48 then Exit;
  end;
  Result := Win32GetSystemDpi();
end;

function Win32GetSystemDpi(): UInt32;
begin
  EnsureDpiLoaded();
  if Assigned(GGetDpiForSystem) then
  begin
    Result := GGetDpiForSystem();
    if Result >= 48 then Exit;
  end;
  Result := 96;
end;

{$ELSE}

function Win32DwmIsAvailable(): Boolean;
begin
  Result := False;
end;

function Win32DwmSetDarkTitleBar(AHwnd: Pointer; ADark: Boolean): Boolean;
begin
  Result := False;
end;

function Win32DwmSetCornerPreference(AHwnd: Pointer; APreference: UInt32): Boolean;
begin
  Result := False;
end;

function Win32DwmExtendFrameIntoClientArea(AHwnd: Pointer; ALeft, ARight, ATop, ABottom: Int32): Boolean;
begin
  Result := False;
end;

function Win32EnablePerMonitorDpiAwareness(): Boolean;
begin
  Result := False;
end;

function Win32GetWindowDpi(AHwnd: Pointer): UInt32;
begin
  Result := 96;
end;

function Win32GetSystemDpi(): UInt32;
begin
  Result := 96;
end;

{$ENDIF}

end.
