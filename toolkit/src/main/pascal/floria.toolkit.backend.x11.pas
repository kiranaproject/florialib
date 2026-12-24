unit Floria.Toolkit.Backend.X11;


interface

{$IFNDEF WINDOWS}
uses
  Floria.DynLib, SysUtils, Classes, Floria.Geometry,
  Floria.X11.Wire, Floria.X11.Core, Floria.X11.KeySyms, Floria.X11.Keyboard,
  Floria.X11.ICCCM, Floria.X11.Selection, Floria.X11.Shape, Floria.X11.Render, Floria.X11.Cursor,
  Floria.Canvas.CPU, Floria.Toolkit.Types, Floria.Toolkit.Canvas, Floria.Toolkit.Widget, Floria.Toolkit.Theme, Floria.Toolkit.CSS, Floria.Toolkit.Animation, Floria.Toolkit.Window, Floria.Toolkit.Xdnd;

type
  TX11Bytes = Floria.X11.Wire.TBytes;
  PX11GenericEvent = PByte;
  TFtXcbRectArray = array of TX11Rect;

  TFT_pollfd = record
    fd: cint;
    events: cshort;
    revents: cshort;
  end;

function libc_poll(fds: Pointer; nfds: culong; timeout: cint): cint; cdecl; external 'c' name 'poll';

const
  MWM_HINTS_DECORATIONS = 1 shl 1;

type
  TFtX11Window = class(TFtCustomWindow)
  protected
    FConnection: TX11Connection;
    FWindow: UInt32;
    FGC: UInt32;
    FScratchBuffer: Pointer;
    FScratchBufferSize: UInt32;
    FVisual: UInt32;
    FDepth: Byte;
    FColormap: UInt32;
    FHasPendingResize: Boolean;
    FPopupGrabPending: Boolean;
    FPendingResizeW: Int32;
    FPendingResizeH: Int32;
    FLastResizeTime: UInt64;
    FLastConfigureTime: UInt64;
    FLastResizeRenderTime: UInt64;
    FXdndSourceWin: UInt32;
    FXdndVersion: Byte;
    FXdndMimeList: string;
    FXdndLastAction: Int32;
    FXdndLastX: Int32;
    FXdndLastY: Int32;
    FXdndDropPending: Boolean;
    FXdndDropAction: Int32;
    FXdndDropX: Int32;
    FXdndDropY: Int32;
    FXdndDropState: UInt32;
    FXdndDropMime: string;
    FXdndDropTargetAtom: UInt32;
    FCurrentCursor: UInt32;
    FShapeRadius: Float64;
    FShapeW: Int32;
    FShapeH: Int32;
    FShapeApplied: Boolean;

    procedure HandleXdndClientMessage(const ev: TX11Event);
    procedure HandleXdndSelectionRequest(const req: TX11Event);
    procedure HandleXdndSelectionNotify(const sn: TX11Event);
    procedure UpdateNetWmState();
    procedure UpdateBlurBehindRegion();
    procedure UpdateWmNormalHints();
    procedure QueryControlsInset();
    procedure PresentPixels(dirtyX, dirtyY, dirtyW, dirtyH: Int32; isPartial: Boolean); virtual;
  public
    // Width the input shape was last applied at, and the window height it was applied
    // for. A window whose Repaint override forgets to shape keeps the old value; that
    // is invisible on screen but makes everything past it click-through.
    property InputShapeWidth  : Int32 read FShapeW;
    property InputShapeHeight : Int32 read FShapeH;
    property InputShapeApplied: Boolean read FShapeApplied;
  protected
    // Shape the window's INPUT region to its rounded background, so the transparent
    // corners do not swallow clicks meant for whatever is behind them.
    procedure ApplyInputShape();
    // Row rectangles covering a rounded rectangle. Empty when ARadius <= 0.
    function BuildRoundedInputRects(AW, AH: Int32; ARadius: Float64): TFtXcbRectArray;
  public
    function GetScreenWidth(): Int32; override;
    function GetScreenHeight(): Int32; override;
    constructor Create(W, H: Int32; const ATitle: string = ''); reintroduce;
    destructor Destroy(); override;
    procedure Resize(NewW, NewH: Int32; AApplyToBackend: Boolean = True); override;
    procedure SetTitle(const ATitle: string); override;
    procedure SetWindowClass(const AValue: string); override;
    procedure UpdateWmClass();
    procedure SetBorderless(ABorderless: Boolean); override;
    procedure SetSkipTaskbar(ASkip: Boolean); override;
    procedure SetIsModal(AValue: Boolean); override;
    procedure BringToFront(); override;
    procedure SetWindowType(AType: TFtWindowType); override;
    procedure SetStrutPartial(ALeft, ARight, ATop, ABottom: UInt32;
                              ALeftStartY, ALeftEndY, ARightStartY, ARightEndY,
                              ATopStartX, ATopEndX, ABottomStartX, ABottomEndX: UInt32); override;
    procedure SetWindowOpacity(AOpacity: Float64); override;
    procedure SetBackgroundBlur(AValue: Boolean); override;
    procedure SetExtendedClientArea(AValue: Boolean); override;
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
    procedure ClearActivePopup(); override;
    procedure ClaimClipboard(); override;
    procedure ClaimPrimarySelection(const AText: string); override;
    procedure ClearPrimarySelection(); override;
    function FetchClipboardText(): string; override;
    function FetchPrimarySelectionText(): string; override;
    procedure GrabInput(); override;
    procedure GrabPopupInput(); override;
    // Takes the popup grab, reporting whether the server accepted it. Separate from
    // GrabPopupInput so the not-viewable case can be retried later instead of silently
    // leaving the popup with no way to close.
    function TryGrabPopupInput(): Boolean;
    procedure UngrabInput(); override;
    function GetNativeHandle(): Pointer; override;
    function BeginDragUris(const AUris: string; AAllowedActions: Int32 = $07): Int32; override;
    procedure WidgetDestroyed(AWidget: TFtWidget); override;

    procedure HandleEvents();
    procedure HandleRawEvent(const ARaw: TX11Bytes); virtual;
    procedure HandleGenericEvent(Event: PX11GenericEvent);

    property Window: UInt32 read FWindow;
    property Connection: TX11Connection read FConnection;
    property Display: TX11Connection read FConnection; // For backwards compatibility
  end;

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

var
  GConnection: TX11Connection = nil;
  GDisplay: TX11Connection = nil; // For backwards compatibility
  GHasScreen: Boolean = False;
  GScreen: TX11ScreenInfo;
  GScreenRoot: UInt32 = 0;
  GKeySymbols: TX11KeySymbols = nil;
  GCursorContext: TX11CursorContext = nil;
  GShapeInfo: TX11ShapeInfo;
  GShmInfo: TX11ShmInfo;
  GRenderInfo: TX11RenderInfo;
  GCursorIBeam: UInt32 = 0;
  GCursorSizeH: UInt32 = 0;
  GCursorSizeV: UInt32 = 0;
  GCursorHand:      UInt32 = 0;
  GCursorCrosshair: UInt32 = 0;
  GCursorMove:      UInt32 = 0;
  GRunning: Boolean = False;

// Longest the main loop will block while idle and no animation is running. One
// frame at 60 Hz. Ticks still drive clocks and applets, just at frame rate
// instead of as fast as the CPU allows.
const
  FT_IDLE_TICK_MS = 16;

procedure FtBackendInit();
procedure FtBackendMainLoop();
procedure FtBackendProcessEvents();
function FtCreateX11BackendWindow(W, H: Int32; const ATitle: string): TFtCustomWindow;
procedure FtBackendQuit();
procedure FtBackendCleanup();
procedure FtGrabMenuInput(AWindow: TFtCustomWindow);
procedure FtUngrabMenuInput(AWindow: TFtCustomWindow);
function FindWindowByHandle(AWindow: UInt32): TFtX11Window;
function HasMainWindows(): Boolean;
procedure FtSetClipboardText(const AText: string);
function FtGetClipboardText(): string;
procedure FtClaimPrimarySelection(const AText: string);
procedure FtClearPrimarySelection();
procedure FtSetSelectionLostHandler(AHandler: TFtSelectionLostHandler);
function FtGetScreenWidth(): Int32;
function FtGetScreenHeight(): Int32;

// Converts an X11 keysym to the UTF-8 text it produces, or '' for keys that
// produce no text (modifiers, arrows, function keys).
//
// Exported so the keysym-to-text rules can be unit-tested: getting this wrong
// silently injects characters into every text field.
function KeySymToUtf8(sym: UInt32): string;

// Converts an X11 keysym to uppercase or lowercase.
function KeySymToUpper(sym: UInt32): UInt32;
function KeySymToLower(sym: UInt32): UInt32;

// Resolves a pair of unshifted/shifted keysyms given modifier state (Shift, CapsLock).
function TranslateKeySym(AK0, AK1: UInt32; AState: UInt32): UInt32;

// Looks up and resolves keysym for a given keycode and modifier state via GKeySymbols.
function LookupKeySym(AKeycode: Byte; AState: UInt32): UInt32;

// True when libxkbcommon was found and is being used for the conversion. Only
// affects legacy script keysyms (see KeySymToUtf8); tests use it to decide
// whether the full mapping is available.
function FtKeysymHasXkbCommon(): Boolean;

procedure FtShowHint(AWidget: TFtWidget; const AHintText: string; AScreenX, AScreenY: Int32);
procedure FtHideHint();
function FtIsHintVisible(): Boolean;
procedure FtSetHintDelay(ADelayMs: Int32);
function FtGetHintDelay(): Int32;

type
  TFtEventFilterFunc  = function(Event: PX11GenericEvent): Boolean;
  TFtEventFilterEvent = function(Event: PX11GenericEvent): Boolean of object;
  TFtTickProc         = procedure();
  TFtTickEvent        = procedure(Sender: TObject) of object;
  TFtRuntimeTickEvent = function(ANowMs: UInt64; out ANextDelayMs: Int32): Boolean of object;

var
  GEventFilter: TFtEventFilterFunc = nil;
  GEventFilterMethod: TFtEventFilterEvent = nil;
  GTickProc: TFtTickProc = nil;
  GTickMethod: TFtTickEvent = nil;
  GRuntimeTicks: array of TFtRuntimeTickEvent;

  // Optional low-rate timer, independent of the frame rate.
  //
  // A tick callback means "run this every frame", which is right for animation and
  // wrong for anything slow: shellsama's clock changes once a second, and paying
  // for 60 wake-ups a second to discover 59 no-ops was most of its idle cost.
  //
  // A timer runs at its own rate and the main loop sleeps until whichever comes
  // first, the next frame boundary or the next timer deadline.
  GTimerProc: TFtTickProc = nil;
  GTimerMethod: TFtTickEvent = nil;
  GTimerIntervalMs: Int32 = 0;
  GTimerNextDueMs: UInt64 = 0;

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

// Pure scheduling helpers, exported so the arithmetic can be unit-tested without a
// live main loop or an X server.
//
// AdvanceTimerDeadline returns the next deadline after one fire at ANowMs. It
// advances from the previous deadline rather than from now, so a slow callback
// does not accumulate drift and quietly stretch the interval. If it has fallen
// more than a whole interval behind (a long stall, or a very short interval) it
// resynchronises instead of firing repeatedly to catch up.
function AdvanceTimerDeadline(const ALastDueMs, ANowMs: UInt64; AIntervalMs: Int32): UInt64;

// WaitBudgetMs is how long the loop may sleep: the smaller of the frame budget and
// the time until the timer. -1 means "block until input".
function WaitBudgetMs(const ANowMs: UInt64; const AFrameStartMs: UInt64;
                      const AFrameBudgetMs, AIntervalMs: Int32;
                      const ALastDueMs: UInt64): Int64;

// Row rectangles covering a rounded rectangle, used to shape a window's input region
// to its rounded background. Empty when there is no radius, which callers read as
// "no shape". Exposed for tests: the arithmetic is the part that can be wrong.
function FtBuildRoundedInputRects(AW, AH: Int32; ARadius: Float64): TFtXcbRectArray;
procedure FtSyncThemeFromRoot(const AChangedAtom: UInt32 = 0);
{$ENDIF}

implementation

{$IFNDEF WINDOWS}
uses
  Math, Floria.Font, Floria.Toolkit.Widget.Menus;

function FtCreateX11BackendWindow(W, H: Int32; const ATitle: string): TFtCustomWindow;
begin
  Result := TFtX11Window.Create(W, H, ATitle);
end;

function libc_getpid(): cint; cdecl; external 'c' name 'getpid';

var
  atomWMProtocols: UInt32 = 0;
  atomWMDeleteWindow: UInt32 = 0;
  atomWMTakeFocus: UInt32 = 0;
  atomWMName: UInt32 = 0;
  atomWMNormalHints: UInt32 = 0;
  atomNetWmPid: UInt32 = 0;
  atomClipboard: UInt32 = 0;
  atomUTF8String: UInt32 = 0;
  atomTargets: UInt32 = 0;
  atomGnomeCopiedFiles: UInt32 = 0;
  atomUriList: UInt32 = 0;
  atomFtSelection: UInt32 = 0;
  atomMotifWmHints: UInt32 = 0;
  atomNetWmName: UInt32 = 0;
  atomNetWmIconName: UInt32 = 0;
  atomNetWmState: UInt32 = 0;
  atomNetWmStateSkipTaskbar: UInt32 = 0;
  atomNetWmStateSkipPager: UInt32 = 0;
  atomNetWmWindowType: UInt32 = 0;
  atomNetWmWindowTypeNormal: UInt32 = 0;
  atomNetWmWindowTypeDialog: UInt32 = 0;
  atomNetWmWindowTypePopupMenu: UInt32 = 0;
  atomNetWmWindowTypeDropdownMenu: UInt32 = 0;
  atomNetWmWindowTypeTooltip: UInt32 = 0;
  atomNetWmWindowTypeUtility: UInt32 = 0;
  atomNetWmWindowTypeDock: UInt32 = 0;
  atomNetWmWindowTypeDesktop: UInt32 = 0;
  atomNetWmStrut: UInt32 = 0;
  atomNetWmStrutPartial: UInt32 = 0;
  atomNetWmWindowOpacity: UInt32 = 0;
  atomBlurRegionNet: UInt32 = 0;
  atomBlurRegionKde: UInt32 = 0;
  atomWMTransientFor: UInt32 = 0;
  atomNetActiveWindow: UInt32 = 0;
  atomNetWmStateModal: UInt32 = 0;
  atomNetWmStateAbove: UInt32 = 0;
  atomNetWmMoveresize: UInt32 = 0;
  atomNetWmExtendedClientArea: UInt32 = 0;
  atomNetWmStateExtendedClientArea: UInt32 = 0;
  atomNetWmWindowControlsInset: UInt32 = 0;
  atomSamarindaTheme: UInt32 = 0;
  atomSamarindaThemeDark: UInt32 = 0;
  atomNetWmTheme: UInt32 = 0;
  atomXdndAware: UInt32 = 0;
  atomXdndEnter: UInt32 = 0;
  atomXdndPosition: UInt32 = 0;
  atomXdndStatus: UInt32 = 0;
  atomXdndLeave: UInt32 = 0;
  atomXdndDrop: UInt32 = 0;
  atomXdndFinished: UInt32 = 0;
  atomXdndSelection: UInt32 = 0;
  atomXdndTypeList: UInt32 = 0;
  atomXdndActionCopy: UInt32 = 0;
  atomXdndActionMove: UInt32 = 0;
  atomXdndActionLink: UInt32 = 0;
  atomXdndActionAsk: UInt32 = 0;
  atomXdndActionPrivate: UInt32 = 0;
  atomTextPlain: UInt32 = 0;
  atomTextPlainUtf8: UInt32 = 0;

  gXdndSrcActive: Boolean = False;
  gXdndSrcWindow: UInt32 = 0;
  gXdndSrcUris: string = '';
  gXdndSrcText: string = '';
  gXdndSrcAllowedActions: Int32 = $07;
  gXdndSrcTargetWin: UInt32 = 0;
  gXdndSrcAccepted: Boolean = False;
  gXdndSrcAcceptedAction: Int32 = FT_DROP_ACTION_NONE;
  gXdndSrcFinished: Boolean = False;
  gXdndSrcFinishedSuccess: Boolean = False;
  gXdndSrcFinishedAction: Int32 = FT_DROP_ACTION_NONE;
  gXdndSrcReleased: Boolean = False;
  gXdndSrcCancelled: Boolean = False;
  gXdndCurRootX: Int32 = 0;
  gXdndCurRootY: Int32 = 0;

  GHintWindow: TFtHintWindow = nil;
  GHintTargetWidget: TFtWidget = nil;
  GHintHoverStartMs: UInt64 = 0;
  GHintDelayMs: Int32 = 500;
  GHintLastMouseX: Int32 = -1;
  GHintLastMouseY: Int32 = -1;
  GHintVisible: Boolean = False;

procedure InitAtoms();
var
  Res: TX11UInt32Array;
