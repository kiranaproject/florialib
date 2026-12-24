unit Floria.Toolkit.Backend.Win32;

// Floria.Toolkit.Backend.Win32
// ============================
// Native Win32 windowing and 32-bit BGRA GDI presentation backend for
// Floria Toolkit on windows-x86_64. Compiles as an empty stub on non-Windows
// targets so the full reactor builds cleanly on every host.

interface

{$IFDEF WINDOWS}
uses
  SysUtils, Classes, Math, Generics.Collections,
  Floria.Geometry, Floria.Font, Floria.Canvas.CPU,
  Floria.Win32.Types, Floria.Win32.Kernel32, Floria.Win32.User32,
  Floria.Win32.Gdi32, Floria.Win32.KeyMap,
  Floria.Win32.Dwm, Floria.Win32.Imm32, Floria.Win32.Shell,
  Floria.Toolkit.Types, Floria.Toolkit.Font, Floria.Toolkit.Canvas, Floria.Toolkit.Widget,
  Floria.Toolkit.Theme, Floria.Toolkit.CSS, Floria.Toolkit.Animation,
  Floria.Toolkit.Window, Floria.Toolkit.Xdnd;

type
  TFtEventFilterFunc  = function(Event: Pointer): Boolean;
  TFtEventFilterEvent = function(Event: Pointer): Boolean of object;
  TFtTickProc         = procedure();
  TFtTickEvent        = procedure(Sender: TObject) of object;
  TFtRuntimeTickEvent = function(ANowMs: UInt64; out ANextDelayMs: Int32): Boolean of object;

  TFtWin32Window = class(TFtCustomWindow)
  private
    FHwnd: Pointer;
    FTrackingMouse: Boolean;
    FHighSurrogate: UInt16;
    FCurrentCursor: Pointer;
    FPopupGrabActive: Boolean;
    FLastKeyDownCharHandled: Boolean;
    FWindowDpi: UInt32;
    FImeCommittedChar: Boolean;

    function ComputeWinStyle(): UInt32;
    function ComputeWinExStyle(): UInt32;
    procedure ApplyWindowStyles();
    procedure SyncDwmAppearance();
    procedure DispatchMouseMove(AX, AY: Int32);
    procedure DispatchMouseDown(AX, AY, AButton: Int32);
    procedure DispatchMouseUp(AX, AY, AButton: Int32);
    procedure DispatchMouseWheel(AX, AY, AButton: Int32);
    procedure DispatchKeyDown(AKeySym, AMods: UInt32; const AChar: string);
    procedure DispatchKeyUp(AKeySym, AMods: UInt32);
    procedure PresentToDC(AHDC: Pointer; ADirtyX, ADirtyY, ADirtyW, ADirtyH: Int32; AIsPartial: Boolean);
    procedure PresentPixels(ADirtyX, ADirtyY, ADirtyW, ADirtyH: Int32; AIsPartial: Boolean);
    procedure CreateNativeHandle();
    procedure DestroyNativeHandle();
  public
    constructor Create(W, H: Int32; const ATitle: string = ''); reintroduce;
    destructor Destroy(); override;

    function GetScreenWidth(): Int32; override;
    function GetScreenHeight(): Int32; override;
    procedure Resize(NewW, NewH: Int32; AApplyToBackend: Boolean = True); override;
    procedure SetTitle(const ATitle: string); override;
    procedure SetBorderless(ABorderless: Boolean); override;
    procedure SetExtendedClientArea(AValue: Boolean); override;
    procedure SetSkipTaskbar(ASkip: Boolean); override;
    procedure SetWindowType(AType: TFtWindowType); override;
    procedure SetIsModal(AValue: Boolean); override;
    procedure SetWindowOpacity(AOpacity: Float64); override;
    procedure BringToFront(); override;
    procedure BeginWindowMove(const ARootX, ARootY: Int32); override;
    procedure BeginWindowResize(const ARootX, ARootY: Int32; const ADirection: Int32); override;
    procedure SetPosition(NewX, NewY: Int32); override;
    procedure GetPosition(out OutX, OutY: Int32); override;
    function ClientToScreen(AX, AY: Int32): TPoint; override;
    function ScreenToClient(AX, AY: Int32): TPoint; override;
    procedure Repaint(); override;
    procedure Show(); override;
    procedure Hide(); override;
    procedure UpdateCursor(); override;
    procedure ClaimClipboard(); override;
    function FetchClipboardText(): string; override;
    procedure GrabInput(); override;
    procedure GrabPopupInput(); override;
    procedure UngrabInput(); override;
    function GetNativeHandle(): Pointer; override;

    function HandleMessage(AMsg: UInt32; AWParam: UInt64; ALParam: Int64; out AResult: Int64): Boolean;

    property Hwnd: Pointer read FHwnd;
  end;

  TFtWindow = TFtWin32Window;

  TFtHintWindow = class(TFtWidget)
  private
    FPopupWindow: TFtCustomWindow;
    FText: string;
    FLines: TStringList;
  public
    constructor Create(AParent: TFtWidget);
    destructor Destroy(); override;
    function GetElementType(): string; override;
    procedure SetHintText(const AText: string);
    procedure ShowAt(AScreenX, AScreenY: Int32);
    procedure Hide();
    procedure Draw(Canvas: TFtCanvas); override;
    property PopupWindow: TFtCustomWindow read FPopupWindow;
  end;

const
  FT_IDLE_TICK_MS = 16;

var
  GRunning: Boolean = False;

procedure FtBackendInit();
procedure FtBackendMainLoop();
procedure FtBackendProcessEvents();
function FtCreateWin32BackendWindow(W, H: Int32; const ATitle: string): TFtCustomWindow;
procedure FtBackendQuit();
procedure FtBackendCleanup();
function FtBackendIsInitialized(): Boolean;
function HasMainWindows(): Boolean;
function FtGetScreenWidth(): Int32;
function FtGetScreenHeight(): Int32;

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

function AdvanceTimerDeadline(const ALastDueMs, ANowMs: UInt64; AIntervalMs: Int32): UInt64;
function WaitBudgetMs(const ANowMs: UInt64; const AFrameStartMs: UInt64;
                      const AFrameBudgetMs, AIntervalMs: Int32;
                      const ALastDueMs: UInt64): Int64;

procedure FtShowHint(AWidget: TFtWidget; const AHintText: string; AScreenX, AScreenY: Int32);
procedure FtHideHint();
function FtIsHintVisible(): Boolean;
procedure FtSetHintDelay(ADelayMs: Int32);
function FtGetHintDelay(): Int32;

function FtEGLIsAvailable(): Boolean;
function FtIsEGLEnabled(): Boolean;
function FtEnableEGLBackend(AEnable: Boolean = True; AForce: Boolean = False): Boolean;
{$ENDIF}

implementation

{$IFDEF WINDOWS}
uses
  Floria.Toolkit.Widget.Menus;

const
  WIN32_WINDOW_CLASS = 'FloriaToolkitWindow';

var
  GWin32Initialized: Boolean = False;
  GClassRegistered: Boolean = False;
  GHInstance: Pointer = nil;
  GClassNameBuf: TWideBuffer;
  GWin32Windows: TList<Pointer> = nil;

  GCursorArrow: Pointer = nil;
  GCursorIBeam: Pointer = nil;
  GCursorSizeH: Pointer = nil;
  GCursorSizeV: Pointer = nil;
  GCursorHand: Pointer = nil;
  GCursorCrosshair: Pointer = nil;
  GCursorMove: Pointer = nil;

  GEventFilter: TFtEventFilterFunc = nil;
  GEventFilterMethod: TFtEventFilterEvent = nil;
  GTickProc: TFtTickProc = nil;
  GTickMethod: TFtTickEvent = nil;
  GRuntimeTicks: array of TFtRuntimeTickEvent;
  GTimerProc: TFtTickProc = nil;
  GTimerMethod: TFtTickEvent = nil;
  GTimerIntervalMs: Int32 = 0;
  GTimerNextDueMs: UInt64 = 0;

  GHintWindow: TFtHintWindow = nil;
  GHintDelayMs: Int32 = 500;
  GHintVisible: Boolean = False;

