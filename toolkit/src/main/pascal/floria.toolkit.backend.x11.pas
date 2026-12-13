unit Floria.Toolkit.Backend.X11;


interface

uses
  Floria.DynLib, SysUtils, Classes, Floria.Geometry,
  xcb, xcb_keysyms, xcb_cursor, xcb_icccm, xcb_shape, x11_keysymdef,
  Floria.Canvas.CPU, Floria.Toolkit.Types, Floria.Toolkit.Canvas, Floria.Toolkit.Widget, Floria.Toolkit.Theme, Floria.Toolkit.CSS, Floria.Toolkit.Animation, Floria.Toolkit.Window, Floria.Toolkit.Xdnd;

type
  TFtXcbRectArray = array of xcb_rectangle_t;


  TMWMHints = record
    flags: culong;
    functions: culong;
    decorations: culong;
    input_mode: clong;
    status: culong;
  end;
  PMWMHints = ^TMWMHints;

  TFT_pollfd = record
    fd: cint;
    events: cshort;
    revents: cshort;
  end;

  Pxcb_map_notify_event_t = ^xcb_map_notify_event_t;
  Pxcb_property_notify_event_t = ^xcb_property_notify_event_t;

function libc_poll(fds: Pointer; nfds: culong; timeout: cint): cint; cdecl; external 'c' name 'poll';

const
  MWM_HINTS_DECORATIONS = 1 shl 1;

type
  TFtX11Window = class(TFtCustomWindow)
  protected
    FConnection: Pxcb_connection_t;
    FWindow: xcb_window_t;
    FGC: xcb_gcontext_t;
    FScratchBuffer: Pointer;
    FScratchBufferSize: UInt32;
    FVisual: xcb_visualid_t;
    FDepth: Byte;
    FColormap: xcb_colormap_t;
    FHasPendingResize: Boolean;
    // A popup grab requested before the window was viewable. A window managed by a WM is
    // not mapped when the client asks for it: the request becomes a MapRequest, the WM
    // reparents and maps the frame, and only then is the client viewable. Grabbing
    // immediately therefore fails with NotViewable, and the popup would never dismiss.
    FPopupGrabPending: Boolean;
    FPendingResizeW: Int32;
    FPendingResizeH: Int32;
    FLastResizeTime: UInt64;
    FLastConfigureTime: UInt64;
    FLastResizeRenderTime: UInt64;
    FXdndSourceWin: xcb_window_t;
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
    FXdndDropTargetAtom: xcb_atom_t;
    FCurrentCursor: xcb_cursor_t;
    // Last input shape applied, so a repaint does not re-issue the same request.
    FShapeRadius: Float64;
    FShapeW: Int32;
    FShapeH: Int32;
    FShapeApplied: Boolean;

    procedure HandleXdndClientMessage(cm: Pxcb_client_message_event_t);
    procedure HandleXdndSelectionRequest(req: Pxcb_selection_request_event_t);
    procedure HandleXdndSelectionNotify(sn: Pxcb_selection_notify_event_t);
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
    procedure HandleGenericEvent(Event: Pxcb_generic_event_t);

    property Window: xcb_window_t read FWindow;
    property Connection: Pxcb_connection_t read FConnection;
    property Display: Pxcb_connection_t read FConnection; // For backwards compatibility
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
  GConnection: Pxcb_connection_t = nil;
  GDisplay: Pxcb_connection_t = nil; // For backwards compatibility
  GScreen: Pxcb_screen_t = nil;
  GKeySymbols: Pxcb_key_symbols_t = nil;
  GCursorContext: Pxcb_cursor_context_t = nil;
  GCursorIBeam: xcb_cursor_t = 0;
  GCursorSizeH: xcb_cursor_t = 0;
  GCursorSizeV: xcb_cursor_t = 0;
  GCursorHand:      xcb_cursor_t = 0;
  GCursorCrosshair: xcb_cursor_t = 0;
  GCursorMove:      xcb_cursor_t = 0;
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
function FindWindowByHandle(AWindow: xcb_window_t): TFtX11Window;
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
function LookupKeySym(AKeycode: xcb_keycode_t; AState: UInt32): UInt32;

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
  TFtEventFilterFunc  = function(Event: Pxcb_generic_event_t): Boolean;
  TFtEventFilterEvent = function(Event: Pxcb_generic_event_t): Boolean of object;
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
procedure FtSyncThemeFromRoot(const AChangedAtom: xcb_atom_t = 0);

implementation

uses
  Math, Floria.Font, Floria.Toolkit.Widget.Menus;

function FtCreateX11BackendWindow(W, H: Int32; const ATitle: string): TFtCustomWindow;
begin
  Result := TFtX11Window.Create(W, H, ATitle);
end;

procedure c_free(p: Pointer); cdecl; external 'c' name 'free';
function libc_getpid(): cint; cdecl; external 'c' name 'getpid';

var
  atomWMProtocols: xcb_atom_t = 0;
  atomWMDeleteWindow: xcb_atom_t = 0;
  atomWMTakeFocus: xcb_atom_t = 0;
  atomWMName: xcb_atom_t = 0;
  atomWMNormalHints: xcb_atom_t = 0;
  atomNetWmPid: xcb_atom_t = 0;
  atomClipboard: xcb_atom_t = 0;
  atomUTF8String: xcb_atom_t = 0;
  atomTargets: xcb_atom_t = 0;
  atomGnomeCopiedFiles: xcb_atom_t = 0;
  atomUriList: xcb_atom_t = 0;
  atomFtSelection: xcb_atom_t = 0;
  atomMotifWmHints: xcb_atom_t = 0;
  atomNetWmName: xcb_atom_t = 0;
  atomNetWmIconName: xcb_atom_t = 0;
  atomNetWmState: xcb_atom_t = 0;
  atomNetWmStateSkipTaskbar: xcb_atom_t = 0;
  atomNetWmStateSkipPager: xcb_atom_t = 0;
  atomNetWmWindowType: xcb_atom_t = 0;
  atomNetWmWindowTypeNormal: xcb_atom_t = 0;
  atomNetWmWindowTypeDialog: xcb_atom_t = 0;
  atomNetWmWindowTypePopupMenu: xcb_atom_t = 0;
  atomNetWmWindowTypeDropdownMenu: xcb_atom_t = 0;
  atomNetWmWindowTypeTooltip: xcb_atom_t = 0;
  atomNetWmWindowTypeUtility: xcb_atom_t = 0;
  atomNetWmWindowTypeDock: xcb_atom_t = 0;
  atomNetWmWindowTypeDesktop: xcb_atom_t = 0;
  atomNetWmStrut: xcb_atom_t = 0;
  atomNetWmStrutPartial: xcb_atom_t = 0;
  atomNetWmWindowOpacity: xcb_atom_t = 0;
  atomBlurRegionNet: xcb_atom_t = 0;
  atomBlurRegionKde: xcb_atom_t = 0;
  atomWMTransientFor: xcb_atom_t = 0;
  atomNetActiveWindow: xcb_atom_t = 0;
  atomNetWmStateModal: xcb_atom_t = 0;
  atomNetWmStateAbove: xcb_atom_t = 0;
  atomNetWmMoveresize: xcb_atom_t = 0;
  atomNetWmExtendedClientArea: xcb_atom_t = 0;
  atomNetWmStateExtendedClientArea: xcb_atom_t = 0;
  atomNetWmWindowControlsInset: xcb_atom_t = 0;
  atomSamarindaTheme: xcb_atom_t = 0;
  atomSamarindaThemeDark: xcb_atom_t = 0;
  atomNetWmTheme: xcb_atom_t = 0;
  atomXdndAware: xcb_atom_t = 0;
  atomXdndEnter: xcb_atom_t = 0;
  atomXdndPosition: xcb_atom_t = 0;
  atomXdndStatus: xcb_atom_t = 0;
  atomXdndLeave: xcb_atom_t = 0;
  atomXdndDrop: xcb_atom_t = 0;
  atomXdndFinished: xcb_atom_t = 0;
  atomXdndSelection: xcb_atom_t = 0;
  atomXdndTypeList: xcb_atom_t = 0;
  atomXdndActionCopy: xcb_atom_t = 0;
  atomXdndActionMove: xcb_atom_t = 0;
  atomXdndActionLink: xcb_atom_t = 0;
  atomXdndActionAsk: xcb_atom_t = 0;
  atomXdndActionPrivate: xcb_atom_t = 0;
  atomTextPlain: xcb_atom_t = 0;
  atomTextPlainUtf8: xcb_atom_t = 0;

  gXdndSrcActive: Boolean = False;
  gXdndSrcWindow: xcb_window_t = 0;
  gXdndSrcUris: string = '';
  gXdndSrcText: string = '';
  gXdndSrcAllowedActions: Int32 = $07;
  gXdndSrcTargetWin: xcb_window_t = 0;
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

function InternAtom(const AName: string): xcb_atom_t;
var
  cookie: xcb_intern_atom_cookie_t;
  reply: Pxcb_intern_atom_reply_t;
begin
  cookie := xcb_intern_atom(GConnection, 0, Length(AName), PChar(AName));
  reply := xcb_intern_atom_reply(GConnection, cookie, nil);
  if Assigned(reply) then
  begin
    Result := reply^.atom;
    c_free(reply);
  end
  else
    Result := 0;
end;

procedure InitAtoms();
begin
  atomWMProtocols := InternAtom('WM_PROTOCOLS');
  atomWMDeleteWindow := InternAtom('WM_DELETE_WINDOW');
  atomWMTakeFocus := InternAtom('WM_TAKE_FOCUS');
  atomWMName := InternAtom('WM_NAME');
  atomWMNormalHints := InternAtom('WM_NORMAL_HINTS');
  if atomWMNormalHints = 0 then
    atomWMNormalHints := XCB_ATOM_WM_NORMAL_HINTS;
  atomClipboard := InternAtom('CLIPBOARD');
  atomUTF8String := InternAtom('UTF8_STRING');
  atomTargets := InternAtom('TARGETS');
  atomGnomeCopiedFiles := InternAtom('x-special/gnome-copied-files');
  atomUriList := InternAtom('text/uri-list');
  atomFtSelection := InternAtom('FT_SELECTION');
  atomMotifWmHints := InternAtom('_MOTIF_WM_HINTS');
  atomNetWmName := InternAtom('_NET_WM_NAME');
  atomNetWmIconName := InternAtom('_NET_WM_ICON_NAME');
  atomNetWmState := InternAtom('_NET_WM_STATE');
  atomNetWmStateSkipTaskbar := InternAtom('_NET_WM_STATE_SKIP_TASKBAR');
  atomNetWmStateSkipPager := InternAtom('_NET_WM_STATE_SKIP_PAGER');
  atomNetWmStateModal := InternAtom('_NET_WM_STATE_MODAL');
  atomNetWmStateAbove := InternAtom('_NET_WM_STATE_ABOVE');
  atomNetActiveWindow := InternAtom('_NET_ACTIVE_WINDOW');
  atomWMTransientFor := InternAtom('WM_TRANSIENT_FOR');
  if atomWMTransientFor = 0 then
    atomWMTransientFor := XCB_ATOM_WM_TRANSIENT_FOR;
  atomNetWmWindowType := InternAtom('_NET_WM_WINDOW_TYPE');
  atomNetWmWindowTypeNormal := InternAtom('_NET_WM_WINDOW_TYPE_NORMAL');
  atomNetWmWindowTypeDialog := InternAtom('_NET_WM_WINDOW_TYPE_DIALOG');
  atomNetWmWindowTypePopupMenu := InternAtom('_NET_WM_WINDOW_TYPE_POPUP_MENU');
  atomNetWmWindowTypeDropdownMenu := InternAtom('_NET_WM_WINDOW_TYPE_DROPDOWN_MENU');
  atomNetWmWindowTypeTooltip := InternAtom('_NET_WM_WINDOW_TYPE_TOOLTIP');
  atomNetWmWindowTypeUtility := InternAtom('_NET_WM_WINDOW_TYPE_UTILITY');
  atomNetWmWindowTypeDock := InternAtom('_NET_WM_WINDOW_TYPE_DOCK');
  atomNetWmWindowTypeDesktop := InternAtom('_NET_WM_WINDOW_TYPE_DESKTOP');
  atomNetWmStrut := InternAtom('_NET_WM_STRUT');
  atomNetWmStrutPartial := InternAtom('_NET_WM_STRUT_PARTIAL');
  atomNetWmWindowOpacity := InternAtom('_NET_WM_WINDOW_OPACITY');
  atomBlurRegionNet := InternAtom('_NET_WM_BLUR_BEHIND_REGION');
  atomBlurRegionKde := InternAtom('_KDE_NET_WM_BLUR_BEHIND_REGION');
  atomNetWmMoveresize := InternAtom('_NET_WM_MOVERESIZE');
  atomNetWmExtendedClientArea := InternAtom('_NET_WM_EXTENDED_CLIENT_AREA');
  atomNetWmStateExtendedClientArea := InternAtom('_NET_WM_STATE_EXTENDED_CLIENT_AREA');
  atomNetWmWindowControlsInset := InternAtom('_NET_WM_WINDOW_CONTROLS_INSET');
  atomNetWmPid := InternAtom('_NET_WM_PID');
  atomSamarindaTheme := InternAtom('_SAMARINDA_THEME');
  atomSamarindaThemeDark := InternAtom('_SAMARINDA_THEME_DARK');
  atomNetWmTheme := InternAtom('_NET_WM_THEME');
  atomXdndAware := InternAtom('XdndAware');
  atomXdndEnter := InternAtom('XdndEnter');
  atomXdndPosition := InternAtom('XdndPosition');
  atomXdndStatus := InternAtom('XdndStatus');
  atomXdndLeave := InternAtom('XdndLeave');
  atomXdndDrop := InternAtom('XdndDrop');
  atomXdndFinished := InternAtom('XdndFinished');
  atomXdndSelection := InternAtom('XdndSelection');
  atomXdndTypeList := InternAtom('XdndTypeList');
  atomXdndActionCopy := InternAtom('XdndActionCopy');
  atomXdndActionMove := InternAtom('XdndActionMove');
  atomXdndActionLink := InternAtom('XdndActionLink');
  atomXdndActionAsk := InternAtom('XdndActionAsk');
  atomXdndActionPrivate := InternAtom('XdndActionPrivate');
  atomTextPlain := InternAtom('text/plain');
  atomTextPlainUtf8 := InternAtom('text/plain;charset=utf-8');