begin
  if (GConnection = nil) or (not GConnection.Connected) then Exit;
  Res := X11InternAtomsBatch(GConnection, [
    'WM_PROTOCOLS',
    'WM_DELETE_WINDOW',
    'WM_TAKE_FOCUS',
    'WM_NAME',
    'WM_NORMAL_HINTS',
    'CLIPBOARD',
    'UTF8_STRING',
    'TARGETS',
    'x-special/gnome-copied-files',
    'text/uri-list',
    'FT_SELECTION',
    '_MOTIF_WM_HINTS',
    '_NET_WM_NAME',
    '_NET_WM_ICON_NAME',
    '_NET_WM_STATE',
    '_NET_WM_STATE_SKIP_TASKBAR',
    '_NET_WM_STATE_SKIP_PAGER',
    '_NET_WM_STATE_MODAL',
    '_NET_WM_STATE_ABOVE',
    '_NET_ACTIVE_WINDOW',
    'WM_TRANSIENT_FOR',
    '_NET_WM_WINDOW_TYPE',
    '_NET_WM_WINDOW_TYPE_NORMAL',
    '_NET_WM_WINDOW_TYPE_DIALOG',
    '_NET_WM_WINDOW_TYPE_POPUP_MENU',
    '_NET_WM_WINDOW_TYPE_DROPDOWN_MENU',
    '_NET_WM_WINDOW_TYPE_TOOLTIP',
    '_NET_WM_WINDOW_TYPE_UTILITY',
    '_NET_WM_WINDOW_TYPE_DOCK',
    '_NET_WM_WINDOW_TYPE_DESKTOP',
    '_NET_WM_STRUT',
    '_NET_WM_STRUT_PARTIAL',
    '_NET_WM_WINDOW_OPACITY',
    '_NET_WM_BLUR_BEHIND_REGION',
    '_KDE_NET_WM_BLUR_BEHIND_REGION',
    '_NET_WM_MOVERESIZE',
    '_NET_WM_EXTENDED_CLIENT_AREA',
    '_NET_WM_STATE_EXTENDED_CLIENT_AREA',
    '_NET_WM_WINDOW_CONTROLS_INSET',
    '_NET_WM_PID',
    '_SAMARINDA_THEME',
    '_SAMARINDA_THEME_DARK',
    '_NET_WM_THEME',
    'XdndAware',
    'XdndEnter',
    'XdndPosition',
    'XdndStatus',
    'XdndLeave',
    'XdndDrop',
    'XdndFinished',
    'XdndSelection',
    'XdndTypeList',
    'XdndActionCopy',
    'XdndActionMove',
    'XdndActionLink',
    'XdndActionAsk',
    'XdndActionPrivate',
    'text/plain',
    'text/plain;charset=utf-8'
  ]);
  if Length(Res) < 59 then Exit;

  atomWMProtocols                  := Res[0];
  atomWMDeleteWindow               := Res[1];
  atomWMTakeFocus                  := Res[2];
  atomWMName                       := Res[3];
  atomWMNormalHints                := Res[4];
  if atomWMNormalHints = 0 then atomWMNormalHints := X11_ATOM_WM_NORMAL_HINTS;
  atomClipboard                    := Res[5];
  atomUTF8String                   := Res[6];
  atomTargets                      := Res[7];
  atomGnomeCopiedFiles             := Res[8];
  atomUriList                      := Res[9];
  atomFtSelection                  := Res[10];
  atomMotifWmHints                 := Res[11];
  atomNetWmName                    := Res[12];
  atomNetWmIconName                := Res[13];
  atomNetWmState                   := Res[14];
  atomNetWmStateSkipTaskbar        := Res[15];
  atomNetWmStateSkipPager          := Res[16];
  atomNetWmStateModal              := Res[17];
  atomNetWmStateAbove              := Res[18];
  atomNetActiveWindow              := Res[19];
  atomWMTransientFor               := Res[20];
  if atomWMTransientFor = 0 then atomWMTransientFor := X11_ATOM_WM_TRANSIENT_FOR;
  atomNetWmWindowType              := Res[21];
  atomNetWmWindowTypeNormal        := Res[22];
  atomNetWmWindowTypeDialog        := Res[23];
  atomNetWmWindowTypePopupMenu     := Res[24];
  atomNetWmWindowTypeDropdownMenu  := Res[25];
  atomNetWmWindowTypeTooltip       := Res[26];
  atomNetWmWindowTypeUtility       := Res[27];
  atomNetWmWindowTypeDock          := Res[28];
  atomNetWmWindowTypeDesktop       := Res[29];
  atomNetWmStrut                   := Res[30];
  atomNetWmStrutPartial            := Res[31];
  atomNetWmWindowOpacity           := Res[32];
  atomBlurRegionNet                := Res[33];
  atomBlurRegionKde                := Res[34];
  atomNetWmMoveresize              := Res[35];
  atomNetWmExtendedClientArea      := Res[36];
  atomNetWmStateExtendedClientArea := Res[37];
  atomNetWmWindowControlsInset     := Res[38];
  atomNetWmPid                     := Res[39];
  atomSamarindaTheme               := Res[40];
  atomSamarindaThemeDark           := Res[41];
  atomNetWmTheme                   := Res[42];
  atomXdndAware                    := Res[43];
  atomXdndEnter                    := Res[44];
  atomXdndPosition                 := Res[45];
  atomXdndStatus                   := Res[46];
  atomXdndLeave                    := Res[47];
  atomXdndDrop                     := Res[48];
  atomXdndFinished                 := Res[49];
  atomXdndSelection                := Res[50];
  atomXdndTypeList                 := Res[51];
  atomXdndActionCopy               := Res[52];
  atomXdndActionMove               := Res[53];
  atomXdndActionLink               := Res[54];
  atomXdndActionAsk                := Res[55];
  atomXdndActionPrivate            := Res[56];
  atomTextPlain                    := Res[57];
  atomTextPlainUtf8                := Res[58];
end;

procedure FtSyncThemeFromRoot(const AChangedAtom: UInt32 = 0);
var
  targetAtom: UInt32;
  prop: TX11PropertyData;
  valStr: string;
  darkVal: UInt32;
  resolvedDark, found: Boolean;
begin
  if (GConnection = nil) or (not GHasScreen) or (GScreenRoot = 0) then Exit;
  if FtThemeIsExplicitDarkMode() then Exit;

  found := False;
  resolvedDark := False;

  if (AChangedAtom = 0) or (AChangedAtom = atomSamarindaTheme) or (AChangedAtom = atomNetWmTheme) then
  begin
    targetAtom := AChangedAtom;
    if targetAtom = 0 then targetAtom := atomSamarindaTheme;
    if (targetAtom = 0) and (atomNetWmTheme <> 0) then targetAtom := atomNetWmTheme;
    if targetAtom <> 0 then
    begin
      valStr := LowerCase(Trim(X11GetPropertyString(GConnection, GScreenRoot, targetAtom, X11_ATOM_STRING)));
      if valStr <> '' then
      begin
        if Pos('dark', valStr) >= 0 then
        begin
          resolvedDark := True;
          found := True;
        end
        else if Pos('light', valStr) >= 0 then
        begin
          resolvedDark := False;
          found := True;
        end;
      end;
    end;
  end;

  if not found and ((AChangedAtom = 0) or (AChangedAtom = atomSamarindaThemeDark)) then
  begin
    if atomSamarindaThemeDark <> 0 then
    begin
      if X11GetPropertySync(GConnection, GScreenRoot, atomSamarindaThemeDark, X11_ATOM_CARDINAL, prop, False) and
         (Length(prop.Data) >= 4) then
      begin
        darkVal := ReadU32LE(prop.Data, 0);
        resolvedDark := (darkVal <> 0);
        found := True;
      end;
    end;
  end;

  if found and (FtGetDarkMode() <> resolvedDark) then
    FtSetDarkModeInternal(resolvedDark);
end;

procedure FtBackendInit();
begin
  if Assigned(GConnection) then
  begin
    GRunning := True;
    Exit;
  end;

  GConnection := TX11Connection.Create();
  if not GConnection.Connect('') then
  begin
    GConnection := nil;
    raise Exception.Create('Floria Toolkit: Unable to connect to X11 display.');
  end;

  GDisplay := GConnection;
  GHasScreen := Length(GConnection.Setup.Screens) > 0;
  if GHasScreen then
  begin
    GScreen := GConnection.DefaultScreen;
    GScreenRoot := GScreen.Root;
  end;

  InitAtoms();
  GShapeInfo := X11QueryShapeExtension(GConnection);
  GShmInfo := X11QueryShmExtension(GConnection);
  GRenderInfo := X11QueryRenderExtension(GConnection);

  if GHasScreen and (GScreenRoot <> 0) then
  begin
    X11ChangeWindowAttributes(GConnection, GScreenRoot, X11_CW_EVENT_MASK, [X11_EVENT_MASK_PROPERTY_CHANGE]);
    FtSyncThemeFromRoot();
  end;

  GKeySymbols := TX11KeySymbols.Create(GConnection);
  GCursorContext := TX11CursorContext.Create(GConnection, GRenderInfo);
  GCursorIBeam := GCursorContext.LoadCursorAny(['xterm']);
  GCursorSizeH := GCursorContext.LoadCursorAny(['col-resize', 'ew-resize', 'sb_h_double_arrow']);
  GCursorSizeV := GCursorContext.LoadCursorAny(['row-resize', 'ns-resize', 'sb_v_double_arrow']);
  GCursorHand := GCursorContext.LoadCursorAny(['pointer', 'hand2']);
  GCursorCrosshair := GCursorContext.LoadCursorAny(['crosshair']);
  GCursorMove := GCursorContext.LoadCursorAny(['fleur', 'move']);

  GRunning := True;
end;

procedure FtBackendQuit();
begin
  GRunning := False;
end;

procedure FtRegisterEventFilter(AFilter: TFtEventFilterFunc);
begin
  GEventFilter := AFilter;
  GEventFilterMethod := nil;
end;

procedure FtRegisterEventFilter(AFilter: TFtEventFilterEvent);
begin
  GEventFilter := nil;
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
  GTickMethod := nil;
end;

procedure FtSetTickCallback(ACallback: TFtTickEvent);
begin
  GTickProc := nil;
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
    if (TMethod(GRuntimeTicks[i]).Code = TMethod(ACallback).Code) and
       (TMethod(GRuntimeTicks[i]).Data = TMethod(ACallback).Data) then
      Exit;
  n := Length(GRuntimeTicks);
  SetLength(GRuntimeTicks, n + 1);
  GRuntimeTicks[n] := ACallback;
end;

procedure FtUnregisterRuntimeTick(ACallback: TFtRuntimeTickEvent);
var
  i, j: Int32;
begin
  for i := High(GRuntimeTicks) downto 0 do
  begin
    if (TMethod(GRuntimeTicks[i]).Code = TMethod(ACallback).Code) and
       (TMethod(GRuntimeTicks[i]).Data = TMethod(ACallback).Data) then
    begin
      for j := i to High(GRuntimeTicks) - 1 do
        GRuntimeTicks[j] := GRuntimeTicks[j + 1];
      SetLength(GRuntimeTicks, Length(GRuntimeTicks) - 1);
    end;
  end;
end;

procedure FtSetTimer(AIntervalMs: Int32; ACallback: TFtTickProc);
begin
  GTimerProc := ACallback;
  GTimerMethod := nil;
  GTimerIntervalMs := AIntervalMs;
  // Fire the first one promptly rather than one full interval after startup, so a
  // timer-driven UI does not begin with a blank or stale value.
  GTimerNextDueMs := GetTickCount64();
end;

procedure FtSetTimer(AIntervalMs: Int32; ACallback: TFtTickEvent);
begin
  GTimerProc := nil;
  GTimerMethod := ACallback;
  GTimerIntervalMs := AIntervalMs;
  GTimerNextDueMs := GetTickCount64();
end;

procedure FtClearTimer();
begin
  GTimerProc := nil;
  GTimerMethod := nil;
  GTimerIntervalMs := 0;
  GTimerNextDueMs := 0;
end;

function AdvanceTimerDeadline(const ALastDueMs, ANowMs: UInt64; AIntervalMs: Int32): UInt64;
begin
  if AIntervalMs <= 0 then
    Exit(0);

  Result := ALastDueMs + UInt64(AIntervalMs);
  if Result <= ANowMs then
    // Fell a whole interval or more behind. Resynchronise rather than firing a
    // burst to catch up: a burst is worse than a skipped tick, because the work
    // being scheduled is by definition not urgent.
    Result := ANowMs + UInt64(AIntervalMs);
end;

function WaitBudgetMs(const ANowMs: UInt64; const AFrameStartMs: UInt64;
                      const AFrameBudgetMs, AIntervalMs: Int32;
                      const ALastDueMs: UInt64): Int64;
var
  frameWait, timerWait: Int64;
  hasFrame, hasTimer: Boolean;
begin
  hasFrame := AFrameBudgetMs > 0;
  hasTimer := AIntervalMs > 0;

  frameWait := 0;
  if hasFrame then
  begin
    frameWait := AFrameBudgetMs - Int64(ANowMs - AFrameStartMs);
    if frameWait < 0 then
      frameWait := 0;      // frame already overran; run again immediately
  end;

  timerWait := 0;
  if hasTimer then
  begin
    if ALastDueMs > ANowMs then
      timerWait := Int64(ALastDueMs - ANowMs)
    else
      timerWait := 0;      // already due, or overdue
  end;

  if hasFrame and hasTimer then
  begin
    if frameWait < timerWait then
      Result := frameWait
    else
      Result := timerWait;
  end
  else if hasFrame then
    Result := frameWait
  else if hasTimer then
    Result := timerWait
  else
    Result := -1;          // nothing scheduled: block until input
end;

function FindWindowByHandle(AWindow: UInt32): TFtX11Window;
var
  i: Int32;
  w: TFtCustomWindow;
begin
  Result := nil;
  if not Assigned(GWindows) or (AWindow = 0) then Exit;
  for i := 0 to GWindows.Count - 1 do
  begin
    w := TFtCustomWindow(GWindows[i]);
    if (w is TFtX11Window) and (TFtX11Window(w).FWindow = AWindow) then
      Exit(TFtX11Window(w));
  end;
end;

function HasMainWindows(): Boolean;
var
  i: Int32;
  w: TFtCustomWindow;
begin
  Result := False;
  if not Assigned(GWindows) then Exit;
  for i := 0 to GWindows.Count - 1 do
  begin
    w := TFtCustomWindow(GWindows[i]);
    if w.WindowType in [ftwtNormal, ftwtDialog, ftwtUtility, ftwtDock, ftwtDesktop] then
      Exit(True);
  end;
end;

function FtGetScreenWidth(): Int32;
begin
  if GHasScreen then
    Result := GScreen.WidthInPixels
  else
    Result := 1920;
end;

function FtGetScreenHeight(): Int32;
begin
  if GHasScreen then
    Result := GScreen.HeightInPixels
  else
    Result := 1080;
end;

procedure FtGrabMenuInput(AWindow: TFtCustomWindow);
var
  mask: UInt16;
  xwin: TFtX11Window;
begin
  if Assigned(AWindow) and (AWindow is TFtX11Window) then
  begin
    xwin := TFtX11Window(AWindow);
    if (xwin.FWindow <> 0) and Assigned(xwin.FConnection) then
    begin
      mask := X11_EVENT_MASK_BUTTON_PRESS or
              X11_EVENT_MASK_BUTTON_RELEASE or
              X11_EVENT_MASK_POINTER_MOTION;
      X11GrabPointerSync(xwin.FConnection, xwin.FWindow, True, mask,
        X11_GRAB_MODE_ASYNC, X11_GRAB_MODE_ASYNC, 0, 0, X11_CURRENT_TIME);
      X11GrabKeyboardSync(xwin.FConnection, xwin.FWindow, False, X11_CURRENT_TIME,
        X11_GRAB_MODE_ASYNC, X11_GRAB_MODE_ASYNC);
      xwin.FConnection.Flush();
    end;
  end;
end;

procedure FtUngrabMenuInput(AWindow: TFtCustomWindow);
var
  xwin: TFtX11Window;
begin
  if Assigned(AWindow) and (AWindow is TFtX11Window) then
  begin
    xwin := TFtX11Window(AWindow);
    if Assigned(xwin.FConnection) then
    begin
      X11UngrabPointer(xwin.FConnection, X11_CURRENT_TIME);
      X11UngrabKeyboard(xwin.FConnection, X11_CURRENT_TIME);
      xwin.FConnection.Flush();
    end;
  end;
end;

// Children[0] when this window is a menu popup that actually hosts a menu. A popup
// window without a menu child dispatches like any other window: the menu branches must
// not run for it, or its child widget never sees the events.
function PopupMenuChildOf(AWindow: TFtX11Window): TFtContextMenu;
begin
  Result := nil;
  if not (AWindow.WindowType in [ftwtPopupMenu, ftwtDropdownMenu]) then Exit;
  if (AWindow.Children.Count = 0) or
     not (TFtWidget(AWindow.Children[0]) is TFtContextMenu) then Exit;
  Result := TFtContextMenu(AWindow.Children[0]);
end;

// Closes whatever popup currently owns the grab: a menu through its own dismissal,
// a non-menu popup through OnPopupDismiss. Every dismissal site funnels through here so
// the two cases cannot drift apart.
procedure DismissGrabbedPopup();
begin
  if Assigned(GGrabbedPopup) then
    TFtContextMenu(GGrabbedPopup).DismissAll()
  else if Assigned(GGrabbedPopupWindow()) then
    // DismissPopup releases the grab before calling the handler, so the handler can
    // hide or free the window without leaving the pointer captured.
    GGrabbedPopupWindow().DismissPopup();
end;

procedure CheckHintTimer();
var
  nowMs: UInt64;
  effHint: string;
begin
  if not GHintVisible and Assigned(GHintTargetWidget) and (GHintHoverStartMs > 0) then
  begin
    nowMs := GetTickCount64();
    if (nowMs - GHintHoverStartMs) >= UInt64(GHintDelayMs) then
    begin
      effHint := GHintTargetWidget.GetEffectiveHint();
      if effHint <> '' then
        FtShowHint(GHintTargetWidget, effHint, GHintLastMouseX, GHintLastMouseY);
      GHintHoverStartMs := 0;
    end;
  end;
end;

procedure HandleHintMotion(AWindow: TFtX11Window; ATarget: TFtWidget; ARootX, ARootY: Int32);
begin
  if (ATarget = nil) or not ATarget.Visible or not ATarget.ShowHint then
  begin
    FtHideHint();
    GHintTargetWidget := nil;
    GHintHoverStartMs := 0;
    Exit;
  end;

  if ATarget <> GHintTargetWidget then
  begin
    FtHideHint();
    GHintTargetWidget := ATarget;
    GHintHoverStartMs := GetTickCount64();
    GHintLastMouseX := ARootX;
    GHintLastMouseY := ARootY;
  end
  else
  begin
    if (Abs(ARootX - GHintLastMouseX) > 6) or (Abs(ARootY - GHintLastMouseY) > 6) then
    begin
      if GHintVisible then
        FtHideHint();
      GHintHoverStartMs := GetTickCount64();
      GHintLastMouseX := ARootX;
      GHintLastMouseY := ARootY;
    end;
  end;
end;

procedure FtBackendProcessEvents();
var
  rawEv: TX11Bytes;
  ev: TX11Event;
  evType: Byte;
  win: TFtX11Window;
  winId: UInt32;
  i: Int32;
  nowMs: UInt64;
  shouldResize: Boolean;
  animator: TFtAnimator;