function QueryWin32Modifiers(): UInt32;
var
  shiftDown, capsOn, ctrlDown, altDown, superDown: Boolean;
begin
  shiftDown := (GetKeyState(VK_SHIFT) and Int16($8000)) <> 0;
  capsOn    := (GetKeyState(VK_CAPITAL) and 1) <> 0;
  ctrlDown  := (GetKeyState(VK_CONTROL) and Int16($8000)) <> 0;
  altDown   := (GetKeyState(VK_MENU) and Int16($8000)) <> 0;
  superDown := ((GetKeyState(VK_LWIN) and Int16($8000)) <> 0) or
               ((GetKeyState(VK_RWIN) and Int16($8000)) <> 0);
  Result := Win32FlagsToModifiers(shiftDown, capsOn, ctrlDown, altDown, superDown);
end;

function FindWin32Window(AHwnd: Pointer): TFtWin32Window;
var
  i: Int32;
  w: TFtWin32Window;
begin
  Result := nil;
  if (AHwnd = nil) or not Assigned(GWin32Windows) then Exit;
  for i := 0 to GWin32Windows.Count - 1 do
  begin
    w := TFtWin32Window(GWin32Windows[i]);
    if Assigned(w) and (w.FHwnd = AHwnd) then
      Exit(w);
  end;
end;

function FloriaWin32WndProc(AHwnd: Pointer; AMsg: UInt32; AWParam: UInt64; ALParam: Int64): Int64; cdecl;
var
  w: TFtWin32Window;
  res: Int64;
begin
  w := FindWin32Window(AHwnd);
  if Assigned(w) and w.HandleMessage(AMsg, AWParam, ALParam, res) then
    Exit(res);
  Result := DefWindowProcW(AHwnd, AMsg, AWParam, ALParam);
end;

function LowWordSigned(AVal: Int64): Int32;
begin
  Result := Int16(AVal and $FFFF);
end;

function HighWordSigned(AVal: Int64): Int32;
begin
  Result := Int16((AVal shr 16) and $FFFF);
end;

function LowWordUInt(AVal: Int64): UInt32;
begin
  Result := UInt32(AVal and $FFFF);
end;

function HighWordUInt(AVal: Int64): UInt32;
begin
  Result := UInt32((AVal shr 16) and $FFFF);
end;

function AdvanceTimerDeadline(const ALastDueMs, ANowMs: UInt64; AIntervalMs: Int32): UInt64;
var
  step: UInt64;
begin
  if AIntervalMs <= 0 then
    Exit(0);
  step := UInt64(AIntervalMs);
  if ALastDueMs + step > ANowMs then
    Result := ALastDueMs + step
  else
    Result := ANowMs + step;
end;

function WaitBudgetMs(const ANowMs: UInt64; const AFrameStartMs: UInt64;
                      const AFrameBudgetMs, AIntervalMs: Int32;
                      const ALastDueMs: UInt64): Int64;
var
  frameRem, timerRem: Int64;
begin
  Result := -1;
  if AFrameBudgetMs > 0 then
  begin
    frameRem := Int64(AFrameBudgetMs) - Int64(ANowMs - AFrameStartMs);
    if frameRem < 0 then frameRem := 0;
    Result := frameRem;
  end;
  if AIntervalMs > 0 then
  begin
    if ALastDueMs > ANowMs then
      timerRem := Int64(ALastDueMs - ANowMs)
    else
      timerRem := 0;
    if (Result < 0) or (timerRem < Result) then
      Result := timerRem;
  end;
end;

procedure FtBackendInit();
var
  wc: TWinWndClassExW;
  atom: UInt16;
begin
  if GWin32Initialized then Exit;

  Win32EnablePerMonitorDpiAwareness();
  if (GetEnvironmentVariable('FT_DPI') = '') and
     (GetEnvironmentVariable('FT_SCALE_FACTOR') = '') then
    FtSetScreenDPI(Float64(Win32GetSystemDpi()));

  GHInstance := GetModuleHandleW(nil);
  GCursorArrow     := LoadCursorW(nil, Pointer(UInt64(IDC_ARROW)));
  GCursorIBeam     := LoadCursorW(nil, Pointer(UInt64(IDC_IBEAM)));
  GCursorSizeH     := LoadCursorW(nil, Pointer(UInt64(IDC_SIZEWE)));
  GCursorSizeV     := LoadCursorW(nil, Pointer(UInt64(IDC_SIZENS)));
  GCursorHand      := LoadCursorW(nil, Pointer(UInt64(IDC_HAND)));
  GCursorCrosshair := LoadCursorW(nil, Pointer(UInt64(IDC_CROSS)));
  GCursorMove      := LoadCursorW(nil, Pointer(UInt64(IDC_SIZEALL)));

  if not GClassRegistered then
  begin
    GClassNameBuf := Utf8ToWideBuffer(WIN32_WINDOW_CLASS);
    FillByte(wc, SizeOf(wc), 0);
    wc.CbSize := SizeOf(wc);
    wc.Style := CS_HREDRAW or CS_VREDRAW or CS_DBLCLKS;
    wc.LpfnWndProc := Pointer(@FloriaWin32WndProc);
    wc.HInstance := GHInstance;
    wc.HCursor := GCursorArrow;
    wc.LpszClassName := @GClassNameBuf[0];
    atom := RegisterClassExW(wc);
    if atom <> 0 then
      GClassRegistered := True;
  end;

  if not Assigned(GWin32Windows) then
    GWin32Windows := TList<Pointer>.Create();

  GWin32Initialized := True;
end;

function FtBackendIsInitialized(): Boolean;
begin
  Result := GWin32Initialized;
end;

function FtCreateWin32BackendWindow(W, H: Int32; const ATitle: string): TFtCustomWindow;
begin
  Result := TFtWin32Window.Create(W, H, ATitle);
end;

function HasMainWindows(): Boolean;
var
  i: Int32;
  w: TFtWin32Window;
begin
  Result := False;
  if not Assigned(GWin32Windows) then Exit;
  for i := 0 to GWin32Windows.Count - 1 do
  begin
    w := TFtWin32Window(GWin32Windows[i]);
    if Assigned(w) and (w.FHwnd <> nil) and w.Visible and
       (w.WindowType in [ftwtNormal, ftwtDialog, ftwtUtility]) then
      Exit(True);
  end;
end;

procedure RunScheduledCallbacks(const ANowMs: UInt64; out ARuntimeWaitMs: Int32);
var
  i, nextDelay: Int32;
begin
  ARuntimeWaitMs := -1;

  if Assigned(GTickProc) then
    GTickProc();
  if Assigned(GTickMethod) then
    GTickMethod(nil);

  if (GTimerIntervalMs > 0) and (Assigned(GTimerProc) or Assigned(GTimerMethod)) then
  begin
    if GTimerNextDueMs = 0 then
      GTimerNextDueMs := ANowMs + UInt64(GTimerIntervalMs);
    if ANowMs >= GTimerNextDueMs then
    begin
      GTimerNextDueMs := AdvanceTimerDeadline(GTimerNextDueMs, ANowMs, GTimerIntervalMs);
      if Assigned(GTimerProc) then
        GTimerProc();
      if Assigned(GTimerMethod) then
        GTimerMethod(nil);
    end;
  end;

  for i := 0 to High(GRuntimeTicks) do
  begin
    if Assigned(GRuntimeTicks[i]) then
    begin
      nextDelay := -1;
      GRuntimeTicks[i](ANowMs, nextDelay);
      if (nextDelay >= 0) and ((ARuntimeWaitMs < 0) or (nextDelay < ARuntimeWaitMs)) then
        ARuntimeWaitMs := nextDelay;
    end;
  end;
end;

procedure RepaintDirtyWindows();
var
  i: Int32;
  w: TFtWin32Window;
begin
  if not Assigned(GWin32Windows) then Exit;
  for i := 0 to GWin32Windows.Count - 1 do
  begin
    w := TFtWin32Window(GWin32Windows[i]);
    if Assigned(w) and (w.FHwnd <> nil) and w.Visible and w.NeedsRepaint then
      w.Repaint();
  end;