end;

procedure FtSyncThemeFromRoot(const AChangedAtom: xcb_atom_t = 0);
var
  targetAtom: xcb_atom_t;
  cookie: xcb_get_property_cookie_t;
  reply: Pxcb_get_property_reply_t;
  len: Int32;
  valPtr: Pointer;
  valStr: string;
  darkVal: UInt32;
  resolvedDark, found: Boolean;
begin
  if (GConnection = nil) or (GScreen = nil) or (GScreen^.root = 0) then Exit;
  if FtThemeIsExplicitDarkMode() then Exit;

  found := False;
  resolvedDark := False;

  // 1. Check string atom (_SAMARINDA_THEME or _NET_WM_THEME)
  if (AChangedAtom = 0) or (AChangedAtom = atomSamarindaTheme) or (AChangedAtom = atomNetWmTheme) then
  begin
    targetAtom := AChangedAtom;
    if targetAtom = 0 then targetAtom := atomSamarindaTheme;
    if (targetAtom = 0) and (atomNetWmTheme <> 0) then targetAtom := atomNetWmTheme;
    if targetAtom <> 0 then
    begin
      cookie := xcb_get_property(GConnection, 0, GScreen^.root, targetAtom, XCB_ATOM_STRING, 0, 32);
      reply := xcb_get_property_reply(GConnection, cookie, nil);
      if Assigned(reply) then
      begin
        try
          len := xcb_get_property_value_length(reply);
          if len > 0 then
          begin
            valPtr := xcb_get_property_value(reply);
            SetLength(valStr, len);
            Move(PByte(valPtr)^, PByte(PChar(valStr))^, len);
            valStr := LowerCase(Trim(valStr));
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
        finally
          c_free(reply);
        end;
      end;
    end;
  end;

  // 2. Check cardinal atom (_SAMARINDA_THEME_DARK)
  if not found and ((AChangedAtom = 0) or (AChangedAtom = atomSamarindaThemeDark)) then
  begin
    if atomSamarindaThemeDark <> 0 then
    begin
      cookie := xcb_get_property(GConnection, 0, GScreen^.root, atomSamarindaThemeDark, XCB_ATOM_CARDINAL, 0, 1);
      reply := xcb_get_property_reply(GConnection, cookie, nil);
      if Assigned(reply) then
      begin
        try
          len := xcb_get_property_value_length(reply);
          if len >= SizeOf(UInt32) then
          begin
            valPtr := xcb_get_property_value(reply);
            darkVal := PCardinal(valPtr)^;
            resolvedDark := (darkVal <> 0);
            found := True;
          end;
        finally
          c_free(reply);
        end;
      end;
    end;
  end;

  if found and (FtGetDarkMode() <> resolvedDark) then
    FtSetDarkModeInternal(resolvedDark);
end;

function FindVisual(screen: Pxcb_screen_t; targetDepth: Int32): xcb_visualid_t;
var
  depth_iter: xcb_depth_iterator_t;
  vis_iter: xcb_visualtype_iterator_t;
begin
  Result := 0;
  if screen = nil then Exit;
  depth_iter := xcb_screen_allowed_depths_iterator(screen);
  while depth_iter.rem > 0 do
  begin
    if depth_iter.data^.depth = targetDepth then
    begin
      vis_iter := xcb_depth_visuals_iterator(depth_iter.data);
      while vis_iter.rem > 0 do
      begin
        // TrueColor = 4
        if (vis_iter.data^._class = 4) or (targetDepth = 32) then
          Exit(vis_iter.data^.visual_id);
        xcb_visualtype_next(@vis_iter);
      end;
    end;
    xcb_depth_next(@depth_iter);
  end;
end;

procedure FtBackendInit();
var
  screenIdx: cint;
  setup: Pxcb_setup_t;
  iter: xcb_screen_iterator_t;
  rootMask: UInt32;
begin
  screenIdx := 0;
  if Assigned(GConnection) then
  begin
    GRunning := True;
    Exit;
  end;

  GConnection := xcb_connect(nil, @screenIdx);
  if (GConnection = nil) or (xcb_connection_has_error(GConnection) > 0) then
    raise Exception.Create('Floria Toolkit: Unable to connect to XCB display.');

  GDisplay := GConnection;
  setup := xcb_get_setup(GConnection);
  iter := xcb_setup_roots_iterator(setup);
  while (screenIdx > 0) and (iter.rem > 0) do
  begin
    xcb_screen_next(@iter);
    Dec(screenIdx);
  end;
  GScreen := iter.data;

  InitAtoms();

  if Assigned(GConnection) and Assigned(GScreen) and (GScreen^.root <> 0) then
  begin
    rootMask := XCB_EVENT_MASK_PROPERTY_CHANGE;
    xcb_change_window_attributes(GConnection, GScreen^.root, XCB_CW_EVENT_MASK, @rootMask);
    FtSyncThemeFromRoot();
  end;

  GKeySymbols := xcb_key_symbols_alloc(GConnection);
  if xcb_cursor_context_new(GConnection, GScreen, @GCursorContext) >= 0 then
  begin
    GCursorIBeam := xcb_cursor_load_cursor(GCursorContext, PChar('xterm'));

    GCursorSizeH := xcb_cursor_load_cursor(GCursorContext, PChar('col-resize'));
    if GCursorSizeH = 0 then
      GCursorSizeH := xcb_cursor_load_cursor(GCursorContext, PChar('ew-resize'));
    if GCursorSizeH = 0 then
      GCursorSizeH := xcb_cursor_load_cursor(GCursorContext, PChar('sb_h_double_arrow'));

    GCursorSizeV := xcb_cursor_load_cursor(GCursorContext, PChar('row-resize'));
    if GCursorSizeV = 0 then
      GCursorSizeV := xcb_cursor_load_cursor(GCursorContext, PChar('ns-resize'));
    if GCursorSizeV = 0 then
      GCursorSizeV := xcb_cursor_load_cursor(GCursorContext, PChar('sb_v_double_arrow'));

    GCursorHand := xcb_cursor_load_cursor(GCursorContext, PChar('pointer'));
    if GCursorHand = 0 then
      GCursorHand := xcb_cursor_load_cursor(GCursorContext, PChar('hand2'));

    GCursorCrosshair := xcb_cursor_load_cursor(GCursorContext, PChar('crosshair'));
    GCursorMove := xcb_cursor_load_cursor(GCursorContext, PChar('fleur'));
    if GCursorMove = 0 then
      GCursorMove := xcb_cursor_load_cursor(GCursorContext, PChar('move'));
  end;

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

function FindWindowByHandle(AWindow: xcb_window_t): TFtX11Window;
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
  if Assigned(GScreen) then
    Result := GScreen^.width_in_pixels
  else
    Result := 1920;
end;

function FtGetScreenHeight(): Int32;
begin
  if Assigned(GScreen) then
    Result := GScreen^.height_in_pixels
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
      mask := XCB_EVENT_MASK_BUTTON_PRESS or
              XCB_EVENT_MASK_BUTTON_RELEASE or
              XCB_EVENT_MASK_POINTER_MOTION;
      xcb_grab_pointer(xwin.FConnection, 1, xwin.FWindow, mask,
                       XCB_GRAB_MODE_ASYNC, XCB_GRAB_MODE_ASYNC, 0, 0, XCB_CURRENT_TIME);
      xcb_grab_keyboard(xwin.FConnection, 1, xwin.FWindow, XCB_CURRENT_TIME,
                        XCB_GRAB_MODE_ASYNC, XCB_GRAB_MODE_ASYNC);
      xcb_flush(xwin.FConnection);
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
      xcb_ungrab_pointer(xwin.FConnection, XCB_CURRENT_TIME);
      xcb_ungrab_keyboard(xwin.FConnection, XCB_CURRENT_TIME);
      xcb_flush(xwin.FConnection);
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
  ev: Pxcb_generic_event_t;
  evType: Byte;
  win: TFtX11Window;
  winId: xcb_window_t;
  i: Int32;
  nowMs: UInt64;
  shouldResize: Boolean;
  animator: TFtAnimator;
  propEv: Pxcb_property_notify_event_t;
begin
  while Assigned(GConnection) do
  begin
    ev := xcb_poll_for_event(GConnection);
    if ev = nil then Break;

    if (Assigned(GEventFilter) and GEventFilter(ev)) or
       (Assigned(GEventFilterMethod) and GEventFilterMethod(ev)) then
    begin
      c_free(ev);
      Continue;
    end;

    evType := ev^.response_type and $7F;
    winId := 0;

    case evType of
      XCB_EXPOSE: winId := Pxcb_expose_event_t(ev)^.window;
      XCB_CONFIGURE_NOTIFY: winId := Pxcb_configure_notify_event_t(ev)^.window;
      XCB_MAP_NOTIFY: winId := Pxcb_map_notify_event_t(ev)^.window;
      XCB_MOTION_NOTIFY: winId := Pxcb_motion_notify_event_t(ev)^.event;
      XCB_ENTER_NOTIFY, XCB_LEAVE_NOTIFY: winId := Pxcb_enter_notify_event_t(ev)^.event;
      XCB_BUTTON_PRESS, XCB_BUTTON_RELEASE: winId := Pxcb_button_press_event_t(ev)^.event;
      XCB_KEY_PRESS, XCB_KEY_RELEASE: winId := Pxcb_key_press_event_t(ev)^.event;
      XCB_SELECTION_CLEAR: winId := Pxcb_selection_clear_event_t(ev)^.owner;
      XCB_SELECTION_REQUEST: winId := Pxcb_selection_request_event_t(ev)^.owner;
      XCB_SELECTION_NOTIFY: winId := Pxcb_selection_notify_event_t(ev)^.requestor;
      XCB_CLIENT_MESSAGE: winId := Pxcb_client_message_event_t(ev)^.window;
      XCB_DESTROY_NOTIFY: winId := Pxcb_destroy_notify_event_t(ev)^.window;
      XCB_PROPERTY_NOTIFY: winId := Pxcb_property_notify_event_t(ev)^.window;
    end;

    win := FindWindowByHandle(winId);

    if (evType = XCB_PROPERTY_NOTIFY) and Assigned(GScreen) and (winId = GScreen^.root) then
    begin
      propEv := Pxcb_property_notify_event_t(ev);
      if (propEv^.atom = atomSamarindaTheme) or
         (propEv^.atom = atomSamarindaThemeDark) or
         (propEv^.atom = atomNetWmTheme) then
      begin
        FtSyncThemeFromRoot(propEv^.atom);
      end;
      c_free(ev);
      Continue;
    end;

    { Modal input blocking: when a modal window is active, discard
      mouse, keyboard, and motion events targeting other windows. }
    if Assigned(GModalWindow) and Assigned(win) and (win <> GModalWindow) then
    begin
      if evType in [XCB_BUTTON_PRESS, XCB_BUTTON_RELEASE,
                    XCB_KEY_PRESS, XCB_KEY_RELEASE,
                    XCB_MOTION_NOTIFY,
                    XCB_ENTER_NOTIFY, XCB_LEAVE_NOTIFY] then
      begin
        if evType = XCB_BUTTON_PRESS then
          GModalWindow.BringToFront();
        c_free(ev);
        Continue;
      end;
    end;

    if Assigned(win) then
      win.HandleGenericEvent(ev)
    else
    begin
      if (evType = XCB_SELECTION_REQUEST) or (evType = XCB_SELECTION_CLEAR) then
      begin
        if Assigned(GActiveWindow) and (GActiveWindow is TFtX11Window) then
          TFtX11Window(GActiveWindow).HandleGenericEvent(ev);
      end;
    end;

    c_free(ev);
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
    if Assigned(GConnection) and (xcb_connection_has_error(GConnection) <> 0) then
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
      xcb_flush(GConnection);
      pfd.fd := xcb_get_file_descriptor(GConnection);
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
  begin
    xcb_cursor_context_free(GCursorContext);
    GCursorContext := nil;
  end;
  if Assigned(GKeySymbols) then
  begin
    xcb_key_symbols_free(GKeySymbols);
    GKeySymbols := nil;
  end;
  if Assigned(GConnection) then
  begin
    xcb_disconnect(GConnection);
    GConnection := nil;
    GDisplay := nil;
  end;