begin
  while Assigned(GConnection) do
  begin
    if not GConnection.PollRawEvent(rawEv) then Break;
    if Length(rawEv) < 32 then Continue;

    if (Assigned(GEventFilter) and GEventFilter(@rawEv[0])) or
       (Assigned(GEventFilterMethod) and GEventFilterMethod(@rawEv[0])) then
      Continue;

    ev := X11DecodeEvent(GShmInfo, rawEv);
    evType := ev.RawType;
    if evType = X11_EV_MAPPING_NOTIFY then
    begin
      if Assigned(GKeySymbols) then
        GKeySymbols.RefreshOnMappingNotify(ev);
      Continue;
    end;

    winId := ev.Window;
    win := FindWindowByHandle(winId);
    if (win = nil) and (evType = 35) and (Length(rawEv) >= 20) then
      win := FindWindowByHandle(ReadU32LE(rawEv, 16));

    if (evType = X11_EV_PROPERTY_NOTIFY) and GHasScreen and (winId = GScreenRoot) then
    begin
      if (ev.Atom = atomSamarindaTheme) or
         (ev.Atom = atomSamarindaThemeDark) or
         (ev.Atom = atomNetWmTheme) then
        FtSyncThemeFromRoot(ev.Atom);
      Continue;
    end;

    { Modal input blocking }
    if Assigned(GModalWindow) and Assigned(win) and (win <> GModalWindow) then
    begin
      if evType in [X11_EV_BUTTON_PRESS, X11_EV_BUTTON_RELEASE,
                    X11_EV_KEY_PRESS, X11_EV_KEY_RELEASE,
                    X11_EV_MOTION_NOTIFY,
                    X11_EV_ENTER_NOTIFY, X11_EV_LEAVE_NOTIFY] then
      begin
        if evType = X11_EV_BUTTON_PRESS then
          GModalWindow.BringToFront();
        Continue;
      end;
    end;

    if Assigned(win) then
      win.HandleRawEvent(rawEv)
    else
    begin
      if (evType = X11_EV_SELECTION_REQUEST) or (evType = X11_EV_SELECTION_CLEAR) then
      begin
        if Assigned(GActiveWindow) and (GActiveWindow is TFtX11Window) then
          TFtX11Window(GActiveWindow).HandleRawEvent(rawEv);
      end;
    end;
  end;

  if Assigned(GWindows) then
  begin
    nowMs := GetTickCount64();
    animator := FtGetAnimator();
    if Assigned(animator) and
       (animator.HasActiveAnimations() or (animator.GetNextWakeDelayMs(nowMs) = 0)) then
      animator.Tick(nowMs);

    for i := GWindows.Count - 1 downto 0 do
    begin
      if i < GWindows.Count then
      begin
        if TObject(GWindows[i]) is TFtX11Window then
        begin
          win := TFtX11Window(GWindows[i]);
          if win.FHasPendingResize then
          begin
            if (win.FPendingResizeW = win.Width) and (win.FPendingResizeH = win.Height) then
              win.FHasPendingResize := False
            else
            begin
              shouldResize := ((nowMs - win.FLastConfigureTime) >= 12) or
                              ((nowMs - win.FLastResizeRenderTime) >= 16);
              if shouldResize then
              begin
                win.FHasPendingResize := False;
                win.NeedsRepaint := False;
                win.Resize(win.FPendingResizeW, win.FPendingResizeH, False);
              end;
            end;
          end;

          if win.NeedsRepaint then
          begin
            win.NeedsRepaint := False;
            win.Repaint();
          end;
        end;
      end;
    end;
  end;
  CheckHintTimer();

  nowMs := GetTickCount64();
  if (Assigned(GTimerProc) or Assigned(GTimerMethod)) and (GTimerIntervalMs > 0) and (nowMs >= GTimerNextDueMs) then
  begin
    GTimerNextDueMs := AdvanceTimerDeadline(GTimerNextDueMs, nowMs, GTimerIntervalMs);
    if Assigned(GTimerProc) then GTimerProc()
    else if Assigned(GTimerMethod) then GTimerMethod(nil);
  end;
end;

function IsAnyWindowResizing(ANowMs: UInt64): Boolean;
var
  i: Int32;
  w: TFtX11Window;
begin
  Result := False;
  if not Assigned(GWindows) then Exit;
  for i := 0 to GWindows.Count - 1 do
  begin
    if TObject(GWindows[i]) is TFtX11Window then
    begin
      w := TFtX11Window(GWindows[i]);
      if w.FHasPendingResize or ((ANowMs >= w.FLastConfigureTime) and ((ANowMs - w.FLastConfigureTime) < 150)) then
        Exit(True);
    end;
  end;
end;

procedure FtBackendMainLoop();
var
  frameStartMs, nowMs: UInt64;
  elapsedMs: Int32;
  // Signed on purpose: -1 means "block until input", which is what an idle app
  // should do. Unsigned would make that inexpressible.
  waitMs: Int64;
  animator: TFtAnimator;
  pfd: TFT_pollfd;
  rtIdx, rtDelay, rtMinDelay, animDelay: Int32;
  rtWantsFrame: Boolean;
  rtSnapshot: array of TFtRuntimeTickEvent;
begin
  animator := FtGetAnimator();
  while GRunning and HasMainWindows() do
  begin
    frameStartMs := GetTickCount64();

    FtBackendProcessEvents();

    if not GRunning then
      Break;

    // Stop if the X server went away.
    //
    // This loop polls with a zero timeout and, when a tick callback is installed,
    // deliberately does not sleep at all - it is an uncapped render loop. That is
    // fine while the server is alive, but once the server exits the connection is
    // dead: xcb_poll_for_event returns nil forever, HasMainWindows() stays true,
    // and the loop spins at full speed. Measured at 2.4 cores on shellsama, still
    // spinning 56 minutes after the display disappeared.
    //
    // Checking the connection is the only way to distinguish "nothing to do right
    // now" from "nothing will ever happen again".
    if Assigned(GConnection) and (not GConnection.Connected) then
    begin
      GRunning := False;
      Break;
    end;

    // Run the timer if one is due, then work out when we next need to wake.
    //
    // This is the only place that decides the loop's pacing, and it is deliberately
    // a deadline rather than a mode. Three things can want the CPU at different
    // rates:
    //
    //   a tick callback   -> every frame (animation, GL consumers)
    //   active animations -> every frame (the animator itself)
    //   a timer           -> its own interval (a clock, a task-list refresh)
    //
    // Sleeping until the earliest deadline serves all three, and it means a slow
    // timer costs wake-ups at ITS rate, not the frame rate. Before this, installing
    // a 1 Hz tick callback silently bought 60 wake-ups a second.
    nowMs := GetTickCount64();
    if (Assigned(GTimerProc) or Assigned(GTimerMethod)) and (GTimerIntervalMs > 0) and (nowMs >= GTimerNextDueMs) then
    begin
      GTimerNextDueMs := AdvanceTimerDeadline(GTimerNextDueMs, nowMs, GTimerIntervalMs);
      if Assigned(GTimerProc) then GTimerProc()
      else if Assigned(GTimerMethod) then GTimerMethod(nil);
      if not GRunning then
        Break;
    end;

    if Assigned(GTickProc) or Assigned(GTickMethod) then
    begin
      if Assigned(GTickProc) then GTickProc()
      else if Assigned(GTickMethod) then GTickMethod(nil);
      if not GRunning then
        Break;
    end;

    rtWantsFrame := False;
    rtMinDelay := -1;
    if Length(GRuntimeTicks) > 0 then
    begin
      SetLength(rtSnapshot, Length(GRuntimeTicks));
      for rtIdx := 0 to High(GRuntimeTicks) do
        rtSnapshot[rtIdx] := GRuntimeTicks[rtIdx];
      for rtIdx := 0 to High(rtSnapshot) do
      begin
        if Assigned(rtSnapshot[rtIdx]) then
        begin
          rtDelay := -1;
          if rtSnapshot[rtIdx](nowMs, rtDelay) then
            rtWantsFrame := True;
          if (rtDelay >= 0) and ((rtMinDelay < 0) or (rtDelay < rtMinDelay)) then
            rtMinDelay := rtDelay;
        end;
      end;
      if not GRunning then
        Break;
    end;

    // Decide how long the loop may sleep: the smaller of the frame budget and the
    // time until the timer, or -1 (block until input) when neither is scheduled.
    //
    // Frame pacing polls for the REMAINDER of the frame, not a whole frame. The
    // frame's work has already happened by now, so waiting a full 16ms makes the
    // period work+16ms instead of max(work,16ms). That exact mistake halved the
    // frame rate of uncapped apps once (52-60 fps -> 31).
    if IsAnyWindowResizing(nowMs) then
      waitMs := 1                        // stay responsive while resizing
    else if Assigned(GTickProc) or Assigned(GTickMethod) or animator.HasActiveAnimations() or rtWantsFrame then
      waitMs := WaitBudgetMs(nowMs, frameStartMs, FT_IDLE_TICK_MS,
                             GTimerIntervalMs, GTimerNextDueMs)
    else
      waitMs := WaitBudgetMs(nowMs, frameStartMs, 0,
                             GTimerIntervalMs, GTimerNextDueMs);
    if (rtMinDelay >= 0) and ((waitMs < 0) or (Int64(rtMinDelay) < waitMs)) then
      waitMs := rtMinDelay;
    if Assigned(animator) and (not animator.HasActiveAnimations()) then
    begin
      animDelay := animator.GetNextWakeDelayMs(nowMs);
      if (animDelay >= 0) and ((waitMs < 0) or (Int64(animDelay) < waitMs)) then
        waitMs := animDelay;
    end;

    if Assigned(GConnection) then
    begin
      GConnection.Flush();
      pfd.fd := GConnection.Fd;
      pfd.events := 1; // POLLIN
      pfd.revents := 0;
      libc_poll(@pfd, 1, waitMs);
    end
    else if waitMs > 0 then
      FtSleep(waitMs);
  end;
end;

procedure FtBackendCleanup();
begin
  FtClearTimer();
  FtClearTickCallback();
  FtClearEventFilter();
  SetLength(GRuntimeTicks, 0);

  if Assigned(GHintWindow) then
    GHintWindow := nil;

  if Assigned(GCursorContext) then
    GCursorContext := nil;
  if Assigned(GKeySymbols) then
    GKeySymbols := nil;
  if Assigned(GConnection) then
  begin
    GConnection.Disconnect();
    GConnection := nil;
    GDisplay := nil;
    GHasScreen := False;
    GScreenRoot := 0;
  end;
end;

procedure FtX11PutImage(c: TX11Connection; wid, gc: UInt32;
                        depth: Byte; buffer: Pointer; bufWidth, bufHeight: Int32;
                        rx, ry, rw, rh: Int32; var scratchBuf: Pointer; var scratchSize: UInt32);
var
  row: Int32;
  needed: UInt32;
begin
  if (rw <= 0) or (rh <= 0) or (buffer = nil) or (c = nil) then Exit;

  if (rw = bufWidth) and (rx = 0) and (ry = 0) and (rh = bufHeight) then
  begin
    X11PutImageZPixmap(c, wid, gc, depth, rw, rh, 0, 0, buffer);
    Exit;
  end;

  if (rw = bufWidth) and (rx = 0) then
  begin
    X11PutImageZPixmap(c, wid, gc, depth, rw, rh, Int16(rx), Int16(ry),
      PByte(buffer) + Int64(ry * bufWidth * 4));
    Exit;
  end;

  needed := UInt32(rw * rh * 4);
  if needed > scratchSize then
  begin
    scratchBuf := ReallocMem(scratchBuf, needed);
    scratchSize := needed;
  end;

  for row := 0 to rh - 1 do
    Move((PByte(buffer) + (((ry + row) * bufWidth + rx) * 4))^,
         (PByte(scratchBuf) + (row * rw * 4))^,
         rw * 4);

  X11PutImageZPixmap(c, wid, gc, depth, rw, rh, Int16(rx), Int16(ry), scratchBuf);
end;

constructor TFtX11Window.Create(W, H: Int32; const ATitle: string);
var
  vis32, mask, evMask: UInt32;
  vals5: array[0..4] of UInt32;
  vals4: array[0..3] of UInt32;
  protocols: array[0..1] of UInt32;
  wmHints: TX11WMHints;
  pidVal, rootWin: UInt32;
begin
  inherited Create(W, H, ATitle);
  if (GConnection = nil) and (GetEnvironmentVariable('DISPLAY') <> '') then
  begin
    try
      FtBackendInit();
    except
    end;
  end;
  FConnection := GConnection;
  FScratchBuffer := nil;
  FScratchBufferSize := 0;

  if not Assigned(FConnection) or (not GHasScreen) then
    Exit;

  rootWin := GScreenRoot;
  vis32 := FConnection.FindVisualId(FConnection.DefaultScreenIndex, 32, X11_VISUAL_CLASS_TRUE_COLOR);
  if vis32 <> 0 then
  begin
    FVisual := vis32;
    FDepth := 32;
    FColormap := X11CreateColormap(FConnection, rootWin, FVisual, False);
  end
  else
  begin
    FVisual := GScreen.RootVisual;
    FDepth := GScreen.RootDepth;
    FColormap := 0;
  end;

  evMask := X11_EVENT_MASK_EXPOSURE or
            X11_EVENT_MASK_BUTTON_PRESS or
            X11_EVENT_MASK_BUTTON_RELEASE or
            X11_EVENT_MASK_POINTER_MOTION or
            X11_EVENT_MASK_LEAVE_WINDOW or
            X11_EVENT_MASK_STRUCTURE_NOTIFY or
            X11_EVENT_MASK_KEY_PRESS or
            X11_EVENT_MASK_KEY_RELEASE or
            X11_EVENT_MASK_PROPERTY_CHANGE;

  mask := X11_CW_BACK_PIXMAP or X11_CW_BORDER_PIXEL or X11_CW_BIT_GRAVITY or X11_CW_EVENT_MASK;
  if FDepth = 32 then
  begin
    mask := mask or X11_CW_COLORMAP;
    vals5[0] := 0; // back_pixmap = None
    vals5[1] := 0; // border_pixel = 0
    vals5[2] := X11_GRAVITY_NORTH_WEST;
    vals5[3] := evMask;
    vals5[4] := FColormap;
    FWindow := X11CreateWindowFull(FConnection, FDepth, rootWin,
      100, 100, UInt16(Width), UInt16(Height), 0,
      X11_WINDOW_CLASS_INPUT_OUTPUT, FVisual, mask, vals5);
  end
  else
  begin
    vals4[0] := 0; // back_pixmap = None
    vals4[1] := 0; // border_pixel = 0
    vals4[2] := X11_GRAVITY_NORTH_WEST;
    vals4[3] := evMask;
    FWindow := X11CreateWindowFull(FConnection, FDepth, rootWin,
      100, 100, UInt16(Width), UInt16(Height), 0,
      X11_WINDOW_CLASS_INPUT_OUTPUT, FVisual, mask, vals4);
  end;

  SetTitle(ATitle);
  UpdateWmNormalHints();
  UpdateWmClass();

  if atomNetWmPid <> 0 then
  begin
    pidVal := UInt32(libc_getpid());
    X11ChangeProperty(FConnection, FWindow, atomNetWmPid, X11_ATOM_CARDINAL, 32, @pidVal, 1);
  end;
  FCurrentCursor := $FFFFFFFF;
  FHasPendingResize := False;
  FPendingResizeW := 0;
  FPendingResizeH := 0;
  FLastResizeTime := 0;
  FLastConfigureTime := 0;
  FLastResizeRenderTime := 0;

  protocols[0] := atomWMDeleteWindow;
  protocols[1] := atomWMTakeFocus;
  X11SetWMProtocolsList(FConnection, FWindow, atomWMProtocols, protocols);

  FillByte(wmHints, SizeOf(wmHints), 0);
  wmHints.Flags := X11_ICCCM_WM_HINT_INPUT;
  wmHints.Input := 1;
  X11SetWMHints(FConnection, FWindow, wmHints);

  FXdndSourceWin := 0;
  FXdndVersion := 5;
  FXdndMimeList := '';
  FXdndLastAction := FT_DROP_ACTION_NONE;
  FXdndLastX := 0;
  FXdndLastY := 0;
  FXdndDropPending := False;
  FXdndDropAction := FT_DROP_ACTION_NONE;
  FXdndDropX := 0;
  FXdndDropY := 0;
  FXdndDropState := 0;
  FXdndDropMime := '';
  FXdndDropTargetAtom := 0;
  if atomXdndAware <> 0 then
  begin
    pidVal := 5;
    X11ChangeProperty(FConnection, FWindow, atomXdndAware, X11_ATOM_ATOM, 32, @pidVal, 1);
  end;

  FGC := X11CreateGC(FConnection, FWindow);
  FConnection.Flush();
end;

procedure TFtX11Window.SetTitle(const ATitle: string);
var
  len: Int32;
begin
  inherited SetTitle(ATitle);
  len := Length(ATitle);
  if (len > 0) and (FWindow <> 0) and Assigned(FConnection) then
  begin
    X11SetWindowTitleUTF8(FConnection, FWindow, atomNetWmName, atomUTF8String, ATitle);
    X11SetWindowTitleUTF8(FConnection, FWindow, atomNetWmIconName, atomUTF8String, ATitle);
    X11SetWMName(FConnection, FWindow, atomUTF8String, ATitle);
    FConnection.Flush();
  end;
end;

procedure TFtX11Window.UpdateWmClass();
var
  inst, cls: string;
begin
  if (FWindow = 0) or (FConnection = nil) then Exit;
  inst := LowerCase(ChangeFileExt(ExtractFileName(ParamStr(0)), ''));
  if inst = '' then inst := 'floria';

  if FWindowClass <> '' then
    cls := FWindowClass
  else
  begin
    cls := inst;
    if Length(cls) > 0 then
      cls := UpCase(Copy(cls, 0, 1)) + Copy(cls, 1, Length(cls) - 1);
  end;

  X11SetWMClass(FConnection, FWindow, inst, cls);
end;

procedure TFtX11Window.SetWindowClass(const AValue: string);
begin
  inherited SetWindowClass(AValue);
  UpdateWmClass();
  if Assigned(FConnection) then
    FConnection.Flush();
end;

procedure TFtX11Window.SetBorderless(ABorderless: Boolean);
var
  hints: TX11MWMHints;
begin
  inherited SetBorderless(ABorderless);
  if (FWindow = 0) or (FConnection = nil) then Exit;

  FillByte(hints, SizeOf(hints), 0);
  hints.Flags := X11_MWM_HINTS_DECORATIONS;
  if ABorderless then
    hints.Decorations := 0
  else
    hints.Decorations := 1;
  X11SetMWMHints(FConnection, FWindow, atomMotifWmHints, hints);

  if FWindowType in [ftwtPopupMenu, ftwtDropdownMenu, ftwtTooltip] then
    X11ChangeWindowAttributes(FConnection, FWindow, X11_CW_OVERRIDE_REDIRECT, [1]);
  FConnection.Flush();