end;

procedure FtBackendProcessEvents();
var
  msg: TWinMsg;
  nowMs: UInt64;
  rtWait: Int32;
begin
  if not GWin32Initialized then Exit;

  while PeekMessageW(msg, nil, 0, 0, PM_REMOVE) <> 0 do
  begin
    if msg.Message = WM_QUIT then
    begin
      GRunning := False;
      Break;
    end;
    if Assigned(GEventFilter) and GEventFilter(@msg) then Continue;
    if Assigned(GEventFilterMethod) and GEventFilterMethod(@msg) then Continue;
    TranslateMessage(msg);
    DispatchMessageW(msg);
  end;

  nowMs := GetTickCount64();
  FtGetAnimator().Tick(nowMs);
  RunScheduledCallbacks(nowMs, rtWait);
  RepaintDirtyWindows();
end;

procedure FtBackendMainLoop();
var
  frameStartMs, nowMs: UInt64;
  budget, waitMs: Int64;
  rtWait: Int32;
  hasAnim: Boolean;
begin
  if not GWin32Initialized then
    FtBackendInit();
  GRunning := True;

  while GRunning and HasMainWindows() do
  begin
    frameStartMs := GetTickCount64();
    FtBackendProcessEvents();
    if not (GRunning and HasMainWindows()) then Break;

    nowMs := GetTickCount64();
    hasAnim := FtGetAnimator().HasActiveAnimations() or Assigned(GTickProc) or Assigned(GTickMethod);
    if hasAnim then
      budget := WaitBudgetMs(nowMs, frameStartMs, FT_IDLE_TICK_MS, GTimerIntervalMs, GTimerNextDueMs)
    else
      budget := WaitBudgetMs(nowMs, frameStartMs, FT_IDLE_TICK_MS, GTimerIntervalMs, GTimerNextDueMs);

    rtWait := -1;
    if Length(GRuntimeTicks) > 0 then
    begin
      if (budget < 0) or (FT_IDLE_TICK_MS < budget) then
        budget := FT_IDLE_TICK_MS;
    end;

    if budget < 0 then
      waitMs := FT_IDLE_TICK_MS
    else
      waitMs := budget;

    if waitMs > 0 then
      MsgWaitForMultipleObjects(0, nil, 0, UInt32(waitMs), QS_ALLINPUT);
  end;
  GRunning := False;
end;

procedure FtBackendQuit();
begin
  GRunning := False;
  PostQuitMessage(0);
end;

procedure FtBackendCleanup();
begin
  GRunning := False;
  if Assigned(GHintWindow) then
    GHintWindow := nil;
  if Assigned(GWin32Windows) then
    GWin32Windows.Clear();
  GWin32Initialized := False;
end;

function FtGetScreenWidth(): Int32;
begin
  Result := GetSystemMetrics(SM_CXSCREEN);
  if Result <= 0 then Result := 1920;
end;

function FtGetScreenHeight(): Int32;
begin
  Result := GetSystemMetrics(SM_CYSCREEN);
  if Result <= 0 then Result := 1080;
end;

procedure FtRegisterEventFilter(AFilter: TFtEventFilterFunc);
begin
  GEventFilter := AFilter;
end;

procedure FtRegisterEventFilter(AFilter: TFtEventFilterEvent);
begin
  GEventFilterMethod := AFilter;
end;

procedure FtClearEventFilter();
begin
  GEventFilter := nil;
  GEventFilterMethod := nil;
end;

procedure FtSetTickCallback(ACallback: TFtTickProc);
begin
  GTickProc := ACallback;
end;

procedure FtSetTickCallback(ACallback: TFtTickEvent);
begin
  GTickMethod := ACallback;
end;

procedure FtClearTickCallback();
begin
  GTickProc := nil;
  GTickMethod := nil;
end;

procedure FtRegisterRuntimeTick(ACallback: TFtRuntimeTickEvent);
var
  i, n: Int32;
begin
  if not Assigned(ACallback) then Exit;
  for i := 0 to High(GRuntimeTicks) do
    if GRuntimeTicks[i] = ACallback then Exit;
  n := Length(GRuntimeTicks);
  SetLength(GRuntimeTicks, n + 1);
  GRuntimeTicks[n] := ACallback;
end;

procedure FtUnregisterRuntimeTick(ACallback: TFtRuntimeTickEvent);
var
  i, j: Int32;
begin
  for i := 0 to High(GRuntimeTicks) do
  begin
    if GRuntimeTicks[i] = ACallback then
    begin
      for j := i to High(GRuntimeTicks) - 1 do
        GRuntimeTicks[j] := GRuntimeTicks[j + 1];
      SetLength(GRuntimeTicks, Length(GRuntimeTicks) - 1);
      Exit;
    end;
  end;
end;

procedure FtSetTimer(AIntervalMs: Int32; ACallback: TFtTickProc);
begin
  GTimerIntervalMs := AIntervalMs;
  GTimerProc := ACallback;
  GTimerMethod := nil;
  if AIntervalMs > 0 then
    GTimerNextDueMs := GetTickCount64() + UInt64(AIntervalMs)
  else
    GTimerNextDueMs := 0;
end;

procedure FtSetTimer(AIntervalMs: Int32; ACallback: TFtTickEvent);
begin
  GTimerIntervalMs := AIntervalMs;
  GTimerMethod := ACallback;
  GTimerProc := nil;
  if AIntervalMs > 0 then
    GTimerNextDueMs := GetTickCount64() + UInt64(AIntervalMs)
  else
    GTimerNextDueMs := 0;
end;

procedure FtClearTimer();
begin
  GTimerIntervalMs := 0;
  GTimerNextDueMs := 0;
  GTimerProc := nil;
  GTimerMethod := nil;
end;

function FtEGLIsAvailable(): Boolean;
begin
  Result := False;
end;

function FtIsEGLEnabled(): Boolean;
begin
  Result := False;
end;

function FtEnableEGLBackend(AEnable: Boolean; AForce: Boolean): Boolean;
begin
  Result := False;
end;

{ TFtWin32Window }

constructor TFtWin32Window.Create(W, H: Int32; const ATitle: string);
begin
  FtBackendInit();
  inherited Create(W, H, ATitle);
  FHwnd := nil;
  FTrackingMouse := False;
  FHighSurrogate := 0;
  FCurrentCursor := GCursorArrow;
  FPopupGrabActive := False;
  FLastKeyDownCharHandled := False;

  CreateNativeHandle();
end;

destructor TFtWin32Window.Destroy();
begin
  DestroyNativeHandle();
  inherited Destroy();
end;

function TFtWin32Window.ComputeWinStyle(): UInt32;
begin
  if FBorderless or (FWindowType in [ftwtPopupMenu, ftwtDropdownMenu, ftwtTooltip, ftwtDock, ftwtDesktop]) then
    Result := WS_POPUP or WS_CLIPSIBLINGS or WS_CLIPCHILDREN
  else if FWindowType = ftwtDialog then
    Result := (WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU or WS_THICKFRAME) or WS_CLIPSIBLINGS or WS_CLIPCHILDREN
  else
    Result := WS_OVERLAPPEDWINDOW or WS_CLIPSIBLINGS or WS_CLIPCHILDREN;
end;

function TFtWin32Window.ComputeWinExStyle(): UInt32;
begin
  Result := 0;
  if FWindowType in [ftwtPopupMenu, ftwtDropdownMenu, ftwtTooltip] then
    Result := Result or WS_EX_TOOLWINDOW or WS_EX_TOPMOST or WS_EX_NOACTIVATE
  else if FSkipTaskbar then
    Result := Result or WS_EX_TOOLWINDOW
  else
    Result := Result or WS_EX_APPWINDOW;

  if FWindowOpacity < 0.999 then
    Result := Result or WS_EX_LAYERED;
end;

procedure TFtWin32Window.CreateNativeHandle();
var
  titleBuf: TWideBuffer;
  style, exStyle: UInt32;
  rc: TWinRect;
  winW, winH: Int32;