end;

procedure FtXcbPutImage(c: Pxcb_connection_t; wid: xcb_window_t; gc: xcb_gcontext_t;
                        depth: Byte; buffer: Pointer; bufWidth, bufHeight: Int32;
                        rx, ry, rw, rh: Int32; var scratchBuf: Pointer; var scratchSize: UInt32);
var
  maxBytes, rowsPerChunk: UInt32;
  curY, remH, chunkH: Int32;
  chunkData: PByte;
  row: Int32;
  needed: UInt32;
begin
  if (rw <= 0) or (rh <= 0) or (buffer = nil) then Exit;

  maxBytes := xcb_get_maximum_request_length(c) * 4;
  if maxBytes > 32 then
    Dec(maxBytes, 32)
  else
    maxBytes := 65535 * 4 - 32;

  if (rw = bufWidth) and (rx = 0) then
  begin
    rowsPerChunk := maxBytes div UInt32(rw * 4);
    if rowsPerChunk < 1 then rowsPerChunk := 1;

    curY := ry;
    remH := rh;
    while remH > 0 do
    begin
      chunkH := remH;
      if UInt32(chunkH) > rowsPerChunk then
        chunkH := rowsPerChunk;
      chunkData := PByte(buffer) + ((curY * bufWidth + rx) * 4);
      xcb_put_image(c, XCB_IMAGE_FORMAT_Z_PIXMAP, wid, gc, UInt16(rw), UInt16(chunkH),
                    Int16(rx), Int16(curY), 0, depth,
                    UInt32(chunkH * rw * 4), chunkData);
      Inc(curY, chunkH);
      Dec(remH, chunkH);
    end;
  end
  else
  begin
    rowsPerChunk := maxBytes div UInt32(rw * 4);
    if rowsPerChunk < 1 then rowsPerChunk := 1;

    curY := ry;
    remH := rh;
    while remH > 0 do
    begin
      chunkH := remH;
      if UInt32(chunkH) > rowsPerChunk then
        chunkH := rowsPerChunk;

      needed := UInt32(chunkH * rw * 4);
      if needed > scratchSize then
      begin
        scratchBuf := ReallocMem(scratchBuf, needed);
        scratchSize := needed;
      end;

      for row := 0 to chunkH - 1 do
      begin
        Move((PByte(buffer) + (((curY + row) * bufWidth + rx) * 4))^,
             (PByte(scratchBuf) + (row * rw * 4))^,
             rw * 4);
      end;

      xcb_put_image(c, XCB_IMAGE_FORMAT_Z_PIXMAP, wid, gc, UInt16(rw), UInt16(chunkH),
                    Int16(rx), Int16(curY), 0, depth,
                    needed, PByte(scratchBuf));
      Inc(curY, chunkH);
      Dec(remH, chunkH);
    end;
  end;
end;

constructor TFtX11Window.Create(W, H: Int32; const ATitle: string);
var
  vis32: xcb_visualid_t;
  mask: UInt32;
  valList: xcb_create_window_value_list_t;
  protocols: array[0..1] of xcb_atom_t;
  wmHints: array[0..8] of UInt32;
  pidVal: UInt32;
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

  if not Assigned(FConnection) or not Assigned(GScreen) then
    Exit;

  vis32 := FindVisual(GScreen, 32);
  if vis32 <> 0 then
  begin
    FVisual := vis32;
    FDepth := 32;
    FColormap := xcb_generate_id(FConnection);
    xcb_create_colormap(FConnection, XCB_COLORMAP_ALLOC_NONE, FColormap, GScreen^.root, FVisual);
  end
  else
  begin
    FVisual := GScreen^.root_visual;
    FDepth := GScreen^.root_depth;
    FColormap := 0;
  end;

  FWindow := xcb_generate_id(FConnection);

  FillByte(valList, SizeOf(valList), 0);
  valList.background_pixmap := 0; // None - disable X background clear to eliminate flicker
  valList.border_pixel := 0;
  valList.bit_gravity := XCB_GRAVITY_NORTH_WEST;
  valList.event_mask := XCB_EVENT_MASK_EXPOSURE or
                        XCB_EVENT_MASK_BUTTON_PRESS or
                        XCB_EVENT_MASK_BUTTON_RELEASE or
                        XCB_EVENT_MASK_POINTER_MOTION or
                        XCB_EVENT_MASK_LEAVE_WINDOW or
                        XCB_EVENT_MASK_STRUCTURE_NOTIFY or
                        XCB_EVENT_MASK_KEY_PRESS or
                        XCB_EVENT_MASK_KEY_RELEASE or
                        XCB_EVENT_MASK_PROPERTY_CHANGE;

  mask := XCB_CW_BACK_PIXMAP or XCB_CW_BORDER_PIXEL or XCB_CW_BIT_GRAVITY or XCB_CW_EVENT_MASK;
  if FDepth = 32 then
  begin
    mask := mask or XCB_CW_COLORMAP;
    valList.colormap := FColormap;
  end;

  xcb_create_window_aux(FConnection, FDepth, FWindow, GScreen^.root,
                        100, 100, Width, Height, 0,
                        XCB_WINDOW_CLASS_INPUT_OUTPUT, FVisual, mask, @valList);

  SetTitle(ATitle);
  UpdateWmNormalHints();
  UpdateWmClass();

  // Configure _NET_WM_PID so window managers and docks identify the owning process
  if atomNetWmPid <> 0 then
  begin
    pidVal := UInt32(libc_getpid());
    xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow,
                        atomNetWmPid, XCB_ATOM_CARDINAL, 32, 1, @pidVal);
  end;
  FCurrentCursor := High(xcb_cursor_t);
  FHasPendingResize := False;
  FPendingResizeW := 0;
  FPendingResizeH := 0;
  FLastResizeTime := 0;
  FLastConfigureTime := 0;
  FLastResizeRenderTime := 0;

  // Configure WM_PROTOCOLS for graceful window close and focus
  protocols[0] := atomWMDeleteWindow;
  protocols[1] := atomWMTakeFocus;
  xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow,
                      atomWMProtocols, XCB_ATOM_ATOM, 32, 2, @protocols[0]);

  // Configure WM_HINTS so window managers assign keyboard input focus
  FillByte(wmHints, SizeOf(wmHints), 0);
  wmHints[0] := 1; // InputHint
  wmHints[1] := 1; // input = True
  xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow,
                      XCB_ATOM_WM_HINTS, XCB_ATOM_WM_HINTS, 32, 9, @wmHints[0]);

  // Advertise XDND v5 support on top-level window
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
    xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow,
                        atomXdndAware, XCB_ATOM_ATOM, 32, 1, @pidVal);
  end;

  FGC := xcb_generate_id(FConnection);
  xcb_create_gc(FConnection, FGC, FWindow, 0, nil);

  xcb_flush(FConnection);
end;

procedure TFtX11Window.SetTitle(const ATitle: string);
var
  p: PChar;
  len: Int32;
begin
  inherited SetTitle(ATitle);
  p := PChar(ATitle);
  len := Length(ATitle);

  if (len > 0) and (FWindow <> 0) and Assigned(FConnection) then
  begin
    xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow, atomNetWmName, atomUTF8String, 8, len, p);
    xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow, atomNetWmIconName, atomUTF8String, 8, len, p);
    xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow, atomWMName, atomUTF8String, 8, len, p);
    xcb_flush(FConnection);
  end;
end;

procedure TFtX11Window.UpdateWmClass();
var
  inst, cls, classBuf: string;
begin
  if (FWindow = 0) or (FConnection = nil) then Exit;
  inst := LowerCase(ChangeFileExt(ExtractFileName(ParamStr(0)), ''));
  if inst = '' then
    inst := 'floria';

  if FWindowClass <> '' then
    cls := FWindowClass
  else
  begin
    cls := inst;
    if Length(cls) > 0 then
      cls := UpCase(Copy(cls, 0, 1)) + Copy(cls, 1, Length(cls) - 1);
  end;

  classBuf := inst + #0 + cls + #0;
  xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow,
                      XCB_ATOM_WM_CLASS, XCB_ATOM_STRING, 8, Length(classBuf), PChar(classBuf));
end;

procedure TFtX11Window.SetWindowClass(const AValue: string);
begin
  inherited SetWindowClass(AValue);
  UpdateWmClass();
  if Assigned(FConnection) then
    xcb_flush(FConnection);
end;

procedure TFtX11Window.SetBorderless(ABorderless: Boolean);
var
  hints: TMWMHints;
  val: xcb_change_window_attributes_value_list_t;
begin
  inherited SetBorderless(ABorderless);
  if (FWindow = 0) or (FConnection = nil) then Exit;

  FillByte(hints, SizeOf(hints), 0);
  hints.flags := MWM_HINTS_DECORATIONS;
  if ABorderless then
    hints.decorations := 0
  else
    hints.decorations := 1;

  xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow, atomMotifWmHints, atomMotifWmHints, 32, 5, @hints);

  if FWindowType in [ftwtPopupMenu, ftwtDropdownMenu, ftwtTooltip] then
  begin
    FillByte(val, SizeOf(val), 0);
    val.override_redirect := 1;
    xcb_change_window_attributes_aux(FConnection, FWindow, XCB_CW_OVERRIDE_REDIRECT, @val);
  end;
  xcb_flush(FConnection);
end;

procedure TFtX11Window.UpdateNetWmState();
var
  stateAtoms: array[0..4] of xcb_atom_t;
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
    xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow, atomNetWmState, XCB_ATOM_ATOM, 32, count, @stateAtoms[0])
  else
    xcb_delete_property(FConnection, FWindow, atomNetWmState);

  xcb_flush(FConnection);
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
      xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow,
                          atomNetWmExtendedClientArea, XCB_ATOM_CARDINAL, 32, 1, @val);
    UpdateNetWmState();
    xcb_flush(FConnection);
  end;
end;

procedure TFtX11Window.QueryControlsInset();
var
  cookie: xcb_get_property_cookie_t;
  reply: Pxcb_get_property_reply_t;
  pVals: PCardinal;
  newLeft, newRight, newTop, newBottom: Int32;
  changed: Boolean;
begin
  if (FWindow = 0) or (FConnection = nil) or (atomNetWmWindowControlsInset = 0) then Exit;

  cookie := xcb_get_property(FConnection, 0, FWindow, atomNetWmWindowControlsInset, XCB_ATOM_CARDINAL, 0, 4);
  reply := xcb_get_property_reply(FConnection, cookie, nil);
  if reply = nil then Exit;

  try
    if (reply^.format = 32) and (reply^.value_len >= 4) then
    begin
      pVals := PCardinal(xcb_get_property_value(reply));
      newLeft := Int32(pVals^);
      newRight := Int32((pVals + 1)^);
      newTop := Int32((pVals + 2)^);
      newBottom := Int32((pVals + 3)^);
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
  finally
    c_free(reply);
  end;
end;

procedure TFtX11Window.BeginWindowMove(const ARootX, ARootY: Int32);
var
  msg: xcb_client_message_event_t;
  data32: PCardinal;