end;

procedure TFtX11Window.UpdateNetWmState();
var
  stateAtoms: array[0..4] of UInt32;
  count: Int32;
begin
  if (FWindow = 0) or (FConnection = nil) then Exit;
  count := 0;
  if FSkipTaskbar then
  begin
    if atomNetWmStateSkipTaskbar <> 0 then
    begin
      stateAtoms[count] := atomNetWmStateSkipTaskbar;
      Inc(count);
    end;
    if atomNetWmStateSkipPager <> 0 then
    begin
      stateAtoms[count] := atomNetWmStateSkipPager;
      Inc(count);
    end;
  end;
  if FIsModal then
  begin
    if atomNetWmStateModal <> 0 then
    begin
      stateAtoms[count] := atomNetWmStateModal;
      Inc(count);
    end;
    if atomNetWmStateAbove <> 0 then
    begin
      stateAtoms[count] := atomNetWmStateAbove;
      Inc(count);
    end;
  end;
  if FExtendedClientArea and (atomNetWmStateExtendedClientArea <> 0) then
  begin
    stateAtoms[count] := atomNetWmStateExtendedClientArea;
    Inc(count);
  end;

  if count > 0 then
    X11ChangeProperty(FConnection, FWindow, atomNetWmState, X11_ATOM_ATOM, 32, @stateAtoms[0], UInt32(count))
  else
    X11DeleteProperty(FConnection, FWindow, atomNetWmState);

  FConnection.Flush();
end;

procedure TFtX11Window.SetSkipTaskbar(ASkip: Boolean);
begin
  inherited SetSkipTaskbar(ASkip);
  UpdateNetWmState();
end;

procedure TFtX11Window.SetIsModal(AValue: Boolean);
begin
  if FIsModal <> AValue then
  begin
    inherited SetIsModal(AValue);
    UpdateNetWmState();
  end;
end;

procedure TFtX11Window.SetExtendedClientArea(AValue: Boolean);
var
  val: UInt32;
begin
  if FExtendedClientArea = AValue then Exit;
  inherited SetExtendedClientArea(AValue);
  if not AValue then
  begin
    FillByte(FWindowControlsInset, SizeOf(FWindowControlsInset), 0);
    OnWindowControlsInsetChanged();
  end;
  if (FWindow <> 0) and (FConnection <> nil) then
  begin
    if FExtendedClientArea then val := 1 else val := 0;
    if atomNetWmExtendedClientArea <> 0 then
      X11ChangeProperty(FConnection, FWindow, atomNetWmExtendedClientArea, X11_ATOM_CARDINAL, 32, @val, 1);
    UpdateNetWmState();
    FConnection.Flush();
  end;
end;

procedure TFtX11Window.QueryControlsInset();
var
  prop: TX11PropertyData;
  newLeft, newRight, newTop, newBottom: Int32;
  changed: Boolean;
begin
  if (FWindow = 0) or (FConnection = nil) or (atomNetWmWindowControlsInset = 0) then Exit;

  if not X11GetPropertySync(FConnection, FWindow, atomNetWmWindowControlsInset, X11_ATOM_CARDINAL, prop, False) then
    Exit;

  if (prop.Format = 32) and (Length(prop.Data) >= 16) then
  begin
    newLeft   := ReadI32LE(prop.Data, 0);
    newRight  := ReadI32LE(prop.Data, 4);
    newTop    := ReadI32LE(prop.Data, 8);
    newBottom := ReadI32LE(prop.Data, 12);
  end
  else
  begin
    newLeft := 0;
    newRight := 0;
    newTop := 0;
    newBottom := 0;
  end;

  changed := (FWindowControlsInset.Left <> newLeft) or
             (FWindowControlsInset.Right <> newRight) or
             (FWindowControlsInset.Top <> newTop) or
             (FWindowControlsInset.Bottom <> newBottom);

  if changed then
  begin
    FWindowControlsInset.Left := newLeft;
    FWindowControlsInset.Right := newRight;
    FWindowControlsInset.Top := newTop;
    FWindowControlsInset.Bottom := newBottom;
    OnWindowControlsInsetChanged();
  end;
end;

procedure TFtX11Window.BeginWindowMove(const ARootX, ARootY: Int32);
begin
  if (FConnection = nil) or (FWindow = 0) or (not GHasScreen) then Exit;
  if atomNetWmMoveresize = 0 then Exit;

  X11UngrabPointer(FConnection, X11_CURRENT_TIME);
  FConnection.Flush();
  FPressedWidget := nil;

  X11SendClientMessage32(FConnection, GScreenRoot, FWindow, atomNetWmMoveresize,
    X11_EVENT_MASK_SUBSTRUCTURE_REDIRECT or X11_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
    32, UInt32(ARootX), UInt32(ARootY), 8, 1, 1);
  FConnection.Flush();
end;

procedure TFtX11Window.BeginWindowResize(const ARootX, ARootY: Int32; const ADirection: Int32);
begin
  if (FConnection = nil) or (FWindow = 0) or (not GHasScreen) then Exit;
  if atomNetWmMoveresize = 0 then Exit;

  X11UngrabPointer(FConnection, X11_CURRENT_TIME);
  FConnection.Flush();
  FPressedWidget := nil;

  X11SendClientMessage32(FConnection, GScreenRoot, FWindow, atomNetWmMoveresize,
    X11_EVENT_MASK_SUBSTRUCTURE_REDIRECT or X11_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
    32, UInt32(ARootX), UInt32(ARootY), UInt32(ADirection), 1, 1);
  FConnection.Flush();
end;

procedure TFtX11Window.BringToFront();
var
  parentWin: TFtX11Window;
  i: Int32;
  w: TFtCustomWindow;
begin
  if FWindowType = ftwtDesktop then Exit;
  inherited BringToFront();
  if (FWindow = 0) or (FConnection = nil) then Exit;

  if FIsModal then
  begin
    parentWin := nil;
    if Assigned(GWindows) then
    begin
      for i := GWindows.Count - 1 downto 0 do
      begin
        w := TFtCustomWindow(GWindows[i]);
        if (w <> Self) and w.Visible and not w.IsModal and (w.WindowType in [ftwtNormal, ftwtDialog]) and (w is TFtX11Window) then
        begin
          parentWin := TFtX11Window(w);
          Break;
        end;
      end;
      if not Assigned(parentWin) then
      begin
        for i := GWindows.Count - 1 downto 0 do
        begin
          w := TFtCustomWindow(GWindows[i]);
          if (w <> Self) and w.Visible and (w.WindowType in [ftwtNormal, ftwtDialog]) and (w is TFtX11Window) then
          begin
            parentWin := TFtX11Window(w);
            Break;
          end;
        end;
      end;
    end;

    if Assigned(parentWin) and (parentWin.FWindow <> 0) then
      X11SetWMTransientFor(FConnection, FWindow, parentWin.FWindow);

    UpdateNetWmState();
  end;

  X11ConfigureWindow(FConnection, FWindow, X11_CONFIG_STACK_MODE, [X11_STACK_ABOVE]);
  if not (FWindowType in [ftwtPopupMenu, ftwtDropdownMenu, ftwtTooltip]) then
  begin
    X11SetInputFocus(FConnection, FWindow, X11_INPUT_FOCUS_PTR_ROOT, X11_CURRENT_TIME);

    if (atomNetActiveWindow <> 0) and GHasScreen then
    begin
      X11SendClientMessage32(FConnection, GScreenRoot, FWindow, atomNetActiveWindow,
        X11_EVENT_MASK_SUBSTRUCTURE_REDIRECT or X11_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
        32, 1, X11_CURRENT_TIME, 0, 0, 0);
    end;
  end;

  FConnection.Flush();
end;

procedure TFtX11Window.SetWindowType(AType: TFtWindowType);
var
  typeAtom: UInt32;
  wmHints: TX11WMHints;
begin
  inherited SetWindowType(AType);
  if (FWindow = 0) or (FConnection = nil) then Exit;

  case AType of
    ftwtNormal: typeAtom := atomNetWmWindowTypeNormal;
    ftwtDialog: typeAtom := atomNetWmWindowTypeDialog;
    ftwtPopupMenu: typeAtom := atomNetWmWindowTypePopupMenu;
    ftwtDropdownMenu: typeAtom := atomNetWmWindowTypeDropdownMenu;
    ftwtTooltip: typeAtom := atomNetWmWindowTypeTooltip;
    ftwtUtility: typeAtom := atomNetWmWindowTypeUtility;
    ftwtDock: typeAtom := atomNetWmWindowTypeDock;
    ftwtDesktop: typeAtom := atomNetWmWindowTypeDesktop;
  else
    typeAtom := atomNetWmWindowTypeNormal;
  end;

  X11ChangeProperty(FConnection, FWindow, atomNetWmWindowType, X11_ATOM_ATOM, 32, @typeAtom, 1);

  if AType in [ftwtPopupMenu, ftwtDropdownMenu, ftwtTooltip] then
  begin
    X11ChangeWindowAttributes(FConnection, FWindow, X11_CW_OVERRIDE_REDIRECT, [1]);
    FillByte(wmHints, SizeOf(wmHints), 0);
    wmHints.Flags := X11_ICCCM_WM_HINT_INPUT;
    wmHints.Input := 0;
    X11SetWMHints(FConnection, FWindow, wmHints);
    SetSkipTaskbar(True);
    SetBorderless(True);
  end
  else if AType = ftwtDock then
  begin
    SetSkipTaskbar(True);
    SetBorderless(True);
  end
  else if AType = ftwtDesktop then
  begin
    SetSkipTaskbar(True);
    SetBorderless(True);
    X11ConfigureWindow(FConnection, FWindow, X11_CONFIG_STACK_MODE, [X11_STACK_BELOW]);
  end;
  FConnection.Flush();
end;

procedure TFtX11Window.SetStrutPartial(ALeft, ARight, ATop, ABottom: UInt32;
                                      ALeftStartY, ALeftEndY, ARightStartY, ARightEndY,
                                      ATopStartX, ATopEndX, ABottomStartX, ABottomEndX: UInt32);
var
  strut4: array[0..3] of UInt32;
  strut12: array[0..11] of UInt32;
begin
  inherited SetStrutPartial(ALeft, ARight, ATop, ABottom,
                            ALeftStartY, ALeftEndY, ARightStartY, ARightEndY,
                            ATopStartX, ATopEndX, ABottomStartX, ABottomEndX);
  if (FWindow = 0) or (FConnection = nil) then Exit;

  strut4[0] := ALeft;
  strut4[1] := ARight;
  strut4[2] := ATop;
  strut4[3] := ABottom;
  X11ChangeProperty(FConnection, FWindow, atomNetWmStrut, X11_ATOM_CARDINAL, 32, @strut4[0], 4);

  strut12[0] := ALeft;
  strut12[1] := ARight;
  strut12[2] := ATop;
  strut12[3] := ABottom;
  strut12[4] := ALeftStartY;
  strut12[5] := ALeftEndY;
  strut12[6] := ARightStartY;
  strut12[7] := ARightEndY;
  strut12[8] := ATopStartX;
  strut12[9] := ATopEndX;
  strut12[10] := ABottomStartX;
  strut12[11] := ABottomEndX;
  X11ChangeProperty(FConnection, FWindow, atomNetWmStrutPartial, X11_ATOM_CARDINAL, 32, @strut12[0], 12);
  FConnection.Flush();
end;

procedure TFtX11Window.SetWindowOpacity(AOpacity: Float64);
var
  cardinalValue: UInt32;
begin
  inherited SetWindowOpacity(AOpacity);
  if (FConnection = nil) or (FWindow = 0) then Exit;

  if AOpacity >= 0.999 then
    X11DeleteProperty(FConnection, FWindow, atomNetWmWindowOpacity)
  else
  begin
    cardinalValue := UInt32(Round(AOpacity * 4294967295.0));
    X11ChangeProperty(FConnection, FWindow, atomNetWmWindowOpacity, X11_ATOM_CARDINAL, 32, @cardinalValue, 1);
  end;
  FConnection.Flush();
end;

procedure TFtX11Window.SetBackgroundBlur(AValue: Boolean);
begin
  if FBackgroundBlur <> AValue then
  begin
    inherited SetBackgroundBlur(AValue);
    UpdateBlurBehindRegion();
  end;
end;

procedure TFtX11Window.UpdateBlurBehindRegion();
var
  data: array[0..3] of UInt32;
begin
  if (FWindow = 0) or (FConnection = nil) then Exit;

  if FBackgroundBlur then
  begin
    data[0] := 0;
    data[1] := 0;
    data[2] := UInt32(Width);
    data[3] := UInt32(Height);
    X11ChangeProperty(FConnection, FWindow, atomBlurRegionNet, X11_ATOM_CARDINAL, 32, @data[0], 4);
    X11ChangeProperty(FConnection, FWindow, atomBlurRegionKde, X11_ATOM_CARDINAL, 32, @data[0], 4);
  end
  else
  begin
    X11DeleteProperty(FConnection, FWindow, atomBlurRegionNet);
    X11DeleteProperty(FConnection, FWindow, atomBlurRegionKde);
  end;
  FConnection.Flush();
end;

function TFtX11Window.GetScreenWidth(): Int32;
begin
  Result := FtGetScreenWidth();
end;

function TFtX11Window.GetScreenHeight(): Int32;
begin
  Result := FtGetScreenHeight();
end;

procedure TFtX11Window.UpdateWmNormalHints();
var
  hints: TX11SizeHints;
begin
  if (FWindow = 0) or not Assigned(FConnection) then Exit;

  FillByte(hints, SizeOf(hints), 0);
  hints.Flags := X11_ICCCM_SIZE_HINT_US_POSITION or
                 X11_ICCCM_SIZE_HINT_P_POSITION or
                 X11_ICCCM_SIZE_HINT_P_SIZE;
  hints.X := X;
  hints.Y := Y;
  hints.Width := Width;
  hints.Height := Height;
  X11SetWMNormalHints(FConnection, FWindow, hints);
end;

procedure TFtX11Window.SetPosition(NewX, NewY: Int32);
begin
  X := NewX;
  Y := NewY;
  if (FWindow <> 0) and Assigned(FConnection) then
  begin
    X11ConfigureWindow(FConnection, FWindow, X11_CONFIG_X or X11_CONFIG_Y, [UInt32(NewX), UInt32(NewY)]);
    UpdateWmNormalHints();
    FConnection.Flush();
  end;
end;

procedure TFtX11Window.GetPosition(out OutX, OutY: Int32);
var
  dx, dy: Int16;
  child: UInt32;
begin
  OutX := X;
  OutY := Y;
  if FVisible and (FWindow <> 0) and Assigned(FConnection) and GHasScreen then
  begin
    if X11TranslateCoordinatesSync(FConnection, FWindow, GScreenRoot, 0, 0, dx, dy, child) then
    begin
      OutX := dx;
      OutY := dy;
    end;
  end;
end;

function TFtX11Window.ClientToScreen(AX, AY: Int32): TPoint;
var
  dx, dy: Int16;
  child: UInt32;
begin
  Result.X := AX;
  Result.Y := AY;
  if (FWindow <> 0) and Assigned(FConnection) and GHasScreen then
  begin
    if X11TranslateCoordinatesSync(FConnection, FWindow, GScreenRoot, Int16(AX), Int16(AY), dx, dy, child) then
    begin
      Result.X := dx;
      Result.Y := dy;
    end;
  end;
end;

function TFtX11Window.ScreenToClient(AX, AY: Int32): TPoint;
var
  dx, dy: Int16;
  child: UInt32;
begin
  Result.X := AX;
  Result.Y := AY;
  if (FWindow <> 0) and Assigned(FConnection) and GHasScreen then
  begin
    if X11TranslateCoordinatesSync(FConnection, GScreenRoot, FWindow, Int16(AX), Int16(AY), dx, dy, child) then
    begin
      Result.X := dx;
      Result.Y := dy;
    end;
  end;
end;

destructor TFtX11Window.Destroy();
begin
  if Assigned(FScratchBuffer) then
  begin
    FreeMem(FScratchBuffer);
    FScratchBuffer := nil;
    FScratchBufferSize := 0;
  end;

  if (FGC <> 0) and Assigned(GConnection) and (FConnection = GConnection) then
  begin
    X11FreeGC(FConnection, FGC);
    FGC := 0;
  end;
  if (FColormap <> 0) and (FDepth = 32) and Assigned(GConnection) and (FConnection = GConnection) then
  begin
    X11FreeColormap(FConnection, FColormap);
    FColormap := 0;
  end;
  if (FWindow <> 0) and Assigned(GConnection) and (FConnection = GConnection) then
  begin
    X11DestroyWindow(FConnection, FWindow);
    FWindow := 0;
  end;
  inherited Destroy();
end;

procedure TFtX11Window.Resize(NewW, NewH: Int32; AApplyToBackend: Boolean = True);
begin
  if (NewW <= 0) or (NewH <= 0) or ((NewW = Width) and (NewH = Height)) then Exit;

  inherited Resize(NewW, NewH, AApplyToBackend);

  FHasPendingResize := False;
  FLastResizeTime := GetTickCount64();

  if AApplyToBackend and (FWindow <> 0) and Assigned(FConnection) then
  begin
    X11ConfigureWindow(FConnection, FWindow, X11_CONFIG_WIDTH or X11_CONFIG_HEIGHT, [UInt32(Width), UInt32(Height)]);
    if FBackgroundBlur then
      UpdateBlurBehindRegion();
    UpdateWmNormalHints();
    FConnection.Flush();
  end;

  FFullRepaint := True;
  Repaint();
  FLastResizeRenderTime := GetTickCount64();
end;

procedure TFtX11Window.Show();
begin
  inherited Show();
  if (FWindow <> 0) and Assigned(FConnection) then
  begin
    UpdateWmNormalHints();
    X11MapWindow(FConnection, FWindow);
    ApplyInputShape();
    FNeedsRepaint := True;
    if FExtendedClientArea then
      QueryControlsInset();
    FConnection.Flush();
    if FIsModal or (FWindowType in [ftwtDialog, ftwtPopupMenu, ftwtDropdownMenu, ftwtUtility]) then
      BringToFront();
  end;
end;