begin
  if FHwnd <> nil then Exit;
  if not GClassRegistered then Exit;

  style := ComputeWinStyle();
  exStyle := ComputeWinExStyle();

  rc.Left := 0;
  rc.Top := 0;
  rc.Right := Max(1, Width);
  rc.Bottom := Max(1, Height);
  AdjustWindowRectEx(rc, style, 0, exStyle);
  winW := rc.Right - rc.Left;
  winH := rc.Bottom - rc.Top;

  titleBuf := Utf8ToWideBuffer(FTitle);
  FHwnd := CreateWindowExW(
    exStyle,
    @GClassNameBuf[0],
    @titleBuf[0],
    style,
    CW_USEDEFAULT,
    CW_USEDEFAULT,
    winW,
    winH,
    nil,
    nil,
    GHInstance,
    nil
  );

  if FHwnd <> nil then
  begin
    if not Assigned(GWin32Windows) then
      GWin32Windows := TList<Pointer>.Create();
    if GWin32Windows.IndexOf(Pointer(Self)) < 0 then
      GWin32Windows.Add(Pointer(Self));
    if FWindowOpacity < 0.999 then
      SetLayeredWindowAttributes(FHwnd, 0, Byte(Round(Max(0.0, Min(1.0, FWindowOpacity)) * 255.0)), LWA_ALPHA);
    FWindowDpi := Win32GetWindowDpi(FHwnd);
    Win32ShellAcceptFiles(FHwnd, True);
    SyncDwmAppearance();
  end;
end;

procedure TFtWin32Window.DestroyNativeHandle();
var
  idx: Int32;
  h: Pointer;
begin
  if Assigned(GWin32Windows) then
  begin
    idx := GWin32Windows.IndexOf(Pointer(Self));
    if idx >= 0 then
      GWin32Windows.Delete(idx);
  end;
  if FHwnd <> nil then
  begin
    h := FHwnd;
    FHwnd := nil;
    DestroyWindow(h);
  end;
end;

procedure TFtWin32Window.ApplyWindowStyles();
var
  style, exStyle: UInt32;
begin
  if FHwnd = nil then Exit;
  style := ComputeWinStyle();
  exStyle := ComputeWinExStyle();
  SetWindowLongPtrW(FHwnd, GWL_STYLE, Int64(style));
  SetWindowLongPtrW(FHwnd, GWL_EXSTYLE, Int64(exStyle));
  SetWindowPos(FHwnd, nil, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_NOZORDER or SWP_FRAMECHANGED);
end;

procedure TFtWin32Window.SyncDwmAppearance();
begin
  if FHwnd = nil then Exit;
  Win32DwmSetDarkTitleBar(FHwnd, FtGetDarkMode());
  if FWindowType in [ftwtNormal, ftwtDialog, ftwtUtility] then
  begin
    if FBorderless then
      Win32DwmSetCornerPreference(FHwnd, DWMWCP_DONOTROUND)
    else
      Win32DwmSetCornerPreference(FHwnd, DWMWCP_ROUND);
  end;
end;

function TFtWin32Window.GetScreenWidth(): Int32;
begin
  Result := FtGetScreenWidth();
end;

function TFtWin32Window.GetScreenHeight(): Int32;
begin
  Result := FtGetScreenHeight();
end;

procedure TFtWin32Window.Resize(NewW, NewH: Int32; AApplyToBackend: Boolean);
var
  rc: TWinRect;
begin
  inherited Resize(NewW, NewH, AApplyToBackend);
  if AApplyToBackend and (FHwnd <> nil) then
  begin
    rc.Left := 0;
    rc.Top := 0;
    rc.Right := Max(1, Width);
    rc.Bottom := Max(1, Height);
    AdjustWindowRectEx(rc, ComputeWinStyle(), 0, ComputeWinExStyle());
    SetWindowPos(FHwnd, nil, 0, 0, rc.Right - rc.Left, rc.Bottom - rc.Top,
      SWP_NOMOVE or SWP_NOZORDER or SWP_NOACTIVATE);
  end;
end;

procedure TFtWin32Window.SetTitle(const ATitle: string);
var
  titleBuf: TWideBuffer;
begin
  inherited SetTitle(ATitle);
  if FHwnd <> nil then
  begin
    titleBuf := Utf8ToWideBuffer(ATitle);
    SetWindowTextW(FHwnd, @titleBuf[0]);
  end;
end;

procedure TFtWin32Window.SetBorderless(ABorderless: Boolean);
begin
  inherited SetBorderless(ABorderless);
  ApplyWindowStyles();
end;

procedure TFtWin32Window.SetExtendedClientArea(AValue: Boolean);
begin
  // Extended Client Area (custom Win32 non-client frame) is intentionally
  // disabled on Windows for now so windows use native Win32 titlebars and
  // frame controls. Keep property state and inset reset semantics intact.
  if FExtendedClientArea = AValue then Exit;
  inherited SetExtendedClientArea(AValue);
  if not AValue then
  begin
    FillByte(FWindowControlsInset, SizeOf(FWindowControlsInset), 0);
    OnWindowControlsInsetChanged();
  end;
end;

procedure TFtWin32Window.SetSkipTaskbar(ASkip: Boolean);
begin
  inherited SetSkipTaskbar(ASkip);
  ApplyWindowStyles();
end;

procedure TFtWin32Window.SetWindowType(AType: TFtWindowType);
begin
  inherited SetWindowType(AType);
  ApplyWindowStyles();
end;

procedure TFtWin32Window.SetIsModal(AValue: Boolean);
begin
  inherited SetIsModal(AValue);
end;

procedure TFtWin32Window.SetWindowOpacity(AOpacity: Float64);
begin
  inherited SetWindowOpacity(AOpacity);
  if FHwnd <> nil then
  begin
    ApplyWindowStyles();
    if AOpacity < 0.999 then
      SetLayeredWindowAttributes(FHwnd, 0, Byte(Round(Max(0.0, Min(1.0, AOpacity)) * 255.0)), LWA_ALPHA);
  end;
end;

procedure TFtWin32Window.BringToFront();
begin
  inherited BringToFront();
  if FHwnd <> nil then
  begin
    if FWindowType in [ftwtPopupMenu, ftwtDropdownMenu, ftwtTooltip] then
      SetWindowPos(FHwnd, nil, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE)
    else
    begin
      BringWindowToTop(FHwnd);
      SetForegroundWindow(FHwnd);
    end;
  end;
end;

procedure TFtWin32Window.BeginWindowMove(const ARootX, ARootY: Int32);
begin
  if FHwnd <> nil then
  begin
    ReleaseCapture();
    SendMessageW(FHwnd, WM_NCLBUTTONDOWN, HTCAPTION, 0);
  end;
end;

procedure TFtWin32Window.BeginWindowResize(const ARootX, ARootY: Int32; const ADirection: Int32);
var
  ht: UInt64;
begin
  if FHwnd = nil then Exit;
  case ADirection of
    0: ht := HTTOPLEFT;
    1: ht := HTTOP;
    2: ht := HTTOPRIGHT;
    3: ht := HTRIGHT;
    4: ht := HTBOTTOMRIGHT;
    5: ht := HTBOTTOM;
    6: ht := HTBOTTOMLEFT;
    7: ht := HTLEFT;
  else
    ht := HTBOTTOMRIGHT;
  end;
  ReleaseCapture();
  SendMessageW(FHwnd, WM_NCLBUTTONDOWN, ht, 0);
end;

procedure TFtWin32Window.SetPosition(NewX, NewY: Int32);
begin
  X := NewX;
  Y := NewY;
  if FHwnd <> nil then
    SetWindowPos(FHwnd, nil, NewX, NewY, 0, 0, SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE);
end;

procedure TFtWin32Window.GetPosition(out OutX, OutY: Int32);
var
  rc: TWinRect;
begin
  if (FHwnd <> nil) and (GetWindowRect(FHwnd, rc) <> 0) then
  begin
    OutX := rc.Left;
    OutY := rc.Top;
  end
  else
  begin
    OutX := X;
    OutY := Y;
  end;