begin
  if (FConnection = nil) or (FWindow = 0) or (GScreen = nil) then Exit;
  if atomNetWmMoveresize = 0 then Exit;

  // Release client pointer grab before handing off to the window manager per EWMH spec
  xcb_ungrab_pointer(FConnection, XCB_CURRENT_TIME);
  xcb_flush(FConnection);
  FPressedWidget := nil;

  FillByte(msg, SizeOf(msg), 0);
  msg.response_type := XCB_CLIENT_MESSAGE;
  msg.format := 32;
  msg.window := FWindow;
  msg.type_ := atomNetWmMoveresize;
  data32 := PCardinal(@msg.data.raw[0]);
  (data32 + 0)^ := ARootX;
  (data32 + 1)^ := ARootY;
  (data32 + 2)^ := 8; // _NET_WM_MOVERESIZE_MOVE
  (data32 + 3)^ := 1; // Button 1
  (data32 + 4)^ := 1; // Normal application source

  xcb_send_event(
    FConnection,
    0,
    GScreen^.root,
    XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT or XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
    PChar(@msg)
  );
  xcb_flush(FConnection);
end;

procedure TFtX11Window.BeginWindowResize(const ARootX, ARootY: Int32; const ADirection: Int32);
var
  msg: xcb_client_message_event_t;
  data32: PCardinal;
begin
  if (FConnection = nil) or (FWindow = 0) or (GScreen = nil) then Exit;
  if atomNetWmMoveresize = 0 then Exit;

  // Release client pointer grab before handing off to the window manager per EWMH spec
  xcb_ungrab_pointer(FConnection, XCB_CURRENT_TIME);
  xcb_flush(FConnection);
  FPressedWidget := nil;

  FillByte(msg, SizeOf(msg), 0);
  msg.response_type := XCB_CLIENT_MESSAGE;
  msg.format := 32;
  msg.window := FWindow;
  msg.type_ := atomNetWmMoveresize;
  data32 := PCardinal(@msg.data.raw[0]);
  (data32 + 0)^ := ARootX;
  (data32 + 1)^ := ARootY;
  (data32 + 2)^ := ADirection;
  (data32 + 3)^ := 1; // Button 1
  (data32 + 4)^ := 1; // Normal application source

  xcb_send_event(
    FConnection,
    0,
    GScreen^.root,
    XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT or XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
    PChar(@msg)
  );
  xcb_flush(FConnection);
end;

procedure TFtX11Window.BringToFront();
var
  valStack: UInt32;
  cm: xcb_client_message_event_t;
  data32: PCardinal;
  parentWin: TFtX11Window;
  parentHandle: xcb_window_t;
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
    begin
      parentHandle := parentWin.FWindow;
      xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow,
                          atomWMTransientFor, XCB_ATOM_WINDOW, 32, 1, @parentHandle);
    end;

    UpdateNetWmState();
  end;

  valStack := XCB_STACK_MODE_ABOVE;
  xcb_configure_window(FConnection, FWindow, XCB_CONFIG_WINDOW_STACK_MODE, @valStack);

  xcb_set_input_focus(FConnection, XCB_INPUT_FOCUS_POINTER_ROOT, FWindow, XCB_CURRENT_TIME);

  if (atomNetActiveWindow <> 0) and Assigned(GScreen) then
  begin
    FillByte(cm, SizeOf(cm), 0);
    cm.response_type := XCB_CLIENT_MESSAGE;
    cm.format := 32;
    cm.window := FWindow;
    cm.type_ := atomNetActiveWindow;
    data32 := PCardinal(@cm.data.raw[0]);
    (data32 + 0)^ := 1; // 1 = application request
    (data32 + 1)^ := XCB_CURRENT_TIME;
    (data32 + 2)^ := 0;
    xcb_send_event(FConnection, 0, GScreen^.root,
                   XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT or XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
                   PChar(@cm));
  end;

  xcb_flush(FConnection);
end;

procedure TFtX11Window.SetWindowType(AType: TFtWindowType);
var
  typeAtom: xcb_atom_t;
  val: xcb_change_window_attributes_value_list_t;
  valStack: UInt32;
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

  xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow, atomNetWmWindowType, XCB_ATOM_ATOM, 32, 1, @typeAtom);

  if AType in [ftwtPopupMenu, ftwtDropdownMenu, ftwtTooltip] then
  begin
    FillByte(val, SizeOf(val), 0);
    val.override_redirect := 1;
    xcb_change_window_attributes_aux(FConnection, FWindow, XCB_CW_OVERRIDE_REDIRECT, @val);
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
    valStack := XCB_STACK_MODE_BELOW;
    xcb_configure_window(FConnection, FWindow, XCB_CONFIG_WINDOW_STACK_MODE, @valStack);
  end;
  xcb_flush(FConnection);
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
  xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow, atomNetWmStrut, XCB_ATOM_CARDINAL, 32, 4, @strut4[0]);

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
  xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow, atomNetWmStrutPartial, XCB_ATOM_CARDINAL, 32, 12, @strut12[0]);
  xcb_flush(FConnection);
end;

procedure TFtX11Window.SetWindowOpacity(AOpacity: Float64);
var
  cardinalValue: UInt32;
begin
  inherited SetWindowOpacity(AOpacity);
  if (FConnection = nil) or (FWindow = 0) then Exit;

  if AOpacity >= 0.999 then
    xcb_delete_property(FConnection, FWindow, atomNetWmWindowOpacity)
  else
  begin
    cardinalValue := UInt32(Round(AOpacity * 4294967295.0));
    xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow, atomNetWmWindowOpacity, XCB_ATOM_CARDINAL, 32, 1, @cardinalValue);
  end;
  xcb_flush(FConnection);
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
    data[2] := Width;
    data[3] := Height;
    xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow, atomBlurRegionNet, XCB_ATOM_CARDINAL, 32, 4, @data[0]);
    xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow, atomBlurRegionKde, XCB_ATOM_CARDINAL, 32, 4, @data[0]);
  end
  else
  begin
    xcb_delete_property(FConnection, FWindow, atomBlurRegionNet);
    xcb_delete_property(FConnection, FWindow, atomBlurRegionKde);
  end;
  xcb_flush(FConnection);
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
  hints: xcb_size_hints_t;
begin
  if (FWindow = 0) or not Assigned(FConnection) then Exit;

  FillByte(hints, SizeOf(hints), 0);
  hints.flags := XCB_ICCCM_SIZE_HINT_US_POSITION or
                 XCB_ICCCM_SIZE_HINT_P_POSITION or
                 XCB_ICCCM_SIZE_HINT_P_SIZE;
  hints.x := X;
  hints.y := Y;
  hints.width := Width;
  hints.height := Height;

  xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, FWindow,
                      atomWMNormalHints, XCB_ATOM_WM_SIZE_HINTS, 32,
                      XCB_ICCCM_NUM_WM_SIZE_HINTS_ELEMENTS, @hints);
end;

procedure TFtX11Window.SetPosition(NewX, NewY: Int32);
var
  values: array[0..1] of UInt32;
begin
  X := NewX;
  Y := NewY;
  if (FWindow <> 0) and Assigned(FConnection) then
  begin
    values[0] := UInt32(NewX);
    values[1] := UInt32(NewY);
    xcb_configure_window(FConnection, FWindow, XCB_CONFIG_WINDOW_X or XCB_CONFIG_WINDOW_Y, @values[0]);
    UpdateWmNormalHints();
    xcb_flush(FConnection);
  end;
end;

procedure TFtX11Window.GetPosition(out OutX, OutY: Int32);
var
  cookie: xcb_translate_coordinates_cookie_t;
  reply: Pxcb_translate_coordinates_reply_t;
begin
  OutX := X;
  OutY := Y;
  if FVisible and (FWindow <> 0) and Assigned(FConnection) and Assigned(GScreen) then
  begin
    cookie := xcb_translate_coordinates(FConnection, FWindow, GScreen^.root, 0, 0);
    reply := xcb_translate_coordinates_reply(FConnection, cookie, nil);
    if Assigned(reply) then
    begin
      OutX := reply^.dst_x;
      OutY := reply^.dst_y;
      c_free(reply);
    end;
  end;
end;

function TFtX11Window.ClientToScreen(AX, AY: Int32): TPoint;
var
  cookie: xcb_translate_coordinates_cookie_t;
  reply: Pxcb_translate_coordinates_reply_t;
begin
  Result.X := AX;
  Result.Y := AY;
  if (FWindow <> 0) and Assigned(FConnection) and Assigned(GScreen) then
  begin
    cookie := xcb_translate_coordinates(FConnection, FWindow, GScreen^.root, Int16(AX), Int16(AY));
    reply := xcb_translate_coordinates_reply(FConnection, cookie, nil);
    if Assigned(reply) then
    begin
      Result.X := reply^.dst_x;
      Result.Y := reply^.dst_y;
      c_free(reply);
    end;
  end;
end;

function TFtX11Window.ScreenToClient(AX, AY: Int32): TPoint;
var
  cookie: xcb_translate_coordinates_cookie_t;
  reply: Pxcb_translate_coordinates_reply_t;
begin
  Result.X := AX;
  Result.Y := AY;
  if (FWindow <> 0) and Assigned(FConnection) and Assigned(GScreen) then
  begin
    cookie := xcb_translate_coordinates(FConnection, GScreen^.root, FWindow, Int16(AX), Int16(AY));
    reply := xcb_translate_coordinates_reply(FConnection, cookie, nil);
    if Assigned(reply) then
    begin
      Result.X := reply^.dst_x;
      Result.Y := reply^.dst_y;
      c_free(reply);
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
    xcb_free_gc(FConnection, FGC);
    FGC := 0;
  end;
  if (FColormap <> 0) and (FDepth = 32) and Assigned(GConnection) and (FConnection = GConnection) then
  begin
    xcb_free_colormap(FConnection, FColormap);
    FColormap := 0;
  end;
  if (FWindow <> 0) and Assigned(GConnection) and (FConnection = GConnection) then
  begin
    xcb_destroy_window(FConnection, FWindow);
    FWindow := 0;
  end;
  inherited Destroy();
end;

procedure TFtX11Window.Resize(NewW, NewH: Int32; AApplyToBackend: Boolean = True);
var
  values: array[0..1] of UInt32;
begin
  if (NewW <= 0) or (NewH <= 0) or ((NewW = Width) and (NewH = Height)) then Exit;

  inherited Resize(NewW, NewH, AApplyToBackend);

  FHasPendingResize := False;
  FLastResizeTime := GetTickCount64();

  if AApplyToBackend and (FWindow <> 0) and Assigned(FConnection) then
  begin
    values[0] := UInt32(Width);
    values[1] := UInt32(Height);
    xcb_configure_window(FConnection, FWindow, XCB_CONFIG_WINDOW_WIDTH or XCB_CONFIG_WINDOW_HEIGHT, @values[0]);
    if FBackgroundBlur then
      UpdateBlurBehindRegion();
    UpdateWmNormalHints();
    xcb_flush(FConnection);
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
    xcb_map_window(FConnection, FWindow);
    ApplyInputShape();
    FNeedsRepaint := True;
    if FExtendedClientArea then
      QueryControlsInset();
    xcb_flush(FConnection);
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
    xcb_unmap_window(FConnection, FWindow);
    xcb_flush(FConnection);
  end;
end;

procedure TFtX11Window.Repaint();
var
  isPartial: Boolean;
  dirtyX, dirtyY, dirtyW, dirtyH: Int32;
begin
  if (Width <= 0) or (Height <= 0) or (FWindow = 0) or not Assigned(FCanvas) or not Assigned(FConnection) then Exit;

  // Style is resolved during paint, so this is the point at which a radius change is
  // known. Cheap: it returns immediately unless the shape would actually differ.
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

// Row rectangles covering a rounded rectangle of AW x AH with corner radius ARadius.
// Only the corner bands need one rectangle per row; the middle is a single full-width
// strip. Returns an empty array when there is no radius, which means "no shape".
function TFtX11Window.BuildRoundedInputRects(AW, AH: Int32; ARadius: Float64): TFtXcbRectArray;
begin
  Result := FtBuildRoundedInputRects(AW, AH, ARadius);
end;

procedure TFtX11Window.ApplyInputShape();
var
  st: TFtWidgetStyle;
  radius: Float64;
  cookie: xcb_query_extension_cookie_t;
  extReply: Pxcb_query_extension_reply_t;
  rects: array of xcb_rectangle_t;