procedure TFtX11Window.Hide();
begin
  if Assigned(GHintTargetWidget) and (GHintTargetWidget.GetRootWidget() = Self) then
  begin
    FtHideHint();
    GHintTargetWidget := nil;
    GHintHoverStartMs := 0;
  end;
  inherited Hide();
  if (FWindow <> 0) and Assigned(FConnection) then
  begin
    X11UnmapWindow(FConnection, FWindow);
    FConnection.Flush();
  end;
end;

procedure TFtX11Window.Repaint();
var
  isPartial: Boolean;
  dirtyX, dirtyY, dirtyW, dirtyH: Int32;
begin
  if (Width <= 0) or (Height <= 0) or (FWindow = 0) or not Assigned(FCanvas) or not Assigned(FConnection) then Exit;

  ApplyInputShape();

  isPartial := FHasDirtyRect and not FFullRepaint;
  if FHasDirtyRect then
  begin
    dirtyX := FDirtyLeft;
    dirtyY := FDirtyTop;
    dirtyW := FDirtyRight - FDirtyLeft;
    dirtyH := FDirtyBottom - FDirtyTop;
  end
  else
  begin
    dirtyX := 0; dirtyY := 0; dirtyW := Width; dirtyH := Height;
  end;

  inherited Repaint();

  PresentPixels(dirtyX, dirtyY, dirtyW, dirtyH, isPartial);
end;

function TFtX11Window.BuildRoundedInputRects(AW, AH: Int32; ARadius: Float64): TFtXcbRectArray;
begin
  Result := FtBuildRoundedInputRects(AW, AH, ARadius);
end;

procedure TFtX11Window.ApplyInputShape();
var
  st: TFtWidgetStyle;
  radius: Float64;
  rects: array of TX11Rect;
begin
  if (FWindow = 0) or not Assigned(FConnection) then Exit;

  st := GetResolvedStyle();
  radius := 0.0;
  if st.HasBorderRadius and (st.BorderRadius > 0.0) then
    radius := st.BorderRadius;

  if FShapeApplied and (Abs(FShapeRadius - radius) < 0.01) and
     (FShapeW = Width) and (FShapeH = Height) then
    Exit;

  if not GShapeInfo.Available then Exit;

  if radius > 0.0 then
  begin
    rects := BuildRoundedInputRects(Width, Height, radius);
    if Length(rects) > 0 then
      X11ShapeRectangles(FConnection, GShapeInfo, X11_SHAPE_SO_SET, X11_SHAPE_SK_INPUT,
        X11_SHAPE_ORDER_UNSORTED, FWindow, 0, 0, rects);
  end
  else
  begin
    SetLength(rects, 1);
    rects[0].X := 0;
    rects[0].Y := 0;
    rects[0].Width := UInt16(Width);
    rects[0].Height := UInt16(Height);
    X11ShapeRectangles(FConnection, GShapeInfo, X11_SHAPE_SO_SET, X11_SHAPE_SK_INPUT,
      X11_SHAPE_ORDER_UNSORTED, FWindow, 0, 0, rects);
  end;

  FShapeRadius := radius;
  FShapeW := Width;
  FShapeH := Height;
  FShapeApplied := True;
  FConnection.Flush();
end;

procedure TFtX11Window.PresentPixels(dirtyX, dirtyY, dirtyW, dirtyH: Int32; isPartial: Boolean);
begin
  if (FWindow = 0) or not Assigned(FConnection) then Exit;

  if isPartial then
  begin
    if (dirtyW > 0) and (dirtyH > 0) then
      FtX11PutImage(FConnection, FWindow, FGC, FDepth, FPixelBuffer, Width, Height,
                    dirtyX, dirtyY, dirtyW, dirtyH, FScratchBuffer, FScratchBufferSize);
  end
  else
  begin
    FtX11PutImage(FConnection, FWindow, FGC, FDepth, FPixelBuffer, Width, Height,
                  0, 0, Width, Height, FScratchBuffer, FScratchBufferSize);
  end;
  FConnection.Flush();
end;

procedure TFtX11Window.ClearActivePopup();
begin
  inherited ClearActivePopup();
  if Assigned(FMainMenu) then
    TFtMainMenu(FMainMenu).CloseMenu();
end;

procedure TFtX11Window.ClaimPrimarySelection(const AText: string);
begin
  if (FWindow <> 0) and Assigned(FConnection) then
  begin
    X11SetSelectionOwner(FConnection, FWindow, X11_ATOM_PRIMARY, X11_CURRENT_TIME);
    FConnection.Flush();
  end;
end;

procedure TFtX11Window.ClearPrimarySelection();
begin
  if (FWindow <> 0) and Assigned(FConnection) then
  begin
    if X11GetSelectionOwnerSync(FConnection, X11_ATOM_PRIMARY) = FWindow then
    begin
      X11SetSelectionOwner(FConnection, 0, X11_ATOM_PRIMARY, X11_CURRENT_TIME);
      FConnection.Flush();
    end;
  end;
end;

procedure FtSetSelectionLostHandler(AHandler: TFtSelectionLostHandler);
begin
  Floria.Toolkit.Window.FtSetSelectionLostHandler(AHandler);
end;

procedure FtClaimPrimarySelection(const AText: string);
begin
  Floria.Toolkit.Window.FtClaimPrimarySelection(AText);
end;

procedure FtClearPrimarySelection();
begin
  Floria.Toolkit.Window.FtClearPrimarySelection();
end;

procedure FtSetClipboardText(const AText: string);
begin
  Floria.Toolkit.Window.FtSetClipboardText(AText);
end;

function GetSelectionRequestorWindow(): TFtX11Window;
var
  i: Int32;
  w: TFtCustomWindow;
begin
  if Assigned(GActiveWindow) and (TObject(GActiveWindow) is TFtX11Window) and
     (GActiveWindow.WindowType = ftwtNormal) and (TFtX11Window(GActiveWindow).FWindow <> 0) then
    Exit(TFtX11Window(GActiveWindow));
  if Assigned(GWindows) then
  begin
    for i := 0 to GWindows.Count - 1 do
    begin
      w := TFtCustomWindow(GWindows[i]);
      if Assigned(w) and (TObject(w) is TFtX11Window) and (w.WindowType = ftwtNormal) and (TFtX11Window(w).FWindow <> 0) then
        Exit(TFtX11Window(w));
    end;
    for i := 0 to GWindows.Count - 1 do
    begin
      w := TFtCustomWindow(GWindows[i]);
      if Assigned(w) and (TObject(w) is TFtX11Window) and (TFtX11Window(w).FWindow <> 0) then
        Exit(TFtX11Window(w));
    end;
  end;
  if Assigned(GActiveWindow) and (TObject(GActiveWindow) is TFtX11Window) then
    Exit(TFtX11Window(GActiveWindow));
  Result := nil;
end;

function FtFetchSelectionFromX11(ASelectionAtom: UInt32): string;
var
  win: TFtX11Window;
  conn: TX11Connection;
  ownerWin: UInt32;
  targetAtom: UInt32;
  attempt: Int32;
  startTime: UInt64;
  rawEv: TX11Bytes;
  ev: TX11Event;
  prop: TX11PropertyData;
begin
  Result := '';
  win := GetSelectionRequestorWindow();
  if not Assigned(win) or not Assigned(win.FConnection) or (win.FWindow = 0) then
    Exit;

  conn := win.FConnection;
  ownerWin := X11GetSelectionOwnerSync(conn, ASelectionAtom);
  if ownerWin = 0 then Exit;

  if ownerWin = win.FWindow then
  begin
    if ASelectionAtom = X11_ATOM_PRIMARY then
      Exit(gPrimarySelectionText)
    else
      Exit(gClipboardText);
  end;

  if Assigned(GWindows) then
  begin
    for attempt := 0 to GWindows.Count - 1 do
    begin
      if (TObject(GWindows[attempt]) is TFtX11Window) and
         (TFtX11Window(GWindows[attempt]).FWindow = ownerWin) then
      begin
        if ASelectionAtom = X11_ATOM_PRIMARY then
          Exit(gPrimarySelectionText)
        else
          Exit(gClipboardText);
      end;
    end;
  end;

  for attempt := 1 to 2 do
  begin
    if attempt = 1 then
      targetAtom := atomUTF8String
    else
      targetAtom := X11_ATOM_STRING;

    X11DeleteProperty(conn, win.FWindow, atomFtSelection);
    X11ConvertSelection(conn, win.FWindow, ASelectionAtom, targetAtom, atomFtSelection, X11_CURRENT_TIME);
    conn.Flush();

    startTime := GetTickCount64();
    while (GetTickCount64() - startTime < 300) do
    begin
      if conn.PollRawEvent(rawEv) then
      begin
        ev := X11DecodeEvent(GShmInfo, rawEv);
        if ev.RawType = X11_EV_SELECTION_NOTIFY then
        begin
          if ev.PropertyAtom <> 0 then
          begin
            if X11GetPropertySync(conn, win.FWindow, ev.PropertyAtom, X11_ATOM_ANY, prop, True) and
               (Length(prop.Data) > 0) then
              Result := ReadStrBytes(prop.Data, 0, Length(prop.Data));
          end;
          if Result <> '' then Exit;
          Break;
        end
        else
          win.HandleRawEvent(rawEv);
      end
      else
        FtSleep(2);
    end;
  end;
end;

function FetchClipboardFromX11(): string;
var
  win: TFtX11Window;
  conn: TX11Connection;
  owner: UInt32;
  fetched: string;
begin
  win := GetSelectionRequestorWindow();
  if Assigned(win) and Assigned(win.FConnection) and (win.FWindow <> 0) then
  begin
    conn := win.FConnection;
    owner := X11GetSelectionOwnerSync(conn, atomClipboard);
    if owner <> 0 then
    begin
      if owner = win.FWindow then
        Exit(gClipboardText);

      fetched := FtFetchSelectionFromX11(atomClipboard);
      if fetched <> '' then
      begin
        gClipboardText := fetched;
        Exit(fetched);
      end;
    end
    else
    begin
      owner := X11GetSelectionOwnerSync(conn, X11_ATOM_PRIMARY);
      if (owner <> 0) and (owner <> win.FWindow) then
      begin
        fetched := FtFetchSelectionFromX11(X11_ATOM_PRIMARY);
        if fetched <> '' then
        begin
          gClipboardText := fetched;
          Exit(fetched);
        end;
      end;
    end;
  end;

  Result := gClipboardText;
end;

function FtGetClipboardText(): string;
begin
  Result := Floria.Toolkit.Window.FtGetClipboardText();
end;

procedure TFtX11Window.UpdateCursor();
var
  target: TFtWidget;
  targetCursor: UInt32;
  cType: Int32;
begin
  if (FWindow = 0) or (FConnection = nil) then Exit;

  if Assigned(FPressedWidget) then
    target := FPressedWidget
  else
    target := FHoverWidget;

  targetCursor := 0;
  if Assigned(target) then
  begin
    cType := target.GetCursor();
    case cType of
      FT_CURSOR_IBEAM:     targetCursor := GCursorIBeam;
      FT_CURSOR_SIZE_H:    targetCursor := GCursorSizeH;
      FT_CURSOR_SIZE_V:    targetCursor := GCursorSizeV;
      FT_CURSOR_HAND:      targetCursor := GCursorHand;
      FT_CURSOR_CROSSHAIR: targetCursor := GCursorCrosshair;
      FT_CURSOR_MOVE:      targetCursor := GCursorMove;
    else
      targetCursor := 0;
    end;
  end;

  if targetCursor = FCurrentCursor then Exit;
  FCurrentCursor := targetCursor;

  X11ChangeWindowAttributes(FConnection, FWindow, X11_CW_CURSOR, [targetCursor]);
  FConnection.Flush();
end;

procedure TFtX11Window.ClaimClipboard();
begin
  if Assigned(FConnection) and (FWindow <> 0) and (atomClipboard <> 0) then
  begin
    X11SetSelectionOwner(FConnection, FWindow, atomClipboard, X11_CURRENT_TIME);
    FConnection.Flush();
  end;
end;

function TFtX11Window.FetchClipboardText(): string;
begin
  Result := FetchClipboardFromX11();
end;

function TFtX11Window.FetchPrimarySelectionText(): string;
begin
  Result := FtFetchSelectionFromX11(X11_ATOM_PRIMARY);
end;

procedure TFtX11Window.GrabInput();
begin
  FtGrabMenuInput(Self);
end;

function TFtX11Window.TryGrabPopupInput(): Boolean;
var
  mask: UInt16;
  status: Byte;
begin
  Result := False;
  if (FWindow = 0) or not Assigned(FConnection) then Exit;

  mask := X11_EVENT_MASK_BUTTON_PRESS or
          X11_EVENT_MASK_BUTTON_RELEASE or
          X11_EVENT_MASK_POINTER_MOTION;

  status := X11GrabPointerSync(FConnection, FWindow, True, mask,
    X11_GRAB_MODE_ASYNC, X11_GRAB_MODE_ASYNC, 0, 0, X11_CURRENT_TIME);
  Result := (status = 0);
  if (not Result) and (status <> 3) then
    FPopupGrabPending := False;

  if Result then
  begin
    X11GrabKeyboardSync(FConnection, FWindow, False, X11_CURRENT_TIME,
      X11_GRAB_MODE_ASYNC, X11_GRAB_MODE_ASYNC);
    FConnection.Flush();
  end;
end;

procedure TFtX11Window.GrabPopupInput();
begin
  if TryGrabPopupInput() then
  begin
    FPopupGrabPending := False;
    inherited GrabPopupInput();
  end
  else
    // Not viewable yet. Retried from the map handler below.
    FPopupGrabPending := True;
end;

procedure TFtX11Window.UngrabInput();
begin
  FPopupGrabPending := False;
  FtUngrabMenuInput(Self);
  inherited UngrabInput();
end;

function TFtX11Window.GetNativeHandle(): Pointer;
begin
  Result := Pointer(UInt(FWindow));
end;

procedure TFtX11Window.WidgetDestroyed(AWidget: TFtWidget);
begin
  if GHintTargetWidget = AWidget then
  begin
    FtHideHint();
    GHintTargetWidget := nil;
    GHintHoverStartMs := 0;
  end;
  inherited WidgetDestroyed(AWidget);
  UpdateCursor();
end;

procedure TFtX11Window.HandleEvents();
begin
  FtBackendProcessEvents();
end;

// Encodes a Unicode code point as UTF-8.
function CodePointToUtf8(cp: UInt32): string;
begin
  Result := '';
  if cp > $10FFFF then Exit;
  // Surrogate halves are not characters and must not be encoded.
  if (cp >= $D800) and (cp <= $DFFF) then Exit;

  if cp <= $7F then
    Result := Chr(cp)
  else if cp <= $7FF then
    Result := Chr($C0 or (cp shr 6)) +
              Chr($80 or (cp and $3F))
  else if cp <= $FFFF then
    Result := Chr($E0 or (cp shr 12)) +
              Chr($80 or ((cp shr 6) and $3F)) +
              Chr($80 or (cp and $3F))
  else
    Result := Chr($F0 or (cp shr 18)) +
              Chr($80 or ((cp shr 12) and $3F)) +
              Chr($80 or ((cp shr 6) and $3F)) +
              Chr($80 or (cp and $3F));
end;

// libxkbcommon's keysym-to-UTF-8 conversion, loaded at runtime.
//
// X11 keysyms are NOT Unicode code points. Three different numbering schemes share
// the space, and telling them apart needs the authoritative table:
//
//   0x20..0x7E, 0xA0..0xFF   legacy Latin-1 keysyms (what a German or French
//                            layout still sends for umlauts and accents)
//   0x06A3..0x06FF           legacy Cyrillic  (XK_Cyrillic_shorti = 0x06CA)
//   0x07A1..0x07EA           legacy Greek     (XK_Greek_alpha = 0x07E1)
//   0x08A0..0x0CDF           legacy Hebrew/Arabic/Thai etc.
//   0xFF00..0xFFFF           function keys, which produce NO text at all
//   0x01000000 + cp          Unicode keysym, used for everything outside Latin-1
//
// xkb_keysym_to_utf8() implements that mapping completely, so it is used when
// present. It is loaded with dlopen rather than linked, because a missing
// libxkbcommon must degrade to the hand-written fallback below rather than stop
// libft.so from loading at all.
//
// Note that a modern server still sends LEGACY keysyms for Cyrillic and Greek:
// verified on this host with a Russian layout, where 'q' arrives as 0x06CA
// (XK_Cyrillic_shorti), not as a Unicode keysym. So the legacy ranges are not a
// backwards-compatibility concern - they are what current Xorg and XLibre use.
type
  TXkbKeysymToUtf8 = function(AKeysym: UInt32; ABuffer: PChar;
                              ASize: UInt): Int32; cdecl;
  TXkbKeysymToUpper = function(AKeysym: UInt32): UInt32; cdecl;
  TXkbKeysymToLower = function(AKeysym: UInt32): UInt32; cdecl;

var
  GXkbCommonHandle: TLibHandle = nil;
  GXkbKeysymToUtf8: TXkbKeysymToUtf8 = nil;
  GXkbKeysymToUpper: TXkbKeysymToUpper = nil;
  GXkbKeysymToLower: TXkbKeysymToLower = nil;
  GXkbCommonProbed: Boolean = False;

procedure EnsureXkbCommon();
begin
  if GXkbCommonProbed then Exit;
  GXkbCommonProbed := True;

  GXkbCommonHandle := LoadLibrary('libxkbcommon.so.0');
  if GXkbCommonHandle = nil then
    GXkbCommonHandle := LoadLibrary('libxkbcommon.so');
  if GXkbCommonHandle = nil then Exit;

  GXkbKeysymToUtf8 := TXkbKeysymToUtf8(
    GetProcedureAddress(GXkbCommonHandle, 'xkb_keysym_to_utf8'));
  GXkbKeysymToUpper := TXkbKeysymToUpper(
    GetProcedureAddress(GXkbCommonHandle, 'xkb_keysym_to_upper'));
  GXkbKeysymToLower := TXkbKeysymToLower(
    GetProcedureAddress(GXkbCommonHandle, 'xkb_keysym_to_lower'));
end;

function FtKeysymHasXkbCommon(): Boolean;
begin
  EnsureXkbCommon();
  Result := Assigned(GXkbKeysymToUtf8);
end;

function KeySymToUtf8(sym: UInt32): string;
var
  buf: array[0..15] of Byte;
  n: Int32;