end;

function TFtWin32Window.ClientToScreen(AX, AY: Int32): TPoint;
var
  pt: TWinPoint;
begin
  pt.X := AX;
  pt.Y := AY;
  if FHwnd <> nil then
    Floria.Win32.User32.ClientToScreen(FHwnd, pt);
  Result.X := pt.X;
  Result.Y := pt.Y;
end;

function TFtWin32Window.ScreenToClient(AX, AY: Int32): TPoint;
var
  pt: TWinPoint;
begin
  pt.X := AX;
  pt.Y := AY;
  if FHwnd <> nil then
    Floria.Win32.User32.ScreenToClient(FHwnd, pt);
  Result.X := pt.X;
  Result.Y := pt.Y;
end;

procedure TFtWin32Window.PresentToDC(AHDC: Pointer; ADirtyX, ADirtyY, ADirtyW, ADirtyH: Int32; AIsPartial: Boolean);
var
  bmi: TWinBitmapInfoHeader;
  dx, dy, dw, dh, srcY: Int32;
begin
  if (AHDC = nil) or not Assigned(FPixelBuffer) or (Width <= 0) or (Height <= 0) then Exit;

  FillByte(bmi, SizeOf(bmi), 0);
  bmi.BiSize := SizeOf(bmi);
  bmi.BiWidth := Width;
  bmi.BiHeight := -Height; // Top-down DIB matching TFloriaCanvasCPU BGRA layout
  bmi.BiPlanes := 1;
  bmi.BiBitCount := 32;
  bmi.BiCompression := BI_RGB;

  if AIsPartial and (ADirtyW > 0) and (ADirtyH > 0) then
  begin
    dx := Max(0, Min(Width, ADirtyX));
    dy := Max(0, Min(Height, ADirtyY));
    dw := Max(0, Min(Width - dx, ADirtyX + ADirtyW - dx));
    dh := Max(0, Min(Height - dy, ADirtyY + ADirtyH - dy));
    if (dw <= 0) or (dh <= 0) then Exit;
    // StretchDIBits always measures ySrc from the bottom of the DIB even when biHeight < 0.
    srcY := Height - dy - dh;
    StretchDIBits(
      AHDC,
      dx, dy, dw, dh,
      dx, srcY, dw, dh,
      FPixelBuffer, @bmi, DIB_RGB_COLORS, SRCCOPY
    );
  end
  else
  begin
    StretchDIBits(
      AHDC,
      0, 0, Width, Height,
      0, 0, Width, Height,
      FPixelBuffer, @bmi, DIB_RGB_COLORS, SRCCOPY
    );
  end;
end;

procedure TFtWin32Window.PresentPixels(ADirtyX, ADirtyY, ADirtyW, ADirtyH: Int32; AIsPartial: Boolean);
var
  hdc: Pointer;
begin
  if FHwnd = nil then Exit;
  hdc := GetDC(FHwnd);
  if hdc <> nil then
  begin
    try
      PresentToDC(hdc, ADirtyX, ADirtyY, ADirtyW, ADirtyH, AIsPartial);
    finally
      ReleaseDC(FHwnd, hdc);
    end;
  end;
end;

procedure TFtWin32Window.Repaint();
var
  dx, dy, dw, dh: Int32;
  partial: Boolean;
begin
  partial := FHasDirtyRect and not FFullRepaint;
  dx := FDirtyLeft;
  dy := FDirtyTop;
  dw := FDirtyRight - FDirtyLeft;
  dh := FDirtyBottom - FDirtyTop;

  inherited Repaint();
  PresentPixels(dx, dy, dw, dh, partial);
end;

procedure TFtWin32Window.Show();
begin
  inherited Show();
  if FHwnd = nil then
    CreateNativeHandle();
  if FHwnd <> nil then
  begin
    if FWindowType in [ftwtPopupMenu, ftwtDropdownMenu, ftwtTooltip] then
      ShowWindow(FHwnd, SW_SHOWNOACTIVATE)
    else
      ShowWindow(FHwnd, SW_SHOWNORMAL);
    UpdateWindow(FHwnd);
    Repaint();
  end;
end;

procedure TFtWin32Window.Hide();
begin
  inherited Hide();
  if FHwnd <> nil then
    ShowWindow(FHwnd, SW_HIDE);
end;

procedure TFtWin32Window.UpdateCursor();
var
  target: TFtWidget;
  cType: Int32;
  hCur: Pointer;
begin
  if Assigned(FPressedWidget) then
    target := FPressedWidget
  else
    target := FHoverWidget;

  hCur := GCursorArrow;
  if Assigned(target) then
  begin
    cType := target.GetCursor();
    case cType of
      FT_CURSOR_IBEAM:     hCur := GCursorIBeam;
      FT_CURSOR_SIZE_H:    hCur := GCursorSizeH;
      FT_CURSOR_SIZE_V:    hCur := GCursorSizeV;
      FT_CURSOR_HAND:      hCur := GCursorHand;
      FT_CURSOR_CROSSHAIR: hCur := GCursorCrosshair;
      FT_CURSOR_MOVE:      hCur := GCursorMove;
    else
      hCur := GCursorArrow;
    end;
  end;

  if hCur = nil then hCur := GCursorArrow;
  FCurrentCursor := hCur;
  if hCur <> nil then
    SetCursor(hCur);
end;

procedure TFtWin32Window.ClaimClipboard();
var
  wbuf: TWideBuffer;
  hMem, pDst: Pointer;
  nBytes: UInt64;
begin
  if OpenClipboard(FHwnd) = 0 then Exit;
  try
    EmptyClipboard();
    wbuf := Utf8ToWideBuffer(gClipboardText);
    nBytes := UInt64(Length(wbuf)) * 2;
    hMem := GlobalAlloc(GMEM_MOVEABLE, nBytes);
    if hMem <> nil then
    begin
      pDst := GlobalLock(hMem);
      if pDst <> nil then
      begin
        Move(wbuf[0], PByte(pDst)^, nBytes);
        GlobalUnlock(hMem);
        SetClipboardData(CF_UNICODETEXT, hMem);
      end;
    end;
  finally
    CloseClipboard();
  end;
end;

function TFtWin32Window.FetchClipboardText(): string;
var
  hMem, pSrc: Pointer;
begin
  Result := gClipboardText;
  if IsClipboardFormatAvailable(CF_UNICODETEXT) = 0 then Exit;
  if OpenClipboard(FHwnd) = 0 then Exit;
  try
    hMem := GetClipboardData(CF_UNICODETEXT);
    if hMem <> nil then
    begin
      pSrc := GlobalLock(hMem);
      if pSrc <> nil then
      begin
        Result := WidePtrToUtf8(pSrc, -1);
        gClipboardText := Result;
        GlobalUnlock(hMem);
      end;
    end;
  finally
    CloseClipboard();
  end;
end;

procedure TFtWin32Window.GrabInput();
begin
  if FHwnd <> nil then
    SetCapture(FHwnd);
end;

procedure TFtWin32Window.GrabPopupInput();
begin
  FPopupGrabActive := True;
  if FHwnd <> nil then
    SetCapture(FHwnd);
end;

procedure TFtWin32Window.UngrabInput();
begin
  FPopupGrabActive := False;
  ReleaseCapture();
end;

function TFtWin32Window.GetNativeHandle(): Pointer;
begin
  Result := FHwnd;
end;

function PopupMenuChildOfWin32(AWindow: TFtWin32Window): TFtContextMenu;
var
  i: Int32;
begin
  Result := nil;
  if not Assigned(AWindow) then Exit;
  for i := 0 to AWindow.Children.Count - 1 do
  begin
    if TObject(AWindow.Children[i]) is TFtContextMenu then
      Exit(TFtContextMenu(AWindow.Children[i]));
  end;
end;

procedure TFtWin32Window.DispatchMouseMove(AX, AY: Int32);
var
  menuChild: TFtContextMenu;
  target, walkW: TFtWidget;