begin
  if (FWindow = 0) or not Assigned(FConnection) then Exit;

  st := GetResolvedStyle();
  radius := 0.0;
  if st.HasBorderRadius and (st.BorderRadius > 0.0) then
    radius := st.BorderRadius;

  // Nothing to do unless the shape would actually change.
  if FShapeApplied and (Abs(FShapeRadius - radius) < 0.01) and
     (FShapeW = Width) and (FShapeH = Height) then
    Exit;

  // Without the SHAPE extension there is nothing to set; leave the window rectangular
  // rather than sending a request the server will reject.
  cookie := xcb_query_extension(FConnection, 5, PChar('SHAPE'));
  extReply := xcb_query_extension_reply(FConnection, cookie, nil);
  if extReply = nil then Exit;
  try
    if extReply^.present = 0 then Exit;
  finally
    // XCB allocated this buffer with malloc; FreeMem would corrupt the Pascal heap.
    // xcb_free is inline in the C header, so the C free itself is what is bound here.
    c_free(extReply);
  end;

  if radius > 0.0 then
  begin
    rects := BuildRoundedInputRects(Width, Height, radius);
    if Length(rects) > 0 then
      xcb_shape_rectangles(FConnection, XCB_SHAPE_SO_SET, XCB_SHAPE_SK_INPUT,
                           XCB_SHAPE_SO_SET, FWindow, 0, 0, Length(rects), @rects[0]);
  end
  else
  begin
    // No radius: one rectangle covering the window, i.e. the default input region.
    // Clearing the region outright would make the whole window click-through.
    SetLength(rects, 1);
    rects[0].x := 0;
    rects[0].y := 0;
    rects[0].width := UInt32(Width);
    rects[0].height := UInt32(Height);
    xcb_shape_rectangles(FConnection, XCB_SHAPE_SO_SET, XCB_SHAPE_SK_INPUT,
                         XCB_SHAPE_SO_SET, FWindow, 0, 0, 1, @rects[0]);
  end;

  FShapeRadius := radius;
  FShapeW := Width;
  FShapeH := Height;
  FShapeApplied := True;
  xcb_flush(FConnection);
end;

procedure TFtX11Window.PresentPixels(dirtyX, dirtyY, dirtyW, dirtyH: Int32; isPartial: Boolean);
begin
  if (FWindow = 0) or not Assigned(FConnection) then Exit;

  if isPartial then
  begin
    if (dirtyW > 0) and (dirtyH > 0) then
      FtXcbPutImage(FConnection, FWindow, FGC, FDepth, FPixelBuffer, Width, Height,
                    dirtyX, dirtyY, dirtyW, dirtyH, FScratchBuffer, FScratchBufferSize);
  end
  else
  begin
    FtXcbPutImage(FConnection, FWindow, FGC, FDepth, FPixelBuffer, Width, Height,
                  0, 0, Width, Height, FScratchBuffer, FScratchBufferSize);
  end;
  xcb_flush(FConnection);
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
    xcb_set_selection_owner(FConnection, FWindow, 1 {XA_PRIMARY}, XCB_CURRENT_TIME);
    xcb_flush(FConnection);
  end;
end;

procedure TFtX11Window.ClearPrimarySelection();
var
  cookie: xcb_get_selection_owner_cookie_t;
  reply: Pxcb_get_selection_owner_reply_t;
  isOwner: Boolean;
begin
  if (FWindow <> 0) and Assigned(FConnection) then
  begin
    cookie := xcb_get_selection_owner(FConnection, 1);
    reply := xcb_get_selection_owner_reply(FConnection, cookie, nil);
    if Assigned(reply) then
    begin
      isOwner := (reply^.owner = FWindow);
      c_free(reply);
      if isOwner then
      begin
        xcb_set_selection_owner(FConnection, 0, 1, XCB_CURRENT_TIME);
        xcb_flush(FConnection);
      end;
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

function FtFetchSelectionFromXCB(ASelectionAtom: xcb_atom_t): string;
var
  win: TFtX11Window;
  conn: Pxcb_connection_t;
  ownerCookie: xcb_get_selection_owner_cookie_t;
  ownerReply: Pxcb_get_selection_owner_reply_t;
  ownerWin: xcb_window_t;
  targetAtom: xcb_atom_t;
  attempt: Int32;
  startTime: UInt64;
  ev: Pxcb_generic_event_t;
  evType: Byte;
  selNotify: Pxcb_selection_notify_event_t;
  propCookie: xcb_get_property_cookie_t;
  propReply: Pxcb_get_property_reply_t;
  propLen: UInt32;
  propData: Pointer;
begin
  Result := '';
  win := GetSelectionRequestorWindow();
  if not Assigned(win) or not Assigned(win.FConnection) or (win.FWindow = 0) then
    Exit;

  conn := win.FConnection;
  ownerCookie := xcb_get_selection_owner(conn, ASelectionAtom);
  ownerReply := xcb_get_selection_owner_reply(conn, ownerCookie, nil);
  if not Assigned(ownerReply) then Exit;
  ownerWin := ownerReply^.owner;
  c_free(ownerReply);

  if ownerWin = 0 then Exit;

  if ownerWin = win.FWindow then
  begin
    if ASelectionAtom = 1 then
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
        if ASelectionAtom = 1 then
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
      targetAtom := XCB_ATOM_STRING;

    xcb_delete_property(conn, win.FWindow, atomFtSelection);
    xcb_convert_selection(conn, win.FWindow, ASelectionAtom, targetAtom, atomFtSelection, XCB_CURRENT_TIME);
    xcb_flush(conn);

    startTime := GetTickCount64();
    while (GetTickCount64() - startTime < 300) do
    begin
      ev := xcb_poll_for_event(conn);
      if Assigned(ev) then
      begin
        evType := ev^.response_type and $7F;
        if evType = XCB_SELECTION_NOTIFY then
        begin
          selNotify := Pxcb_selection_notify_event_t(ev);
          if selNotify^.property_ <> 0 then
          begin
            propCookie := xcb_get_property(conn, 1, win.FWindow, selNotify^.property_, XCB_GET_PROPERTY_TYPE_ANY, 0, 1024 * 1024);
            propReply := xcb_get_property_reply(conn, propCookie, nil);
            if Assigned(propReply) then
            begin
              propLen := xcb_get_property_value_length(propReply);
              propData := xcb_get_property_value(propReply);
              if propLen > 0 then
              begin
                SetLength(Result, propLen);
                Move(PByte(propData)^, PByte(PChar(Result))^, propLen);
              end;
              c_free(propReply);
            end;
          end;
          c_free(ev);
          if Result <> '' then Exit;
          Break;
        end
        else
        begin
          win.HandleGenericEvent(ev);
          c_free(ev);
        end;
      end
      else
        FtSleep(2);
    end;
  end;
end;

function FetchClipboardFromXCB(): string;
var
  win: TFtX11Window;
  conn: Pxcb_connection_t;
  cookie: xcb_get_selection_owner_cookie_t;
  reply: Pxcb_get_selection_owner_reply_t;
  owner: xcb_window_t;
  fetched: string;
begin
  win := GetSelectionRequestorWindow();
  if Assigned(win) and Assigned(win.FConnection) and (win.FWindow <> 0) then
  begin
    conn := win.FConnection;
    cookie := xcb_get_selection_owner(conn, atomClipboard);
    reply := xcb_get_selection_owner_reply(conn, cookie, nil);
    if Assigned(reply) then
    begin
      owner := reply^.owner;
      c_free(reply);

      if owner <> 0 then
      begin
        if owner = win.FWindow then
          Exit(gClipboardText);

        fetched := FtFetchSelectionFromXCB(atomClipboard);
        if fetched <> '' then
        begin
          gClipboardText := fetched;
          Exit(fetched);
        end;
      end
      else
      begin
        cookie := xcb_get_selection_owner(conn, 1);
        reply := xcb_get_selection_owner_reply(conn, cookie, nil);
        if Assigned(reply) then
        begin
          owner := reply^.owner;
          c_free(reply);
          if (owner <> 0) and (owner <> win.FWindow) then
          begin
            fetched := FtFetchSelectionFromXCB(1);
            if fetched <> '' then
            begin
              gClipboardText := fetched;
              Exit(fetched);
            end;
          end;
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
  valList: xcb_change_window_attributes_value_list_t;
  targetCursor: xcb_cursor_t;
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

  FillByte(valList, SizeOf(valList), 0);
  valList.cursor := targetCursor;
  xcb_change_window_attributes_aux(FConnection, FWindow, XCB_CW_CURSOR, @valList);
  xcb_flush(FConnection);
end;

procedure TFtX11Window.ClaimClipboard();
begin
  if Assigned(FConnection) and (FWindow <> 0) and (atomClipboard <> 0) then
  begin
    xcb_set_selection_owner(FConnection, FWindow, atomClipboard, XCB_CURRENT_TIME);
    xcb_flush(FConnection);
  end;
end;

function TFtX11Window.FetchClipboardText(): string;
begin
  Result := FetchClipboardFromXCB();
end;

function TFtX11Window.FetchPrimarySelectionText(): string;
begin
  Result := FtFetchSelectionFromXCB(1);
end;

procedure TFtX11Window.GrabInput();
begin
  FtGrabMenuInput(Self);
end;

// Takes the popup grab. Returns False when the server refuses because the window is not
// viewable yet, which is the normal case for a window a WM has not mapped.
function TFtX11Window.TryGrabPopupInput(): Boolean;
var
  mask: UInt16;
  cookie: xcb_grab_pointer_cookie_t;
  reply: Pxcb_grab_pointer_reply_t;
begin
  Result := False;
  if (FWindow = 0) or not Assigned(FConnection) then Exit;

  // owner_events = 1 reports pointer events over other windows of the same client
  // normally to those windows, enabling hover transitions and interactions across
  // sibling widgets (e.g. top panel applets and toolbars). Pointer events outside the
  // client are reported to FWindow so the popup learns it was dismissed.
  mask := XCB_EVENT_MASK_BUTTON_PRESS or
          XCB_EVENT_MASK_BUTTON_RELEASE or
          XCB_EVENT_MASK_POINTER_MOTION;

  cookie := xcb_grab_pointer(FConnection, 1, FWindow, mask,
                             XCB_GRAB_MODE_ASYNC, XCB_GRAB_MODE_ASYNC, 0, 0,
                             XCB_CURRENT_TIME);
  reply := xcb_grab_pointer_reply(FConnection, cookie, nil);
  if reply <> nil then
  begin
    // GrabSuccess is 0. NotViewable is 3 and is the one worth retrying; anything else
    // (AlreadyGrabbed, Frozen) will not improve by waiting for this window to map.
    Result := reply^.status = 0;
    if (not Result) and (reply^.status <> 3) then
      FPopupGrabPending := False;
    c_free(reply);
  end;

  if Result then
  begin
    xcb_grab_keyboard(FConnection, 1, FWindow, XCB_CURRENT_TIME,
                      XCB_GRAB_MODE_ASYNC, XCB_GRAB_MODE_ASYNC);
    xcb_flush(FConnection);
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

function LookupKeySym(AKeycode: xcb_keycode_t; AState: UInt32): UInt32;
var
  baseCol: Int32;
  k0, k1: UInt32;
begin
  if not Assigned(GKeySymbols) then
    Exit(0);

  baseCol := 0;
  if (AState and $80) <> 0 then
  begin
    k0 := xcb_key_symbols_get_keysym(GKeySymbols, AKeycode, 2);
    if (k0 <> 0) and (k0 <> XK_VoidSymbol) then
      baseCol := 2;
  end;

  k0 := xcb_key_symbols_get_keysym(GKeySymbols, AKeycode, baseCol);
  k1 := xcb_key_symbols_get_keysym(GKeySymbols, AKeycode, baseCol + 1);

  Result := TranslateKeySym(k0, k1, AState);
end;

function XdndActionToAtom(AAction: Int32): xcb_atom_t;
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

function AtomToXdndAction(AAtom: xcb_atom_t): Int32;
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

function GetAtomNameStr(AConn: Pxcb_connection_t; AAtom: xcb_atom_t): string;
var
  cookie: xcb_get_atom_name_cookie_t;
  reply: Pxcb_get_atom_name_reply_t;
  len: Int32;
  p: PChar;
begin
  Result := '';
  if (AConn = nil) or (AAtom = 0) then Exit;
  cookie := xcb_get_atom_name(AConn, AAtom);
  reply := xcb_get_atom_name_reply(AConn, cookie, nil);
  if Assigned(reply) then
  begin
    len := xcb_get_atom_name_name_length(reply);
    p := xcb_get_atom_name_name(reply);
    if (len > 0) and Assigned(p) then
    begin
      SetLength(Result, len);
      Move(PByte(p)^, PByte(PChar(Result))^, len);
    end;
    c_free(reply);
  end;
end;

procedure SendXdndClientMessage(AConn: Pxcb_connection_t; ADestWin, AMsgType: xcb_atom_t;
                                d0, d1, d2, d3, d4: UInt32);
var
  ev: xcb_client_message_event_t;