begin
  Result := '';

  // Preferred path: libxkbcommon knows the whole mapping.
  EnsureXkbCommon();
  if Assigned(GXkbKeysymToUtf8) then
  begin
    FillByte(buf, SizeOf(buf), 0);
    n := GXkbKeysymToUtf8(sym, PChar(@buf[0]), SizeOf(buf));
    // Returns the byte count INCLUDING the terminating NUL; 0 means the keysym
    // produces no text (function keys, modifiers); -1 means the buffer was too
    // small, which cannot happen for a single code point in 16 bytes.
    if n > 1 then
    begin
      SetLength(Result, n - 1);
      Move(buf[0], PByte(PChar(Result))^, n - 1);
      // xkbcommon maps BackSpace/Tab/Return/Escape/Delete to their C0 control
      // characters (U+0008, U+0009, U+000D, U+001B, U+007F). Those are not text to
      // insert: widgets handle those keys explicitly, and DEL (0x7F) would slip
      // past the ">= #32" printable filter and be inserted into the string.
      if (Length(Result) = 1) and ((Result[0] < 32) or (Result[0] = 127)) then
        Result := '';
    end;
    Exit;
  end;

  // Fallback when libxkbcommon is unavailable. Covers ASCII, Latin-1 and Unicode
  // keysyms; legacy script keysyms (Cyrillic, Greek, ...) are dropped rather than
  // mis-mapped, because their numeric values are not code points and guessing
  // produces a plausible-but-wrong character.

  // Unicode keysyms: 0x01000000 + code point.
  if (sym >= $01000000) and (sym <= $0110FFFF) then
    Exit(CodePointToUtf8(sym - $01000000));

  // 0xFF00..0xFFFF is X11's function-key block: modifiers (Shift_L 0xFFE1,
  // Control_L 0xFFE3, Alt_L 0xFFE9, Super_L 0xFFEB), the cursor block (Left
  // 0xFF51, Up 0xFF52, ...), Home/End/Insert/Delete, and F1..F35. Every one of
  // those values is also a valid code point in the U+FF00 block, so treating them
  // as characters is what inserted a fullwidth pound sign on Shift and halfwidth
  // katakana on the arrow keys.
  if (sym >= $FF00) and (sym <= $FFFF) then Exit;

  // Latin-1 maps directly: printable ASCII, then the upper half.
  if (sym >= $20) and (sym <= $7E) then
    Result := Chr(sym)
  else if (sym >= $A0) and (sym <= $FF) then
    Result := CodePointToUtf8(sym);
end;

function KeySymToUpper(sym: UInt32): UInt32;
begin
  EnsureXkbCommon();
  if Assigned(GXkbKeysymToUpper) then
    Exit(GXkbKeysymToUpper(sym));

  // Fallback when libxkbcommon is unavailable:
  // ASCII 'a'..'z'
  if (sym >= $61) and (sym <= $7A) then
    Exit(sym - $20);

  // Latin-1 lowercase letters: 0xE0..0xF6, 0xF8..0xFE (0xDF is ß, 0xF7 is ÷)
  if ((sym >= $E0) and (sym <= $F6)) or ((sym >= $F8) and (sym <= $FE)) then
    Exit(sym - $20);

  // Legacy Cyrillic: 0x06C0..0x06DF (lowercase) -> +0x20 to uppercase
  if (sym >= $06C0) and (sym <= $06DF) then
    Exit(sym + $20);

  // Legacy Greek: 0x07E1..0x07FA (alpha..omega lowercase) -> -0x20
  if (sym >= $07E1) and (sym <= $07FA) then
    Exit(sym - $20);

  // Unicode keysyms: 0x01000000 + codepoint
  if (sym >= $01000061) and (sym <= $0100007A) then
    Exit(sym - $20);

  Result := sym;
end;

function KeySymToLower(sym: UInt32): UInt32;
begin
  EnsureXkbCommon();
  if Assigned(GXkbKeysymToLower) then
    Exit(GXkbKeysymToLower(sym));

  // Fallback when libxkbcommon is unavailable:
  // ASCII 'A'..'Z'
  if (sym >= $41) and (sym <= $5A) then
    Exit(sym + $20);

  // Latin-1 uppercase letters: 0xC0..0xD6, 0xD8..0xDE (0xD7 is ×)
  if ((sym >= $C0) and (sym <= $D6)) or ((sym >= $D8) and (sym <= $DE)) then
    Exit(sym + $20);

  // Legacy Cyrillic uppercase: 0x06E0..0x06FF -> -0x20
  if (sym >= $06E0) and (sym <= $06FF) then
    Exit(sym - $20);

  // Legacy Greek uppercase: 0x07C1..0x07DA -> +0x20
  if (sym >= $07C1) and (sym <= $07DA) then
    Exit(sym + $20);

  if (sym >= $01000041) and (sym <= $0100005A) then
    Exit(sym + $20);

  Result := sym;
end;

function TranslateKeySym(AK0, AK1: UInt32; AState: UInt32): UInt32;
var
  hasShift, hasLock, hasCase: Boolean;
  up0, lo0: UInt32;
begin
  if (AK0 = 0) or (AK0 = XK_VoidSymbol) then
    Exit(0);

  hasShift := (AState and 1) <> 0;
  hasLock := (AState and 2) <> 0;

  up0 := KeySymToUpper(AK0);
  lo0 := KeySymToLower(AK0);
  hasCase := (up0 <> lo0);

  if not hasCase and (AK1 <> 0) and (AK1 <> XK_VoidSymbol) then
    hasCase := (KeySymToUpper(AK1) <> KeySymToLower(AK1));

  if hasCase then
  begin
    // For alphabetic keys, Shift and CapsLock invert each other:
    // None: lowercase
    // Shift: uppercase
    // CapsLock: uppercase
    // Shift + CapsLock: lowercase
    if hasShift xor hasLock then
    begin
      if (AK1 <> 0) and (AK1 <> XK_VoidSymbol) and (KeySymToUpper(AK1) = AK1) then
        Result := AK1
      else
        Result := up0;
    end
    else
    begin
      Result := lo0;
    end;
  end
  else
  begin
    // For non-alphabetic keys, CapsLock has no effect:
    // None: unshifted (AK0)
    // Shift: shifted (AK1)
    // CapsLock: unshifted (AK0)
    // Shift + CapsLock: shifted (AK1)
    if hasShift then
    begin
      if (AK1 <> 0) and (AK1 <> XK_VoidSymbol) then
        Result := AK1
      else
        Result := AK0;
    end
    else
      Result := AK0;
  end;
end;

function LookupKeySym(AKeycode: Byte; AState: UInt32): UInt32;
var
  baseCol: Int32;
  k0, k1: UInt32;
begin
  if not Assigned(GKeySymbols) then
    Exit(0);

  baseCol := 0;
  if (AState and $80) <> 0 then
  begin
    k0 := GKeySymbols.GetKeysym(AKeycode, 2);
    if (k0 <> 0) and (k0 <> XK_VoidSymbol) then
      baseCol := 2;
  end;

  k0 := GKeySymbols.GetKeysym(AKeycode, baseCol);
  k1 := GKeySymbols.GetKeysym(AKeycode, baseCol + 1);

  Result := TranslateKeySym(k0, k1, AState);
end;

function XdndActionToAtom(AAction: Int32): UInt32;
begin
  case AAction of
    FT_DROP_ACTION_COPY: Result := atomXdndActionCopy;
    FT_DROP_ACTION_MOVE: Result := atomXdndActionMove;
    FT_DROP_ACTION_LINK: Result := atomXdndActionLink;
    FT_DROP_ACTION_ASK:  Result := atomXdndActionAsk;
    FT_DROP_ACTION_PRIVATE: Result := atomXdndActionPrivate;
  else
    Result := 0;
  end;
end;

function AtomToXdndAction(AAtom: UInt32): Int32;
begin
  if (AAtom = 0) then
    Result := FT_DROP_ACTION_NONE
  else if AAtom = atomXdndActionCopy then
    Result := FT_DROP_ACTION_COPY
  else if AAtom = atomXdndActionMove then
    Result := FT_DROP_ACTION_MOVE
  else if AAtom = atomXdndActionLink then
    Result := FT_DROP_ACTION_LINK
  else if AAtom = atomXdndActionAsk then
    Result := FT_DROP_ACTION_ASK
  else if AAtom = atomXdndActionPrivate then
    Result := FT_DROP_ACTION_PRIVATE
  else
    Result := FT_DROP_ACTION_COPY;
end;

function GetAtomNameStr(AConn: TX11Connection; AAtom: UInt32): string;
begin
  Result := X11GetAtomNameSync(AConn, AAtom);
end;

procedure SendXdndClientMessage(AConn: TX11Connection; ADestWin, AMsgType: UInt32;
                                d0, d1, d2, d3, d4: UInt32);
begin
  if (AConn = nil) or (ADestWin = 0) or (AMsgType = 0) then Exit;
  X11SendClientMessage32(AConn, ADestWin, ADestWin, AMsgType, 0, 32, d0, d1, d2, d3, d4);
  AConn.Flush();
end;

function QueryXdndAwareVersion(AConn: TX11Connection; AWin: UInt32): Int32;
var
  prop: TX11PropertyData;
begin
  Result := 0;
  if (AConn = nil) or (AWin = 0) or (atomXdndAware = 0) then Exit;
  if X11GetPropertySync(AConn, AWin, atomXdndAware, X11_ATOM_ANY, prop, False) and
     (Length(prop.Data) >= 4) then
    Result := ReadI32LE(prop.Data, 0);
end;

function FindXdndAwareInSubtree(AConn: TX11Connection; AWin: UInt32;
                                ALocX, ALocY: Int32; out HitOccludingNonAware: Boolean): UInt32;
var
  tree: TX11QueryTreeResult;
  attr: TX11WindowAttributes;
  geom: TX11Geometry;
  i: Int32;
  childWin, subRes: UInt32;
  cx, cy, cw, ch: Int32;
  childOccluding: Boolean;
begin
  Result := 0;
  HitOccludingNonAware := False;
  if (AConn = nil) or (AWin = 0) then Exit;

  if not X11QueryTreeSync(AConn, AWin, tree) then Exit;
  for i := High(tree.Children) downto 0 do
  begin
    childWin := tree.Children[i];
    if (not X11GetWindowAttributesSync(AConn, childWin, attr)) or
       (attr.MapState <> X11_MAP_STATE_VIEWABLE) then
      Continue;

    if not X11GetGeometrySync(AConn, childWin, geom) then
      Continue;
    cx := geom.X;
    cy := geom.Y;
    cw := geom.Width;
    ch := geom.Height;

    if (ALocX >= cx) and (ALocX < cx + cw) and (ALocY >= cy) and (ALocY < cy + ch) then
    begin
      childOccluding := False;
      subRes := FindXdndAwareInSubtree(AConn, childWin, ALocX - cx, ALocY - cy, childOccluding);
      if subRes <> 0 then
        Exit(subRes);
      if QueryXdndAwareVersion(AConn, childWin) > 0 then
        Exit(childWin);
      HitOccludingNonAware := True;
      Exit(0);
    end;
  end;
end;

function FindXdndTargetWindowAt(AConn: TX11Connection; ARootWin: UInt32;
                                ARootX, ARootY: Int32): UInt32;
var
  occl: Boolean;
begin
  occl := False;
  Result := FindXdndAwareInSubtree(AConn, ARootWin, ARootX, ARootY, occl);
end;

function ReadXdndTypeList(AConn: TX11Connection; ASrcWin: UInt32): string;
var
  prop: TX11PropertyData;
  count, i: Int32;
  mime: string;
begin
  Result := '';
  if (AConn = nil) or (ASrcWin = 0) or (atomXdndTypeList = 0) then Exit;
  if X11GetPropertySync(AConn, ASrcWin, atomXdndTypeList, X11_ATOM_ATOM, prop, False) then
  begin
    count := Length(prop.Data) div 4;
    for i := 0 to count - 1 do
    begin
      mime := GetAtomNameStr(AConn, ReadU32LE(prop.Data, i * 4));
      if mime <> '' then
        Result := Result + mime + #10;
    end;
  end;
end;

function RootToWindowCoords(AConn: TX11Connection; ADstWin: UInt32;
                            ARootX, ARootY: Int32; out ALocX, ALocY: Int32): Boolean;
var
  dx, dy: Int16;
  child: UInt32;
begin
  ALocX := 0;
  ALocY := 0;
  Result := False;
  if (AConn = nil) or (not GHasScreen) or (ADstWin = 0) then Exit;
  if X11TranslateCoordinatesSync(AConn, GScreenRoot, ADstWin, Int16(ARootX), Int16(ARootY), dx, dy, child) then
  begin
    ALocX := dx;
    ALocY := dy;
    Result := True;
  end;
end;

procedure TFtX11Window.HandleXdndClientMessage(const ev: TX11Event);
var
  d0, d1, d2, d4: UInt32;
  msgType: UInt32;
  mime: string;
  i: Int32;
  aAtom: UInt32;
  rootX, rootY, locX, locY: Int32;
  prefAction, resAction: Int32;
  targetAtom: UInt32;
  qp: TX11PointerQuery;
  curState: UInt32;
  statusFlags: UInt32;
begin
  msgType := ev.MessageType;
  d0 := ev.Data32[0];
  d1 := ev.Data32[1];
  d2 := ev.Data32[2];
  d4 := ev.Data32[4];

  if (atomXdndEnter <> 0) and (msgType = atomXdndEnter) then
  begin
    FXdndSourceWin := d0;
    FXdndVersion := Byte((d1 shr 24) and $FF);
    FXdndMimeList := '';
    if (d1 and 1) <> 0 then
      FXdndMimeList := ReadXdndTypeList(FConnection, FXdndSourceWin)
    else
    begin
      for i := 0 to 2 do
      begin
        aAtom := ev.Data32[2 + i];
        if aAtom <> 0 then
        begin
          mime := GetAtomNameStr(FConnection, aAtom);
          if mime <> '' then
            FXdndMimeList := FXdndMimeList + mime + #10;
        end;
      end;
    end;
    FXdndLastAction := FT_DROP_ACTION_NONE;
    if Assigned(FOnDropEnter) then
      FXdndLastAction := Ord(DoDropEnter(0, 0, FXdndMimeList,
                                         FT_DND_ALLOW_COPY or FT_DND_ALLOW_MOVE or FT_DND_ALLOW_LINK));
  end
  else if (atomXdndPosition <> 0) and (msgType = atomXdndPosition) then
  begin
    FXdndSourceWin := d0;
    rootX := Int16((d2 shr 16) and $FFFF);
    rootY := Int16(d2 and $FFFF);
    if not RootToWindowCoords(FConnection, FWindow, rootX, rootY, locX, locY) then
    begin
      locX := rootX - X;
      locY := rootY - Y;
    end;
    FXdndLastX := locX;
    FXdndLastY := locY;

    curState := GCurrentKeyboardModifiers;
    if GHasScreen and X11QueryPointerSync(FConnection, GScreenRoot, qp) then
    begin
      curState := qp.Mask;
      GCurrentKeyboardModifiers := curState;
    end;

    prefAction := AtomToXdndAction(d4);
    resAction := FT_DROP_ACTION_NONE;
    if Assigned(FOnDropOver) then
      resAction := Ord(DoDropOver(locX, locY, curState, TFtDropAction(prefAction)))
    else if FtXdndHasUriMime(FXdndMimeList) or FtXdndHasTextMime(FXdndMimeList) then
      resAction := FtXdndResolveActionFromModifiers(curState, prefAction, FT_DND_ALLOW_COPY or FT_DND_ALLOW_MOVE);

    FXdndLastAction := resAction;
    if resAction <> FT_DROP_ACTION_NONE then
      statusFlags := 1 or 2
    else
      statusFlags := 2;

    SendXdndClientMessage(FConnection, FXdndSourceWin, atomXdndStatus,
                          FWindow, statusFlags, 0, 0,
                          UInt32(XdndActionToAtom(resAction)));
  end
  else if (atomXdndLeave <> 0) and (msgType = atomXdndLeave) then
  begin
    FXdndSourceWin := 0;
    FXdndMimeList := '';
    FXdndLastAction := FT_DROP_ACTION_NONE;
    DoDropLeave();
  end
  else if (atomXdndDrop <> 0) and (msgType = atomXdndDrop) then
  begin
    FXdndSourceWin := d0;
    if (FXdndLastAction = FT_DROP_ACTION_NONE) then
    begin
      SendXdndClientMessage(FConnection, FXdndSourceWin, atomXdndFinished,
                            FWindow, 0, 0, 0, 0);
      DoDropLeave();
      FXdndSourceWin := 0;
      Exit;
    end;

    curState := GCurrentKeyboardModifiers;
    if GHasScreen and X11QueryPointerSync(FConnection, GScreenRoot, qp) then
    begin
      curState := qp.Mask;
      GCurrentKeyboardModifiers := curState;
    end;

    targetAtom := 0;
    mime := '';
    if FtXdndHasUriMime(FXdndMimeList) and (atomUriList <> 0) then
    begin
      targetAtom := atomUriList;
      mime := 'text/uri-list';
    end
    else if (atomUTF8String <> 0) and FtXdndHasTextMime(FXdndMimeList) then
    begin
      targetAtom := atomUTF8String;
      mime := 'text/plain;charset=utf-8';
    end
    else if (atomTextPlain <> 0) and FtXdndHasTextMime(FXdndMimeList) then
    begin
      targetAtom := atomTextPlain;
      mime := 'text/plain';
    end
    else if atomUriList <> 0 then
    begin
      targetAtom := atomUriList;
      mime := 'text/uri-list';
    end;

    FXdndDropPending := True;
    FXdndDropAction := FXdndLastAction;
    FXdndDropX := FXdndLastX;
    FXdndDropY := FXdndLastY;
    FXdndDropState := curState;
    FXdndDropMime := mime;
    FXdndDropTargetAtom := targetAtom;

    X11DeleteProperty(FConnection, FWindow, atomXdndSelection);
    if d2 = 0 then
      d2 := X11_CURRENT_TIME;
    X11ConvertSelection(FConnection, FWindow, atomXdndSelection, targetAtom, atomXdndSelection, d2);
    FConnection.Flush();
  end
  else if (atomXdndStatus <> 0) and (msgType = atomXdndStatus) then
  begin
    if gXdndSrcActive and (d0 = gXdndSrcTargetWin) then
    begin
      gXdndSrcAccepted := (d1 and 1) <> 0;
      gXdndSrcAcceptedAction := AtomToXdndAction(d4);
    end;
  end
  else if (atomXdndFinished <> 0) and (msgType = atomXdndFinished) then
  begin
    gXdndSrcFinished := True;
    gXdndSrcFinishedSuccess := (d1 and 1) <> 0;
    gXdndSrcFinishedAction := AtomToXdndAction(d2);
  end;