begin
  menuChild := PopupMenuChildOfWin32(Self);
  if Assigned(menuChild) then
  begin
    menuChild.MouseMove(AX, AY);
    Exit;
  end;

  if Assigned(FPressedWidget) then
  begin
    FPressedWidget.MouseMove(AX, AY);
    UpdateCursor();
    Exit;
  end;

  target := HitTest(AX, AY);
  if target = Self then target := nil;

  if target <> FHoverWidget then
  begin
    if Assigned(FHoverWidget) then
      FHoverWidget.MouseLeave();
    FHoverWidget := target;
    if Assigned(FHoverWidget) then
      FHoverWidget.MouseEnter();
    UpdateCursor();
  end;

  if Assigned(target) then
  begin
    walkW := target;
    while Assigned(walkW) do
    begin
      walkW.NotifyPointerActivity();
      walkW := walkW.Parent;
    end;
    target.MouseMove(AX, AY);
  end
  else
    Self.MouseMove(AX, AY);
end;

procedure TFtWin32Window.DispatchMouseDown(AX, AY, AButton: Int32);
var
  menuChild: TFtContextMenu;
  target, focusTarget, ctxWidget: TFtWidget;
  scrPt: TPoint;
begin
  FtHideHint();
  GActiveWindow := Self;

  if FPopupGrabActive and ((AX < 0) or (AY < 0) or (AX >= Width) or (AY >= Height)) then
  begin
    DismissPopup();
    Exit;
  end;

  menuChild := PopupMenuChildOfWin32(Self);
  if Assigned(menuChild) then
  begin
    if (AX < 0) or (AY < 0) or (AX >= Width) or (AY >= Height) then
      DismissPopup()
    else
    begin
      FPressedWidget := menuChild;
      menuChild.MouseDown(AX, AY, AButton);
    end;
    Exit;
  end;

  target := HitTest(AX, AY);
  if target = Self then target := nil;

  if FHwnd <> nil then
    Floria.Win32.User32.SetFocus(FHwnd);

  focusTarget := FindFocusableWidget(target);
  if Assigned(focusTarget) then
    SetFocusedWidget(focusTarget)
  else
    SetFocusedWidget(nil);

  if AButton = 3 then
  begin
    if Assigned(target) then
      target.MouseDown(AX, AY, AButton)
    else
      Self.MouseDown(AX, AY, AButton);

    ctxWidget := target;
    while Assigned(ctxWidget) and (ctxWidget.ContextMenu = nil) do
      ctxWidget := ctxWidget.Parent;
    scrPt := ClientToScreen(AX, AY);
    if Assigned(ctxWidget) and Assigned(ctxWidget.ContextMenu) then
      TFtContextMenu(ctxWidget.ContextMenu).Popup(scrPt.X, scrPt.Y)
    else if Assigned(FContextMenu) then
      TFtContextMenu(FContextMenu).Popup(scrPt.X, scrPt.Y);
    Exit;
  end;

  FPressedWidget := target;
  UpdateCursor();
  if Assigned(target) then
    target.MouseDown(AX, AY, AButton)
  else
    Self.MouseDown(AX, AY, AButton);
end;

procedure TFtWin32Window.DispatchMouseUp(AX, AY, AButton: Int32);
var
  menuChild: TFtContextMenu;
  target, pressed: TFtWidget;
begin
  menuChild := PopupMenuChildOfWin32(Self);
  if Assigned(menuChild) then
  begin
    menuChild.MouseUp(AX, AY, AButton);
    menuChild.Click();
    FPressedWidget := nil;
    UpdateCursor();
    Exit;
  end;

  target := HitTest(AX, AY);
  if target = Self then target := nil;

  if Assigned(FPressedWidget) then
  begin
    pressed := FPressedWidget;
    FPressedWidget := nil;
    pressed.MouseUp(AX, AY, AButton);
    if (target = pressed) and (AButton = 1) then
      pressed.Click();
    UpdateCursor();
  end
  else if Assigned(target) then
    target.MouseUp(AX, AY, AButton)
  else
    Self.MouseUp(AX, AY, AButton);
end;

procedure TFtWin32Window.DispatchMouseWheel(AX, AY, AButton: Int32);
var
  target: TFtWidget;
begin
  target := HitTest(AX, AY);
  if target = Self then target := nil;
  if Assigned(target) then
    target.MouseDown(AX, AY, AButton)
  else
    Self.MouseDown(AX, AY, AButton);
end;

procedure TFtWin32Window.DispatchKeyDown(AKeySym, AMods: UInt32; const AChar: string);
var
  navPop: TFtContextMenu;
begin
  FtHideHint();

  if Assigned(GGrabbedPopup) and TFtContextMenu(GGrabbedPopup).IsOpen then
  begin
    navPop := TFtContextMenu(GGrabbedPopup);
    while Assigned(navPop.ActiveSubMenu) and navPop.ActiveSubMenu.IsOpen do
      navPop := navPop.ActiveSubMenu;

    case AKeySym of
      FLORIA_KS_ESCAPE: TFtContextMenu(GGrabbedPopup).DismissAll();
      FLORIA_KS_DOWN:   navPop.SelectNext();
      FLORIA_KS_UP:     navPop.SelectPrev();
      FLORIA_KS_RIGHT:
        if (navPop.HoverIndex >= 0) and (navPop.HoverIndex < navPop.Items.Count) and
           TFtMenuItem(navPop.Items[navPop.HoverIndex]).HasSubMenu() then
          navPop.ActivateSelected()
        else if Assigned(TFtContextMenu(GGrabbedPopup).ParentMainMenu) then
          TFtMainMenu(TFtContextMenu(GGrabbedPopup).ParentMainMenu).OpenNextMenu(True);
      FLORIA_KS_LEFT:
        if Assigned(navPop.ParentPopupMenu) then
        begin
          navPop.Close();
          if Assigned(navPop.ParentPopupMenu) then
            navPop.ParentPopupMenu.Invalidate();
        end
        else if Assigned(navPop.ParentMainMenu) then
          TFtMainMenu(navPop.ParentMainMenu).OpenPrevMenu(True);
      FLORIA_KS_RETURN:
        navPop.ActivateSelected();
    end;
    Exit;
  end;

  if FPopupGrabActive and (AKeySym = FLORIA_KS_ESCAPE) then
  begin
    DismissPopup();
    Exit;
  end;

  if (AKeySym = FLORIA_KS_TAB) and
     ((AMods and FLORIA_MOD_CONTROL) = 0) and
     ((AMods and FLORIA_MOD_ALT) = 0) then
  begin
    if Assigned(FFocusedWidget) and FFocusedWidget.AcceptsTab then
      FFocusedWidget.KeyDown(AKeySym, AMods, AChar)
    else
      FocusNext((AMods and FLORIA_MOD_SHIFT) <> 0);
    Exit;
  end;

  if (AKeySym = FLORIA_KS_ESCAPE) and (FWindowType = ftwtDialog) and FIsModal then
  begin
    Close();
    Exit;
  end;

  if Assigned(FFocusedWidget) then
    FFocusedWidget.KeyDown(AKeySym, AMods, AChar);
  Self.KeyDown(AKeySym, AMods, AChar);
end;

procedure TFtWin32Window.DispatchKeyUp(AKeySym, AMods: UInt32);
begin
  if Assigned(FFocusedWidget) then
    FFocusedWidget.KeyUp(AKeySym, AMods);
  Self.KeyUp(AKeySym, AMods);
end;

function TFtWin32Window.HandleMessage(AMsg: UInt32; AWParam: UInt64; ALParam: Int64; out AResult: Int64): Boolean;
var
  ps: TWinPaintStruct;
  hdc: Pointer;
  tme: TWinTrackMouseEvent;
  mx, my, newW, newH, delta, i: Int32;
  mods, ks, newDpi: UInt32;
  utf8, settingName, uriList: string;
  shiftDown, capsOn, ctrlDown, altDown, isDark: Boolean;
  suggestedRc: PWinRect;
  dropPt: TWinPoint;
  dropped: TWinStringArray;
  curWidget: TFtWidget;
  cx, cy: Int32;
  w: TFtWin32Window;