begin
  if (AConn = nil) or (ADestWin = 0) or (AMsgType = 0) then Exit;
  FillByte(ev, SizeOf(ev), 0);
  ev.response_type := XCB_CLIENT_MESSAGE;
  ev.format := 32;
  ev.window := ADestWin;
  ev.type_ := AMsgType;
  PCardinal(@ev.data.raw[0])^ := d0;
  PCardinal(@ev.data.raw[4])^ := d1;
  PCardinal(@ev.data.raw[8])^ := d2;
  PCardinal(@ev.data.raw[12])^ := d3;
  PCardinal(@ev.data.raw[16])^ := d4;
  xcb_send_event(AConn, 0, ADestWin, 0, PChar(@ev));
  xcb_flush(AConn);
end;

function QueryXdndAwareVersion(AConn: Pxcb_connection_t; AWin: xcb_window_t): Int32;
var
  cookie: xcb_get_property_cookie_t;
  reply: Pxcb_get_property_reply_t;
  len: Int32;
  p: PCardinal;
begin
  Result := 0;
  if (AConn = nil) or (AWin = 0) or (atomXdndAware = 0) then Exit;
  cookie := xcb_get_property(AConn, 0, AWin, atomXdndAware, XCB_GET_PROPERTY_TYPE_ANY, 0, 1);
  reply := xcb_get_property_reply(AConn, cookie, nil);
  if Assigned(reply) then
  begin
    len := xcb_get_property_value_length(reply);
    if len >= 4 then
    begin
      p := PCardinal(xcb_get_property_value(reply));
      if Assigned(p) then
        Result := Int32(p^);
    end;
    c_free(reply);
  end;
end;

function FindXdndAwareInSubtree(AConn: Pxcb_connection_t; AWin: xcb_window_t;
                                ALocX, ALocY: Int32; out HitOccludingNonAware: Boolean): xcb_window_t;
var
  treeCookie: xcb_query_tree_cookie_t;
  treeReply: Pxcb_query_tree_reply_t;
  attrCookie: xcb_get_window_attributes_cookie_t;
  attrReply: Pxcb_get_window_attributes_reply_t;
  geomCookie: xcb_get_geometry_cookie_t;
  geomReply: Pxcb_get_geometry_reply_t;
  children: Pxcb_window_t;
  count, i: Int32;
  childWin, subRes: xcb_window_t;
  cx, cy, cw, ch: Int32;
  childOccluding: Boolean;
begin
  Result := 0;
  HitOccludingNonAware := False;
  if (AConn = nil) or (AWin = 0) then Exit;

  treeCookie := xcb_query_tree(AConn, AWin);
  treeReply := xcb_query_tree_reply(AConn, treeCookie, nil);
  if not Assigned(treeReply) then Exit;
  try
    count := xcb_query_tree_children_length(treeReply);
    children := xcb_query_tree_children(treeReply);
    // Walk top-to-bottom in stacking order (last child is topmost)
    for i := count - 1 downto 0 do
    begin
      childWin := Pxcb_window_t(UInt(children) + UInt(i) * SizeOf(xcb_window_t))^;

      attrCookie := xcb_get_window_attributes(AConn, childWin);
      attrReply := xcb_get_window_attributes_reply(AConn, attrCookie, nil);
      if not Assigned(attrReply) then Continue;
      if attrReply^.map_state <> 2 then // 2 = XCB_MAP_STATE_VIEWABLE
      begin
        c_free(attrReply);
        Continue;
      end;
      c_free(attrReply);

      geomCookie := xcb_get_geometry(AConn, childWin);
      geomReply := xcb_get_geometry_reply(AConn, geomCookie, nil);
      if not Assigned(geomReply) then Continue;
      cx := geomReply^.x;
      cy := geomReply^.y;
      cw := geomReply^.width;
      ch := geomReply^.height;
      c_free(geomReply);

      if (ALocX >= cx) and (ALocX < cx + cw) and (ALocY >= cy) and (ALocY < cy + ch) then
      begin
        childOccluding := False;
        subRes := FindXdndAwareInSubtree(AConn, childWin, ALocX - cx, ALocY - cy, childOccluding);
        if subRes <> 0 then
          Exit(subRes);
        if QueryXdndAwareVersion(AConn, childWin) > 0 then
          Exit(childWin);
        if childOccluding then
        begin
          HitOccludingNonAware := True;
          Exit(0);
        end;
        // Visible child covered cursor without XdndAware: stops lower windows from stealing drop
        HitOccludingNonAware := True;
        Exit(0);
      end;
    end;
  finally
    c_free(treeReply);
  end;
end;

function FindXdndTargetWindowAt(AConn: Pxcb_connection_t; ARootWin: xcb_window_t;
                                ARootX, ARootY: Int32): xcb_window_t;
var
  occl: Boolean;
begin
  occl := False;
  Result := FindXdndAwareInSubtree(AConn, ARootWin, ARootX, ARootY, occl);
end;

function ReadXdndTypeList(AConn: Pxcb_connection_t; ASrcWin: xcb_window_t): string;
var
  cookie: xcb_get_property_cookie_t;
  reply: Pxcb_get_property_reply_t;
  len, count, i: Int32;
  atoms: Pxcb_atom_t;
  mime: string;
begin
  Result := '';
  if (AConn = nil) or (ASrcWin = 0) or (atomXdndTypeList = 0) then Exit;
  cookie := xcb_get_property(AConn, 0, ASrcWin, atomXdndTypeList, XCB_ATOM_ATOM, 0, 256);
  reply := xcb_get_property_reply(AConn, cookie, nil);
  if Assigned(reply) then
  begin
    len := xcb_get_property_value_length(reply);
    count := len div SizeOf(xcb_atom_t);
    atoms := Pxcb_atom_t(xcb_get_property_value(reply));
    if Assigned(atoms) then
    begin
      for i := 0 to count - 1 do
      begin
        mime := GetAtomNameStr(AConn, Pxcb_atom_t(UInt(atoms) + UInt(i) * SizeOf(xcb_atom_t))^);
        if mime <> '' then
          Result := Result + mime + #10;
      end;
    end;
    c_free(reply);
  end;
end;

function RootToWindowCoords(AConn: Pxcb_connection_t; ADstWin: xcb_window_t;
                            ARootX, ARootY: Int32; out ALocX, ALocY: Int32): Boolean;
var
  cookie: xcb_translate_coordinates_cookie_t;
  reply: Pxcb_translate_coordinates_reply_t;
begin
  ALocX := 0;
  ALocY := 0;
  Result := False;
  if (AConn = nil) or not Assigned(GScreen) or (ADstWin = 0) then Exit;
  cookie := xcb_translate_coordinates(AConn, GScreen^.root, ADstWin, Int16(ARootX), Int16(ARootY));
  reply := xcb_translate_coordinates_reply(AConn, cookie, nil);
  if Assigned(reply) then
  begin
    ALocX := reply^.dst_x;
    ALocY := reply^.dst_y;
    Result := True;
    c_free(reply);
  end;
end;

procedure TFtX11Window.HandleXdndClientMessage(cm: Pxcb_client_message_event_t);
var
  d0, d1, d2, d3, d4: UInt32;
  msgType: xcb_atom_t;
  mime: string;
  i: Int32;
  aAtom: xcb_atom_t;
  rootX, rootY, locX, locY: Int32;
  prefAction, resAction: Int32;
  targetAtom: xcb_atom_t;
  qpCookie: xcb_query_pointer_cookie_t;
  qpReply: Pxcb_query_pointer_reply_t;
  curState: UInt32;
  statusFlags: UInt32;
begin
  msgType := cm^.type_;
  d0 := PCardinal(@cm^.data.raw[0])^;
  d1 := PCardinal(@cm^.data.raw[4])^;
  d2 := PCardinal(@cm^.data.raw[8])^;
  d3 := PCardinal(@cm^.data.raw[12])^;
  d4 := PCardinal(@cm^.data.raw[16])^;

  if (atomXdndEnter <> 0) and (msgType = atomXdndEnter) then
  begin
    FXdndSourceWin := xcb_window_t(d0);
    FXdndVersion := Byte((d1 shr 24) and $FF);
    FXdndMimeList := '';
    if (d1 and 1) <> 0 then
      FXdndMimeList := ReadXdndTypeList(FConnection, FXdndSourceWin)
    else
    begin
      for i := 0 to 2 do
      begin
        aAtom := xcb_atom_t(PCardinal(@cm^.data.raw[8 + i * 4])^);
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
    FXdndSourceWin := xcb_window_t(d0);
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
    if Assigned(GScreen) then
    begin
      qpCookie := xcb_query_pointer(FConnection, GScreen^.root);
      qpReply := xcb_query_pointer_reply(FConnection, qpCookie, nil);
      if Assigned(qpReply) then
      begin
        curState := qpReply^.mask;
        GCurrentKeyboardModifiers := curState;
        c_free(qpReply);
      end;
    end;

    prefAction := AtomToXdndAction(xcb_atom_t(d4));
    resAction := FT_DROP_ACTION_NONE;
    if Assigned(FOnDropOver) then
      resAction := Ord(DoDropOver(locX, locY, curState, TFtDropAction(prefAction)))
    else if FtXdndHasUriMime(FXdndMimeList) or FtXdndHasTextMime(FXdndMimeList) then
      resAction := FtXdndResolveActionFromModifiers(curState, prefAction, FT_DND_ALLOW_COPY or FT_DND_ALLOW_MOVE);

    FXdndLastAction := resAction;
    if resAction <> FT_DROP_ACTION_NONE then
      statusFlags := 1 or 2 // bit 0 = accept, bit 1 = want further XdndPosition inside rectangle
    else
      statusFlags := 2;

    SendXdndClientMessage(FConnection, FXdndSourceWin, atomXdndStatus,
                          UInt32(FWindow), statusFlags, 0, 0,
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
    FXdndSourceWin := xcb_window_t(d0);
    if (FXdndLastAction = FT_DROP_ACTION_NONE) then
    begin
      SendXdndClientMessage(FConnection, FXdndSourceWin, atomXdndFinished,
                            UInt32(FWindow), 0, 0, 0, 0);
      DoDropLeave();
      FXdndSourceWin := 0;
      Exit;
    end;

    curState := GCurrentKeyboardModifiers;
    if Assigned(GScreen) then
    begin
      qpCookie := xcb_query_pointer(FConnection, GScreen^.root);
      qpReply := xcb_query_pointer_reply(FConnection, qpCookie, nil);
      if Assigned(qpReply) then
      begin
        curState := qpReply^.mask;
        GCurrentKeyboardModifiers := curState;
        c_free(qpReply);
      end;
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

    xcb_delete_property(FConnection, FWindow, atomXdndSelection);
    if d2 = 0 then
      d2 := XCB_CURRENT_TIME;
    xcb_convert_selection(FConnection, FWindow, atomXdndSelection, targetAtom, atomXdndSelection, d2);
    xcb_flush(FConnection);
  end
  else if (atomXdndStatus <> 0) and (msgType = atomXdndStatus) then
  begin
    if gXdndSrcActive and (xcb_window_t(d0) = gXdndSrcTargetWin) then
    begin
      gXdndSrcAccepted := (d1 and 1) <> 0;
      gXdndSrcAcceptedAction := AtomToXdndAction(xcb_atom_t(d4));
    end;
  end
  else if (atomXdndFinished <> 0) and (msgType = atomXdndFinished) then
  begin
    gXdndSrcFinished := True;
    gXdndSrcFinishedSuccess := (d1 and 1) <> 0;
    gXdndSrcFinishedAction := AtomToXdndAction(xcb_atom_t(d2));
  end;
end;

procedure TFtX11Window.HandleXdndSelectionRequest(req: Pxcb_selection_request_event_t);
var
  resp: xcb_selection_notify_event_t;
  targets: array[0..4] of xcb_atom_t;
  sendText: string;
begin
  FillByte(resp, SizeOf(resp), 0);
  resp.response_type := XCB_SELECTION_NOTIFY;
  resp.time := req^.time;
  resp.requestor := req^.requestor;
  resp.selection := req^.selection;
  resp.target := req^.target;
  resp.property_ := 0;

  if (req^.target = atomTargets) and (atomTargets <> 0) then
  begin
    targets[0] := atomTargets;
    targets[1] := atomUriList;
    targets[2] := atomTextPlainUtf8;
    targets[3] := atomUTF8String;
    targets[4] := atomTextPlain;
    xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, req^.requestor,
                        req^.property_, XCB_ATOM_ATOM, 32, 5, @targets[0]);
    resp.property_ := req^.property_;
  end
  else if ((atomUriList <> 0) and (req^.target = atomUriList)) or
          ((atomUTF8String <> 0) and (req^.target = atomUTF8String)) or
          ((atomTextPlain <> 0) and (req^.target = atomTextPlain)) or
          ((atomTextPlainUtf8 <> 0) and (req^.target = atomTextPlainUtf8)) or
          (req^.target = XCB_ATOM_STRING) then
  begin
    if (atomUriList <> 0) and (req^.target = atomUriList) then
      sendText := gXdndSrcUris
    else
      sendText := gXdndSrcText;

    if Length(sendText) > 0 then
      xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, req^.requestor,
                          req^.property_, req^.target, 8, Length(sendText), PChar(sendText))
    else
      xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, req^.requestor,
                          req^.property_, req^.target, 8, 0, nil);
    resp.property_ := req^.property_;
  end;

  xcb_send_event(FConnection, 0, req^.requestor, 0, PChar(@resp));
  xcb_flush(FConnection);