end;

procedure TFtX11Window.HandleXdndSelectionRequest(const req: TX11Event);
var
  targets: array[0..4] of UInt32;
  sendText: string;
  outProp: UInt32;
begin
  outProp := 0;

  if (req.Target = atomTargets) and (atomTargets <> 0) then
  begin
    targets[0] := atomTargets;
    targets[1] := atomUriList;
    targets[2] := atomTextPlainUtf8;
    targets[3] := atomUTF8String;
    targets[4] := atomTextPlain;
    X11ChangeProperty(FConnection, req.Requestor, req.PropertyAtom, X11_ATOM_ATOM, 32, @targets[0], 5);
    outProp := req.PropertyAtom;
  end
  else if ((atomUriList <> 0) and (req.Target = atomUriList)) or
          ((atomUTF8String <> 0) and (req.Target = atomUTF8String)) or
          ((atomTextPlain <> 0) and (req.Target = atomTextPlain)) or
          ((atomTextPlainUtf8 <> 0) and (req.Target = atomTextPlainUtf8)) or
          (req.Target = X11_ATOM_STRING) then
  begin
    if (atomUriList <> 0) and (req.Target = atomUriList) then
      sendText := gXdndSrcUris
    else
      sendText := gXdndSrcText;

    if Length(sendText) > 0 then
      X11ChangeProperty(FConnection, req.Requestor, req.PropertyAtom, req.Target, 8,
        PByte(PChar(sendText)), UInt32(Length(sendText)))
    else
      X11ChangeProperty(FConnection, req.Requestor, req.PropertyAtom, req.Target, 8, nil, 0);
    outProp := req.PropertyAtom;
  end;

  X11SendSelectionNotify(FConnection, req.Requestor, req.Selection, req.Target, outProp, req.Time);
  FConnection.Flush();
end;

procedure TFtX11Window.HandleXdndSelectionNotify(const sn: TX11Event);
var
  prop: TX11PropertyData;
  payload: string;
  acceptedRes: Int32;
  srcWin: UInt32;
  dropAct: Int32;
begin
  if (not FXdndDropPending) or (sn.Selection <> atomXdndSelection) then Exit;
  FXdndDropPending := False;
  srcWin := FXdndSourceWin;
  dropAct := FXdndDropAction;
  FXdndSourceWin := 0;

  payload := '';
  if sn.PropertyAtom <> 0 then
  begin
    if X11GetPropertySync(FConnection, FWindow, sn.PropertyAtom, X11_ATOM_ANY, prop, True) and
       (Length(prop.Data) > 0) then
      payload := ReadStrBytes(prop.Data, 0, Length(prop.Data));
  end;

  acceptedRes := 0;
  if Assigned(FOnDropData) and (payload <> '') then
  begin
    if DoDropData(FXdndDropX, FXdndDropY, TFtDropAction(dropAct),
                  FXdndDropState, FXdndDropMime, payload) then
      acceptedRes := 1;
  end;

  DoDropLeave();

  if srcWin <> 0 then
  begin
    if acceptedRes <> 0 then
      SendXdndClientMessage(FConnection, srcWin, atomXdndFinished,
                            FWindow, 1, UInt32(XdndActionToAtom(dropAct)), 0, 0)
    else
      SendXdndClientMessage(FConnection, srcWin, atomXdndFinished,
                            FWindow, 0, 0, 0, 0);
  end;
end;

function TFtX11Window.BeginDragUris(const AUris: string; AAllowedActions: Int32): Int32;
var
  mask: UInt16;
  qp: TX11PointerQuery;
  paths: TXdndStringArray;
  plainBuf: string;
  i: Int32;
  lastRootX, lastRootY: Int32;
  lastMods: UInt32;
  curAction, sentAction: Int32;
  targetWin: UInt32;
  waitStart: UInt64;
  dragCursor: UInt32;
begin
  Result := FT_DROP_ACTION_NONE;
  if (FConnection = nil) or (FWindow = 0) or (not GHasScreen) or (AUris = '') then Exit;
  if gXdndSrcActive then Exit;

  paths := FtXdndParseUriList(AUris);
  plainBuf := '';
  for i := 0 to High(paths) do
  begin
    if i > 0 then plainBuf := plainBuf + #10;
    plainBuf := plainBuf + paths[i];
  end;
  if plainBuf = '' then
    plainBuf := AUris;

  gXdndSrcActive := True;
  gXdndSrcWindow := FWindow;
  gXdndSrcUris := AUris;
  gXdndSrcText := plainBuf;
  gXdndSrcAllowedActions := AAllowedActions;
  gXdndSrcTargetWin := 0;
  gXdndSrcAccepted := False;
  gXdndSrcAcceptedAction := FT_DROP_ACTION_NONE;
  gXdndSrcFinished := False;
  gXdndSrcFinishedSuccess := False;
  gXdndSrcFinishedAction := FT_DROP_ACTION_NONE;
  gXdndSrcReleased := False;
  gXdndSrcCancelled := False;

  X11SetSelectionOwner(FConnection, FWindow, atomXdndSelection, X11_CURRENT_TIME);

  dragCursor := GCursorMove;
  if dragCursor = 0 then dragCursor := GCursorHand;
  mask := X11_EVENT_MASK_BUTTON_RELEASE or X11_EVENT_MASK_POINTER_MOTION;
  X11GrabPointerSync(FConnection, FWindow, False, mask,
    X11_GRAB_MODE_ASYNC, X11_GRAB_MODE_ASYNC, 0, dragCursor, X11_CURRENT_TIME);
  FConnection.Flush();

  lastRootX := -99999;
  lastRootY := -99999;
  lastMods := UInt32(-1);
  sentAction := FT_DROP_ACTION_NONE;
  gXdndCurRootX := 0;
  gXdndCurRootY := 0;

  if X11QueryPointerSync(FConnection, GScreenRoot, qp) then
  begin
    gXdndCurRootX := qp.RootX;
    gXdndCurRootY := qp.RootY;
    GCurrentKeyboardModifiers := qp.Mask;
  end;

  try
    while (not gXdndSrcReleased) and (not gXdndSrcCancelled) and GRunning do
    begin
      FtBackendProcessEvents();

      if X11QueryPointerSync(FConnection, GScreenRoot, qp) then
      begin
        gXdndCurRootX := qp.RootX;
        gXdndCurRootY := qp.RootY;
        GCurrentKeyboardModifiers := qp.Mask;
      end;

      curAction := FtXdndResolveActionFromModifiers(GCurrentKeyboardModifiers,
                                                    FT_DROP_ACTION_COPY, AAllowedActions);

      if (gXdndCurRootX <> lastRootX) or (gXdndCurRootY <> lastRootY) or
         (GCurrentKeyboardModifiers <> lastMods) or (curAction <> sentAction) then
      begin
        lastRootX := gXdndCurRootX;
        lastRootY := gXdndCurRootY;
        lastMods := GCurrentKeyboardModifiers;
        sentAction := curAction;

        targetWin := FindXdndTargetWindowAt(FConnection, GScreenRoot, lastRootX, lastRootY);
        if targetWin <> gXdndSrcTargetWin then
        begin
          if gXdndSrcTargetWin <> 0 then
            SendXdndClientMessage(FConnection, gXdndSrcTargetWin, atomXdndLeave,
                                  FWindow, 0, 0, 0, 0);
          gXdndSrcTargetWin := targetWin;
          gXdndSrcAccepted := False;
          gXdndSrcAcceptedAction := FT_DROP_ACTION_NONE;
          if gXdndSrcTargetWin <> 0 then
            SendXdndClientMessage(FConnection, gXdndSrcTargetWin, atomXdndEnter,
                                  FWindow, (5 shl 24),
                                  atomUriList, atomUTF8String, atomTextPlain);
        end;

        if gXdndSrcTargetWin <> 0 then
          SendXdndClientMessage(FConnection, gXdndSrcTargetWin, atomXdndPosition,
                                FWindow, 0,
                                (UInt32(UInt16(Int16(lastRootX))) shl 16) or UInt32(UInt16(Int16(lastRootY))),
                                X11_CURRENT_TIME, UInt32(XdndActionToAtom(curAction)));
      end;

      FtSleep(6);
    end;

    X11UngrabPointer(FConnection, X11_CURRENT_TIME);
    FConnection.Flush();
    FPressedWidget := nil;

    if (not gXdndSrcCancelled) and gXdndSrcAccepted and (gXdndSrcTargetWin <> 0) then
    begin
      SendXdndClientMessage(FConnection, gXdndSrcTargetWin, atomXdndDrop,
                            FWindow, 0, X11_CURRENT_TIME, 0, 0);
      waitStart := GetTickCount64();
      while (not gXdndSrcFinished) and (GetTickCount64() - waitStart < 1500) do
      begin
        FtBackendProcessEvents();
        if gXdndSrcFinished then Break;
        FtSleep(4);
      end;
      if gXdndSrcFinished and gXdndSrcFinishedSuccess then
      begin
        if gXdndSrcFinishedAction <> FT_DROP_ACTION_NONE then
          Result := gXdndSrcFinishedAction
        else
          Result := gXdndSrcAcceptedAction;
      end;
    end
    else if gXdndSrcTargetWin <> 0 then
      SendXdndClientMessage(FConnection, gXdndSrcTargetWin, atomXdndLeave,
                            FWindow, 0, 0, 0, 0);
  finally
    X11UngrabPointer(FConnection, X11_CURRENT_TIME);
    FConnection.Flush();
    gXdndSrcActive := False;
    gXdndSrcWindow := 0;
    gXdndSrcTargetWin := 0;
    gXdndSrcUris := '';
    gXdndSrcText := '';
  end;
end;

procedure TFtX11Window.HandleGenericEvent(Event: PX11GenericEvent);
var
  raw: TX11Bytes;
begin
  if Event = nil then Exit;
  SetLength(raw, 32);
  Move(Event^, raw[0], 32);
  HandleRawEvent(raw);
end;

procedure TFtX11Window.HandleRawEvent(const ARaw: TX11Bytes);
var
  ev: TX11Event;
  evType: Byte;
  Target: TFtWidget;
  walkW: TFtWidget;
  focusTarget: TFtWidget;
  ctxWidget: TFtWidget;
  keysym: UInt32;
  strUtf8: string;
  navPop: TFtContextMenu;
  menuChild: TFtContextMenu;
  clickedIdx: Int32;
  wasSameItem: Boolean;
  wasOtherWin: Boolean;
  targets: array[0..4] of UInt32;
  sendText: string;
  outProp: UInt32;