begin
  Result := False;
  AResult := 0;

  case AMsg of
    WM_ERASEBKGND:
      begin
        AResult := 1;
        Exit(True);
      end;

    WM_PAINT:
      begin
        hdc := BeginPaint(FHwnd, ps);
        try
          if FNeedsRepaint then
            inherited Repaint();
          PresentToDC(hdc, 0, 0, Width, Height, False);
        finally
          EndPaint(FHwnd, ps);
        end;
        AResult := 0;
        Exit(True);
      end;

    WM_SIZE:
      begin
        newW := Int32(LowWordUInt(ALParam));
        newH := Int32(HighWordUInt(ALParam));
        if (newW > 0) and (newH > 0) and ((newW <> Width) or (newH <> Height)) then
        begin
          Resize(newW, newH, False);
          DoResize(newW, newH);
          Invalidate();
          Repaint();
        end;
        AResult := 0;
        Exit(True);
      end;

    WM_CLOSE:
      begin
        if DoClose() then
          Hide();
        if not HasMainWindows() then
          FtBackendQuit();
        AResult := 0;
        Exit(True);
      end;

    WM_DESTROY:
      begin
        FHwnd := nil;
        if not HasMainWindows() then
          FtBackendQuit();
        AResult := 0;
        Exit(True);
      end;

    WM_SETCURSOR:
      begin
        if LowWordUInt(ALParam) = HTCLIENT then
        begin
          if FCurrentCursor <> nil then
            SetCursor(FCurrentCursor)
          else if GCursorArrow <> nil then
            SetCursor(GCursorArrow);
          AResult := 1;
          Exit(True);
        end;
      end;

    WM_MOUSEMOVE:
      begin
        if not FTrackingMouse then
        begin
          FillByte(tme, SizeOf(tme), 0);
          tme.CbSize := SizeOf(tme);
          tme.DwFlags := TME_LEAVE;
          tme.HwndTrack := FHwnd;
          TrackMouseEvent(tme);
          FTrackingMouse := True;
        end;
        FtSetKeyboardModifiers(QueryWin32Modifiers());
        mx := LowWordSigned(ALParam);
        my := HighWordSigned(ALParam);
        DispatchMouseMove(mx, my);
        AResult := 0;
        Exit(True);
      end;

    WM_MOUSELEAVE:
      begin
        FTrackingMouse := False;
        if Assigned(FHoverWidget) then
        begin
          FHoverWidget.MouseLeave();
          FHoverWidget := nil;
        end;
        AResult := 0;
        Exit(True);
      end;

    WM_LBUTTONDOWN, WM_LBUTTONDBLCLK:
      begin
        FtSetKeyboardModifiers(QueryWin32Modifiers());
        mx := LowWordSigned(ALParam);
        my := HighWordSigned(ALParam);
        if (not FPopupGrabActive) and (FHwnd <> nil) then
          SetCapture(FHwnd);
        DispatchMouseDown(mx, my, 1);
        AResult := 0;
        Exit(True);
      end;

    WM_LBUTTONUP:
      begin
        FtSetKeyboardModifiers(QueryWin32Modifiers());
        if not FPopupGrabActive then
          ReleaseCapture();
        DispatchMouseUp(LowWordSigned(ALParam), HighWordSigned(ALParam), 1);
        AResult := 0;
        Exit(True);
      end;

    WM_RBUTTONDOWN:
      begin
        FtSetKeyboardModifiers(QueryWin32Modifiers());
        DispatchMouseDown(LowWordSigned(ALParam), HighWordSigned(ALParam), 3);
        AResult := 0;
        Exit(True);
      end;

    WM_RBUTTONUP:
      begin
        FtSetKeyboardModifiers(QueryWin32Modifiers());
        DispatchMouseUp(LowWordSigned(ALParam), HighWordSigned(ALParam), 3);
        AResult := 0;
        Exit(True);
      end;

    WM_MBUTTONDOWN:
      begin
        FtSetKeyboardModifiers(QueryWin32Modifiers());
        DispatchMouseDown(LowWordSigned(ALParam), HighWordSigned(ALParam), 2);
        AResult := 0;
        Exit(True);
      end;

    WM_MBUTTONUP:
      begin
        FtSetKeyboardModifiers(QueryWin32Modifiers());
        DispatchMouseUp(LowWordSigned(ALParam), HighWordSigned(ALParam), 2);
        AResult := 0;
        Exit(True);
      end;

    WM_MOUSEWHEEL:
      begin
        FtSetKeyboardModifiers(QueryWin32Modifiers());
        delta := HighWordSigned(Int64(AWParam));
        mx := ScreenToClient(LowWordSigned(ALParam), HighWordSigned(ALParam)).X;
        my := ScreenToClient(LowWordSigned(ALParam), HighWordSigned(ALParam)).Y;
        if delta > 0 then
          DispatchMouseWheel(mx, my, 4)
        else if delta < 0 then
          DispatchMouseWheel(mx, my, 5);
        AResult := 0;
        Exit(True);
      end;

    WM_MOUSEHWHEEL:
      begin
        FtSetKeyboardModifiers(QueryWin32Modifiers());
        delta := HighWordSigned(Int64(AWParam));
        mx := ScreenToClient(LowWordSigned(ALParam), HighWordSigned(ALParam)).X;
        my := ScreenToClient(LowWordSigned(ALParam), HighWordSigned(ALParam)).Y;
        if delta < 0 then
          DispatchMouseWheel(mx, my, 6)
        else if delta > 0 then
          DispatchMouseWheel(mx, my, 7);
        AResult := 0;
        Exit(True);
      end;

    WM_KEYDOWN, WM_SYSKEYDOWN:
      begin
        mods := QueryWin32Modifiers();
        FtSetKeyboardModifiers(mods);
        shiftDown := (mods and FLORIA_MOD_SHIFT) <> 0;
        capsOn    := (mods and FLORIA_MOD_CAPSLOCK) <> 0;
        ctrlDown  := (mods and FLORIA_MOD_CONTROL) <> 0;
        altDown   := (mods and FLORIA_MOD_ALT) <> 0;
        ks := Win32VkToKeySym(UInt32(AWParam), shiftDown, capsOn);

        // Dispatch non-printable keys and Ctrl/Alt shortcuts immediately on WM_KEYDOWN.
        // Printable text without Ctrl/Alt arrives via WM_CHAR with exact layout/IME text.
        if (ks >= $FF00) or ctrlDown or altDown then
        begin
          FLastKeyDownCharHandled := True;
          DispatchKeyDown(ks, mods, '');
        end
        else
          FLastKeyDownCharHandled := False;

        AResult := 0;
        Exit(True);
      end;

    WM_CHAR, WM_SYSCHAR:
      begin
        mods := QueryWin32Modifiers();
        FtSetKeyboardModifiers(mods);
        if (not FLastKeyDownCharHandled) and (not FImeCommittedChar) and
           Win32ConsumeWideChar(UInt16(AWParam and $FFFF), FHighSurrogate, utf8) then
        begin
          if Length(utf8) = 1 then
            ks := Byte(utf8[0])
          else
            ks := UInt32(AWParam and $FFFF);
          DispatchKeyDown(ks, mods, utf8);
        end;
        FLastKeyDownCharHandled := False;
        FImeCommittedChar := False;
        AResult := 0;
        Exit(True);
      end;

    WM_IME_STARTCOMPOSITION:
      begin
        if Assigned(FFocusedWidget) then
        begin
          cx := 4;
          cy := FFocusedWidget.Height;
          curWidget := FFocusedWidget;
          while Assigned(curWidget) and (curWidget <> Self) do
          begin
            Inc(cx, curWidget.X);
            Inc(cy, curWidget.Y);
            curWidget := curWidget.Parent;
          end;
          Win32ImmSetCaretPosition(FHwnd, cx, cy);
        end
        else
          Win32ImmSetCaretPosition(FHwnd, 8, 8);
        Result := False;
        Exit;
      end;

    WM_IME_COMPOSITION:
      begin
        if (UInt32(ALParam) and GCS_RESULTSTR) <> 0 then
        begin
          utf8 := Win32ImmGetCompositionText(FHwnd, GCS_RESULTSTR);
          if utf8 <> '' then
          begin
            FImeCommittedChar := True;
            DispatchKeyDown(0, QueryWin32Modifiers(), utf8);
          end;
          AResult := 0;
          Exit(True);
        end;
        Result := False;
        Exit;
      end;

    WM_IME_ENDCOMPOSITION:
      begin
        FImeCommittedChar := False;
        Result := False;
        Exit;
      end;

    WM_DPICHANGED:
      begin
        newDpi := LowWordUInt(Int64(AWParam));
        if newDpi >= 48 then
        begin
          FWindowDpi := newDpi;
          FtSetScreenDPI(Float64(newDpi));
        end;
        if ALParam <> 0 then
        begin
          suggestedRc := PWinRect(Pointer(ALParam));
          SetWindowPos(
            FHwnd,
            nil,
            suggestedRc^.Left,
            suggestedRc^.Top,
            suggestedRc^.Right - suggestedRc^.Left,
            suggestedRc^.Bottom - suggestedRc^.Top,
            SWP_NOZORDER or SWP_NOACTIVATE
          );
        end;
        Invalidate();
        Repaint();
        AResult := 0;
        Exit(True);
      end;

    WM_SETTINGCHANGE:
      begin
        if ALParam <> 0 then
        begin
          settingName := WidePtrToUtf8(Pointer(ALParam));
          if SameText(settingName, 'ImmersiveColorSet') then
          begin
            isDark := Win32DetectWindowsDarkMode(FtGetDarkMode());
            if not FtThemeManager().ExplicitDarkMode then
              FtThemeManager().SetDarkModeInternal(isDark);
            if Assigned(GWin32Windows) then
              for i := 0 to GWin32Windows.Count - 1 do
              begin
                w := TFtWin32Window(GWin32Windows[i]);
                if Assigned(w) then
                begin
                  w.SyncDwmAppearance();
                  w.Invalidate();
                end;
              end;
          end;
        end;
        AResult := 0;
        Exit(True);
      end;

    WM_DROPFILES:
      begin
        dropped := Win32ShellExtractDroppedFiles(Pointer(AWParam), dropPt);
        if Length(dropped) > 0 then
        begin
          uriList := FtXdndBuildUriList(dropped);
          DoDropData(dropPt.X, dropPt.Y, FT_DROP_ACTION_COPY, QueryWin32Modifiers(), 'text/uri-list', uriList);
        end;
        AResult := 0;
        Exit(True);
      end;

    WM_KEYUP, WM_SYSKEYUP:
      begin
        mods := QueryWin32Modifiers();
        FtSetKeyboardModifiers(mods);
        ks := Win32VkToKeySym(UInt32(AWParam), (mods and FLORIA_MOD_SHIFT) <> 0, (mods and FLORIA_MOD_CAPSLOCK) <> 0);
        if ks <> 0 then
          DispatchKeyUp(ks, mods);
        AResult := 0;
        Exit(True);
      end;

    WM_CAPTURECHANGED:
      begin
        if FPopupGrabActive and (Pointer(ALParam) <> FHwnd) then
          DismissPopup();
        AResult := 0;
        Exit(True);
      end;

    WM_ACTIVATE:
      begin
        if LowWordUInt(Int64(AWParam)) = 0 then
        begin
          if FPopupGrabActive then
            DismissPopup();
        end
        else
          GActiveWindow := Self;
        AResult := 0;
        Exit(True);
      end;
  end;