end;

procedure TFtX11Window.HandleXdndSelectionNotify(sn: Pxcb_selection_notify_event_t);
var
  propCookie: xcb_get_property_cookie_t;
  propReply: Pxcb_get_property_reply_t;
  propLen: Int32;
  propData: Pointer;
  payload: string;
  acceptedRes: cint32;
  srcWin: xcb_window_t;
  dropAct: Int32;
begin
  if (not FXdndDropPending) or (sn^.selection <> atomXdndSelection) then Exit;
  FXdndDropPending := False;
  srcWin := FXdndSourceWin;
  dropAct := FXdndDropAction;
  FXdndSourceWin := 0;

  payload := '';
  if sn^.property_ <> 0 then
  begin
    propCookie := xcb_get_property(FConnection, 1, FWindow, sn^.property_,
                                   XCB_GET_PROPERTY_TYPE_ANY, 0, 1024 * 1024);
    propReply := xcb_get_property_reply(FConnection, propCookie, nil);
    if Assigned(propReply) then
    begin
      propLen := xcb_get_property_value_length(propReply);
      propData := xcb_get_property_value(propReply);
      if (propLen > 0) and Assigned(propData) then
      begin
        SetLength(payload, propLen);
        Move(PByte(propData)^, PByte(PChar(payload))^, propLen);
      end;
      c_free(propReply);
    end;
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
                            UInt32(FWindow), 1, UInt32(XdndActionToAtom(dropAct)), 0, 0)
    else
      SendXdndClientMessage(FConnection, srcWin, atomXdndFinished,
                            UInt32(FWindow), 0, 0, 0, 0);
  end;
end;

function TFtX11Window.BeginDragUris(const AUris: string; AAllowedActions: Int32): Int32;
var
  mask: UInt16;
  grabCookie: xcb_grab_pointer_cookie_t;
  grabReply: Pxcb_grab_pointer_reply_t;
  qpCookie: xcb_query_pointer_cookie_t;
  qpReply: Pxcb_query_pointer_reply_t;
  paths: TXdndStringArray;
  plainBuf: string;
  i: Int32;
  lastRootX, lastRootY: Int32;
  lastMods: UInt32;
  curAction, sentAction: Int32;
  targetWin: xcb_window_t;
  waitStart: UInt64;
  dragCursor: xcb_cursor_t;
begin
  Result := FT_DROP_ACTION_NONE;
  if (FConnection = nil) or (FWindow = 0) or not Assigned(GScreen) or (AUris = '') then Exit;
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

  xcb_set_selection_owner(FConnection, FWindow, atomXdndSelection, XCB_CURRENT_TIME);

  dragCursor := GCursorMove;
  if dragCursor = 0 then dragCursor := GCursorHand;
  mask := XCB_EVENT_MASK_BUTTON_RELEASE or XCB_EVENT_MASK_POINTER_MOTION;
  grabCookie := xcb_grab_pointer(FConnection, 0, FWindow, mask,
                                 XCB_GRAB_MODE_ASYNC, XCB_GRAB_MODE_ASYNC,
                                 0, dragCursor, XCB_CURRENT_TIME);
  grabReply := xcb_grab_pointer_reply(FConnection, grabCookie, nil);
  if Assigned(grabReply) then
    c_free(grabReply);
  xcb_flush(FConnection);

  lastRootX := -99999;
  lastRootY := -99999;
  lastMods := UInt32(-1);
  sentAction := FT_DROP_ACTION_NONE;
  gXdndCurRootX := 0;
  gXdndCurRootY := 0;

  qpCookie := xcb_query_pointer(FConnection, GScreen^.root);
  qpReply := xcb_query_pointer_reply(FConnection, qpCookie, nil);
  if Assigned(qpReply) then
  begin
    gXdndCurRootX := qpReply^.root_x;
    gXdndCurRootY := qpReply^.root_y;
    GCurrentKeyboardModifiers := qpReply^.mask;
    c_free(qpReply);
  end;

  try
    while (not gXdndSrcReleased) and (not gXdndSrcCancelled) and GRunning do
    begin
      FtBackendProcessEvents();

      // Refresh live pointer coordinates & modifier state
      qpCookie := xcb_query_pointer(FConnection, GScreen^.root);
      qpReply := xcb_query_pointer_reply(FConnection, qpCookie, nil);
      if Assigned(qpReply) then
      begin
        gXdndCurRootX := qpReply^.root_x;
        gXdndCurRootY := qpReply^.root_y;
        GCurrentKeyboardModifiers := qpReply^.mask;
        if (qpReply^.mask and ($100 or $200)) = 0 then
        begin
          // Mouse button was already released between polls
          if (qpReply^.mask and $100) = 0 then
            ; // let event drain below handle explicit release cleanly or rely on motion/release
        end;
        c_free(qpReply);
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

        targetWin := FindXdndTargetWindowAt(FConnection, GScreen^.root, lastRootX, lastRootY);
        if targetWin <> gXdndSrcTargetWin then
        begin
          if gXdndSrcTargetWin <> 0 then
            SendXdndClientMessage(FConnection, gXdndSrcTargetWin, atomXdndLeave,
                                  UInt32(FWindow), 0, 0, 0, 0);
          gXdndSrcTargetWin := targetWin;
          gXdndSrcAccepted := False;
          gXdndSrcAcceptedAction := FT_DROP_ACTION_NONE;
          if gXdndSrcTargetWin <> 0 then
            SendXdndClientMessage(FConnection, gXdndSrcTargetWin, atomXdndEnter,
                                  UInt32(FWindow), (5 shl 24),
                                  UInt32(atomUriList), UInt32(atomUTF8String), UInt32(atomTextPlain));
        end;

        if gXdndSrcTargetWin <> 0 then
          SendXdndClientMessage(FConnection, gXdndSrcTargetWin, atomXdndPosition,
                                UInt32(FWindow), 0,
                                (UInt32(UInt16(Int16(lastRootX))) shl 16) or UInt32(UInt16(Int16(lastRootY))),
                                XCB_CURRENT_TIME, UInt32(XdndActionToAtom(curAction)));
      end;

      FtSleep(6);
    end;

    // Release pointer grab BEFORE firing XdndDrop so Ask popup menu or dialogs can take focus/grab
    xcb_ungrab_pointer(FConnection, XCB_CURRENT_TIME);
    xcb_flush(FConnection);
    FPressedWidget := nil;

    if (not gXdndSrcCancelled) and gXdndSrcAccepted and (gXdndSrcTargetWin <> 0) then
    begin
      SendXdndClientMessage(FConnection, gXdndSrcTargetWin, atomXdndDrop,
                            UInt32(FWindow), 0, XCB_CURRENT_TIME, 0, 0);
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
                            UInt32(FWindow), 0, 0, 0, 0);
  finally
    xcb_ungrab_pointer(FConnection, XCB_CURRENT_TIME);
    xcb_flush(FConnection);
    gXdndSrcActive := False;
    gXdndSrcWindow := 0;
    gXdndSrcTargetWin := 0;
    gXdndSrcUris := '';
    gXdndSrcText := '';
  end;
end;

procedure TFtX11Window.HandleGenericEvent(Event: Pxcb_generic_event_t);
var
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

  ep: Pxcb_expose_event_t;
  cp: Pxcb_configure_notify_event_t;
  mp: Pxcb_motion_notify_event_t;
  bp: Pxcb_button_press_event_t;
  kp: Pxcb_key_press_event_t;
  kr: Pxcb_key_release_event_t;
  req: Pxcb_selection_request_event_t;
  resp: xcb_selection_notify_event_t;
  targets: array[0..4] of xcb_atom_t;
  sendText: string;
  sc: Pxcb_selection_clear_event_t;
  cm: Pxcb_client_message_event_t;
  prop: Pxcb_property_notify_event_t;
  stackVal: UInt32;