begin
  if Length(ARaw) < 32 then Exit;
  ev := X11DecodeEvent(GShmInfo, ARaw);
  evType := ev.RawType;

  case evType of
    X11_EV_EXPOSE:
      InvalidateRect(ev.X, ev.Y, ev.Width, ev.Height);

    X11_EV_CONFIGURE_NOTIFY:
    begin
      FPendingResizeW := ev.Width;
      FPendingResizeH := ev.Height;
      FHasPendingResize := True;
      X := ev.X;
      Y := ev.Y;
      FLastConfigureTime := GetTickCount64();
    end;

    X11_EV_MAP_NOTIFY:
    begin
      if FExtendedClientArea then
        QueryControlsInset();
      if FWindowType = ftwtDesktop then
        X11ConfigureWindow(FConnection, FWindow, X11_CONFIG_STACK_MODE, [X11_STACK_BELOW])
      else if FIsModal or (FWindowType in [ftwtDialog, ftwtPopupMenu, ftwtDropdownMenu, ftwtUtility]) then
        BringToFront();

      if FPopupGrabPending then
      begin
        if TryGrabPopupInput() then
        begin
          FPopupGrabPending := False;
          inherited GrabPopupInput();
        end;
      end;
    end;

    X11_EV_MOTION_NOTIFY:
    begin
      GCurrentKeyboardModifiers := ev.State;
      if gXdndSrcActive then
      begin
        gXdndCurRootX := ev.RootX;
        gXdndCurRootY := ev.RootY;
        Exit;
      end;
      if PopupMenuChildOf(Self) <> nil then
        PopupMenuChildOf(Self).MouseMove(ev.X, ev.Y)
      else if Assigned(GGrabbedPopup) and Assigned(FMainMenu) and
              (TFtMainMenu(FMainMenu).ActiveIndex >= 0) and
              (FMainMenu.HitTest(ev.X, ev.Y) <> nil) then
      begin
        FMainMenu.MouseMove(ev.X, ev.Y);
      end
      else if Assigned(FPressedWidget) then
      begin
        FPressedWidget.MouseMove(ev.X, ev.Y);
        UpdateCursor();
      end
      else
      begin
        Target := HitTest(ev.X, ev.Y);
        if Target = Self then Target := nil;

        if Target <> FHoverWidget then
        begin
          if Assigned(FHoverWidget) then FHoverWidget.MouseLeave();
          FHoverWidget := Target;
          if Assigned(FHoverWidget) then FHoverWidget.MouseEnter();
          UpdateCursor();
        end;
        if Assigned(Target) then
        begin
          walkW := Target;
          while Assigned(walkW) do
          begin
            walkW.NotifyPointerActivity();
            walkW := walkW.Parent;
          end;
          Target.MouseMove(ev.X, ev.Y);
          UpdateCursor();
        end
        else
        begin
          Self.NotifyPointerActivity();
          Self.MouseMove(ev.X, ev.Y);
          UpdateCursor();
        end;
        HandleHintMotion(Self, Target, ev.RootX, ev.RootY);
      end;
    end;

    X11_EV_LEAVE_NOTIFY:
    begin
      FtHideHint();
      GHintTargetWidget := nil;
      GHintHoverStartMs := 0;
      if Assigned(FHoverWidget) then
      begin
        FHoverWidget.MouseLeave();
        FHoverWidget := nil;
        UpdateCursor();
      end;
    end;

    X11_EV_BUTTON_PRESS:
    begin
      FtHideHint();
      GHintHoverStartMs := 0;
      GCurrentKeyboardModifiers := ev.State;
      if Assigned(GGrabbedPopupWindow()) and
         ((Self <> GGrabbedPopupWindow()) or
          (ev.X < 0) or (ev.X >= Width) or
          (ev.Y < 0) or (ev.Y >= Height)) then
      begin
        wasOtherWin := (Self <> GGrabbedPopupWindow());
        DismissGrabbedPopup();
        if wasOtherWin then
        begin
          Target := HitTest(ev.X, ev.Y);
          if Target = Self then Target := nil;
          focusTarget := FindFocusableWidget(Target);
          if Assigned(focusTarget) then SetFocusedWidget(focusTarget);
          if Assigned(Target) then
          begin
            FPressedWidget := Target;
            Target.MouseDown(ev.X, ev.Y, ev.Detail);
          end;
        end;
      end
      else if PopupMenuChildOf(Self) <> nil then
      begin
        menuChild := PopupMenuChildOf(Self);
        if (ev.X < 0) or (ev.X >= Width) or (ev.Y < 0) or (ev.Y >= Height) then
          DismissGrabbedPopup()
        else
        begin
          FPressedWidget := menuChild;
          menuChild.MouseDown(ev.X, ev.Y, ev.Detail);
        end;
      end
      else if Assigned(GGrabbedPopup) then
      begin
        if Assigned(FMainMenu) and (FMainMenu.HitTest(ev.X, ev.Y) <> nil) then
        begin
          clickedIdx := TFtMainMenu(FMainMenu).ItemAt(ev.X, ev.Y);
          wasSameItem := (TFtMainMenu(FMainMenu).ActiveIndex >= 0) and (clickedIdx = TFtMainMenu(FMainMenu).ActiveIndex);

          TFtContextMenu(GGrabbedPopup).DismissAll();

          if (ev.Detail = 1) and (clickedIdx >= 0) and not wasSameItem then
          begin
            FPressedWidget := FMainMenu;
            FMainMenu.MouseDown(ev.X, ev.Y, ev.Detail);
          end;
        end
        else
        begin
          TFtContextMenu(GGrabbedPopup).DismissAll();
          if ev.Detail = 3 then
          begin
            Target := HitTest(ev.X, ev.Y);
            if Target = Self then Target := nil;
            focusTarget := FindFocusableWidget(Target);
            if Assigned(focusTarget) then SetFocusedWidget(focusTarget);
            if Assigned(Target) then Target.MouseDown(ev.X, ev.Y, ev.Detail);

            ctxWidget := Target;
            while Assigned(ctxWidget) and (ctxWidget.ContextMenu = nil) do
              ctxWidget := ctxWidget.Parent;

            if Assigned(ctxWidget) and Assigned(ctxWidget.ContextMenu) then
              TFtContextMenu(ctxWidget.ContextMenu).Popup(ev.RootX, ev.RootY)
            else if Assigned(FContextMenu) then
              TFtContextMenu(FContextMenu).Popup(ev.RootX, ev.RootY);
          end;
        end;
      end
      else if ev.Detail = 3 then
      begin
        Target := HitTest(ev.X, ev.Y);
        if Target = Self then Target := nil;
        focusTarget := FindFocusableWidget(Target);
        if Assigned(focusTarget) then SetFocusedWidget(focusTarget);
        if Assigned(Target) then Target.MouseDown(ev.X, ev.Y, ev.Detail);

        ctxWidget := Target;
        while Assigned(ctxWidget) and (ctxWidget.ContextMenu = nil) do
          ctxWidget := ctxWidget.Parent;

        if Assigned(ctxWidget) and Assigned(ctxWidget.ContextMenu) then
          TFtContextMenu(ctxWidget.ContextMenu).Popup(ev.RootX, ev.RootY)
        else if Assigned(FContextMenu) then
          TFtContextMenu(FContextMenu).Popup(ev.RootX, ev.RootY);
      end
      else
      begin
        Target := HitTest(ev.X, ev.Y);
        if Target = Self then Target := nil;
        if not (ev.Detail in [4, 5, 6, 7]) then
        begin
          if (FWindowType in [ftwtNormal, ftwtDialog]) and (FConnection <> nil) then
            X11SetInputFocus(FConnection, FWindow, X11_INPUT_FOCUS_PTR_ROOT, ev.Time);

          focusTarget := FindFocusableWidget(Target);
          if not Assigned(focusTarget) then
          begin
            if Assigned(gOnPrimarySelectionLost) then
              gOnPrimarySelectionLost();
            FtClearPrimarySelection();
            SetFocusedWidget(nil);
          end
          else
            SetFocusedWidget(focusTarget);

          FPressedWidget := Target;
        end;
        UpdateCursor();
        if Assigned(Target) then
          Target.MouseDown(ev.X, ev.Y, ev.Detail)
        else
          Self.MouseDown(ev.X, ev.Y, ev.Detail);
      end;
    end;

    X11_EV_BUTTON_RELEASE:
    begin
      GCurrentKeyboardModifiers := ev.State;
      if gXdndSrcActive then
      begin
        if (ev.Detail = 1) or (ev.Detail = 2) then
          gXdndSrcReleased := True;
        Exit;
      end;
      if PopupMenuChildOf(Self) <> nil then
      begin
        menuChild := PopupMenuChildOf(Self);
        menuChild.MouseUp(ev.X, ev.Y, ev.Detail);
        menuChild.Click();
        FPressedWidget := nil;
        UpdateCursor();
      end
      else
      begin
        Target := HitTest(ev.X, ev.Y);
        if Target = Self then Target := nil;
        if Assigned(FPressedWidget) then
        begin
          FPressedWidget.MouseUp(ev.X, ev.Y, ev.Detail);
          if Target = FPressedWidget then FPressedWidget.Click();
          FPressedWidget := nil;
          UpdateCursor();
        end
        else if Assigned(Target) then
          Target.MouseUp(ev.X, ev.Y, ev.Detail)
        else
          Self.MouseUp(ev.X, ev.Y, ev.Detail);
      end;
    end;

    X11_EV_KEY_PRESS:
    begin
      FtHideHint();
      GHintHoverStartMs := 0;
      GCurrentKeyboardModifiers := ev.State;
      keysym := LookupKeySym(ev.Detail, ev.State);
      if gXdndSrcActive then
      begin
        if keysym = XK_Escape then gXdndSrcCancelled := True;
        Exit;
      end;
      strUtf8 := KeySymToUtf8(keysym);

      if Assigned(GGrabbedPopup) and TFtContextMenu(GGrabbedPopup).IsOpen then
      begin
        navPop := TFtContextMenu(GGrabbedPopup);
        while Assigned(navPop.ActiveSubMenu) and navPop.ActiveSubMenu.IsOpen do
          navPop := navPop.ActiveSubMenu;

        case keysym of
          XK_Escape: TFtContextMenu(GGrabbedPopup).DismissAll();
          XK_Down:   navPop.SelectNext();
          XK_Up:     navPop.SelectPrev();
          XK_Right:
            if (navPop.HoverIndex >= 0) and (navPop.HoverIndex < navPop.Items.Count) and
               TFtMenuItem(navPop.Items[navPop.HoverIndex]).HasSubMenu() then
              navPop.ActivateSelected()
            else if Assigned(TFtContextMenu(GGrabbedPopup).ParentMainMenu) then
              TFtMainMenu(TFtContextMenu(GGrabbedPopup).ParentMainMenu).OpenNextMenu(True);
          XK_Left:
            if Assigned(navPop.ParentPopupMenu) then
            begin
              navPop.Close();
              if Assigned(navPop.ParentPopupMenu) then
                navPop.ParentPopupMenu.Invalidate();
            end
            else if Assigned(navPop.ParentMainMenu) then
              TFtMainMenu(navPop.ParentMainMenu).OpenPrevMenu(True);
          XK_Return, XK_KP_Enter:
            navPop.ActivateSelected();
        end;
      end
      else if Assigned(GGrabbedPopupWindow()) and (Self <> GGrabbedPopupWindow()) and
              (GGrabbedPopupWindow() is TFtX11Window) then
        TFtX11Window(GGrabbedPopupWindow()).HandleRawEvent(ARaw)
      else if (keysym = XK_Escape) and Assigned(GGrabbedPopupWindow()) then
        DismissGrabbedPopup()
      else if ((keysym = XK_Tab) or (keysym = XK_ISO_Left_Tab)) and
              ((ev.State and FT_KEY_MOD_CONTROL) = 0) and
              ((ev.State and FT_KEY_MOD_ALT) = 0) then
      begin
        if Assigned(FFocusedWidget) and FFocusedWidget.AcceptsTab then
          FFocusedWidget.KeyDown(keysym, ev.State, strUtf8)
        else
          FocusNext((keysym = XK_ISO_Left_Tab) or ((ev.State and 1) <> 0));
      end
      else if (keysym = XK_Escape) and (FWindowType = ftwtDialog) and FIsModal then
        Close()
      else
      begin
        if Assigned(FFocusedWidget) then
          FFocusedWidget.KeyDown(keysym, ev.State, strUtf8);
        Self.KeyDown(keysym, ev.State, strUtf8);
      end;
    end;

    X11_EV_KEY_RELEASE:
    begin
      GCurrentKeyboardModifiers := ev.State;
      if Assigned(GGrabbedPopup) and TFtContextMenu(GGrabbedPopup).IsOpen then
        Exit;
      if Assigned(GGrabbedPopupWindow()) and (Self <> GGrabbedPopupWindow()) and
         (GGrabbedPopupWindow() is TFtX11Window) then
      begin
        TFtX11Window(GGrabbedPopupWindow()).HandleRawEvent(ARaw);
        Exit;
      end;
      keysym := LookupKeySym(ev.Detail, ev.State);
      if Assigned(FFocusedWidget) then
        FFocusedWidget.KeyUp(keysym, ev.State);
      Self.KeyUp(keysym, ev.State);
    end;

    X11_EV_SELECTION_REQUEST:
    begin
      if (atomXdndSelection <> 0) and (ev.Selection = atomXdndSelection) then
      begin
        HandleXdndSelectionRequest(ev);
        Exit;
      end;
      outProp := 0;

      if (ev.Target = atomTargets) and (atomTargets <> 0) then
      begin
        targets[0] := atomTargets;
        targets[1] := atomUTF8String;
        targets[2] := X11_ATOM_STRING;
        targets[3] := atomGnomeCopiedFiles;
        targets[4] := atomUriList;
        X11ChangeProperty(FConnection, ev.Requestor, ev.PropertyAtom, X11_ATOM_ATOM, 32, @targets[0], 5);
        outProp := ev.PropertyAtom;
      end
      else if (ev.Target = atomUTF8String) or (ev.Target = X11_ATOM_STRING) or
              ((atomGnomeCopiedFiles <> 0) and (ev.Target = atomGnomeCopiedFiles)) or
              ((atomUriList <> 0) and (ev.Target = atomUriList)) then
      begin
        if ev.Selection = X11_ATOM_PRIMARY then
          sendText := gPrimarySelectionText
        else
          sendText := gClipboardText;

        if Length(sendText) > 0 then
          X11ChangeProperty(FConnection, ev.Requestor, ev.PropertyAtom, ev.Target, 8,
            PByte(PChar(sendText)), UInt32(Length(sendText)))
        else
          X11ChangeProperty(FConnection, ev.Requestor, ev.PropertyAtom, ev.Target, 8, nil, 0);
        outProp := ev.PropertyAtom;
      end;

      X11SendSelectionNotify(FConnection, ev.Requestor, ev.Selection, ev.Target, outProp, ev.Time);
      FConnection.Flush();
    end;

    X11_EV_SELECTION_CLEAR:
    begin
      if ev.Selection = X11_ATOM_PRIMARY then
      begin
        gPrimarySelectionText := '';
        if Assigned(gOnPrimarySelectionLost) then
          gOnPrimarySelectionLost();
      end
      else if (atomClipboard <> 0) and (ev.Selection = atomClipboard) then
        gClipboardText := '';
    end;

    X11_EV_SELECTION_NOTIFY:
      HandleXdndSelectionNotify(ev);

    X11_EV_CLIENT_MESSAGE:
    begin
      if (ev.Detail = 32) and (ev.Data32[0] = atomWMDeleteWindow) then
      begin
        if not DoClose() then Exit;
        if FWindowType in [ftwtNormal, ftwtDialog] then
        begin
          Close();
          if (not FIsModal) and (not HasMainWindows()) then
            GRunning := False;
        end
        else
          Hide();
      end
      else if (ev.Detail = 32) and (ev.Data32[0] = atomWMTakeFocus) then
      begin
        if not (FWindowType in [ftwtPopupMenu, ftwtDropdownMenu, ftwtTooltip]) then
          X11SetInputFocus(FConnection, FWindow, X11_INPUT_FOCUS_PTR_ROOT, ev.Data32[1]);
      end
      else
        HandleXdndClientMessage(ev);
    end;

    X11_EV_DESTROY_NOTIFY:
    begin
      if FWindowType in [ftwtNormal, ftwtDialog, ftwtUtility, ftwtDock, ftwtDesktop] then
      begin
        if not HasMainWindows() then
          GRunning := False;
      end;
    end;

    X11_EV_PROPERTY_NOTIFY:
    begin
      if (ev.Atom = atomNetWmWindowControlsInset) and (atomNetWmWindowControlsInset <> 0) then
        QueryControlsInset();
    end;
  end;
end;

{ TFtHintWindow }

constructor TFtHintWindow.Create(AParent: TFtWidget);
var
  popWin: TFtCustomWindow;
  prevActive: TFtCustomWindow;
begin
  inherited Create(AParent);
  FText := '';
  FLines := TStringList.Create();
  FPopupWindow := nil;
  Visible := False;

  if Assigned(GConnection) then
  begin
    prevActive := GActiveWindow;
    popWin := FtCreateWindow(100, 30, '', ftwtTooltip);
    GActiveWindow := prevActive;
    popWin.Borderless := True;
    popWin.SkipTaskbar := True;
    popWin.Visible := False;
    FPopupWindow := popWin;
    Self.X := 0;
    Self.Y := 0;
    Self.Parent := popWin;
    popWin.Children.Add(Self);
  end;
end;

destructor TFtHintWindow.Destroy();
var
  idx: Int32;
begin
  FLines := nil;
  if Assigned(FPopupWindow) then
  begin
    idx := FPopupWindow.Children.IndexOf(Self);
    if idx >= 0 then
      FPopupWindow.Children.Delete(idx);
    Self.Parent := nil;
    FPopupWindow := nil;
    FPopupWindow := nil;
  end;
  inherited Destroy();
end;

function TFtHintWindow.GetElementType(): string;
begin
  Result := 'tooltip';
end;

procedure TFtHintWindow.SetHintText(const AText: string);
var
  fnt: TFtFont;
  i: Int32;
  lineW, maxW, lineH, totalH: Float64;
  padX, padY: Float64;
  newW, newH: Int32;
begin
  FText := AText;
  FLines.Clear();
  InvalidateStyle();
  if AText = '' then Exit;
  FLines.Text := AText;
  if FLines.Count = 0 then
    FLines.Add(AText);

  fnt := FtGetSystemFont();
  lineH := 16.0;
  if Assigned(fnt) then
    lineH := fnt.Height;
  if lineH < 14.0 then lineH := 14.0;

  maxW := 0.0;
  for i := 0 to FLines.Count - 1 do
  begin
    if Assigned(fnt) then
      lineW := fnt.GetTextWidth(FLines[i])
    else
      lineW := Length(FLines[i]) * 8.0;
    if lineW > maxW then
      maxW := lineW;
  end;

  padX := 8.0;
  padY := 5.0;
  totalH := FLines.Count * (lineH + 2.0) - 2.0;

  newW := Math.Max(24, Math.Ceil(maxW + padX * 2.0));
  newH := Math.Max(18, Math.Ceil(totalH + padY * 2.0));

  Self.Width := newW;
  Self.Height := newH;
  if Assigned(FPopupWindow) then
    FPopupWindow.Resize(newW, newH);
end;

procedure TFtHintWindow.ShowAt(AScreenX, AScreenY: Int32);
var
  screenW, screenH: Int32;
  posX, posY: Int32;
begin
  if not Assigned(FPopupWindow) or (FText = '') then Exit;

  InvalidateStyle();

  screenW := FPopupWindow.ScreenWidth;
  screenH := FPopupWindow.ScreenHeight;

  posX := AScreenX + 12;
  posY := AScreenY + 20;

  if posX + Width > screenW - 6 then
    posX := screenW - Width - 6;
  if posX < 6 then
    posX := 6;

  if posY + Height > screenH - 6 then
    posY := AScreenY - Height - 6;
  if posY < 6 then
    posY := 6;

  FPopupWindow.SetPosition(posX, posY);
  FPopupWindow.Show();
  Self.Visible := True;
  FPopupWindow.Repaint();
end;

procedure TFtHintWindow.Hide();
begin
  Self.Visible := False;
  if Assigned(FPopupWindow) then
    FPopupWindow.Hide();
end;

procedure TFtHintWindow.Draw(Canvas: TFtCanvas);
var
  st: TFtWidgetStyle;
  fnt: TFtFont;
  i: Int32;
  curY, lineH, padX, padY: Float64;
  bgCol, bdCol, txCol: TFtRgbColor;
  bgA, bdA: Float64;
  bw: Float64;
begin
  if not Visible or (FText = '') then Exit;

  st := GetResolvedStyle();

  if st.HasBgColor then
  begin
    bgCol := MakeRgbColor(st.BgColor.R, st.BgColor.G, st.BgColor.B);
    bgA := st.BgColor.A;
  end
  else
  begin
    bgCol := FtGetTheme().GetTooltipBackground();
    bgA := 1.0;
  end;

  if st.HasBorderColor then
  begin
    bdCol := MakeRgbColor(st.BorderColor.R, st.BorderColor.G, st.BorderColor.B);
    bdA := st.BorderColor.A;
  end
  else
  begin
    bdCol := FtGetTheme().GetTooltipBorder();
    bdA := 1.0;
  end;

  if st.HasTextColor then
    txCol := MakeRgbColor(st.TextColor.R, st.TextColor.G, st.TextColor.B)
  else
    txCol := FtGetTheme().GetTooltipTextColor();

  if st.HasBorderWidth then
    bw := st.BorderWidth
  else
    bw := 1.0;

  { Flat rectangular plate (rounded corners & shadows handled natively by WM / compositor, like Menus) }
  Canvas.DrawRect(0, 0, Width, Height, bgCol.R, bgCol.G, bgCol.B, bgA);
  if bw > 0.0 then
    Canvas.DrawRoundedRectOutline(0, 0, Width, Height, 0.0, bw, bdCol.R, bdCol.G, bdCol.B, bdA);

  fnt := FtGetSystemFont();
  lineH := 16.0;
  if Assigned(fnt) then
    lineH := fnt.Height;
  if lineH < 14.0 then lineH := 14.0;

  padX := 8.0;
  padY := 5.0;

  curY := Y + padY;
  if Assigned(fnt) then
    curY := curY + fnt.Ascent
  else
    curY := curY + 12.0;

  for i := 0 to FLines.Count - 1 do
  begin
    if Assigned(fnt) then
      Canvas.DrawText(X + padX, curY, FLines[i], fnt, txCol.R, txCol.G, txCol.B)
    else
      FtCanvasDrawTextLeft(Canvas, X + padX, curY - 12.0, Width - padX * 2.0, lineH, FLines[i], txCol.R, txCol.G, txCol.B, nil);
    curY := curY + lineH + 2.0;
  end;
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
  GHintVisible := True;
end;

procedure FtHideHint();
begin
  if GHintVisible then
  begin
    if Assigned(GHintWindow) then
      GHintWindow.Hide();
    GHintVisible := False;
  end;
  GHintHoverStartMs := 0;
end;

function FtIsHintVisible(): Boolean;
begin
  Result := GHintVisible;
end;

procedure FtSetHintDelay(ADelayMs: Int32);
begin
  GHintDelayMs := Math.Max(50, ADelayMs);
end;

function FtGetHintDelay(): Int32;
begin
  Result := GHintDelayMs;
end;

function X11IsWindowResizing(): Boolean;
begin
  Result := IsAnyWindowResizing(GetTickCount64());
end;

function FtBuildRoundedInputRects(AW, AH: Int32; ARadius: Float64): TFtXcbRectArray;
var
  r, dyF: Float64;
  rowY, n, rad, inset, innerW: Int32;
begin
  SetLength(Result, 0);
  if (AW <= 0) or (AH <= 0) or (ARadius <= 0.0) then Exit;

  // A radius larger than half the smaller side is not a rounded rectangle any more.
  r := ARadius;
  if r > (AW / 2) then r := AW / 2;
  if r > (AH / 2) then r := AH / 2;
  rad := Round(r);
  if rad <= 0 then Exit;
  // Two integer bands of `rad` rows can overlap on a very short window.
  if (2 * rad) > AH then
    rad := AH div 2;
  if rad <= 0 then Exit;

  SetLength(Result, (2 * rad) + 1);
  n := 0;

  // Top band: the inset at each row comes from the circle centred at (r, r).
  // rowY + 0.5 is the row's centre, so the outermost row is not over-inset.
  for rowY := 0 to rad - 1 do
  begin
    dyF := r - (rowY + 0.5);
    if dyF < 0.0 then dyF := 0.0;
    inset := Round(r - Sqrt((r * r) - (dyF * dyF)));
    if inset < 0 then inset := 0;
    innerW := AW - (2 * inset);
    if innerW < 1 then innerW := 1;
    Result[n].x := Int16(inset);
    Result[n].y := Int16(rowY);
    Result[n].width := UInt16(innerW);
    Result[n].height := 1;
    Inc(n);
  end;

  // Middle: full width, no inset.
  Result[n].x := 0;
  Result[n].y := Int16(rad);
  Result[n].width := UInt16(AW);
  Result[n].height := UInt16(AH - (2 * rad));
  Inc(n);

  // Bottom band, mirrored.
  for rowY := 0 to rad - 1 do
  begin
    dyF := r - (rad - rowY - 0.5);
    if dyF < 0.0 then dyF := 0.0;
    inset := Round(r - Sqrt((r * r) - (dyF * dyF)));
    if inset < 0 then inset := 0;
    innerW := AW - (2 * inset);
    if innerW < 1 then innerW := 1;
    Result[n].x := Int16(inset);
    Result[n].y := Int16(AH - rad + rowY);
    Result[n].width := UInt16(innerW);
    Result[n].height := 1;
    Inc(n);
  end;

  SetLength(Result, n);
end;

initialization
  FtRegisterWindowFactory(@FtCreateX11BackendWindow);
  FtRegisterProcessEventsProc(@FtBackendProcessEvents);
  GIsWindowResizingFunc := @X11IsWindowResizing;

finalization
  FtBackendCleanup();
{$ENDIF}

end.