end;

{ TFtHintWindow }

constructor TFtHintWindow.Create(AParent: TFtWidget);
begin
  inherited Create(AParent);
  FPopupWindow := nil;
  FText := '';
  FLines := TStringList.Create();
end;

destructor TFtHintWindow.Destroy();
begin
  Hide();
  FPopupWindow := nil;
  FLines := nil;
  inherited Destroy();
end;

function TFtHintWindow.GetElementType(): string;
begin
  Result := 'tooltip';
end;

procedure TFtHintWindow.SetHintText(const AText: string);
begin
  FText := AText;
  if Assigned(FLines) then
    FLines.Text := AText;
end;

procedure TFtHintWindow.ShowAt(AScreenX, AScreenY: Int32);
var
  w, h: Int32;
  fnt: TFtFont;
begin
  if FText = '' then Exit;
  fnt := FtGetSystemFont();
  w := 120;
  h := 28;
  if Assigned(fnt) then
  begin
    w := Round(fnt.GetTextWidth(FText)) + 16;
    h := Round(fnt.Height) + 12;
  end;
  if not Assigned(FPopupWindow) then
  begin
    FPopupWindow := TFtWin32Window.Create(w, h, '');
    FPopupWindow.WindowType := ftwtTooltip;
    FPopupWindow.Borderless := True;
    Self.Parent := FPopupWindow;
    FPopupWindow.Children.Add(Self);
  end;
  FPopupWindow.Resize(w, h, True);
  SetBounds(0, 0, w, h);
  FPopupWindow.SetPosition(AScreenX + 12, AScreenY + 18);
  FPopupWindow.Show();
  GHintVisible := True;
end;

procedure TFtHintWindow.Hide();
begin
  if Assigned(FPopupWindow) then
    FPopupWindow.Hide();
  GHintVisible := False;
end;

procedure TFtHintWindow.Draw(Canvas: TFtCanvas);
var
  st: TFtWidgetStyle;
  bg, bd, fg: TFtRgbColor;
  bgA, bdA: Float64;
  fnt: TFtFont;
begin
  if not Visible or (FText = '') then Exit;
  st := GetResolvedStyle();
  if st.HasBgColor then
  begin
    bg.R := st.BgColor.R; bg.G := st.BgColor.G; bg.B := st.BgColor.B; bgA := st.BgColor.A;
  end
  else
  begin
    bg := FtGetTheme().GetWindowBgColor(); bgA := 0.96;
  end;
  if st.HasBorderColor then
  begin
    bd.R := st.BorderColor.R; bd.G := st.BorderColor.G; bd.B := st.BorderColor.B; bdA := st.BorderColor.A;
  end
  else
  begin
    bd.R := 0.55; bd.G := 0.58; bd.B := 0.62; bdA := 1.0;
  end;
  if st.HasTextColor then
  begin
    fg.R := st.TextColor.R; fg.G := st.TextColor.G; fg.B := st.TextColor.B;
  end
  else
    fg := FtGetTheme().GetTextColor();

  Canvas.DrawRoundedRect(0, 0, Width, Height, 5.0, bg.R, bg.G, bg.B, bgA);
  Canvas.DrawRoundedRectOutline(0, 0, Width, Height, 5.0, 1.0, bd.R, bd.G, bd.B, bdA);
  fnt := FtGetSystemFont();
  if Assigned(fnt) then
    Canvas.DrawTextLeft(8, 0, Width - 16, Height, FText, fnt, fg.R, fg.G, fg.B);
end;

procedure FtShowHint(AWidget: TFtWidget; const AHintText: string; AScreenX, AScreenY: Int32);
begin
  if AHintText = '' then
  begin
    FtHideHint();
    Exit;
  end;
  if not Assigned(GHintWindow) then
    GHintWindow := TFtHintWindow.Create(nil);
  GHintWindow.SetHintText(AHintText);
  GHintWindow.ShowAt(AScreenX, AScreenY);
end;

procedure FtHideHint();
begin
  if Assigned(GHintWindow) then
    GHintWindow.Hide();
end;

function FtIsHintVisible(): Boolean;
begin
  Result := GHintVisible;
end;

procedure FtSetHintDelay(ADelayMs: Int32);
begin
  GHintDelayMs := ADelayMs;
end;

function FtGetHintDelay(): Int32;
begin
  Result := GHintDelayMs;
end;

initialization
  FtRegisterWindowFactory(@FtCreateWin32BackendWindow);
  FtRegisterProcessEventsProc(@FtBackendProcessEvents);

finalization
  FtBackendCleanup();
{$ENDIF}

end.