begin
  if Event = nil then Exit;
  evType := Event^.response_type and $7F;

  case evType of
    XCB_EXPOSE:
    begin
      ep := Pxcb_expose_event_t(Event);
      InvalidateRect(ep^.x, ep^.y, ep^.width, ep^.height);
    end;

    XCB_CONFIGURE_NOTIFY:
    begin
      cp := Pxcb_configure_notify_event_t(Event);
      FPendingResizeW := cp^.width;
      FPendingResizeH := cp^.height;
      FHasPendingResize := True;
      X := cp^.x;
      Y := cp^.y;
      FLastConfigureTime := GetTickCount64();
    end;

    XCB_MAP_NOTIFY:
    begin
      if FExtendedClientArea then
        QueryControlsInset();
      if FWindowType = ftwtDesktop then
      begin
        stackVal := XCB_STACK_MODE_BELOW;
        xcb_configure_window(FConnection, FWindow, XCB_CONFIG_WINDOW_STACK_MODE, @stackVal);
      end
      else if FIsModal or (FWindowType in [ftwtDialog, ftwtPopupMenu, ftwtDropdownMenu, ftwtUtility]) then
        BringToFront();

      // The popup grab was requested before this window was viewable, which is what
      // happens for any window a WM maps on the client's behalf. Now that it is mapped,
      // take it, so the popup can be dismissed by a click outside.
      if FPopupGrabPending then
      begin
        if TryGrabPopupInput() then
        begin
          FPopupGrabPending := False;
          inherited GrabPopupInput();
        end;
      end;
    end;

    XCB_MOTION_NOTIFY:
    begin
      mp := Pxcb_motion_notify_event_t(Event);
      GCurrentKeyboardModifiers := mp^.state;
      if gXdndSrcActive then
      begin
        gXdndCurRootX := mp^.root_x;
        gXdndCurRootY := mp^.root_y;
        Exit;
      end;
      if PopupMenuChildOf(Self) <> nil then
        PopupMenuChildOf(Self).MouseMove(mp^.event_x, mp^.event_y)
      else if Assigned(GGrabbedPopup) and Assigned(FMainMenu) and
              (TFtMainMenu(FMainMenu).ActiveIndex >= 0) and
              (FMainMenu.HitTest(mp^.event_x, mp^.event_y) <> nil) then
      begin
        FMainMenu.MouseMove(mp^.event_x, mp^.event_y);
      end
      else if Assigned(FPressedWidget) then
      begin
        FPressedWidget.MouseMove(mp^.event_x, mp^.event_y);
        UpdateCursor();
      end
      else
      begin
        Target := HitTest(mp^.event_x, mp^.event_y);
        if Target = Self then
          Target := nil;

        if Target <> FHoverWidget then
        begin
          if Assigned(FHoverWidget) then
            FHoverWidget.MouseLeave();
          FHoverWidget := Target;
          if Assigned(FHoverWidget) then
            FHoverWidget.MouseEnter();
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
          Target.MouseMove(mp^.event_x, mp^.event_y);
          UpdateCursor();
        end
        else
        begin
          Self.NotifyPointerActivity();
          Self.MouseMove(mp^.event_x, mp^.event_y);
          UpdateCursor();
        end;
        HandleHintMotion(Self, Target, mp^.root_x, mp^.root_y);
      end;
    end;

    XCB_LEAVE_NOTIFY:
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

    XCB_BUTTON_PRESS:
    begin
      FtHideHint();
      GHintHoverStartMs := 0;
      bp := Pxcb_button_press_event_t(Event);
      GCurrentKeyboardModifiers := bp^.state;
      // A popup that is not a menu still has to close when the user clicks away from it.
      // Its grab reports that click here with coordinates outside the window, which is
      // the only place the toolkit can notice it.
      if Assigned(GGrabbedPopupWindow()) and
         ((Self <> GGrabbedPopupWindow()) or
          (bp^.event_x < 0) or (bp^.event_x >= Width) or
          (bp^.event_y < 0) or (bp^.event_y >= Height)) then
      begin
        wasOtherWin := (Self <> GGrabbedPopupWindow());
        DismissGrabbedPopup();
        if wasOtherWin then
        begin
          Target := HitTest(bp^.event_x, bp^.event_y);
          if Target = Self then
            Target := nil;
          focusTarget := FindFocusableWidget(Target);
          if Assigned(focusTarget) then
            SetFocusedWidget(focusTarget);
          if Assigned(Target) then
          begin
            FPressedWidget := Target;
            Target.MouseDown(bp^.event_x, bp^.event_y, bp^.detail);
          end;
        end;
      end
      else if PopupMenuChildOf(Self) <> nil then
      begin
        menuChild := PopupMenuChildOf(Self);
        if (bp^.event_x < 0) or (bp^.event_x >= Width) or
           (bp^.event_y < 0) or (bp^.event_y >= Height) then
          DismissGrabbedPopup()
        else
        begin
          FPressedWidget := menuChild;
          menuChild.MouseDown(bp^.event_x, bp^.event_y, bp^.detail);
        end;
      end
      else if Assigned(GGrabbedPopup) then
      begin
        if Assigned(FMainMenu) and (FMainMenu.HitTest(bp^.event_x, bp^.event_y) <> nil) then
        begin
          clickedIdx := TFtMainMenu(FMainMenu).ItemAt(bp^.event_x, bp^.event_y);
          wasSameItem := (TFtMainMenu(FMainMenu).ActiveIndex >= 0) and (clickedIdx = TFtMainMenu(FMainMenu).ActiveIndex);

          TFtContextMenu(GGrabbedPopup).DismissAll();

          if (bp^.detail = 1) and (clickedIdx >= 0) and not wasSameItem then
          begin
            FPressedWidget := FMainMenu;
            FMainMenu.MouseDown(bp^.event_x, bp^.event_y, bp^.detail);
          end;
        end
        else
        begin
          TFtContextMenu(GGrabbedPopup).DismissAll();
          if bp^.detail = 3 then
          begin
            Target := HitTest(bp^.event_x, bp^.event_y);
            if Target = Self then
              Target := nil;
            focusTarget := FindFocusableWidget(Target);
            if Assigned(focusTarget) then
              SetFocusedWidget(focusTarget);
            if Assigned(Target) then
              Target.MouseDown(bp^.event_x, bp^.event_y, bp^.detail);

            ctxWidget := Target;
            while Assigned(ctxWidget) and (ctxWidget.ContextMenu = nil) do
              ctxWidget := ctxWidget.Parent;

            if Assigned(ctxWidget) and Assigned(ctxWidget.ContextMenu) then
              TFtContextMenu(ctxWidget.ContextMenu).Popup(bp^.root_x, bp^.root_y)
            else if Assigned(FContextMenu) then
              TFtContextMenu(FContextMenu).Popup(bp^.root_x, bp^.root_y);
          end;
        end;
      end
      else if bp^.detail = 3 then
      begin
        Target := HitTest(bp^.event_x, bp^.event_y);
        if Target = Self then
          Target := nil;
        focusTarget := FindFocusableWidget(Target);
        if Assigned(focusTarget) then
          SetFocusedWidget(focusTarget);
        if Assigned(Target) then
          Target.MouseDown(bp^.event_x, bp^.event_y, bp^.detail);

        ctxWidget := Target;
        while Assigned(ctxWidget) and (ctxWidget.ContextMenu = nil) do
          ctxWidget := ctxWidget.Parent;

        if Assigned(ctxWidget) and Assigned(ctxWidget.ContextMenu) then
          TFtContextMenu(ctxWidget.ContextMenu).Popup(bp^.root_x, bp^.root_y)
        else if Assigned(FContextMenu) then
          TFtContextMenu(FContextMenu).Popup(bp^.root_x, bp^.root_y);
      end
      else
      begin
        Target := HitTest(bp^.event_x, bp^.event_y);
        if Width < 400 then
        begin
        end;
        if Target = Self then
          Target := nil;
        if not (bp^.detail in [4, 5, 6, 7]) then
        begin
          if (FWindowType in [ftwtNormal, ftwtDialog]) and (FConnection <> nil) then
            xcb_set_input_focus(FConnection, XCB_INPUT_FOCUS_POINTER_ROOT, FWindow, bp^.time);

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
          Target.MouseDown(bp^.event_x, bp^.event_y, bp^.detail)
        else
          Self.MouseDown(bp^.event_x, bp^.event_y, bp^.detail);
      end;
    end;

    XCB_BUTTON_RELEASE:
    begin
      bp := Pxcb_button_release_event_t(Event);
      GCurrentKeyboardModifiers := bp^.state;
      if gXdndSrcActive then
      begin
        if (bp^.detail = 1) or (bp^.detail = 2) then
          gXdndSrcReleased := True;
        Exit;
      end;
      if PopupMenuChildOf(Self) <> nil then
      begin
        menuChild := PopupMenuChildOf(Self);
        menuChild.MouseUp(bp^.event_x, bp^.event_y, bp^.detail);
        menuChild.Click();
        FPressedWidget := nil;
        UpdateCursor();
      end
      else
      begin
        Target := HitTest(bp^.event_x, bp^.event_y);
        if Target = Self then
          Target := nil;
        if Assigned(FPressedWidget) then
        begin
          FPressedWidget.MouseUp(bp^.event_x, bp^.event_y, bp^.detail);
          if Target = FPressedWidget then
            FPressedWidget.Click();
          FPressedWidget := nil;
          UpdateCursor();
        end
        else if Assigned(Target) then
          Target.MouseUp(bp^.event_x, bp^.event_y, bp^.detail)
        else
          Self.MouseUp(bp^.event_x, bp^.event_y, bp^.detail);
      end;
    end;

    XCB_KEY_PRESS:
    begin
      FtHideHint();
      GHintHoverStartMs := 0;
      kp := Pxcb_key_press_event_t(Event);
      GCurrentKeyboardModifiers := kp^.state;
      keysym := LookupKeySym(kp^.detail, kp^.state);
      if gXdndSrcActive then
      begin
        if keysym = XK_Escape then
          gXdndSrcCancelled := True;
        Exit;
      end;
      strUtf8 := KeySymToUtf8(keysym);

      if Assigned(GGrabbedPopup) and TFtContextMenu(GGrabbedPopup).IsOpen then
      begin
        navPop := TFtContextMenu(GGrabbedPopup);
        while Assigned(navPop.ActiveSubMenu) and navPop.ActiveSubMenu.IsOpen do
          navPop := navPop.ActiveSubMenu;

        case keysym of
          XK_Escape:
            TFtContextMenu(GGrabbedPopup).DismissAll();
          XK_Down:
            navPop.SelectNext();
          XK_Up:
            navPop.SelectPrev();
          XK_Right:
          begin
            if (navPop.HoverIndex >= 0) and (navPop.HoverIndex < navPop.Items.Count) and
               TFtMenuItem(navPop.Items[navPop.HoverIndex]).HasSubMenu() then
              navPop.ActivateSelected();
          end;
          XK_Left:
          begin
            if Assigned(navPop.ParentPopupMenu) then
            begin
              navPop.Close();
              if Assigned(navPop.ParentPopupMenu) then
                navPop.ParentPopupMenu.Invalidate();
            end;
          end;
          XK_Return, XK_KP_Enter:
          begin
            navPop.ActivateSelected();
          end;
        end;
      end
      else if (keysym = XK_Escape) and Assigned(GGrabbedPopupWindow()) then
        DismissGrabbedPopup()
      else if ((keysym = XK_Tab) or (keysym = XK_ISO_Left_Tab)) and
              ((kp^.state and FT_KEY_MOD_CONTROL) = 0) and
              ((kp^.state and FT_KEY_MOD_ALT) = 0) then
      begin
        { Widgets such as terminal or code editors consume Tab themselves. }
        if Assigned(FFocusedWidget) and FFocusedWidget.AcceptsTab then
          FFocusedWidget.KeyDown(keysym, kp^.state, strUtf8)
        else
          FocusNext((keysym = XK_ISO_Left_Tab) or ((kp^.state and 1) <> 0));
      end
      else if (keysym = XK_Escape) and (FWindowType = ftwtDialog) and FIsModal then
      begin
        Close();
      end
      else
      begin
        if Assigned(FFocusedWidget) then
          FFocusedWidget.KeyDown(keysym, kp^.state, strUtf8);
        Self.KeyDown(keysym, kp^.state, strUtf8);
      end;
    end;

    XCB_KEY_RELEASE:
    begin
      kr := Pxcb_key_release_event_t(Event);
      GCurrentKeyboardModifiers := kr^.state;
      keysym := LookupKeySym(kr^.detail, kr^.state);
      if Assigned(FFocusedWidget) then
        FFocusedWidget.KeyUp(keysym, kr^.state);
      Self.KeyUp(keysym, kr^.state);
    end;

    XCB_SELECTION_REQUEST:
    begin
      req := Pxcb_selection_request_event_t(Event);
      if (atomXdndSelection <> 0) and (req^.selection = atomXdndSelection) then
      begin
        HandleXdndSelectionRequest(req);
        Exit;
      end;
      FillByte(resp, SizeOf(resp), 0);
      resp.response_type := XCB_SELECTION_NOTIFY;
      resp.time := req^.time;
      resp.requestor := req^.requestor;
      resp.selection := req^.selection;
      resp.target := req^.target;
      resp.property_ := 0;

      if (req^.target = atomTargets) and (atomTargets <> 0) then
      begin
        targets[0] := atomTargets;
        targets[1] := atomUTF8String;
        targets[2] := XCB_ATOM_STRING;
        targets[3] := atomGnomeCopiedFiles;
        targets[4] := atomUriList;
        xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, req^.requestor,
                            req^.property_, XCB_ATOM_ATOM, 32, 5, @targets[0]);
        resp.property_ := req^.property_;
      end
      else if (req^.target = atomUTF8String) or (req^.target = XCB_ATOM_STRING) or
              ((atomGnomeCopiedFiles <> 0) and (req^.target = atomGnomeCopiedFiles)) or
              ((atomUriList <> 0) and (req^.target = atomUriList)) then
      begin
        if req^.selection = 1 then
          sendText := gPrimarySelectionText
        else
          sendText := gClipboardText;

        if Length(sendText) > 0 then
          xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, req^.requestor,
                              req^.property_, req^.target, 8, Length(sendText), PChar(sendText))
        else
          xcb_change_property(FConnection, XCB_PROP_MODE_REPLACE, req^.requestor,
                              req^.property_, req^.target, 8, 0, nil);
        resp.property_ := req^.property_;
      end;

      xcb_send_event(FConnection, 0, req^.requestor, 0, PChar(@resp));
      xcb_flush(FConnection);
    end;

    XCB_SELECTION_CLEAR:
    begin
      sc := Pxcb_selection_clear_event_t(Event);
      if sc^.selection = 1 then
      begin
        gPrimarySelectionText := '';
        if Assigned(gOnPrimarySelectionLost) then
          gOnPrimarySelectionLost();
      end
      else if (atomClipboard <> 0) and (sc^.selection = atomClipboard) then
      begin
        gClipboardText := '';
      end;
    end;

    XCB_SELECTION_NOTIFY:
    begin
      HandleXdndSelectionNotify(Pxcb_selection_notify_event_t(Event));
    end;

    XCB_CLIENT_MESSAGE:
    begin
      cm := Pxcb_client_message_event_t(Event);
      if (cm^.format = 32) and (PCardinal(@cm^.data.raw[0])^ = atomWMDeleteWindow) then
      begin
        if not DoClose() then
          Exit;

        if FWindowType in [ftwtNormal, ftwtDialog] then
        begin
          Close();
          if (not FIsModal) and (not HasMainWindows()) then
            GRunning := False;
        end
        else
          Hide();
      end
      else if (cm^.format = 32) and (PCardinal(@cm^.data.raw[0])^ = atomWMTakeFocus) then
      begin
        xcb_set_input_focus(FConnection, XCB_INPUT_FOCUS_POINTER_ROOT, FWindow, PCardinal(@cm^.data.raw[4])^);
      end
      else
        HandleXdndClientMessage(cm);
    end;

    XCB_DESTROY_NOTIFY:
    begin
      if FWindowType in [ftwtNormal, ftwtDialog, ftwtUtility, ftwtDock, ftwtDesktop] then
      begin
        if not HasMainWindows() then
          GRunning := False;
      end;
    end;

    XCB_PROPERTY_NOTIFY:
    begin
      prop := Pxcb_property_notify_event_t(Event);
      if (prop^.atom = atomNetWmWindowControlsInset) and (atomNetWmWindowControlsInset <> 0) then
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



end.
